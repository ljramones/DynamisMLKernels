// Norms' fast RMSNorm (Phase 3, 2026-12-14): y = RMSNorm(x) * w with no residual and no bias, rows of at most
// 256 KMAX = 4096 elements, on devices with fixed 32-wide subgroups and shuffles. Shared by norm_rms_fast_<in>[_h].slang,
// which define IN_T (the activations' type), OUT_T and ENTRY. Norms routes every other case to norm_body.slang.
//
// The same bits as norm_body.slang's RMSNorm without a residual, in both modes; only the code differs:
//  - partial t (thread t, t = 0..255) = (((0 + fl(v_t v_t)) + fl(v_{t+256} v_{t+256})) + ...) over j = t, t + 256, ...
//    < n, in order, every product and add rounded (contraction is off);
//  - the fixed tree, the kit's DG_GROUP_REDUCE over the 256 partials: level k = 128, 64, ..., 1 adds partial c + k into
//    partial c for c < k; the sum is partial 0;
//  - mean = sum / n (default) or sum fl(1/n) (fast exact, the host's invN); inv = rsqrt(mean + eps) (default) or
//    fixedRsqrt(mean + eps) (fast exact);
//  - y_j = OUT_T(fl(fl(v_j inv) w_j)) (norm_body's (v_j - 0) inv w_j: v - 0 is v).
// The code is the hand prototype ns_fast256's (phase3/norm-compare, bit-identical to norm_f16_h, 2026-12-13):
//  - every thread issues its KMAX loads of x and of w before the first use and keeps the values in registers for the
//    output pass, so x is read once; there is no run-time flag (REPRODUCIBLE_MATH is a specialization constant);
//  - the tree takes one group barrier, not the kit's eleven (treeSum).
#include "dynamis/kit.slang"
#include "norm_math.slang"   // fixedRsqrt

struct NormRmsParams
{
    uint rows;
    uint n;       // 1 .. THREADS * KMAX
    uint ldx;
    uint ldy;
    float eps;
    uint gridX;
    float invN;   // fl(1 / n), from the host: reproducible mode's mean
};

[[vk::binding(0, 0)]] RWStructuredBuffer<IN_T> x;
[[vk::binding(1, 0)]] RWStructuredBuffer<float> w;
[[vk::binding(2, 0)]] RWStructuredBuffer<OUT_T> y;
[[vk::push_constant]] ConstantBuffer<NormRmsParams> p;

static const uint THREADS = 256;
static const uint KMAX = 16;   // elements per thread: n <= 4096 (Norms.FAST_MAX_N)
[vk::constant_id(5)] const uint REPRODUCIBLE_MATH = 0;

groupshared float red[THREADS];   // written once per dispatch (one row per group), so no trailing barrier

// Lane l ^ m of the subgroup: Metal's simd_shuffle_xor, else the equivalent WaveReadLaneAt (attn_decode2_common.slang)
float normShuffleXor(float v, uint m)
{
    __target_switch
    {
    case metal: __intrinsic_asm "simd_shuffle_xor($0, ushort($1))";
    default: return WaveReadLaneAt(v, WaveGetLaneIndex() ^ m);
    }
}

// The fixed tree over the 256 partials in one barrier, with the kit's pairing at every level (NormSpeedProbe#treePairing):
//  - the partials are stored once, indexed by the thread's place in the group;
//  - every subgroup then does the whole tree for its lane l: from r_i = partial l + 32 i (i = 0..7), levels 128, 64 and
//    32 in registers, a_i = r_i + r_{i+4}, b_i = a_i + a_{i+2}, c = b_0 + b_1 (the kit's pairs for partials l + 32 i);
//  - levels 16, 8, 4, 2, 1 as shuffles: lane l adds lane l ^ k, which for l < k is the kit's partner l + k;
//  - every thread takes lane 0's sum. Lane 0's chain is the kit's thread 0's, operand for operand, so even a NaN's
//    payload is the kit's; the kit's threads all read thread 0's sum too.
// Only the subgroup lane decides the tree, so no relation between thread and lane numbers is assumed; the subgroups must
// be 32 wide and full (Norms checks the device; 256 threads are 8 subgroups).
float treeSum(uint t, float partial)
{
    red[t] = partial;
    GroupMemoryBarrierWithGroupSync();
    uint l = WaveGetLaneIndex();
    float a0 = red[l] + red[l + 128];
    float a1 = red[l + 32] + red[l + 160];
    float a2 = red[l + 64] + red[l + 192];
    float a3 = red[l + 96] + red[l + 224];
    float b0 = a0 + a2;
    float b1 = a1 + a3;
    float c = b0 + b1;
    [ForceUnroll]
    for (uint k = 16; k > 0; k /= 2) c = c + normShuffleXor(c, k);
    return WaveReadLaneAt(c, 0u);
}

[shader("compute")]
[numthreads(256, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint r = dg_linear_group(group, p.gridX);
    if (r >= p.rows) return;   // uniform across the group
    uint t = local.x, n = p.n;
    uint xr = r * p.ldx, yr = r * p.ldy;

    // every load first: element t + 256 k of x and of w, k = 0 .. KMAX - 1, kept for the output pass
    IN_T v[KMAX];
    float wv[KMAX];
    [ForceUnroll]
    for (uint k = 0; k < KMAX; k++)
    {
        uint j = t + THREADS * k;
        v[k] = IN_T(0.0f);
        if (j < n) v[k] = x[xr + j];
    }
    [ForceUnroll]
    for (uint k = 0; k < KMAX; k++)
    {
        uint j = t + THREADS * k;
        wv[k] = 0.0f;
        if (j < n) wv[k] = w[j];
    }

    // the thread's partial: its elements' squares added in order of j
    float partial = 0.0f;
    [ForceUnroll]
    for (uint k = 0; k < KMAX; k++)
    {
        if (t + THREADS * k < n)
        {
            float f = float(v[k]);
            partial = partial + f * f;
        }
    }

    float sum = treeSum(t, partial);
    float mean = REPRODUCIBLE_MATH != 0 ? sum * p.invN : sum / float(n);
    float inv = REPRODUCIBLE_MATH != 0 ? fixedRsqrt(mean + p.eps) : rsqrt(mean + p.eps);

    [ForceUnroll]
    for (uint k = 0; k < KMAX; k++)
    {
        uint j = t + THREADS * k;
        if (j < n) y[yr + j] = OUT_T(float(v[k]) * inv * wv[k]);
    }
}
