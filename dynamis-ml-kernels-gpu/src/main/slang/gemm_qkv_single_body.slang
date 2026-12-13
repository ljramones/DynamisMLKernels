// Phase 3 (the maintainer, 2026-12-13): the single-row q|k|v projection of the 8B shapes in one dispatch, with the
// mixed formats of Q4_K_M: q and k Q4_K, v Q4_K or Q6_K (V_FORMAT; one entry point each). Output rows 0..4095 are q,
// 4096..5119 k, 5120..6143 v, written FP16 to one buffer.
//
// The order per output row is SKINNY's (contract v2 C2.1), exactly as in gemm_q_packed_single.slang with TPC = 16:
// unit u goes to accumulator u % 16, each accumulator takes its units in order, then a fixed FP32 tree at strides
// 8, 4, 2, 1; one FP16 rounding. What changes is only which rows a thread serves: each thread holds accumulator `lane`
// of ROWS rows and reads each activation unit once for all of them (MLX qmv_fast's reuse; design note section 2). A
// row's arithmetic doesn't depend on the other rows, so the bits equal the three separate dispatches'.
//
// Groups of 64 threads: 4 lane sets of 16, each serving ROWS consecutive rows, so 4 * ROWS rows per group. The row
// ranges of q, k and v are multiples of 4 * ROWS, so a group's rows share one matrix and format (no divergence).
//
// NORM_PROLOGUE (design note section 3a): the attention RMS norm folded in. Binding 0 is then the residual row x, not the
// norm's output: every group recomputes the norm exactly as norm_f16_h does (256 partials, partial t over x[t],
// x[t + 256], ... as v * v added in order; the kit's DG_GROUP_REDUCE tree, here run by 64 threads with the same
// pairings; mean = sum / 4096 or sum * fl(1/n) in reproducible mode; rsqrt or fixedRsqrt), then forms each activation
// as half((v - 0) * inv * w[j]), the norm kernel's expression and rounding, before its units use it.
[[vk::binding(0,0)]] StructuredBuffer<uint4> activations;
[[vk::binding(1,0)]] ByteAddressBuffer qWeights;
[[vk::binding(2,0)]] ByteAddressBuffer kWeights;
[[vk::binding(3,0)]] ByteAddressBuffer vWeights;
[[vk::binding(4,0)]] RWStructuredBuffer<half> output;
#ifdef NORM_PROLOGUE
#include "dynamis/kit.slang"
[[vk::binding(5,0)]] StructuredBuffer<float> normWeights;
struct QkvNormParams { float eps; float invN; };
[[vk::push_constant]] ConstantBuffer<QkvNormParams> p;
[vk::constant_id(5)] const uint REPRODUCIBLE_MATH = 0;
groupshared float red[256];
groupshared float rowStat;

// Norms.fixedRsqrt, as norm_body.slang
float fixedRsqrt(float x)
{
    if (!(x > 0.0f)) return x == 0.0f ? asfloat(0x7F800000u) : asfloat(0x7FC00000u);
    if (x == asfloat(0x7F800000u)) return 0.0f;
    float scale = 1.0f;
    if (x < asfloat(0x00800000u)) { x = x * 16777216.0f; scale = 4096.0f; }
    float y = asfloat(0x5F375A86u - (asuint(x) >> 1));
    float hx = 0.5f * x;
    [ForceUnroll]
    for (int i = 0; i < 3; i++) y = y * fma(-hx, y * y, 1.5f);
    return y * scale;
}

float xAt(uint j) { uint4 w = activations[j / 8]; return f16tof32((w[(j % 8) / 2] >> (16 * (j & 1))) & 65535); }

// norm_f16_h's reciprocal RMS of x (4096 values), the same bits in every group
float normInverse(uint t)
{
    // the 256 partials of the norm kernel: thread t computes partials t, t + 64, t + 128, t + 192
    [ForceUnroll]
    for (uint q = 0; q < 4; ++q) {
        uint lane = t + 64 * q;
        float partial = 0.0f;
        for (uint j = lane; j < K; j += 256) { float v = xAt(j); partial = partial + v * v; }
        red[lane] = partial;
    }
    // DG_GROUP_REDUCE over 256 entries: at each width, entry i < width takes red[i] + red[i + width]
    [ForceUnroll]
    for (uint width = 128; width > 0; width /= 2) {
        GroupMemoryBarrierWithGroupSync();
        if (t < width) red[t] = red[t] + red[t + width];
        if (width == 128) red[t + 64] = red[t + 64] + red[t + 64 + width];
    }
    GroupMemoryBarrierWithGroupSync();
    if (t == 0) rowStat = red[0];
    GroupMemoryBarrierWithGroupSync();
    float first = rowStat;
    float var = REPRODUCIBLE_MATH != 0 ? first * p.invN : first / float(K);
    return REPRODUCIBLE_MATH != 0 ? fixedRsqrt(var + p.eps) : rsqrt(var + p.eps);
}

// 8 activations j0 .. j0 + 7, normed and rounded to FP16 as the norm kernel writes them, packed as halves
uint4 normed8(uint j0, float inv)
{
    uint4 out;
    [ForceUnroll]
    for (uint pair = 0; pair < 4; ++pair) {
        uint j = j0 + 2 * pair;
        uint lo = f32tof16((xAt(j) - 0.0f) * inv * normWeights[j]);
        uint hi = f32tof16((xAt(j + 1) - 0.0f) * inv * normWeights[j + 1]);
        out[pair] = lo | (hi << 16);
    }
    return out;
}
#endif

static const uint K = 4096, UNITS = K / 32;
static const uint Q_ROWS = 4096, KV_ROWS = 1024, N = Q_ROWS + 2 * KV_ROWS;
static const uint ROWS = 4, LANES = 16, GROUP_THREADS = 64, SIMD_WIDTH = 32;
static const uint GROUP_ROWS = (GROUP_THREADS / LANES) * ROWS;

float readHalf(uint x) { return f16tof32(x & 65535); }

float activationSum8(uint4 av, float sum) {
    [ForceUnroll]
    for (uint pair=0; pair<4; ++pair) {
        sum = sum + readHalf(av[pair]);
        sum = sum + readHalf(av[pair] >> 16);
    }
    return sum;
}

// As gemm_q_packed_single.slang's dot8: FORMAT 6 when high is meaningful
float dot8(uint4 av, uint low, uint high, bool q6, float sum) {
    [ForceUnroll]
    for (uint t=0; t<8; ++t) {
        uint code = (low >> (4*t)) & 15;
        float value = readHalf(av[t >> 1] >> (16*(t & 1)));
        int q = q6 ? int(code | (((high >> (2*t)) & 3) << 4)) - 32 : int(code);
        sum = fma(value, float(q), sum);
    }
    return sum;
}

uint4 load4(ByteAddressBuffer w, uint byteAddress) {
    return uint4(w.Load(byteAddress), w.Load(byteAddress+4), w.Load(byteAddress+8), w.Load(byteAddress+12));
}

// One Q4_K unit's term for row `row` of a rows x K matrix (gemm_q_packed_single.slang, FORMAT 4)
float q4Term(ByteAddressBuffer w, uint rows, uint row, uint unit, uint4 a0, uint4 a1, uint4 a2, uint4 a3, float sumA) {
    uint address = row*UNITS + unit;
    uint4 low = load4(w, 16*address);
    uint block = address / 8;
    uint sub = unit & 7;
    uint4 param = load4(w, rows * K / 2 + block*16);
    uint shift = 8*(sub & 3);
    uint s = (param.y >> shift) & 255, m = (param.z >> shift) & 255, sm = (param.w >> shift) & 255;
    uint sc = sub < 4 ? (s & 63) : (sm & 15) | ((s >> 6) << 4);
    uint mn = sub < 4 ? (m & 63) : (sm >> 4) | ((m >> 6) << 4);
    float d = readHalf(param.x) * float(sc);
    float minimum = readHalf(param.x >> 16) * float(mn);
    float s0 = dot8(a0, low.x, 0, false, 0.0f);
    s0 = dot8(a1, low.y, 0, false, s0);
    s0 = dot8(a2, low.z, 0, false, s0);
    s0 = dot8(a3, low.w, 0, false, s0);
    return (d * s0) - (minimum * sumA);
}

// One Q6_K unit's two sub-block terms for row `row` of a rows x K matrix (gemm_q_packed_single.slang, FORMAT 6)
float2 q6Terms(ByteAddressBuffer w, uint rows, uint row, uint unit, uint4 a0, uint4 a1, uint4 a2, uint4 a3) {
    uint lowBytes = rows * K / 2, paramBytesAt = lowBytes + rows * K / 4;
    uint address = row*UNITS + unit;
    uint4 low = load4(w, 16*address);
    uint block = address / 8;
    uint sub = unit & 7;
    uint2 high = w.Load2(lowBytes + 8*address);
    uint base = paramBytesAt + 20*block;
    uint scales = w.Load(base + 4 + (sub/2)*4) >> ((sub & 1)*16);
    int scale0 = int(scales << 24) >> 24;
    int scale1 = int(scales << 16) >> 24;
    float d = readHalf(w.Load(base));
    float s0 = dot8(a0, low.x, high.x, true, 0.0f);
    s0 = dot8(a1, low.y, high.x >> 16, true, s0);
    float s1 = dot8(a2, low.z, high.y, true, 0.0f);
    s1 = dot8(a3, low.w, high.y >> 16, true, s1);
    return float2((d * float(scale0)) * s0, (d * float(scale1)) * s1);
}

// The 16-accumulator tree of gemm_q_packed_single.slang (threads lane < 16 hold the nodes)
float tree(float acc, uint lane, uint simdLane) {
    uint base = simdLane - lane;
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 8) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 4) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 2) & 15));
    acc = acc + WaveReadLaneAt(acc, base + ((lane + 1) & 15));
    return acc;
}

[shader("compute")]
[numthreads(64,1,1)]
void ENTRY(uint3 group : SV_GroupID, uint3 thread : SV_GroupThreadID) {
    // A replay can request more groups than this fixed matrix occupies.
    if (group.x >= N / GROUP_ROWS || group.y != 0 || group.z != 0) return;
    uint lane = thread.x % LANES;
#ifdef NORM_PROLOGUE
    float inv = normInverse(thread.x);
#endif
    uint first = group.x * GROUP_ROWS + (thread.x / LANES) * ROWS;   // ROWS consecutive output rows
    // The group's matrix: q, k or v (uniform over the group)
    uint matrixRow0 = first < Q_ROWS ? first : first < Q_ROWS + KV_ROWS ? first - Q_ROWS : first - Q_ROWS - KV_ROWS;
    uint which = first < Q_ROWS ? 0 : first < Q_ROWS + KV_ROWS ? 1 : 2;
    uint rows = which == 0 ? Q_ROWS : KV_ROWS;
    bool q6 = which == 2 && V_FORMAT == 6;
    float acc[ROWS];
    [ForceUnroll]
    for (uint r=0; r<ROWS; ++r) acc[r] = 0.0f;
    for (uint unit=lane; unit<UNITS; unit+=LANES) {
#ifdef NORM_PROLOGUE
        uint4 a0 = normed8(32*unit, inv), a1 = normed8(32*unit+8, inv), a2 = normed8(32*unit+16, inv), a3 = normed8(32*unit+24, inv);
#else
        uint4 a0 = activations[4*unit], a1 = activations[4*unit+1], a2 = activations[4*unit+2], a3 = activations[4*unit+3];
#endif
        float sumA = 0.0f;
        if (!q6) {
            sumA = activationSum8(a0, sumA);
            sumA = activationSum8(a1, sumA);
            sumA = activationSum8(a2, sumA);
            sumA = activationSum8(a3, sumA);
        }
        [ForceUnroll]
        for (uint r=0; r<ROWS; ++r) {
            uint row = matrixRow0 + r;
            if (which == 0) acc[r] = acc[r] + q4Term(qWeights, rows, row, unit, a0, a1, a2, a3, sumA);
            else if (which == 1) acc[r] = acc[r] + q4Term(kWeights, rows, row, unit, a0, a1, a2, a3, sumA);
            else if (q6) { float2 t = q6Terms(vWeights, rows, row, unit, a0, a1, a2, a3); acc[r] = (acc[r] + t.x) + t.y; }
            else acc[r] = acc[r] + q4Term(vWeights, rows, row, unit, a0, a1, a2, a3, sumA);
        }
    }
    uint simdLane = thread.x & (SIMD_WIDTH - 1);
    [ForceUnroll]
    for (uint r=0; r<ROWS; ++r) {
        float total = tree(acc[r], lane, simdLane);
        if (lane == 0) output[first + r] = half(total);
    }
}
