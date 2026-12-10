// Contract v2 C2.4, the merge (D4; Phase 2a W2): one group per (row, query head), over the row's own partitions
// 0 .. P - 1 (P <= 32). M = the max of m over the non-empty partitions (exact in any order); w = exp(m - M) per non-empty
// partition; l and each dimension of acc are summed over the compacted, index-ordered list of non-empty partitions,
// terms fl(l w) and fl(acc w), in the pairwise tree in rounds. The rounds' tree is replayed as a binary counter (the
// same tree; a stack of at most 6): push left to right, merging the top two whenever they cover equally many terms, then
// merge what is left from the top down. O = acc / l in FP16; with no non-empty partition, O = 0.
// The partials' (m, l) load in parallel; thread 0 takes the max, the compacted list, its weights and the denominator;
// each thread then sums its dimension pair. The entry file defines DMAX and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;          // [heads][queries][headDim] FP16
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint THREADS = 128;
static const uint PMAX = 128;     // C2.4's table gives at most 32 partitions; 128 allows measuring other tables
static const uint DEPTH = 8;      // binary-counter stack: log2(PMAX) + 1
static const uint D2 = DMAX / 2;

groupshared float pm[PMAX];       // the partitions' m and l
groupshared float pl[PMAX];
groupshared float cw[PMAX];       // the compacted non-empty partitions: weight, partition index
groupshared uint ci[PMAX];
groupshared uint live;
groupshared float denominator;

[shader("compute")]
[numthreads(128, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, row = group.x, head = group.y;
    uint n = decode2Keys(p, row), size = decode2PartSize(p, n), parts = (n + size - 1) / size;
    float negInf = asfloat(0xFF800000u);
    if (t < parts)
    {
        uint i = decode2Partial(p, row, head, t);
        pm[t] = partials[2 * i];
        pl[t] = partials[2 * i + 1];
    }
    GroupMemoryBarrierWithGroupSync();
    if (t == 0)
    {
        float top = negInf;
        for (uint j = 0; j < parts; j++) top = max(top, pm[j]);
        uint count = 0;
        float sl[DEPTH];
        uint sc[DEPTH], depth = 0;
        for (uint j = 0; j < parts; j++)
        {
            if (pm[j] == negInf) continue;
            float w = attentionExp(pm[j] - top);
            cw[count] = w; ci[count] = j; count++;
            sl[depth] = pl[j] * w; sc[depth] = 1; depth++;
            while (depth >= 2 && sc[depth - 1] == sc[depth - 2]) { sl[depth - 2] = sl[depth - 2] + sl[depth - 1]; sc[depth - 2] *= 2; depth--; }
        }
        while (depth >= 2) { sl[depth - 2] = sl[depth - 2] + sl[depth - 1]; sc[depth - 2] += sc[depth - 1]; depth--; }
        live = count;
        denominator = count == 0 ? 1.0f : sl[0];
    }
    GroupMemoryBarrierWithGroupSync();
    if (t >= D2) return;
    uint count = live, out = (head * p.queries + row) * D2 + t;
    if (count == 0) { o[out] = 0u; return; }
    uint accBase = decode2AccBase(p);
    float2 sa[DEPTH];
    uint sc[DEPTH], depth = 0;
    for (uint j = 0; j < count; j++)
    {
        uint base = accBase + decode2Partial(p, row, head, ci[j]) * DMAX + 2 * t;
        float w = cw[j];
        sa[depth] = float2(partials[base] * w, partials[base + 1] * w); sc[depth] = 1; depth++;
        while (depth >= 2 && sc[depth - 1] == sc[depth - 2]) { sa[depth - 2] = sa[depth - 2] + sa[depth - 1]; sc[depth - 2] *= 2; depth--; }
    }
    while (depth >= 2) { sa[depth - 2] = sa[depth - 2] + sa[depth - 1]; sc[depth - 2] += sc[depth - 1]; depth--; }
    float l = denominator;
    o[out] = attnPack(sa[0].x / l, sa[0].y / l);
}
