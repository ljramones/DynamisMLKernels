#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_VPS_0 [[function_constant(0)]];
constant uint VPS_0 = is_function_constant_defined(fc_VPS_0) ? fc_VPS_0 : 1U;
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
    uint partShift_0;
};

uint decode2Keys_0(const Decode2Params_0 constant* p_0, uint row_0)
{
    return p_0->keys_0 - p_0->queries_0 + 1U + row_0;
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_1;
    uint device* table_0;
    uint4 device* k_0;
    uint4 device* v_0;
    uint device* q_0;
    float device* partials_0;
    array<uint, int(2080)> threadgroup* ks_0;
    array<uint, int(2080)> threadgroup* vs_0;
};

uint kvWord4_0(uint kvHead_0, uint key_0, uint c4_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S1 = key_0 / kernelContext_0->p_1->pageSize_0;
    uint _S2 = (*(kernelContext_0->table_0+_S1) * kernelContext_0->p_1->kvHeads_0 + kvHead_0) * kernelContext_0->p_1->pageSize_0;
    uint _S3 = key_0 % kernelContext_0->p_1->pageSize_0;
    return (_S2 + _S3) * 16U + c4_0;
}

uint decode2WindowStart_0(const Decode2Params_0 constant* p_2, uint n_0)
{
    uint _S4 = p_2->window_0;
    bool _S5;
    if((p_2->window_0) == 0U)
    {
        _S5 = true;
    }
    else
    {
        _S5 = n_0 <= _S4;
    }
    uint _S6;
    if(_S5)
    {
        _S6 = 0U;
    }
    else
    {
        _S6 = n_0 - _S4;
    }
    return _S6;
}

float attnLo_0(uint w_0)
{
    return (as_type<half>((ushort)((w_0 & 65535U))));
}

float attnHi_0(uint w_1)
{
    return (as_type<half>((ushort)((w_1 >> 16U))));
}

float combineLanes_0(float a0_0, float a1_0, float a2_0, float a3_0, float a4_0, float a5_0, float a6_0, float a7_0)
{
    return a0_0 + a4_0 + (a2_0 + a6_0) + (a1_0 + a5_0 + (a3_0 + a7_0));
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S7;
    if(a_0 == 0.0)
    {
        _S7 = b_0 == 0.0;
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
        return b_0;
    }
    float _S8;
    if(a_0 >= b_0)
    {
        _S8 = a_0;
    }
    else
    {
        _S8 = b_0;
    }
    return _S8;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S9;
    if(a_1 == 0.0)
    {
        _S9 = b_1 == 0.0;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        _S9 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        return b_1;
    }
    float _S10;
    if(a_1 <= b_1)
    {
        _S10 = a_1;
    }
    else
    {
        _S10 = b_1;
    }
    return _S10;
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
    float _S11;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S11 = reproducibleExp_0(x_1);
    }
    else
    {
        _S11 = exp(x_1);
    }
    return _S11;
}

uint decode2AccBase_0(const Decode2Params_0 constant* p_3)
{
    return 2U * p_3->queries_0 * p_3->heads_0 * p_3->partStride_0;
}

uint decode2Partial_0(const Decode2Params_0 constant* p_4, uint row_1, uint head_0, uint part_0)
{
    return (row_1 * p_4->heads_0 + head_0) * p_4->partStride_0 + part_0;
}

[[kernel]] void attn_decode2s_128_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* table_1 [[buffer(4)]], uint4 device* k_2 [[buffer(1)]], uint4 device* v_1 [[buffer(2)]], uint device* q_1 [[buffer(0)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_1 = p_5;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<uint, int(2080)> ks_1;
    (&kernelContext_1)->ks_0 = &ks_1;
    threadgroup array<uint, int(2080)> vs_1;
    (&kernelContext_1)->vs_0 = &vs_1;
    uint t_0 = local_0.x;
    uint _S12 = t_0 % 32U;
    uint _S13 = t_0 / 32U * VPS_0;
    uint vi_0 = _S13 + 3U;
    uint vi_1 = _S13 + 2U;
    uint vi_2 = _S13 + 1U;
    uint part_1 = group_0.x;
    uint _S14 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S15 = vi_0 % hpk_0;
    uint _S16 = vi_0 / hpk_0;
    uint _S17 = vi_1 % hpk_0;
    uint _S18 = vi_1 / hpk_0;
    uint _S19 = vi_2 % hpk_0;
    uint _S20 = vi_2 / hpk_0;
    uint _S21 = _S13 % hpk_0;
    uint _S22 = _S13 / hpk_0;
    uint _S23 = (&kernelContext_1)->p_1->rowCount_0 * hpk_0;
    bool _S24 = vi_0 >= _S23;
    bool _S25 = vi_1 >= _S23;
    bool _S26 = vi_2 >= _S23;
    bool _S27 = _S13 >= _S23;
    uint start_0 = part_1 * (&kernelContext_1)->p_1->partSize_0;
    uint _S28 = decode2Keys_0((&kernelContext_1)->p_1, (&kernelContext_1)->p_1->rowFirst_0 + (&kernelContext_1)->p_1->rowCount_0 - 1U);
    if(start_0 >= _S28)
    {
        return;
    }
    uint _S29 = min(start_0 + (&kernelContext_1)->p_1->partSize_0, _S28);
    float _S30 = (as_type<float>((4286578688U)));
    thread array<float, int(4)> m_0;
    thread array<float, int(4)> l_0;
    thread array<array<float, int(4)>, int(4)> acc_0;
    m_0[0U] = _S30;
    l_0[0U] = 0.0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    acc_0[0U][2U] = 0.0;
    acc_0[0U][3U] = 0.0;
    m_0[1U] = _S30;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    acc_0[1U][2U] = 0.0;
    acc_0[1U][3U] = 0.0;
    m_0[2U] = _S30;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    acc_0[2U][2U] = 0.0;
    acc_0[2U][3U] = 0.0;
    m_0[3U] = _S30;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    acc_0[3U][2U] = 0.0;
    acc_0[3U][3U] = 0.0;
    thread array<uint4, int(1)> pk_0;
    thread array<uint4, int(1)> pv_0;
    if(t_0 < (min(32U, _S29 - start_0) * 16U))
    {
        uint _S31 = t_0 % 16U;
        uint _S32 = kvWord4_0(_S14, start_0 + t_0 / 16U, _S31, &kernelContext_1);
        pk_0[0U] = *((&kernelContext_1)->k_0+_S32);
        uint _S33 = kvWord4_0(_S14, start_0 + t_0 / 16U, _S31, &kernelContext_1);
        pv_0[0U] = *((&kernelContext_1)->v_0+_S33);
    }
    bool _S34;
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S29)
        {
        }
        else
        {
            break;
        }
        uint _S35 = _S29 - b_2;
        uint _S36 = min(32U, _S35);
        if(t_0 < (_S36 * 16U))
        {
            uint base_0 = t_0 / 16U * 65U + 4U * (t_0 % 16U);
            (*(&kernelContext_1)->ks_0)[base_0] = pk_0[0U].x;
            uint _S37 = base_0 + 1U;
            (*(&kernelContext_1)->ks_0)[_S37] = pk_0[0U].y;
            uint _S38 = base_0 + 2U;
            (*(&kernelContext_1)->ks_0)[_S38] = pk_0[0U].z;
            uint _S39 = base_0 + 3U;
            (*(&kernelContext_1)->ks_0)[_S39] = pk_0[0U].w;
            (*(&kernelContext_1)->vs_0)[base_0] = pv_0[0U].x;
            (*(&kernelContext_1)->vs_0)[_S37] = pv_0[0U].y;
            (*(&kernelContext_1)->vs_0)[_S38] = pv_0[0U].z;
            (*(&kernelContext_1)->vs_0)[_S39] = pv_0[0U].w;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint _S40 = b_2 + 32U;
        if(_S40 < _S29)
        {
            if(t_0 < (min(32U, _S35 - 32U) * 16U))
            {
                uint _S41 = t_0 % 16U;
                uint _S42 = kvWord4_0(_S14, _S40 + t_0 / 16U, _S41, &kernelContext_1);
                pk_0[0U] = *((&kernelContext_1)->k_0+_S42);
                uint _S43 = kvWord4_0(_S14, _S40 + t_0 / 16U, _S41, &kernelContext_1);
                pv_0[0U] = *((&kernelContext_1)->v_0+_S43);
            }
        }
        for(;;)
        {
            float ll_0;
            float _S44;
            float a_2;
            float s_0;
            bool valid_0;
            uint j_0;
            for(;;)
            {
                for(;;)
                {
                    if(0U >= VPS_0)
                    {
                        _S34 = true;
                    }
                    else
                    {
                        _S34 = _S27;
                    }
                    if(_S34)
                    {
                        break;
                    }
                    uint row_2 = (&kernelContext_1)->p_1->rowFirst_0 + _S22;
                    uint head_1 = _S14 * hpk_0 + _S21;
                    uint _S45 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
                    uint _S46 = decode2WindowStart_0((&kernelContext_1)->p_1, _S45);
                    uint _S47 = max(b_2, _S46);
                    uint _S48 = min(_S40, min(_S29, _S45));
                    if(_S47 >= _S48)
                    {
                        break;
                    }
                    uint lo_0 = _S47 - b_2;
                    uint hi_0 = _S48 - b_2;
                    if(_S12 >= lo_0)
                    {
                        valid_0 = _S12 < hi_0;
                    }
                    else
                    {
                        valid_0 = false;
                    }
                    if(valid_0)
                    {
                        thread array<float, int(8)> ln_0;
                        ln_0[0U] = 0.0;
                        ln_0[1U] = 0.0;
                        ln_0[2U] = 0.0;
                        ln_0[3U] = 0.0;
                        ln_0[4U] = 0.0;
                        ln_0[5U] = 0.0;
                        ln_0[6U] = 0.0;
                        ln_0[7U] = 0.0;
                        uint _S49 = (head_1 * (&kernelContext_1)->p_1->queries_0 + row_2) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S50 = _S49 + j_0;
                            uint _S51 = _S50 + 3U;
                            uint _S52 = _S50 + 2U;
                            uint _S53 = _S50 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S54 = (&kernelContext_1)->q_0+_S50;
                            uint _S55 = _S12 * 65U + j_0;
                            uint kw_0 = (*(&kernelContext_1)->ks_0)[_S55];
                            ln_0[0U] = fma(attnLo_0(*_S54), attnLo_0((*(&kernelContext_1)->ks_0)[_S55]), ln_0[0U]);
                            ln_0[1U] = fma(attnHi_0(*_S54), attnHi_0(kw_0), ln_0[1U]);
                            uint device* _S56 = (&kernelContext_1)->q_0+_S53;
                            uint kw_1 = (*(&kernelContext_1)->ks_0)[_S55 + 1U];
                            ln_0[2U] = fma(attnLo_0(*_S56), attnLo_0((*(&kernelContext_1)->ks_0)[_S55 + 1U]), ln_0[2U]);
                            ln_0[3U] = fma(attnHi_0(*_S56), attnHi_0(kw_1), ln_0[3U]);
                            uint device* _S57 = (&kernelContext_1)->q_0+_S52;
                            uint kw_2 = (*(&kernelContext_1)->ks_0)[_S55 + 2U];
                            ln_0[4U] = fma(attnLo_0(*_S57), attnLo_0((*(&kernelContext_1)->ks_0)[_S55 + 2U]), ln_0[4U]);
                            ln_0[5U] = fma(attnHi_0(*_S57), attnHi_0(kw_2), ln_0[5U]);
                            uint device* _S58 = (&kernelContext_1)->q_0+_S51;
                            uint kw_3 = (*(&kernelContext_1)->ks_0)[_S55 + 3U];
                            ln_0[6U] = fma(attnLo_0(*_S58), attnLo_0((*(&kernelContext_1)->ks_0)[_S55 + 3U]), ln_0[6U]);
                            ln_0[7U] = fma(attnHi_0(*_S58), attnHi_0(kw_3), ln_0[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_0[int(0)], ln_0[int(1)], ln_0[int(2)], ln_0[int(3)], ln_0[int(4)], ln_0[int(5)], ln_0[int(6)], ln_0[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S59 = simd_max(s_0);
                    float _S60 = max(m_0[0U], _S59);
                    if((m_0[0U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[0U] - _S60);
                    }
                    if(valid_0)
                    {
                        _S44 = attentionExp_0(s_0 - _S60);
                    }
                    else
                    {
                        _S44 = 0.0;
                    }
                    float _S61 = l_0[0U] * a_2;
                    thread array<float, int(4)> av_0;
                    av_0[0U] = acc_0[0U][0U] * a_2;
                    av_0[1U] = acc_0[0U][1U] * a_2;
                    av_0[2U] = acc_0[0U][2U] * a_2;
                    av_0[3U] = acc_0[0U][3U] * a_2;
                    j_0 = lo_0;
                    ll_0 = _S61;
                    for(;;)
                    {
                        if(j_0 < hi_0)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((_S44), ushort((int(j_0)))));
                        float _S62 = ll_0 + pj_0;
                        uint _S63 = j_0 * 65U + _S12;
                        uint w_2 = (*(&kernelContext_1)->vs_0)[_S63];
                        av_0[0U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S63]), av_0[0U]);
                        av_0[1U] = fma(pj_0, attnHi_0(w_2), av_0[1U]);
                        uint w_3 = (*(&kernelContext_1)->vs_0)[_S63 + 32U];
                        av_0[2U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S63 + 32U]), av_0[2U]);
                        av_0[3U] = fma(pj_0, attnHi_0(w_3), av_0[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S62;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S60;
                    acc_0[0U][0U] = av_0[0U];
                    acc_0[0U][1U] = av_0[1U];
                    acc_0[0U][2U] = av_0[2U];
                    acc_0[0U][3U] = av_0[3U];
                    break;
                }
                break;
            }
            bool valid_1;
            for(;;)
            {
                for(;;)
                {
                    if(1U >= VPS_0)
                    {
                        valid_0 = true;
                    }
                    else
                    {
                        valid_0 = _S26;
                    }
                    if(valid_0)
                    {
                        break;
                    }
                    uint row_3 = (&kernelContext_1)->p_1->rowFirst_0 + _S20;
                    uint head_2 = _S14 * hpk_0 + _S19;
                    uint _S64 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                    uint _S65 = decode2WindowStart_0((&kernelContext_1)->p_1, _S64);
                    uint _S66 = max(b_2, _S65);
                    uint _S67 = min(_S40, min(_S29, _S64));
                    if(_S66 >= _S67)
                    {
                        break;
                    }
                    uint lo_1 = _S66 - b_2;
                    uint hi_1 = _S67 - b_2;
                    if(_S12 >= lo_1)
                    {
                        valid_1 = _S12 < hi_1;
                    }
                    else
                    {
                        valid_1 = false;
                    }
                    if(valid_1)
                    {
                        thread array<float, int(8)> ln_1;
                        ln_1[0U] = 0.0;
                        ln_1[1U] = 0.0;
                        ln_1[2U] = 0.0;
                        ln_1[3U] = 0.0;
                        ln_1[4U] = 0.0;
                        ln_1[5U] = 0.0;
                        ln_1[6U] = 0.0;
                        ln_1[7U] = 0.0;
                        uint _S68 = (head_2 * (&kernelContext_1)->p_1->queries_0 + row_3) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S69 = _S68 + j_0;
                            uint _S70 = _S69 + 3U;
                            uint _S71 = _S69 + 2U;
                            uint _S72 = _S69 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S73 = (&kernelContext_1)->q_0+_S69;
                            uint _S74 = _S12 * 65U + j_0;
                            uint kw_4 = (*(&kernelContext_1)->ks_0)[_S74];
                            ln_1[0U] = fma(attnLo_0(*_S73), attnLo_0((*(&kernelContext_1)->ks_0)[_S74]), ln_1[0U]);
                            ln_1[1U] = fma(attnHi_0(*_S73), attnHi_0(kw_4), ln_1[1U]);
                            uint device* _S75 = (&kernelContext_1)->q_0+_S72;
                            uint kw_5 = (*(&kernelContext_1)->ks_0)[_S74 + 1U];
                            ln_1[2U] = fma(attnLo_0(*_S75), attnLo_0((*(&kernelContext_1)->ks_0)[_S74 + 1U]), ln_1[2U]);
                            ln_1[3U] = fma(attnHi_0(*_S75), attnHi_0(kw_5), ln_1[3U]);
                            uint device* _S76 = (&kernelContext_1)->q_0+_S71;
                            uint kw_6 = (*(&kernelContext_1)->ks_0)[_S74 + 2U];
                            ln_1[4U] = fma(attnLo_0(*_S76), attnLo_0((*(&kernelContext_1)->ks_0)[_S74 + 2U]), ln_1[4U]);
                            ln_1[5U] = fma(attnHi_0(*_S76), attnHi_0(kw_6), ln_1[5U]);
                            uint device* _S77 = (&kernelContext_1)->q_0+_S70;
                            uint kw_7 = (*(&kernelContext_1)->ks_0)[_S74 + 3U];
                            ln_1[6U] = fma(attnLo_0(*_S77), attnLo_0((*(&kernelContext_1)->ks_0)[_S74 + 3U]), ln_1[6U]);
                            ln_1[7U] = fma(attnHi_0(*_S77), attnHi_0(kw_7), ln_1[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_1[int(0)], ln_1[int(1)], ln_1[int(2)], ln_1[int(3)], ln_1[int(4)], ln_1[int(5)], ln_1[int(6)], ln_1[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S78 = simd_max(s_0);
                    float _S79 = max(m_0[1U], _S78);
                    if((m_0[1U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[1U] - _S79);
                    }
                    if(valid_1)
                    {
                        _S44 = attentionExp_0(s_0 - _S79);
                    }
                    else
                    {
                        _S44 = 0.0;
                    }
                    float _S80 = l_0[1U] * a_2;
                    thread array<float, int(4)> av_1;
                    av_1[0U] = acc_0[1U][0U] * a_2;
                    av_1[1U] = acc_0[1U][1U] * a_2;
                    av_1[2U] = acc_0[1U][2U] * a_2;
                    av_1[3U] = acc_0[1U][3U] * a_2;
                    j_0 = lo_1;
                    ll_0 = _S80;
                    for(;;)
                    {
                        if(j_0 < hi_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((_S44), ushort((int(j_0)))));
                        float _S81 = ll_0 + pj_1;
                        uint _S82 = j_0 * 65U + _S12;
                        uint w_4 = (*(&kernelContext_1)->vs_0)[_S82];
                        av_1[0U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S82]), av_1[0U]);
                        av_1[1U] = fma(pj_1, attnHi_0(w_4), av_1[1U]);
                        uint w_5 = (*(&kernelContext_1)->vs_0)[_S82 + 32U];
                        av_1[2U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S82 + 32U]), av_1[2U]);
                        av_1[3U] = fma(pj_1, attnHi_0(w_5), av_1[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S81;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S79;
                    acc_0[1U][0U] = av_1[0U];
                    acc_0[1U][1U] = av_1[1U];
                    acc_0[1U][2U] = av_1[2U];
                    acc_0[1U][3U] = av_1[3U];
                    break;
                }
                break;
            }
            bool valid_2;
            for(;;)
            {
                for(;;)
                {
                    if(2U >= VPS_0)
                    {
                        valid_1 = true;
                    }
                    else
                    {
                        valid_1 = _S25;
                    }
                    if(valid_1)
                    {
                        break;
                    }
                    uint row_4 = (&kernelContext_1)->p_1->rowFirst_0 + _S18;
                    uint head_3 = _S14 * hpk_0 + _S17;
                    uint _S83 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                    uint _S84 = decode2WindowStart_0((&kernelContext_1)->p_1, _S83);
                    uint _S85 = max(b_2, _S84);
                    uint _S86 = min(_S40, min(_S29, _S83));
                    if(_S85 >= _S86)
                    {
                        break;
                    }
                    uint lo_2 = _S85 - b_2;
                    uint hi_2 = _S86 - b_2;
                    if(_S12 >= lo_2)
                    {
                        valid_2 = _S12 < hi_2;
                    }
                    else
                    {
                        valid_2 = false;
                    }
                    if(valid_2)
                    {
                        thread array<float, int(8)> ln_2;
                        ln_2[0U] = 0.0;
                        ln_2[1U] = 0.0;
                        ln_2[2U] = 0.0;
                        ln_2[3U] = 0.0;
                        ln_2[4U] = 0.0;
                        ln_2[5U] = 0.0;
                        ln_2[6U] = 0.0;
                        ln_2[7U] = 0.0;
                        uint _S87 = (head_3 * (&kernelContext_1)->p_1->queries_0 + row_4) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S88 = _S87 + j_0;
                            uint _S89 = _S88 + 3U;
                            uint _S90 = _S88 + 2U;
                            uint _S91 = _S88 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S92 = (&kernelContext_1)->q_0+_S88;
                            uint _S93 = _S12 * 65U + j_0;
                            uint kw_8 = (*(&kernelContext_1)->ks_0)[_S93];
                            ln_2[0U] = fma(attnLo_0(*_S92), attnLo_0((*(&kernelContext_1)->ks_0)[_S93]), ln_2[0U]);
                            ln_2[1U] = fma(attnHi_0(*_S92), attnHi_0(kw_8), ln_2[1U]);
                            uint device* _S94 = (&kernelContext_1)->q_0+_S91;
                            uint kw_9 = (*(&kernelContext_1)->ks_0)[_S93 + 1U];
                            ln_2[2U] = fma(attnLo_0(*_S94), attnLo_0((*(&kernelContext_1)->ks_0)[_S93 + 1U]), ln_2[2U]);
                            ln_2[3U] = fma(attnHi_0(*_S94), attnHi_0(kw_9), ln_2[3U]);
                            uint device* _S95 = (&kernelContext_1)->q_0+_S90;
                            uint kw_10 = (*(&kernelContext_1)->ks_0)[_S93 + 2U];
                            ln_2[4U] = fma(attnLo_0(*_S95), attnLo_0((*(&kernelContext_1)->ks_0)[_S93 + 2U]), ln_2[4U]);
                            ln_2[5U] = fma(attnHi_0(*_S95), attnHi_0(kw_10), ln_2[5U]);
                            uint device* _S96 = (&kernelContext_1)->q_0+_S89;
                            uint kw_11 = (*(&kernelContext_1)->ks_0)[_S93 + 3U];
                            ln_2[6U] = fma(attnLo_0(*_S96), attnLo_0((*(&kernelContext_1)->ks_0)[_S93 + 3U]), ln_2[6U]);
                            ln_2[7U] = fma(attnHi_0(*_S96), attnHi_0(kw_11), ln_2[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_2[int(0)], ln_2[int(1)], ln_2[int(2)], ln_2[int(3)], ln_2[int(4)], ln_2[int(5)], ln_2[int(6)], ln_2[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S97 = simd_max(s_0);
                    float _S98 = max(m_0[2U], _S97);
                    if((m_0[2U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[2U] - _S98);
                    }
                    if(valid_2)
                    {
                        _S44 = attentionExp_0(s_0 - _S98);
                    }
                    else
                    {
                        _S44 = 0.0;
                    }
                    float _S99 = l_0[2U] * a_2;
                    thread array<float, int(4)> av_2;
                    av_2[0U] = acc_0[2U][0U] * a_2;
                    av_2[1U] = acc_0[2U][1U] * a_2;
                    av_2[2U] = acc_0[2U][2U] * a_2;
                    av_2[3U] = acc_0[2U][3U] * a_2;
                    j_0 = lo_2;
                    ll_0 = _S99;
                    for(;;)
                    {
                        if(j_0 < hi_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (simd_shuffle((_S44), ushort((int(j_0)))));
                        float _S100 = ll_0 + pj_2;
                        uint _S101 = j_0 * 65U + _S12;
                        uint w_6 = (*(&kernelContext_1)->vs_0)[_S101];
                        av_2[0U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S101]), av_2[0U]);
                        av_2[1U] = fma(pj_2, attnHi_0(w_6), av_2[1U]);
                        uint w_7 = (*(&kernelContext_1)->vs_0)[_S101 + 32U];
                        av_2[2U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S101 + 32U]), av_2[2U]);
                        av_2[3U] = fma(pj_2, attnHi_0(w_7), av_2[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S100;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S98;
                    acc_0[2U][0U] = av_2[0U];
                    acc_0[2U][1U] = av_2[1U];
                    acc_0[2U][2U] = av_2[2U];
                    acc_0[2U][3U] = av_2[3U];
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    if(3U >= VPS_0)
                    {
                        valid_2 = true;
                    }
                    else
                    {
                        valid_2 = _S24;
                    }
                    if(valid_2)
                    {
                        break;
                    }
                    uint row_5 = (&kernelContext_1)->p_1->rowFirst_0 + _S16;
                    uint head_4 = _S14 * hpk_0 + _S15;
                    uint _S102 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                    uint _S103 = decode2WindowStart_0((&kernelContext_1)->p_1, _S102);
                    uint _S104 = max(b_2, _S103);
                    uint _S105 = min(_S40, min(_S29, _S102));
                    if(_S104 >= _S105)
                    {
                        break;
                    }
                    uint lo_3 = _S104 - b_2;
                    uint hi_3 = _S105 - b_2;
                    bool valid_3;
                    if(_S12 >= lo_3)
                    {
                        valid_3 = _S12 < hi_3;
                    }
                    else
                    {
                        valid_3 = false;
                    }
                    if(valid_3)
                    {
                        thread array<float, int(8)> ln_3;
                        ln_3[0U] = 0.0;
                        ln_3[1U] = 0.0;
                        ln_3[2U] = 0.0;
                        ln_3[3U] = 0.0;
                        ln_3[4U] = 0.0;
                        ln_3[5U] = 0.0;
                        ln_3[6U] = 0.0;
                        ln_3[7U] = 0.0;
                        uint _S106 = (head_4 * (&kernelContext_1)->p_1->queries_0 + row_5) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S107 = _S106 + j_0;
                            uint _S108 = _S107 + 3U;
                            uint _S109 = _S107 + 2U;
                            uint _S110 = _S107 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S111 = (&kernelContext_1)->q_0+_S107;
                            uint _S112 = _S12 * 65U + j_0;
                            uint kw_12 = (*(&kernelContext_1)->ks_0)[_S112];
                            ln_3[0U] = fma(attnLo_0(*_S111), attnLo_0((*(&kernelContext_1)->ks_0)[_S112]), ln_3[0U]);
                            ln_3[1U] = fma(attnHi_0(*_S111), attnHi_0(kw_12), ln_3[1U]);
                            uint device* _S113 = (&kernelContext_1)->q_0+_S110;
                            uint kw_13 = (*(&kernelContext_1)->ks_0)[_S112 + 1U];
                            ln_3[2U] = fma(attnLo_0(*_S113), attnLo_0((*(&kernelContext_1)->ks_0)[_S112 + 1U]), ln_3[2U]);
                            ln_3[3U] = fma(attnHi_0(*_S113), attnHi_0(kw_13), ln_3[3U]);
                            uint device* _S114 = (&kernelContext_1)->q_0+_S109;
                            uint kw_14 = (*(&kernelContext_1)->ks_0)[_S112 + 2U];
                            ln_3[4U] = fma(attnLo_0(*_S114), attnLo_0((*(&kernelContext_1)->ks_0)[_S112 + 2U]), ln_3[4U]);
                            ln_3[5U] = fma(attnHi_0(*_S114), attnHi_0(kw_14), ln_3[5U]);
                            uint device* _S115 = (&kernelContext_1)->q_0+_S108;
                            uint kw_15 = (*(&kernelContext_1)->ks_0)[_S112 + 3U];
                            ln_3[6U] = fma(attnLo_0(*_S115), attnLo_0((*(&kernelContext_1)->ks_0)[_S112 + 3U]), ln_3[6U]);
                            ln_3[7U] = fma(attnHi_0(*_S115), attnHi_0(kw_15), ln_3[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_3[int(0)], ln_3[int(1)], ln_3[int(2)], ln_3[int(3)], ln_3[int(4)], ln_3[int(5)], ln_3[int(6)], ln_3[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S116 = simd_max(s_0);
                    float _S117 = max(m_0[3U], _S116);
                    if((m_0[3U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[3U] - _S117);
                    }
                    if(valid_3)
                    {
                        _S44 = attentionExp_0(s_0 - _S117);
                    }
                    else
                    {
                        _S44 = 0.0;
                    }
                    float _S118 = l_0[3U] * a_2;
                    thread array<float, int(4)> av_3;
                    av_3[0U] = acc_0[3U][0U] * a_2;
                    av_3[1U] = acc_0[3U][1U] * a_2;
                    av_3[2U] = acc_0[3U][2U] * a_2;
                    av_3[3U] = acc_0[3U][3U] * a_2;
                    j_0 = lo_3;
                    ll_0 = _S118;
                    for(;;)
                    {
                        if(j_0 < hi_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((_S44), ushort((int(j_0)))));
                        float _S119 = ll_0 + pj_3;
                        uint _S120 = j_0 * 65U + _S12;
                        uint w_8 = (*(&kernelContext_1)->vs_0)[_S120];
                        av_3[0U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S120]), av_3[0U]);
                        av_3[1U] = fma(pj_3, attnHi_0(w_8), av_3[1U]);
                        uint w_9 = (*(&kernelContext_1)->vs_0)[_S120 + 32U];
                        av_3[2U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S120 + 32U]), av_3[2U]);
                        av_3[3U] = fma(pj_3, attnHi_0(w_9), av_3[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S119;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S117;
                    acc_0[3U][0U] = av_3[0U];
                    acc_0[3U][1U] = av_3[1U];
                    acc_0[3U][2U] = av_3[2U];
                    acc_0[3U][3U] = av_3[3U];
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = _S40;
    }
    uint _S121 = decode2AccBase_0((&kernelContext_1)->p_1);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(0U >= VPS_0)
                {
                    _S34 = true;
                }
                else
                {
                    _S34 = _S27;
                }
                if(_S34)
                {
                    break;
                }
                uint row_6 = (&kernelContext_1)->p_1->rowFirst_0 + _S22;
                uint head_5 = _S14 * hpk_0 + _S21;
                uint _S122 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 >= _S122)
                {
                    break;
                }
                uint _S123 = decode2Partial_0((&kernelContext_1)->p_1, row_6, head_5, part_1);
                if(_S12 == 0U)
                {
                    uint _S124 = 2U * _S123;
                    *((&kernelContext_1)->partials_0+_S124) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S124 + 1U)) = l_0[0U];
                }
                uint _S125 = _S121 + _S123 * 128U;
                uint _S126 = _S125 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S126) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S126 + 1U)) = acc_0[0U][1U];
                uint _S127 = _S125 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S127) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S127 + 1U)) = acc_0[0U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(1U >= VPS_0)
                {
                    _S34 = true;
                }
                else
                {
                    _S34 = _S26;
                }
                if(_S34)
                {
                    break;
                }
                uint row_7 = (&kernelContext_1)->p_1->rowFirst_0 + _S20;
                uint head_6 = _S14 * hpk_0 + _S19;
                uint _S128 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 >= _S128)
                {
                    break;
                }
                uint _S129 = decode2Partial_0((&kernelContext_1)->p_1, row_7, head_6, part_1);
                if(_S12 == 0U)
                {
                    uint _S130 = 2U * _S129;
                    *((&kernelContext_1)->partials_0+_S130) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S130 + 1U)) = l_0[1U];
                }
                uint _S131 = _S121 + _S129 * 128U;
                uint _S132 = _S131 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S132) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S132 + 1U)) = acc_0[1U][1U];
                uint _S133 = _S131 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S133) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S133 + 1U)) = acc_0[1U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(2U >= VPS_0)
                {
                    _S34 = true;
                }
                else
                {
                    _S34 = _S25;
                }
                if(_S34)
                {
                    break;
                }
                uint row_8 = (&kernelContext_1)->p_1->rowFirst_0 + _S18;
                uint head_7 = _S14 * hpk_0 + _S17;
                uint _S134 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 >= _S134)
                {
                    break;
                }
                uint _S135 = decode2Partial_0((&kernelContext_1)->p_1, row_8, head_7, part_1);
                if(_S12 == 0U)
                {
                    uint _S136 = 2U * _S135;
                    *((&kernelContext_1)->partials_0+_S136) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S136 + 1U)) = l_0[2U];
                }
                uint _S137 = _S121 + _S135 * 128U;
                uint _S138 = _S137 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S138) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S138 + 1U)) = acc_0[2U][1U];
                uint _S139 = _S137 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S139) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S139 + 1U)) = acc_0[2U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(3U >= VPS_0)
                {
                    _S34 = true;
                }
                else
                {
                    _S34 = _S24;
                }
                if(_S34)
                {
                    break;
                }
                uint row_9 = (&kernelContext_1)->p_1->rowFirst_0 + _S16;
                uint head_8 = _S14 * hpk_0 + _S15;
                uint _S140 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 >= _S140)
                {
                    break;
                }
                uint _S141 = decode2Partial_0((&kernelContext_1)->p_1, row_9, head_8, part_1);
                if(_S12 == 0U)
                {
                    uint _S142 = 2U * _S141;
                    *((&kernelContext_1)->partials_0+_S142) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S142 + 1U)) = l_0[3U];
                }
                uint _S143 = _S121 + _S141 * 128U;
                uint _S144 = _S143 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S144) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S144 + 1U)) = acc_0[3U][1U];
                uint _S145 = _S143 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S145) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S145 + 1U)) = acc_0[3U][3U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

