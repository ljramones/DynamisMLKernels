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
float readHalf_0(uint x_0)
{
    return (as_type<half>((ushort)((x_0 & 65535U))));
}

float dot8_0(uint4 av_0, uint low_0, uint high_0, float sum_0)
{
    return fma(readHalf_0((av_0[3U]) >> 16U), float(int(((low_0 >> 28U) & 15U) | (((high_0 >> 14U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[3U]) >> 0U), float(int(((low_0 >> 24U) & 15U) | (((high_0 >> 12U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[2U]) >> 16U), float(int(((low_0 >> 20U) & 15U) | (((high_0 >> 10U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[2U]) >> 0U), float(int(((low_0 >> 16U) & 15U) | (((high_0 >> 8U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[1U]) >> 16U), float(int(((low_0 >> 12U) & 15U) | (((high_0 >> 6U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[1U]) >> 0U), float(int(((low_0 >> 8U) & 15U) | (((high_0 >> 4U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[0U]) >> 16U), float(int(((low_0 >> 4U) & 15U) | (((high_0 >> 2U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[0U]) >> 0U), float(int(((low_0 >> 0U) & 15U) | (((high_0 >> 0U) & 3U) << 4U)) - int(32)), sum_0))))))));
}

struct KernelContext_0
{
    uint4 device* activations_0;
    uint4 device* packedVectors_0;
    uint32_t device* weights_0;
    half device* output_0;
    half device* residual_0;
};

float2 unitTerms_0(uint row_0, uint unit_0, uint4 a0_0, uint4 a1_0, uint4 a2_0, uint4 a3_0, float sumA_0, KernelContext_0 thread* kernelContext_0)
{
    uint address_0 = row_0 * 448U + unit_0;
    uint4 low_1 = kernelContext_0->packedVectors_0[address_0];
    uint block_0 = address_0 / 8U;
    uint sub_0 = unit_0 & 7U;
    uint _S1 = 29360128U + 8U * address_0;
    uint _S2 = as_type<uint>(kernelContext_0->weights_0[(_S1)>>2]);
    uint _S3 = as_type<uint>(kernelContext_0->weights_0[(_S1 + 4U)>>2]);
    uint base_0 = 44040192U + 20U * block_0;
    uint _S4 = as_type<uint>(kernelContext_0->weights_0[(uint(int(base_0 + 4U + sub_0 / 2U * 4U)))>>2]);
    uint scales_0 = _S4 >> ((sub_0 & 1U) * 16U);
    int scale0_0 = int(scales_0 << 24U) >> 24U;
    int scale1_0 = int(scales_0 << 16U) >> 24U;
    uint _S5 = as_type<uint>(kernelContext_0->weights_0[(uint(int(base_0)))>>2]);
    float d_0 = readHalf_0(_S5);
    return float2(d_0 * float(scale0_0) * dot8_0(a1_0, low_1.y, _S2 >> 16U, dot8_0(a0_0, low_1.x, _S2, 0.0)), d_0 * float(scale1_0) * dot8_0(a3_0, low_1.w, _S3 >> 16U, dot8_0(a2_0, low_1.z, _S3, 0.0)));
}

float addUnit_0(float acc_0, float2 t_0)
{
    return acc_0 + t_0.x + t_0.y;
}

[[kernel]] void gemm_q6k_down(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], uint4 device* activations_1 [[buffer(0)]], uint4 device* packedVectors_1 [[buffer(1)]], uint32_t device* weights_1 [[buffer(2)]], half device* output_1 [[buffer(4)]], half device* residual_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->activations_0 = activations_1;
    (&kernelContext_1)->packedVectors_0 = packedVectors_1;
    (&kernelContext_1)->weights_0 = weights_1;
    (&kernelContext_1)->output_0 = output_1;
    (&kernelContext_1)->residual_0 = residual_1;
    uint _S6 = group_0.x;
    uint _S7 = 64U / TPC_0;
    uint _S8 = 4096U / _S7;
    bool pipelined_0;
    if(_S6 >= _S8)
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
    uint _S9 = thread_0.x;
    uint lane_0 = _S9 % TPC_0;
    uint _S10 = 64U / TPC_0;
    uint _S11 = _S6 * _S10;
    uint _S12 = _S9 / TPC_0;
    uint row_1 = _S11 + _S12;
    bool _S13 = TPC_0 == 32U;
    if(_S13)
    {
        pipelined_0 = PIPE_0 != 0U;
    }
    else
    {
        pipelined_0 = false;
    }
    float2 _S14 = float2(0.0) ;
    float2 prev_0 = _S14;
    float acc_1 = 0.0;
    float2 other_0 = _S14;
    float acc8_0 = 0.0;
    uint unit_1 = lane_0;
    for(;;)
    {
        uint unit_2 = unit_1 + TPC_0;
        if(unit_1 < 448U)
        {
        }
        else
        {
            break;
        }
        bool _S15;
        if(pipelined_0)
        {
            _S15 = unit_1 >= TPC_0;
        }
        else
        {
            _S15 = false;
        }
        if(_S15)
        {
            int _S16 = int((lane_0 + 16U) & 31U);
            float _S17 = (simd_shuffle((prev_0.x), ushort((_S16))));
            float _S18 = (simd_shuffle((prev_0.y), ushort((_S16))));
            other_0 = float2(_S17, _S18);
        }
        uint _S19 = 4U * unit_1;
        float2 _S20 = unitTerms_0(row_1, unit_1, (&kernelContext_1)->activations_0[_S19], (&kernelContext_1)->activations_0[_S19 + 1U], (&kernelContext_1)->activations_0[_S19 + 2U], (&kernelContext_1)->activations_0[_S19 + 3U], 0.0, &kernelContext_1);
        float acc_2;
        float acc8_1;
        if(pipelined_0)
        {
            bool _S21;
            if(unit_1 >= TPC_0)
            {
                _S21 = lane_0 < 16U;
            }
            else
            {
                _S21 = false;
            }
            if(_S21)
            {
                acc_2 = addUnit_0(addUnit_0(acc_1, prev_0), other_0);
            }
            else
            {
                acc_2 = acc_1;
            }
            prev_0 = _S20;
            acc_1 = acc_2;
            acc8_1 = acc8_0;
        }
        else
        {
            if(_S13)
            {
                int _S22 = int((lane_0 + 16U) & 31U);
                float _S23 = (simd_shuffle((_S20.x), ushort((_S22))));
                float _S24 = (simd_shuffle((_S20.y), ushort((_S22))));
                float2 other_1 = float2(_S23, _S24);
                if(lane_0 < 16U)
                {
                    acc_2 = addUnit_0(addUnit_0(acc_1, _S20), other_1);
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
                    float _S25 = addUnit_0(acc8_0, _S20);
                    acc_2 = acc_1;
                    acc8_1 = _S25;
                }
                else
                {
                    acc_2 = addUnit_0(acc_1, _S20);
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
        int _S26 = int((lane_0 + 16U) & 31U);
        float _S27 = (simd_shuffle((prev_0.x), ushort((_S26))));
        float _S28 = (simd_shuffle((prev_0.y), ushort((_S26))));
        float2 other_2 = float2(_S27, _S28);
        if(lane_0 < 16U)
        {
            acc_1 = addUnit_0(addUnit_0(acc_1, prev_0), other_2);
        }
    }
    uint holders_0;
    if(_S13)
    {
        holders_0 = 16U;
    }
    else
    {
        holders_0 = TPC_0;
    }
    uint base_1 = (_S9 & 31U) - lane_0;
    if(TPC_0 == 8U)
    {
        acc_1 = acc_1 + acc8_0;
    }
    else
    {
        float _S29 = (simd_shuffle((acc_1), ushort((int(base_1 + ((lane_0 + 8U) & 15U))))));
        acc_1 = acc_1 + _S29;
    }
    uint _S30 = (lane_0 + 4U) % holders_0;
    float _S31 = (simd_shuffle((acc_1), ushort((int(base_1 + _S30)))));
    float acc_3 = acc_1 + _S31;
    uint _S32 = (lane_0 + 2U) % holders_0;
    float _S33 = (simd_shuffle((acc_3), ushort((int(base_1 + _S32)))));
    float acc_4 = acc_3 + _S33;
    uint _S34 = (lane_0 + 1U) % holders_0;
    float _S35 = (simd_shuffle((acc_4), ushort((int(base_1 + _S34)))));
    float acc_5 = acc_4 + _S35;
    if(lane_0 == 0U)
    {
        *((&kernelContext_1)->output_0+row_1) = half(acc_5 + float((&kernelContext_1)->residual_0[row_1]));
    }
    return;
}

