// Contract v2 C2.4 decode attention, the portable stream kernel (Phase 2a W2): DecodeAttention.reference's arithmetic
// site by site with no subgroup operations, for devices without fixed 32-wide subgroups (MoltenVK, lavapipe). One
// workgroup of 32 threads is one stream t of one (row, query head); thread `lane` plays lane `lane` of the reference:
//   - scores: lane (h, x) (h = lane / 16) runs the fma chains of keys 2 cc + h over its 4-dimension blocks i 16 + x;
//     thread j then sums key j's 16 lane values in registers with the reference's tree (strides 8, 4, 2, 1);
//     s = fma(qk, scale, 0), -inf where not attended;
//   - softmax per chunk: M' = max(M, max s); ms = exp(M - M'); p = exp(s - M'); S = fl(S ms) + T32(p), the 32-lane tree
//     at strides 16 .. 1 summed in registers by every thread; O = fl(O ms);
//   - values: lane (h, x) chains fma(v, p, a) over keys 2 cc + h (keys past the row's end skipped: their weight is 0),
//     then O = fl(O + fl(a_0 + a_1)).
// Exchanges go through group memory with workgroup barriers, which every thread reaches (one stream per workgroup).
// Streams start at M = -FLT_MAX/2, S = 0, O = 0; exp is the kit's software exp, 0 below -70. The stream partial (M, S, O)
// goes to stream slot t of 128 per (row, head); attn_decode3p_merge merges levels 1 and 2. The entry defines DMAX, ENTRY.
#include "attn_decode3p_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<half4> q;         // [heads][queries][headDim]
[[vk::binding(1, 0)]] RWStructuredBuffer<half4> k;         // paged pools
[[vk::binding(2, 0)]] RWStructuredBuffer<half4> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;  // per stream slot: M, S; then O
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<DecodePParams> p;

static const uint C = 32;
static const uint D4 = DMAX / 4;                // 4-dimension blocks per row
static const uint BPL = D4 / 16;                // blocks per lane

groupshared float chains[C / 2][32];            // [key pair cc][lane]: the lane's chain value for key 2 cc + h
groupshared float exchange[32];                 // the chunk's scores, then its weights
groupshared float4 upper[BPL][16];              // the h = 1 lanes' value sums

[shader("compute")]
[numthreads(32, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint lane = local.x, t = group.x, head = group.y, row = p.rowFirst + group.z;
    uint kvHead = head / (p.heads / p.kvHeads), streams = 32u * p.nsg;
    uint n = decodePKeys(p, row), ws = decodePWindowStart(p, n);
    uint h = lane / 16, x = lane % 16;
    float negInf = asfloat(0xFF800000u);

    float4 qb[BPL];
    [ForceUnroll] for (uint i = 0; i < BPL; i++) qb[i] = float4(q[(head * p.queries + row) * D4 + i * 16 + x]);
    float M = asfloat(0xFEFFFFFFu), S = 0.0f;   // -FLT_MAX/2, exactly
    float4 O[BPL];
    [ForceUnroll] for (uint i = 0; i < BPL; i++) O[i] = float4(0.0f, 0.0f, 0.0f, 0.0f);

    uint chunks = (n + C - 1) / C;
    for (uint c = t; c < chunks; c += streams)
    {
        uint base = c * C, lo = max(base, ws), hi = min(base + C, n);
        if (lo >= hi) continue;                         // uniform: nothing of this chunk attended
        // a chunk lies in one page (pages hold a multiple of 32 keys)
        uint chunkRow = ((table[base / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + base % p.pageSize) * D4;
        uint lastKey = n - 1 - base;                    // keys past n read key n - 1's row (their score is -inf)

        // scores: lane (h, x) chains for keys 2 cc + h; thread j then trees key j's 16 lane values
        [ForceUnroll]
        for (uint cc = 0; cc < C / 2; cc++)
        {
            uint r4 = chunkRow + min(2 * cc + h, lastKey) * D4;
            float a = 0.0f;
            [ForceUnroll]
            for (uint i = 0; i < BPL; i++)
            {
                float4 kb = float4(k[r4 + i * 16 + x]);
                a = fma(kb.x, qb[i].x, a); a = fma(kb.y, qb[i].y, a); a = fma(kb.z, qb[i].z, a); a = fma(kb.w, qb[i].w, a);
            }
            chains[cc][lane] = a;
        }
        GroupMemoryBarrierWithGroupSync();
        float sj;
        {
            uint cc = lane / 2, hh = lane % 2;
            float tree[16];
            [ForceUnroll] for (uint i = 0; i < 16; i++) tree[i] = chains[cc][16 * hh + i];
            [ForceUnroll] for (uint i = 0; i < 8; i++) tree[i] = tree[i] + tree[i + 8];
            [ForceUnroll] for (uint i = 0; i < 4; i++) tree[i] = tree[i] + tree[i + 4];
            [ForceUnroll] for (uint i = 0; i < 2; i++) tree[i] = tree[i] + tree[i + 2];
            sj = tree[0] + tree[1];
        }
        uint kj = base + lane;
        float s = kj >= lo && kj < hi ? fma(sj, p.scale, 0.0f) : negInf;

        // softmax over the chunk
        exchange[lane] = s;
        GroupMemoryBarrierWithGroupSync();
        float m1 = M;
        [ForceUnroll] for (uint j = 0; j < 32; j++) m1 = max(m1, exchange[j]);   // the max: exact in any order
        float ms = decodePExp(M - m1), pj = decodePExp(s - m1);
        GroupMemoryBarrierWithGroupSync();
        exchange[lane] = pj;
        GroupMemoryBarrierWithGroupSync();
        float sum[32];
        [ForceUnroll] for (uint j = 0; j < 32; j++) sum[j] = exchange[j];
        S = S * ms + decodePTree32(sum);
        [ForceUnroll] for (uint i = 0; i < BPL; i++) O[i] = O[i] * ms;

        // values: lane (h, x) over keys 2 cc + h, then the halves add (h = 0 holds O)
        float4 acc[BPL];
        [ForceUnroll] for (uint i = 0; i < BPL; i++) acc[i] = float4(0.0f, 0.0f, 0.0f, 0.0f);
        [ForceUnroll]
        for (uint cc = 0; cc < C / 2; cc++)
        {
            uint key = base + 2 * cc + h;
            float pk = exchange[2 * cc + h];
            if (key < n)   // a key past n adds nothing (the twin's value 0), and its page may not exist
            {
                uint r4 = chunkRow + (2 * cc + h) * D4;
                [ForceUnroll] for (uint i = 0; i < BPL; i++) acc[i] = fma(float4(v[r4 + i * 16 + x]), float4(pk, pk, pk, pk), acc[i]);
            }
        }
        if (h == 1) [ForceUnroll] for (uint i = 0; i < BPL; i++) upper[i][x] = acc[i];
        GroupMemoryBarrierWithGroupSync();
        if (h == 0) [ForceUnroll] for (uint i = 0; i < BPL; i++) O[i] = O[i] + (acc[i] + upper[i][x]);
        GroupMemoryBarrierWithGroupSync();   // exchange, chains and upper are rewritten by the next chunk
        M = m1;
    }

    // the stream's partial
    uint slot = decodePSlot(p, row, head, t);
    if (lane == 0) { partials[2 * slot] = M; partials[2 * slot + 1] = S; }
    if (h == 0)
    {
        uint at = decodePAccBase(p) + slot * DMAX;
        [ForceUnroll]
        for (uint i = 0; i < BPL; i++)
        {
            uint d = 4 * (i * 16 + x);
            partials[at + d] = O[i].x; partials[at + d + 1] = O[i].y; partials[at + d + 2] = O[i].z; partials[at + d + 3] = O[i].w;
        }
    }
}
