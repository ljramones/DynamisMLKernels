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

bool kv_nonfinite_0(uint w_0)
{
    bool _S1;
    if((w_0 & 31744U) == 31744U)
    {
        _S1 = true;
    }
    else
    {
        _S1 = (w_0 & 2080374784U) == 2080374784U;
    }
    return _S1;
}

void dg_report_error_0(uint device* errors_0, uint code_0, uint index_0)
{
    uint _S2 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_0+int(0))), code_0, memory_order_relaxed);
    uint _S3 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_0+int(1))), ~index_0, memory_order_relaxed);
    uint _S4 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_0+int(2))), 1U, memory_order_relaxed);
    return;
}

struct KvWriteParams_0
{
    uint kvHeads_0;
    uint headDim_0;
    uint tokens_0;
    uint position_0;
    uint pageSize_0;
    uint headStride_0;
    uint tokenStride_0;
    uint gridX_1;
    uint reservedTokens_0;
};

struct KernelContext_0
{
    KvWriteParams_0 constant* p_0;
    uint device* table_0;
    uint device* kSrc_0;
    uint device* vSrc_0;
    uint device* kPool_0;
    uint device* vPool_0;
    uint device* errors_1;
};

[[kernel]] void kv_write(uint3 group_1 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], KvWriteParams_0 constant* p_1 [[buffer(6)]], uint device* table_1 [[buffer(4)]], uint device* kSrc_1 [[buffer(0)]], uint device* vSrc_1 [[buffer(1)]], uint device* kPool_1 [[buffer(2)]], uint device* vPool_1 [[buffer(3)]], uint device* errors_2 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->table_0 = table_1;
    (&kernelContext_0)->kSrc_0 = kSrc_1;
    (&kernelContext_0)->vSrc_0 = vSrc_1;
    (&kernelContext_0)->kPool_0 = kPool_1;
    (&kernelContext_0)->vPool_0 = vPool_1;
    (&kernelContext_0)->errors_1 = errors_2;
    bool _S5;
    if((p_1->position_0) > (p_1->reservedTokens_0))
    {
        _S5 = true;
    }
    else
    {
        _S5 = ((&kernelContext_0)->p_0->tokens_0) > (p_1->reservedTokens_0 - p_1->position_0);
    }
    if(_S5)
    {
        return;
    }
    uint d2_0 = (&kernelContext_0)->p_0->headDim_0 / 2U;
    uint id_0 = dg_linear_group_0(group_1, (&kernelContext_0)->p_0->gridX_1) * 256U + local_0.x;
    if(id_0 >= ((&kernelContext_0)->p_0->tokens_0 * (&kernelContext_0)->p_0->kvHeads_0 * d2_0))
    {
        return;
    }
    uint pr_0 = id_0 % d2_0;
    uint _S6 = id_0 / d2_0;
    uint h_0 = _S6 % (&kernelContext_0)->p_0->kvHeads_0;
    uint t_0 = id_0 / (d2_0 * (&kernelContext_0)->p_0->kvHeads_0);
    uint src_0 = (h_0 * (&kernelContext_0)->p_0->headStride_0 + t_0 * (&kernelContext_0)->p_0->tokenStride_0) / 2U + pr_0;
    uint pos_0 = p_1->position_0 + t_0;
    uint _S7 = pos_0 / (&kernelContext_0)->p_0->pageSize_0;
    uint _S8 = (*((&kernelContext_0)->table_0+_S7) * (&kernelContext_0)->p_0->kvHeads_0 + h_0) * (&kernelContext_0)->p_0->pageSize_0;
    uint _S9 = pos_0 % (&kernelContext_0)->p_0->pageSize_0;
    uint dst_0 = (_S8 + _S9) * d2_0 + pr_0;
    uint device* _S10 = (&kernelContext_0)->kSrc_0+src_0;
    uint kw_0 = *_S10;
    uint vw_0 = *((&kernelContext_0)->vSrc_0+src_0);
    *((&kernelContext_0)->kPool_0+dst_0) = *_S10;
    *((&kernelContext_0)->vPool_0+dst_0) = vw_0;
    uint _S11;
    if(kv_nonfinite_0(kw_0))
    {
        _S11 = 16U;
    }
    else
    {
        _S11 = 0U;
    }
    uint _S12;
    if(kv_nonfinite_0(vw_0))
    {
        _S12 = 32U;
    }
    else
    {
        _S12 = 0U;
    }
    uint code_1 = _S11 | _S12;
    if(code_1 != 0U)
    {
        dg_report_error_0((&kernelContext_0)->errors_1, 2U | code_1, pos_0);
    }
    return;
}

