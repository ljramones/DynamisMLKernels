// One real-checkpoint decode row. Each set of TPC threads computes one up/gate pair in the SKINNY order (contract v2
// C2.1: unit u to accumulator u % 16, each in order, then a fixed tree at strides 8, 4, 2, 1; TPC = 8 holds
// accumulators t and t + 8 in thread t and adds them first; TPC = 32, paired, holds accumulator t in thread t < 16 and
// takes thread t + 16's term of the next unit by a subgroup shuffle). Both components use the same FP16 inputs.
#include "quant_common.slang"

[[vk::binding(0, 0)]] StructuredBuffer<uint4> activations;
[[vk::binding(1, 0)]] StructuredBuffer<uint4> upWeights;
[[vk::binding(2, 0)]] StructuredBuffer<uint4> gateWeights;
[[vk::binding(3, 0)]] RWStructuredBuffer<half> result;

static const uint K = 4096;
static const uint N = 14336;
static const uint PARAM_VECTORS = N * K / 32;  // 32 nibble codes per uint4
static const uint ACCUMULATORS = 16;
// Threads per up/gate pair: 16, 8 or 32 (paired); result-preserving, chosen by speed
[vk::constant_id(4)] const uint TPC = 16;
// TPC = 32 only: 1 shuffles a step's terms at the start of the next step and adds them at its end (same order)
[vk::constant_id(5)] const uint PIPE = 0;
static const uint THREADS = 256;
groupshared float2 partial[THREADS];

// The same two six-bit scale codes as kScale(QF_Q4K), taken from one aligned
// 16-byte parameter record (one per 256 weights, eight 32-weight sub-blocks).
float2 subblockScale(uint4 p, uint subblock)
{
    uint shift = 8 * (subblock & 3);
    uint a = p.y >> shift, b = p.z >> shift, c = p.w >> shift;
    uint sc = subblock < 4 ? a & 63 : (c & 15) | (((a >> 6) & 3) << 4);
    uint mn = subblock < 4 ? b & 63 : ((c >> 4) & 15) | (((b >> 6) & 3) << 4);
    return float2(qF16ToF32(p.x) * float(sc), qF16ToF32(p.x >> 16) * float(mn));
}

[shader("compute")]
[numthreads(256, 1, 1)]
void gemm_q4k_fused_up_gate(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    // A fixed projection has one row of workgroups. Every lane takes this guard together.
    if (group.y != 0 || group.z != 0 || group.x >= N / (THREADS / TPC)) return;
    uint lid = local.x, lane = lid % TPC;
    uint column = group.x * (THREADS / TPC) + lid / TPC;
    float2 acc = 0.0f, acc8 = 0.0f;
    bool pipelined = TPC == 32 && PIPE != 0;
    float2 prev = 0.0f, other = 0.0f;
    for (uint unit = lane; unit < K / 32; unit += TPC)
    {
        if (pipelined && unit >= TPC) other = float2(WaveReadLaneAt(prev.x, (lane + 16) & 31), WaveReadLaneAt(prev.y, (lane + 16) & 31));
        uint address = column * (K / 32) + unit;
        uint4 upCodes = upWeights[address], gateCodes = gateWeights[address];
        uint params = PARAM_VECTORS + address / 8;
        float2 upScale = subblockScale(upWeights[params], unit % 8);
        float2 gateScale = subblockScale(gateWeights[params], unit % 8);
        float2 dotPair = 0.0f;
        float sumA = 0.0f;
        [ForceUnroll]
        for (uint chunk = 0; chunk < 4; chunk++)
        {
            uint4 av = activations[unit * 4 + chunk];
            uint2 codes = uint2(upCodes[chunk], gateCodes[chunk]);
            [ForceUnroll]
            for (uint i = 0; i < 8; i++)
            {
                float value = qF16ToF32(av[i / 2] >> (16 * (i % 2)));
                sumA = sumA + value;
                dotPair = fma(float2(value), float2((codes >> (4 * i)) & 15), dotPair);
            }
        }
        float2 scaled = float2(upScale.x, gateScale.x) * dotPair;
        float2 correction = float2(upScale.y, gateScale.y) * sumA;
        float2 term = scaled - correction;
        if (pipelined)
        {
            if (unit >= TPC && lane < 16) acc = (acc + prev) + other;
            prev = term;
        }
        else if (TPC == 32)
        {
            // K / 32 = 128 units, a multiple of 32: every thread has a unit at every step
            float2 next = float2(WaveReadLaneAt(term.x, (lane + 16) & 31), WaveReadLaneAt(term.y, (lane + 16) & 31));
            if (lane < 16) acc = (acc + term) + next;
        }
        else if ((unit % ACCUMULATORS) >= TPC) acc8 = acc8 + term;
        else acc = acc + term;
    }
    if (pipelined)
    {
        other = float2(WaveReadLaneAt(prev.x, (lane + 16) & 31), WaveReadLaneAt(prev.y, (lane + 16) & 31));
        if (lane < 16) acc = (acc + prev) + other;
    }
    // The tree's stride-8 step: within the thread when TPC = 8, else across threads below
    partial[lid] = TPC == 8 ? acc + acc8 : acc;
    for (uint w = (TPC == 32 ? 16 : TPC) / 2; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (lane < w) partial[lid] = partial[lid] + partial[lid + w];
    }
    GroupMemoryBarrierWithGroupSync();
    if (lane == 0)
    {
        float2 sums = partial[lid];
        // The separate up projection stores a half before the SiLU epilogue reads it.
        float roundedUp = float(half(sums.x));
        float gate = sums.y / (1.0f + exp(-sums.y));
        result[column] = half(gate * roundedUp);
    }
}
