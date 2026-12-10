// Contract v2 C2.4 decode attention (Phase 2a W2): one group per (KV head, partition) takes every query vector of the
// dispatch's rows on that KV head's query heads (at most VTIER) and walks the partition's keys once, in batches of 32
// at absolute positions (keys outer: each K and V batch is read once and applied to every vector). Per batch and
// vector: the scores (D1: 32 lanes of consecutive dimensions, then the lane tree), the batch max, the rescale a = exp(m - m'), the weights
// p = exp(s - m'), then l = l a + p.. and acc = acc a, fma(p, v, acc).. in key order. A key past a row's end or before
// its window is not attended. Writes each row's (m, l, acc) for the partitions of its plan; attn_decode2_combine merges
// them. The entry file defines DMAX and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> q;          // [heads][queries][headDim] FP16
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> k;          // paged pools
[[vk::binding(2, 0)]] RWStructuredBuffer<uint> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;      // the sequence's pages
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint THREADS = 128;
static const uint BATCH = 32;
static const uint D2 = DMAX / 2;
static const uint VMAX = 16;
// Query vectors per group the pipeline is specialized for (4 or 16)
[vk::constant_id(0)] const uint VTIER = 16;
static const uint ACC = VMAX * DMAX / THREADS;   // accumulators per thread at VMAX

groupshared uint qs[VMAX * D2];
groupshared uint kvs[BATCH * D2];       // the batch's K, then its V
groupshared float ss[VMAX * BATCH];     // scores, then weights
groupshared float vm[VMAX];             // per vector: running max, sum, and this batch's rescale
groupshared float vl[VMAX];
groupshared float va[VMAX];
groupshared uint vlo[VMAX];             // per vector: the batch's attended keys [lo, hi), relative to the batch
groupshared uint vhi[VMAX];

uint kvWord(uint kvHead, uint key, uint pr)
{
    return ((table[key / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + key % p.pageSize) * D2 + pr;
}

[shader("compute")]
[numthreads(128, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, part = group.x, kvHead = group.y;
    uint hpk = p.heads / p.kvHeads, vectors = min(p.rowCount * hpk, VTIER);
    uint start = part * p.partSize;
    uint longest = decode2Keys(p, p.rowFirst + p.rowCount - 1);
    if (start >= longest) return;   // the whole group: no row's plan has this partition
    uint end = min(start + p.partSize, longest);

    for (uint w = t; w < vectors * D2; w += THREADS)
    {
        uint vi = w / D2, pr = w % D2;
        uint head = kvHead * hpk + vi % hpk, row = p.rowFirst + vi / hpk;
        qs[w] = q[(head * p.queries + row) * D2 + pr];
    }
    if (t < VMAX) { vm[t] = asfloat(0xFF800000u); vl[t] = 0.0f; }
    float acc[ACC];
    [ForceUnroll] for (uint i = 0; i < ACC; i++) acc[i] = 0.0f;
    GroupMemoryBarrierWithGroupSync();

    for (uint b = start; b < end; b += BATCH)
    {
        uint keysHere = min(BATCH, end - b);
        for (uint w = t; w < keysHere * D2; w += THREADS) kvs[w] = k[kvWord(kvHead, b + w / D2, w % D2)];
        if (t < vectors)
        {
            uint n = decode2Keys(p, p.rowFirst + t / hpk);
            uint lo = max(b, decode2WindowStart(p, n)), hi = min(b + BATCH, min(end, n));
            vlo[t] = lo < hi ? lo - b : 0u;
            vhi[t] = lo < hi ? hi - b : 0u;
        }
        GroupMemoryBarrierWithGroupSync();

        // scores: dot(q, k) by D1, times the scale
        for (uint e = t; e < vectors * BATCH; e += THREADS)
        {
            uint vi = e / BATCH, jj = e % BATCH;
            float s = 0.0f;
            if (jj >= vlo[vi] && jj < vhi[vi])
            {
                // D1: lane l of 32 sums its D/32 consecutive dimensions (words l * WPL ..) in order, then the tree
                float lane[32];
                [ForceUnroll]
                for (uint l = 0; l < 32; l++)
                {
                    float a = 0.0f;
                    [ForceUnroll]
                    for (uint cc = 0; cc < D2 / 32; cc++)
                    {
                        uint c = l * (D2 / 32) + cc, qw = qs[vi * D2 + c], kw = kvs[jj * D2 + c];
                        a = fma(attnLo(qw), attnLo(kw), a);
                        a = fma(attnHi(qw), attnHi(kw), a);
                    }
                    lane[l] = a;
                }
                s = p.scale * decode2Tree32(lane);
            }
            ss[e] = s;
        }
        GroupMemoryBarrierWithGroupSync();

        // per vector: the batch max, the new running max and the rescale (0 while the partition was empty)
        if (t < vectors && vlo[t] < vhi[t])
        {
            float mx = asfloat(0xFF800000u);
            for (uint jj = vlo[t]; jj < vhi[t]; jj++) mx = max(mx, ss[t * BATCH + jj]);
            float m0 = vm[t], m1 = max(m0, mx);
            va[t] = m0 == asfloat(0xFF800000u) ? 0.0f : attentionExp(m0 - m1);
            vm[t] = m1;
        }
        GroupMemoryBarrierWithGroupSync();

        // weights, while the batch's V replaces its K
        for (uint e = t; e < vectors * BATCH; e += THREADS)
        {
            uint vi = e / BATCH, jj = e % BATCH;
            if (jj >= vlo[vi] && jj < vhi[vi]) ss[e] = attentionExp(ss[e] - vm[vi]);
        }
        for (uint w = t; w < keysHere * D2; w += THREADS) kvs[w] = v[kvWord(kvHead, b + w / D2, w % D2)];
        GroupMemoryBarrierWithGroupSync();

        // sums and accumulators, in key order
        if (t < vectors && vlo[t] < vhi[t])
        {
            float l = vl[t] * va[t];
            for (uint jj = vlo[t]; jj < vhi[t]; jj++) l = l + ss[t * BATCH + jj];
            vl[t] = l;
        }
        [ForceUnroll]
        for (uint i = 0; i < ACC; i++)
        {
            uint e = t + i * THREADS, vi = e / DMAX, d = e % DMAX;
            if (vi < vectors && vlo[vi] < vhi[vi])
            {
                float a = acc[i] * va[vi];
                for (uint jj = vlo[vi]; jj < vhi[vi]; jj++)
                {
                    uint w = kvs[jj * D2 + d / 2];
                    a = fma(ss[vi * BATCH + jj], (d & 1) != 0 ? attnHi(w) : attnLo(w), a);
                }
                acc[i] = a;
            }
        }
        GroupMemoryBarrierWithGroupSync();
    }

    // this partition's partial for every vector whose row's plan has it
    uint accBase = decode2AccBase(p);
    if (t < vectors)
    {
        uint row = p.rowFirst + t / hpk;
        if (start < decode2Keys(p, row))
        {
            uint i = decode2Partial(p, row, kvHead * hpk + t % hpk, part);
            partials[2 * i] = vm[t];
            partials[2 * i + 1] = vl[t];
        }
    }
    [ForceUnroll]
    for (uint i = 0; i < ACC; i++)
    {
        uint e = t + i * THREADS, vi = e / DMAX, d = e % DMAX;
        if (vi >= vectors) continue;
        uint row = p.rowFirst + vi / hpk;
        if (start < decode2Keys(p, row))
            partials[accBase + decode2Partial(p, row, kvHead * hpk + vi % hpk, part) * DMAX + d] = acc[i];
    }
}
