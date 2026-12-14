// TPC threads per output, in the SKINNY order (contract v2 C2.1): unit u goes to accumulator u % 16, each accumulator
// takes its units in order, then a fixed FP32 tree at strides 8, 4, 2, 1. TPC = 32 (paired, the default) holds
// accumulator t in thread t < 16: threads t and t + 16 compute the terms of units b + t and b + t + 16 of each step of
// 32 units, and thread t adds both in unit order (0.1.x's loads). TPC = 16 holds one accumulator per thread. Same bits
// in either mapping.
// Down adds the FP16 residual. K/V write the plain FP16 projection result.
// KV_FOLD (Phase 3, 2026-12-14; gemm_q#k_kv_fold, QuantizedGemm.encodeRopeKv): the RoPE + KV-write fold on the K/V
// projection. Instead of the output, the row's FP16 result goes into the paged cache: FOLD_VALUES 0 (keys) rotates pair
// (2i, 2i + 1) of each head as rope_body does and stores the rotated halves at kv_write's slot of the K pool; 1 (values)
// stores the halves at the V pool's slot. Rows 2i and 2i + 1 are in the same group, in different column sets: lane 0 of
// each shares its result through group memory (one barrier), and each row stores its own half. rope's table check
// (DG_ERROR_INDEX, index 0) and kv_write's guard and finiteness check (one report per word, by the even row).
#if defined(KV_PROJECTION) && FORMAT == 4
[[vk::binding(0,0)]] StructuredBuffer<uint> activations;
[[vk::binding(1,0)]] ByteAddressBuffer weights;
#if defined(KV_FOLD)
#define FOLD_POSITIONS 2
#define FOLD_TABLE 3
#define FOLD_POOL 4
#define FOLD_PAGES 5
#define FOLD_ERRORS 6
#else
[[vk::binding(2,0)]] RWStructuredBuffer<half> output;
#endif
#else
[[vk::binding(0,0)]] StructuredBuffer<uint4> activations;
[[vk::binding(1,0)]] StructuredBuffer<uint4> packedVectors;
#if FORMAT == 6
[[vk::binding(2,0)]] ByteAddressBuffer weights;
#if defined(KV_FOLD)
#define FOLD_POSITIONS 3
#define FOLD_TABLE 4
#define FOLD_POOL 5
#define FOLD_PAGES 6
#define FOLD_ERRORS 7
#elif defined(KV_PROJECTION)
[[vk::binding(3,0)]] RWStructuredBuffer<half> output;
#else
[[vk::binding(3,0)]] StructuredBuffer<half> residual;
[[vk::binding(4,0)]] RWStructuredBuffer<half> output;
#endif
#else
[[vk::binding(2,0)]] StructuredBuffer<half> residual;
[[vk::binding(3,0)]] RWStructuredBuffer<half> output;
#endif
#endif

#if defined(KV_FOLD)
#include "dynamis/kit.slang"
// The fold's operands (Metal numbers buffers in declaration order): rope's positions and table, the K or V pool (as
// halves), kv_write's page table and the error report
[[vk::binding(FOLD_POSITIONS, 0)]] StructuredBuffer<uint> positions;
[[vk::binding(FOLD_TABLE, 0)]] StructuredBuffer<float2> ropeTable;
[[vk::binding(FOLD_POOL, 0)]] RWStructuredBuffer<half> pool;
[[vk::binding(FOLD_PAGES, 0)]] StructuredBuffer<uint> pageTable;
[[vk::binding(FOLD_ERRORS, 0)]] RWStructuredBuffer<uint> errors;
struct KvFoldParams
{
    uint headDim;
    uint pageSize;
    uint position;        // the KV slot's position (kv_write's position)
    uint reservedTokens;  // the sequence's reserved tokens (kv_write's guard)
    uint tablePositions;  // rows of the RoPE table (rope's bound)
};
[[vk::push_constant]] ConstantBuffer<KvFoldParams> p;
// 0: keys, rotated into the K pool; 1: values, into the V pool
[vk::constant_id(5)] const uint FOLD_VALUES = 0;
static const uint KV_NONFINITE_KEY = 0x10u;    // PagedKvCache.NONFINITE_KEY, with DG_ERROR_NONFINITE
static const uint KV_NONFINITE_VALUE = 0x20u;  // PagedKvCache.NONFINITE_VALUE, with DG_ERROR_NONFINITE
#endif

#if defined(KV_PROJECTION)
static const uint K = 4096, N = 1024, UNITS = K / 32;
#else
static const uint K = 14336, N = 4096, UNITS = K / 32;
#endif
static const uint LOW_BYTES = N * K / 2;
static const uint PARAM_BYTES_AT = LOW_BYTES + (FORMAT == 6 ? N * K / 4 : 0);
static const uint SIMD_WIDTH = 32, GROUP_THREADS = 64;
// Threads per output: 32 (paired) or 16; result-preserving
[vk::constant_id(4)] const uint TPC = 16;

float readHalf(uint x) { return f16tof32(x & 65535); }

#if defined(KV_FOLD)
// Each row's FP16 result, widened, for its pair partner (at most 4 rows per group: TPC = 16)
groupshared float pairValues[GROUP_THREADS / 16];

bool halfNonfinite(half h) { return !dg_is_finite(float(h)); }

// The fold's operands that don't depend on the sums, read before the main loop so that their latency hides under it:
// rope's position and the table's (cos, sin) for the row's pair (keys), and the row's KV slot (kv_write's address, in halves)
struct FoldOperands
{
    uint position;
    float2 cs;
    uint at;
};

FoldOperands foldOperands(uint row)
{
    FoldOperands o;
    uint h = row / p.headDim, e = row % p.headDim, pos = p.position;
    o.position = positions[0];
    o.cs = float2(0.0f, 0.0f);
    o.at = 0;
    if (FOLD_VALUES == 0 && o.position < p.tablePositions) o.cs = ropeTable[o.position * (p.headDim / 2) + e / 2];
    if (pos < p.reservedTokens) o.at = ((pageTable[pos / p.pageSize] * (N / p.headDim) + h) * p.pageSize + pos % p.pageSize) * p.headDim + e;
    return o;
}

// Row `row` (its FP16 result `own`; a and b the widened results of rows 2i and 2i + 1) into the cache (header)
void foldRow(uint row, half own, float a, float b, FoldOperands o)
{
    bool even = (row & 1u) == 0u;
    uint pos = p.position;
    if (FOLD_VALUES == 0)
    {
        if (o.position >= p.tablePositions)
        {
            if (row == 0) dg_report_error(errors, DG_ERROR_INDEX, 0u);
            return;
        }
        // rope_body: two products and an unfused add each, from the table's (cos, sin) of pair e / 2
        float2 cs = o.cs;
        float sn = cs.y;
        half y0 = half(a * cs.x - b * sn);
        half y1 = half(a * sn + b * cs.x);
        if (pos >= p.reservedTokens) return;
        uint at = o.at;
        pool[at] = even ? y0 : y1;
        if (even && (halfNonfinite(y0) || halfNonfinite(y1))) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_KEY, pos);
    }
    else
    {
        if (pos >= p.reservedTokens) return;
        uint at = o.at;
        pool[at] = own;
        if (even && (!dg_is_finite(a) || !dg_is_finite(b))) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_VALUE, pos);
    }
}
#endif

#if defined(KV_PROJECTION) && FORMAT == 4
uint4 activationWords(uint chunk) {
    uint word = chunk * 4;
    return uint4(activations[word], activations[word+1], activations[word+2], activations[word+3]);
}
uint4 packedWords(uint byteAddress) {
    return uint4(weights.Load(byteAddress), weights.Load(byteAddress+4),
                 weights.Load(byteAddress+8), weights.Load(byteAddress+12));
}
#endif

float activationSum8(uint4 av, float sum) {
    [ForceUnroll]
    for (uint pair=0; pair<4; ++pair) {
        sum = sum + readHalf(av[pair]);
        sum = sum + readHalf(av[pair] >> 16);
    }
    return sum;
}
float dot8(uint4 av, uint low, uint high, float sum) {
    [ForceUnroll]
    for (uint t=0; t<8; ++t) {
        uint code = (low >> (4*t)) & 15;
        float value = readHalf(av[t >> 1] >> (16*(t & 1)));
#if FORMAT == 6
        int q = int(code | (((high >> (2*t)) & 3) << 4)) - 32;
#else
        int q = int(code);
#endif
        sum = fma(value, float(q), sum);
    }
    return sum;
}

// A unit's terms (Q6K: its two sub-blocks'; Q4K: one, y unused), added to an accumulator in turn by addUnit
float2 unitTerms(uint row, uint unit, uint4 a0, uint4 a1, uint4 a2, uint4 a3, float sumA) {
    uint address = row*UNITS + unit;
#if defined(KV_PROJECTION) && FORMAT == 4
    uint4 low = packedWords(16*address);
#else
    uint4 low = packedVectors[address];
#endif
    uint block = address / 8;
    uint sub = unit & 7;
#if FORMAT == 6
    uint2 high = weights.Load2(LOW_BYTES + 8*address);
    uint base = PARAM_BYTES_AT + 20*block;
    uint scales = weights.Load(base + 4 + (sub/2)*4) >> ((sub & 1)*16);
    int scale0 = int(scales << 24) >> 24;
    int scale1 = int(scales << 16) >> 24;
    float d = readHalf(weights.Load(base));
    float s0 = dot8(a0, low.x, high.x, 0.0f);
    s0 = dot8(a1, low.y, high.x >> 16, s0);
    float s1 = dot8(a2, low.z, high.y, 0.0f);
    s1 = dot8(a3, low.w, high.y >> 16, s1);
    float first = (d * float(scale0)) * s0;
    float second = (d * float(scale1)) * s1;
    return float2(first, second);
#else
#if defined(KV_PROJECTION) && FORMAT == 4
    uint4 param = packedWords(PARAM_BYTES_AT + block*16);
#else
    uint4 param = packedVectors[PARAM_BYTES_AT / 16 + block];
#endif
    uint shift = 8*(sub & 3);
    uint s = (param.y >> shift) & 255, m = (param.z >> shift) & 255, sm = (param.w >> shift) & 255;
    uint sc = sub < 4 ? (s & 63) : (sm & 15) | ((s >> 6) << 4);
    uint mn = sub < 4 ? (m & 63) : (sm >> 4) | ((m >> 6) << 4);
    float d = readHalf(param.x) * float(sc);
    float minimum = readHalf(param.x >> 16) * float(mn);
    float s0 = dot8(a0, low.x, 0, 0.0f);
    s0 = dot8(a1, low.y, 0, s0);
    s0 = dot8(a2, low.z, 0, s0);
    s0 = dot8(a3, low.w, 0, s0);
    return float2((d * s0) - (minimum * sumA), 0.0f);
#endif
}

float addUnit(float acc, float2 t) {
#if FORMAT == 6
    return (acc + t.x) + t.y;
#else
    return acc + t.x;
#endif
}

[shader("compute")]
[numthreads(64,1,1)]
void ENTRY(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
    // A replay can request more groups than this fixed matrix occupies.
    if (group.x >= N / (GROUP_THREADS / TPC) || group.y != 0 || group.z != 0) return;
    uint lane = thread.x % TPC;
    uint row = group.x * (GROUP_THREADS / TPC) + thread.x / TPC;
#if defined(KV_FOLD)
    FoldOperands fold = foldOperands(row);
#endif
    // Accumulator `lane` (TPC = 32: thread lane < 16 only)
    float acc = 0.0f;
    for (uint unit=lane; unit<UNITS; unit+=TPC) {
#if defined(KV_PROJECTION) && FORMAT == 4
        uint4 a0 = activationWords(4*unit), a1 = activationWords(4*unit+1), a2 = activationWords(4*unit+2), a3 = activationWords(4*unit+3);
#else
        uint4 a0 = activations[4*unit], a1 = activations[4*unit+1], a2 = activations[4*unit+2], a3 = activations[4*unit+3];
#endif
        float sumA = 0.0f;
#if FORMAT == 4
        sumA = activationSum8(a0, sumA);
        sumA = activationSum8(a1, sumA);
        sumA = activationSum8(a2, sumA);
        sumA = activationSum8(a3, sumA);
#endif
        float2 t = unitTerms(row, unit, a0, a1, a2, a3, sumA);
        if (TPC == 32) {
            // UNITS is a multiple of 32: every thread has a unit at every step
            float2 other = float2(WaveReadLaneAt(t.x, (lane + 16) & 31), WaveReadLaneAt(t.y, (lane + 16) & 31));
            if (lane < 16) acc = addUnit(addUnit(acc, t), other);
        }
        else acc = addUnit(acc, t);
    }
    // The tree over the 16 accumulators (threads lane < 16); thread t < w ends each step with its node (threads past
    // it hold values that are never read)
    uint base = (thread.x & (SIMD_WIDTH - 1)) - lane;
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 8) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 4) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 2) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 1) & 15));
#if defined(KV_FOLD)
    // rows 2i and 2i + 1: column sets slot and slot ^ 1 of this group (GROUP_THREADS / TPC rows, an even count)
    uint slot = thread.x / TPC;
    half own = half(acc);
    if (lane == 0) pairValues[slot] = float(own);
    GroupMemoryBarrierWithGroupSync();
    if (lane == 0) foldRow(row, own, pairValues[slot & ~1u], pairValues[slot | 1u], fold);
#else
    if (lane == 0) {
#if defined(KV_PROJECTION)
        output[row] = half(acc);
#else
        output[row] = half(acc + float(residual[row]));
#endif
    }
#endif
}
