// Contract v2 C2.4 decode attention, the register mapping (Phase 2a W2): the same order as attn_decode2_body.slang, so
// the same bits, for devices with 32-wide subgroups. No group memory: one group per (KV head, partition) of THREADS / 32
// SIMD groups, each holding 4 query vectors of the dispatch's rows (on that KV head's query heads) in registers, lane l
// holding the vectors' D/32 consecutive columns from l * D/32 (D1's lane split). Every SIMD group walks the partition's
// keys, reading each key's K and V row straight from memory (coalesced: lane l reads its D/32 dimensions; the group's
// SIMD groups share the rows through the cache). Per 32-key batch and vector:
//   - key j's score: lane l's fma chain over its dimensions, the lane tree as an xor butterfly (strides 16 .. 1: the
//     same pairs, so the same bits on every lane), times the scale; lane j keeps it;
//   - the batch max (a subgroup max), the rescale, lane j's weight;
//   - l = l a + p.. and acc = acc a, fma(p, v, acc).. in key order, each weight broadcast from its lane.
// The entry file defines DMAX (64, 128 or 256), THREADS (32, 128, 256 or 512) and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> q;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> k;
[[vk::binding(2, 0)]] RWStructuredBuffer<uint> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint BATCH = 32;
static const uint D2 = DMAX / 2;
static const uint WPL = D2 / 32;          // words (dimension pairs) per lane
static const uint VPS = 4;                // query vectors per SIMD group

uint kvRow(uint kvHead, uint key) { return ((table[key / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + key % p.pageSize) * D2; }

[shader("compute")]
[numthreads(THREADS, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, lane = t % 32, simd = t / 32, part = group.x, kvHead = group.y;
    uint hpk = p.heads / p.kvHeads, vectors = p.rowCount * hpk;
    uint start = part * p.partSize;
    uint longest = decode2Keys(p, p.rowFirst + p.rowCount - 1);
    if (start >= longest) return;
    uint end = min(start + p.partSize, longest);
    float negInf = asfloat(0xFF800000u);

    // this SIMD group's vectors: query columns of lane `lane`, rows' key counts and window starts
    float qv[VPS][2 * WPL];
    uint vn[VPS], vw[VPS];
    bool vu[VPS];
    [ForceUnroll]
    for (uint u = 0; u < VPS; u++)
    {
        uint vi = simd * VPS + u;
        vu[u] = vi < vectors;
        uint row = p.rowFirst + min(vi, vectors - 1) / hpk, head = kvHead * hpk + min(vi, vectors - 1) % hpk;
        vn[u] = decode2Keys(p, row);
        vw[u] = decode2WindowStart(p, vn[u]);
        [ForceUnroll]
        for (uint x = 0; x < WPL; x++)
        {
            uint w = q[(head * p.queries + row) * D2 + lane * WPL + x];
            qv[u][2 * x] = attnLo(w); qv[u][2 * x + 1] = attnHi(w);
        }
    }
    float m[VPS], l[VPS], acc[VPS][2 * WPL];
    [ForceUnroll]
    for (uint u = 0; u < VPS; u++) { m[u] = negInf; l[u] = 0.0f; [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) acc[u][x] = 0.0f; }

    for (uint b = start; b < end; b += BATCH)
    {
        uint keysHere = min(BATCH, end - b);
        // scores: lane j keeps key j's score for each vector (-infinity where not attended)
        float sj[VPS];
        [ForceUnroll] for (uint u = 0; u < VPS; u++) sj[u] = negInf;
        for (uint j = 0; j < keysHere; j++)
        {
            uint key = b + j, base = kvRow(kvHead, key) + lane * WPL;
            float kf[2 * WPL];
            [ForceUnroll] for (uint x = 0; x < WPL; x++) { uint w = k[base + x]; kf[2 * x] = attnLo(w); kf[2 * x + 1] = attnHi(w); }
            [ForceUnroll]
            for (uint u = 0; u < VPS; u++)
            {
                float a = 0.0f;
                [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) a = fma(qv[u][x], kf[x], a);
                a = a + WaveReadLaneAt(a, lane ^ 16u);
                a = a + WaveReadLaneAt(a, lane ^ 8u);
                a = a + WaveReadLaneAt(a, lane ^ 4u);
                a = a + WaveReadLaneAt(a, lane ^ 2u);
                a = a + WaveReadLaneAt(a, lane ^ 1u);
                bool attended = vu[u] && key < vn[u] && key >= vw[u];
                if (lane == j && attended) sj[u] = p.scale * a;
            }
        }
        // per vector: the batch max, the rescale, lane j's weight
        float pw[VPS], av[VPS];
        uint lo[VPS], hi[VPS];
        [ForceUnroll]
        for (uint u = 0; u < VPS; u++)
        {
            uint loKey = max(b, vw[u]), hiKey = min(b + keysHere, vn[u]);
            lo[u] = loKey < hiKey && vu[u] ? loKey - b : 0u;
            hi[u] = loKey < hiKey && vu[u] ? hiKey - b : 0u;
            pw[u] = 0.0f; av[u] = 1.0f;
            if (lo[u] < hi[u])
            {
                float m1 = max(m[u], WaveActiveMax(sj[u]));
                av[u] = m[u] == negInf ? 0.0f : attentionExp(m[u] - m1);
                pw[u] = sj[u] == negInf ? 0.0f : attentionExp(sj[u] - m1);
                m[u] = m1;
                l[u] = l[u] * av[u];
                [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) acc[u][x] = acc[u][x] * av[u];
            }
        }
        // l and the accumulators in key order
        for (uint j = 0; j < keysHere; j++)
        {
            uint base = kvRow(kvHead, b + j) + lane * WPL;
            float vf[2 * WPL];
            [ForceUnroll] for (uint x = 0; x < WPL; x++) { uint w = v[base + x]; vf[2 * x] = attnLo(w); vf[2 * x + 1] = attnHi(w); }
            [ForceUnroll]
            for (uint u = 0; u < VPS; u++)
            {
                if (j < lo[u] || j >= hi[u]) continue;   // uniform in the SIMD group
                float pj = WaveReadLaneAt(pw[u], j);
                l[u] = l[u] + pj;
                [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) acc[u][x] = fma(pj, vf[x], acc[u][x]);
            }
        }
    }

    uint accBase = decode2AccBase(p);
    [ForceUnroll]
    for (uint u = 0; u < VPS; u++)
    {
        uint vi = simd * VPS + u;
        if (!vu[u] || start >= vn[u]) continue;
        uint row = p.rowFirst + vi / hpk, head = kvHead * hpk + vi % hpk;
        uint i = decode2Partial(p, row, head, part);
        if (lane == 0) { partials[2 * i] = m[u]; partials[2 * i + 1] = l[u]; }
        [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) partials[accBase + i * DMAX + lane * 2 * WPL + x] = acc[u][x];
    }
}
