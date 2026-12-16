#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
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
    uint qRows_0;
    uint kRows_0;
    uint vRows_0;
    uint headDim_0;
    uint kvHeads_0;
    uint pageSize_0;
    uint position_0;
    uint reservedTokens_0;
    uint tablePositions_0;
};

struct KernelContext_0
{
    GemmParams_0 constant* p_0;
    uint device* positions_0;
    float2 device* ropeTable_0;
    uint device* pageTable_0;
    uint4 device* b_0;
    uint4 device* a_0;
    uint device* errors_0;
    half device* c_0;
    half device* kPool_0;
    half device* vPool_0;
    array<array<float, int(256)>, int(2)> threadgroup* red_0;
};

uint kvSlot_0(uint h_0, uint e_0, KernelContext_0 thread* kernelContext_0)
{
    uint pos_0 = kernelContext_0->p_0->position_0;
    uint _S1 = kernelContext_0->p_0->position_0 / kernelContext_0->p_0->pageSize_0;
    uint _S2 = (kernelContext_0->pageTable_0[_S1] * kernelContext_0->p_0->kvHeads_0 + h_0) * kernelContext_0->p_0->pageSize_0;
    uint _S3 = pos_0 % kernelContext_0->p_0->pageSize_0;
    return (_S2 + _S3) * kernelContext_0->p_0->headDim_0 + e_0;
}

struct FoldOperands_0
{
    uint position_1;
    float2 cs_0;
    uint at_0;
};

FoldOperands_0 foldOperands_0(uint j_0, KernelContext_0 thread* kernelContext_1)
{
    uint kStart_0 = kernelContext_1->p_0->qRows_0;
    uint vStart_0 = kernelContext_1->p_0->qRows_0 + kernelContext_1->p_0->kRows_0;
    thread FoldOperands_0 o_0;
    (&o_0)->position_1 = kernelContext_1->positions_0[int(0)];
    (&o_0)->cs_0 = float2(0.0, 0.0);
    (&o_0)->at_0 = 0U;
    bool _S4 = j_0 < vStart_0;
    bool _S5;
    if(_S4)
    {
        _S5 = ((&o_0)->position_1) < (kernelContext_1->p_0->tablePositions_0);
    }
    else
    {
        _S5 = false;
    }
    uint r_0;
    if(_S5)
    {
        if(j_0 < kStart_0)
        {
            uint _S6 = j_0 % kernelContext_1->p_0->headDim_0;
            r_0 = _S6;
        }
        else
        {
            uint _S7 = (j_0 - kStart_0) % kernelContext_1->p_0->headDim_0;
            r_0 = _S7;
        }
        (&o_0)->cs_0 = kernelContext_1->ropeTable_0[(&o_0)->position_1 * (kernelContext_1->p_0->headDim_0 / 2U) + r_0 / 2U];
    }
    if(j_0 >= kStart_0)
    {
        _S5 = (kernelContext_1->p_0->position_0) < (kernelContext_1->p_0->reservedTokens_0);
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        if(_S4)
        {
            r_0 = j_0 - kStart_0;
        }
        else
        {
            r_0 = j_0 - vStart_0;
        }
        uint _S8 = r_0 / kernelContext_1->p_0->headDim_0;
        uint _S9 = r_0 % kernelContext_1->p_0->headDim_0;
        uint _S10 = kvSlot_0(_S8, _S9, kernelContext_1);
        (&o_0)->at_0 = _S10;
    }
    return o_0;
}

float qF16ToF32_0(uint h_1)
{
    return (as_type<half>((ushort)((h_1 & 65535U))));
}

float2 subblockScale_0(uint4 r_1, uint j_1)
{
    uint shift_0 = 8U * (j_1 & 3U);
    uint x_0 = (r_1.y) >> shift_0;
    uint y_0 = (r_1.z) >> shift_0;
    uint z_0 = (r_1.w) >> shift_0;
    bool _S11 = j_1 < 4U;
    uint sc_0;
    if(_S11)
    {
        sc_0 = x_0 & 63U;
    }
    else
    {
        sc_0 = (z_0 & 15U) | (((x_0 >> 6U) & 3U) << 4U);
    }
    uint mn_0;
    if(_S11)
    {
        mn_0 = y_0 & 63U;
    }
    else
    {
        mn_0 = ((z_0 >> 4U) & 15U) | (((y_0 >> 6U) & 3U) << 4U);
    }
    uint _S12 = r_1.x;
    return float2(qF16ToF32_0(_S12) * float(sc_0), qF16ToF32_0(_S12 >> 16U) * float(mn_0));
}

float3 run8_0(uint4 x_1, uint c0_0, uint c1_0, float3 s_0)
{
    thread float3 _S13 = s_0;
    float v_0 = (as_type<half>((ushort)((((x_1[0U]) >> 0U) & 65535U))));
    _S13.z = s_0.z + v_0;
    _S13.x = fma(v_0, float((c0_0 >> 0U) & 15U), _S13.x);
    _S13.y = fma(v_0, float((c1_0 >> 0U) & 15U), _S13.y);
    float v_1 = (as_type<half>((ushort)((((x_1[0U]) >> 16U) & 65535U))));
    _S13.z = _S13.z + v_1;
    _S13.x = fma(v_1, float((c0_0 >> 4U) & 15U), _S13.x);
    _S13.y = fma(v_1, float((c1_0 >> 4U) & 15U), _S13.y);
    float v_2 = (as_type<half>((ushort)((((x_1[1U]) >> 0U) & 65535U))));
    _S13.z = _S13.z + v_2;
    _S13.x = fma(v_2, float((c0_0 >> 8U) & 15U), _S13.x);
    _S13.y = fma(v_2, float((c1_0 >> 8U) & 15U), _S13.y);
    float v_3 = (as_type<half>((ushort)((((x_1[1U]) >> 16U) & 65535U))));
    _S13.z = _S13.z + v_3;
    _S13.x = fma(v_3, float((c0_0 >> 12U) & 15U), _S13.x);
    _S13.y = fma(v_3, float((c1_0 >> 12U) & 15U), _S13.y);
    float v_4 = (as_type<half>((ushort)((((x_1[2U]) >> 0U) & 65535U))));
    _S13.z = _S13.z + v_4;
    _S13.x = fma(v_4, float((c0_0 >> 16U) & 15U), _S13.x);
    _S13.y = fma(v_4, float((c1_0 >> 16U) & 15U), _S13.y);
    float v_5 = (as_type<half>((ushort)((((x_1[2U]) >> 16U) & 65535U))));
    _S13.z = _S13.z + v_5;
    _S13.x = fma(v_5, float((c0_0 >> 20U) & 15U), _S13.x);
    _S13.y = fma(v_5, float((c1_0 >> 20U) & 15U), _S13.y);
    float v_6 = (as_type<half>((ushort)((((x_1[3U]) >> 0U) & 65535U))));
    _S13.z = _S13.z + v_6;
    _S13.x = fma(v_6, float((c0_0 >> 24U) & 15U), _S13.x);
    _S13.y = fma(v_6, float((c1_0 >> 24U) & 15U), _S13.y);
    float v_7 = (as_type<half>((ushort)((((x_1[3U]) >> 16U) & 65535U))));
    _S13.z = _S13.z + v_7;
    _S13.x = fma(v_7, float((c0_0 >> 28U) & 15U), _S13.x);
    _S13.y = fma(v_7, float((c1_0 >> 28U) & 15U), _S13.y);
    return _S13;
}

void dg_report_error_0(uint device* errors_1, uint code_0, uint index_0)
{
    uint _S14 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_1+int(0))), code_0, memory_order_relaxed);
    uint _S15 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_1+int(1))), ~index_0, memory_order_relaxed);
    uint _S16 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_1+int(2))), 1U, memory_order_relaxed);
    return;
}

bool dg_is_finite_0(float x_2)
{
    return ((as_type<uint>((x_2))) & 2139095040U) != 2139095040U;
}

bool halfNonfinite_0(half h_2)
{
    return !dg_is_finite_0(float(h_2));
}

void foldPair_0(uint j_2, float acc0_0, float acc1_0, const FoldOperands_0 thread* o_1, KernelContext_0 thread* kernelContext_2)
{
    half h0_0 = half(kernelContext_2->p_0->alpha_0 * acc0_0);
    half h1_0 = half(kernelContext_2->p_0->alpha_0 * acc1_0);
    uint kStart_1 = kernelContext_2->p_0->qRows_0;
    bool _S17;
    if(j_2 < (kernelContext_2->p_0->qRows_0 + kernelContext_2->p_0->kRows_0))
    {
        bool isQ_0 = j_2 < kStart_1;
        if((o_1->position_1) >= (kernelContext_2->p_0->tablePositions_0))
        {
            if(j_2 == 0U)
            {
                _S17 = true;
            }
            else
            {
                _S17 = j_2 == kStart_1;
            }
            if(_S17)
            {
                dg_report_error_0(kernelContext_2->errors_0, 1U, 0U);
            }
            return;
        }
        float a_1 = float(h0_0);
        float b_1 = float(h1_0);
        float sn_0 = o_1->cs_0.y;
        float _S18 = o_1->cs_0.x;
        float y0_0 = a_1 * _S18 - b_1 * sn_0;
        float y1_0 = a_1 * sn_0 + b_1 * _S18;
        if(isQ_0)
        {
            *(kernelContext_2->c_0+j_2) = half(y0_0);
            *(kernelContext_2->c_0+(j_2 + 1U)) = half(y1_0);
            return;
        }
        half k0_0 = half(y0_0);
        half k1_0 = half(y1_0);
        if((kernelContext_2->p_0->position_0) >= (kernelContext_2->p_0->reservedTokens_0))
        {
            return;
        }
        uint _S19 = o_1->at_0;
        *(kernelContext_2->kPool_0+o_1->at_0) = k0_0;
        *(kernelContext_2->kPool_0+(_S19 + 1U)) = k1_0;
        if(halfNonfinite_0(k0_0))
        {
            _S17 = true;
        }
        else
        {
            _S17 = halfNonfinite_0(k1_0);
        }
        if(_S17)
        {
            dg_report_error_0(kernelContext_2->errors_0, 18U, kernelContext_2->p_0->position_0);
        }
    }
    else
    {
        if((kernelContext_2->p_0->position_0) >= (kernelContext_2->p_0->reservedTokens_0))
        {
            return;
        }
        uint _S20 = o_1->at_0;
        *(kernelContext_2->vPool_0+o_1->at_0) = h0_0;
        *(kernelContext_2->vPool_0+(_S20 + 1U)) = h1_0;
        if(halfNonfinite_0(h0_0))
        {
            _S17 = true;
        }
        else
        {
            _S17 = halfNonfinite_0(h1_0);
        }
        if(_S17)
        {
            dg_report_error_0(kernelContext_2->errors_0, 34U, kernelContext_2->p_0->position_0);
        }
    }
    return;
}

[[kernel]] void gemm_rope_kv1_q4k_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(9)]], uint device* positions_1 [[buffer(3)]], float2 device* ropeTable_1 [[buffer(4)]], uint device* pageTable_1 [[buffer(7)]], uint4 device* b_2 [[buffer(1)]], uint4 device* a_2 [[buffer(0)]], uint device* errors_2 [[buffer(8)]], half device* c_1 [[buffer(2)]], half device* kPool_1 [[buffer(5)]], half device* vPool_1 [[buffer(6)]])
{
    thread KernelContext_0 kernelContext_3;
    (&kernelContext_3)->p_0 = p_1;
    (&kernelContext_3)->positions_0 = positions_1;
    (&kernelContext_3)->ropeTable_0 = ropeTable_1;
    (&kernelContext_3)->pageTable_0 = pageTable_1;
    (&kernelContext_3)->b_0 = b_2;
    (&kernelContext_3)->a_0 = a_2;
    (&kernelContext_3)->errors_0 = errors_2;
    (&kernelContext_3)->c_0 = c_1;
    (&kernelContext_3)->kPool_0 = kPool_1;
    (&kernelContext_3)->vPool_0 = vPool_1;
    threadgroup array<array<float, int(256)>, int(2)> red_1;
    (&kernelContext_3)->red_0 = &red_1;
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % 32U;
    uint col0_0 = group_0.x * 16U + lid_0 / 32U * 2U;
    uint units_0 = p_1->k_0 / 32U;
    FoldOperands_0 _S21 = foldOperands_0(col0_0, &kernelContext_3);
    uint code0_0 = col0_0 * units_0;
    uint _S22 = code0_0 + units_0;
    uint record0_0 = (((&kernelContext_3)->p_0->qparams_0) >> 2U) + col0_0 * (units_0 / 8U);
    uint _S23 = record0_0 + units_0 / 8U;
    uint _S24 = (lane_0 + 16U) & 31U;
    float acc0_1 = 0.0;
    float acc1_1 = 0.0;
    uint b0_0 = 0U;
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
        uint4 q0_0 = (&kernelContext_3)->b_0[code0_0 + bl_0];
        uint4 q1_0 = (&kernelContext_3)->b_0[_S22 + bl_0];
        uint _S25 = 4U * bl_0;
        uint _S26 = bl_0 % 8U;
        float2 sc0_0 = subblockScale_0((&kernelContext_3)->b_0[record0_0 + bl_0 / 8U], _S26);
        float2 sc1_0 = subblockScale_0((&kernelContext_3)->b_0[_S23 + bl_0 / 8U], _S26);
        float3 s_1 = run8_0((&kernelContext_3)->a_0[_S25 + 3U], q0_0.w, q1_0.w, run8_0((&kernelContext_3)->a_0[_S25 + 2U], q0_0.z, q1_0.z, run8_0((&kernelContext_3)->a_0[_S25 + 1U], q0_0.y, q1_0.y, run8_0((&kernelContext_3)->a_0[_S25], q0_0.x, q1_0.x, float3(0.0) ))));
        float _S27 = s_1.z;
        float t0_0 = sc0_0.x * s_1.x - sc0_0.y * _S27;
        float t1_0 = sc1_0.x * s_1.y - sc1_0.y * _S27;
        int _S28 = int(_S24);
        float o0_0 = (simd_shuffle((t0_0), ushort((_S28))));
        float o1_0 = (simd_shuffle((t1_0), ushort((_S28))));
        if(lane_0 < 16U)
        {
            float _S29 = acc1_1 + t1_0 + o1_0;
            acc0_1 = acc0_1 + t0_0 + o0_0;
            acc1_1 = _S29;
        }
        b0_0 = b0_0 + 32U;
    }
    (*(&kernelContext_3)->red_0)[int(0)][lid_0] = acc0_1;
    (*(&kernelContext_3)->red_0)[int(1)][lid_0] = acc1_1;
    uint w_0 = 8U;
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
            uint _S30 = lid_0 + w_0;
            (*(&kernelContext_3)->red_0)[int(0)][lid_0] = (*(&kernelContext_3)->red_0)[int(0)][lid_0] + (*(&kernelContext_3)->red_0)[int(0)][_S30];
            (*(&kernelContext_3)->red_0)[int(1)][lid_0] = (*(&kernelContext_3)->red_0)[int(1)][lid_0] + (*(&kernelContext_3)->red_0)[int(1)][_S30];
        }
        w_0 = w_0 / 2U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(lane_0 == 0U)
    {
        float _S31 = (*(&kernelContext_3)->red_0)[int(0)][lid_0];
        float _S32 = (*(&kernelContext_3)->red_0)[int(1)][lid_0];
        thread FoldOperands_0 _S33 = _S21;
        foldPair_0(col0_0, _S31, _S32, &_S33, &kernelContext_3);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    return;
}

