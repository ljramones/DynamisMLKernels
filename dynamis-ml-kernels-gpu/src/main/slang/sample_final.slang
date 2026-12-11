// Sampler, stage 2: one group of 1024 threads per row turns stage 1's chunks into the row's token. Contract v2 (C2.7):
// Gumbel-max keyed on (seed, absolute position, token id), each row with its own draw (sample_common.slang).
// Sampler.reference is the CPU twin, bit for bit.
// - max: the chunks' maxima in a fixed tree (ties to the lower chunk, so the lowest index). Greedy stops here.
// - over the whole vocabulary: the chunks' largest keys (sample_gumbel.slang), ties to the lowest index.
// - over the k largest: the candidates, merged from the lists the merge rounds left (sample_merge.slang,
//   sample_tree.slang), sorted by logit then index; s_j = fl(l_j r); w_j = exp(fl(s_j - s_0)) (0 below -70); the
//   total and the running sum left to right, the cut at the first j whose running sum reaches fl(p W); then the
//   largest key fl(s_j + g) among positions 0..cut, ties to the lowest token id.
#include "sample_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> sortedV;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> sortedI;
[[vk::binding(2, 0)]] RWStructuredBuffer<uint4> info;
[[vk::binding(3, 0)]] RWStructuredBuffer<uint> tokens;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint4> draws;     // rows x 2
[[vk::binding(5, 0)]] RWStructuredBuffer<uint2> best;      // rows x chunks, for MODE_GUMBEL rows
[[vk::push_constant]] ConstantBuffer<SampleParams> p;

static const uint SLOTS = THREADS;
groupshared float sv[SLOTS];
groupshared uint si[SLOTS];
#include "sample_tree.slang"
groupshared float gMax, gS0;
groupshared uint gIdx, gLast;

uint pow2Above(uint x) { uint s = 1; while (s < x) s *= 2; return s; }

[shader("compute")]
[numthreads(1024, 1, 1)]
void sample_final(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint row = group.x, t = local.x, G = p.chunks, n = p.vocab;
    uint4 ci = t < G ? info[row * G + t] : uint4(asuint(dg_negative_infinity()), NONE, 0u, 0u);
    float mg = asfloat(ci.x);

    // the row's max over the chunks
    uint G2 = pow2Above(G);
    sv[t] = mg; si[t] = ci.y;
    for (uint w = G2 / 2; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (t < w && before(sv[t + w], si[t + w], sv[t], si[t])) { sv[t] = sv[t + w]; si[t] = si[t + w]; }
    }
    GroupMemoryBarrierWithGroupSync();
    if (t == 0) { gMax = sv[0]; gIdx = si[0] == NONE ? 0u : si[0]; }
    GroupMemoryBarrierWithGroupSync();
    float mx = gMax;
    uint argmax = gIdx;
    uint4 d0 = draws[2 * row], d1 = draws[2 * row + 1];
    if (d1.x == MODE_GREEDY || mx == dg_negative_infinity())
    {
        if (t == 0) tokens[row] = argmax;
        return;
    }

    if (d1.x == MODE_GUMBEL)
    {
        // the largest of the chunks' keys, ties to the lowest index
        uint2 b = t < G ? best[row * G + t] : uint2(asuint(dg_negative_infinity()), NONE);
        GroupMemoryBarrierWithGroupSync();
        sv[t] = asfloat(b.x); si[t] = b.y;
        for (uint w = G2 / 2; w > 0; w /= 2)
        {
            GroupMemoryBarrierWithGroupSync();
            if (t < w && before(sv[t + w], si[t + w], sv[t], si[t])) { sv[t] = sv[t + w]; si[t] = si[t + w]; }
        }
        GroupMemoryBarrierWithGroupSync();
        if (t == 0) tokens[row] = si[0];
        return;
    }

    // the candidates, sorted: the row's last lists after the merge rounds (sample_merge.slang), merged here (a power of
    // two of lists of c entries within 1024 slots). They hold the largest p.head; this row uses its own first k.
    uint k = min(p.head, n);
    uint c = min(k, p.stride), P = pow2Above(p.lists), slots = P * c;
    GroupMemoryBarrierWithGroupSync();
    LOAD_LISTS(sortedV, sortedI, row, p.lists, 0u, p.lists, p.stride, c, slots, t)
    mergeTree(t, c, slots);
    float cv = t < k ? sv[t] : dg_negative_infinity(); uint cix = t < k ? si[t] : NONE;
    GroupMemoryBarrierWithGroupSync();

    uint kr = d1.y == 0 ? min(n, THREADS) : min(d1.y, n);
    float r = asfloat(d0.w), topP = asfloat(d1.z);
    float sj = cv * r;
    if (t == 0) gS0 = sj;
    GroupMemoryBarrierWithGroupSync();
    sv[t] = t < kr ? drawWeight(sj - gS0) : 0.0f;
    GroupMemoryBarrierWithGroupSync();
    if (t == 0)
    {
        // the total and the running sum, left to right in sorted order
        uint cut = kr - 1;
        if (topP < 1.0f)
        {
            float total = 0.0f;
            for (uint j = 0; j < kr; j++) total = total + sv[j];
            float target = topP * total, run = 0.0f;
            for (uint j = 0; j < kr; j++) { run = run + sv[j]; if (run >= target) { cut = j; break; } }
        }
        gLast = cut;
    }
    GroupMemoryBarrierWithGroupSync();
    uint last = gLast;
    bool inside = t <= last;
    float key = inside ? sj + gumbel(d0.x, d0.y, d0.z, cix) : dg_negative_infinity();
    GroupMemoryBarrierWithGroupSync();
    sv[t] = key; si[t] = inside ? cix : NONE;
    // the largest key, ties to the lowest token id
    for (uint w = THREADS / 2; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (t < w && before(sv[t + w], si[t + w], sv[t], si[t])) { sv[t] = sv[t + w]; si[t] = si[t + w]; }
    }
    GroupMemoryBarrierWithGroupSync();
    if (t == 0) tokens[row] = si[0];
}
