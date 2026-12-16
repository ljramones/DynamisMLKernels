#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint dg_linear_group_0(uint3 group_0, uint gridX_0)
{
    return group_0.y * gridX_0 + group_0.x;
}

uint dg_linear_thread_0(uint3 group_1, uint3 local_0, uint gridX_1, uint groupThreads_0)
{
    return dg_linear_group_0(group_1, gridX_1) * groupThreads_0 + local_0.x;
}

void dg_report_error_0(uint device* errors_0, uint code_0, uint index_0)
{
    uint _S1 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_0+int(0))), code_0, memory_order_relaxed);
    uint _S2 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_0+int(1))), ~index_0, memory_order_relaxed);
    uint _S3 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_0+int(2))), 1U, memory_order_relaxed);
    return;
}

bool dg_is_finite_0(float x_0)
{
    return ((as_type<uint>((x_0))) & 2139095040U) != 2139095040U;
}

bool halfNonfinite_0(half h_0)
{
    return !dg_is_finite_0(float(h_0));
}

struct RopeKvParams_0
{
    uint tokens_0;
    uint heads_0;
    uint kvHeads_0;
    uint headDim_0;
    uint ldq_0;
    uint ldk_0;
    uint ldv_0;
    uint ldy_0;
    uint layout_0;
    uint positions_0;
    uint position_0;
    uint pageSize_0;
    uint reservedTokens_0;
    uint count_0;
    uint gridX_2;
};

struct KernelContext_0
{
    RopeKvParams_0 constant* p_0;
    uint device* pages_0;
    uint device* pos_0;
    uint device* errors_1;
    half device* q_0;
    half device* k_0;
    float2 device* table_0;
    half device* y_0;
    half device* kPool_0;
    half device* v_0;
    half device* vPool_0;
};

[[kernel]] void rope_kv_write(uint3 group_2 [[threadgroup_position_in_grid]], uint3 local_1 [[thread_position_in_threadgroup]], RopeKvParams_0 constant* p_1 [[buffer(10)]], uint device* pages_1 [[buffer(8)]], uint device* pos_1 [[buffer(3)]], uint device* errors_2 [[buffer(9)]], half device* q_1 [[buffer(0)]], half device* k_1 [[buffer(1)]], float2 device* table_1 [[buffer(4)]], half device* y_1 [[buffer(5)]], half device* kPool_1 [[buffer(6)]], half device* v_1 [[buffer(2)]], half device* vPool_1 [[buffer(7)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->pages_0 = pages_1;
    (&kernelContext_0)->pos_0 = pos_1;
    (&kernelContext_0)->errors_1 = errors_2;
    (&kernelContext_0)->q_0 = q_1;
    (&kernelContext_0)->k_0 = k_1;
    (&kernelContext_0)->table_0 = table_1;
    (&kernelContext_0)->y_0 = y_1;
    (&kernelContext_0)->kPool_0 = kPool_1;
    (&kernelContext_0)->v_0 = v_1;
    (&kernelContext_0)->vPool_0 = vPool_1;
    uint id_0 = dg_linear_thread_0(group_2, local_1, p_1->gridX_2, 256U);
    if(id_0 >= (p_1->count_0))
    {
        return;
    }
    uint halfHead_0 = (&kernelContext_0)->p_0->headDim_0 / 2U;
    uint units_0 = (&kernelContext_0)->p_0->heads_0 + 2U * (&kernelContext_0)->p_0->kvHeads_0;
    uint i_0 = id_0 % halfHead_0;
    uint _S4 = id_0 / halfHead_0;
    uint u_0 = _S4 % units_0;
    uint _S5 = id_0 / halfHead_0;
    uint tok_0 = _S5 / units_0;
    bool store_0;
    if(((&kernelContext_0)->p_0->position_0) <= ((&kernelContext_0)->p_0->reservedTokens_0))
    {
        store_0 = ((&kernelContext_0)->p_0->tokens_0) <= ((&kernelContext_0)->p_0->reservedTokens_0 - (&kernelContext_0)->p_0->position_0);
    }
    else
    {
        store_0 = false;
    }
    uint kvPos_0 = (&kernelContext_0)->p_0->position_0 + tok_0;
    uint h_1;
    if(u_0 < ((&kernelContext_0)->p_0->heads_0))
    {
        h_1 = 0U;
    }
    else
    {
        uint _S6 = (u_0 - (&kernelContext_0)->p_0->heads_0) % (&kernelContext_0)->p_0->kvHeads_0;
        h_1 = _S6;
    }
    bool _S7;
    if(store_0)
    {
        _S7 = u_0 >= ((&kernelContext_0)->p_0->heads_0);
    }
    else
    {
        _S7 = false;
    }
    uint slot_0;
    if(_S7)
    {
        uint _S8 = kvPos_0 / (&kernelContext_0)->p_0->pageSize_0;
        uint _S9 = ((&kernelContext_0)->pages_0[_S8] * (&kernelContext_0)->p_0->kvHeads_0 + h_1) * (&kernelContext_0)->p_0->pageSize_0;
        uint _S10 = kvPos_0 % (&kernelContext_0)->p_0->pageSize_0;
        slot_0 = (_S9 + _S10) * (&kernelContext_0)->p_0->headDim_0;
    }
    else
    {
        slot_0 = 0U;
    }
    if(u_0 < ((&kernelContext_0)->p_0->heads_0 + (&kernelContext_0)->p_0->kvHeads_0))
    {
        uint position_1 = (&kernelContext_0)->pos_0[tok_0];
        if(position_1 >= ((&kernelContext_0)->p_0->positions_0))
        {
            if(i_0 == 0U)
            {
                if(u_0 == 0U)
                {
                    store_0 = true;
                }
                else
                {
                    store_0 = u_0 == ((&kernelContext_0)->p_0->heads_0);
                }
            }
            else
            {
                store_0 = false;
            }
            if(store_0)
            {
                dg_report_error_0((&kernelContext_0)->errors_1, 1U, tok_0);
            }
            return;
        }
        uint ia_0;
        if(((&kernelContext_0)->p_0->layout_0) == 0U)
        {
            ia_0 = 2U * i_0;
        }
        else
        {
            ia_0 = i_0;
        }
        uint ib_0;
        if(((&kernelContext_0)->p_0->layout_0) == 0U)
        {
            ib_0 = 2U * i_0 + 1U;
        }
        else
        {
            ib_0 = i_0 + halfHead_0;
        }
        bool isQ_0 = u_0 < ((&kernelContext_0)->p_0->heads_0);
        uint bx_0;
        if(isQ_0)
        {
            bx_0 = tok_0 * (&kernelContext_0)->p_0->ldq_0 + u_0 * (&kernelContext_0)->p_0->headDim_0;
        }
        else
        {
            bx_0 = tok_0 * (&kernelContext_0)->p_0->ldk_0 + h_1 * (&kernelContext_0)->p_0->headDim_0;
        }
        float a_0;
        if(isQ_0)
        {
            a_0 = float((&kernelContext_0)->q_0[bx_0 + ia_0]);
        }
        else
        {
            a_0 = float((&kernelContext_0)->k_0[bx_0 + ia_0]);
        }
        float b_0;
        if(isQ_0)
        {
            b_0 = float((&kernelContext_0)->q_0[bx_0 + ib_0]);
        }
        else
        {
            b_0 = float((&kernelContext_0)->k_0[bx_0 + ib_0]);
        }
        float2 cs_0 = (&kernelContext_0)->table_0[position_1 * halfHead_0 + i_0];
        float sn_0 = cs_0.y;
        float _S11 = cs_0.x;
        half y0_0 = half(a_0 * _S11 - b_0 * sn_0);
        half y1_0 = half(a_0 * sn_0 + b_0 * _S11);
        if(isQ_0)
        {
            uint by_0 = tok_0 * (&kernelContext_0)->p_0->ldy_0 + u_0 * (&kernelContext_0)->p_0->headDim_0;
            *((&kernelContext_0)->y_0+(by_0 + ia_0)) = y0_0;
            *((&kernelContext_0)->y_0+(by_0 + ib_0)) = y1_0;
            return;
        }
        if(!store_0)
        {
            return;
        }
        *((&kernelContext_0)->kPool_0+(slot_0 + ia_0)) = y0_0;
        *((&kernelContext_0)->kPool_0+(slot_0 + ib_0)) = y1_0;
        if(halfNonfinite_0(y0_0))
        {
            store_0 = true;
        }
        else
        {
            store_0 = halfNonfinite_0(y1_0);
        }
        if(store_0)
        {
            dg_report_error_0((&kernelContext_0)->errors_1, 18U, kvPos_0);
        }
    }
    else
    {
        if(!store_0)
        {
            return;
        }
        uint _S12 = 2U * i_0;
        uint bv_0 = tok_0 * (&kernelContext_0)->p_0->ldv_0 + h_1 * (&kernelContext_0)->p_0->headDim_0 + _S12;
        half v0_0 = (&kernelContext_0)->v_0[bv_0];
        half v1_0 = (&kernelContext_0)->v_0[bv_0 + 1U];
        uint _S13 = slot_0 + _S12;
        *((&kernelContext_0)->vPool_0+_S13) = v0_0;
        *((&kernelContext_0)->vPool_0+(_S13 + 1U)) = v1_0;
        if(halfNonfinite_0(v0_0))
        {
            store_0 = true;
        }
        else
        {
            store_0 = halfNonfinite_0(v1_0);
        }
        if(store_0)
        {
            dg_report_error_0((&kernelContext_0)->errors_1, 34U, kvPos_0);
        }
    }
    return;
}

