// Sampler, stage 1 for rows drawn over the whole vocabulary (contract v2, C2.7): one group of 1024 threads per chunk of
// 1024 logits (group (c, row)) writes the chunk's largest key fl(fl(l r) + g(seed, position, j)), ties to the lowest
// index. A max is exact in any order, so stage 2's reduction over the chunks gives the same token on every device.
// When no row of the dispatch is restricted, it is the only stage 1 and also writes the chunk's max and first index
// (as sample_chunks.slang does); rows of other modes stop there.
#include "sample_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> logits;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint4> draws;     // rows x 2 (sample_common.slang)
[[vk::binding(2, 0)]] RWStructuredBuffer<uint2> best;      // rows x chunks: (key bits, index)
[[vk::binding(3, 0)]] RWStructuredBuffer<uint4> info;      // rows x chunks: (max, index, 0, 0), unless restricted
[[vk::push_constant]] ConstantBuffer<SampleParams> p;

groupshared float sv[THREADS];
groupshared uint si[THREADS];

[shader("compute")]
[numthreads(1024, 1, 1)]
void sample_gumbel(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint c = group.x, row = group.y, t = local.x;
    uint4 d0 = draws[2 * row], d1 = draws[2 * row + 1];
    uint j = c * CHUNK + t;
    bool valid = j < p.vocab;
    float v = valid ? sanitize(logits[row * p.ldl + j]) : dg_negative_infinity();
    uint idx = valid ? j : NONE;
    if (p.restricted == 0)   // uniform: the chunk's max, ties to the lowest index
    {
        sv[t] = v; si[t] = idx;
        [ForceUnroll]
        for (uint w = THREADS / 2; w > 0; w /= 2)
        {
            GroupMemoryBarrierWithGroupSync();
            if (t < w && before(sv[t + w], si[t + w], sv[t], si[t])) { sv[t] = sv[t + w]; si[t] = si[t + w]; }
        }
        GroupMemoryBarrierWithGroupSync();
        if (t == 0) info[row * p.chunks + c] = uint4(asuint(sv[0]), si[0], 0u, 0u);
        GroupMemoryBarrierWithGroupSync();
    }
    if (d1.x != MODE_GUMBEL) return;   // uniform across the group
    sv[t] = valid ? drawKey(v, d0, j) : dg_negative_infinity();
    si[t] = idx;
    [ForceUnroll]
    for (uint w = THREADS / 2; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (t < w && before(sv[t + w], si[t + w], sv[t], si[t])) { sv[t] = sv[t + w]; si[t] = si[t + w]; }
    }
    GroupMemoryBarrierWithGroupSync();
    if (t == 0) best[row * p.chunks + c] = uint2(asuint(sv[0]), si[0]);
}
