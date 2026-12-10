// Contract v2 C2.4, levels 1 and 2 of the portable kernels (Phase 2a W2): one workgroup of 32 threads per (row, query
// head), thread g on stream group g. Level 1: the group's NSG streams t = g NSG + s in rounds r = NSG/2 .. 1, stream s
// with s + r: Mx = max, ms0 = exp(M0 - Mx), ms1 = exp(M1 - Mx), S = fl(S0 ms0) + fl(S1 ms1), O likewise (in place).
// Level 2 over the 32 groups: M = max M_g; w_g = exp(M_g - M); S = T32(fl(S_g w_g)); r = S == 0 ? 0 : fl(1 / S);
// O = fl(T32(fl(O_g w_g)) r) in FP16, T32 the 32-term tree at strides 16 .. 1. The entry defines DMAX and ENTRY.
#include "attn_decode3p_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<float> partials;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> o;
[[vk::push_constant]] ConstantBuffer<DecodePParams> p;

groupshared float groupM[32], groupW[32], groupS[32];

[shader("compute")]
[numthreads(32, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint g = local.x, row = group.x, head = group.y;
    uint nsg = decodePSubStreams(decodePKeys(p, row)), acc = decodePAccBase(p);
    uint first = decodePSlot(p, row, head, g * nsg);

    // level 1 within group g, in place in stream slot g NSG
    float m[4], s[4];
    [ForceUnroll] for (uint i = 0; i < 4; i++) { m[i] = i < nsg ? partials[2 * (first + i)] : 0.0f; s[i] = i < nsg ? partials[2 * (first + i) + 1] : 0.0f; }
    for (uint r = nsg / 2; r > 0; r /= 2)
    {
        for (uint s0 = 0; s0 < r; s0++)
        {
            uint a = s0, z = s0 + r;
            float mx = max(m[a], m[z]), e0 = decodePExp(m[a] - mx), e1 = decodePExp(m[z] - mx);
            s[a] = s[a] * e0 + s[z] * e1;
            for (uint d = 0; d < DMAX; d++)
            {
                uint oa = acc + (first + a) * DMAX + d, oz = acc + (first + z) * DMAX + d;
                partials[oa] = partials[oa] * e0 + partials[oz] * e1;
            }
            m[a] = mx;
        }
    }
    groupM[g] = m[0];
    groupS[g] = s[0];
    AllMemoryBarrierWithGroupSync();   // every group's level-1 O is in device memory

    // level 2 across the 32 groups
    float top = groupM[0];
    [ForceUnroll] for (uint j = 1; j < 32; j++) top = max(top, groupM[j]);
    float w = decodePExp(groupM[g] - top);
    groupW[g] = w;
    groupS[g] = groupS[g] * w;
    GroupMemoryBarrierWithGroupSync();
    float terms[32];
    [ForceUnroll] for (uint j = 0; j < 32; j++) terms[j] = groupS[j];
    float total = decodePTree32(terms), rcp = total == 0.0f ? 0.0f : 1.0f / total;
    for (uint pair = g; pair < DMAX / 2; pair += 32)
    {
        float out[2];
        [ForceUnroll]
        for (uint e = 0; e < 2; e++)
        {
            uint d = 2 * pair + e;
            [ForceUnroll] for (uint j = 0; j < 32; j++) terms[j] = partials[acc + decodePSlot(p, row, head, j * nsg) * DMAX + d] * groupW[j];
            out[e] = decodePTree32(terms) * rcp;
        }
        o[(head * p.queries + row) * (DMAX / 2) + pair] = attnPack(out[0], out[1]);
    }
}
