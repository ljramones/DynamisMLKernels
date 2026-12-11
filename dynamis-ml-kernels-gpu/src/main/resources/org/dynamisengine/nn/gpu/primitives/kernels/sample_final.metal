#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
float dg_negative_infinity_0()
{
    return (as_type<float>((4286578688U)));
}

uint pow2Above_0(uint x_0)
{
    uint s_0 = 1U;
    for(;;)
    {
        if(s_0 < x_0)
        {
        }
        else
        {
            break;
        }
        s_0 = s_0 * 2U;
    }
    return s_0;
}

bool before_0(float va_0, uint ia_0, float vb_0, uint ib_0)
{
    bool _S1;
    if(va_0 > vb_0)
    {
        _S1 = true;
    }
    else
    {
        if(va_0 == vb_0)
        {
            _S1 = ia_0 < ib_0;
        }
        else
        {
            _S1 = false;
        }
    }
    return _S1;
}

struct SampleParams_0
{
    uint rows_0;
    uint vocab_0;
    uint ldl_0;
    uint chunks_0;
    uint restricted_0;
    uint lists_0;
    uint stride_0;
    uint head_0;
    uint perGroup_0;
};

struct KernelContext_0
{
    SampleParams_0 constant* p_0;
    uint4 device* info_0;
    uint4 device* draws_0;
    uint device* tokens_0;
    uint2 device* best_0;
    float device* sortedV_0;
    uint device* sortedI_0;
    array<float, int(1024)> threadgroup* sv_0;
    array<uint, int(1024)> threadgroup* si_0;
    float threadgroup* gMax_0;
    uint threadgroup* gIdx_0;
    float threadgroup* gS0_0;
    uint threadgroup* gLast_0;
};

uint countBefore_0(uint b_0, uint len_0, float v_0, uint i_0, bool orEqual_0, KernelContext_0 thread* kernelContext_0)
{
    uint lo_0 = 0U;
    uint hi_0 = len_0;
    for(;;)
    {
        if(lo_0 < hi_0)
        {
        }
        else
        {
            break;
        }
        uint mid_0 = (lo_0 + hi_0) / 2U;
        uint _S2 = b_0 + mid_0;
        float mv_0 = (*kernelContext_0->sv_0)[_S2];
        uint mi_0 = (*kernelContext_0->si_0)[_S2];
        bool goesBefore_0;
        if(before_0((*kernelContext_0->sv_0)[_S2], (*kernelContext_0->si_0)[_S2], v_0, i_0))
        {
            goesBefore_0 = true;
        }
        else
        {
            if(orEqual_0)
            {
                goesBefore_0 = !before_0(v_0, i_0, mv_0, mi_0);
            }
            else
            {
                goesBefore_0 = false;
            }
        }
        if(goesBefore_0)
        {
            lo_0 = mid_0 + 1U;
        }
        else
        {
            hi_0 = mid_0;
        }
    }
    return lo_0;
}

void mergeTree_0(uint t_0, uint c_0, uint slots_0, KernelContext_0 thread* kernelContext_1)
{
    uint len_1 = c_0;
    for(;;)
    {
        if(len_1 < slots_0)
        {
        }
        else
        {
            break;
        }
        thread array<float, int(1)> v_1;
        thread array<uint, int(1)> ix_0;
        thread array<uint, int(1)> to_0;
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    to_0[0U] = 4294967295U;
                    v_1[0U] = 0.0;
                    ix_0[0U] = 4294967295U;
                    if(t_0 >= slots_0)
                    {
                        break;
                    }
                    uint _S3 = 2U * len_1;
                    uint _S4 = t_0 / _S3;
                    uint pb_0 = _S4 * 2U * len_1;
                    uint inPair_0 = t_0 % _S3;
                    bool inA_0 = inPair_0 < len_1;
                    uint q_0;
                    if(inA_0)
                    {
                        q_0 = inPair_0;
                    }
                    else
                    {
                        q_0 = inPair_0 - len_1;
                    }
                    v_1[0U] = (*kernelContext_1->sv_0)[t_0];
                    ix_0[0U] = (*kernelContext_1->si_0)[t_0];
                    uint other_0;
                    if(inA_0)
                    {
                        uint _S5 = countBefore_0(pb_0 + len_1, len_1, v_1[0U], ix_0[0U], false, kernelContext_1);
                        other_0 = _S5;
                    }
                    else
                    {
                        uint _S6 = countBefore_0(pb_0, len_1, v_1[0U], ix_0[0U], true, kernelContext_1);
                        other_0 = _S6;
                    }
                    to_0[0U] = pb_0 + q_0 + other_0;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if((to_0[0U]) != 4294967295U)
        {
            (*kernelContext_1->sv_0)[to_0[0U]] = v_1[0U];
            (*kernelContext_1->si_0)[to_0[0U]] = ix_0[0U];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        len_1 = len_1 * 2U;
    }
    return;
}

float jmax_0(float a_0, float b_1)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S7;
    if(a_0 == 0.0)
    {
        _S7 = b_1 == 0.0;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        _S7 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        return b_1;
    }
    float _S8;
    if(a_0 >= b_1)
    {
        _S8 = a_0;
    }
    else
    {
        _S8 = b_1;
    }
    return _S8;
}

float jmin_0(float a_1, float b_2)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S9;
    if(a_1 == 0.0)
    {
        _S9 = b_2 == 0.0;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        _S9 = (as_type<uint>((b_2))) == 2147483648U;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        return b_2;
    }
    float _S10;
    if(a_1 <= b_2)
    {
        _S10 = a_1;
    }
    else
    {
        _S10 = b_2;
    }
    return _S10;
}

float reproducibleExp_0(float x_1)
{
    float c_1 = jmin_0(jmax_0(x_1, -104.0), 89.0);
    float kf_0 = c_1 * 1.4426950216293335 + 1.2582912e+07 - 1.2582912e+07;
    float r_0 = fma(kf_0, 0.00021219444170129, fma(kf_0, -0.693359375, c_1));
    int k_0 = int(kf_0);
    int k1_0 = k_0 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_0 - k1_0 + int(127)) << 23U))));
}

float drawWeight_0(float x_2)
{
    float _S11;
    if(x_2 >= -70.0)
    {
        _S11 = reproducibleExp_0(x_2);
    }
    else
    {
        _S11 = 0.0;
    }
    return _S11;
}

uint fmix_0(uint h_0)
{
    uint _S12 = (h_0 ^ (h_0 >> 16U)) * 2246822507U;
    uint _S13 = (_S12 ^ (_S12 >> 13U)) * 3266489909U;
    return _S13 ^ (_S13 >> 16U);
}

float logReduced_0(float f_0, int e_0)
{
    float s_1 = f_0 / (2.0 + f_0);
    float z_0 = s_1 * s_1;
    float ef_0 = float(e_0);
    return fma(ef_0, 0.693359375, fma(ef_0, -0.00021219444170129, 2.0 * fma(s_1, z_0 * fma(fma(fma(0.1111111119389534, z_0, 0.1428571492433548), z_0, 0.20000000298023224), z_0, 0.3333333432674408), s_1)));
}

float reproducibleLog_0(float x_3)
{
    bool _S14;
    if(!(x_3 > 0.0))
    {
        _S14 = true;
    }
    else
    {
        _S14 = x_3 == (as_type<float>((2139095040U)));
    }
    float m_0;
    if(_S14)
    {
        if(x_3 == 0.0)
        {
            m_0 = (as_type<float>((4286578688U)));
        }
        else
        {
            if(x_3 == (as_type<float>((2139095040U))))
            {
                m_0 = x_3;
            }
            else
            {
                m_0 = (as_type<float>((2143289344U)));
            }
        }
        return m_0;
    }
    int sub_0;
    if(x_3 < (as_type<float>((8388608U))))
    {
        float _S15 = x_3 * 8.388608e+06;
        sub_0 = int(23);
        m_0 = _S15;
    }
    else
    {
        sub_0 = int(0);
        m_0 = x_3;
    }
    int bits_0 = (as_type<int>((m_0)));
    int e_1 = (bits_0 >> 23U) - int(127) - sub_0;
    float m_1 = (as_type<float>((uint((bits_0 & int(8388607)) | int(1065353216)))));
    int e_2;
    if(m_1 > 1.41421353816986084)
    {
        int e_3 = e_1 + int(1);
        m_0 = m_1 * 0.5;
        e_2 = e_3;
    }
    else
    {
        m_0 = m_1;
        e_2 = e_1;
    }
    return logReduced_0(m_0 - 1.0, e_2);
}

float gumbel_0(uint seedLo_0, uint seedHi_0, uint position_0, uint token_0)
{
    return - reproducibleLog_0(- reproducibleLog_0(float((((fmix_0(seedLo_0 ^ (fmix_0(seedHi_0 ^ (fmix_0((position_0 * 2654435769U) ^ (fmix_0(token_0 + 1663821227U)))))))) >> 9U) << 1U) | 1U) * (as_type<float>((864026624U)))));
}

[[kernel]] void sample_final(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], SampleParams_0 constant* p_1 [[buffer(6)]], uint4 device* info_1 [[buffer(2)]], uint4 device* draws_1 [[buffer(4)]], uint device* tokens_1 [[buffer(3)]], uint2 device* best_1 [[buffer(5)]], float device* sortedV_1 [[buffer(0)]], uint device* sortedI_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_2;
    (&kernelContext_2)->p_0 = p_1;
    (&kernelContext_2)->info_0 = info_1;
    (&kernelContext_2)->draws_0 = draws_1;
    (&kernelContext_2)->tokens_0 = tokens_1;
    (&kernelContext_2)->best_0 = best_1;
    (&kernelContext_2)->sortedV_0 = sortedV_1;
    (&kernelContext_2)->sortedI_0 = sortedI_1;
    threadgroup array<float, int(1024)> sv_1;
    (&kernelContext_2)->sv_0 = &sv_1;
    threadgroup array<uint, int(1024)> si_1;
    (&kernelContext_2)->si_0 = &si_1;
    threadgroup float gMax_1;
    (&kernelContext_2)->gMax_0 = &gMax_1;
    threadgroup uint gIdx_1;
    (&kernelContext_2)->gIdx_0 = &gIdx_1;
    threadgroup float gS0_1;
    (&kernelContext_2)->gS0_0 = &gS0_1;
    threadgroup uint gLast_1;
    (&kernelContext_2)->gLast_0 = &gLast_1;
    uint row_0 = group_0.x;
    uint t_1 = local_0.x;
    uint G_0 = p_1->chunks_0;
    uint n_0 = p_1->vocab_0;
    bool _S16 = t_1 < (p_1->chunks_0);
    uint4 ci_0;
    if(_S16)
    {
        ci_0 = *((&kernelContext_2)->info_0+(row_0 * G_0 + t_1));
    }
    else
    {
        ci_0 = uint4((as_type<uint>((dg_negative_infinity_0()))), 4294967295U, 0U, 0U);
    }
    bool dgValid_0;
    uint G2_0 = pow2Above_0(G_0);
    (*(&kernelContext_2)->sv_0)[t_1] = (as_type<float>((ci_0.x)));
    (*(&kernelContext_2)->si_0)[t_1] = ci_0.y;
    uint w_0 = G2_0 / 2U;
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
        if(t_1 < w_0)
        {
            uint _S17 = t_1 + w_0;
            dgValid_0 = before_0((*(&kernelContext_2)->sv_0)[_S17], (*(&kernelContext_2)->si_0)[_S17], (*(&kernelContext_2)->sv_0)[t_1], (*(&kernelContext_2)->si_0)[t_1]);
        }
        else
        {
            dgValid_0 = false;
        }
        if(dgValid_0)
        {
            uint _S18 = t_1 + w_0;
            (*(&kernelContext_2)->sv_0)[t_1] = (*(&kernelContext_2)->sv_0)[_S18];
            (*(&kernelContext_2)->si_0)[t_1] = (*(&kernelContext_2)->si_0)[_S18];
        }
        w_0 = w_0 / 2U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    bool _S19 = t_1 == 0U;
    if(_S19)
    {
        *(&kernelContext_2)->gMax_0 = (*(&kernelContext_2)->sv_0)[int(0)];
        if(((*(&kernelContext_2)->si_0)[int(0)]) == 4294967295U)
        {
            w_0 = 0U;
        }
        else
        {
            w_0 = (*(&kernelContext_2)->si_0)[int(0)];
        }
        *(&kernelContext_2)->gIdx_0 = w_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float mx_0 = *(&kernelContext_2)->gMax_0;
    uint argmax_0 = *(&kernelContext_2)->gIdx_0;
    uint _S20 = 2U * row_0;
    uint4 d0_0 = *((&kernelContext_2)->draws_0+_S20);
    uint4 device* _S21 = (&kernelContext_2)->draws_0+(_S20 + 1U);
    uint4 d1_0 = *_S21;
    uint _S22 = (*_S21).x;
    if(_S22 == 0U)
    {
        dgValid_0 = true;
    }
    else
    {
        dgValid_0 = mx_0 == (dg_negative_infinity_0());
    }
    if(dgValid_0)
    {
        if(_S19)
        {
            *((&kernelContext_2)->tokens_0+row_0) = argmax_0;
        }
        return;
    }
    if(_S22 == 1U)
    {
        uint2 b_3;
        if(_S16)
        {
            b_3 = *((&kernelContext_2)->best_0+(row_0 * G_0 + t_1));
        }
        else
        {
            b_3 = uint2((as_type<uint>((dg_negative_infinity_0()))), 4294967295U);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        (*(&kernelContext_2)->sv_0)[t_1] = (as_type<float>((b_3.x)));
        (*(&kernelContext_2)->si_0)[t_1] = b_3.y;
        w_0 = G2_0 / 2U;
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
            if(t_1 < w_0)
            {
                uint _S23 = t_1 + w_0;
                dgValid_0 = before_0((*(&kernelContext_2)->sv_0)[_S23], (*(&kernelContext_2)->si_0)[_S23], (*(&kernelContext_2)->sv_0)[t_1], (*(&kernelContext_2)->si_0)[t_1]);
            }
            else
            {
                dgValid_0 = false;
            }
            if(dgValid_0)
            {
                uint _S24 = t_1 + w_0;
                (*(&kernelContext_2)->sv_0)[t_1] = (*(&kernelContext_2)->sv_0)[_S24];
                (*(&kernelContext_2)->si_0)[t_1] = (*(&kernelContext_2)->si_0)[_S24];
            }
            w_0 = w_0 / 2U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S19)
        {
            *((&kernelContext_2)->tokens_0+row_0) = (*(&kernelContext_2)->si_0)[int(0)];
        }
        return;
    }
    uint _S25 = min((&kernelContext_2)->p_0->head_0, n_0);
    uint _S26 = min(_S25, (&kernelContext_2)->p_0->stride_0);
    uint slots_1 = pow2Above_0((&kernelContext_2)->p_0->lists_0) * _S26;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint dgL_0 = t_1 / _S26;
    uint dgQ_0 = t_1 % _S26;
    if(t_1 < slots_1)
    {
        dgValid_0 = dgL_0 < ((&kernelContext_2)->p_0->lists_0);
    }
    else
    {
        dgValid_0 = false;
    }
    uint dgAt_0 = (row_0 * (&kernelContext_2)->p_0->lists_0 + dgL_0) * (&kernelContext_2)->p_0->stride_0 + dgQ_0;
    float cv_0;
    if(dgValid_0)
    {
        cv_0 = *((&kernelContext_2)->sortedV_0+dgAt_0);
    }
    else
    {
        cv_0 = dg_negative_infinity_0();
    }
    (*(&kernelContext_2)->sv_0)[t_1] = cv_0;
    if(dgValid_0)
    {
        w_0 = *((&kernelContext_2)->sortedI_0+dgAt_0);
    }
    else
    {
        w_0 = 4294967295U;
    }
    (*(&kernelContext_2)->si_0)[t_1] = w_0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    mergeTree_0(t_1, _S26, slots_1, &kernelContext_2);
    bool _S27 = t_1 < _S25;
    if(_S27)
    {
        cv_0 = (*(&kernelContext_2)->sv_0)[t_1];
    }
    else
    {
        cv_0 = dg_negative_infinity_0();
    }
    uint cix_0;
    if(_S27)
    {
        cix_0 = (*(&kernelContext_2)->si_0)[t_1];
    }
    else
    {
        cix_0 = 4294967295U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint _S28 = d1_0.y;
    uint kr_0;
    if(_S28 == 0U)
    {
        kr_0 = min(n_0, 1024U);
    }
    else
    {
        kr_0 = min(_S28, n_0);
    }
    float topP_0 = (as_type<float>((d1_0.z)));
    float sj_0 = cv_0 * (as_type<float>((d0_0.w)));
    if(_S19)
    {
        *(&kernelContext_2)->gS0_0 = sj_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_1 < kr_0)
    {
        cv_0 = drawWeight_0(sj_0 - *(&kernelContext_2)->gS0_0);
    }
    else
    {
        cv_0 = 0.0;
    }
    (*(&kernelContext_2)->sv_0)[t_1] = cv_0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float key_0;
    if(_S19)
    {
        uint _S29 = kr_0 - 1U;
        uint cut_0;
        if(topP_0 < 1.0)
        {
            uint j_0 = 0U;
            key_0 = 0.0;
            for(;;)
            {
                if(j_0 < kr_0)
                {
                }
                else
                {
                    break;
                }
                float _S30 = key_0 + (*(&kernelContext_2)->sv_0)[j_0];
                j_0 = j_0 + 1U;
                key_0 = _S30;
            }
            float _S31 = topP_0 * key_0;
            j_0 = 0U;
            float run_0 = 0.0;
            for(;;)
            {
                if(j_0 < kr_0)
                {
                }
                else
                {
                    cut_0 = _S29;
                    break;
                }
                float run_1 = run_0 + (*(&kernelContext_2)->sv_0)[j_0];
                if(run_1 >= _S31)
                {
                    cut_0 = j_0;
                    break;
                }
                j_0 = j_0 + 1U;
                run_0 = run_1;
            }
        }
        else
        {
            cut_0 = _S29;
        }
        *(&kernelContext_2)->gLast_0 = cut_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    bool inside_0 = t_1 <= (*(&kernelContext_2)->gLast_0);
    if(inside_0)
    {
        key_0 = sj_0 + gumbel_0(d0_0.x, d0_0.y, d0_0.z, cix_0);
    }
    else
    {
        key_0 = dg_negative_infinity_0();
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    (*(&kernelContext_2)->sv_0)[t_1] = key_0;
    if(inside_0)
    {
        w_0 = cix_0;
    }
    else
    {
        w_0 = 4294967295U;
    }
    (*(&kernelContext_2)->si_0)[t_1] = w_0;
    w_0 = 512U;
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
        if(t_1 < w_0)
        {
            uint _S32 = t_1 + w_0;
            dgValid_0 = before_0((*(&kernelContext_2)->sv_0)[_S32], (*(&kernelContext_2)->si_0)[_S32], (*(&kernelContext_2)->sv_0)[t_1], (*(&kernelContext_2)->si_0)[t_1]);
        }
        else
        {
            dgValid_0 = false;
        }
        if(dgValid_0)
        {
            uint _S33 = t_1 + w_0;
            (*(&kernelContext_2)->sv_0)[t_1] = (*(&kernelContext_2)->sv_0)[_S33];
            (*(&kernelContext_2)->si_0)[t_1] = (*(&kernelContext_2)->si_0)[_S33];
        }
        w_0 = w_0 / 2U;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(_S19)
    {
        *((&kernelContext_2)->tokens_0+row_0) = (*(&kernelContext_2)->si_0)[int(0)];
    }
    return;
}

