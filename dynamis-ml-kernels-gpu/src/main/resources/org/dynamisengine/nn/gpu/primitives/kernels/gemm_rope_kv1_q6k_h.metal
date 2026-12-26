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

uint word_0(uint w_0, KernelContext_0 thread* kernelContext_2)
{
    uint4 v_0 = kernelContext_2->b_0[w_0 >> 2U];
    uint part_0 = w_0 & 3U;
    uint _S11;
    if(part_0 == 0U)
    {
        _S11 = v_0.x;
    }
    else
    {
        if(part_0 == 1U)
        {
            _S11 = v_0.y;
        }
        else
        {
            if(part_0 == 2U)
            {
                _S11 = v_0.z;
            }
            else
            {
                _S11 = v_0.w;
            }
        }
    }
    return _S11;
}

float qF16ToF32_0(uint h_1)
{
    return (as_type<half>((ushort)((h_1 & 65535U))));
}

float2 unitScales6_0(uint dWord_0, uint scaleWord_0)
{
    float d_0 = qF16ToF32_0(dWord_0);
    int s0_0 = int(scaleWord_0 & 255U);
    int s1_0 = int((scaleWord_0 >> 8U) & 255U);
    int s0_1;
    if(s0_0 >= int(128))
    {
        s0_1 = s0_0 - int(256);
    }
    else
    {
        s0_1 = s0_0;
    }
    int s1_1;
    if(s1_0 >= int(128))
    {
        s1_1 = s1_0 - int(256);
    }
    else
    {
        s1_1 = s1_0;
    }
    return float2(d_0 * float(s0_1), d_0 * float(s1_1));
}

float2 run8_0(uint4 x_0, uint lo0_0, uint hi0_0, uint lo1_0, uint hi1_0, float2 s_0)
{
    thread float2 _S12 = s_0;
    float v_1 = (as_type<half>((ushort)((((x_0[0U]) >> 0U) & 65535U))));
    int q1_0 = int(((lo1_0 >> 0U) & 15U) | (((hi1_0 >> 0U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_1, float(int(((lo0_0 >> 0U) & 15U) | (((hi0_0 >> 0U) & 3U) << 4U)) - int(32)), s_0.x);
    _S12.y = fma(v_1, float(q1_0), _S12.y);
    float v_2 = (as_type<half>((ushort)((((x_0[0U]) >> 16U) & 65535U))));
    int q1_1 = int(((lo1_0 >> 4U) & 15U) | (((hi1_0 >> 2U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_2, float(int(((lo0_0 >> 4U) & 15U) | (((hi0_0 >> 2U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_2, float(q1_1), _S12.y);
    float v_3 = (as_type<half>((ushort)((((x_0[1U]) >> 0U) & 65535U))));
    int q1_2 = int(((lo1_0 >> 8U) & 15U) | (((hi1_0 >> 4U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_3, float(int(((lo0_0 >> 8U) & 15U) | (((hi0_0 >> 4U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_3, float(q1_2), _S12.y);
    float v_4 = (as_type<half>((ushort)((((x_0[1U]) >> 16U) & 65535U))));
    int q1_3 = int(((lo1_0 >> 12U) & 15U) | (((hi1_0 >> 6U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_4, float(int(((lo0_0 >> 12U) & 15U) | (((hi0_0 >> 6U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_4, float(q1_3), _S12.y);
    float v_5 = (as_type<half>((ushort)((((x_0[2U]) >> 0U) & 65535U))));
    int q1_4 = int(((lo1_0 >> 16U) & 15U) | (((hi1_0 >> 8U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_5, float(int(((lo0_0 >> 16U) & 15U) | (((hi0_0 >> 8U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_5, float(q1_4), _S12.y);
    float v_6 = (as_type<half>((ushort)((((x_0[2U]) >> 16U) & 65535U))));
    int q1_5 = int(((lo1_0 >> 20U) & 15U) | (((hi1_0 >> 10U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_6, float(int(((lo0_0 >> 20U) & 15U) | (((hi0_0 >> 10U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_6, float(q1_5), _S12.y);
    float v_7 = (as_type<half>((ushort)((((x_0[3U]) >> 0U) & 65535U))));
    int q1_6 = int(((lo1_0 >> 24U) & 15U) | (((hi1_0 >> 12U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_7, float(int(((lo0_0 >> 24U) & 15U) | (((hi0_0 >> 12U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_7, float(q1_6), _S12.y);
    float v_8 = (as_type<half>((ushort)((((x_0[3U]) >> 16U) & 65535U))));
    int q1_7 = int(((lo1_0 >> 28U) & 15U) | (((hi1_0 >> 14U) & 3U) << 4U)) - int(32);
    _S12.x = fma(v_8, float(int(((lo0_0 >> 28U) & 15U) | (((hi0_0 >> 14U) & 3U) << 4U)) - int(32)), _S12.x);
    _S12.y = fma(v_8, float(q1_7), _S12.y);
    return _S12;
}

void dg_report_error_0(uint device* errors_1, uint code_0, uint index_0)
{
    uint _S13 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_1+int(0))), code_0, memory_order_relaxed);
    uint _S14 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_1+int(1))), ~index_0, memory_order_relaxed);
    uint _S15 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_1+int(2))), 1U, memory_order_relaxed);
    return;
}

bool dg_is_finite_0(float x_1)
{
    return ((as_type<uint>((x_1))) & 2139095040U) != 2139095040U;
}

bool halfNonfinite_0(half h_2)
{
    return !dg_is_finite_0(float(h_2));
}

void foldPair_0(uint j_1, float acc0_0, float acc1_0, const FoldOperands_0 thread* o_1, KernelContext_0 thread* kernelContext_3)
{
    half h0_0 = half(kernelContext_3->p_0->alpha_0 * acc0_0);
    half h1_0 = half(kernelContext_3->p_0->alpha_0 * acc1_0);
    uint kStart_1 = kernelContext_3->p_0->qRows_0;
    bool _S16;
    if(j_1 < (kernelContext_3->p_0->qRows_0 + kernelContext_3->p_0->kRows_0))
    {
        bool isQ_0 = j_1 < kStart_1;
        if((o_1->position_1) >= (kernelContext_3->p_0->tablePositions_0))
        {
            if(j_1 == 0U)
            {
                _S16 = true;
            }
            else
            {
                _S16 = j_1 == kStart_1;
            }
            if(_S16)
            {
                dg_report_error_0(kernelContext_3->errors_0, 1U, 0U);
            }
            return;
        }
        float a_1 = float(h0_0);
        float b_1 = float(h1_0);
        float sn_0 = o_1->cs_0.y;
        float _S17 = o_1->cs_0.x;
        float y0_0 = a_1 * _S17 - b_1 * sn_0;
        float y1_0 = a_1 * sn_0 + b_1 * _S17;
        if(isQ_0)
        {
            *(kernelContext_3->c_0+j_1) = half(y0_0);
            *(kernelContext_3->c_0+(j_1 + 1U)) = half(y1_0);
            return;
        }
        half k0_0 = half(y0_0);
        half k1_0 = half(y1_0);
        if((kernelContext_3->p_0->position_0) >= (kernelContext_3->p_0->reservedTokens_0))
        {
            return;
        }
        uint _S18 = o_1->at_0;
        *(kernelContext_3->kPool_0+o_1->at_0) = k0_0;
        *(kernelContext_3->kPool_0+(_S18 + 1U)) = k1_0;
        if(halfNonfinite_0(k0_0))
        {
            _S16 = true;
        }
        else
        {
            _S16 = halfNonfinite_0(k1_0);
        }
        if(_S16)
        {
            dg_report_error_0(kernelContext_3->errors_0, 18U, kernelContext_3->p_0->position_0);
        }
    }
    else
    {
        if((kernelContext_3->p_0->position_0) >= (kernelContext_3->p_0->reservedTokens_0))
        {
            return;
        }
        uint _S19 = o_1->at_0;
        *(kernelContext_3->vPool_0+o_1->at_0) = h0_0;
        *(kernelContext_3->vPool_0+(_S19 + 1U)) = h1_0;
        if(halfNonfinite_0(h0_0))
        {
            _S16 = true;
        }
        else
        {
            _S16 = halfNonfinite_0(h1_0);
        }
        if(_S16)
        {
            dg_report_error_0(kernelContext_3->errors_0, 34U, kernelContext_3->p_0->position_0);
        }
    }
    return;
}

[[kernel]] void gemm_rope_kv1_q6k_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(9)]], uint device* positions_1 [[buffer(3)]], float2 device* ropeTable_1 [[buffer(4)]], uint device* pageTable_1 [[buffer(7)]], uint4 device* b_2 [[buffer(1)]], uint4 device* a_2 [[buffer(0)]], uint device* errors_2 [[buffer(8)]], half device* c_1 [[buffer(2)]], half device* kPool_1 [[buffer(5)]], half device* vPool_1 [[buffer(6)]])
{
    thread KernelContext_0 kernelContext_4;
    (&kernelContext_4)->p_0 = p_1;
    (&kernelContext_4)->positions_0 = positions_1;
    (&kernelContext_4)->ropeTable_0 = ropeTable_1;
    (&kernelContext_4)->pageTable_0 = pageTable_1;
    (&kernelContext_4)->b_0 = b_2;
    (&kernelContext_4)->a_0 = a_2;
    (&kernelContext_4)->errors_0 = errors_2;
    (&kernelContext_4)->c_0 = c_1;
    (&kernelContext_4)->kPool_0 = kPool_1;
    (&kernelContext_4)->vPool_0 = vPool_1;
    threadgroup array<array<float, int(256)>, int(2)> red_1;
    (&kernelContext_4)->red_0 = &red_1;
    uint lid_0 = local_0.x;
    uint lane_0 = lid_0 % 32U;
    uint col0_0 = group_0.x * 16U + lid_0 / 32U * 2U;
    uint units_0 = p_1->k_0 / 32U;
    FoldOperands_0 _S20 = foldOperands_0(col0_0, &kernelContext_4);
    uint code0_0 = col0_0 * units_0;
    uint _S21 = code0_0 + units_0;
    uint _S22 = ((&kernelContext_4)->p_0->qhigh_0) >> 2U;
    uint record0_0 = (&kernelContext_4)->p_0->qparams_0 + col0_0 * (units_0 / 8U) * 5U;
    uint _S23 = record0_0 + units_0 / 8U * 5U;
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
        uint _S25 = code0_0 + bl_0;
        uint4 q0_0 = (&kernelContext_4)->b_0[_S25];
        uint _S26 = _S21 + bl_0;
        uint4 q1_8 = (&kernelContext_4)->b_0[_S26];
        uint4 h0_1 = (&kernelContext_4)->b_0[_S22 + (_S25 >> 1U)];
        uint4 h1_1 = (&kernelContext_4)->b_0[_S22 + (_S26 >> 1U)];
        uint at0_0 = record0_0 + 5U * (bl_0 / 8U);
        uint at1_0 = _S23 + 5U * (bl_0 / 8U);
        uint pair_0 = 1U + bl_0 % 8U / 2U;
        uint shift_0 = 16U * (bl_0 % 2U);
        uint _S27 = word_0(at0_0, &kernelContext_4);
        uint _S28 = word_0(at0_0 + pair_0, &kernelContext_4);
        float2 d0_0 = unitScales6_0(_S27, _S28 >> shift_0);
        uint _S29 = word_0(at1_0, &kernelContext_4);
        uint _S30 = word_0(at1_0 + pair_0, &kernelContext_4);
        float2 d1_0 = unitScales6_0(_S29, _S30 >> shift_0);
        uint _S31 = 4U * bl_0;
        uint4 x0_0 = (&kernelContext_4)->a_0[_S31];
        uint4 x1_0 = (&kernelContext_4)->a_0[_S31 + 1U];
        uint4 x2_0 = (&kernelContext_4)->a_0[_S31 + 2U];
        uint4 x3_0 = (&kernelContext_4)->a_0[_S31 + 3U];
        bool _S32 = (bl_0 & 1U) != 0U;
        uint2 hb0_0;
        if(_S32)
        {
            hb0_0 = h0_1.zw;
        }
        else
        {
            hb0_0 = h0_1.xy;
        }
        uint2 hb1_0;
        if(_S32)
        {
            hb1_0 = h1_1.zw;
        }
        else
        {
            hb1_0 = h1_1.xy;
        }
        uint _S33 = hb0_0.x;
        uint _S34 = hb1_0.x;
        float2 _S35 = float2(0.0) ;
        float2 s_1 = run8_0(x1_0, q0_0.y, _S33 >> 16U, q1_8.y, _S34 >> 16U, run8_0(x0_0, q0_0.x, _S33, q1_8.x, _S34, _S35));
        uint _S36 = hb0_0.y;
        uint _S37 = hb1_0.y;
        float2 s2_0 = run8_0(x3_0, q0_0.w, _S36 >> 16U, q1_8.w, _S37 >> 16U, run8_0(x2_0, q0_0.z, _S36, q1_8.z, _S37, _S35));
        float t00_0 = d0_0.x * s_1.x;
        float t01_0 = d0_0.y * s2_0.x;
        float t10_0 = d1_0.x * s_1.y;
        float t11_0 = d1_0.y * s2_0.y;
        int _S38 = int(_S24);
        float o00_0 = (simd_shuffle((t00_0), ushort((_S38))));
        float o01_0 = (simd_shuffle((t01_0), ushort((_S38))));
        float o10_0 = (simd_shuffle((t10_0), ushort((_S38))));
        float o11_0 = (simd_shuffle((t11_0), ushort((_S38))));
        if(lane_0 < 16U)
        {
            float _S39 = acc1_1 + t10_0 + t11_0 + o10_0 + o11_0;
            acc0_1 = acc0_1 + t00_0 + t01_0 + o00_0 + o01_0;
            acc1_1 = _S39;
        }
        b0_0 = b0_0 + 32U;
    }
    (*(&kernelContext_4)->red_0)[int(0)][lid_0] = acc0_1;
    (*(&kernelContext_4)->red_0)[int(1)][lid_0] = acc1_1;
    uint w_1 = 8U;
    for(;;)
    {
        if(w_1 > 0U)
        {
        }
        else
        {
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(lane_0 < w_1)
        {
            uint _S40 = lid_0 + w_1;
            (*(&kernelContext_4)->red_0)[int(0)][lid_0] = (*(&kernelContext_4)->red_0)[int(0)][lid_0] + (*(&kernelContext_4)->red_0)[int(0)][_S40];
            (*(&kernelContext_4)->red_0)[int(1)][lid_0] = (*(&kernelContext_4)->red_0)[int(1)][lid_0] + (*(&kernelContext_4)->red_0)[int(1)][_S40];
        }
        w_1 = w_1 / 2U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(lane_0 == 0U)
    {
        float _S41 = (*(&kernelContext_4)->red_0)[int(0)][lid_0];
        float _S42 = (*(&kernelContext_4)->red_0)[int(1)][lid_0];
        thread FoldOperands_0 _S43 = _S20;
        foldPair_0(col0_0, _S41, _S42, &_S43, &kernelContext_4);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    return;
}

