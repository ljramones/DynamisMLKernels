#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
float readHalf_0(uint x_0)
{
    return (as_type<half>((ushort)((x_0 & 65535U))));
}

float activationSum8_0(uint4 av_0, float sum_0)
{
    return sum_0 + readHalf_0(av_0[0U]) + readHalf_0((av_0[0U]) >> 16U) + readHalf_0(av_0[1U]) + readHalf_0((av_0[1U]) >> 16U) + readHalf_0(av_0[2U]) + readHalf_0((av_0[2U]) >> 16U) + readHalf_0(av_0[3U]) + readHalf_0((av_0[3U]) >> 16U);
}

uint4 load4_0(uint32_t device* w_0, uint byteAddress_0)
{
    uint _S1 = as_type<uint>(w_0[(uint(int(byteAddress_0)))>>2]);
    uint _S2 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 4U)))>>2]);
    uint _S3 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 8U)))>>2]);
    uint _S4 = as_type<uint>(w_0[(uint(int(byteAddress_0 + 12U)))>>2]);
    return uint4(_S1, _S2, _S3, _S4);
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
    float _S5 = fma(value_0, float(q_0), sum_1);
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
    float _S6 = fma(value_1, float(q_0), _S5);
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
    float _S7 = fma(value_2, float(q_0), _S6);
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
    float _S8 = fma(value_3, float(q_0), _S7);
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
    float _S9 = fma(value_4, float(q_0), _S8);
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
    float _S10 = fma(value_5, float(q_0), _S9);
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
    float _S11 = fma(value_6, float(q_0), _S10);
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
    float _S12 = fma(value_7, float(q_0), _S11);
    return _S12;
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
    bool _S13 = sub_0 < 4U;
    uint sc_0;
    if(_S13)
    {
        sc_0 = s_0 & 63U;
    }
    else
    {
        sc_0 = (sm_0 & 15U) | ((s_0 >> 6U) << 4U);
    }
    uint mn_0;
    if(_S13)
    {
        mn_0 = m_0 & 63U;
    }
    else
    {
        mn_0 = (sm_0 >> 4U) | ((m_0 >> 6U) << 4U);
    }
    uint _S14 = param_0.x;
    return readHalf_0(_S14) * float(sc_0) * dot8_0(a3_0, low_1.w, 0U, false, dot8_0(a2_0, low_1.z, 0U, false, dot8_0(a1_0, low_1.y, 0U, false, dot8_0(a0_0, low_1.x, 0U, false, 0.0)))) - readHalf_0(_S14 >> 16U) * float(mn_0) * sumA_0;
}

float tree_0(float acc_0, uint lane_0, uint simdLane_0)
{
    uint base_0 = simdLane_0 - lane_0;
    float _S15 = (simd_shuffle((acc_0), ushort((int(base_0 + ((lane_0 + 8U) & 15U))))));
    float _S16 = acc_0 + _S15;
    float _S17 = (simd_shuffle((_S16), ushort((int(base_0 + ((lane_0 + 4U) & 15U))))));
    float _S18 = _S16 + _S17;
    float _S19 = (simd_shuffle((_S18), ushort((int(base_0 + ((lane_0 + 2U) & 15U))))));
    float _S20 = _S18 + _S19;
    float _S21 = (simd_shuffle((_S20), ushort((int(base_0 + ((lane_0 + 1U) & 15U))))));
    return _S20 + _S21;
}

struct KernelContext_0
{
    uint4 device* activations_0;
    uint32_t device* qWeights_0;
    uint32_t device* kWeights_0;
    uint32_t device* vWeights_0;
    half device* output_0;
};

[[kernel]] void gemm_qkv_single_q4v(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], uint4 device* activations_1 [[buffer(0)]], uint32_t device* qWeights_1 [[buffer(1)]], uint32_t device* kWeights_1 [[buffer(2)]], uint32_t device* vWeights_1 [[buffer(3)]], half device* output_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->activations_0 = activations_1;
    (&kernelContext_0)->qWeights_0 = qWeights_1;
    (&kernelContext_0)->kWeights_0 = kWeights_1;
    (&kernelContext_0)->vWeights_0 = vWeights_1;
    (&kernelContext_0)->output_0 = output_1;
    uint _S22 = group_0.x;
    bool _S23;
    if(_S22 >= 384U)
    {
        _S23 = true;
    }
    else
    {
        _S23 = (group_0.y) != 0U;
    }
    if(_S23)
    {
        _S23 = true;
    }
    else
    {
        _S23 = (group_0.z) != 0U;
    }
    if(_S23)
    {
        return;
    }
    uint _S24 = thread_0.x;
    uint lane_1 = _S24 % 16U;
    uint first_0 = _S22 * 16U + _S24 / 16U * 4U;
    bool _S25 = first_0 < 4096U;
    uint _S26;
    if(_S25)
    {
        _S26 = first_0;
    }
    else
    {
        if(first_0 < 5120U)
        {
            _S26 = first_0 - 4096U;
        }
        else
        {
            _S26 = first_0 - 4096U - 1024U;
        }
    }
    int _S27;
    if(_S25)
    {
        _S27 = int(0);
    }
    else
    {
        if(first_0 < 5120U)
        {
            _S27 = int(1);
        }
        else
        {
            _S27 = int(2);
        }
    }
    uint which_0 = uint(_S27);
    bool _S28 = which_0 == 0U;
    uint _S29;
    if(_S28)
    {
        _S29 = 4096U;
    }
    else
    {
        _S29 = 1024U;
    }
    thread array<float, int(4)> acc_1;
    acc_1[0U] = 0.0;
    acc_1[1U] = 0.0;
    acc_1[2U] = 0.0;
    acc_1[3U] = 0.0;
    uint unit_1 = lane_1;
    for(;;)
    {
        if(unit_1 < 128U)
        {
        }
        else
        {
            break;
        }
        uint _S30 = 4U * unit_1;
        uint4 a0_1 = (&kernelContext_0)->activations_0[_S30];
        uint4 a1_1 = (&kernelContext_0)->activations_0[_S30 + 1U];
        uint4 a2_1 = (&kernelContext_0)->activations_0[_S30 + 2U];
        uint4 a3_1 = (&kernelContext_0)->activations_0[_S30 + 3U];
        float _S31 = activationSum8_0(a3_1, activationSum8_0(a2_1, activationSum8_0(a1_1, activationSum8_0(a0_1, 0.0))));
        if(_S28)
        {
            acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_0)->qWeights_0, _S29, _S26, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_0)->kWeights_0, _S29, _S26, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
            else
            {
                acc_1[0U] = acc_1[0U] + q4Term_0((&kernelContext_0)->vWeights_0, _S29, _S26, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
        }
        uint row_1 = _S26 + 1U;
        if(_S28)
        {
            acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_0)->qWeights_0, _S29, row_1, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_0)->kWeights_0, _S29, row_1, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
            else
            {
                acc_1[1U] = acc_1[1U] + q4Term_0((&kernelContext_0)->vWeights_0, _S29, row_1, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
        }
        uint row_2 = _S26 + 2U;
        if(_S28)
        {
            acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_0)->qWeights_0, _S29, row_2, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_0)->kWeights_0, _S29, row_2, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
            else
            {
                acc_1[2U] = acc_1[2U] + q4Term_0((&kernelContext_0)->vWeights_0, _S29, row_2, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
        }
        uint row_3 = _S26 + 3U;
        if(_S28)
        {
            acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_0)->qWeights_0, _S29, row_3, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
        }
        else
        {
            if(which_0 == 1U)
            {
                acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_0)->kWeights_0, _S29, row_3, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
            else
            {
                acc_1[3U] = acc_1[3U] + q4Term_0((&kernelContext_0)->vWeights_0, _S29, row_3, unit_1, a0_1, a1_1, a2_1, a3_1, _S31);
            }
        }
        unit_1 = unit_1 + 16U;
    }
    uint _S32 = _S24 & 31U;
    float total_0 = tree_0(acc_1[0U], lane_1, _S32);
    bool _S33 = lane_1 == 0U;
    if(_S33)
    {
        *((&kernelContext_0)->output_0+first_0) = half(total_0);
    }
    float total_1 = tree_0(acc_1[1U], lane_1, _S32);
    if(_S33)
    {
        *((&kernelContext_0)->output_0+(first_0 + 1U)) = half(total_1);
    }
    float total_2 = tree_0(acc_1[2U], lane_1, _S32);
    if(_S33)
    {
        *((&kernelContext_0)->output_0+(first_0 + 2U)) = half(total_2);
    }
    float total_3 = tree_0(acc_1[3U], lane_1, _S32);
    if(_S33)
    {
        *((&kernelContext_0)->output_0+(first_0 + 3U)) = half(total_3);
    }
    return;
}

