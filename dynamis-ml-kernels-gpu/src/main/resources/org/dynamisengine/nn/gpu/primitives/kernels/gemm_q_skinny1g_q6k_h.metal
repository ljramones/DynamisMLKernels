#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_RESIDUAL_0 [[function_constant(5)]];
constant uint RESIDUAL_0 = is_function_constant_defined(fc_RESIDUAL_0) ? fc_RESIDUAL_0 : 0U;
constant uint fc_GATED_0 [[function_constant(7)]];
constant uint GATED_0 = is_function_constant_defined(fc_GATED_0) ? fc_GATED_0 : 0U;
constant uint fc_BIAS_0 [[function_constant(6)]];
constant uint BIAS_0 = is_function_constant_defined(fc_BIAS_0) ? fc_BIAS_0 : 0U;
struct GemmParams_0
{
    uint m_0;
    uint n_0;
    uint k_0;
    uint lda_0;
    uint ldb_0;
    uint ldc_0;
    float alpha_0;
    float beta_0;
    uint transB_0;
    uint strideA_0;
    uint strideB_0;
    uint strideC_0;
    uint transA_0;
    uint bias_0;
    uint act_0;
    uint gated_0;
    uint residual_0;
    uint qparams_0;
    uint qhigh_0;
};

struct KernelContext_0
{
    GemmParams_0 constant* p_0;
    uint4 device* b_0;
    uint4 device* a_0;
    half device* c_0;
    half device* epBias_0;
    half device* epGate_0;
    half device* epResidual_0;
};

uint word_0(uint w_0, KernelContext_0 thread* kernelContext_0)
{
    uint4 v_0 = kernelContext_0->b_0[w_0 >> 2U];
    uint part_0 = w_0 & 3U;
    uint _S1;
    if(part_0 == 0U)
    {
        _S1 = v_0.x;
    }
    else
    {
        if(part_0 == 1U)
        {
            _S1 = v_0.y;
        }
        else
        {
            if(part_0 == 2U)
            {
                _S1 = v_0.z;
            }
            else
            {
                _S1 = v_0.w;
            }
        }
    }
    return _S1;
}

float qF16ToF32_0(uint h_0)
{
    return (as_type<half>((ushort)((h_0 & 65535U))));
}

float2 unitScales6_0(uint dWord_0, uint scaleWord_0)
{
    float d_0 = qF16ToF32_0(dWord_0);
    int s0_0 = int(scaleWord_0 & 255U);
    int s1_0 = int((scaleWord_0 >> 8U) & 255U);
    int s0_1;
    if(s0_0 >= int(128))
    {
        s0_1 = s0_0 - int(256);
    }
    else
    {
        s0_1 = s0_0;
    }
    int s1_1;
    if(s1_0 >= int(128))
    {
        s1_1 = s1_0 - int(256);
    }
    else
    {
        s1_1 = s1_0;
    }
    return float2(d_0 * float(s0_1), d_0 * float(s1_1));
}

float2 run8_0(uint4 x_0, uint lo0_0, uint hi0_0, uint lo1_0, uint hi1_0, float2 s_0)
{
    thread float2 _S2 = s_0;
    float v_1 = (as_type<half>((ushort)((((x_0[0U]) >> 0U) & 65535U))));
    int q1_0 = int(((lo1_0 >> 0U) & 15U) | (((hi1_0 >> 0U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_1, float(int(((lo0_0 >> 0U) & 15U) | (((hi0_0 >> 0U) & 3U) << 4U)) - int(32)), s_0.x);
    _S2.y = fma(v_1, float(q1_0), _S2.y);
    float v_2 = (as_type<half>((ushort)((((x_0[0U]) >> 16U) & 65535U))));
    int q1_1 = int(((lo1_0 >> 4U) & 15U) | (((hi1_0 >> 2U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_2, float(int(((lo0_0 >> 4U) & 15U) | (((hi0_0 >> 2U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_2, float(q1_1), _S2.y);
    float v_3 = (as_type<half>((ushort)((((x_0[1U]) >> 0U) & 65535U))));
    int q1_2 = int(((lo1_0 >> 8U) & 15U) | (((hi1_0 >> 4U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_3, float(int(((lo0_0 >> 8U) & 15U) | (((hi0_0 >> 4U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_3, float(q1_2), _S2.y);
    float v_4 = (as_type<half>((ushort)((((x_0[1U]) >> 16U) & 65535U))));
    int q1_3 = int(((lo1_0 >> 12U) & 15U) | (((hi1_0 >> 6U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_4, float(int(((lo0_0 >> 12U) & 15U) | (((hi0_0 >> 6U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_4, float(q1_3), _S2.y);
    float v_5 = (as_type<half>((ushort)((((x_0[2U]) >> 0U) & 65535U))));
    int q1_4 = int(((lo1_0 >> 16U) & 15U) | (((hi1_0 >> 8U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_5, float(int(((lo0_0 >> 16U) & 15U) | (((hi0_0 >> 8U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_5, float(q1_4), _S2.y);
    float v_6 = (as_type<half>((ushort)((((x_0[2U]) >> 16U) & 65535U))));
    int q1_5 = int(((lo1_0 >> 20U) & 15U) | (((hi1_0 >> 10U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_6, float(int(((lo0_0 >> 20U) & 15U) | (((hi0_0 >> 10U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_6, float(q1_5), _S2.y);
    float v_7 = (as_type<half>((ushort)((((x_0[3U]) >> 0U) & 65535U))));
    int q1_6 = int(((lo1_0 >> 24U) & 15U) | (((hi1_0 >> 12U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_7, float(int(((lo0_0 >> 24U) & 15U) | (((hi0_0 >> 12U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_7, float(q1_6), _S2.y);
    float v_8 = (as_type<half>((ushort)((((x_0[3U]) >> 16U) & 65535U))));
    int q1_7 = int(((lo1_0 >> 28U) & 15U) | (((hi1_0 >> 14U) & 3U) << 4U)) - int(32);
    _S2.x = fma(v_8, float(int(((lo0_0 >> 28U) & 15U) | (((hi0_0 >> 14U) & 3U) << 4U)) - int(32)), _S2.x);
    _S2.y = fma(v_8, float(q1_7), _S2.y);
    return _S2;
}

void store_0(uint j_0, float acc_0, KernelContext_0 thread* kernelContext_1)
{
    float r_0;
    if((kernelContext_1->p_0->beta_0) == 0.0)
    {
        r_0 = kernelContext_1->p_0->alpha_0 * acc_0;
    }
    else
    {
        r_0 = kernelContext_1->p_0->alpha_0 * acc_0 + kernelContext_1->p_0->beta_0 * float(*(kernelContext_1->c_0+j_0));
    }
    if(BIAS_0 == 1U)
    {
        r_0 = r_0 + float(*(kernelContext_1->epBias_0+j_0));
    }
    else
    {
        if(BIAS_0 == 2U)
        {
            r_0 = r_0 + float(*(kernelContext_1->epBias_0+int(0)));
        }
    }
    if(GATED_0 != 0U)
    {
        r_0 = r_0 * float(*(kernelContext_1->epGate_0+j_0));
    }
    if(RESIDUAL_0 != 0U)
    {
        r_0 = r_0 + float(*(kernelContext_1->epResidual_0+j_0));
    }
    *(kernelContext_1->c_0+j_0) = half(r_0);
    return;
}

[[kernel]] void gemm_q_skinny1g_q6k_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], uint4 device* b_1 [[buffer(1)]], uint4 device* a_1 [[buffer(0)]], half device* c_1 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_2;
    (&kernelContext_2)->p_0 = p_1;
    (&kernelContext_2)->b_0 = b_1;
    (&kernelContext_2)->a_0 = a_1;
    (&kernelContext_2)->c_0 = c_1;
    (&kernelContext_2)->epBias_0 = epBias_1;
    (&kernelContext_2)->epGate_0 = epGate_1;
    (&kernelContext_2)->epResidual_0 = epResidual_1;
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % 32U;
    uint col0_0 = group_0.x * 4U + lid_0 / 32U * 2U;
    uint units_0 = p_1->k_0 / 32U;
    uint code0_0 = col0_0 * units_0;
    uint _S3 = code0_0 + units_0;
    uint _S4 = (p_1->qhigh_0) >> 2U;
    uint record0_0 = p_1->qparams_0 + col0_0 * (units_0 / 8U) * 5U;
    uint _S5 = record0_0 + units_0 / 8U * 5U;
    uint _S6 = (lane_0 + 16U) & 31U;
    uint b0_0 = 0U;
    float acc0_0 = 0.0;
    float acc1_0 = 0.0;
    for(;;)
    {
        if(b0_0 < units_0)
        {
        }
        else
        {
            break;
        }
        uint bl_0 = b0_0 + lane_0;
        uint _S7 = code0_0 + bl_0;
        uint4 q0_0 = (&kernelContext_2)->b_0[_S7];
        uint _S8 = _S3 + bl_0;
        uint4 q1_8 = (&kernelContext_2)->b_0[_S8];
        uint4 h0_0 = (&kernelContext_2)->b_0[_S4 + (_S7 >> 1U)];
        uint4 h1_0 = (&kernelContext_2)->b_0[_S4 + (_S8 >> 1U)];
        uint at0_0 = record0_0 + 5U * (bl_0 / 8U);
        uint at1_0 = _S5 + 5U * (bl_0 / 8U);
        uint pair_0 = 1U + bl_0 % 8U / 2U;
        uint shift_0 = 16U * (bl_0 % 2U);
        uint _S9 = word_0(at0_0, &kernelContext_2);
        uint _S10 = word_0(at0_0 + pair_0, &kernelContext_2);
        float2 d0_0 = unitScales6_0(_S9, _S10 >> shift_0);
        uint _S11 = word_0(at1_0, &kernelContext_2);
        uint _S12 = word_0(at1_0 + pair_0, &kernelContext_2);
        float2 d1_0 = unitScales6_0(_S11, _S12 >> shift_0);
        uint _S13 = 4U * bl_0;
        uint4 x0_0 = (&kernelContext_2)->a_0[_S13];
        uint4 x1_0 = (&kernelContext_2)->a_0[_S13 + 1U];
        uint4 x2_0 = (&kernelContext_2)->a_0[_S13 + 2U];
        uint4 x3_0 = (&kernelContext_2)->a_0[_S13 + 3U];
        bool _S14 = (bl_0 & 1U) != 0U;
        uint2 hb0_0;
        if(_S14)
        {
            hb0_0 = h0_0.zw;
        }
        else
        {
            hb0_0 = h0_0.xy;
        }
        uint2 hb1_0;
        if(_S14)
        {
            hb1_0 = h1_0.zw;
        }
        else
        {
            hb1_0 = h1_0.xy;
        }
        uint _S15 = hb0_0.x;
        uint _S16 = hb1_0.x;
        float2 _S17 = float2(0.0) ;
        float2 s_1 = run8_0(x1_0, q0_0.y, _S15 >> 16U, q1_8.y, _S16 >> 16U, run8_0(x0_0, q0_0.x, _S15, q1_8.x, _S16, _S17));
        uint _S18 = hb0_0.y;
        uint _S19 = hb1_0.y;
        float2 s2_0 = run8_0(x3_0, q0_0.w, _S18 >> 16U, q1_8.w, _S19 >> 16U, run8_0(x2_0, q0_0.z, _S18, q1_8.z, _S19, _S17));
        float t00_0 = d0_0.x * s_1.x;
        float t01_0 = d0_0.y * s2_0.x;
        float t10_0 = d1_0.x * s_1.y;
        float t11_0 = d1_0.y * s2_0.y;
        int _S20 = int(_S6);
        float o00_0 = (simd_shuffle((t00_0), ushort((_S20))));
        float o01_0 = (simd_shuffle((t01_0), ushort((_S20))));
        float o10_0 = (simd_shuffle((t10_0), ushort((_S20))));
        float o11_0 = (simd_shuffle((t11_0), ushort((_S20))));
        if(lane_0 < 16U)
        {
            float _S21 = acc1_0 + t10_0 + t11_0 + o10_0 + o11_0;
            acc0_0 = acc0_0 + t00_0 + t01_0 + o00_0 + o01_0;
            acc1_0 = _S21;
        }
        b0_0 = b0_0 + 32U;
    }
    int _S22 = int(min(lane_0 + 8U, 31U));
    float o0_0 = (simd_shuffle((acc0_0), ushort((_S22))));
    float o1_0 = (simd_shuffle((acc1_0), ushort((_S22))));
    if(lane_0 < 8U)
    {
        float _S23 = acc1_0 + o1_0;
        acc0_0 = acc0_0 + o0_0;
        acc1_0 = _S23;
    }
    int _S24 = int(min(lane_0 + 4U, 31U));
    float o0_1 = (simd_shuffle((acc0_0), ushort((_S24))));
    float o1_1 = (simd_shuffle((acc1_0), ushort((_S24))));
    if(lane_0 < 4U)
    {
        float _S25 = acc1_0 + o1_1;
        acc0_0 = acc0_0 + o0_1;
        acc1_0 = _S25;
    }
    int _S26 = int(min(lane_0 + 2U, 31U));
    float o0_2 = (simd_shuffle((acc0_0), ushort((_S26))));
    float o1_2 = (simd_shuffle((acc1_0), ushort((_S26))));
    if(lane_0 < 2U)
    {
        float _S27 = acc1_0 + o1_2;
        acc0_0 = acc0_0 + o0_2;
        acc1_0 = _S27;
    }
    int _S28 = int(min(lane_0 + 1U, 31U));
    float o0_3 = (simd_shuffle((acc0_0), ushort((_S28))));
    float o1_3 = (simd_shuffle((acc1_0), ushort((_S28))));
    if(lane_0 < 1U)
    {
        float _S29 = acc1_0 + o1_3;
        acc0_0 = acc0_0 + o0_3;
        acc1_0 = _S29;
    }
    if(lane_0 == 0U)
    {
        store_0(col0_0, acc0_0, &kernelContext_2);
        store_0(col0_0 + 1U, acc1_0, &kernelContext_2);
    }
    return;
}

