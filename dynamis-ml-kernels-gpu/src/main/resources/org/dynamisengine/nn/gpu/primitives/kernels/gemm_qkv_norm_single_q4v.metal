#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(5)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
struct QkvNormParams_0
{
    float eps_0;
    float invN_0;
};

struct KernelContext_0
{
    uint4 device* activations_0;
    QkvNormParams_0 constant* p_0;
    float device* normWeights_0;
    uint32_t device* qWeights_0;
    uint32_t device* kWeights_0;
    uint32_t device* vWeights_0;
    half device* output_0;
    array<float, int(256)> threadgroup* red_0;
    float threadgroup* rowStat_0;
};

float xAt_0(uint j_0, KernelContext_0 thread* kernelContext_0)
{
    return (as_type<half>((ushort)((((kernelContext_0->activations_0[j_0 / 8U][j_0 % 8U / 2U]) >> (16U * (j_0 & 1U))) & 65535U))));
}

float fixedRsqrt_0(float x_0)
{
    float _S1;
    if(!(x_0 > 0.0))
    {
        if(x_0 == 0.0)
        {
            _S1 = (as_type<float>((2139095040U)));
        }
        else
        {
            _S1 = (as_type<float>((2143289344U)));
        }
        return _S1;
    }
    if(x_0 == (as_type<float>((2139095040U))))
    {
        return 0.0;
    }
    float scale_0;
    if(x_0 < (as_type<float>((8388608U))))
    {
        _S1 = x_0 * 1.6777216e+07;
        scale_0 = 4096.0;
    }
    else
    {
        _S1 = x_0;
        scale_0 = 1.0;
    }
    float _S2 = (as_type<float>((1597463174U - ((as_type<uint>((_S1))) >> 1U))));
    float _S3 = 0.5 * _S1;
    float _S4 = - _S3;
    float _S5 = _S2 * fma(_S4, _S2 * _S2, 1.5);
    float _S6 = _S5 * fma(_S4, _S5 * _S5, 1.5);
    return _S6 * fma(_S4, _S6 * _S6, 1.5) * scale_0;
}

float normInverse_0(uint t_0, KernelContext_0 thread* kernelContext_1)
{
    float partial_0;
    uint _S7;
    uint _S8;
    uint _S9;
    for(;;)
    {
        uint j_1;
        for(;;)
        {
            for(;;)
            {
                j_1 = t_0;
                partial_0 = 0.0;
                for(;;)
                {
                    if(j_1 < 4096U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    float _S10 = xAt_0(j_1, kernelContext_1);
                    float _S11 = partial_0 + _S10 * _S10;
                    j_1 = j_1 + 256U;
                    partial_0 = _S11;
                }
                (*kernelContext_1->red_0)[t_0] = partial_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint lane_0 = t_0 + 64U;
                _S8 = lane_0;
                _S7 = lane_0;
                j_1 = lane_0;
                partial_0 = 0.0;
                for(;;)
                {
                    if(j_1 < 4096U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    float _S12 = xAt_0(j_1, kernelContext_1);
                    float _S13 = partial_0 + _S12 * _S12;
                    j_1 = j_1 + 256U;
                    partial_0 = _S13;
                }
                (*kernelContext_1->red_0)[lane_0] = partial_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint lane_1 = t_0 + 128U;
                _S9 = lane_1;
                j_1 = lane_1;
                partial_0 = 0.0;
                for(;;)
                {
                    if(j_1 < 4096U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    float _S14 = xAt_0(j_1, kernelContext_1);
                    float _S15 = partial_0 + _S14 * _S14;
                    j_1 = j_1 + 256U;
                    partial_0 = _S15;
                }
                (*kernelContext_1->red_0)[lane_1] = partial_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint lane_2 = t_0 + 192U;
                j_1 = lane_2;
                partial_0 = 0.0;
                for(;;)
                {
                    if(j_1 < 4096U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    float _S16 = xAt_0(j_1, kernelContext_1);
                    float _S17 = partial_0 + _S16 * _S16;
                    j_1 = j_1 + 256U;
                    partial_0 = _S17;
                }
                (*kernelContext_1->red_0)[lane_2] = partial_0;
                break;
            }
            break;
        }
        break;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 128U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[_S9];
    }
    (*kernelContext_1->red_0)[_S8] = (*kernelContext_1->red_0)[_S8] + (*kernelContext_1->red_0)[_S7 + 128U];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 64U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[_S8];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 32U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 32U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 16U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 16U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 8U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 8U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 4U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 4U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 2U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 2U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 1U)
    {
        (*kernelContext_1->red_0)[t_0] = (*kernelContext_1->red_0)[t_0] + (*kernelContext_1->red_0)[t_0 + 1U];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 == 0U)
    {
        *kernelContext_1->rowStat_0 = (*kernelContext_1->red_0)[int(0)];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float first_0 = *kernelContext_1->rowStat_0;
    float var_0;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        var_0 = first_0 * kernelContext_1->p_0->invN_0;
    }
    else
    {
        var_0 = first_0 / 4096.0;
    }
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        partial_0 = fixedRsqrt_0(var_0 + kernelContext_1->p_0->eps_0);
    }
    else
    {
        partial_0 = rsqrt(var_0 + kernelContext_1->p_0->eps_0);
    }
    return partial_0;
}

uint4 normed8_0(uint j0_0, float inv_0, KernelContext_0 thread* kernelContext_2)
{
    float _S18 = xAt_0(j0_0, kernelContext_2);
    uint lo_0 = (as_type<ushort>((half)((_S18 * inv_0 * kernelContext_2->normWeights_0[j0_0]))));
    uint _S19 = j0_0 + 1U;
    float _S20 = xAt_0(_S19, kernelContext_2);
    thread uint4 out_0;
    out_0.x = lo_0 | ((as_type<ushort>((half)((_S20 * inv_0 * kernelContext_2->normWeights_0[_S19])))) << 16U);
    uint j_2 = j0_0 + 2U;
    float _S21 = xAt_0(j_2, kernelContext_2);
    uint lo_1 = (as_type<ushort>((half)((_S21 * inv_0 * kernelContext_2->normWeights_0[j_2]))));
    uint _S22 = j_2 + 1U;
    float _S23 = xAt_0(_S22, kernelContext_2);
    out_0.y = lo_1 | ((as_type<ushort>((half)((_S23 * inv_0 * kernelContext_2->normWeights_0[_S22])))) << 16U);
    uint j_3 = j0_0 + 4U;
    float _S24 = xAt_0(j_3, kernelContext_2);
    uint lo_2 = (as_type<ushort>((half)((_S24 * inv_0 * kernelContext_2->normWeights_0[j_3]))));
    uint _S25 = j_3 + 1U;
    float _S26 = xAt_0(_S25, kernelContext_2);
    out_0.z = lo_2 | ((as_type<ushort>((half)((_S26 * inv_0 * kernelContext_2->normWeights_0[_S25])))) << 16U);
    uint j_4 = j0_0 + 6U;
    float _S27 = xAt_0(j_4, kernelContext_2);
    uint lo_3 = (as_type<ushort>((half)((_S27 * inv_0 * kernelContext_2->normWeights_0[j_4]))));
    uint _S28 = j_4 + 1U;
    float _S29 = xAt_0(_S28, kernelContext_2);
    out_0.w = lo_3 | ((as_type<ushort>((half)((_S29 * inv_0 * kernelContext_2->normWeights_0[_S28])))) << 16U);
    return out_0;
}

float readHalf_0(uint x_1)
{
    return (as_type<half>((ushort)((x_1 & 65535U))));
}

float activationSum8_0(uint4 av_0, float sum_0)
{
    return sum_0 + readHalf_0(av_0[0U]) + readHalf_0((av_0[0U]) >> 16U) + readHalf_0(av_0[1U]) + readHalf_0((av_0[1U]) >> 16U) + readHalf_0(av_0[2U]) + readHalf_0((av_0[2U]) >> 16U) + readHalf_0(av_0[3U]) + readHalf_0((av_0[3U]) >> 16U);
}

uint4 load4_0(uint32_t device* w_0, uint byteAddress_0)
{
    uint _S30 = as_type<uint>(w_0[(uint(int(byteAddress_0)))>>2]);
    uint _S31 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 4U)))>>2]);
    uint _S32 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 8U)))>>2]);
    uint _S33 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 12U)))>>2]);
    return uint4(_S30, _S31, _S32, _S33);
}

float dot8_0(uint4 av_1, uint low_0, uint high_0, bool q6_0, float sum_1)
{
    uint code_0 = (low_0 >> 0U) & 15U;
    float value_0 = readHalf_0((av_1[0U]) >> 0U);
    int q_0;
    if(q6_0)
    {
        q_0 = int(code_0 | (((high_0 >> 0U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_0);
    }
    float _S34 = fma(value_0, float(q_0), sum_1);
    uint code_1 = (low_0 >> 4U) & 15U;
    float value_1 = readHalf_0((av_1[0U]) >> 16U);
    if(q6_0)
    {
        q_0 = int(code_1 | (((high_0 >> 2U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_1);
    }
    float _S35 = fma(value_1, float(q_0), _S34);
    uint code_2 = (low_0 >> 8U) & 15U;
    float value_2 = readHalf_0((av_1[1U]) >> 0U);
    if(q6_0)
    {
        q_0 = int(code_2 | (((high_0 >> 4U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_2);
    }
    float _S36 = fma(value_2, float(q_0), _S35);
    uint code_3 = (low_0 >> 12U) & 15U;
    float value_3 = readHalf_0((av_1[1U]) >> 16U);
    if(q6_0)
    {
        q_0 = int(code_3 | (((high_0 >> 6U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_3);
    }
    float _S37 = fma(value_3, float(q_0), _S36);
    uint code_4 = (low_0 >> 16U) & 15U;
    float value_4 = readHalf_0((av_1[2U]) >> 0U);
    if(q6_0)
    {
        q_0 = int(code_4 | (((high_0 >> 8U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_4);
    }
    float _S38 = fma(value_4, float(q_0), _S37);
    uint code_5 = (low_0 >> 20U) & 15U;
    float value_5 = readHalf_0((av_1[2U]) >> 16U);
    if(q6_0)
    {
        q_0 = int(code_5 | (((high_0 >> 10U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_5);
    }
    float _S39 = fma(value_5, float(q_0), _S38);
    uint code_6 = (low_0 >> 24U) & 15U;
    float value_6 = readHalf_0((av_1[3U]) >> 0U);
    if(q6_0)
    {
        q_0 = int(code_6 | (((high_0 >> 12U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_6);
    }
    float _S40 = fma(value_6, float(q_0), _S39);
    uint code_7 = (low_0 >> 28U) & 15U;
    float value_7 = readHalf_0((av_1[3U]) >> 16U);
    if(q6_0)
    {
        q_0 = int(code_7 | (((high_0 >> 14U) & 3U) << 4U)) - int(32);
    }
    else
    {
        q_0 = int(code_7);
    }
    float _S41 = fma(value_7, float(q_0), _S40);
    return _S41;
}

float q4Term_0(uint32_t device* w_1, uint rows_0, uint row_0, uint unit_0, uint4 a0_0, uint4 a1_0, uint4 a2_0, uint4 a3_0, float sumA_0)
{
    uint address_0 = row_0 * 128U + unit_0;
    uint4 low_1 = load4_0(w_1, 16U * address_0);
    uint sub_0 = unit_0 & 7U;
    uint4 param_0 = load4_0(w_1, rows_0 * 4096U / 2U + address_0 / 8U * 16U);
    uint shift_0 = 8U * (sub_0 & 3U);
    uint s_0 = ((param_0.y) >> shift_0) & 255U;
    uint m_0 = ((param_0.z) >> shift_0) & 255U;
    uint sm_0 = ((param_0.w) >> shift_0) & 255U;
    bool _S42 = sub_0 < 4U;
    uint sc_0;
    if(_S42)
    {
        sc_0 = s_0 & 63U;
    }
    else
    {
        sc_0 = (sm_0 & 15U) | ((s_0 >> 6U) << 4U);
    }
    uint mn_0;
    if(_S42)
    {
        mn_0 = m_0 & 63U;
    }
    else
    {
        mn_0 = (sm_0 >> 4U) | ((m_0 >> 6U) << 4U);
    }
    uint _S43 = param_0.x;
    return readHalf_0(_S43) * float(sc_0) * dot8_0(a3_0, low_1.w, 0U, false, dot8_0(a2_0, low_1.z, 0U, false, dot8_0(a1_0, low_1.y, 0U, false, dot8_0(a0_0, low_1.x, 0U, false, 0.0)))) - readHalf_0(_S43 >> 16U) * float(mn_0) * sumA_0;
}

float tree_0(float acc_0, uint lane_3, uint simdLane_0)
{
    uint base_0 = simdLane_0 - lane_3;
    float _S44 = (simd_shuffle((acc_0), ushort((int(base_0 + ((lane_3 + 8U) & 15U))))));
    float _S45 = acc_0 + _S44;
    float _S46 = (simd_shuffle((_S45), ushort((int(base_0 + ((lane_3 + 4U) & 15U))))));
    float _S47 = _S45 + _S46;
    float _S48 = (simd_shuffle((_S47), ushort((int(base_0 + ((lane_3 + 2U) & 15U))))));
    float _S49 = _S47 + _S48;
    float _S50 = (simd_shuffle((_S49), ushort((int(base_0 + ((lane_3 + 1U) & 15U))))));
    return _S49 + _S50;
}

[[kernel]] void gemm_qkv_norm_single_q4v(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], uint4 device* activations_1 [[buffer(0)]], QkvNormParams_0 constant* p_1 [[buffer(6)]], float device* normWeights_1 [[buffer(5)]], uint32_t device* qWeights_1 [[buffer(1)]], uint32_t device* kWeights_1 [[buffer(2)]], uint32_t device* vWeights_1 [[buffer(3)]], half device* output_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->activations_0 = activations_1;
    (&kernelContext_3)->p_0 = p_1;
    (&kernelContext_3)->normWeights_0 = normWeights_1;
    (&kernelContext_3)->qWeights_0 = qWeights_1;
    (&kernelContext_3)->kWeights_0 = kWeights_1;
    (&kernelContext_3)->vWeights_0 = vWeights_1;
    (&kernelContext_3)->output_0 = output_1;
    threadgroup array<float, int(256)> red_1;
    (&kernelContext_3)->red_0 = &red_1;
    threadgroup float rowStat_1;
    (&kernelContext_3)->rowStat_0 = &rowStat_1;
    uint _S51 = group_0.x;
    bool _S52;
    if(_S51 >= 384U)
    {
        _S52 = true;
    }
    else
    {
        _S52 = (group_0.y) != 0U;
    }
    if(_S52)
    {
        _S52 = true;
    }
    else
    {
        _S52 = (group_0.z) != 0U;
    }
    if(_S52)
    {
        return;
    }
    uint _S53 = thread_0.x;
    uint lane_4 = _S53 % 16U;
    float _S54 = normInverse_0(_S53, &kernelContext_3);
    uint first_1 = _S51 * 16U + _S53 / 16U * 4U;
    bool _S55 = first_1 < 4096U;
    uint _S56;
    if(_S55)
    {
        _S56 = first_1;
    }
    else
    {
        if(first_1 < 5120U)
        {
            _S56 = first_1 - 4096U;
        }
        else
        {
            _S56 = first_1 - 4096U - 1024U;
        }
    }
    int _S57;
    if(_S55)
    {
        _S57 = int(0);
    }
    else
    {
        if(first_1 < 5120U)
        {
            _S57 = int(1);
        }
        else
        {
            _S57 = int(2);
        }
    }
    uint which_0 = uint(_S57);
    bool _S58 = which_0 == 0U;
    uint _S59;
    if(_S58)
    {
        _S59 = 4096U;
    }
    else
    {
        _S59 = 1024U;
    }
    thread array<float, int(4)> acc_1;
    acc_1[0U] = 0.0;
    acc_1[1U] = 0.0;
    acc_1[2U] = 0.0;
    acc_1[3U] = 0.0;
    uint unit_1 = lane_4;
    for(;;)
    {
        if(unit_1 < 128U)
        {
        }
        else
        {
            break;
        }
        uint _S60 = 32U * unit_1;
        uint4 _S61 = normed8_0(_S60, _S54, &kernelContext_3);
        uint4 _S62 = normed8_0(_S60 + 8U, _S54, &kernelContext_3);
        uint4 _S63 = normed8_0(_S60 + 16U, _S54, &kernelContext_3);
        uint4 _S64 = normed8_0(_S60 + 24U, _S54, &kernelContext_3);
        float _S65 = activationSum8_0(_S64, activationSum8_0(_S63, activationSum8_0(_S62, activationSum8_0(_S61, 0.0))));
        if(_S58)
        {
            acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_3)->qWeights_0, _S59, _S56, unit_1, _S61, _S62, _S63, _S64, _S65);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_3)->kWeights_0, _S59, _S56, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
            else
            {
                acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_3)->vWeights_0, _S59, _S56, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
        }
        uint row_1 = _S56 + 1U;
        if(_S58)
        {
            acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_3)->qWeights_0, _S59, row_1, unit_1, _S61, _S62, _S63, _S64, _S65);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_3)->kWeights_0, _S59, row_1, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
            else
            {
                acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_3)->vWeights_0, _S59, row_1, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
        }
        uint row_2 = _S56 + 2U;
        if(_S58)
        {
            acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_3)->qWeights_0, _S59, row_2, unit_1, _S61, _S62, _S63, _S64, _S65);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_3)->kWeights_0, _S59, row_2, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
            else
            {
                acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_3)->vWeights_0, _S59, row_2, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
        }
        uint row_3 = _S56 + 3U;
        if(_S58)
        {
            acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_3)->qWeights_0, _S59, row_3, unit_1, _S61, _S62, _S63, _S64, _S65);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_3)->kWeights_0, _S59, row_3, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
            else
            {
                acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_3)->vWeights_0, _S59, row_3, unit_1, _S61, _S62, _S63, _S64, _S65);
            }
        }
        unit_1 = unit_1 + 16U;
    }
    uint _S66 = _S53 & 31U;
    float total_0 = tree_0(acc_1[0U], lane_4, _S66);
    bool _S67 = lane_4 == 0U;
    if(_S67)
    {
        *((&kernelContext_3)->output_0+first_1) = half(total_0);
    }
    float total_1 = tree_0(acc_1[1U], lane_4, _S66);
    if(_S67)
    {
        *((&kernelContext_3)->output_0+(first_1 + 1U)) = half(total_1);
    }
    float total_2 = tree_0(acc_1[2U], lane_4, _S66);
    if(_S67)
    {
        *((&kernelContext_3)->output_0+(first_1 + 2U)) = half(total_2);
    }
    float total_3 = tree_0(acc_1[3U], lane_4, _S66);
    if(_S67)
    {
        *((&kernelContext_3)->output_0+(first_1 + 3U)) = half(total_3);
    }
    return;
}

