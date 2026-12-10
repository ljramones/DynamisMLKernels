// Contract v2 C2.4, the merge (Phase 2a W2): one group per (row, query head). The row's partitions 0 .. P - 1 (its own
// plan) merge in the pairwise tree over the partition index, in rounds; merging with an empty partial (m = -infinity)
// returns the other unchanged; otherwise M = max(ma, mb), l = la exp(ma - M) + lb exp(mb - M), acc likewise.
// O = acc / l in FP16.
// The rounds' tree is computed as a binary counter, which builds the same tree with a stack of at most 8: push the
// partitions left to right, merging the top two whenever they cover equally many partitions (complete power-of-two
// blocks), then merge what is left from the top down. Thread 0 runs it on (m, l) and records each merge's factors; each
// thread then replays the same merges on its dimension pair. The entry file defines DMAX and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;          // [heads][queries][headDim] FP16
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint THREADS = 128;
static const uint PMAX = 128;     // C2.4 allows at most 128 partitions
static const uint DEPTH = 8;      // stack entries: log2(PMAX) + 1
static const uint D2 = DMAX / 2;

groupshared float mergeA[PMAX];   // per merge, in order: the factors on its left and right inputs
groupshared float mergeB[PMAX];
groupshared uint mergeKind[PMAX]; // 0 both, 1 left only (right empty), 2 right only (left empty)
groupshared uint mergeCount;
groupshared float finalL;

// One merge of (m, l) pairs; records its kind and factors as merge number `index`
void mergeMl(inout float ma, inout float la, float mb, float lb, uint index)
{
    float negInf = asfloat(0xFF800000u);
    if (ma == negInf) { mergeKind[index] = 2; ma = mb; la = lb; return; }
    if (mb == negInf) { mergeKind[index] = 1; return; }
    float mm = max(ma, mb), ea = attentionExp(ma - mm), eb = attentionExp(mb - mm);
    mergeKind[index] = 0; mergeA[index] = ea; mergeB[index] = eb;
    la = la * ea + lb * eb;
    ma = mm;
}

// The same merge of one accumulator pair, by its recorded kind and factors
float2 mergeAcc(float2 a, float2 b, uint index)
{
    uint kind = mergeKind[index];
    if (kind == 2) return b;
    if (kind == 1) return a;
    return float2(a.x * mergeA[index] + b.x * mergeB[index], a.y * mergeA[index] + b.y * mergeB[index]);
}

[shader("compute")]
[numthreads(128, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint t = local.x, row = group.x, head = group.y;
    uint n = decode2Keys(p, row), size = decode2PartSize(p, n), parts = (n + size - 1) / size;
    if (t == 0)
    {
        float sm[DEPTH], sl[DEPTH];
        uint sc[DEPTH];      // partitions each stack entry covers
        uint top = 0, merges = 0;
        for (uint j = 0; j < parts; j++)
        {
            uint i = decode2Partial(p, row, head, j);
            sm[top] = partials[2 * i]; sl[top] = partials[2 * i + 1]; sc[top] = 1; top++;
            while (top >= 2 && sc[top - 1] == sc[top - 2])
            {
                mergeMl(sm[top - 2], sl[top - 2], sm[top - 1], sl[top - 1], merges++);
                sc[top - 2] *= 2; top--;
            }
        }
        while (top >= 2)
        {
            mergeMl(sm[top - 2], sl[top - 2], sm[top - 1], sl[top - 1], merges++);
            sc[top - 2] += sc[top - 1]; top--;
        }
        finalL = sl[0];
        mergeCount = merges;
    }
    GroupMemoryBarrierWithGroupSync();
    if (t >= D2) return;
    // this thread's dimensions 2t and 2t + 1, through the same merges in the same order
    uint accBase = decode2AccBase(p);
    float2 sa[DEPTH];
    uint sc[DEPTH];
    uint top = 0, merges = 0;
    for (uint j = 0; j < parts; j++)
    {
        uint base = accBase + decode2Partial(p, row, head, j) * DMAX + 2 * t;
        sa[top] = float2(partials[base], partials[base + 1]); sc[top] = 1; top++;
        while (top >= 2 && sc[top - 1] == sc[top - 2])
        {
            sa[top - 2] = mergeAcc(sa[top - 2], sa[top - 1], merges++);
            sc[top - 2] *= 2; top--;
        }
    }
    while (top >= 2)
    {
        sa[top - 2] = mergeAcc(sa[top - 2], sa[top - 1], merges++);
        sc[top - 2] += sc[top - 1]; top--;
    }
    float l = finalL;
    o[(head * p.queries + row) * D2 + t] = attnPack(sa[0].x / l, sa[0].y / l);
}
