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
float qF16ToF32_0(uint h_0)
{
    return (as_type<half>((ushort)((h_0 & 65535U))));
}

float2 subblockScale_0(uint4 r_0, uint j_0)
{
    uint shift_0 = 8U * (j_0 & 3U);
    uint x_0 = (r_0.y) >> shift_0;
    uint y_0 = (r_0.z) >> shift_0;
    uint z_0 = (r_0.w) >> shift_0;
    bool _S1 = j_0 < 4U;
    uint sc_0;
    if(_S1)
    {
        sc_0 = x_0 & 63U;
    }
    else
    {
        sc_0 = (z_0 & 15U) | (((x_0 >> 6U) & 3U) << 4U);
    }
    uint mn_0;
    if(_S1)
    {
        mn_0 = y_0 & 63U;
    }
    else
    {
        mn_0 = ((z_0 >> 4U) & 15U) | (((y_0 >> 6U) & 3U) << 4U);
    }
    uint _S2 = r_0.x;
    return float2(qF16ToF32_0(_S2) * float(sc_0), qF16ToF32_0(_S2 >> 16U) * float(mn_0));
}

float3 run8_0(uint4 x_1, uint c0_0, uint c1_0, float3 s_0)
{
    thread float3 _S3 = s_0;
    float v_0 = (as_type<half>((ushort)((((x_1[0U]) >> 0U) & 65535U))));
    _S3.z = s_0.z + v_0;
    _S3.x = fma(v_0, float((c0_0 >> 0U) & 15U), _S3.x);
    _S3.y = fma(v_0, float((c1_0 >> 0U) & 15U), _S3.y);
    float v_1 = (as_type<half>((ushort)((((x_1[0U]) >> 16U) & 65535U))));
    _S3.z = _S3.z + v_1;
    _S3.x = fma(v_1, float((c0_0 >> 4U) & 15U), _S3.x);
    _S3.y = fma(v_1, float((c1_0 >> 4U) & 15U), _S3.y);
    float v_2 = (as_type<half>((ushort)((((x_1[1U]) >> 0U) & 65535U))));
    _S3.z = _S3.z + v_2;
    _S3.x = fma(v_2, float((c0_0 >> 8U) & 15U), _S3.x);
    _S3.y = fma(v_2, float((c1_0 >> 8U) & 15U), _S3.y);
    float v_3 = (as_type<half>((ushort)((((x_1[1U]) >> 16U) & 65535U))));
    _S3.z = _S3.z + v_3;
    _S3.x = fma(v_3, float((c0_0 >> 12U) & 15U), _S3.x);
    _S3.y = fma(v_3, float((c1_0 >> 12U) & 15U), _S3.y);
    float v_4 = (as_type<half>((ushort)((((x_1[2U]) >> 0U) & 65535U))));
    _S3.z = _S3.z + v_4;
    _S3.x = fma(v_4, float((c0_0 >> 16U) & 15U), _S3.x);
    _S3.y = fma(v_4, float((c1_0 >> 16U) & 15U), _S3.y);
    float v_5 = (as_type<half>((ushort)((((x_1[2U]) >> 16U) & 65535U))));
    _S3.z = _S3.z + v_5;
    _S3.x = fma(v_5, float((c0_0 >> 20U) & 15U), _S3.x);
    _S3.y = fma(v_5, float((c1_0 >> 20U) & 15U), _S3.y);
    float v_6 = (as_type<half>((ushort)((((x_1[3U]) >> 0U) & 65535U))));
    _S3.z = _S3.z + v_6;
    _S3.x = fma(v_6, float((c0_0 >> 24U) & 15U), _S3.x);
    _S3.y = fma(v_6, float((c1_0 >> 24U) & 15U), _S3.y);
    float v_7 = (as_type<half>((ushort)((((x_1[3U]) >> 16U) & 65535U))));
    _S3.z = _S3.z + v_7;
    _S3.x = fma(v_7, float((c0_0 >> 28U) & 15U), _S3.x);
    _S3.y = fma(v_7, float((c1_0 >> 28U) & 15U), _S3.y);
    return _S3;
}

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

void store_0(uint j_1, float acc_0, KernelContext_0 thread* kernelContext_0)
{
    float r_1;
    if((kernelContext_0->p_0->beta_0) == 0.0)
    {
        r_1 = kernelContext_0->p_0->alpha_0 * acc_0;
    }
    else
    {
        r_1 = kernelContext_0->p_0->alpha_0 * acc_0 + kernelContext_0->p_0->beta_0 * float(*(kernelContext_0->c_0+j_1));
    }
    if(BIAS_0 == 1U)
    {
        r_1 = r_1 + float(*(kernelContext_0->epBias_0+j_1));
    }
    else
    {
        if(BIAS_0 == 2U)
        {
            r_1 = r_1 + float(*(kernelContext_0->epBias_0+int(0)));
        }
    }
    if(GATED_0 != 0U)
    {
        r_1 = r_1 * float(*(kernelContext_0->epGate_0+j_1));
    }
    if(RESIDUAL_0 != 0U)
    {
        r_1 = r_1 + float(*(kernelContext_0->epResidual_0+j_1));
    }
    *(kernelContext_0->c_0+j_1) = half(r_1);
    return;
}

[[kernel]] void gemm_q_skinny1g_q4k_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], uint4 device* b_1 [[buffer(1)]], uint4 device* a_1 [[buffer(0)]], half device* c_1 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_0 = p_1;
    (&kernelContext_1)->b_0 = b_1;
    (&kernelContext_1)->a_0 = a_1;
    (&kernelContext_1)->c_0 = c_1;
    (&kernelContext_1)->epBias_0 = epBias_1;
    (&kernelContext_1)->epGate_0 = epGate_1;
    (&kernelContext_1)->epResidual_0 = epResidual_1;
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % 32U;
    uint col0_0 = group_0.x * 4U + lid_0 / 32U * 2U;
    uint units_0 = p_1->k_0 / 32U;
    uint code0_0 = col0_0 * units_0;
    uint _S4 = code0_0 + units_0;
    uint record0_0 = ((p_1->qparams_0) >> 2U) + col0_0 * (units_0 / 8U);
    uint _S5 = record0_0 + units_0 / 8U;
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
        uint4 q0_0 = (&kernelContext_1)->b_0[code0_0 + bl_0];
        uint4 q1_0 = (&kernelContext_1)->b_0[_S4 + bl_0];
        uint _S7 = 4U * bl_0;
        uint _S8 = bl_0 % 8U;
        float2 sc0_0 = subblockScale_0((&kernelContext_1)->b_0[record0_0 + bl_0 / 8U], _S8);
        float2 sc1_0 = subblockScale_0((&kernelContext_1)->b_0[_S5 + bl_0 / 8U], _S8);
        float3 s_1 = run8_0((&kernelContext_1)->a_0[_S7 + 3U], q0_0.w, q1_0.w, run8_0((&kernelContext_1)->a_0[_S7 + 2U], q0_0.z, q1_0.z, run8_0((&kernelContext_1)->a_0[_S7 + 1U], q0_0.y, q1_0.y, run8_0((&kernelContext_1)->a_0[_S7], q0_0.x, q1_0.x, float3(0.0) ))));
        float _S9 = s_1.z;
        float t0_0 = sc0_0.x * s_1.x - sc0_0.y * _S9;
        float t1_0 = sc1_0.x * s_1.y - sc1_0.y * _S9;
        int _S10 = int(_S6);
        float o0_0 = (simd_shuffle((t0_0), ushort((_S10))));
        float o1_0 = (simd_shuffle((t1_0), ushort((_S10))));
        if(lane_0 < 16U)
        {
            float _S11 = acc1_0 + t1_0 + o1_0;
            acc0_0 = acc0_0 + t0_0 + o0_0;
            acc1_0 = _S11;
        }
        b0_0 = b0_0 + 32U;
    }
    int _S12 = int(min(lane_0 + 8U, 31U));
    float o0_1 = (simd_shuffle((acc0_0), ushort((_S12))));
    float o1_1 = (simd_shuffle((acc1_0), ushort((_S12))));
    if(lane_0 < 8U)
    {
        float _S13 = acc1_0 + o1_1;
        acc0_0 = acc0_0 + o0_1;
        acc1_0 = _S13;
    }
    int _S14 = int(min(lane_0 + 4U, 31U));
    float o0_2 = (simd_shuffle((acc0_0), ushort((_S14))));
    float o1_2 = (simd_shuffle((acc1_0), ushort((_S14))));
    if(lane_0 < 4U)
    {
        float _S15 = acc1_0 + o1_2;
        acc0_0 = acc0_0 + o0_2;
        acc1_0 = _S15;
    }
    int _S16 = int(min(lane_0 + 2U, 31U));
    float o0_3 = (simd_shuffle((acc0_0), ushort((_S16))));
    float o1_3 = (simd_shuffle((acc1_0), ushort((_S16))));
    if(lane_0 < 2U)
    {
        float _S17 = acc1_0 + o1_3;
        acc0_0 = acc0_0 + o0_3;
        acc1_0 = _S17;
    }
    int _S18 = int(min(lane_0 + 1U, 31U));
    float o0_4 = (simd_shuffle((acc0_0), ushort((_S18))));
    float o1_4 = (simd_shuffle((acc1_0), ushort((_S18))));
    if(lane_0 < 1U)
    {
        float _S19 = acc1_0 + o1_4;
        acc0_0 = acc0_0 + o0_4;
        acc1_0 = _S19;
    }
    if(lane_0 == 0U)
    {
        store_0(col0_0, acc0_0, &kernelContext_1);
        store_0(col0_0 + 1U, acc1_0, &kernelContext_1);
    }
    return;
}

