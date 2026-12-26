// Contract v2 C2.4, the merge (Phase 2a W2): one group per (row, query head). The row's partitions 0 .. P - 1 (its own
// plan) merge in a pairwise tree over the partition index, in rounds; merging with an empty partial (m = -infinity)
// returns the other unchanged; otherwise M = max(ma, mb), l = la exp(ma - M) + lb exp(mb - M), acc likewise.
// O = acc / l in FP16. Thread 0 computes the tree's (m, l) and each merge's factors; every thread then runs the same
// tree on its dimension pair. The entry file defines DMAX and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;          // [heads][queries][headDim] FP16
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint THREADS = 128;
static const uint PMAX = 32;      // C2.4's table gives at most 32 partitions
static const uint D2 = DMAX / 2;

groupshared float mergeA[PMAX];   // per merge, in tree order: the factors on its left and right inputs
groupshared float mergeB[PMAX];
groupshared uint mergeKind[PMAX]; // 0 both, 1 left only (right empty), 2 right only (left empty)
groupshared float finalL;

[shader("compute")]
[numthreads(128, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, row = group.x, head = group.y;
    uint n = decode2Keys(p, row), parts = (n + decode2PartSize(n) - 1) / decode2PartSize(n);
    if (t == 0)
    {
        float m[PMAX], l[PMAX];
        for (uint j = 0; j < parts; j++)
        {
            uint i = decode2Partial(p, row, head, j);
            m[j] = partials[2 * i];
            l[j] = partials[2 * i + 1];
        }
        uint count = parts, merge = 0;
        while (count > 1)
        {
            uint next = 0;
            for (uint j = 0; j < count; j += 2)
            {
                if (j + 1 < count)
                {
                    float ma = m[j], mb = m[j + 1];
                    if (ma == asfloat(0xFF800000u)) { mergeKind[merge] = 2; m[next] = mb; l[next] = l[j + 1]; }
                    else if (mb == asfloat(0xFF800000u)) { mergeKind[merge] = 1; m[next] = ma; l[next] = l[j]; }
                    else
                    {
                        float mm = max(ma, mb), ea = attentionExp(ma - mm), eb = attentionExp(mb - mm);
                        mergeKind[merge] = 0; mergeA[merge] = ea; mergeB[merge] = eb;
                        m[next] = mm;
                        l[next] = l[j] * ea + l[j + 1] * eb;
                    }
                    merge++;
                }
                else { m[next] = m[j]; l[next] = l[j]; }
                next++;
            }
            count = next;
        }
        finalL = l[0];
    }
    GroupMemoryBarrierWithGroupSync();
    if (t >= D2) return;
    // this thread's dimensions 2t and 2t + 1, through the same tree
    uint accBase = decode2AccBase(p);
    float lo[PMAX], hi[PMAX];
    for (uint j = 0; j < parts; j++)
    {
        uint base = accBase + decode2Partial(p, row, head, j) * DMAX + 2 * t;
        lo[j] = partials[base];
        hi[j] = partials[base + 1];
    }
    uint count = parts, merge = 0;
    while (count > 1)
    {
        uint next = 0;
        for (uint j = 0; j < count; j += 2)
        {
            if (j + 1 < count)
            {
                uint kind = mergeKind[merge];
                if (kind == 2) { lo[next] = lo[j + 1]; hi[next] = hi[j + 1]; }
                else if (kind == 1) { lo[next] = lo[j]; hi[next] = hi[j]; }
                else
                {
                    float ea = mergeA[merge], eb = mergeB[merge];
                    lo[next] = lo[j] * ea + lo[j + 1] * eb;
                    hi[next] = hi[j] * ea + hi[j + 1] * eb;
                }
                merge++;
            }
            else { lo[next] = lo[j]; hi[next] = hi[j]; }
            next++;
        }
        count = next;
    }
    float l = finalL;
    o[(head * p.queries + row) * D2 + t] = attnPack(lo[0] / l, hi[0] / l);
}
