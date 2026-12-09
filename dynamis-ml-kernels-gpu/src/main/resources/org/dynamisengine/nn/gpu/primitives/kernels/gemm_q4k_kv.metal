#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_TPC_0 [[function_constant(4)]];
constant uint TPC_0 = is_function_constant_defined(fc_TPC_0) ? fc_TPC_0 : 16U;
constant uint fc_PIPE_0 [[function_constant(5)]];
constant uint PIPE_0 = is_function_constant_defined(fc_PIPE_0) ? fc_PIPE_0 : 0U;
struct KernelContext_0
{
    uint device* activations_0;
    uint32_t device* weights_0;
    half device* output_0;
};

uint4 activationWords_0(uint chunk_0, KernelContext_0 thread* kernelContext_0)
{
    uint word_0 = chunk_0 * 4U;
    return uint4(kernelContext_0->activations_0[word_0], kernelContext_0->activations_0[word_0 + 1U], kernelContext_0->activations_0[word_0 + 2U], kernelContext_0->activations_0[word_0 + 3U]);
}

float readHalf_0(uint x_0)
{
    return (as_type<half>((ushort)((x_0 & 65535U))));
}

float activationSum8_0(uint4 av_0, float sum_0)
{
    return sum_0 + readHalf_0(av_0[0U]) + readHalf_0((av_0[0U]) >> 16U) + readHalf_0(av_0[1U]) + readHalf_0((av_0[1U]) >> 16U) + readHalf_0(av_0[2U]) + readHalf_0((av_0[2U]) >> 16U) + readHalf_0(av_0[3U]) + readHalf_0((av_0[3U]) >> 16U);
}

uint4 packedWords_0(uint byteAddress_0, KernelContext_0 thread* kernelContext_1)
{
    uint _S1 = as_type<uint>(kernelContext_1->weights_0[(uint(int(byteAddress_0)))>>2]);
    uint _S2 = as_type<uint>(kernelContext_1->weights_0[(uint(int(byteAddress_0 + 4U)))>>2]);
    uint _S3 = as_type<uint>(kernelContext_1->weights_0[(uint(int(byteAddress_0 + 8U)))>>2]);
    uint _S4 = as_type<uint>(kernelContext_1->weights_0[(uint(int(byteAddress_0 + 12U)))>>2]);
    return uint4(_S1, _S2, _S3, _S4);
}

float dot8_0(uint4 av_1, uint low_0, uint high_0, float sum_1)
{
    return fma(readHalf_0((av_1[3U]) >> 16U), float(int((low_0 >> 28U) & 15U)), fma(readHalf_0((av_1[3U]) >> 0U), float(int((low_0 >> 24U) & 15U)), fma(readHalf_0((av_1[2U]) >> 16U), float(int((low_0 >> 20U) & 15U)), fma(readHalf_0((av_1[2U]) >> 0U), float(int((low_0 >> 16U) & 15U)), fma(readHalf_0((av_1[1U]) >> 16U), float(int((low_0 >> 12U) & 15U)), fma(readHalf_0((av_1[1U]) >> 0U), float(int((low_0 >> 8U) & 15U)), fma(readHalf_0((av_1[0U]) >> 16U), float(int((low_0 >> 4U) & 15U)), fma(readHalf_0((av_1[0U]) >> 0U), float(int((low_0 >> 0U) & 15U)), sum_1))))))));
}

float2 unitTerms_0(uint row_0, uint unit_0, uint4 a0_0, uint4 a1_0, uint4 a2_0, uint4 a3_0, float sumA_0, KernelContext_0 thread* kernelContext_2)
{
    uint address_0 = row_0 * 128U + unit_0;
    uint4 _S5 = packedWords_0(16U * address_0, kernelContext_2);
    uint sub_0 = unit_0 & 7U;
    uint4 _S6 = packedWords_0(2097152U + address_0 / 8U * 16U, kernelContext_2);
    uint shift_0 = 8U * (sub_0 & 3U);
    uint s_0 = ((_S6.y) >> shift_0) & 255U;
    uint m_0 = ((_S6.z) >> shift_0) & 255U;
    uint sm_0 = ((_S6.w) >> shift_0) & 255U;
    bool _S7 = sub_0 < 4U;
    uint sc_0;
    if(_S7)
    {
        sc_0 = s_0 & 63U;
    }
    else
    {
        sc_0 = (sm_0 & 15U) | ((s_0 >> 6U) << 4U);
    }
    uint mn_0;
    if(_S7)
    {
        mn_0 = m_0 & 63U;
    }
    else
    {
        mn_0 = (sm_0 >> 4U) | ((m_0 >> 6U) << 4U);
    }
    uint _S8 = _S6.x;
    return float2(readHalf_0(_S8) * float(sc_0) * dot8_0(a3_0, _S5.w, 0U, dot8_0(a2_0, _S5.z, 0U, dot8_0(a1_0, _S5.y, 0U, dot8_0(a0_0, _S5.x, 0U, 0.0)))) - readHalf_0(_S8 >> 16U) * float(mn_0) * sumA_0, 0.0);
}

float addUnit_0(float acc_0, float2 t_0)
{
    return acc_0 + t_0.x;
}

[[kernel]] void gemm_q4k_kv(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], uint device* activations_1 [[buffer(0)]], uint32_t device* weights_1 [[buffer(1)]], half device* output_1 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->activations_0 = activations_1;
    (&kernelContext_3)->weights_0 = weights_1;
    (&kernelContext_3)->output_0 = output_1;
    uint _S9 = group_0.x;
    uint _S10 = 64U / TPC_0;
    uint _S11 = 1024U / _S10;
    bool pipelined_0;
    if(_S9 >= _S11)
    {
        pipelined_0 = true;
    }
    else
    {
        pipelined_0 = (group_0.y) != 0U;
    }
    if(pipelined_0)
    {
        pipelined_0 = true;
    }
    else
    {
        pipelined_0 = (group_0.z) != 0U;
    }
    if(pipelined_0)
    {
        return;
    }
    uint _S12 = thread_0.x;
    uint lane_0 = _S12 % TPC_0;
    uint _S13 = 64U / TPC_0;
    uint _S14 = _S9 * _S13;
    uint _S15 = _S12 / TPC_0;
    uint row_1 = _S14 + _S15;
    bool _S16 = TPC_0 == 32U;
    if(_S16)
    {
        pipelined_0 = PIPE_0 != 0U;
    }
    else
    {
        pipelined_0 = false;
    }
    float2 _S17 = float2(0.0) ;
    float2 prev_0 = _S17;
    float acc_1 = 0.0;
    float2 other_0 = _S17;
    float acc8_0 = 0.0;
    uint unit_1 = lane_0;
    for(;;)
    {
        uint unit_2 = unit_1 + TPC_0;
        if(unit_1 < 128U)
        {
        }
        else
        {
            break;
        }
        bool _S18;
        if(pipelined_0)
        {
            _S18 = unit_1 >= TPC_0;
        }
        else
        {
            _S18 = false;
        }
        if(_S18)
        {
            int _S19 = int((lane_0 + 16U) & 31U);
            float _S20 = (simd_shuffle((prev_0.x), ushort((_S19))));
            float _S21 = (simd_shuffle((prev_0.y), ushort((_S19))));
            other_0 = float2(_S20, _S21);
        }
        uint _S22 = 4U * unit_1;
        uint4 _S23 = activationWords_0(_S22, &kernelContext_3);
        uint4 _S24 = activationWords_0(_S22 + 1U, &kernelContext_3);
        uint4 _S25 = activationWords_0(_S22 + 2U, &kernelContext_3);
        uint4 _S26 = activationWords_0(_S22 + 3U, &kernelContext_3);
        float2 _S27 = unitTerms_0(row_1, unit_1, _S23, _S24, _S25, _S26, activationSum8_0(_S26, activationSum8_0(_S25, activationSum8_0(_S24, activationSum8_0(_S23, 0.0)))), &kernelContext_3);
        float acc_2;
        float acc8_1;
        if(pipelined_0)
        {
            bool _S28;
            if(unit_1 >= TPC_0)
            {
                _S28 = lane_0 < 16U;
            }
            else
            {
                _S28 = false;
            }
            if(_S28)
            {
                acc_2 = addUnit_0(addUnit_0(acc_1, prev_0), other_0);
            }
            else
            {
                acc_2 = acc_1;
            }
            prev_0 = _S27;
            acc_1 = acc_2;
            acc8_1 = acc8_0;
        }
        else
        {
            if(_S16)
            {
                int _S29 = int((lane_0 + 16U) & 31U);
                float _S30 = (simd_shuffle((_S27.x), ushort((_S29))));
                float _S31 = (simd_shuffle((_S27.y), ushort((_S29))));
                float2 other_1 = float2(_S30, _S31);
                if(lane_0 < 16U)
                {
                    acc_2 = addUnit_0(addUnit_0(acc_1, _S27), other_1);
                }
                else
                {
                    acc_2 = acc_1;
                }
                acc8_1 = acc8_0;
            }
            else
            {
                if((unit_1 % 16U) >= TPC_0)
                {
                    float _S32 = addUnit_0(acc8_0, _S27);
                    acc_2 = acc_1;
                    acc8_1 = _S32;
                }
                else
                {
                    acc_2 = addUnit_0(acc_1, _S27);
                    acc8_1 = acc8_0;
                }
            }
            acc_1 = acc_2;
        }
        acc8_0 = acc8_1;
        unit_1 = unit_2;
    }
    if(pipelined_0)
    {
        int _S33 = int((lane_0 + 16U) & 31U);
        float _S34 = (simd_shuffle((prev_0.x), ushort((_S33))));
        float _S35 = (simd_shuffle((prev_0.y), ushort((_S33))));
        float2 other_2 = float2(_S34, _S35);
        if(lane_0 < 16U)
        {
            acc_1 = addUnit_0(addUnit_0(acc_1, prev_0), other_2);
        }
    }
    uint holders_0;
    if(_S16)
    {
        holders_0 = 16U;
    }
    else
    {
        holders_0 = TPC_0;
    }
    uint base_0 = (_S12 & 31U) - lane_0;
    if(TPC_0 == 8U)
    {
        acc_1 = acc_1 + acc8_0;
    }
    else
    {
        float _S36 = (simd_shuffle((acc_1), ushort((int(base_0 + ((lane_0 + 8U) & 15U))))));
        acc_1 = acc_1 + _S36;
    }
    uint _S37 = (lane_0 + 4U) % holders_0;
    float _S38 = (simd_shuffle((acc_1), ushort((int(base_0 + _S37)))));
    float acc_3 = acc_1 + _S38;
    uint _S39 = (lane_0 + 2U) % holders_0;
    float _S40 = (simd_shuffle((acc_3), ushort((int(base_0 + _S39)))));
    float acc_4 = acc_3 + _S40;
    uint _S41 = (lane_0 + 1U) % holders_0;
    float _S42 = (simd_shuffle((acc_4), ushort((int(base_0 + _S41)))));
    float acc_5 = acc_4 + _S42;
    if(lane_0 == 0U)
    {
        *((&kernelContext_3)->output_0+row_1) = half(acc_5);
    }
    return;
}

