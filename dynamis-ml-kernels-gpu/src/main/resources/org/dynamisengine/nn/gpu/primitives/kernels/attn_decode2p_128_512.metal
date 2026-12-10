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
    return (_S5 + _S6) * 64U;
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

[[kernel]] void attn_decode2p_128_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    thread array<array<float, int(4)>, int(4)> qv_0;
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
    uint _S33 = _S12 * 2U;
    uint device* _S34 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 64U + _S33);
    qv_0[0U][0U] = attnLo_0(*_S34);
    qv_0[0U][1U] = attnHi_0(*_S34);
    uint device* _S35 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 64U + _S33 + 1U);
    qv_0[0U][2U] = attnLo_0(*_S35);
    qv_0[0U][3U] = attnHi_0(*_S35);
    uint _S36 = _S23 + 1U;
    uint _S37 = min(_S36, _S24);
    uint _S38 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S39 = _S37 / hpk_0;
    uint row_3 = _S38 + _S39;
    uint _S40 = _S37 % hpk_0;
    uint _S41 = _S28 + _S40;
    uint _S42 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S42;
    uint _S43 = decode2WindowStart_0((&kernelContext_1)->p_2, _S42);
    vw_0[1U] = _S43;
    uint device* _S44 = (&kernelContext_1)->q_0+((_S41 * (&kernelContext_1)->p_2->queries_0 + row_3) * 64U + _S33);
    qv_0[1U][0U] = attnLo_0(*_S44);
    qv_0[1U][1U] = attnHi_0(*_S44);
    uint device* _S45 = (&kernelContext_1)->q_0+((_S41 * (&kernelContext_1)->p_2->queries_0 + row_3) * 64U + _S33 + 1U);
    qv_0[1U][2U] = attnLo_0(*_S45);
    qv_0[1U][3U] = attnHi_0(*_S45);
    uint _S46 = _S23 + 2U;
    uint _S47 = min(_S46, _S24);
    uint _S48 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S49 = _S47 / hpk_0;
    uint row_4 = _S48 + _S49;
    uint _S50 = _S47 % hpk_0;
    uint _S51 = _S28 + _S50;
    uint _S52 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S52;
    uint _S53 = decode2WindowStart_0((&kernelContext_1)->p_2, _S52);
    vw_0[2U] = _S53;
    uint device* _S54 = (&kernelContext_1)->q_0+((_S51 * (&kernelContext_1)->p_2->queries_0 + row_4) * 64U + _S33);
    qv_0[2U][0U] = attnLo_0(*_S54);
    qv_0[2U][1U] = attnHi_0(*_S54);
    uint device* _S55 = (&kernelContext_1)->q_0+((_S51 * (&kernelContext_1)->p_2->queries_0 + row_4) * 64U + _S33 + 1U);
    qv_0[2U][2U] = attnLo_0(*_S55);
    qv_0[2U][3U] = attnHi_0(*_S55);
    uint _S56 = _S23 + 3U;
    uint _S57 = min(_S56, _S24);
    uint _S58 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S59 = _S57 / hpk_0;
    uint row_5 = _S58 + _S59;
    uint _S60 = _S57 % hpk_0;
    uint _S61 = _S28 + _S60;
    uint _S62 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S62;
    uint _S63 = decode2WindowStart_0((&kernelContext_1)->p_2, _S62);
    vw_0[3U] = _S63;
    uint device* _S64 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 64U + _S33);
    qv_0[3U][0U] = attnLo_0(*_S64);
    qv_0[3U][1U] = attnHi_0(*_S64);
    uint device* _S65 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 64U + _S33 + 1U);
    qv_0[3U][2U] = attnLo_0(*_S65);
    qv_0[3U][3U] = attnHi_0(*_S65);
    thread array<array<float, int(2)>, int(8)> acc_0;
    acc_0[0U][int(0)] = 0.0;
    acc_0[0U][int(1)] = 0.0;
    acc_0[1U][int(0)] = 0.0;
    acc_0[1U][int(1)] = 0.0;
    acc_0[2U][int(0)] = 0.0;
    acc_0[2U][int(1)] = 0.0;
    acc_0[3U][int(0)] = 0.0;
    acc_0[3U][int(1)] = 0.0;
    acc_0[4U][int(0)] = 0.0;
    acc_0[4U][int(1)] = 0.0;
    acc_0[5U][int(0)] = 0.0;
    acc_0[5U][int(1)] = 0.0;
    acc_0[6U][int(0)] = 0.0;
    acc_0[6U][int(1)] = 0.0;
    acc_0[7U][int(0)] = 0.0;
    acc_0[7U][int(1)] = 0.0;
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
        uint _S66 = min(32U, _S15 - b_2);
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
                thread array<float, int(4)> kf_1;
                kf_1[0U] = 0.0;
                kf_1[1U] = 0.0;
                kf_1[2U] = 0.0;
                kf_1[3U] = 0.0;
                bool _S67 = j_1 < _S66;
                if(_S67)
                {
                    uint _S68 = kvRow_0(_S13, key_1, &kernelContext_1);
                    uint _S69 = _S68 + _S33;
                    uint device* _S70 = (&kernelContext_1)->k_0+_S69;
                    kf_1[0U] = attnLo_0(*_S70);
                    kf_1[1U] = attnHi_0(*_S70);
                    uint device* _S71 = (&kernelContext_1)->k_0+(_S69 + 1U);
                    kf_1[2U] = attnLo_0(*_S71);
                    kf_1[3U] = attnHi_0(*_S71);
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
                            float a_2 = fma(qv_0[0U][3U], kf_1[3U], fma(qv_0[0U][2U], kf_1[2U], fma(qv_0[0U][1U], kf_1[1U], fma(qv_0[0U][0U], kf_1[0U], 0.0))));
                            float _S72 = (simd_shuffle((a_2), ushort((int(_S12 ^ 16U)))));
                            float a_3 = a_2 + _S72;
                            float _S73 = (simd_shuffle((a_3), ushort((int(_S12 ^ 8U)))));
                            float a_4 = a_3 + _S73;
                            float _S74 = (simd_shuffle((a_4), ushort((int(_S12 ^ 4U)))));
                            float a_5 = a_4 + _S74;
                            float _S75 = (simd_shuffle((a_5), ushort((int(_S12 ^ 2U)))));
                            float a_6 = a_5 + _S75;
                            float _S76 = (simd_shuffle((a_6), ushort((int(_S12 ^ 1U)))));
                            float a_7 = a_6 + _S76;
                            if(_S67)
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
                            if(_S36 >= vectors_0)
                            {
                                break;
                            }
                            float a_8 = fma(qv_0[1U][3U], kf_1[3U], fma(qv_0[1U][2U], kf_1[2U], fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0))));
                            float _S77 = (simd_shuffle((a_8), ushort((int(_S12 ^ 16U)))));
                            float a_9 = a_8 + _S77;
                            float _S78 = (simd_shuffle((a_9), ushort((int(_S12 ^ 8U)))));
                            float a_10 = a_9 + _S78;
                            float _S79 = (simd_shuffle((a_10), ushort((int(_S12 ^ 4U)))));
                            float a_11 = a_10 + _S79;
                            float _S80 = (simd_shuffle((a_11), ushort((int(_S12 ^ 2U)))));
                            float a_12 = a_11 + _S80;
                            float _S81 = (simd_shuffle((a_12), ushort((int(_S12 ^ 1U)))));
                            float a_13 = a_12 + _S81;
                            if(_S67)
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
                                (*(&kernelContext_1)->ss_0)[_S36 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S46 >= vectors_0)
                            {
                                break;
                            }
                            float a_14 = fma(qv_0[2U][3U], kf_1[3U], fma(qv_0[2U][2U], kf_1[2U], fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0))));
                            float _S82 = (simd_shuffle((a_14), ushort((int(_S12 ^ 16U)))));
                            float a_15 = a_14 + _S82;
                            float _S83 = (simd_shuffle((a_15), ushort((int(_S12 ^ 8U)))));
                            float a_16 = a_15 + _S83;
                            float _S84 = (simd_shuffle((a_16), ushort((int(_S12 ^ 4U)))));
                            float a_17 = a_16 + _S84;
                            float _S85 = (simd_shuffle((a_17), ushort((int(_S12 ^ 2U)))));
                            float a_18 = a_17 + _S85;
                            float _S86 = (simd_shuffle((a_18), ushort((int(_S12 ^ 1U)))));
                            float a_19 = a_18 + _S86;
                            if(_S67)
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
                                (*(&kernelContext_1)->ss_0)[_S46 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S56 >= vectors_0)
                            {
                                break;
                            }
                            float a_20 = fma(qv_0[3U][3U], kf_1[3U], fma(qv_0[3U][2U], kf_1[2U], fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0))));
                            float _S87 = (simd_shuffle((a_20), ushort((int(_S12 ^ 16U)))));
                            float a_21 = a_20 + _S87;
                            float _S88 = (simd_shuffle((a_21), ushort((int(_S12 ^ 8U)))));
                            float a_22 = a_21 + _S88;
                            float _S89 = (simd_shuffle((a_22), ushort((int(_S12 ^ 4U)))));
                            float a_23 = a_22 + _S89;
                            float _S90 = (simd_shuffle((a_23), ushort((int(_S12 ^ 2U)))));
                            float a_24 = a_23 + _S90;
                            float _S91 = (simd_shuffle((a_24), ushort((int(_S12 ^ 1U)))));
                            float a_25 = a_24 + _S91;
                            if(_S67)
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
                                (*(&kernelContext_1)->ss_0)[_S56 * 32U + j_1] = a0_0;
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
                    uint _S92 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S93 = simd_0 / hpk_0;
                    uint _S94 = decode2Keys_0((&kernelContext_1)->p_2, _S92 + _S93);
                    uint _S95 = decode2WindowStart_0((&kernelContext_1)->p_2, _S94);
                    uint _S96 = max(b_2, _S95);
                    uint _S97 = min(b_2 + _S66, _S94);
                    if(_S96 >= _S97)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[simd_0] = 0U;
                        }
                        break;
                    }
                    float s_0 = (*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12];
                    float _S98 = simd_max((*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12]);
                    float _S99 = max(m_0[0U], _S98);
                    if((m_0[0U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[0U] - _S99);
                    }
                    if(s_0 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_0 - _S99);
                    }
                    float _S100 = l_0[0U] * a0_0;
                    j_0 = _S96 - b_2;
                    ll_0 = _S100;
                    for(;;)
                    {
                        if(j_0 < (_S97 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S101 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S102 = ll_0 + _S101;
                        j_0 = j_0 + 1U;
                        ll_0 = _S102;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S99;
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
                    uint _S103 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S104 = vi_0 / hpk_0;
                    uint _S105 = decode2Keys_0((&kernelContext_1)->p_2, _S103 + _S104);
                    uint _S106 = decode2WindowStart_0((&kernelContext_1)->p_2, _S105);
                    uint _S107 = max(b_2, _S106);
                    uint _S108 = min(b_2 + _S66, _S105);
                    if(_S107 >= _S108)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_0] = 0U;
                        }
                        break;
                    }
                    float s_1 = (*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12];
                    float _S109 = simd_max((*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12]);
                    float _S110 = max(m_0[1U], _S109);
                    if((m_0[1U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[1U] - _S110);
                    }
                    if(s_1 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_1 - _S110);
                    }
                    float _S111 = l_0[1U] * a0_0;
                    j_0 = _S107 - b_2;
                    ll_0 = _S111;
                    for(;;)
                    {
                        if(j_0 < (_S108 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S112 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S113 = ll_0 + _S112;
                        j_0 = j_0 + 1U;
                        ll_0 = _S113;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S110;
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
                    uint _S114 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S115 = vi_1 / hpk_0;
                    uint _S116 = decode2Keys_0((&kernelContext_1)->p_2, _S114 + _S115);
                    uint _S117 = decode2WindowStart_0((&kernelContext_1)->p_2, _S116);
                    uint _S118 = max(b_2, _S117);
                    uint _S119 = min(b_2 + _S66, _S116);
                    if(_S118 >= _S119)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_1] = 0U;
                        }
                        break;
                    }
                    float s_2 = (*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12];
                    float _S120 = simd_max((*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12]);
                    float _S121 = max(m_0[2U], _S120);
                    if((m_0[2U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[2U] - _S121);
                    }
                    if(s_2 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_2 - _S121);
                    }
                    float _S122 = l_0[2U] * a0_0;
                    j_0 = _S118 - b_2;
                    ll_0 = _S122;
                    for(;;)
                    {
                        if(j_0 < (_S119 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S123 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S124 = ll_0 + _S123;
                        j_0 = j_0 + 1U;
                        ll_0 = _S124;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S121;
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
                    uint _S125 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S126 = vi_2 / hpk_0;
                    uint _S127 = decode2Keys_0((&kernelContext_1)->p_2, _S125 + _S126);
                    uint _S128 = decode2WindowStart_0((&kernelContext_1)->p_2, _S127);
                    uint _S129 = max(b_2, _S128);
                    uint _S130 = min(b_2 + _S66, _S127);
                    if(_S129 >= _S130)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_2] = 0U;
                        }
                        break;
                    }
                    float s_3 = (*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12];
                    float _S131 = simd_max((*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12]);
                    float _S132 = max(m_0[3U], _S131);
                    if((m_0[3U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[3U] - _S132);
                    }
                    if(s_3 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_3 - _S132);
                    }
                    float _S133 = l_0[3U] * a0_0;
                    j_0 = _S129 - b_2;
                    ll_0 = _S133;
                    for(;;)
                    {
                        if(j_0 < (_S130 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S134 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S135 = ll_0 + _S134;
                        j_0 = j_0 + 1U;
                        ll_0 = _S135;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S132;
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
                    uint vi_3 = t_0 / 64U;
                    uint _S136 = t_0 % 64U;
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
                    uint _S137 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S138 = vi_3 / hpk_0;
                    uint _S139 = decode2Keys_0((&kernelContext_1)->p_2, _S137 + _S138);
                    uint _S140 = decode2WindowStart_0((&kernelContext_1)->p_2, _S139);
                    uint _S141 = min(b_2 + _S66, _S139) - b_2;
                    float _S142 = acc_0[0U][int(0)] * (*(&kernelContext_1)->va_0)[vi_3];
                    float _S143 = acc_0[0U][int(1)] * (*(&kernelContext_1)->va_0)[vi_3];
                    j_0 = max(b_2, _S140) - b_2;
                    a0_0 = _S142;
                    a1_0 = _S143;
                    for(;;)
                    {
                        if(j_0 < _S141)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (*(&kernelContext_1)->ss_0)[vi_3 * 32U + j_0];
                        uint _S144 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S145 = (&kernelContext_1)->v_0+(_S144 + _S136);
                        float _S146 = fma(pj_0, attnLo_0(*_S145), a0_0);
                        float _S147 = fma(pj_0, attnHi_0(*_S145), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S146;
                        a1_0 = _S147;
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
                    uint vi_4 = e_0 / 64U;
                    uint _S148 = e_0 % 64U;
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
                    uint _S149 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S150 = vi_4 / hpk_0;
                    uint _S151 = decode2Keys_0((&kernelContext_1)->p_2, _S149 + _S150);
                    uint _S152 = decode2WindowStart_0((&kernelContext_1)->p_2, _S151);
                    uint _S153 = min(b_2 + _S66, _S151) - b_2;
                    float _S154 = acc_0[1U][int(0)] * (*(&kernelContext_1)->va_0)[vi_4];
                    float _S155 = acc_0[1U][int(1)] * (*(&kernelContext_1)->va_0)[vi_4];
                    j_0 = max(b_2, _S152) - b_2;
                    a0_0 = _S154;
                    a1_0 = _S155;
                    for(;;)
                    {
                        if(j_0 < _S153)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (*(&kernelContext_1)->ss_0)[vi_4 * 32U + j_0];
                        uint _S156 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S157 = (&kernelContext_1)->v_0+(_S156 + _S148);
                        float _S158 = fma(pj_1, attnLo_0(*_S157), a0_0);
                        float _S159 = fma(pj_1, attnHi_0(*_S157), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S158;
                        a1_0 = _S159;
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
                    uint vi_5 = e_1 / 64U;
                    uint _S160 = e_1 % 64U;
                    bool _S161;
                    if(vi_5 >= vectors_0)
                    {
                        _S161 = true;
                    }
                    else
                    {
                        _S161 = ((*(&kernelContext_1)->vact_0)[vi_5]) == 0U;
                    }
                    if(_S161)
                    {
                        break;
                    }
                    uint _S162 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S163 = vi_5 / hpk_0;
                    uint _S164 = decode2Keys_0((&kernelContext_1)->p_2, _S162 + _S163);
                    uint _S165 = decode2WindowStart_0((&kernelContext_1)->p_2, _S164);
                    uint _S166 = min(b_2 + _S66, _S164) - b_2;
                    float _S167 = acc_0[2U][int(0)] * (*(&kernelContext_1)->va_0)[vi_5];
                    float _S168 = acc_0[2U][int(1)] * (*(&kernelContext_1)->va_0)[vi_5];
                    j_0 = max(b_2, _S165) - b_2;
                    a0_0 = _S167;
                    a1_0 = _S168;
                    for(;;)
                    {
                        if(j_0 < _S166)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (*(&kernelContext_1)->ss_0)[vi_5 * 32U + j_0];
                        uint _S169 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S170 = (&kernelContext_1)->v_0+(_S169 + _S160);
                        float _S171 = fma(pj_2, attnLo_0(*_S170), a0_0);
                        float _S172 = fma(pj_2, attnHi_0(*_S170), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S171;
                        a1_0 = _S172;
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
                    uint vi_6 = e_2 / 64U;
                    uint _S173 = e_2 % 64U;
                    bool _S174;
                    if(vi_6 >= vectors_0)
                    {
                        _S174 = true;
                    }
                    else
                    {
                        _S174 = ((*(&kernelContext_1)->vact_0)[vi_6]) == 0U;
                    }
                    if(_S174)
                    {
                        break;
                    }
                    uint _S175 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S176 = vi_6 / hpk_0;
                    uint _S177 = decode2Keys_0((&kernelContext_1)->p_2, _S175 + _S176);
                    uint _S178 = decode2WindowStart_0((&kernelContext_1)->p_2, _S177);
                    uint _S179 = min(b_2 + _S66, _S177) - b_2;
                    float _S180 = acc_0[3U][int(0)] * (*(&kernelContext_1)->va_0)[vi_6];
                    float _S181 = acc_0[3U][int(1)] * (*(&kernelContext_1)->va_0)[vi_6];
                    j_0 = max(b_2, _S178) - b_2;
                    a0_0 = _S180;
                    a1_0 = _S181;
                    for(;;)
                    {
                        if(j_0 < _S179)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (*(&kernelContext_1)->ss_0)[vi_6 * 32U + j_0];
                        uint _S182 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S183 = (&kernelContext_1)->v_0+(_S182 + _S173);
                        float _S184 = fma(pj_3, attnLo_0(*_S183), a0_0);
                        float _S185 = fma(pj_3, attnHi_0(*_S183), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S184;
                        a1_0 = _S185;
                    }
                    acc_0[3U][int(0)] = a0_0;
                    acc_0[3U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_3 = t_0 + 2048U;
                    uint vi_7 = e_3 / 64U;
                    uint _S186 = e_3 % 64U;
                    bool _S187;
                    if(vi_7 >= vectors_0)
                    {
                        _S187 = true;
                    }
                    else
                    {
                        _S187 = ((*(&kernelContext_1)->vact_0)[vi_7]) == 0U;
                    }
                    if(_S187)
                    {
                        break;
                    }
                    uint _S188 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S189 = vi_7 / hpk_0;
                    uint _S190 = decode2Keys_0((&kernelContext_1)->p_2, _S188 + _S189);
                    uint _S191 = decode2WindowStart_0((&kernelContext_1)->p_2, _S190);
                    uint _S192 = min(b_2 + _S66, _S190) - b_2;
                    float _S193 = acc_0[4U][int(0)] * (*(&kernelContext_1)->va_0)[vi_7];
                    float _S194 = acc_0[4U][int(1)] * (*(&kernelContext_1)->va_0)[vi_7];
                    j_0 = max(b_2, _S191) - b_2;
                    a0_0 = _S193;
                    a1_0 = _S194;
                    for(;;)
                    {
                        if(j_0 < _S192)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_4 = (*(&kernelContext_1)->ss_0)[vi_7 * 32U + j_0];
                        uint _S195 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S196 = (&kernelContext_1)->v_0+(_S195 + _S186);
                        float _S197 = fma(pj_4, attnLo_0(*_S196), a0_0);
                        float _S198 = fma(pj_4, attnHi_0(*_S196), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S197;
                        a1_0 = _S198;
                    }
                    acc_0[4U][int(0)] = a0_0;
                    acc_0[4U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_4 = t_0 + 2560U;
                    uint vi_8 = e_4 / 64U;
                    uint _S199 = e_4 % 64U;
                    bool _S200;
                    if(vi_8 >= vectors_0)
                    {
                        _S200 = true;
                    }
                    else
                    {
                        _S200 = ((*(&kernelContext_1)->vact_0)[vi_8]) == 0U;
                    }
                    if(_S200)
                    {
                        break;
                    }
                    uint _S201 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S202 = vi_8 / hpk_0;
                    uint _S203 = decode2Keys_0((&kernelContext_1)->p_2, _S201 + _S202);
                    uint _S204 = decode2WindowStart_0((&kernelContext_1)->p_2, _S203);
                    uint _S205 = min(b_2 + _S66, _S203) - b_2;
                    float _S206 = acc_0[5U][int(0)] * (*(&kernelContext_1)->va_0)[vi_8];
                    float _S207 = acc_0[5U][int(1)] * (*(&kernelContext_1)->va_0)[vi_8];
                    j_0 = max(b_2, _S204) - b_2;
                    a0_0 = _S206;
                    a1_0 = _S207;
                    for(;;)
                    {
                        if(j_0 < _S205)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_5 = (*(&kernelContext_1)->ss_0)[vi_8 * 32U + j_0];
                        uint _S208 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S209 = (&kernelContext_1)->v_0+(_S208 + _S199);
                        float _S210 = fma(pj_5, attnLo_0(*_S209), a0_0);
                        float _S211 = fma(pj_5, attnHi_0(*_S209), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S210;
                        a1_0 = _S211;
                    }
                    acc_0[5U][int(0)] = a0_0;
                    acc_0[5U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_5 = t_0 + 3072U;
                    uint vi_9 = e_5 / 64U;
                    uint _S212 = e_5 % 64U;
                    bool _S213;
                    if(vi_9 >= vectors_0)
                    {
                        _S213 = true;
                    }
                    else
                    {
                        _S213 = ((*(&kernelContext_1)->vact_0)[vi_9]) == 0U;
                    }
                    if(_S213)
                    {
                        break;
                    }
                    uint _S214 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S215 = vi_9 / hpk_0;
                    uint _S216 = decode2Keys_0((&kernelContext_1)->p_2, _S214 + _S215);
                    uint _S217 = decode2WindowStart_0((&kernelContext_1)->p_2, _S216);
                    uint _S218 = min(b_2 + _S66, _S216) - b_2;
                    float _S219 = acc_0[6U][int(0)] * (*(&kernelContext_1)->va_0)[vi_9];
                    float _S220 = acc_0[6U][int(1)] * (*(&kernelContext_1)->va_0)[vi_9];
                    j_0 = max(b_2, _S217) - b_2;
                    a0_0 = _S219;
                    a1_0 = _S220;
                    for(;;)
                    {
                        if(j_0 < _S218)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_6 = (*(&kernelContext_1)->ss_0)[vi_9 * 32U + j_0];
                        uint _S221 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S222 = (&kernelContext_1)->v_0+(_S221 + _S212);
                        float _S223 = fma(pj_6, attnLo_0(*_S222), a0_0);
                        float _S224 = fma(pj_6, attnHi_0(*_S222), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S223;
                        a1_0 = _S224;
                    }
                    acc_0[6U][int(0)] = a0_0;
                    acc_0[6U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_6 = t_0 + 3584U;
                    uint vi_10 = e_6 / 64U;
                    uint _S225 = e_6 % 64U;
                    bool _S226;
                    if(vi_10 >= vectors_0)
                    {
                        _S226 = true;
                    }
                    else
                    {
                        _S226 = ((*(&kernelContext_1)->vact_0)[vi_10]) == 0U;
                    }
                    if(_S226)
                    {
                        break;
                    }
                    uint _S227 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S228 = vi_10 / hpk_0;
                    uint _S229 = decode2Keys_0((&kernelContext_1)->p_2, _S227 + _S228);
                    uint _S230 = decode2WindowStart_0((&kernelContext_1)->p_2, _S229);
                    uint _S231 = min(b_2 + _S66, _S229) - b_2;
                    float _S232 = acc_0[7U][int(0)] * (*(&kernelContext_1)->va_0)[vi_10];
                    float _S233 = acc_0[7U][int(1)] * (*(&kernelContext_1)->va_0)[vi_10];
                    j_0 = max(b_2, _S230) - b_2;
                    a0_0 = _S232;
                    a1_0 = _S233;
                    for(;;)
                    {
                        if(j_0 < _S231)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_7 = (*(&kernelContext_1)->ss_0)[vi_10 * 32U + j_0];
                        uint _S234 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S235 = (&kernelContext_1)->v_0+(_S234 + _S225);
                        float _S236 = fma(pj_7, attnLo_0(*_S235), a0_0);
                        float _S237 = fma(pj_7, attnHi_0(*_S235), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S236;
                        a1_0 = _S237;
                    }
                    acc_0[7U][int(0)] = a0_0;
                    acc_0[7U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S238 = decode2AccBase_0((&kernelContext_1)->p_2);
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
                uint _S239 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S240 = simd_0 / hpk_0;
                uint row_6 = _S239 + _S240;
                uint _S241 = decode2Keys_0((&kernelContext_1)->p_2, row_6);
                if(start_0 >= _S241)
                {
                    break;
                }
                uint _S242 = simd_0 % hpk_0;
                uint _S243 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S28 + _S242, part_1);
                uint _S244 = 2U * _S243;
                *((&kernelContext_1)->partials_0+_S244) = m_0[0U];
                *((&kernelContext_1)->partials_0+(_S244 + 1U)) = l_0[0U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_11 = simd_0 + 16U;
                if(vi_11 >= vectors_0)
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
                uint _S245 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S246 = vi_11 / hpk_0;
                uint row_7 = _S245 + _S246;
                uint _S247 = decode2Keys_0((&kernelContext_1)->p_2, row_7);
                if(start_0 >= _S247)
                {
                    break;
                }
                uint _S248 = vi_11 % hpk_0;
                uint _S249 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S28 + _S248, part_1);
                uint _S250 = 2U * _S249;
                *((&kernelContext_1)->partials_0+_S250) = m_0[1U];
                *((&kernelContext_1)->partials_0+(_S250 + 1U)) = l_0[1U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_12 = simd_0 + 32U;
                if(vi_12 >= vectors_0)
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
                uint _S251 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S252 = vi_12 / hpk_0;
                uint row_8 = _S251 + _S252;
                uint _S253 = decode2Keys_0((&kernelContext_1)->p_2, row_8);
                if(start_0 >= _S253)
                {
                    break;
                }
                uint _S254 = vi_12 % hpk_0;
                uint _S255 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S28 + _S254, part_1);
                uint _S256 = 2U * _S255;
                *((&kernelContext_1)->partials_0+_S256) = m_0[2U];
                *((&kernelContext_1)->partials_0+(_S256 + 1U)) = l_0[2U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_13 = simd_0 + 48U;
                if(vi_13 >= vectors_0)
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
                uint _S257 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S258 = vi_13 / hpk_0;
                uint row_9 = _S257 + _S258;
                uint _S259 = decode2Keys_0((&kernelContext_1)->p_2, row_9);
                if(start_0 >= _S259)
                {
                    break;
                }
                uint _S260 = vi_13 % hpk_0;
                uint _S261 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S28 + _S260, part_1);
                uint _S262 = 2U * _S261;
                *((&kernelContext_1)->partials_0+_S262) = m_0[3U];
                *((&kernelContext_1)->partials_0+(_S262 + 1U)) = l_0[3U];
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
                uint vi_14 = t_0 / 64U;
                uint w_2 = t_0 % 64U;
                if(vi_14 >= vectors_0)
                {
                    break;
                }
                uint _S263 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S264 = vi_14 / hpk_0;
                uint row_10 = _S263 + _S264;
                uint _S265 = decode2Keys_0((&kernelContext_1)->p_2, row_10);
                if(start_0 >= _S265)
                {
                    break;
                }
                uint _S266 = vi_14 % hpk_0;
                uint _S267 = decode2Partial_0((&kernelContext_1)->p_2, row_10, _S28 + _S266, part_1);
                uint _S268 = _S238 + _S267 * 128U + 2U * w_2;
                *((&kernelContext_1)->partials_0+_S268) = acc_0[0U][int(0)];
                *((&kernelContext_1)->partials_0+(_S268 + 1U)) = acc_0[0U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_7 = t_0 + 512U;
                uint vi_15 = e_7 / 64U;
                uint w_3 = e_7 % 64U;
                if(vi_15 >= vectors_0)
                {
                    break;
                }
                uint _S269 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S270 = vi_15 / hpk_0;
                uint row_11 = _S269 + _S270;
                uint _S271 = decode2Keys_0((&kernelContext_1)->p_2, row_11);
                if(start_0 >= _S271)
                {
                    break;
                }
                uint _S272 = vi_15 % hpk_0;
                uint _S273 = decode2Partial_0((&kernelContext_1)->p_2, row_11, _S28 + _S272, part_1);
                uint _S274 = _S238 + _S273 * 128U + 2U * w_3;
                *((&kernelContext_1)->partials_0+_S274) = acc_0[1U][int(0)];
                *((&kernelContext_1)->partials_0+(_S274 + 1U)) = acc_0[1U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_8 = t_0 + 1024U;
                uint vi_16 = e_8 / 64U;
                uint w_4 = e_8 % 64U;
                if(vi_16 >= vectors_0)
                {
                    break;
                }
                uint _S275 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S276 = vi_16 / hpk_0;
                uint row_12 = _S275 + _S276;
                uint _S277 = decode2Keys_0((&kernelContext_1)->p_2, row_12);
                if(start_0 >= _S277)
                {
                    break;
                }
                uint _S278 = vi_16 % hpk_0;
                uint _S279 = decode2Partial_0((&kernelContext_1)->p_2, row_12, _S28 + _S278, part_1);
                uint _S280 = _S238 + _S279 * 128U + 2U * w_4;
                *((&kernelContext_1)->partials_0+_S280) = acc_0[2U][int(0)];
                *((&kernelContext_1)->partials_0+(_S280 + 1U)) = acc_0[2U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_9 = t_0 + 1536U;
                uint vi_17 = e_9 / 64U;
                uint w_5 = e_9 % 64U;
                if(vi_17 >= vectors_0)
                {
                    break;
                }
                uint _S281 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S282 = vi_17 / hpk_0;
                uint row_13 = _S281 + _S282;
                uint _S283 = decode2Keys_0((&kernelContext_1)->p_2, row_13);
                if(start_0 >= _S283)
                {
                    break;
                }
                uint _S284 = vi_17 % hpk_0;
                uint _S285 = decode2Partial_0((&kernelContext_1)->p_2, row_13, _S28 + _S284, part_1);
                uint _S286 = _S238 + _S285 * 128U + 2U * w_5;
                *((&kernelContext_1)->partials_0+_S286) = acc_0[3U][int(0)];
                *((&kernelContext_1)->partials_0+(_S286 + 1U)) = acc_0[3U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_10 = t_0 + 2048U;
                uint vi_18 = e_10 / 64U;
                uint w_6 = e_10 % 64U;
                if(vi_18 >= vectors_0)
                {
                    break;
                }
                uint _S287 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S288 = vi_18 / hpk_0;
                uint row_14 = _S287 + _S288;
                uint _S289 = decode2Keys_0((&kernelContext_1)->p_2, row_14);
                if(start_0 >= _S289)
                {
                    break;
                }
                uint _S290 = vi_18 % hpk_0;
                uint _S291 = decode2Partial_0((&kernelContext_1)->p_2, row_14, _S28 + _S290, part_1);
                uint _S292 = _S238 + _S291 * 128U + 2U * w_6;
                *((&kernelContext_1)->partials_0+_S292) = acc_0[4U][int(0)];
                *((&kernelContext_1)->partials_0+(_S292 + 1U)) = acc_0[4U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_11 = t_0 + 2560U;
                uint vi_19 = e_11 / 64U;
                uint w_7 = e_11 % 64U;
                if(vi_19 >= vectors_0)
                {
                    break;
                }
                uint _S293 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S294 = vi_19 / hpk_0;
                uint row_15 = _S293 + _S294;
                uint _S295 = decode2Keys_0((&kernelContext_1)->p_2, row_15);
                if(start_0 >= _S295)
                {
                    break;
                }
                uint _S296 = vi_19 % hpk_0;
                uint _S297 = decode2Partial_0((&kernelContext_1)->p_2, row_15, _S28 + _S296, part_1);
                uint _S298 = _S238 + _S297 * 128U + 2U * w_7;
                *((&kernelContext_1)->partials_0+_S298) = acc_0[5U][int(0)];
                *((&kernelContext_1)->partials_0+(_S298 + 1U)) = acc_0[5U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_12 = t_0 + 3072U;
                uint vi_20 = e_12 / 64U;
                uint w_8 = e_12 % 64U;
                if(vi_20 >= vectors_0)
                {
                    break;
                }
                uint _S299 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S300 = vi_20 / hpk_0;
                uint row_16 = _S299 + _S300;
                uint _S301 = decode2Keys_0((&kernelContext_1)->p_2, row_16);
                if(start_0 >= _S301)
                {
                    break;
                }
                uint _S302 = vi_20 % hpk_0;
                uint _S303 = decode2Partial_0((&kernelContext_1)->p_2, row_16, _S28 + _S302, part_1);
                uint _S304 = _S238 + _S303 * 128U + 2U * w_8;
                *((&kernelContext_1)->partials_0+_S304) = acc_0[6U][int(0)];
                *((&kernelContext_1)->partials_0+(_S304 + 1U)) = acc_0[6U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_13 = t_0 + 3584U;
                uint vi_21 = e_13 / 64U;
                uint w_9 = e_13 % 64U;
                if(vi_21 >= vectors_0)
                {
                    break;
                }
                uint _S305 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S306 = vi_21 / hpk_0;
                uint row_17 = _S305 + _S306;
                uint _S307 = decode2Keys_0((&kernelContext_1)->p_2, row_17);
                if(start_0 >= _S307)
                {
                    break;
                }
                uint _S308 = vi_21 % hpk_0;
                uint _S309 = decode2Partial_0((&kernelContext_1)->p_2, row_17, _S28 + _S308, part_1);
                uint _S310 = _S238 + _S309 * 128U + 2U * w_9;
                *((&kernelContext_1)->partials_0+_S310) = acc_0[7U][int(0)];
                *((&kernelContext_1)->partials_0+(_S310 + 1U)) = acc_0[7U][int(1)];
                break;
            }
            break;
        }
        break;
    }
    return;
}

