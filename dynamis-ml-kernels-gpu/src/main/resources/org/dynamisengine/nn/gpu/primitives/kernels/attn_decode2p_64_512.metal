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
    uint partShift_0;
};

uint decode2Keys_0(const Decode2Params_0 constant* p_0, uint row_0)
{
    return p_0->keys_0 - p_0->queries_0 + 1U + row_0;
}

uint decode2WindowStart_0(const Decode2Params_0 constant* p_1, uint n_0)
{
    uint _S1 = p_1->window_0;
    bool _S2;
    if((p_1->window_0) == 0U)
    {
        _S2 = true;
    }
    else
    {
        _S2 = n_0 <= _S1;
    }
    uint _S3;
    if(_S2)
    {
        _S3 = 0U;
    }
    else
    {
        _S3 = n_0 - _S1;
    }
    return _S3;
}

float attnLo_0(uint w_0)
{
    return (as_type<half>((ushort)((w_0 & 65535U))));
}

float attnHi_0(uint w_1)
{
    return (as_type<half>((ushort)((w_1 >> 16U))));
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_2;
    uint device* q_0;
    uint device* table_0;
    uint device* k_0;
    uint device* v_0;
    float device* partials_0;
    array<float, int(2048)> threadgroup* ss_0;
    array<uint, int(64)> threadgroup* vact_0;
    array<float, int(64)> threadgroup* va_0;
};

uint kvRow_0(uint kvHead_0, uint key_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S4 = key_0 / kernelContext_0->p_2->pageSize_0;
    uint _S5 = (*(kernelContext_0->table_0+_S4) * kernelContext_0->p_2->kvHeads_0 + kvHead_0) * kernelContext_0->p_2->pageSize_0;
    uint _S6 = key_0 % kernelContext_0->p_2->pageSize_0;
    return (_S5 + _S6) * 32U;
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

[[kernel]] void attn_decode2p_64_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_2 = p_5;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<float, int(2048)> ss_1;
    (&kernelContext_1)->ss_0 = &ss_1;
    threadgroup array<uint, int(64)> vact_1;
    (&kernelContext_1)->vact_0 = &vact_1;
    threadgroup array<float, int(64)> va_1;
    (&kernelContext_1)->va_0 = &va_1;
    uint t_0 = local_0.x;
    uint _S12 = t_0 % 32U;
    uint simd_0 = t_0 / 32U;
    uint part_1 = group_0.x;
    uint _S13 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint vectors_0 = (&kernelContext_1)->p_2->rowCount_0 * hpk_0;
    uint start_0 = part_1 * (&kernelContext_1)->p_2->partSize_0;
    uint _S14 = decode2Keys_0((&kernelContext_1)->p_2, (&kernelContext_1)->p_2->rowFirst_0 + (&kernelContext_1)->p_2->rowCount_0 - 1U);
    if(start_0 >= _S14)
    {
        return;
    }
    uint _S15 = min(start_0 + (&kernelContext_1)->p_2->partSize_0, _S14);
    float _S16 = (as_type<float>((4286578688U)));
    uint subsets_0 = (vectors_0 + 3U) / 4U;
    uint _S17 = 16U / subsets_0;
    uint _S18 = max(1U, _S17);
    uint vg_0 = simd_0 / _S18;
    uint _S19 = simd_0 % _S18;
    uint _S20 = 32U / _S18;
    bool _S21 = vg_0 < subsets_0;
    thread array<array<float, int(2)>, int(4)> qv_0;
    thread array<uint, int(4)> vn_0;
    thread array<uint, int(4)> vw_0;
    bool _S22;
    uint _S23 = vg_0 * 4U;
    uint _S24 = vectors_0 - 1U;
    uint _S25 = min(_S23, _S24);
    uint _S26 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S27 = _S25 / hpk_0;
    uint row_2 = _S26 + _S27;
    uint _S28 = _S13 * hpk_0;
    uint _S29 = _S25 % hpk_0;
    uint _S30 = _S28 + _S29;
    uint _S31 = decode2Keys_0((&kernelContext_1)->p_2, row_2);
    vn_0[0U] = _S31;
    uint _S32 = decode2WindowStart_0((&kernelContext_1)->p_2, _S31);
    vw_0[0U] = _S32;
    uint device* _S33 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 32U + _S12);
    qv_0[0U][0U] = attnLo_0(*_S33);
    qv_0[0U][1U] = attnHi_0(*_S33);
    uint _S34 = _S23 + 1U;
    uint _S35 = min(_S34, _S24);
    uint _S36 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S37 = _S35 / hpk_0;
    uint row_3 = _S36 + _S37;
    uint _S38 = _S35 % hpk_0;
    uint _S39 = _S28 + _S38;
    uint _S40 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S40;
    uint _S41 = decode2WindowStart_0((&kernelContext_1)->p_2, _S40);
    vw_0[1U] = _S41;
    uint device* _S42 = (&kernelContext_1)->q_0+((_S39 * (&kernelContext_1)->p_2->queries_0 + row_3) * 32U + _S12);
    qv_0[1U][0U] = attnLo_0(*_S42);
    qv_0[1U][1U] = attnHi_0(*_S42);
    uint _S43 = _S23 + 2U;
    uint _S44 = min(_S43, _S24);
    uint _S45 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S46 = _S44 / hpk_0;
    uint row_4 = _S45 + _S46;
    uint _S47 = _S44 % hpk_0;
    uint _S48 = _S28 + _S47;
    uint _S49 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S49;
    uint _S50 = decode2WindowStart_0((&kernelContext_1)->p_2, _S49);
    vw_0[2U] = _S50;
    uint device* _S51 = (&kernelContext_1)->q_0+((_S48 * (&kernelContext_1)->p_2->queries_0 + row_4) * 32U + _S12);
    qv_0[2U][0U] = attnLo_0(*_S51);
    qv_0[2U][1U] = attnHi_0(*_S51);
    uint _S52 = _S23 + 3U;
    uint _S53 = min(_S52, _S24);
    uint _S54 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S55 = _S53 / hpk_0;
    uint row_5 = _S54 + _S55;
    uint _S56 = _S53 % hpk_0;
    uint _S57 = _S28 + _S56;
    uint _S58 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S58;
    uint _S59 = decode2WindowStart_0((&kernelContext_1)->p_2, _S58);
    vw_0[3U] = _S59;
    uint device* _S60 = (&kernelContext_1)->q_0+((_S57 * (&kernelContext_1)->p_2->queries_0 + row_5) * 32U + _S12);
    qv_0[3U][0U] = attnLo_0(*_S60);
    qv_0[3U][1U] = attnHi_0(*_S60);
    thread array<array<float, int(2)>, int(4)> acc_0;
    acc_0[0U][int(0)] = 0.0;
    acc_0[0U][int(1)] = 0.0;
    acc_0[1U][int(0)] = 0.0;
    acc_0[1U][int(1)] = 0.0;
    acc_0[2U][int(0)] = 0.0;
    acc_0[2U][int(1)] = 0.0;
    acc_0[3U][int(0)] = 0.0;
    acc_0[3U][int(1)] = 0.0;
    thread array<float, int(4)> m_0;
    m_0[0U] = _S16;
    thread array<float, int(4)> l_0;
    l_0[0U] = 0.0;
    m_0[1U] = _S16;
    l_0[1U] = 0.0;
    m_0[2U] = _S16;
    l_0[2U] = 0.0;
    m_0[3U] = _S16;
    l_0[3U] = 0.0;
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S15)
        {
        }
        else
        {
            break;
        }
        uint _S61 = min(32U, _S15 - b_2);
        uint j_0;
        bool attended_0;
        float a0_0;
        if(_S21)
        {
            j_0 = 0U;
            for(;;)
            {
                if(j_0 < _S20)
                {
                }
                else
                {
                    break;
                }
                uint j_1 = _S19 * _S20 + j_0;
                uint key_1 = b_2 + j_1;
                thread array<float, int(2)> kf_1;
                kf_1[0U] = 0.0;
                kf_1[1U] = 0.0;
                bool _S62 = j_1 < _S61;
                if(_S62)
                {
                    uint _S63 = kvRow_0(_S13, key_1, &kernelContext_1);
                    uint device* _S64 = (&kernelContext_1)->k_0+(_S63 + _S12);
                    kf_1[0U] = attnLo_0(*_S64);
                    kf_1[1U] = attnHi_0(*_S64);
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S23 >= vectors_0)
                            {
                                break;
                            }
                            float a_2 = fma(qv_0[0U][1U], kf_1[1U], fma(qv_0[0U][0U], kf_1[0U], 0.0));
                            float _S65 = (simd_shuffle((a_2), ushort((int(_S12 ^ 16U)))));
                            float a_3 = a_2 + _S65;
                            float _S66 = (simd_shuffle((a_3), ushort((int(_S12 ^ 8U)))));
                            float a_4 = a_3 + _S66;
                            float _S67 = (simd_shuffle((a_4), ushort((int(_S12 ^ 4U)))));
                            float a_5 = a_4 + _S67;
                            float _S68 = (simd_shuffle((a_5), ushort((int(_S12 ^ 2U)))));
                            float a_6 = a_5 + _S68;
                            float _S69 = (simd_shuffle((a_6), ushort((int(_S12 ^ 1U)))));
                            float a_7 = a_6 + _S69;
                            if(_S62)
                            {
                                _S22 = key_1 < vn_0[0U];
                            }
                            else
                            {
                                _S22 = false;
                            }
                            if(_S22)
                            {
                                attended_0 = key_1 >= vw_0[0U];
                            }
                            else
                            {
                                attended_0 = false;
                            }
                            if(_S12 == 0U)
                            {
                                if(attended_0)
                                {
                                    a0_0 = (&kernelContext_1)->p_2->scale_0 * a_7;
                                }
                                else
                                {
                                    a0_0 = _S16;
                                }
                                (*(&kernelContext_1)->ss_0)[_S23 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S34 >= vectors_0)
                            {
                                break;
                            }
                            float a_8 = fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0));
                            float _S70 = (simd_shuffle((a_8), ushort((int(_S12 ^ 16U)))));
                            float a_9 = a_8 + _S70;
                            float _S71 = (simd_shuffle((a_9), ushort((int(_S12 ^ 8U)))));
                            float a_10 = a_9 + _S71;
                            float _S72 = (simd_shuffle((a_10), ushort((int(_S12 ^ 4U)))));
                            float a_11 = a_10 + _S72;
                            float _S73 = (simd_shuffle((a_11), ushort((int(_S12 ^ 2U)))));
                            float a_12 = a_11 + _S73;
                            float _S74 = (simd_shuffle((a_12), ushort((int(_S12 ^ 1U)))));
                            float a_13 = a_12 + _S74;
                            if(_S62)
                            {
                                _S22 = key_1 < vn_0[1U];
                            }
                            else
                            {
                                _S22 = false;
                            }
                            if(_S22)
                            {
                                attended_0 = key_1 >= vw_0[1U];
                            }
                            else
                            {
                                attended_0 = false;
                            }
                            if(_S12 == 0U)
                            {
                                if(attended_0)
                                {
                                    a0_0 = (&kernelContext_1)->p_2->scale_0 * a_13;
                                }
                                else
                                {
                                    a0_0 = _S16;
                                }
                                (*(&kernelContext_1)->ss_0)[_S34 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S43 >= vectors_0)
                            {
                                break;
                            }
                            float a_14 = fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0));
                            float _S75 = (simd_shuffle((a_14), ushort((int(_S12 ^ 16U)))));
                            float a_15 = a_14 + _S75;
                            float _S76 = (simd_shuffle((a_15), ushort((int(_S12 ^ 8U)))));
                            float a_16 = a_15 + _S76;
                            float _S77 = (simd_shuffle((a_16), ushort((int(_S12 ^ 4U)))));
                            float a_17 = a_16 + _S77;
                            float _S78 = (simd_shuffle((a_17), ushort((int(_S12 ^ 2U)))));
                            float a_18 = a_17 + _S78;
                            float _S79 = (simd_shuffle((a_18), ushort((int(_S12 ^ 1U)))));
                            float a_19 = a_18 + _S79;
                            if(_S62)
                            {
                                _S22 = key_1 < vn_0[2U];
                            }
                            else
                            {
                                _S22 = false;
                            }
                            if(_S22)
                            {
                                attended_0 = key_1 >= vw_0[2U];
                            }
                            else
                            {
                                attended_0 = false;
                            }
                            if(_S12 == 0U)
                            {
                                if(attended_0)
                                {
                                    a0_0 = (&kernelContext_1)->p_2->scale_0 * a_19;
                                }
                                else
                                {
                                    a0_0 = _S16;
                                }
                                (*(&kernelContext_1)->ss_0)[_S43 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S52 >= vectors_0)
                            {
                                break;
                            }
                            float a_20 = fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0));
                            float _S80 = (simd_shuffle((a_20), ushort((int(_S12 ^ 16U)))));
                            float a_21 = a_20 + _S80;
                            float _S81 = (simd_shuffle((a_21), ushort((int(_S12 ^ 8U)))));
                            float a_22 = a_21 + _S81;
                            float _S82 = (simd_shuffle((a_22), ushort((int(_S12 ^ 4U)))));
                            float a_23 = a_22 + _S82;
                            float _S83 = (simd_shuffle((a_23), ushort((int(_S12 ^ 2U)))));
                            float a_24 = a_23 + _S83;
                            float _S84 = (simd_shuffle((a_24), ushort((int(_S12 ^ 1U)))));
                            float a_25 = a_24 + _S84;
                            if(_S62)
                            {
                                _S22 = key_1 < vn_0[3U];
                            }
                            else
                            {
                                _S22 = false;
                            }
                            if(_S22)
                            {
                                attended_0 = key_1 >= vw_0[3U];
                            }
                            else
                            {
                                attended_0 = false;
                            }
                            if(_S12 == 0U)
                            {
                                if(attended_0)
                                {
                                    a0_0 = (&kernelContext_1)->p_2->scale_0 * a_25;
                                }
                                else
                                {
                                    a0_0 = _S16;
                                }
                                (*(&kernelContext_1)->ss_0)[_S52 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    break;
                }
                j_0 = j_0 + 1U;
            }
        }
        float a1_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        for(;;)
        {
            float ll_0;
            for(;;)
            {
                for(;;)
                {
                    if(simd_0 >= vectors_0)
                    {
                        break;
                    }
                    uint _S85 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S86 = simd_0 / hpk_0;
                    uint _S87 = decode2Keys_0((&kernelContext_1)->p_2, _S85 + _S86);
                    uint _S88 = decode2WindowStart_0((&kernelContext_1)->p_2, _S87);
                    uint _S89 = max(b_2, _S88);
                    uint _S90 = min(b_2 + _S61, _S87);
                    if(_S89 >= _S90)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[simd_0] = 0U;
                        }
                        break;
                    }
                    float s_0 = (*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12];
                    float _S91 = simd_max((*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12]);
                    float _S92 = max(m_0[0U], _S91);
                    if((m_0[0U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[0U] - _S92);
                    }
                    if(s_0 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_0 - _S92);
                    }
                    float _S93 = l_0[0U] * a0_0;
                    j_0 = _S89 - b_2;
                    ll_0 = _S93;
                    for(;;)
                    {
                        if(j_0 < (_S90 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S94 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S95 = ll_0 + _S94;
                        j_0 = j_0 + 1U;
                        ll_0 = _S95;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S92;
                    (*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12] = a1_0;
                    if(_S12 == 0U)
                    {
                        (*(&kernelContext_1)->va_0)[simd_0] = a0_0;
                        (*(&kernelContext_1)->vact_0)[simd_0] = 1U;
                    }
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint vi_0 = simd_0 + 16U;
                    if(vi_0 >= vectors_0)
                    {
                        break;
                    }
                    uint _S96 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S97 = vi_0 / hpk_0;
                    uint _S98 = decode2Keys_0((&kernelContext_1)->p_2, _S96 + _S97);
                    uint _S99 = decode2WindowStart_0((&kernelContext_1)->p_2, _S98);
                    uint _S100 = max(b_2, _S99);
                    uint _S101 = min(b_2 + _S61, _S98);
                    if(_S100 >= _S101)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_0] = 0U;
                        }
                        break;
                    }
                    float s_1 = (*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12];
                    float _S102 = simd_max((*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12]);
                    float _S103 = max(m_0[1U], _S102);
                    if((m_0[1U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[1U] - _S103);
                    }
                    if(s_1 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_1 - _S103);
                    }
                    float _S104 = l_0[1U] * a0_0;
                    j_0 = _S100 - b_2;
                    ll_0 = _S104;
                    for(;;)
                    {
                        if(j_0 < (_S101 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S105 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S106 = ll_0 + _S105;
                        j_0 = j_0 + 1U;
                        ll_0 = _S106;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S103;
                    (*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12] = a1_0;
                    if(_S12 == 0U)
                    {
                        (*(&kernelContext_1)->va_0)[vi_0] = a0_0;
                        (*(&kernelContext_1)->vact_0)[vi_0] = 1U;
                    }
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint vi_1 = simd_0 + 32U;
                    if(vi_1 >= vectors_0)
                    {
                        break;
                    }
                    uint _S107 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S108 = vi_1 / hpk_0;
                    uint _S109 = decode2Keys_0((&kernelContext_1)->p_2, _S107 + _S108);
                    uint _S110 = decode2WindowStart_0((&kernelContext_1)->p_2, _S109);
                    uint _S111 = max(b_2, _S110);
                    uint _S112 = min(b_2 + _S61, _S109);
                    if(_S111 >= _S112)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_1] = 0U;
                        }
                        break;
                    }
                    float s_2 = (*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12];
                    float _S113 = simd_max((*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12]);
                    float _S114 = max(m_0[2U], _S113);
                    if((m_0[2U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[2U] - _S114);
                    }
                    if(s_2 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_2 - _S114);
                    }
                    float _S115 = l_0[2U] * a0_0;
                    j_0 = _S111 - b_2;
                    ll_0 = _S115;
                    for(;;)
                    {
                        if(j_0 < (_S112 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S116 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S117 = ll_0 + _S116;
                        j_0 = j_0 + 1U;
                        ll_0 = _S117;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S114;
                    (*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12] = a1_0;
                    if(_S12 == 0U)
                    {
                        (*(&kernelContext_1)->va_0)[vi_1] = a0_0;
                        (*(&kernelContext_1)->vact_0)[vi_1] = 1U;
                    }
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint vi_2 = simd_0 + 48U;
                    if(vi_2 >= vectors_0)
                    {
                        break;
                    }
                    uint _S118 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S119 = vi_2 / hpk_0;
                    uint _S120 = decode2Keys_0((&kernelContext_1)->p_2, _S118 + _S119);
                    uint _S121 = decode2WindowStart_0((&kernelContext_1)->p_2, _S120);
                    uint _S122 = max(b_2, _S121);
                    uint _S123 = min(b_2 + _S61, _S120);
                    if(_S122 >= _S123)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_2] = 0U;
                        }
                        break;
                    }
                    float s_3 = (*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12];
                    float _S124 = simd_max((*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12]);
                    float _S125 = max(m_0[3U], _S124);
                    if((m_0[3U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[3U] - _S125);
                    }
                    if(s_3 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_3 - _S125);
                    }
                    float _S126 = l_0[3U] * a0_0;
                    j_0 = _S122 - b_2;
                    ll_0 = _S126;
                    for(;;)
                    {
                        if(j_0 < (_S123 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S127 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S128 = ll_0 + _S127;
                        j_0 = j_0 + 1U;
                        ll_0 = _S128;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S125;
                    (*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12] = a1_0;
                    if(_S12 == 0U)
                    {
                        (*(&kernelContext_1)->va_0)[vi_2] = a0_0;
                        (*(&kernelContext_1)->vact_0)[vi_2] = 1U;
                    }
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    uint vi_3 = t_0 / 32U;
                    if(vi_3 >= vectors_0)
                    {
                        _S22 = true;
                    }
                    else
                    {
                        _S22 = ((*(&kernelContext_1)->vact_0)[vi_3]) == 0U;
                    }
                    if(_S22)
                    {
                        break;
                    }
                    uint _S129 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S130 = vi_3 / hpk_0;
                    uint _S131 = decode2Keys_0((&kernelContext_1)->p_2, _S129 + _S130);
                    uint _S132 = decode2WindowStart_0((&kernelContext_1)->p_2, _S131);
                    uint _S133 = min(b_2 + _S61, _S131) - b_2;
                    float _S134 = acc_0[0U][int(0)] * (*(&kernelContext_1)->va_0)[vi_3];
                    float _S135 = acc_0[0U][int(1)] * (*(&kernelContext_1)->va_0)[vi_3];
                    j_0 = max(b_2, _S132) - b_2;
                    a0_0 = _S134;
                    a1_0 = _S135;
                    for(;;)
                    {
                        if(j_0 < _S133)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (*(&kernelContext_1)->ss_0)[vi_3 * 32U + j_0];
                        uint _S136 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S137 = (&kernelContext_1)->v_0+(_S136 + _S12);
                        float _S138 = fma(pj_0, attnLo_0(*_S137), a0_0);
                        float _S139 = fma(pj_0, attnHi_0(*_S137), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S138;
                        a1_0 = _S139;
                    }
                    acc_0[0U][int(0)] = a0_0;
                    acc_0[0U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_0 = t_0 + 512U;
                    uint vi_4 = e_0 / 32U;
                    uint _S140 = e_0 % 32U;
                    if(vi_4 >= vectors_0)
                    {
                        attended_0 = true;
                    }
                    else
                    {
                        attended_0 = ((*(&kernelContext_1)->vact_0)[vi_4]) == 0U;
                    }
                    if(attended_0)
                    {
                        break;
                    }
                    uint _S141 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S142 = vi_4 / hpk_0;
                    uint _S143 = decode2Keys_0((&kernelContext_1)->p_2, _S141 + _S142);
                    uint _S144 = decode2WindowStart_0((&kernelContext_1)->p_2, _S143);
                    uint _S145 = min(b_2 + _S61, _S143) - b_2;
                    float _S146 = acc_0[1U][int(0)] * (*(&kernelContext_1)->va_0)[vi_4];
                    float _S147 = acc_0[1U][int(1)] * (*(&kernelContext_1)->va_0)[vi_4];
                    j_0 = max(b_2, _S144) - b_2;
                    a0_0 = _S146;
                    a1_0 = _S147;
                    for(;;)
                    {
                        if(j_0 < _S145)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (*(&kernelContext_1)->ss_0)[vi_4 * 32U + j_0];
                        uint _S148 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S149 = (&kernelContext_1)->v_0+(_S148 + _S140);
                        float _S150 = fma(pj_1, attnLo_0(*_S149), a0_0);
                        float _S151 = fma(pj_1, attnHi_0(*_S149), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S150;
                        a1_0 = _S151;
                    }
                    acc_0[1U][int(0)] = a0_0;
                    acc_0[1U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_1 = t_0 + 1024U;
                    uint vi_5 = e_1 / 32U;
                    uint _S152 = e_1 % 32U;
                    bool _S153;
                    if(vi_5 >= vectors_0)
                    {
                        _S153 = true;
                    }
                    else
                    {
                        _S153 = ((*(&kernelContext_1)->vact_0)[vi_5]) == 0U;
                    }
                    if(_S153)
                    {
                        break;
                    }
                    uint _S154 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S155 = vi_5 / hpk_0;
                    uint _S156 = decode2Keys_0((&kernelContext_1)->p_2, _S154 + _S155);
                    uint _S157 = decode2WindowStart_0((&kernelContext_1)->p_2, _S156);
                    uint _S158 = min(b_2 + _S61, _S156) - b_2;
                    float _S159 = acc_0[2U][int(0)] * (*(&kernelContext_1)->va_0)[vi_5];
                    float _S160 = acc_0[2U][int(1)] * (*(&kernelContext_1)->va_0)[vi_5];
                    j_0 = max(b_2, _S157) - b_2;
                    a0_0 = _S159;
                    a1_0 = _S160;
                    for(;;)
                    {
                        if(j_0 < _S158)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (*(&kernelContext_1)->ss_0)[vi_5 * 32U + j_0];
                        uint _S161 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S162 = (&kernelContext_1)->v_0+(_S161 + _S152);
                        float _S163 = fma(pj_2, attnLo_0(*_S162), a0_0);
                        float _S164 = fma(pj_2, attnHi_0(*_S162), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S163;
                        a1_0 = _S164;
                    }
                    acc_0[2U][int(0)] = a0_0;
                    acc_0[2U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_2 = t_0 + 1536U;
                    uint vi_6 = e_2 / 32U;
                    uint _S165 = e_2 % 32U;
                    bool _S166;
                    if(vi_6 >= vectors_0)
                    {
                        _S166 = true;
                    }
                    else
                    {
                        _S166 = ((*(&kernelContext_1)->vact_0)[vi_6]) == 0U;
                    }
                    if(_S166)
                    {
                        break;
                    }
                    uint _S167 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S168 = vi_6 / hpk_0;
                    uint _S169 = decode2Keys_0((&kernelContext_1)->p_2, _S167 + _S168);
                    uint _S170 = decode2WindowStart_0((&kernelContext_1)->p_2, _S169);
                    uint _S171 = min(b_2 + _S61, _S169) - b_2;
                    float _S172 = acc_0[3U][int(0)] * (*(&kernelContext_1)->va_0)[vi_6];
                    float _S173 = acc_0[3U][int(1)] * (*(&kernelContext_1)->va_0)[vi_6];
                    j_0 = max(b_2, _S170) - b_2;
                    a0_0 = _S172;
                    a1_0 = _S173;
                    for(;;)
                    {
                        if(j_0 < _S171)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (*(&kernelContext_1)->ss_0)[vi_6 * 32U + j_0];
                        uint _S174 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S175 = (&kernelContext_1)->v_0+(_S174 + _S165);
                        float _S176 = fma(pj_3, attnLo_0(*_S175), a0_0);
                        float _S177 = fma(pj_3, attnHi_0(*_S175), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S176;
                        a1_0 = _S177;
                    }
                    acc_0[3U][int(0)] = a0_0;
                    acc_0[3U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S178 = decode2AccBase_0((&kernelContext_1)->p_2);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(simd_0 >= vectors_0)
                {
                    _S22 = true;
                }
                else
                {
                    _S22 = _S12 != 0U;
                }
                if(_S22)
                {
                    break;
                }
                uint _S179 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S180 = simd_0 / hpk_0;
                uint row_6 = _S179 + _S180;
                uint _S181 = decode2Keys_0((&kernelContext_1)->p_2, row_6);
                if(start_0 >= _S181)
                {
                    break;
                }
                uint _S182 = simd_0 % hpk_0;
                uint _S183 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S28 + _S182, part_1);
                uint _S184 = 2U * _S183;
                *((&kernelContext_1)->partials_0+_S184) = m_0[0U];
                *((&kernelContext_1)->partials_0+(_S184 + 1U)) = l_0[0U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_7 = simd_0 + 16U;
                if(vi_7 >= vectors_0)
                {
                    _S22 = true;
                }
                else
                {
                    _S22 = _S12 != 0U;
                }
                if(_S22)
                {
                    break;
                }
                uint _S185 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S186 = vi_7 / hpk_0;
                uint row_7 = _S185 + _S186;
                uint _S187 = decode2Keys_0((&kernelContext_1)->p_2, row_7);
                if(start_0 >= _S187)
                {
                    break;
                }
                uint _S188 = vi_7 % hpk_0;
                uint _S189 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S28 + _S188, part_1);
                uint _S190 = 2U * _S189;
                *((&kernelContext_1)->partials_0+_S190) = m_0[1U];
                *((&kernelContext_1)->partials_0+(_S190 + 1U)) = l_0[1U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_8 = simd_0 + 32U;
                if(vi_8 >= vectors_0)
                {
                    _S22 = true;
                }
                else
                {
                    _S22 = _S12 != 0U;
                }
                if(_S22)
                {
                    break;
                }
                uint _S191 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S192 = vi_8 / hpk_0;
                uint row_8 = _S191 + _S192;
                uint _S193 = decode2Keys_0((&kernelContext_1)->p_2, row_8);
                if(start_0 >= _S193)
                {
                    break;
                }
                uint _S194 = vi_8 % hpk_0;
                uint _S195 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S28 + _S194, part_1);
                uint _S196 = 2U * _S195;
                *((&kernelContext_1)->partials_0+_S196) = m_0[2U];
                *((&kernelContext_1)->partials_0+(_S196 + 1U)) = l_0[2U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_9 = simd_0 + 48U;
                if(vi_9 >= vectors_0)
                {
                    _S22 = true;
                }
                else
                {
                    _S22 = _S12 != 0U;
                }
                if(_S22)
                {
                    break;
                }
                uint _S197 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S198 = vi_9 / hpk_0;
                uint row_9 = _S197 + _S198;
                uint _S199 = decode2Keys_0((&kernelContext_1)->p_2, row_9);
                if(start_0 >= _S199)
                {
                    break;
                }
                uint _S200 = vi_9 % hpk_0;
                uint _S201 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S28 + _S200, part_1);
                uint _S202 = 2U * _S201;
                *((&kernelContext_1)->partials_0+_S202) = m_0[3U];
                *((&kernelContext_1)->partials_0+(_S202 + 1U)) = l_0[3U];
                break;
            }
            break;
        }
        break;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint vi_10 = t_0 / 32U;
                if(vi_10 >= vectors_0)
                {
                    break;
                }
                uint _S203 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S204 = vi_10 / hpk_0;
                uint row_10 = _S203 + _S204;
                uint _S205 = decode2Keys_0((&kernelContext_1)->p_2, row_10);
                if(start_0 >= _S205)
                {
                    break;
                }
                uint _S206 = vi_10 % hpk_0;
                uint _S207 = decode2Partial_0((&kernelContext_1)->p_2, row_10, _S28 + _S206, part_1);
                uint _S208 = _S178 + _S207 * 64U + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S208) = acc_0[0U][int(0)];
                *((&kernelContext_1)->partials_0+(_S208 + 1U)) = acc_0[0U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_3 = t_0 + 512U;
                uint vi_11 = e_3 / 32U;
                uint w_2 = e_3 % 32U;
                if(vi_11 >= vectors_0)
                {
                    break;
                }
                uint _S209 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S210 = vi_11 / hpk_0;
                uint row_11 = _S209 + _S210;
                uint _S211 = decode2Keys_0((&kernelContext_1)->p_2, row_11);
                if(start_0 >= _S211)
                {
                    break;
                }
                uint _S212 = vi_11 % hpk_0;
                uint _S213 = decode2Partial_0((&kernelContext_1)->p_2, row_11, _S28 + _S212, part_1);
                uint _S214 = _S178 + _S213 * 64U + 2U * w_2;
                *((&kernelContext_1)->partials_0+_S214) = acc_0[1U][int(0)];
                *((&kernelContext_1)->partials_0+(_S214 + 1U)) = acc_0[1U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_4 = t_0 + 1024U;
                uint vi_12 = e_4 / 32U;
                uint w_3 = e_4 % 32U;
                if(vi_12 >= vectors_0)
                {
                    break;
                }
                uint _S215 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S216 = vi_12 / hpk_0;
                uint row_12 = _S215 + _S216;
                uint _S217 = decode2Keys_0((&kernelContext_1)->p_2, row_12);
                if(start_0 >= _S217)
                {
                    break;
                }
                uint _S218 = vi_12 % hpk_0;
                uint _S219 = decode2Partial_0((&kernelContext_1)->p_2, row_12, _S28 + _S218, part_1);
                uint _S220 = _S178 + _S219 * 64U + 2U * w_3;
                *((&kernelContext_1)->partials_0+_S220) = acc_0[2U][int(0)];
                *((&kernelContext_1)->partials_0+(_S220 + 1U)) = acc_0[2U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_5 = t_0 + 1536U;
                uint vi_13 = e_5 / 32U;
                uint w_4 = e_5 % 32U;
                if(vi_13 >= vectors_0)
                {
                    break;
                }
                uint _S221 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S222 = vi_13 / hpk_0;
                uint row_13 = _S221 + _S222;
                uint _S223 = decode2Keys_0((&kernelContext_1)->p_2, row_13);
                if(start_0 >= _S223)
                {
                    break;
                }
                uint _S224 = vi_13 % hpk_0;
                uint _S225 = decode2Partial_0((&kernelContext_1)->p_2, row_13, _S28 + _S224, part_1);
                uint _S226 = _S178 + _S225 * 64U + 2U * w_4;
                *((&kernelContext_1)->partials_0+_S226) = acc_0[3U][int(0)];
                *((&kernelContext_1)->partials_0+(_S226 + 1U)) = acc_0[3U][int(1)];
                break;
            }
            break;
        }
        break;
    }
    return;
}

