#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_FOLD_VALUES_0 [[function_constant(5)]];
constant uint FOLD_VALUES_0 = is_function_constant_defined(fc_FOLD_VALUES_0) ? fc_FOLD_VALUES_0 : 0U;
constant uint fc_TPC_0 [[function_constant(4)]];
constant uint TPC_0 = is_function_constant_defined(fc_TPC_0) ? fc_TPC_0 : 16U;
struct FoldOperands_0
{
    uint position_0;
    float2 cs_0;
    uint at_0;
};

struct KvFoldParams_0
{
    uint headDim_0;
    uint pageSize_0;
    uint position_1;
    uint reservedTokens_0;
    uint tablePositions_0;
};

struct KernelContext_0
{
    KvFoldParams_0 constant* p_0;
    uint device* positions_0;
    float2 device* ropeTable_0;
    uint device* pageTable_0;
    uint device* activations_0;
    uint32_t device* weights_0;
    uint device* errors_0;
    half device* pool_0;
    array<float, int(4)> threadgroup* pairValues_0;
};

FoldOperands_0 foldOperands_0(uint row_0, KernelContext_0 thread* kernelContext_0)
{
    uint h_0 = row_0 / kernelContext_0->p_0->headDim_0;
    uint e_0 = row_0 % kernelContext_0->p_0->headDim_0;
    uint pos_0 = kernelContext_0->p_0->position_1;
    thread FoldOperands_0 o_0;
    (&o_0)->position_0 = kernelContext_0->positions_0[int(0)];
    (&o_0)->cs_0 = float2(0.0, 0.0);
    (&o_0)->at_0 = 0U;
    bool _S1;
    if(FOLD_VALUES_0 == 0U)
    {
        _S1 = ((&o_0)->position_0) < (kernelContext_0->p_0->tablePositions_0);
    }
    else
    {
        _S1 = false;
    }
    if(_S1)
    {
        (&o_0)->cs_0 = kernelContext_0->ropeTable_0[(&o_0)->position_0 * (kernelContext_0->p_0->headDim_0 / 2U) + e_0 / 2U];
    }
    if(pos_0 < (kernelContext_0->p_0->reservedTokens_0))
    {
        uint _S2 = pos_0 / kernelContext_0->p_0->pageSize_0;
        uint _S3 = kernelContext_0->pageTable_0[_S2];
        uint _S4 = 1024U / kernelContext_0->p_0->headDim_0;
        uint _S5 = (_S3 * _S4 + h_0) * kernelContext_0->p_0->pageSize_0;
        uint _S6 = pos_0 % kernelContext_0->p_0->pageSize_0;
        (&o_0)->at_0 = (_S5 + _S6) * kernelContext_0->p_0->headDim_0 + e_0;
    }
    return o_0;
}

uint4 activationWords_0(uint chunk_0, KernelContext_0 thread* kernelContext_1)
{
    uint word_0 = chunk_0 * 4U;
    return uint4(kernelContext_1->activations_0[word_0], kernelContext_1->activations_0[word_0 + 1U], kernelContext_1->activations_0[word_0 + 2U], kernelContext_1->activations_0[word_0 + 3U]);
}

float readHalf_0(uint x_0)
{
    return (as_type<half>((ushort)((x_0 & 65535U))));
}

float activationSum8_0(uint4 av_0, float sum_0)
{
    return sum_0 + readHalf_0(av_0[0U]) + readHalf_0((av_0[0U]) >> 16U) + readHalf_0(av_0[1U]) + readHalf_0((av_0[1U]) >> 16U) + readHalf_0(av_0[2U]) + readHalf_0((av_0[2U]) >> 16U) + readHalf_0(av_0[3U]) + readHalf_0((av_0[3U]) >> 16U);
}

uint4 packedWords_0(uint byteAddress_0, KernelContext_0 thread* kernelContext_2)
{
    uint _S7 = as_type<uint>(kernelContext_2->weights_0[(uint(int(byteAddress_0)))>>2]);
    uint _S8 = as_type<uint>(kernelContext_2->weights_0[(uint(int(byteAddress_0 + 4U)))>>2]);
    uint _S9 = as_type<uint>(kernelContext_2->weights_0[(uint(int(byteAddress_0 + 8U)))>>2]);
    uint _S10 = as_type<uint>(kernelContext_2->weights_0[(uint(int(byteAddress_0 + 12U)))>>2]);
    return uint4(_S7, _S8, _S9, _S10);
}

float dot8_0(uint4 av_1, uint low_0, uint high_0, float sum_1)
{
    return fma(readHalf_0((av_1[3U]) >> 16U), float(int((low_0 >> 28U) & 15U)), fma(readHalf_0((av_1[3U]) >> 0U), float(int((low_0 >> 24U) & 15U)), fma(readHalf_0((av_1[2U]) >> 16U), float(int((low_0 >> 20U) & 15U)), fma(readHalf_0((av_1[2U]) >> 0U), float(int((low_0 >> 16U) & 15U)), fma(readHalf_0((av_1[1U]) >> 16U), float(int((low_0 >> 12U) & 15U)), fma(readHalf_0((av_1[1U]) >> 0U), float(int((low_0 >> 8U) & 15U)), fma(readHalf_0((av_1[0U]) >> 16U), float(int((low_0 >> 4U) & 15U)), fma(readHalf_0((av_1[0U]) >> 0U), float(int((low_0 >> 0U) & 15U)), sum_1))))))));
}

float2 unitTerms_0(uint row_1, uint unit_0, uint4 a0_0, uint4 a1_0, uint4 a2_0, uint4 a3_0, float sumA_0, KernelContext_0 thread* kernelContext_3)
{
    uint address_0 = row_1 * 128U + unit_0;
    uint4 _S11 = packedWords_0(16U * address_0, kernelContext_3);
    uint sub_0 = unit_0 & 7U;
    uint4 _S12 = packedWords_0(2097152U + address_0 / 8U * 16U, kernelContext_3);
    uint shift_0 = 8U * (sub_0 & 3U);
    uint s_0 = ((_S12.y) >> shift_0) & 255U;
    uint m_0 = ((_S12.z) >> shift_0) & 255U;
    uint sm_0 = ((_S12.w) >> shift_0) & 255U;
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
    uint _S14 = _S12.x;
    return float2(readHalf_0(_S14) * float(sc_0) * dot8_0(a3_0, _S11.w, 0U, dot8_0(a2_0, _S11.z, 0U, dot8_0(a1_0, _S11.y, 0U, dot8_0(a0_0, _S11.x, 0U, 0.0)))) - readHalf_0(_S14 >> 16U) * float(mn_0) * sumA_0, 0.0);
}

float addUnit_0(float acc_0, float2 t_0)
{
    return acc_0 + t_0.x;
}

void dg_report_error_0(uint device* errors_1, uint code_0, uint index_0)
{
    uint _S15 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_1+int(0))), code_0, memory_order_relaxed);
    uint _S16 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_1+int(1))), ~index_0, memory_order_relaxed);
    uint _S17 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_1+int(2))), 1U, memory_order_relaxed);
    return;
}

bool dg_is_finite_0(float x_1)
{
    return ((as_type<uint>((x_1))) & 2139095040U) != 2139095040U;
}

bool halfNonfinite_0(half h_1)
{
    return !dg_is_finite_0(float(h_1));
}

void foldRow_0(uint row_2, half own_0, float a_0, float b_0, const FoldOperands_0 thread* o_1, KernelContext_0 thread* kernelContext_4)
{
    bool even_0 = (row_2 & 1U) == 0U;
    uint pos_1 = kernelContext_4->p_0->position_1;
    bool _S18;
    if(FOLD_VALUES_0 == 0U)
    {
        if((o_1->position_0) >= (kernelContext_4->p_0->tablePositions_0))
        {
            if(row_2 == 0U)
            {
                dg_report_error_0(kernelContext_4->errors_0, 1U, 0U);
            }
            return;
        }
        float sn_0 = o_1->cs_0.y;
        float _S19 = o_1->cs_0.x;
        half y0_0 = half(a_0 * _S19 - b_0 * sn_0);
        half y1_0 = half(a_0 * sn_0 + b_0 * _S19);
        if(pos_1 >= (kernelContext_4->p_0->reservedTokens_0))
        {
            return;
        }
        half device* _S20 = kernelContext_4->pool_0+o_1->at_0;
        half _S21;
        if(even_0)
        {
            _S21 = y0_0;
        }
        else
        {
            _S21 = y1_0;
        }
        *_S20 = _S21;
        if(even_0)
        {
            if(halfNonfinite_0(y0_0))
            {
                _S18 = true;
            }
            else
            {
                _S18 = halfNonfinite_0(y1_0);
            }
        }
        else
        {
            _S18 = false;
        }
        if(_S18)
        {
            dg_report_error_0(kernelContext_4->errors_0, 18U, pos_1);
        }
    }
    else
    {
        if(pos_1 >= (kernelContext_4->p_0->reservedTokens_0))
        {
            return;
        }
        *(kernelContext_4->pool_0+o_1->at_0) = own_0;
        if(even_0)
        {
            if(!dg_is_finite_0(a_0))
            {
                _S18 = true;
            }
            else
            {
                _S18 = !dg_is_finite_0(b_0);
            }
        }
        else
        {
            _S18 = false;
        }
        if(_S18)
        {
            dg_report_error_0(kernelContext_4->errors_0, 34U, pos_1);
        }
    }
    return;
}

[[kernel]] void gemm_q4k_kv_fold(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], KvFoldParams_0 constant* p_1 [[buffer(7)]], uint device* positions_1 [[buffer(2)]], float2 device* ropeTable_1 [[buffer(3)]], uint device* pageTable_1 [[buffer(5)]], uint device* activations_1 [[buffer(0)]], uint32_t device* weights_1 [[buffer(1)]], uint device* errors_2 [[buffer(6)]], half device* pool_1 [[buffer(4)]])
{
    thread KernelContext_0 kernelContext_5;
    (&kernelContext_5)->p_0 = p_1;
    (&kernelContext_5)->positions_0 = positions_1;
    (&kernelContext_5)->ropeTable_0 = ropeTable_1;
    (&kernelContext_5)->pageTable_0 = pageTable_1;
    (&kernelContext_5)->activations_0 = activations_1;
    (&kernelContext_5)->weights_0 = weights_1;
    (&kernelContext_5)->errors_0 = errors_2;
    (&kernelContext_5)->pool_0 = pool_1;
    threadgroup array<float, int(4)> pairValues_1;
    (&kernelContext_5)->pairValues_0 = &pairValues_1;
    uint _S22 = group_0.x;
    uint _S23 = 64U / TPC_0;
    uint _S24 = 1024U / _S23;
    bool _S25;
    if(_S22 >= _S24)
    {
        _S25 = true;
    }
    else
    {
        _S25 = (group_0.y) != 0U;
    }
    if(_S25)
    {
        _S25 = true;
    }
    else
    {
        _S25 = (group_0.z) != 0U;
    }
    if(_S25)
    {
        return;
    }
    uint _S26 = thread_0.x;
    uint lane_0 = _S26 % TPC_0;
    uint _S27 = 64U / TPC_0;
    uint _S28 = _S22 * _S27;
    uint _S29 = _S26 / TPC_0;
    uint row_3 = _S28 + _S29;
    FoldOperands_0 _S30 = foldOperands_0(row_3, &kernelContext_5);
    float acc_1 = 0.0;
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
        uint _S31 = 4U * unit_1;
        uint4 _S32 = activationWords_0(_S31, &kernelContext_5);
        uint4 _S33 = activationWords_0(_S31 + 1U, &kernelContext_5);
        uint4 _S34 = activationWords_0(_S31 + 2U, &kernelContext_5);
        uint4 _S35 = activationWords_0(_S31 + 3U, &kernelContext_5);
        float2 _S36 = unitTerms_0(row_3, unit_1, _S32, _S33, _S34, _S35, activationSum8_0(_S35, activationSum8_0(_S34, activationSum8_0(_S33, activationSum8_0(_S32, 0.0)))), &kernelContext_5);
        if(TPC_0 == 32U)
        {
            int _S37 = int((lane_0 + 16U) & 31U);
            float _S38 = (simd_shuffle((_S36.x), ushort((_S37))));
            float _S39 = (simd_shuffle((_S36.y), ushort((_S37))));
            float2 other_0 = float2(_S38, _S39);
            float acc_2;
            if(lane_0 < 16U)
            {
                acc_2 = addUnit_0(addUnit_0(acc_1, _S36), other_0);
            }
            else
            {
                acc_2 = acc_1;
            }
            acc_1 = acc_2;
        }
        else
        {
            acc_1 = addUnit_0(acc_1, _S36);
        }
        unit_1 = unit_2;
    }
    uint base_0 = (_S26 & 31U) - lane_0;
    float _S40 = (simd_shuffle((acc_1), ushort((int(base_0 + ((lane_0 + 8U) & 15U))))));
    float acc_3 = acc_1 + _S40;
    float _S41 = (simd_shuffle((acc_3), ushort((int(base_0 + ((lane_0 + 4U) & 15U))))));
    float acc_4 = acc_3 + _S41;
    float _S42 = (simd_shuffle((acc_4), ushort((int(base_0 + ((lane_0 + 2U) & 15U))))));
    float acc_5 = acc_4 + _S42;
    float _S43 = (simd_shuffle((acc_5), ushort((int(base_0 + ((lane_0 + 1U) & 15U))))));
    float acc_6 = acc_5 + _S43;
    uint slot_0 = _S26 / TPC_0;
    half own_1 = half(acc_6);
    bool _S44 = lane_0 == 0U;
    if(_S44)
    {
        (*(&kernelContext_5)->pairValues_0)[slot_0] = float(own_1);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(_S44)
    {
        float _S45 = (*(&kernelContext_5)->pairValues_0)[slot_0 & 4294967294U];
        float _S46 = (*(&kernelContext_5)->pairValues_0)[slot_0 | 1U];
        thread FoldOperands_0 _S47 = _S30;
        foldRow_0(row_3, own_1, _S45, _S46, &_S47, &kernelContext_5);
    }
    return;
}

