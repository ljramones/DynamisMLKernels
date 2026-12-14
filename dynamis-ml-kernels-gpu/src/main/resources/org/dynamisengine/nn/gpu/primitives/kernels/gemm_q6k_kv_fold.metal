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
    uint4 device* activations_0;
    uint4 device* packedVectors_0;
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

float readHalf_0(uint x_0)
{
    return (as_type<half>((ushort)((x_0 & 65535U))));
}

float dot8_0(uint4 av_0, uint low_0, uint high_0, float sum_0)
{
    return fma(readHalf_0((av_0[3U]) >> 16U), float(int(((low_0 >> 28U) & 15U) | (((high_0 >> 14U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[3U]) >> 0U), float(int(((low_0 >> 24U) & 15U) | (((high_0 >> 12U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[2U]) >> 16U), float(int(((low_0 >> 20U) & 15U) | (((high_0 >> 10U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[2U]) >> 0U), float(int(((low_0 >> 16U) & 15U) | (((high_0 >> 8U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[1U]) >> 16U), float(int(((low_0 >> 12U) & 15U) | (((high_0 >> 6U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[1U]) >> 0U), float(int(((low_0 >> 8U) & 15U) | (((high_0 >> 4U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[0U]) >> 16U), float(int(((low_0 >> 4U) & 15U) | (((high_0 >> 2U) & 3U) << 4U)) - int(32)), fma(readHalf_0((av_0[0U]) >> 0U), float(int(((low_0 >> 0U) & 15U) | (((high_0 >> 0U) & 3U) << 4U)) - int(32)), sum_0))))))));
}

float2 unitTerms_0(uint row_1, uint unit_0, uint4 a0_0, uint4 a1_0, uint4 a2_0, uint4 a3_0, float sumA_0, KernelContext_0 thread* kernelContext_1)
{
    uint address_0 = row_1 * 128U + unit_0;
    uint4 low_1 = kernelContext_1->packedVectors_0[address_0];
    uint block_0 = address_0 / 8U;
    uint sub_0 = unit_0 & 7U;
    uint _S7 = 2097152U + 8U * address_0;
    uint _S8 = as_type<uint>(kernelContext_1->weights_0[(_S7)>>2]);
    uint _S9 = as_type<uint>(kernelContext_1->weights_0[(_S7 + 4U)>>2]);
    uint base_0 = 3145728U + 20U * block_0;
    uint _S10 = as_type<uint>(kernelContext_1->weights_0[(uint(int(base_0 + 4U + sub_0 / 2U * 4U)))>>2]);
    uint scales_0 = _S10 >> ((sub_0 & 1U) * 16U);
    int scale0_0 = int(scales_0 << 24U) >> 24U;
    int scale1_0 = int(scales_0 << 16U) >> 24U;
    uint _S11 = as_type<uint>(kernelContext_1->weights_0[(uint(int(base_0)))>>2]);
    float d_0 = readHalf_0(_S11);
    return float2(d_0 * float(scale0_0) * dot8_0(a1_0, low_1.y, _S8 >> 16U, dot8_0(a0_0, low_1.x, _S8, 0.0)), d_0 * float(scale1_0) * dot8_0(a3_0, low_1.w, _S9 >> 16U, dot8_0(a2_0, low_1.z, _S9, 0.0)));
}

float addUnit_0(float acc_0, float2 t_0)
{
    return acc_0 + t_0.x + t_0.y;
}

void dg_report_error_0(uint device* errors_1, uint code_0, uint index_0)
{
    uint _S12 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_1+int(0))), code_0, memory_order_relaxed);
    uint _S13 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_1+int(1))), ~index_0, memory_order_relaxed);
    uint _S14 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_1+int(2))), 1U, memory_order_relaxed);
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

void foldRow_0(uint row_2, half own_0, float a_0, float b_0, const FoldOperands_0 thread* o_1, KernelContext_0 thread* kernelContext_2)
{
    bool even_0 = (row_2 & 1U) == 0U;
    uint pos_1 = kernelContext_2->p_0->position_1;
    bool _S15;
    if(FOLD_VALUES_0 == 0U)
    {
        if((o_1->position_0) >= (kernelContext_2->p_0->tablePositions_0))
        {
            if(row_2 == 0U)
            {
                dg_report_error_0(kernelContext_2->errors_0, 1U, 0U);
            }
            return;
        }
        float sn_0 = o_1->cs_0.y;
        float _S16 = o_1->cs_0.x;
        half y0_0 = half(a_0 * _S16 - b_0 * sn_0);
        half y1_0 = half(a_0 * sn_0 + b_0 * _S16);
        if(pos_1 >= (kernelContext_2->p_0->reservedTokens_0))
        {
            return;
        }
        half device* _S17 = kernelContext_2->pool_0+o_1->at_0;
        half _S18;
        if(even_0)
        {
            _S18 = y0_0;
        }
        else
        {
            _S18 = y1_0;
        }
        *_S17 = _S18;
        if(even_0)
        {
            if(halfNonfinite_0(y0_0))
            {
                _S15 = true;
            }
            else
            {
                _S15 = halfNonfinite_0(y1_0);
            }
        }
        else
        {
            _S15 = false;
        }
        if(_S15)
        {
            dg_report_error_0(kernelContext_2->errors_0, 18U, pos_1);
        }
    }
    else
    {
        if(pos_1 >= (kernelContext_2->p_0->reservedTokens_0))
        {
            return;
        }
        *(kernelContext_2->pool_0+o_1->at_0) = own_0;
        if(even_0)
        {
            if(!dg_is_finite_0(a_0))
            {
                _S15 = true;
            }
            else
            {
                _S15 = !dg_is_finite_0(b_0);
            }
        }
        else
        {
            _S15 = false;
        }
        if(_S15)
        {
            dg_report_error_0(kernelContext_2->errors_0, 34U, pos_1);
        }
    }
    return;
}

[[kernel]] void gemm_q6k_kv_fold(uint3 group_0 [[threadgroup_position_in_grid]], uint3 thread_0 [[thread_position_in_threadgroup]], KvFoldParams_0 constant* p_1 [[buffer(8)]], uint device* positions_1 [[buffer(3)]], float2 device* ropeTable_1 [[buffer(4)]], uint device* pageTable_1 [[buffer(6)]], uint4 device* activations_1 [[buffer(0)]], uint4 device* packedVectors_1 [[buffer(1)]], uint32_t device* weights_1 [[buffer(2)]], uint device* errors_2 [[buffer(7)]], half device* pool_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->p_0 = p_1;
    (&kernelContext_3)->positions_0 = positions_1;
    (&kernelContext_3)->ropeTable_0 = ropeTable_1;
    (&kernelContext_3)->pageTable_0 = pageTable_1;
    (&kernelContext_3)->activations_0 = activations_1;
    (&kernelContext_3)->packedVectors_0 = packedVectors_1;
    (&kernelContext_3)->weights_0 = weights_1;
    (&kernelContext_3)->errors_0 = errors_2;
    (&kernelContext_3)->pool_0 = pool_1;
    threadgroup array<float, int(4)> pairValues_1;
    (&kernelContext_3)->pairValues_0 = &pairValues_1;
    uint _S19 = group_0.x;
    uint _S20 = 64U / TPC_0;
    uint _S21 = 1024U / _S20;
    bool _S22;
    if(_S19 >= _S21)
    {
        _S22 = true;
    }
    else
    {
        _S22 = (group_0.y) != 0U;
    }
    if(_S22)
    {
        _S22 = true;
    }
    else
    {
        _S22 = (group_0.z) != 0U;
    }
    if(_S22)
    {
        return;
    }
    uint _S23 = thread_0.x;
    uint lane_0 = _S23 % TPC_0;
    uint _S24 = 64U / TPC_0;
    uint _S25 = _S19 * _S24;
    uint _S26 = _S23 / TPC_0;
    uint row_3 = _S25 + _S26;
    FoldOperands_0 _S27 = foldOperands_0(row_3, &kernelContext_3);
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
        uint _S28 = 4U * unit_1;
        float2 _S29 = unitTerms_0(row_3, unit_1, (&kernelContext_3)->activations_0[_S28], (&kernelContext_3)->activations_0[_S28 + 1U], (&kernelContext_3)->activations_0[_S28 + 2U], (&kernelContext_3)->activations_0[_S28 + 3U], 0.0, &kernelContext_3);
        if(TPC_0 == 32U)
        {
            int _S30 = int((lane_0 + 16U) & 31U);
            float _S31 = (simd_shuffle((_S29.x), ushort((_S30))));
            float _S32 = (simd_shuffle((_S29.y), ushort((_S30))));
            float2 other_0 = float2(_S31, _S32);
            float acc_2;
            if(lane_0 < 16U)
            {
                acc_2 = addUnit_0(addUnit_0(acc_1, _S29), other_0);
            }
            else
            {
                acc_2 = acc_1;
            }
            acc_1 = acc_2;
        }
        else
        {
            acc_1 = addUnit_0(acc_1, _S29);
        }
        unit_1 = unit_2;
    }
    uint base_1 = (_S23 & 31U) - lane_0;
    float _S33 = (simd_shuffle((acc_1), ushort((int(base_1 + ((lane_0 + 8U) & 15U))))));
    float acc_3 = acc_1 + _S33;
    float _S34 = (simd_shuffle((acc_3), ushort((int(base_1 + ((lane_0 + 4U) & 15U))))));
    float acc_4 = acc_3 + _S34;
    float _S35 = (simd_shuffle((acc_4), ushort((int(base_1 + ((lane_0 + 2U) & 15U))))));
    float acc_5 = acc_4 + _S35;
    float _S36 = (simd_shuffle((acc_5), ushort((int(base_1 + ((lane_0 + 1U) & 15U))))));
    float acc_6 = acc_5 + _S36;
    uint slot_0 = _S23 / TPC_0;
    half own_1 = half(acc_6);
    bool _S37 = lane_0 == 0U;
    if(_S37)
    {
        (*(&kernelContext_3)->pairValues_0)[slot_0] = float(own_1);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(_S37)
    {
        float _S38 = (*(&kernelContext_3)->pairValues_0)[slot_0 & 4294967294U];
        float _S39 = (*(&kernelContext_3)->pairValues_0)[slot_0 | 1U];
        thread FoldOperands_0 _S40 = _S27;
        foldRow_0(row_3, own_1, _S38, _S39, &_S40, &kernelContext_3);
    }
    return;
}

