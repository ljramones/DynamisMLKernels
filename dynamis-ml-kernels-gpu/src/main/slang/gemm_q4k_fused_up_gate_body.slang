// The fused up/gate kernel's block-assignment variants (Phase 3 item C, 2026-12-14): gemm_q4k_fused_up_gate's arithmetic
// with other groupings of its outputs. Built per grouping by gemm_q4k_fused_up_gate_{g2,g1c,g2c}.slang (and the test
// probes src/test/slang/ug_sums_*.slang); QuantizedGemm takes a grouping only under the paired mapping
// (dynamismlkernels.upgate.variant) and runs gemm_q4k_fused_up_gate otherwise. The shipped kernel's source is unchanged.
//
// The same bits as gemm_q4k_fused_up_gate at TPC = 32 (contract v2 C2.1 for each of the two projections, then the
// fused epilogue):
//  - each output's 32 threads (one subgroup) take the same units in the same order: thread t < 16 adds unit u = t + 32 s,
//    then thread t + 16's unit t + 16 + 32 s by a subgroup shuffle, so unit u goes to accumulator u % 16 in order; each
//    unit's term is the shipped kernel's, its loop copied unchanged (fma in order of k from 0, sum a in order of k, the
//    two scale products, the subtraction), for up and gate in one float2;
//  - the fixed tree at strides 8, 4, 2, 1 over the 16 accumulators, the same adds (lane < w adds lane + w's value),
//    through group memory with barriers (UG_SHUFFLE_TREE 0, as shipped) or by subgroup shuffles (1);
//  - the epilogue: up rounded to FP16, gate's SiLU in FP32 with the device's exp, their product rounded to FP16.
// What differs is the grouping only: UG_THREADS threads per group, so UG_THREADS / 32 consecutive outputs per group
// (the shipped kernel: 256 threads, 8 outputs, 1,792 groups), the grid N / (UG_THREADS / 32) groups in output order,
// and how many groups a core holds at once. A group of fewer outputs covers a narrower span of both weight matrices
// (2,048 bytes of codes and 256 of records per output in each). UG_TREE_ENTRIES > UG_THREADS sizes the group-memory
// tree's array beyond what the group uses (the tree reads and writes partial[lid] only), which caps the groups resident
// per core by group memory: fewer outputs in flight, so the weight reads in flight span a narrower address window
// (Phase 3 item C, part 1: the window decides the read bandwidth).
#include "quant_common.slang"

#ifndef UG_SHUFFLE_TREE
#define UG_SHUFFLE_TREE 1
#endif
#ifndef UG_TREE_ENTRIES
#define UG_TREE_ENTRIES UG_THREADS
#endif
// Test probes only (src/test/slang/ug_sums_*.slang): 1 stores each output's two FP32 sums instead of the epilogue, up at
// result[2 j] and gate at result[2 j + 1], for the strong equality check against C2.1's FP32 sums.
#ifndef UG_SUMS
#define UG_SUMS 0
#endif

[[vk::binding(0, 0)]] StructuredBuffer<uint4> activations;
[[vk::binding(1, 0)]] StructuredBuffer<uint4> upWeights;
[[vk::binding(2, 0)]] StructuredBuffer<uint4> gateWeights;
#if UG_SUMS
[[vk::binding(3, 0)]] RWStructuredBuffer<float> result;
#else
[[vk::binding(3, 0)]] RWStructuredBuffer<half> result;
#endif

static const uint K = 4096;
static const uint N = 14336;
static const uint PARAM_VECTORS = N * K / 32;  // 32 nibble codes per uint4
static const uint TPC = 32;   // threads per up/gate pair: the paired mapping
static const uint THREADS = UG_THREADS;
#if !UG_SHUFFLE_TREE
// one float2 per thread, or UG_TREE_ENTRIES of them (the residency cap)
groupshared float2 partial[UG_TREE_ENTRIES];
#endif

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
[numthreads(UG_THREADS, 1, 1)]
void UG_ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    // A fixed projection has one row of workgroups. Every lane takes this guard together.
    if (group.y != 0 || group.z != 0 || group.x >= N / (THREADS / TPC)) return;
    uint lid = local.x, lane = lid % TPC;
    uint column = group.x * (THREADS / TPC) + lid / TPC;
    // Accumulator `lane` (thread lane < 16 only)
    float2 acc = 0.0f;
    for (uint unit = lane; unit < K / 32; unit += TPC)
    {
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
        // K / 32 = 128 units, a multiple of 32: every thread has a unit at every step
        float2 next = float2(WaveReadLaneAt(term.x, (lane + 16) & 31), WaveReadLaneAt(term.y, (lane + 16) & 31));
        if (lane < 16) acc = (acc + term) + next;
    }
#if UG_SHUFFLE_TREE
    // The fixed tree over the 16 accumulators as subgroup shuffles: lane < w adds lane + w's value at w = 8, 4, 2, 1
    [ForceUnroll]
    for (uint w = 8; w > 0; w /= 2)
    {
        uint from = min(lane + w, 31u);
        float2 other = float2(WaveReadLaneAt(acc.x, from), WaveReadLaneAt(acc.y, from));
        if (lane < w) acc = acc + other;
    }
    float2 sums = acc;
#else
    // The fixed tree over the 16 accumulators (threads lane < 16)
    partial[lid] = acc;
    for (uint w = 8; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (lane < w) partial[lid] = partial[lid] + partial[lid + w];
    }
    GroupMemoryBarrierWithGroupSync();
    float2 sums = partial[lid];
#endif
    if (lane == 0)
    {
#if UG_SUMS
        result[2 * column] = sums.x;
        result[2 * column + 1] = sums.y;
#else
        // The separate up projection stores a half before the SiLU epilogue reads it.
        float roundedUp = float(half(sums.x));
        float gate = sums.y / (1.0f + exp(-sums.y));
        result[column] = half(gate * roundedUp);
#endif
    }
}
