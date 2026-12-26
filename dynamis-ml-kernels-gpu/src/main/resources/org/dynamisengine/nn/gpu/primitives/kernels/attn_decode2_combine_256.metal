#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct Decode2Params_0
{
    uint heads_0;
    uint kvHeads_0;
    uint queries_0;
    uint keys_0;
    uint headDim_0;
    float scale_0;
    uint pageSize_0;
    uint window_0;
    uint rowFirst_0;
    uint rowCount_0;
    uint partSize_0;
    uint partStride_0;
};

uint decode2Keys_0(const Decode2Params_0 constant* p_0, uint row_0)
{
    return p_0->keys_0 - p_0->queries_0 + 1U + row_0;
}

uint firstbithigh_0(uint value_0)
{
    uint _S1;
    if(int(value_0) < int(0))
    {
        _S1 = ~value_0;
    }
    else
    {
        _S1 = value_0;
    }
    if(_S1 == 0U)
    {
        return 4294967295U;
    }
    uint _S2 = clz(_S1);
    return 31U - _S2;
}

uint decode2PartSize_0(uint n_0)
{
    uint k_0 = firstbithigh_0(n_0);
    uint _S3;
    if(k_0 >= 9U)
    {
        _S3 = 1U << (k_0 - 4U);
    }
    else
    {
        _S3 = 32U;
    }
    return _S3;
}

uint decode2Partial_0(const Decode2Params_0 constant* p_1, uint row_1, uint head_0, uint part_0)
{
    return (row_1 * p_1->heads_0 + head_0) * p_1->partStride_0 + part_0;
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S4;
    if(a_0 == 0.0)
    {
        _S4 = b_0 == 0.0;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        _S4 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        return b_0;
    }
    float _S5;
    if(a_0 >= b_0)
    {
        _S5 = a_0;
    }
    else
    {
        _S5 = b_0;
    }
    return _S5;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S6;
    if(a_1 == 0.0)
    {
        _S6 = b_1 == 0.0;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        _S6 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        return b_1;
    }
    float _S7;
    if(a_1 <= b_1)
    {
        _S7 = a_1;
    }
    else
    {
        _S7 = b_1;
    }
    return _S7;
}

float reproducibleExp_0(float x_0)
{
    float c_0 = jmin_0(jmax_0(x_0, -104.0), 89.0);
    float kf_0 = c_0 * 1.4426950216293335 + 1.2582912e+07 - 1.2582912e+07;
    float r_0 = fma(kf_0, 0.00021219444170129, fma(kf_0, -0.693359375, c_0));
    int k_1 = int(kf_0);
    int k1_0 = k_1 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_1 - k1_0 + int(127)) << 23U))));
}

float attentionExp_0(float x_1)
{
    float _S8;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S8 = reproducibleExp_0(x_1);
    }
    else
    {
        _S8 = exp(x_1);
    }
    return _S8;
}

uint decode2AccBase_0(const Decode2Params_0 constant* p_2)
{
    return 2U * p_2->queries_0 * p_2->heads_0 * p_2->partStride_0;
}

uint qF32ToF16_0(float f_0)
{
    uint x_2 = (as_type<uint>((f_0)));
    uint sign_0 = (x_2 >> 16U) & 32768U;
    uint e_0 = (x_2 >> 23U) & 255U;
    uint mant_0 = x_2 & 8388607U;
    uint h_0;
    if(e_0 == 255U)
    {
        uint _S9 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S9 | h_0;
    }
    int exp_0 = int(e_0) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S10;
    if(exp_0 <= int(0))
    {
        if(exp_0 < int(-10))
        {
            return sign_0;
        }
        uint mant_1 = mant_0 | 8388608U;
        uint shift_0 = uint(int(14) - exp_0);
        uint h_1 = mant_1 >> shift_0;
        uint rem_0 = mant_1 & ((1U << shift_0) - 1U);
        uint halfway_0 = 1U << (shift_0 - 1U);
        if(rem_0 > halfway_0)
        {
            _S10 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S10 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S10 = false;
            }
        }
        if(_S10)
        {
            h_0 = h_1 + 1U;
        }
        else
        {
            h_0 = h_1;
        }
        return sign_0 | h_0;
    }
    uint h_2 = (uint(exp_0) << 10U) | (mant_0 >> 13U);
    uint rem_1 = mant_0 & 8191U;
    if(rem_1 > 4096U)
    {
        _S10 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S10 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S10 = false;
        }
    }
    if(_S10)
    {
        h_0 = h_2 + 1U;
    }
    else
    {
        h_0 = h_2;
    }
    return sign_0 | h_0;
}

uint attnPack_0(float lo_0, float hi_0)
{
    return (qF32ToF16_0(lo_0)) | ((qF32ToF16_0(hi_0)) << 16U);
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_3;
    float device* partials_0;
    uint device* o_0;
    array<uint, int(32)> threadgroup* mergeKind_0;
    array<float, int(32)> threadgroup* mergeA_0;
    array<float, int(32)> threadgroup* mergeB_0;
    float threadgroup* finalL_0;
};

[[kernel]] void attn_decode2_combine_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_4 [[buffer(2)]], float device* partials_1 [[buffer(0)]], uint device* o_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_3 = p_4;
    (&kernelContext_0)->partials_0 = partials_1;
    (&kernelContext_0)->o_0 = o_1;
    threadgroup array<uint, int(32)> mergeKind_1;
    (&kernelContext_0)->mergeKind_0 = &mergeKind_1;
    threadgroup array<float, int(32)> mergeA_1;
    (&kernelContext_0)->mergeA_0 = &mergeA_1;
    threadgroup array<float, int(32)> mergeB_1;
    (&kernelContext_0)->mergeB_0 = &mergeB_1;
    threadgroup float finalL_1;
    (&kernelContext_0)->finalL_0 = &finalL_1;
    uint t_0 = local_0.x;
    uint row_2 = group_0.x;
    uint head_1 = group_0.y;
    uint _S11 = decode2Keys_0(p_4, row_2);
    uint _S12 = decode2PartSize_0(_S11);
    uint parts_0 = (_S11 + _S12 - 1U) / _S12;
    uint j_0;
    uint count_0;
    uint merge_0;
    uint merge_1;
    uint next_0;
    if(t_0 == 0U)
    {
        thread array<float, int(32)> m_0;
        thread array<float, int(32)> l_0;
        j_0 = 0U;
        for(;;)
        {
            if(j_0 < parts_0)
            {
            }
            else
            {
                break;
            }
            uint _S13 = decode2Partial_0((&kernelContext_0)->p_3, row_2, head_1, j_0);
            uint _S14 = 2U * _S13;
            m_0[j_0] = *((&kernelContext_0)->partials_0+_S14);
            l_0[j_0] = *((&kernelContext_0)->partials_0+(_S14 + 1U));
            j_0 = j_0 + 1U;
        }
        count_0 = parts_0;
        merge_0 = 0U;
        for(;;)
        {
            if(count_0 > 1U)
            {
            }
            else
            {
                break;
            }
            j_0 = 0U;
            merge_1 = merge_0;
            next_0 = 0U;
            for(;;)
            {
                if(j_0 < count_0)
                {
                }
                else
                {
                    break;
                }
                uint _S15 = j_0 + 1U;
                if(_S15 < count_0)
                {
                    float ma_0 = m_0[j_0];
                    float mb_0 = m_0[_S15];
                    float _S16 = (as_type<float>((4286578688U)));
                    if((m_0[j_0]) == _S16)
                    {
                        (*(&kernelContext_0)->mergeKind_0)[merge_1] = 2U;
                        m_0[next_0] = mb_0;
                        l_0[next_0] = l_0[_S15];
                    }
                    else
                    {
                        if(mb_0 == _S16)
                        {
                            (*(&kernelContext_0)->mergeKind_0)[merge_1] = 1U;
                            m_0[next_0] = ma_0;
                            l_0[next_0] = l_0[j_0];
                        }
                        else
                        {
                            float _S17 = max(ma_0, mb_0);
                            float ea_0 = attentionExp_0(ma_0 - _S17);
                            float eb_0 = attentionExp_0(mb_0 - _S17);
                            (*(&kernelContext_0)->mergeKind_0)[merge_1] = 0U;
                            (*(&kernelContext_0)->mergeA_0)[merge_1] = ea_0;
                            (*(&kernelContext_0)->mergeB_0)[merge_1] = eb_0;
                            m_0[next_0] = _S17;
                            l_0[next_0] = l_0[j_0] * ea_0 + l_0[_S15] * eb_0;
                        }
                    }
                    merge_1 = merge_1 + 1U;
                }
                else
                {
                    m_0[next_0] = m_0[j_0];
                    l_0[next_0] = l_0[j_0];
                }
                uint _S18 = next_0 + 1U;
                j_0 = j_0 + 2U;
                next_0 = _S18;
            }
            count_0 = next_0;
            merge_0 = merge_1;
        }
        *(&kernelContext_0)->finalL_0 = l_0[int(0)];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 >= 128U)
    {
        return;
    }
    uint _S19 = decode2AccBase_0((&kernelContext_0)->p_3);
    thread array<float, int(32)> lo_1;
    thread array<float, int(32)> hi_1;
    j_0 = 0U;
    for(;;)
    {
        if(j_0 < parts_0)
        {
        }
        else
        {
            break;
        }
        uint _S20 = decode2Partial_0((&kernelContext_0)->p_3, row_2, head_1, j_0);
        uint base_0 = _S19 + _S20 * 256U + 2U * t_0;
        lo_1[j_0] = *((&kernelContext_0)->partials_0+base_0);
        hi_1[j_0] = *((&kernelContext_0)->partials_0+(base_0 + 1U));
        j_0 = j_0 + 1U;
    }
    count_0 = parts_0;
    merge_1 = 0U;
    for(;;)
    {
        if(count_0 > 1U)
        {
        }
        else
        {
            break;
        }
        j_0 = 0U;
        merge_0 = merge_1;
        next_0 = 0U;
        for(;;)
        {
            if(j_0 < count_0)
            {
            }
            else
            {
                break;
            }
            uint _S21 = j_0 + 1U;
            if(_S21 < count_0)
            {
                uint kind_0 = (*(&kernelContext_0)->mergeKind_0)[merge_0];
                if(((*(&kernelContext_0)->mergeKind_0)[merge_0]) == 2U)
                {
                    lo_1[next_0] = lo_1[_S21];
                    hi_1[next_0] = hi_1[_S21];
                }
                else
                {
                    if(kind_0 == 1U)
                    {
                        lo_1[next_0] = lo_1[j_0];
                        hi_1[next_0] = hi_1[j_0];
                    }
                    else
                    {
                        float ea_1 = (*(&kernelContext_0)->mergeA_0)[merge_0];
                        float eb_1 = (*(&kernelContext_0)->mergeB_0)[merge_0];
                        lo_1[next_0] = lo_1[j_0] * (*(&kernelContext_0)->mergeA_0)[merge_0] + lo_1[_S21] * (*(&kernelContext_0)->mergeB_0)[merge_0];
                        hi_1[next_0] = hi_1[j_0] * ea_1 + hi_1[_S21] * eb_1;
                    }
                }
                merge_0 = merge_0 + 1U;
            }
            else
            {
                lo_1[next_0] = lo_1[j_0];
                hi_1[next_0] = hi_1[j_0];
            }
            uint _S22 = next_0 + 1U;
            j_0 = j_0 + 2U;
            next_0 = _S22;
        }
        count_0 = next_0;
        merge_1 = merge_0;
    }
    float threadgroup* _S23 = (&kernelContext_0)->finalL_0;
    *((&kernelContext_0)->o_0+((head_1 * (&kernelContext_0)->p_3->queries_0 + row_2) * 128U + t_0)) = attnPack_0(lo_1[int(0)] / *_S23, hi_1[int(0)] / *_S23);
    return;
}

