// TPC threads per output, in the SKINNY order (contract v2 C2.1): unit u goes to accumulator u % 16, each accumulator
// takes its units in order, then a fixed FP32 tree at strides 8, 4, 2, 1. TPC = 16 holds one accumulator per thread;
// TPC = 8 holds accumulators t and t + 8 in thread t and adds them first (the stride-8 step). TPC = 32 (paired) holds
// accumulator t in thread t < 16: threads t and t + 16 compute the terms of units b + t and b + t + 16 of each step of
// 32 units, and thread t adds both in unit order (0.1.x's loads). Same bits in every mapping.
// Down adds the FP16 residual. K/V write the plain FP16 projection result.
#if defined(KV_PROJECTION) && FORMAT == 4
[[vk::binding(0,0)]] StructuredBuffer<uint> activations;
[[vk::binding(1,0)]] ByteAddressBuffer weights;
[[vk::binding(2,0)]] RWStructuredBuffer<half> output;
#else
[[vk::binding(0,0)]] StructuredBuffer<uint4> activations;
[[vk::binding(1,0)]] StructuredBuffer<uint4> packedVectors;
#if FORMAT == 6
[[vk::binding(2,0)]] ByteAddressBuffer weights;
#if defined(KV_PROJECTION)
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

#if defined(KV_PROJECTION)
static const uint K = 4096, N = 1024, UNITS = K / 32;
#else
static const uint K = 14336, N = 4096, UNITS = K / 32;
#endif
static const uint LOW_BYTES = N * K / 2;
static const uint PARAM_BYTES_AT = LOW_BYTES + (FORMAT == 6 ? N * K / 4 : 0);
static const uint SIMD_WIDTH = 32, GROUP_THREADS = 64, ACCUMULATORS = 16;
// Threads per output: 16, 8 or 32 (paired); result-preserving, chosen by speed
[vk::constant_id(4)] const uint TPC = 16;
// TPC = 32 only: 1 shuffles a step's terms at the start of the next step and adds them at its end (same order)
[vk::constant_id(5)] const uint PIPE = 0;

float readHalf(uint x) { return f16tof32(x & 65535); }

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
    // acc is accumulator `lane`; acc8 (TPC = 8 only) accumulator lane + 8
    float acc = 0.0f, acc8 = 0.0f;
    bool pipelined = TPC == 32 && PIPE != 0;
    float2 prev = 0.0f, other = 0.0f;
    for (uint unit=lane; unit<UNITS; unit+=TPC) {
        if (pipelined && unit >= TPC) other = float2(WaveReadLaneAt(prev.x, (lane + 16) & 31), WaveReadLaneAt(prev.y, (lane + 16) & 31));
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
        if (pipelined) {
            if (unit >= TPC && lane < 16) acc = addUnit(addUnit(acc, prev), other);
            prev = t;
        }
        else if (TPC == 32) {
            // UNITS is a multiple of 32: every thread has a unit at every step
            float2 other = float2(WaveReadLaneAt(t.x, (lane + 16) & 31), WaveReadLaneAt(t.y, (lane + 16) & 31));
            if (lane < 16) acc = addUnit(addUnit(acc, t), other);
        }
        else if ((unit % ACCUMULATORS) >= TPC) acc8 = addUnit(acc8, t);
        else acc = addUnit(acc, t);
    }
    if (pipelined) {
        other = float2(WaveReadLaneAt(prev.x, (lane + 16) & 31), WaveReadLaneAt(prev.y, (lane + 16) & 31));
        if (lane < 16) acc = addUnit(addUnit(acc, prev), other);
    }
    // The tree over the 16 accumulators; thread t < w ends each step with its node (threads past it hold values that
    // are never read)
    uint holders = TPC == 32 ? 16 : TPC;
    uint base = (thread.x & (SIMD_WIDTH - 1)) - lane;
    if (TPC == 8) acc = acc + acc8;
    else acc = acc + WaveReadLaneAt(acc, base + ((lane + 8) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 4) % holders));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 2) % holders));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 1) % holders));
    if (lane == 0) {
#if defined(KV_PROJECTION)
        output[row] = half(acc);
#else
        output[row] = half(acc + float(residual[row]));
#endif
    }
}
