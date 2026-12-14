#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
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
    float device* result_0;
};

[[kernel]] void ug_sums_g2(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], uint4 device* upWeights_1 [[buffer(1)]], uint4 device* gateWeights_1 [[buffer(2)]], uint4 device* activations_1 [[buffer(0)]], float device* result_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->upWeights_0 = upWeights_1;
    (&kernelContext_0)->gateWeights_0 = gateWeights_1;
    (&kernelContext_0)->activations_0 = activations_1;
    (&kernelContext_0)->result_0 = result_1;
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
        _S3 = (group_0.x) >= 7168U;
    }
    if(_S3)
    {
        return;
    }
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % 32U;
    uint column_0 = group_0.x * 2U + lid_0 / 32U;
    float2 _S4 = float2(0.0) ;
    uint unit_0 = lane_0;
    float2 acc_0 = _S4;
    for(;;)
    {
        if(unit_0 < 128U)
        {
        }
        else
        {
            break;
        }
        uint address_0 = column_0 * 128U + unit_0;
        uint4 _S5 = (&kernelContext_0)->upWeights_0[address_0];
        uint4 _S6 = (&kernelContext_0)->gateWeights_0[address_0];
        uint params_0 = 1835008U + address_0 / 8U;
        uint _S7 = unit_0 % 8U;
        float2 upScale_0 = subblockScale_0((&kernelContext_0)->upWeights_0[params_0], _S7);
        float2 gateScale_0 = subblockScale_0((&kernelContext_0)->gateWeights_0[params_0], _S7);
        uint _S8 = unit_0 * 4U;
        uint4 _S9 = (&kernelContext_0)->activations_0[_S8];
        uint2 _S10 = uint2(_S5[0U], _S6[0U]);
        float value_0 = qF16ToF32_0((_S9[0U]) >> 0U);
        uint2 _S11 = uint2(0U) ;
        uint2 _S12 = uint2(15U) ;
        float value_1 = qF16ToF32_0((_S9[0U]) >> 16U);
        uint2 _S13 = uint2(4U) ;
        float value_2 = qF16ToF32_0((_S9[1U]) >> 0U);
        uint2 _S14 = uint2(8U) ;
        float value_3 = qF16ToF32_0((_S9[1U]) >> 16U);
        uint2 _S15 = uint2(12U) ;
        float value_4 = qF16ToF32_0((_S9[2U]) >> 0U);
        uint2 _S16 = uint2(16U) ;
        float value_5 = qF16ToF32_0((_S9[2U]) >> 16U);
        uint2 _S17 = uint2(20U) ;
        float value_6 = qF16ToF32_0((_S9[3U]) >> 0U);
        uint2 _S18 = uint2(24U) ;
        float value_7 = qF16ToF32_0((_S9[3U]) >> 16U);
        uint2 _S19 = uint2(28U) ;
        uint4 _S20 = (&kernelContext_0)->activations_0[_S8 + 1U];
        uint2 _S21 = uint2(_S5[1U], _S6[1U]);
        float value_8 = qF16ToF32_0((_S20[0U]) >> 0U);
        float value_9 = qF16ToF32_0((_S20[0U]) >> 16U);
        float value_10 = qF16ToF32_0((_S20[1U]) >> 0U);
        float value_11 = qF16ToF32_0((_S20[1U]) >> 16U);
        float value_12 = qF16ToF32_0((_S20[2U]) >> 0U);
        float value_13 = qF16ToF32_0((_S20[2U]) >> 16U);
        float value_14 = qF16ToF32_0((_S20[3U]) >> 0U);
        float value_15 = qF16ToF32_0((_S20[3U]) >> 16U);
        uint4 _S22 = (&kernelContext_0)->activations_0[_S8 + 2U];
        uint2 _S23 = uint2(_S5[2U], _S6[2U]);
        float value_16 = qF16ToF32_0((_S22[0U]) >> 0U);
        float value_17 = qF16ToF32_0((_S22[0U]) >> 16U);
        float value_18 = qF16ToF32_0((_S22[1U]) >> 0U);
        float value_19 = qF16ToF32_0((_S22[1U]) >> 16U);
        float value_20 = qF16ToF32_0((_S22[2U]) >> 0U);
        float value_21 = qF16ToF32_0((_S22[2U]) >> 16U);
        float value_22 = qF16ToF32_0((_S22[3U]) >> 0U);
        float value_23 = qF16ToF32_0((_S22[3U]) >> 16U);
        uint4 _S24 = (&kernelContext_0)->activations_0[_S8 + 3U];
        uint2 _S25 = uint2(_S5[3U], _S6[3U]);
        float value_24 = qF16ToF32_0((_S24[0U]) >> 0U);
        float value_25 = qF16ToF32_0((_S24[0U]) >> 16U);
        float value_26 = qF16ToF32_0((_S24[1U]) >> 0U);
        float value_27 = qF16ToF32_0((_S24[1U]) >> 16U);
        float value_28 = qF16ToF32_0((_S24[2U]) >> 0U);
        float value_29 = qF16ToF32_0((_S24[2U]) >> 16U);
        float value_30 = qF16ToF32_0((_S24[3U]) >> 0U);
        float value_31 = qF16ToF32_0((_S24[3U]) >> 16U);
        float2 term_0 = float2(upScale_0.x, gateScale_0.x) * fma(float2(value_31) , float2((_S25 >> _S19) & _S12), fma(float2(value_30) , float2((_S25 >> _S18) & _S12), fma(float2(value_29) , float2((_S25 >> _S17) & _S12), fma(float2(value_28) , float2((_S25 >> _S16) & _S12), fma(float2(value_27) , float2((_S25 >> _S15) & _S12), fma(float2(value_26) , float2((_S25 >> _S14) & _S12), fma(float2(value_25) , float2((_S25 >> _S13) & _S12), fma(float2(value_24) , float2((_S25 >> _S11) & _S12), fma(float2(value_23) , float2((_S23 >> _S19) & _S12), fma(float2(value_22) , float2((_S23 >> _S18) & _S12), fma(float2(value_21) , float2((_S23 >> _S17) & _S12), fma(float2(value_20) , float2((_S23 >> _S16) & _S12), fma(float2(value_19) , float2((_S23 >> _S15) & _S12), fma(float2(value_18) , float2((_S23 >> _S14) & _S12), fma(float2(value_17) , float2((_S23 >> _S13) & _S12), fma(float2(value_16) , float2((_S23 >> _S11) & _S12), fma(float2(value_15) , float2((_S21 >> _S19) & _S12), fma(float2(value_14) , float2((_S21 >> _S18) & _S12), fma(float2(value_13) , float2((_S21 >> _S17) & _S12), fma(float2(value_12) , float2((_S21 >> _S16) & _S12), fma(float2(value_11) , float2((_S21 >> _S15) & _S12), fma(float2(value_10) , float2((_S21 >> _S14) & _S12), fma(float2(value_9) , float2((_S21 >> _S13) & _S12), fma(float2(value_8) , float2((_S21 >> _S11) & _S12), fma(float2(value_7) , float2((_S10 >> _S19) & _S12), fma(float2(value_6) , float2((_S10 >> _S18) & _S12), fma(float2(value_5) , float2((_S10 >> _S17) & _S12), fma(float2(value_4) , float2((_S10 >> _S16) & _S12), fma(float2(value_3) , float2((_S10 >> _S15) & _S12), fma(float2(value_2) , float2((_S10 >> _S14) & _S12), fma(float2(value_1) , float2((_S10 >> _S13) & _S12), fma(float2(value_0) , float2((_S10 >> _S11) & _S12), _S4)))))))))))))))))))))))))))))))) - float2(upScale_0.y, gateScale_0.y) * float2((value_0 + value_1 + value_2 + value_3 + value_4 + value_5 + value_6 + value_7 + value_8 + value_9 + value_10 + value_11 + value_12 + value_13 + value_14 + value_15 + value_16 + value_17 + value_18 + value_19 + value_20 + value_21 + value_22 + value_23 + value_24 + value_25 + value_26 + value_27 + value_28 + value_29 + value_30 + value_31)) ;
        int _S26 = int((lane_0 + 16U) & 31U);
        float _S27 = (simd_shuffle((term_0.x), ushort((_S26))));
        float _S28 = (simd_shuffle((term_0.y), ushort((_S26))));
        float2 next_0 = float2(_S27, _S28);
        if(lane_0 < 16U)
        {
            acc_0 = acc_0 + term_0 + next_0;
        }
        unit_0 = unit_0 + 32U;
    }
    int _S29 = int(min(lane_0 + 8U, 31U));
    float _S30 = (simd_shuffle((acc_0.x), ushort((_S29))));
    float _S31 = (simd_shuffle((acc_0.y), ushort((_S29))));
    float2 other_0 = float2(_S30, _S31);
    if(lane_0 < 8U)
    {
        acc_0 = acc_0 + other_0;
    }
    int _S32 = int(min(lane_0 + 4U, 31U));
    float _S33 = (simd_shuffle((acc_0.x), ushort((_S32))));
    float _S34 = (simd_shuffle((acc_0.y), ushort((_S32))));
    float2 other_1 = float2(_S33, _S34);
    if(lane_0 < 4U)
    {
        acc_0 = acc_0 + other_1;
    }
    int _S35 = int(min(lane_0 + 2U, 31U));
    float _S36 = (simd_shuffle((acc_0.x), ushort((_S35))));
    float _S37 = (simd_shuffle((acc_0.y), ushort((_S35))));
    float2 other_2 = float2(_S36, _S37);
    if(lane_0 < 2U)
    {
        acc_0 = acc_0 + other_2;
    }
    int _S38 = int(min(lane_0 + 1U, 31U));
    float _S39 = (simd_shuffle((acc_0.x), ushort((_S38))));
    float _S40 = (simd_shuffle((acc_0.y), ushort((_S38))));
    float2 other_3 = float2(_S39, _S40);
    if(lane_0 < 1U)
    {
        acc_0 = acc_0 + other_3;
    }
    if(lane_0 == 0U)
    {
        uint _S41 = 2U * column_0;
        *((&kernelContext_0)->result_0+_S41) = acc_0.x;
        *((&kernelContext_0)->result_0+(_S41 + 1U)) = acc_0.y;
    }
    return;
}

