// Contract v2 C2.4 decode attention, the split mapping (Phase 2a W2): the same order as attn_decode2_body.slang, so the
// same bits, for devices with 32-wide subgroups. One group per (KV head, partition); per 32-key batch, three stages:
//   1. scores: SIMD group (vg, kg) holds query vectors 4 vg .. 4 vg + 3 in registers (lane l: D1's D/32 consecutive
//      columns from l * D/32) and scores keys of its key share against them: each key's K row read straight from
//      memory (coalesced), lane l's fma chain, the lane tree as an xor butterfly, the scale. Vectors are split across
//      SIMD groups (at most 4 each), so no lane holds more than 4 vectors' columns. Only the scores go to group memory;
//   2. per vector (in-SIMD, lane j on key j): the batch max, the rescale, the weights, and l = l a + p.. in key order;
//   3. one thread per (vector, dimension pair) accumulator: acc = acc a, then fma(p, v, acc) in key order, reading V's
//      rows straight from memory (threads of consecutive dimension pairs read consecutive words).
// The entry file defines DMAX (64, 128 or 256), THREADS (256 or 512) and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> q;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> k;
[[vk::binding(2, 0)]] RWStructuredBuffer<uint> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint BATCH = 32;
static const uint D2 = DMAX / 2;
static const uint WPL = D2 / 32;            // score stage: words per lane
static const uint SIMDS = THREADS / 32;
static const uint VMAX = THREADS == 256 ? 32 : 64;   // vectors a group takes: 256 threads up to 32, 512 up to 64
static const uint APT = VMAX * D2 / THREADS; // accumulator stage: (vector, word) pairs per thread at VMAX

groupshared float ss[VMAX * BATCH];         // scores, then weights
groupshared float va[VMAX];                 // this batch's rescale per vector
groupshared uint vact[VMAX];                // whether the vector attends a key of this batch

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

    // score stage: this SIMD group's vectors (4 vg ..) and keys (a share of the batch)
    uint subsets = (vectors + 3) / 4, keyGroups = max(1u, SIMDS / subsets);
    uint vg = simd / keyGroups, kg = simd % keyGroups, perGroup = BATCH / keyGroups;
    bool scorer = vg < subsets;
    float qv[4][2 * WPL];
    uint vn[4], vw[4];
    [ForceUnroll]
    for (uint u = 0; u < 4; u++)
    {
        uint vi = min(vg * 4 + u, vectors - 1);
        uint row = p.rowFirst + vi / hpk, head = kvHead * hpk + vi % hpk;
        vn[u] = decode2Keys(p, row);
        vw[u] = decode2WindowStart(p, vn[u]);
        [ForceUnroll]
        for (uint x = 0; x < WPL; x++)
        {
            uint w = q[(head * p.queries + row) * D2 + lane * WPL + x];
            qv[u][2 * x] = attnLo(w); qv[u][2 * x + 1] = attnHi(w);
        }
    }
    // accumulator stage: this thread's (vector, word) pairs t, t + THREADS, ..
    float acc[APT][2];
    float m[VMAX / SIMDS], l[VMAX / SIMDS];   // weight stage: SIMD group `simd` takes vectors simd, simd + SIMDS, ..
    [ForceUnroll] for (uint i = 0; i < APT; i++) { acc[i][0] = 0.0f; acc[i][1] = 0.0f; }
    [ForceUnroll] for (uint i = 0; i < VMAX / SIMDS; i++) { m[i] = negInf; l[i] = 0.0f; }

    for (uint b = start; b < end; b += BATCH)
    {
        uint keysHere = min(BATCH, end - b);
        // 1. scores (a key past the batch's end, or not attended by a vector, scores -infinity)
        if (scorer)
        {
            for (uint jj = 0; jj < perGroup; jj++)
            {
                uint j = kg * perGroup + jj, key = b + j;
                float kf[2 * WPL];
                [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) kf[x] = 0.0f;
                if (j < keysHere)
                {
                    uint base = kvRow(kvHead, key) + lane * WPL;
                    [ForceUnroll] for (uint x = 0; x < WPL; x++) { uint w = k[base + x]; kf[2 * x] = attnLo(w); kf[2 * x + 1] = attnHi(w); }
                }
                [ForceUnroll]
                for (uint u = 0; u < 4; u++)
                {
                    uint vi = vg * 4 + u;
                    if (vi >= vectors) continue;   // uniform in the SIMD group
                    float a = 0.0f;
                    [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) a = fma(qv[u][x], kf[x], a);
                    a = a + WaveReadLaneAt(a, lane ^ 16u);
                    a = a + WaveReadLaneAt(a, lane ^ 8u);
                    a = a + WaveReadLaneAt(a, lane ^ 4u);
                    a = a + WaveReadLaneAt(a, lane ^ 2u);
                    a = a + WaveReadLaneAt(a, lane ^ 1u);
                    bool attended = j < keysHere && key < vn[u] && key >= vw[u];
                    if (lane == 0) ss[vi * BATCH + j] = attended ? p.scale * a : negInf;
                }
            }
        }
        GroupMemoryBarrierWithGroupSync();
        // 2. per vector: the batch max, the rescale, the weights and l (lane j on key j)
        [ForceUnroll]
        for (uint i = 0; i < VMAX / SIMDS; i++)
        {
            uint vi = simd + i * SIMDS;
            if (vi >= vectors) continue;
            uint row = p.rowFirst + vi / hpk, n = decode2Keys(p, row);
            uint loKey = max(b, decode2WindowStart(p, n)), hiKey = min(b + keysHere, n);
            if (loKey >= hiKey) { if (lane == 0) vact[vi] = 0u; continue; }
            float s = ss[vi * BATCH + lane];
            float m1 = max(m[i], WaveActiveMax(s));
            float a = m[i] == negInf ? 0.0f : attentionExp(m[i] - m1);
            float pw = s == negInf ? 0.0f : attentionExp(s - m1);
            float ll = l[i] * a;
            for (uint j = loKey - b; j < hiKey - b; j++) ll = ll + WaveReadLaneAt(pw, j);
            l[i] = ll; m[i] = m1;
            ss[vi * BATCH + lane] = pw;
            if (lane == 0) { va[vi] = a; vact[vi] = 1u; }
        }
        GroupMemoryBarrierWithGroupSync();
        // 3. accumulators in key order
        [ForceUnroll]
        for (uint i = 0; i < APT; i++)
        {
            uint e = t + i * THREADS, vi = e / D2, w = e % D2;
            if (vi >= vectors || vact[vi] == 0u) continue;
            uint row = p.rowFirst + vi / hpk, n = decode2Keys(p, row);
            uint lo = max(b, decode2WindowStart(p, n)) - b, hi = min(b + keysHere, n) - b;
            float a = va[vi], a0 = acc[i][0] * a, a1 = acc[i][1] * a;
            for (uint j = lo; j < hi; j++)
            {
                float pj = ss[vi * BATCH + j];
                uint word = v[kvRow(kvHead, b + j) + w];
                a0 = fma(pj, attnLo(word), a0);
                a1 = fma(pj, attnHi(word), a1);
            }
            acc[i][0] = a0; acc[i][1] = a1;
        }
        GroupMemoryBarrierWithGroupSync();
    }

    uint accBase = decode2AccBase(p);
    [ForceUnroll]
    for (uint i = 0; i < VMAX / SIMDS; i++)
    {
        uint vi = simd + i * SIMDS;
        if (vi >= vectors || lane != 0) continue;
        uint row = p.rowFirst + vi / hpk;
        if (start >= decode2Keys(p, row)) continue;
        uint pi = decode2Partial(p, row, kvHead * hpk + vi % hpk, part);
        partials[2 * pi] = m[i]; partials[2 * pi + 1] = l[i];
    }
    [ForceUnroll]
    for (uint i = 0; i < APT; i++)
    {
        uint e = t + i * THREADS, vi = e / D2, w = e % D2;
        if (vi >= vectors) continue;
        uint row = p.rowFirst + vi / hpk;
        if (start >= decode2Keys(p, row)) continue;
        uint pi = decode2Partial(p, row, kvHead * hpk + vi % hpk, part);
        partials[accBase + pi * DMAX + 2 * w] = acc[i][0];
        partials[accBase + pi * DMAX + 2 * w + 1] = acc[i][1];
    }
}
