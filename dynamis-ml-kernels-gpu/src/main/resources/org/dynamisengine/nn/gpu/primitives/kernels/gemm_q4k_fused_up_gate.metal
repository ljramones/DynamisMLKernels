#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_TPC_0 [[function_constant(4)]];
constant uint TPC_0 = is_function_constant_defined(fc_TPC_0) ? fc_TPC_0 : 16U;
float qF16ToF32_0(uint h_0)
{
    return (as_type<half>((ushort)((h_0 & 65535U))));
}

float2 subblockScale_0(uint4 p_0, uint subblock_0)
{
    uint shift_0 = 8U * (subblock_0 & 3U);
    uint a_0 = (p_0.y) >> shift_0;
    uint b_0 = (p_0.z) >> shift_0;
    uint c_0 = (p_0.w) >> shift_0;
    bool _S1 = subblock_0 < 4U;
    uint sc_0;
    if(_S1)
    {
        sc_0 = a_0 & 63U;
    }
    else
    {
        sc_0 = (c_0 & 15U) | (((a_0 >> 6U) & 3U) << 4U);
    }
    uint mn_0;
    if(_S1)
    {
        mn_0 = b_0 & 63U;
    }
    else
    {
        mn_0 = ((c_0 >> 4U) & 15U) | (((b_0 >> 6U) & 3U) << 4U);
    }
    uint _S2 = p_0.x;
    return float2(qF16ToF32_0(_S2) * float(sc_0), qF16ToF32_0(_S2 >> 16U) * float(mn_0));
}

struct KernelContext_0
{
    uint4 device* upWeights_0;
    uint4 device* gateWeights_0;
    uint4 device* activations_0;
    half device* result_0;
    array<float2, int(256)> threadgroup* partial_0;
};

[[kernel]] void gemm_q4k_fused_up_gate(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], uint4 device* upWeights_1 [[buffer(1)]], uint4 device* gateWeights_1 [[buffer(2)]], uint4 device* activations_1 [[buffer(0)]], half device* result_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->upWeights_0 = upWeights_1;
    (&kernelContext_0)->gateWeights_0 = gateWeights_1;
    (&kernelContext_0)->activations_0 = activations_1;
    (&kernelContext_0)->result_0 = result_1;
    threadgroup array<float2, int(256)> partial_1;
    (&kernelContext_0)->partial_0 = &partial_1;
    bool _S3;
    if((group_0.y) != 0U)
    {
        _S3 = true;
    }
    else
    {
        _S3 = (group_0.z) != 0U;
    }
    if(_S3)
    {
        _S3 = true;
    }
    else
    {
        uint _S4 = group_0.x;
        uint _S5 = 256U / TPC_0;
        uint _S6 = 14336U / _S5;
        _S3 = _S4 >= _S6;
    }
    if(_S3)
    {
        return;
    }
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % TPC_0;
    uint _S7 = group_0.x;
    uint _S8 = 256U / TPC_0;
    uint _S9 = _S7 * _S8;
    uint _S10 = lid_0 / TPC_0;
    uint column_0 = _S9 + _S10;
    float2 _S11 = float2(0.0) ;
    uint unit_0 = lane_0;
    float2 acc_0 = _S11;
    float2 acc8_0 = _S11;
    for(;;)
    {
        uint unit_1 = unit_0 + TPC_0;
        if(unit_0 < 128U)
        {
        }
        else
        {
            break;
        }
        uint address_0 = column_0 * 128U + unit_0;
        uint4 _S12 = (&kernelContext_0)->upWeights_0[address_0];
        uint4 _S13 = (&kernelContext_0)->gateWeights_0[address_0];
        uint params_0 = 1835008U + address_0 / 8U;
        uint _S14 = unit_0 % 8U;
        float2 upScale_0 = subblockScale_0((&kernelContext_0)->upWeights_0[params_0], _S14);
        float2 gateScale_0 = subblockScale_0((&kernelContext_0)->gateWeights_0[params_0], _S14);
        uint _S15 = unit_0 * 4U;
        uint4 _S16 = (&kernelContext_0)->activations_0[_S15];
        uint2 _S17 = uint2(_S12[0U], _S13[0U]);
        float value_0 = qF16ToF32_0((_S16[0U]) >> 0U);
        uint2 _S18 = uint2(0U) ;
        uint2 _S19 = uint2(15U) ;
        float value_1 = qF16ToF32_0((_S16[0U]) >> 16U);
        uint2 _S20 = uint2(4U) ;
        float value_2 = qF16ToF32_0((_S16[1U]) >> 0U);
        uint2 _S21 = uint2(8U) ;
        float value_3 = qF16ToF32_0((_S16[1U]) >> 16U);
        uint2 _S22 = uint2(12U) ;
        float value_4 = qF16ToF32_0((_S16[2U]) >> 0U);
        uint2 _S23 = uint2(16U) ;
        float value_5 = qF16ToF32_0((_S16[2U]) >> 16U);
        uint2 _S24 = uint2(20U) ;
        float value_6 = qF16ToF32_0((_S16[3U]) >> 0U);
        uint2 _S25 = uint2(24U) ;
        float value_7 = qF16ToF32_0((_S16[3U]) >> 16U);
        uint2 _S26 = uint2(28U) ;
        uint4 _S27 = (&kernelContext_0)->activations_0[_S15 + 1U];
        uint2 _S28 = uint2(_S12[1U], _S13[1U]);
        float value_8 = qF16ToF32_0((_S27[0U]) >> 0U);
        float value_9 = qF16ToF32_0((_S27[0U]) >> 16U);
        float value_10 = qF16ToF32_0((_S27[1U]) >> 0U);
        float value_11 = qF16ToF32_0((_S27[1U]) >> 16U);
        float value_12 = qF16ToF32_0((_S27[2U]) >> 0U);
        float value_13 = qF16ToF32_0((_S27[2U]) >> 16U);
        float value_14 = qF16ToF32_0((_S27[3U]) >> 0U);
        float value_15 = qF16ToF32_0((_S27[3U]) >> 16U);
        uint4 _S29 = (&kernelContext_0)->activations_0[_S15 + 2U];
        uint2 _S30 = uint2(_S12[2U], _S13[2U]);
        float value_16 = qF16ToF32_0((_S29[0U]) >> 0U);
        float value_17 = qF16ToF32_0((_S29[0U]) >> 16U);
        float value_18 = qF16ToF32_0((_S29[1U]) >> 0U);
        float value_19 = qF16ToF32_0((_S29[1U]) >> 16U);
        float value_20 = qF16ToF32_0((_S29[2U]) >> 0U);
        float value_21 = qF16ToF32_0((_S29[2U]) >> 16U);
        float value_22 = qF16ToF32_0((_S29[3U]) >> 0U);
        float value_23 = qF16ToF32_0((_S29[3U]) >> 16U);
        uint4 _S31 = (&kernelContext_0)->activations_0[_S15 + 3U];
        uint2 _S32 = uint2(_S12[3U], _S13[3U]);
        float value_24 = qF16ToF32_0((_S31[0U]) >> 0U);
        float value_25 = qF16ToF32_0((_S31[0U]) >> 16U);
        float value_26 = qF16ToF32_0((_S31[1U]) >> 0U);
        float value_27 = qF16ToF32_0((_S31[1U]) >> 16U);
        float value_28 = qF16ToF32_0((_S31[2U]) >> 0U);
        float value_29 = qF16ToF32_0((_S31[2U]) >> 16U);
        float value_30 = qF16ToF32_0((_S31[3U]) >> 0U);
        float value_31 = qF16ToF32_0((_S31[3U]) >> 16U);
        float2 term_0 = float2(upScale_0.x, gateScale_0.x) * fma(float2(value_31) , float2((_S32 >> _S26) & _S19), fma(float2(value_30) , float2((_S32 >> _S25) & _S19), fma(float2(value_29) , float2((_S32 >> _S24) & _S19), fma(float2(value_28) , float2((_S32 >> _S23) & _S19), fma(float2(value_27) , float2((_S32 >> _S22) & _S19), fma(float2(value_26) , float2((_S32 >> _S21) & _S19), fma(float2(value_25) , float2((_S32 >> _S20) & _S19), fma(float2(value_24) , float2((_S32 >> _S18) & _S19), fma(float2(value_23) , float2((_S30 >> _S26) & _S19), fma(float2(value_22) , float2((_S30 >> _S25) & _S19), fma(float2(value_21) , float2((_S30 >> _S24) & _S19), fma(float2(value_20) , float2((_S30 >> _S23) & _S19), fma(float2(value_19) , float2((_S30 >> _S22) & _S19), fma(float2(value_18) , float2((_S30 >> _S21) & _S19), fma(float2(value_17) , float2((_S30 >> _S20) & _S19), fma(float2(value_16) , float2((_S30 >> _S18) & _S19), fma(float2(value_15) , float2((_S28 >> _S26) & _S19), fma(float2(value_14) , float2((_S28 >> _S25) & _S19), fma(float2(value_13) , float2((_S28 >> _S24) & _S19), fma(float2(value_12) , float2((_S28 >> _S23) & _S19), fma(float2(value_11) , float2((_S28 >> _S22) & _S19), fma(float2(value_10) , float2((_S28 >> _S21) & _S19), fma(float2(value_9) , float2((_S28 >> _S20) & _S19), fma(float2(value_8) , float2((_S28 >> _S18) & _S19), fma(float2(value_7) , float2((_S17 >> _S26) & _S19), fma(float2(value_6) , float2((_S17 >> _S25) & _S19), fma(float2(value_5) , float2((_S17 >> _S24) & _S19), fma(float2(value_4) , float2((_S17 >> _S23) & _S19), fma(float2(value_3) , float2((_S17 >> _S22) & _S19), fma(float2(value_2) , float2((_S17 >> _S21) & _S19), fma(float2(value_1) , float2((_S17 >> _S20) & _S19), fma(float2(value_0) , float2((_S17 >> _S18) & _S19), _S11)))))))))))))))))))))))))))))))) - float2(upScale_0.y, gateScale_0.y) * float2((value_0 + value_1 + value_2 + value_3 + value_4 + value_5 + value_6 + value_7 + value_8 + value_9 + value_10 + value_11 + value_12 + value_13 + value_14 + value_15 + value_16 + value_17 + value_18 + value_19 + value_20 + value_21 + value_22 + value_23 + value_24 + value_25 + value_26 + value_27 + value_28 + value_29 + value_30 + value_31)) ;
        float2 acc_1;
        if(TPC_0 == 32U)
        {
            int _S33 = int((lane_0 + 16U) & 31U);
            float _S34 = (simd_shuffle((term_0.x), ushort((_S33))));
            float _S35 = (simd_shuffle((term_0.y), ushort((_S33))));
            float2 other_0 = float2(_S34, _S35);
            if(lane_0 < 16U)
            {
                acc_1 = acc_0 + term_0 + other_0;
            }
            else
            {
                acc_1 = acc_0;
            }
        }
        else
        {
            float2 acc8_1;
            if((unit_0 % 16U) >= TPC_0)
            {
                float2 _S36 = acc8_0 + term_0;
                acc_1 = acc_0;
                acc8_1 = _S36;
            }
            else
            {
                acc_1 = acc_0 + term_0;
                acc8_1 = acc8_0;
            }
            acc8_0 = acc8_1;
        }
        unit_0 = unit_1;
        acc_0 = acc_1;
    }
    if(TPC_0 == 8U)
    {
        acc_0 = acc_0 + acc8_0;
    }
    (*(&kernelContext_0)->partial_0)[lid_0] = acc_0;
    if(TPC_0 == 32U)
    {
        unit_0 = 16U;
    }
    else
    {
        unit_0 = TPC_0;
    }
    uint w_0 = unit_0 / 2U;
    for(;;)
    {
        if(w_0 > 0U)
        {
        }
        else
        {
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(lane_0 < w_0)
        {
            (*(&kernelContext_0)->partial_0)[lid_0] = (*(&kernelContext_0)->partial_0)[lid_0] + (*(&kernelContext_0)->partial_0)[lid_0 + w_0];
        }
        w_0 = w_0 / 2U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(lane_0 == 0U)
    {
        float _S37 = (*(&kernelContext_0)->partial_0)[lid_0].y;
        *((&kernelContext_0)->result_0+column_0) = half(_S37 / (1.0 + exp(- _S37)) * float(half((*(&kernelContext_0)->partial_0)[lid_0].x)));
    }
    return;
}

