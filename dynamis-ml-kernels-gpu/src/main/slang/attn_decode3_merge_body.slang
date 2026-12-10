// Derived contract v2 C2.4, D4 level 2 (Phase 2a W2): one group per (row, query head) over the 32 group partials of
// attn_decode3: M = max over the non-empty groups, weights exp(M_g - M), the pairwise tree in rounds over g (empty groups
// are identities, no addition); O = acc / l in FP16, or 0 when nothing was attended. Thread d takes dimension d (and the
// denominator). The entry file defines DMAX and ENTRY.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint GROUPS = 32;
static const uint THREADS = DMAX + 32;      // a thread per dimension, and one for the denominator (rounded up)
groupshared float gm[GROUPS];
groupshared float gw[GROUPS];
groupshared float result[DMAX + 1];

// The pairwise tree in rounds over 32 terms with identities (live == false), as five fixed rounds
void treeRound(inout float t[GROUPS], inout bool live[GROUPS], uint w)
{
    [ForceUnroll]
    for (uint i = 0; i < GROUPS; i += 2)
    {
        uint a = i * w, b = a + w;
        if (b >= GROUPS) break;
        if (live[a] && live[b]) t[a] = t[a] + t[b];
        else if (!live[a]) t[a] = t[b];
        live[a] = live[a] || live[b];
    }
}

float tree32(float t[GROUPS], bool live[GROUPS])
{
    treeRound(t, live, 1u);
    treeRound(t, live, 2u);
    treeRound(t, live, 4u);
    treeRound(t, live, 8u);
    treeRound(t, live, 16u);
    return t[0];
}

[shader("compute")]
[numthreads(THREADS, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint d = local.x, row = group.x, head = group.y;
    float negInf = asfloat(0xFF800000u);
    uint base = (row * p.heads + head) * GROUPS, accBase = 2u * p.queries * p.heads * GROUPS;
    if (d < GROUPS) gm[d] = partials[2 * (base + d)];
    GroupMemoryBarrierWithGroupSync();
    float top = negInf;
    [ForceUnroll] for (uint i = 0; i < GROUPS; i++) top = max(top, gm[i]);
    if (d < GROUPS) gw[d] = gm[d] == negInf ? 0.0f : attentionExp(gm[d] - top);
    GroupMemoryBarrierWithGroupSync();
    if (d <= DMAX && top != negInf)
    {
        float t[GROUPS];
        bool live[GROUPS];
        [ForceUnroll]
        for (uint i = 0; i < GROUPS; i++)
        {
            live[i] = gm[i] != negInf;
            float x = live[i] ? (d == DMAX ? partials[2 * (base + i) + 1] : partials[accBase + (base + i) * DMAX + d]) : 0.0f;
            t[i] = x * gw[i];
        }
        result[d] = tree32(t, live);
    }
    GroupMemoryBarrierWithGroupSync();
    if (d < DMAX / 2)
    {
        uint out = (head * p.queries + row) * (DMAX / 2) + d;
        o[out] = top == negInf ? 0u : attnPack(result[2 * d] / result[DMAX], result[2 * d + 1] / result[DMAX]);
    }
}
