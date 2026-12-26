// RopeKv (Phase 3, 2026-12-14): one decode step's RoPE of q and k and its paged KV write in one dispatch, after the
// projections: rope_f16_h on q (into y), rope_f16_h on k and kv_write of the rotated k and of v (into layer l's pools),
// bit for bit those three dispatches. Dense token-major sources: token t's q heads at t * ldq (head h at h * headDim), its
// KV heads' k at t * ldk and v at t * ldv; y token-major at t * ldy. The whole head rotates (rotaryDim = headDim), pairs
// (2i, 2i + 1) (layout 0, interleaved) or (i, i + headDim / 2) (layout 1, halves), angle from the table's (cos, sin) for
// the token's position (positions[t]) and pair i: two products and one unfused add per element, rounded once to half
// (rope_body). K and V go to slot (position + t) % pageSize of page pages[(position + t) / pageSize] (kv_write).
// Reports as the three kernels do: a position past the table DG_ERROR_INDEX (index = the token; its q and k pairs are left
// unwritten), a NaN or infinity stored DG_ERROR_NONFINITE | 0x10 (key) or | 0x20 (value) with the position as the index;
// nothing goes to the pools past the sequence's reservation.
// One thread per (token, unit, pair): units 0 .. heads - 1 are q heads, then kvHeads k heads, then kvHeads v heads (v's
// "pair" i is its elements 2i and 2i + 1).
#include "dynamis/kit.slang"

static const uint KV_NONFINITE_KEY = 0x10u;    // PagedKvCache.NONFINITE_KEY, with DG_ERROR_NONFINITE
static const uint KV_NONFINITE_VALUE = 0x20u;  // PagedKvCache.NONFINITE_VALUE, with DG_ERROR_NONFINITE

struct RopeKvParams
{
    uint tokens;
    uint heads;
    uint kvHeads;
    uint headDim;
    uint ldq;             // halves between tokens of q
    uint ldk;             // of k
    uint ldv;             // of v
    uint ldy;             // of the rotated q
    uint layout;          // 0 interleaved, 1 split halves
    uint positions;       // rows of the table
    uint position;        // the first token's KV position
    uint pageSize;
    uint reservedTokens;  // the sequence's reserved tokens (kv_write's guard)
    uint count;           // tokens * (heads + 2 kvHeads) * headDim / 2 threads
    uint gridX;
};

[[vk::binding(0, 0)]] StructuredBuffer<half> q;
[[vk::binding(1, 0)]] StructuredBuffer<half> k;
[[vk::binding(2, 0)]] StructuredBuffer<half> v;
[[vk::binding(3, 0)]] StructuredBuffer<uint> pos;
[[vk::binding(4, 0)]] StructuredBuffer<float2> table;
[[vk::binding(5, 0)]] RWStructuredBuffer<half> y;
[[vk::binding(6, 0)]] RWStructuredBuffer<half> kPool;
[[vk::binding(7, 0)]] RWStructuredBuffer<half> vPool;
[[vk::binding(8, 0)]] StructuredBuffer<uint> pages;
[[vk::binding(9, 0)]] RWStructuredBuffer<uint> errors;
[[vk::push_constant]] ConstantBuffer<RopeKvParams> p;

static const uint THREADS = 256;

bool halfNonfinite(half h) { return !dg_is_finite(float(h)); }

[shader("compute")]
[numthreads(256, 1, 1)]
void rope_kv_write(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint id = dg_linear_thread(group, local, p.gridX, THREADS);
    if (id >= p.count) return;
    uint halfHead = p.headDim / 2, units = p.heads + 2 * p.kvHeads;
    uint i = id % halfHead, u = (id / halfHead) % units, tok = id / halfHead / units;
    // kv_write's guard: nothing past the reservation
    bool store = p.position <= p.reservedTokens && p.tokens <= p.reservedTokens - p.position;
    uint kvPos = p.position + tok;
    uint h = u < p.heads ? 0 : (u - p.heads) % p.kvHeads;
    uint slot = store && u >= p.heads ? ((pages[kvPos / p.pageSize] * p.kvHeads + h) * p.pageSize + kvPos % p.pageSize) * p.headDim : 0;
    if (u < p.heads + p.kvHeads)
    {
        // rope_body for pair i of q head u, or of k head h
        uint position = pos[tok];
        if (position >= p.positions)
        {
            if (i == 0 && (u == 0 || u == p.heads)) dg_report_error(errors, DG_ERROR_INDEX, tok);
            return;
        }
        uint ia = p.layout == 0 ? 2 * i : i, ib = p.layout == 0 ? 2 * i + 1 : i + halfHead;
        bool isQ = u < p.heads;
        uint bx = isQ ? tok * p.ldq + u * p.headDim : tok * p.ldk + h * p.headDim;
        float a = isQ ? float(q[bx + ia]) : float(k[bx + ia]);
        float b = isQ ? float(q[bx + ib]) : float(k[bx + ib]);
        float2 cs = table[position * halfHead + i];
        float sn = cs.y;
        half y0 = half(a * cs.x - b * sn);
        half y1 = half(a * sn + b * cs.x);
        if (isQ)
        {
            uint by = tok * p.ldy + u * p.headDim;
            y[by + ia] = y0;
            y[by + ib] = y1;
            return;
        }
        if (!store) return;
        kPool[slot + ia] = y0;
        kPool[slot + ib] = y1;
        if (halfNonfinite(y0) || halfNonfinite(y1)) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_KEY, kvPos);
    }
    else
    {
        // kv_write's copy of v's elements 2i and 2i + 1
        if (!store) return;
        uint bv = tok * p.ldv + h * p.headDim + 2 * i;
        half v0 = v[bv], v1 = v[bv + 1];
        vPool[slot + 2 * i] = v0;
        vPool[slot + 2 * i + 1] = v1;
        if (halfNonfinite(v0) || halfNonfinite(v1)) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_VALUE, kvPos);
    }
}
