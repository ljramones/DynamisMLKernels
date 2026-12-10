// Contract v2 C2.4 decode attention, the SIMD-group mapping (Phase 2a W2): the same order as attn_decode2_body.slang, so
// the same bits, for devices with 32-wide subgroups. One group per (KV head, partition) stages each 32-key batch's K
// and V once in group memory (rows padded to D/2 + 1 words, so lanes reading different keys use different banks); every
// query vector of the dispatch's rows on that KV head's query heads then reads them there (keys outer: one load per
// batch for all rows and heads). Each SIMD group takes VPS vectors in turn; for each, lane j takes key j:
//   - the score: 8 interleaved fma lanes over the dimensions, combineLanes, times the scale;
//   - the batch max (a subgroup max: max is exact and order-free), the rescale and lane j's weight;
//   - l = l a + p.. and acc = acc a, fma(p, v, acc).. in key order, each weight broadcast from its lane; lane x holds
//     dimension words x, x + 32, ...
// Two barriers per batch. Each thread loads its share of the next batch (16-byte loads) into registers while the
// current batch is computed. The entry file defines DMAX (64 or 128), THREADS (128 or 512) and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> q;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint4> k;         // paged pools, 16-byte words (a key's row is 16-byte aligned)
[[vk::binding(2, 0)]] RWStructuredBuffer<uint4> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint BATCH = 32;
static const uint D2 = DMAX / 2;          // words per key
static const uint STRIDE = D2 + 1;        // padded row stride in group memory
static const uint WPL = D2 / 32;          // value words per lane
static const uint SIMDS = THREADS / 32;
static const uint VPS_MAX = 4;
// Query vectors per SIMD group (1 or 4); the dispatch has at most SIMDS * VPS vectors
[vk::constant_id(0)] const uint VPS = 1;

static const uint Q4 = D2 / 4;                                  // 16-byte words per key
static const uint PF = (BATCH * Q4 + THREADS - 1) / THREADS;    // 16-byte words of K (and of V) per thread per batch

groupshared uint ks[BATCH * STRIDE];
groupshared uint vs[BATCH * STRIDE];


// The 16-byte word index of word c4 of key `key` of KV head kvHead
uint kvWord4(uint kvHead, uint key, uint c4)
{
    return ((table[key / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + key % p.pageSize) * Q4 + c4;
}

[shader("compute")]
[numthreads(THREADS, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, lane = t % 32, simd = t / 32, part = group.x, kvHead = group.y;
    uint hpk = p.heads / p.kvHeads, vectors = p.rowCount * hpk;
    uint start = part * p.partSize;
    uint longest = decode2Keys(p, p.rowFirst + p.rowCount - 1);
    if (start >= longest) return;   // the whole group
    uint end = min(start + p.partSize, longest);
    float negInf = asfloat(0xFF800000u);

    float m[VPS_MAX], l[VPS_MAX], acc[VPS_MAX][2 * WPL];
    [ForceUnroll]
    for (uint u = 0; u < VPS_MAX; u++)
    {
        m[u] = negInf; l[u] = 0.0f;
        [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) acc[u][x] = 0.0f;
    }

    uint4 pk[PF], pv[PF];
    // this thread's share of the batch at b0: 16-byte words t, t + THREADS, ..
    [ForceUnroll]
    for (uint i = 0; i < PF; i++)
    {
        uint idx = t + i * THREADS;
        if (idx < min(BATCH, end - start) * Q4) { pk[i] = k[kvWord4(kvHead, start + idx / Q4, idx % Q4)]; pv[i] = v[kvWord4(kvHead, start + idx / Q4, idx % Q4)]; }
    }

    for (uint b = start; b < end; b += BATCH)
    {
        uint keysHere = min(BATCH, end - b);
        [ForceUnroll]
        for (uint i = 0; i < PF; i++)
        {
            uint idx = t + i * THREADS;
            if (idx < keysHere * Q4)
            {
                uint base = (idx / Q4) * STRIDE + 4 * (idx % Q4);
                ks[base] = pk[i].x; ks[base + 1] = pk[i].y; ks[base + 2] = pk[i].z; ks[base + 3] = pk[i].w;
                vs[base] = pv[i].x; vs[base + 1] = pv[i].y; vs[base + 2] = pv[i].z; vs[base + 3] = pv[i].w;
            }
        }
        GroupMemoryBarrierWithGroupSync();
        // the next batch's loads, in flight while this one is computed
        if (b + BATCH < end)
        {
            uint nextKeys = min(BATCH, end - b - BATCH);
            [ForceUnroll]
            for (uint i = 0; i < PF; i++)
            {
                uint idx = t + i * THREADS;
                if (idx < nextKeys * Q4) { pk[i] = k[kvWord4(kvHead, b + BATCH + idx / Q4, idx % Q4)]; pv[i] = v[kvWord4(kvHead, b + BATCH + idx / Q4, idx % Q4)]; }
            }
        }
        [ForceUnroll]
        for (uint u = 0; u < VPS_MAX; u++)
        {
            uint vi = simd * VPS + u;
            if (u >= VPS || vi >= vectors) continue;   // uniform in the SIMD group
            uint row = p.rowFirst + vi / hpk, head = kvHead * hpk + vi % hpk;
            uint n = decode2Keys(p, row);
            uint loKey = max(b, decode2WindowStart(p, n)), hiKey = min(b + BATCH, min(end, n));
            if (loKey >= hiKey) continue;                // no key of this batch for this vector (uniform)
            uint lo = loKey - b, hi = hiKey - b;
            bool valid = lane >= lo && lane < hi;
            float s = negInf;   // a key outside the vector's range is not attended
            if (valid)
            {
                // the score for key `lane`: 8 interleaved fma lanes in dimension order, combineLanes, the scale
                float ln[8];
                [ForceUnroll] for (uint x = 0; x < 8; x++) ln[x] = 0.0f;
                uint qBase = (head * p.queries + row) * D2;
                for (uint c = 0; c < D2; c += 4)
                {
                    [ForceUnroll]
                    for (uint x = 0; x < 4; x++)
                    {
                        uint qw = q[qBase + c + x], kw = ks[lane * STRIDE + c + x];
                        ln[2 * x] = fma(attnLo(qw), attnLo(kw), ln[2 * x]);
                        ln[2 * x + 1] = fma(attnHi(qw), attnHi(kw), ln[2 * x + 1]);
                    }
                }
                s = p.scale * combineLanes(ln[0], ln[1], ln[2], ln[3], ln[4], ln[5], ln[6], ln[7]);
            }
            float m1 = max(m[u], WaveActiveMax(s));
            float a = m[u] == negInf ? 0.0f : attentionExp(m[u] - m1);
            float pw = valid ? attentionExp(s - m1) : 0.0f;
            // l and the accumulators in key order; each weight broadcast once
            float ll = l[u] * a;
            float av[2 * WPL];
            [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) av[x] = acc[u][x] * a;
            for (uint j = lo; j < hi; j++)
            {
                float pj = WaveReadLaneAt(pw, j);
                ll = ll + pj;
                [ForceUnroll]
                for (uint x = 0; x < WPL; x++)
                {
                    uint w = vs[j * STRIDE + lane + 32 * x];
                    av[2 * x] = fma(pj, attnLo(w), av[2 * x]);
                    av[2 * x + 1] = fma(pj, attnHi(w), av[2 * x + 1]);
                }
            }
            l[u] = ll;
            m[u] = m1;
            [ForceUnroll] for (uint x = 0; x < 2 * WPL; x++) acc[u][x] = av[x];
        }
        GroupMemoryBarrierWithGroupSync();
    }

    uint accBase = decode2AccBase(p);
    [ForceUnroll]
    for (uint u = 0; u < VPS_MAX; u++)
    {
        uint vi = simd * VPS + u;
        if (u >= VPS || vi >= vectors) continue;
        uint row = p.rowFirst + vi / hpk, head = kvHead * hpk + vi % hpk;
        if (start >= decode2Keys(p, row)) continue;
        uint i = decode2Partial(p, row, head, part);
        if (lane == 0) { partials[2 * i] = m[u]; partials[2 * i + 1] = l[u]; }
        [ForceUnroll]
        for (uint x = 0; x < WPL; x++)
        {
            uint word = lane + 32 * x;
            partials[accBase + i * DMAX + 2 * word] = acc[u][2 * x];
            partials[accBase + i * DMAX + 2 * word + 1] = acc[u][2 * x + 1];
        }
    }
}
