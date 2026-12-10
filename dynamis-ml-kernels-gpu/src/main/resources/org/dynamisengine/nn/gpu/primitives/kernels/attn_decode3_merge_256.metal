#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S1;
    if(a_0 == 0.0)
    {
        _S1 = b_0 == 0.0;
    }
    else
    {
        _S1 = false;
    }
    if(_S1)
    {
        _S1 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S1 = false;
    }
    if(_S1)
    {
        return b_0;
    }
    float _S2;
    if(a_0 >= b_0)
    {
        _S2 = a_0;
    }
    else
    {
        _S2 = b_0;
    }
    return _S2;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S3;
    if(a_1 == 0.0)
    {
        _S3 = b_1 == 0.0;
    }
    else
    {
        _S3 = false;
    }
    if(_S3)
    {
        _S3 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S3 = false;
    }
    if(_S3)
    {
        return b_1;
    }
    float _S4;
    if(a_1 <= b_1)
    {
        _S4 = a_1;
    }
    else
    {
        _S4 = b_1;
    }
    return _S4;
}

float reproducibleExp_0(float x_0)
{
    float c_0 = jmin_0(jmax_0(x_0, -104.0), 89.0);
    float kf_0 = c_0 * 1.4426950216293335 + 1.2582912e+07 - 1.2582912e+07;
    float r_0 = fma(kf_0, 0.00021219444170129, fma(kf_0, -0.693359375, c_0));
    int k_0 = int(kf_0);
    int k1_0 = k_0 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_0 - k1_0 + int(127)) << 23U))));
}

float attentionExp_0(float x_1)
{
    float _S5;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S5 = reproducibleExp_0(x_1);
    }
    else
    {
        _S5 = exp(x_1);
    }
    return _S5;
}

float decodeExp_0(float x_2)
{
    float _S6;
    if(x_2 < -70.0)
    {
        _S6 = 0.0;
    }
    else
    {
        _S6 = attentionExp_0(x_2);
    }
    return _S6;
}

float bfly32_0(float x_3, uint lane_0)
{
    float _S7 = (simd_shuffle((x_3), ushort((int(lane_0 ^ 16U)))));
    float _S8 = x_3 + _S7;
    float _S9 = (simd_shuffle((_S8), ushort((int(lane_0 ^ 8U)))));
    float _S10 = _S8 + _S9;
    float _S11 = (simd_shuffle((_S10), ushort((int(lane_0 ^ 4U)))));
    float _S12 = _S10 + _S11;
    float _S13 = (simd_shuffle((_S12), ushort((int(lane_0 ^ 2U)))));
    float _S14 = _S12 + _S13;
    float _S15 = (simd_shuffle((_S14), ushort((int(lane_0 ^ 1U)))));
    return _S14 + _S15;
}

uint qF32ToF16_0(float f_0)
{
    uint x_4 = (as_type<uint>((f_0)));
    uint sign_0 = (x_4 >> 16U) & 32768U;
    uint e_0 = (x_4 >> 23U) & 255U;
    uint mant_0 = x_4 & 8388607U;
    uint h_0;
    if(e_0 == 255U)
    {
        uint _S16 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S16 | h_0;
    }
    int exp_0 = int(e_0) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S17;
    if(exp_0 <= int(0))
    {
        if(exp_0 < int(-10))
        {
            return sign_0;
        }
        uint mant_1 = mant_0 | 8388608U;
        uint shift_0 = uint(int(14) - exp_0);
        uint h_1 = mant_1 >> shift_0;
        uint rem_0 = mant_1 & ((1U << shift_0) - 1U);
        uint halfway_0 = 1U << (shift_0 - 1U);
        if(rem_0 > halfway_0)
        {
            _S17 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S17 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S17 = false;
            }
        }
        if(_S17)
        {
            h_0 = h_1 + 1U;
        }
        else
        {
            h_0 = h_1;
        }
        return sign_0 | h_0;
    }
    uint h_2 = (uint(exp_0) << 10U) | (mant_0 >> 13U);
    uint rem_1 = mant_0 & 8191U;
    if(rem_1 > 4096U)
    {
        _S17 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S17 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S17 = false;
        }
    }
    if(_S17)
    {
        h_0 = h_2 + 1U;
    }
    else
    {
        h_0 = h_2;
    }
    return sign_0 | h_0;
}

uint attnPack_0(float lo_0, float hi_0)
{
    return (qF32ToF16_0(lo_0)) | ((qF32ToF16_0(hi_0)) << 16U);
}

struct Decode2Params_0
{
    uint heads_0;
    uint kvHeads_0;
    uint queries_0;
    uint keys_0;
    uint headDim_0;
    float scale_0;
    uint pageSize_0;
    uint window_0;
    uint rowFirst_0;
    uint rowCount_0;
    uint partSize_0;
    uint partStride_0;
    uint partShift_0;
};

struct KernelContext_0
{
    Decode2Params_0 constant* p_0;
    float device* partials_0;
    uint device* o_0;
    array<float, int(256)> threadgroup* result_0;
};

[[kernel]] void attn_decode3_merge_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_1 [[buffer(2)]], float device* partials_1 [[buffer(0)]], uint device* o_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->partials_0 = partials_1;
    (&kernelContext_0)->o_0 = o_1;
    threadgroup array<float, int(256)> result_1;
    (&kernelContext_0)->result_0 = &result_1;
    uint tid_0 = local_0.x;
    uint lane_1 = tid_0 % 32U;
    uint sg_0 = tid_0 / 32U;
    uint row_0 = group_0.x;
    uint head_0 = group_0.y;
    uint _S18 = 2U * p_1->queries_0 * p_1->heads_0 * 32U;
    uint _S19 = (row_0 * p_1->heads_0 + head_0) * 32U + lane_1;
    uint _S20 = 2U * _S19;
    float device* _S21 = partials_1+_S20;
    float device* _S22 = partials_1+(_S20 + 1U);
    float m_0 = simd_max(*_S21);
    float w_0 = decodeExp_0(*_S21 - m_0);
    float s_0 = bfly32_0(*_S22 * w_0, lane_1);
    float _S23;
    if(s_0 == 0.0)
    {
        _S23 = 0.0;
    }
    else
    {
        _S23 = 1.0 / s_0;
    }
    uint d_0 = sg_0;
    for(;;)
    {
        if(d_0 < 256U)
        {
        }
        else
        {
            break;
        }
        float t_0 = bfly32_0(*((&kernelContext_0)->partials_0+(_S18 + _S19 * 256U + d_0)) * w_0, lane_1);
        if(lane_1 == 0U)
        {
            (*(&kernelContext_0)->result_0)[d_0] = t_0 * _S23;
        }
        d_0 = d_0 + 4U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(tid_0 < 128U)
    {
        uint _S24 = 2U * tid_0;
        *((&kernelContext_0)->o_0+((head_0 * p_1->queries_0 + row_0) * 128U + tid_0)) = attnPack_0((*(&kernelContext_0)->result_0)[_S24], (*(&kernelContext_0)->result_0)[_S24 + 1U]);
    }
    return;
}

