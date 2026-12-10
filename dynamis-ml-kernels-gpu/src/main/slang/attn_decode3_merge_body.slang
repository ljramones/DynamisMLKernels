// Contract v2 C2.4, level 2 (Phase 2a W2): one group per (row, query head) over the 32 workgroup partials of
// attn_decode3; lane g holds workgroup g. M = max M_g; w_g = exp(M_g - M); S = T32(fl(S_g w_g)); r = S == 0 ? 0 :
// fl(1 / S); O = fl(T32(fl(O_g w_g)) r) in FP16. T32 is the 32-lane tree at strides 16 .. 1 (an xor butterfly). Four
// SIMD groups split the dimensions. The entry file defines DMAX and ENTRY. Needs 32-wide subgroups.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint NWG = 32;
groupshared float result[DMAX];

float decodeExp(float x) { return x < -70.0f ? 0.0f : attentionExp(x); }
float bfly32(float x, uint lane)
{
    x = x + WaveReadLaneAt(x, lane ^ 16u);
    x = x + WaveReadLaneAt(x, lane ^ 8u);
    x = x + WaveReadLaneAt(x, lane ^ 4u);
    x = x + WaveReadLaneAt(x, lane ^ 2u);
    x = x + WaveReadLaneAt(x, lane ^ 1u);
    return x;
}

[shader("compute")]
[numthreads(128, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint tid = local.x, lane = tid % 32, sg = tid / 32, row = group.x, head = group.y;
    uint base = (row * p.heads + head) * NWG, accBase = 2u * p.queries * p.heads * NWG;
    float mg = partials[2 * (base + lane)], sgv = partials[2 * (base + lane) + 1];
    float m = WaveActiveMax(mg), w = decodeExp(mg - m);
    float s = bfly32(sgv * w, lane), r = s == 0.0f ? 0.0f : 1.0f / s;
    for (uint d = sg; d < DMAX; d += 4)
    {
        float t = bfly32(partials[accBase + (base + lane) * DMAX + d] * w, lane);
        if (lane == 0) result[d] = t * r;
    }
    GroupMemoryBarrierWithGroupSync();
    if (tid < DMAX / 2) o[(head * p.queries + row) * (DMAX / 2) + tid] = attnPack(result[2 * tid], result[2 * tid + 1]);
}
