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
    return (_S5 + _S6) * 128U;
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

[[kernel]] void attn_decode2p_256_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    thread array<array<float, int(8)>, int(4)> qv_0;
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
    uint _S33 = _S12 * 4U;
    uint device* _S34 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S33);
    qv_0[0U][0U] = attnLo_0(*_S34);
    qv_0[0U][1U] = attnHi_0(*_S34);
    uint device* _S35 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S33 + 1U);
    qv_0[0U][2U] = attnLo_0(*_S35);
    qv_0[0U][3U] = attnHi_0(*_S35);
    uint device* _S36 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S33 + 2U);
    qv_0[0U][4U] = attnLo_0(*_S36);
    qv_0[0U][5U] = attnHi_0(*_S36);
    uint device* _S37 = (&kernelContext_1)->q_0+((_S30 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S33 + 3U);
    qv_0[0U][6U] = attnLo_0(*_S37);
    qv_0[0U][7U] = attnHi_0(*_S37);
    uint _S38 = _S23 + 1U;
    uint _S39 = min(_S38, _S24);
    uint _S40 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S41 = _S39 / hpk_0;
    uint row_3 = _S40 + _S41;
    uint _S42 = _S39 % hpk_0;
    uint _S43 = _S28 + _S42;
    uint _S44 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S44;
    uint _S45 = decode2WindowStart_0((&kernelContext_1)->p_2, _S44);
    vw_0[1U] = _S45;
    uint device* _S46 = (&kernelContext_1)->q_0+((_S43 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S33);
    qv_0[1U][0U] = attnLo_0(*_S46);
    qv_0[1U][1U] = attnHi_0(*_S46);
    uint device* _S47 = (&kernelContext_1)->q_0+((_S43 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S33 + 1U);
    qv_0[1U][2U] = attnLo_0(*_S47);
    qv_0[1U][3U] = attnHi_0(*_S47);
    uint device* _S48 = (&kernelContext_1)->q_0+((_S43 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S33 + 2U);
    qv_0[1U][4U] = attnLo_0(*_S48);
    qv_0[1U][5U] = attnHi_0(*_S48);
    uint device* _S49 = (&kernelContext_1)->q_0+((_S43 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S33 + 3U);
    qv_0[1U][6U] = attnLo_0(*_S49);
    qv_0[1U][7U] = attnHi_0(*_S49);
    uint _S50 = _S23 + 2U;
    uint _S51 = min(_S50, _S24);
    uint _S52 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S53 = _S51 / hpk_0;
    uint row_4 = _S52 + _S53;
    uint _S54 = _S51 % hpk_0;
    uint _S55 = _S28 + _S54;
    uint _S56 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S56;
    uint _S57 = decode2WindowStart_0((&kernelContext_1)->p_2, _S56);
    vw_0[2U] = _S57;
    uint device* _S58 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S33);
    qv_0[2U][0U] = attnLo_0(*_S58);
    qv_0[2U][1U] = attnHi_0(*_S58);
    uint device* _S59 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S33 + 1U);
    qv_0[2U][2U] = attnLo_0(*_S59);
    qv_0[2U][3U] = attnHi_0(*_S59);
    uint device* _S60 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S33 + 2U);
    qv_0[2U][4U] = attnLo_0(*_S60);
    qv_0[2U][5U] = attnHi_0(*_S60);
    uint device* _S61 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S33 + 3U);
    qv_0[2U][6U] = attnLo_0(*_S61);
    qv_0[2U][7U] = attnHi_0(*_S61);
    uint _S62 = _S23 + 3U;
    uint _S63 = min(_S62, _S24);
    uint _S64 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S65 = _S63 / hpk_0;
    uint row_5 = _S64 + _S65;
    uint _S66 = _S63 % hpk_0;
    uint _S67 = _S28 + _S66;
    uint _S68 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S68;
    uint _S69 = decode2WindowStart_0((&kernelContext_1)->p_2, _S68);
    vw_0[3U] = _S69;
    uint device* _S70 = (&kernelContext_1)->q_0+((_S67 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S33);
    qv_0[3U][0U] = attnLo_0(*_S70);
    qv_0[3U][1U] = attnHi_0(*_S70);
    uint device* _S71 = (&kernelContext_1)->q_0+((_S67 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S33 + 1U);
    qv_0[3U][2U] = attnLo_0(*_S71);
    qv_0[3U][3U] = attnHi_0(*_S71);
    uint device* _S72 = (&kernelContext_1)->q_0+((_S67 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S33 + 2U);
    qv_0[3U][4U] = attnLo_0(*_S72);
    qv_0[3U][5U] = attnHi_0(*_S72);
    uint device* _S73 = (&kernelContext_1)->q_0+((_S67 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S33 + 3U);
    qv_0[3U][6U] = attnLo_0(*_S73);
    qv_0[3U][7U] = attnHi_0(*_S73);
    thread array<array<float, int(2)>, int(16)> acc_0;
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
    acc_0[8U][int(0)] = 0.0;
    acc_0[8U][int(1)] = 0.0;
    acc_0[9U][int(0)] = 0.0;
    acc_0[9U][int(1)] = 0.0;
    acc_0[10U][int(0)] = 0.0;
    acc_0[10U][int(1)] = 0.0;
    acc_0[11U][int(0)] = 0.0;
    acc_0[11U][int(1)] = 0.0;
    acc_0[12U][int(0)] = 0.0;
    acc_0[12U][int(1)] = 0.0;
    acc_0[13U][int(0)] = 0.0;
    acc_0[13U][int(1)] = 0.0;
    acc_0[14U][int(0)] = 0.0;
    acc_0[14U][int(1)] = 0.0;
    acc_0[15U][int(0)] = 0.0;
    acc_0[15U][int(1)] = 0.0;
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
        uint _S74 = min(32U, _S15 - b_2);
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
                thread array<float, int(8)> kf_1;
                kf_1[0U] = 0.0;
                kf_1[1U] = 0.0;
                kf_1[2U] = 0.0;
                kf_1[3U] = 0.0;
                kf_1[4U] = 0.0;
                kf_1[5U] = 0.0;
                kf_1[6U] = 0.0;
                kf_1[7U] = 0.0;
                bool _S75 = j_1 < _S74;
                if(_S75)
                {
                    uint _S76 = kvRow_0(_S13, key_1, &kernelContext_1);
                    uint _S77 = _S76 + _S33;
                    uint device* _S78 = (&kernelContext_1)->k_0+_S77;
                    kf_1[0U] = attnLo_0(*_S78);
                    kf_1[1U] = attnHi_0(*_S78);
                    uint device* _S79 = (&kernelContext_1)->k_0+(_S77 + 1U);
                    kf_1[2U] = attnLo_0(*_S79);
                    kf_1[3U] = attnHi_0(*_S79);
                    uint device* _S80 = (&kernelContext_1)->k_0+(_S77 + 2U);
                    kf_1[4U] = attnLo_0(*_S80);
                    kf_1[5U] = attnHi_0(*_S80);
                    uint device* _S81 = (&kernelContext_1)->k_0+(_S77 + 3U);
                    kf_1[6U] = attnLo_0(*_S81);
                    kf_1[7U] = attnHi_0(*_S81);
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
                            float a_2 = fma(qv_0[0U][7U], kf_1[7U], fma(qv_0[0U][6U], kf_1[6U], fma(qv_0[0U][5U], kf_1[5U], fma(qv_0[0U][4U], kf_1[4U], fma(qv_0[0U][3U], kf_1[3U], fma(qv_0[0U][2U], kf_1[2U], fma(qv_0[0U][1U], kf_1[1U], fma(qv_0[0U][0U], kf_1[0U], 0.0))))))));
                            float _S82 = (simd_shuffle((a_2), ushort((int(_S12 ^ 16U)))));
                            float a_3 = a_2 + _S82;
                            float _S83 = (simd_shuffle((a_3), ushort((int(_S12 ^ 8U)))));
                            float a_4 = a_3 + _S83;
                            float _S84 = (simd_shuffle((a_4), ushort((int(_S12 ^ 4U)))));
                            float a_5 = a_4 + _S84;
                            float _S85 = (simd_shuffle((a_5), ushort((int(_S12 ^ 2U)))));
                            float a_6 = a_5 + _S85;
                            float _S86 = (simd_shuffle((a_6), ushort((int(_S12 ^ 1U)))));
                            float a_7 = a_6 + _S86;
                            if(_S75)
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
                            if(_S38 >= vectors_0)
                            {
                                break;
                            }
                            float a_8 = fma(qv_0[1U][7U], kf_1[7U], fma(qv_0[1U][6U], kf_1[6U], fma(qv_0[1U][5U], kf_1[5U], fma(qv_0[1U][4U], kf_1[4U], fma(qv_0[1U][3U], kf_1[3U], fma(qv_0[1U][2U], kf_1[2U], fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0))))))));
                            float _S87 = (simd_shuffle((a_8), ushort((int(_S12 ^ 16U)))));
                            float a_9 = a_8 + _S87;
                            float _S88 = (simd_shuffle((a_9), ushort((int(_S12 ^ 8U)))));
                            float a_10 = a_9 + _S88;
                            float _S89 = (simd_shuffle((a_10), ushort((int(_S12 ^ 4U)))));
                            float a_11 = a_10 + _S89;
                            float _S90 = (simd_shuffle((a_11), ushort((int(_S12 ^ 2U)))));
                            float a_12 = a_11 + _S90;
                            float _S91 = (simd_shuffle((a_12), ushort((int(_S12 ^ 1U)))));
                            float a_13 = a_12 + _S91;
                            if(_S75)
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
                                (*(&kernelContext_1)->ss_0)[_S38 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S50 >= vectors_0)
                            {
                                break;
                            }
                            float a_14 = fma(qv_0[2U][7U], kf_1[7U], fma(qv_0[2U][6U], kf_1[6U], fma(qv_0[2U][5U], kf_1[5U], fma(qv_0[2U][4U], kf_1[4U], fma(qv_0[2U][3U], kf_1[3U], fma(qv_0[2U][2U], kf_1[2U], fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0))))))));
                            float _S92 = (simd_shuffle((a_14), ushort((int(_S12 ^ 16U)))));
                            float a_15 = a_14 + _S92;
                            float _S93 = (simd_shuffle((a_15), ushort((int(_S12 ^ 8U)))));
                            float a_16 = a_15 + _S93;
                            float _S94 = (simd_shuffle((a_16), ushort((int(_S12 ^ 4U)))));
                            float a_17 = a_16 + _S94;
                            float _S95 = (simd_shuffle((a_17), ushort((int(_S12 ^ 2U)))));
                            float a_18 = a_17 + _S95;
                            float _S96 = (simd_shuffle((a_18), ushort((int(_S12 ^ 1U)))));
                            float a_19 = a_18 + _S96;
                            if(_S75)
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
                                (*(&kernelContext_1)->ss_0)[_S50 * 32U + j_1] = a0_0;
                            }
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(_S62 >= vectors_0)
                            {
                                break;
                            }
                            float a_20 = fma(qv_0[3U][7U], kf_1[7U], fma(qv_0[3U][6U], kf_1[6U], fma(qv_0[3U][5U], kf_1[5U], fma(qv_0[3U][4U], kf_1[4U], fma(qv_0[3U][3U], kf_1[3U], fma(qv_0[3U][2U], kf_1[2U], fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0))))))));
                            float _S97 = (simd_shuffle((a_20), ushort((int(_S12 ^ 16U)))));
                            float a_21 = a_20 + _S97;
                            float _S98 = (simd_shuffle((a_21), ushort((int(_S12 ^ 8U)))));
                            float a_22 = a_21 + _S98;
                            float _S99 = (simd_shuffle((a_22), ushort((int(_S12 ^ 4U)))));
                            float a_23 = a_22 + _S99;
                            float _S100 = (simd_shuffle((a_23), ushort((int(_S12 ^ 2U)))));
                            float a_24 = a_23 + _S100;
                            float _S101 = (simd_shuffle((a_24), ushort((int(_S12 ^ 1U)))));
                            float a_25 = a_24 + _S101;
                            if(_S75)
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
                                (*(&kernelContext_1)->ss_0)[_S62 * 32U + j_1] = a0_0;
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
                    uint _S102 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S103 = simd_0 / hpk_0;
                    uint _S104 = decode2Keys_0((&kernelContext_1)->p_2, _S102 + _S103);
                    uint _S105 = decode2WindowStart_0((&kernelContext_1)->p_2, _S104);
                    uint _S106 = max(b_2, _S105);
                    uint _S107 = min(b_2 + _S74, _S104);
                    if(_S106 >= _S107)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[simd_0] = 0U;
                        }
                        break;
                    }
                    float s_0 = (*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12];
                    float _S108 = simd_max((*(&kernelContext_1)->ss_0)[simd_0 * 32U + _S12]);
                    float _S109 = max(m_0[0U], _S108);
                    if((m_0[0U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[0U] - _S109);
                    }
                    if(s_0 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_0 - _S109);
                    }
                    float _S110 = l_0[0U] * a0_0;
                    j_0 = _S106 - b_2;
                    ll_0 = _S110;
                    for(;;)
                    {
                        if(j_0 < (_S107 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S111 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S112 = ll_0 + _S111;
                        j_0 = j_0 + 1U;
                        ll_0 = _S112;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S109;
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
                    uint _S113 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S114 = vi_0 / hpk_0;
                    uint _S115 = decode2Keys_0((&kernelContext_1)->p_2, _S113 + _S114);
                    uint _S116 = decode2WindowStart_0((&kernelContext_1)->p_2, _S115);
                    uint _S117 = max(b_2, _S116);
                    uint _S118 = min(b_2 + _S74, _S115);
                    if(_S117 >= _S118)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_0] = 0U;
                        }
                        break;
                    }
                    float s_1 = (*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12];
                    float _S119 = simd_max((*(&kernelContext_1)->ss_0)[vi_0 * 32U + _S12]);
                    float _S120 = max(m_0[1U], _S119);
                    if((m_0[1U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[1U] - _S120);
                    }
                    if(s_1 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_1 - _S120);
                    }
                    float _S121 = l_0[1U] * a0_0;
                    j_0 = _S117 - b_2;
                    ll_0 = _S121;
                    for(;;)
                    {
                        if(j_0 < (_S118 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S122 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S123 = ll_0 + _S122;
                        j_0 = j_0 + 1U;
                        ll_0 = _S123;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S120;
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
                    uint _S124 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S125 = vi_1 / hpk_0;
                    uint _S126 = decode2Keys_0((&kernelContext_1)->p_2, _S124 + _S125);
                    uint _S127 = decode2WindowStart_0((&kernelContext_1)->p_2, _S126);
                    uint _S128 = max(b_2, _S127);
                    uint _S129 = min(b_2 + _S74, _S126);
                    if(_S128 >= _S129)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_1] = 0U;
                        }
                        break;
                    }
                    float s_2 = (*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12];
                    float _S130 = simd_max((*(&kernelContext_1)->ss_0)[vi_1 * 32U + _S12]);
                    float _S131 = max(m_0[2U], _S130);
                    if((m_0[2U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[2U] - _S131);
                    }
                    if(s_2 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_2 - _S131);
                    }
                    float _S132 = l_0[2U] * a0_0;
                    j_0 = _S128 - b_2;
                    ll_0 = _S132;
                    for(;;)
                    {
                        if(j_0 < (_S129 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S133 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S134 = ll_0 + _S133;
                        j_0 = j_0 + 1U;
                        ll_0 = _S134;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S131;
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
                    uint _S135 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S136 = vi_2 / hpk_0;
                    uint _S137 = decode2Keys_0((&kernelContext_1)->p_2, _S135 + _S136);
                    uint _S138 = decode2WindowStart_0((&kernelContext_1)->p_2, _S137);
                    uint _S139 = max(b_2, _S138);
                    uint _S140 = min(b_2 + _S74, _S137);
                    if(_S139 >= _S140)
                    {
                        if(_S12 == 0U)
                        {
                            (*(&kernelContext_1)->vact_0)[vi_2] = 0U;
                        }
                        break;
                    }
                    float s_3 = (*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12];
                    float _S141 = simd_max((*(&kernelContext_1)->ss_0)[vi_2 * 32U + _S12]);
                    float _S142 = max(m_0[3U], _S141);
                    if((m_0[3U]) == _S16)
                    {
                        a0_0 = 0.0;
                    }
                    else
                    {
                        a0_0 = attentionExp_0(m_0[3U] - _S142);
                    }
                    if(s_3 == _S16)
                    {
                        a1_0 = 0.0;
                    }
                    else
                    {
                        a1_0 = attentionExp_0(s_3 - _S142);
                    }
                    float _S143 = l_0[3U] * a0_0;
                    j_0 = _S139 - b_2;
                    ll_0 = _S143;
                    for(;;)
                    {
                        if(j_0 < (_S140 - b_2))
                        {
                        }
                        else
                        {
                            break;
                        }
                        float _S144 = (simd_shuffle((a1_0), ushort((int(j_0)))));
                        float _S145 = ll_0 + _S144;
                        j_0 = j_0 + 1U;
                        ll_0 = _S145;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S142;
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
                    uint vi_3 = t_0 / 128U;
                    uint _S146 = t_0 % 128U;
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
                    uint _S147 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S148 = vi_3 / hpk_0;
                    uint _S149 = decode2Keys_0((&kernelContext_1)->p_2, _S147 + _S148);
                    uint _S150 = decode2WindowStart_0((&kernelContext_1)->p_2, _S149);
                    uint _S151 = min(b_2 + _S74, _S149) - b_2;
                    float _S152 = acc_0[0U][int(0)] * (*(&kernelContext_1)->va_0)[vi_3];
                    float _S153 = acc_0[0U][int(1)] * (*(&kernelContext_1)->va_0)[vi_3];
                    j_0 = max(b_2, _S150) - b_2;
                    a0_0 = _S152;
                    a1_0 = _S153;
                    for(;;)
                    {
                        if(j_0 < _S151)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (*(&kernelContext_1)->ss_0)[vi_3 * 32U + j_0];
                        uint _S154 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S155 = (&kernelContext_1)->v_0+(_S154 + _S146);
                        float _S156 = fma(pj_0, attnLo_0(*_S155), a0_0);
                        float _S157 = fma(pj_0, attnHi_0(*_S155), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S156;
                        a1_0 = _S157;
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
                    uint vi_4 = e_0 / 128U;
                    uint _S158 = e_0 % 128U;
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
                    uint _S159 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S160 = vi_4 / hpk_0;
                    uint _S161 = decode2Keys_0((&kernelContext_1)->p_2, _S159 + _S160);
                    uint _S162 = decode2WindowStart_0((&kernelContext_1)->p_2, _S161);
                    uint _S163 = min(b_2 + _S74, _S161) - b_2;
                    float _S164 = acc_0[1U][int(0)] * (*(&kernelContext_1)->va_0)[vi_4];
                    float _S165 = acc_0[1U][int(1)] * (*(&kernelContext_1)->va_0)[vi_4];
                    j_0 = max(b_2, _S162) - b_2;
                    a0_0 = _S164;
                    a1_0 = _S165;
                    for(;;)
                    {
                        if(j_0 < _S163)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (*(&kernelContext_1)->ss_0)[vi_4 * 32U + j_0];
                        uint _S166 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S167 = (&kernelContext_1)->v_0+(_S166 + _S158);
                        float _S168 = fma(pj_1, attnLo_0(*_S167), a0_0);
                        float _S169 = fma(pj_1, attnHi_0(*_S167), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S168;
                        a1_0 = _S169;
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
                    uint vi_5 = e_1 / 128U;
                    uint _S170 = e_1 % 128U;
                    bool _S171;
                    if(vi_5 >= vectors_0)
                    {
                        _S171 = true;
                    }
                    else
                    {
                        _S171 = ((*(&kernelContext_1)->vact_0)[vi_5]) == 0U;
                    }
                    if(_S171)
                    {
                        break;
                    }
                    uint _S172 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S173 = vi_5 / hpk_0;
                    uint _S174 = decode2Keys_0((&kernelContext_1)->p_2, _S172 + _S173);
                    uint _S175 = decode2WindowStart_0((&kernelContext_1)->p_2, _S174);
                    uint _S176 = min(b_2 + _S74, _S174) - b_2;
                    float _S177 = acc_0[2U][int(0)] * (*(&kernelContext_1)->va_0)[vi_5];
                    float _S178 = acc_0[2U][int(1)] * (*(&kernelContext_1)->va_0)[vi_5];
                    j_0 = max(b_2, _S175) - b_2;
                    a0_0 = _S177;
                    a1_0 = _S178;
                    for(;;)
                    {
                        if(j_0 < _S176)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (*(&kernelContext_1)->ss_0)[vi_5 * 32U + j_0];
                        uint _S179 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S180 = (&kernelContext_1)->v_0+(_S179 + _S170);
                        float _S181 = fma(pj_2, attnLo_0(*_S180), a0_0);
                        float _S182 = fma(pj_2, attnHi_0(*_S180), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S181;
                        a1_0 = _S182;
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
                    uint vi_6 = e_2 / 128U;
                    uint _S183 = e_2 % 128U;
                    bool _S184;
                    if(vi_6 >= vectors_0)
                    {
                        _S184 = true;
                    }
                    else
                    {
                        _S184 = ((*(&kernelContext_1)->vact_0)[vi_6]) == 0U;
                    }
                    if(_S184)
                    {
                        break;
                    }
                    uint _S185 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S186 = vi_6 / hpk_0;
                    uint _S187 = decode2Keys_0((&kernelContext_1)->p_2, _S185 + _S186);
                    uint _S188 = decode2WindowStart_0((&kernelContext_1)->p_2, _S187);
                    uint _S189 = min(b_2 + _S74, _S187) - b_2;
                    float _S190 = acc_0[3U][int(0)] * (*(&kernelContext_1)->va_0)[vi_6];
                    float _S191 = acc_0[3U][int(1)] * (*(&kernelContext_1)->va_0)[vi_6];
                    j_0 = max(b_2, _S188) - b_2;
                    a0_0 = _S190;
                    a1_0 = _S191;
                    for(;;)
                    {
                        if(j_0 < _S189)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (*(&kernelContext_1)->ss_0)[vi_6 * 32U + j_0];
                        uint _S192 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S193 = (&kernelContext_1)->v_0+(_S192 + _S183);
                        float _S194 = fma(pj_3, attnLo_0(*_S193), a0_0);
                        float _S195 = fma(pj_3, attnHi_0(*_S193), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S194;
                        a1_0 = _S195;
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
                    uint vi_7 = e_3 / 128U;
                    uint _S196 = e_3 % 128U;
                    bool _S197;
                    if(vi_7 >= vectors_0)
                    {
                        _S197 = true;
                    }
                    else
                    {
                        _S197 = ((*(&kernelContext_1)->vact_0)[vi_7]) == 0U;
                    }
                    if(_S197)
                    {
                        break;
                    }
                    uint _S198 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S199 = vi_7 / hpk_0;
                    uint _S200 = decode2Keys_0((&kernelContext_1)->p_2, _S198 + _S199);
                    uint _S201 = decode2WindowStart_0((&kernelContext_1)->p_2, _S200);
                    uint _S202 = min(b_2 + _S74, _S200) - b_2;
                    float _S203 = acc_0[4U][int(0)] * (*(&kernelContext_1)->va_0)[vi_7];
                    float _S204 = acc_0[4U][int(1)] * (*(&kernelContext_1)->va_0)[vi_7];
                    j_0 = max(b_2, _S201) - b_2;
                    a0_0 = _S203;
                    a1_0 = _S204;
                    for(;;)
                    {
                        if(j_0 < _S202)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_4 = (*(&kernelContext_1)->ss_0)[vi_7 * 32U + j_0];
                        uint _S205 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S206 = (&kernelContext_1)->v_0+(_S205 + _S196);
                        float _S207 = fma(pj_4, attnLo_0(*_S206), a0_0);
                        float _S208 = fma(pj_4, attnHi_0(*_S206), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S207;
                        a1_0 = _S208;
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
                    uint vi_8 = e_4 / 128U;
                    uint _S209 = e_4 % 128U;
                    bool _S210;
                    if(vi_8 >= vectors_0)
                    {
                        _S210 = true;
                    }
                    else
                    {
                        _S210 = ((*(&kernelContext_1)->vact_0)[vi_8]) == 0U;
                    }
                    if(_S210)
                    {
                        break;
                    }
                    uint _S211 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S212 = vi_8 / hpk_0;
                    uint _S213 = decode2Keys_0((&kernelContext_1)->p_2, _S211 + _S212);
                    uint _S214 = decode2WindowStart_0((&kernelContext_1)->p_2, _S213);
                    uint _S215 = min(b_2 + _S74, _S213) - b_2;
                    float _S216 = acc_0[5U][int(0)] * (*(&kernelContext_1)->va_0)[vi_8];
                    float _S217 = acc_0[5U][int(1)] * (*(&kernelContext_1)->va_0)[vi_8];
                    j_0 = max(b_2, _S214) - b_2;
                    a0_0 = _S216;
                    a1_0 = _S217;
                    for(;;)
                    {
                        if(j_0 < _S215)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_5 = (*(&kernelContext_1)->ss_0)[vi_8 * 32U + j_0];
                        uint _S218 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S219 = (&kernelContext_1)->v_0+(_S218 + _S209);
                        float _S220 = fma(pj_5, attnLo_0(*_S219), a0_0);
                        float _S221 = fma(pj_5, attnHi_0(*_S219), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S220;
                        a1_0 = _S221;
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
                    uint vi_9 = e_5 / 128U;
                    uint _S222 = e_5 % 128U;
                    bool _S223;
                    if(vi_9 >= vectors_0)
                    {
                        _S223 = true;
                    }
                    else
                    {
                        _S223 = ((*(&kernelContext_1)->vact_0)[vi_9]) == 0U;
                    }
                    if(_S223)
                    {
                        break;
                    }
                    uint _S224 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S225 = vi_9 / hpk_0;
                    uint _S226 = decode2Keys_0((&kernelContext_1)->p_2, _S224 + _S225);
                    uint _S227 = decode2WindowStart_0((&kernelContext_1)->p_2, _S226);
                    uint _S228 = min(b_2 + _S74, _S226) - b_2;
                    float _S229 = acc_0[6U][int(0)] * (*(&kernelContext_1)->va_0)[vi_9];
                    float _S230 = acc_0[6U][int(1)] * (*(&kernelContext_1)->va_0)[vi_9];
                    j_0 = max(b_2, _S227) - b_2;
                    a0_0 = _S229;
                    a1_0 = _S230;
                    for(;;)
                    {
                        if(j_0 < _S228)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_6 = (*(&kernelContext_1)->ss_0)[vi_9 * 32U + j_0];
                        uint _S231 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S232 = (&kernelContext_1)->v_0+(_S231 + _S222);
                        float _S233 = fma(pj_6, attnLo_0(*_S232), a0_0);
                        float _S234 = fma(pj_6, attnHi_0(*_S232), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S233;
                        a1_0 = _S234;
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
                    uint vi_10 = e_6 / 128U;
                    uint _S235 = e_6 % 128U;
                    bool _S236;
                    if(vi_10 >= vectors_0)
                    {
                        _S236 = true;
                    }
                    else
                    {
                        _S236 = ((*(&kernelContext_1)->vact_0)[vi_10]) == 0U;
                    }
                    if(_S236)
                    {
                        break;
                    }
                    uint _S237 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S238 = vi_10 / hpk_0;
                    uint _S239 = decode2Keys_0((&kernelContext_1)->p_2, _S237 + _S238);
                    uint _S240 = decode2WindowStart_0((&kernelContext_1)->p_2, _S239);
                    uint _S241 = min(b_2 + _S74, _S239) - b_2;
                    float _S242 = acc_0[7U][int(0)] * (*(&kernelContext_1)->va_0)[vi_10];
                    float _S243 = acc_0[7U][int(1)] * (*(&kernelContext_1)->va_0)[vi_10];
                    j_0 = max(b_2, _S240) - b_2;
                    a0_0 = _S242;
                    a1_0 = _S243;
                    for(;;)
                    {
                        if(j_0 < _S241)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_7 = (*(&kernelContext_1)->ss_0)[vi_10 * 32U + j_0];
                        uint _S244 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S245 = (&kernelContext_1)->v_0+(_S244 + _S235);
                        float _S246 = fma(pj_7, attnLo_0(*_S245), a0_0);
                        float _S247 = fma(pj_7, attnHi_0(*_S245), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S246;
                        a1_0 = _S247;
                    }
                    acc_0[7U][int(0)] = a0_0;
                    acc_0[7U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_7 = t_0 + 4096U;
                    uint vi_11 = e_7 / 128U;
                    uint _S248 = e_7 % 128U;
                    bool _S249;
                    if(vi_11 >= vectors_0)
                    {
                        _S249 = true;
                    }
                    else
                    {
                        _S249 = ((*(&kernelContext_1)->vact_0)[vi_11]) == 0U;
                    }
                    if(_S249)
                    {
                        break;
                    }
                    uint _S250 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S251 = vi_11 / hpk_0;
                    uint _S252 = decode2Keys_0((&kernelContext_1)->p_2, _S250 + _S251);
                    uint _S253 = decode2WindowStart_0((&kernelContext_1)->p_2, _S252);
                    uint _S254 = min(b_2 + _S74, _S252) - b_2;
                    float _S255 = acc_0[8U][int(0)] * (*(&kernelContext_1)->va_0)[vi_11];
                    float _S256 = acc_0[8U][int(1)] * (*(&kernelContext_1)->va_0)[vi_11];
                    j_0 = max(b_2, _S253) - b_2;
                    a0_0 = _S255;
                    a1_0 = _S256;
                    for(;;)
                    {
                        if(j_0 < _S254)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_8 = (*(&kernelContext_1)->ss_0)[vi_11 * 32U + j_0];
                        uint _S257 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S258 = (&kernelContext_1)->v_0+(_S257 + _S248);
                        float _S259 = fma(pj_8, attnLo_0(*_S258), a0_0);
                        float _S260 = fma(pj_8, attnHi_0(*_S258), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S259;
                        a1_0 = _S260;
                    }
                    acc_0[8U][int(0)] = a0_0;
                    acc_0[8U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_8 = t_0 + 4608U;
                    uint vi_12 = e_8 / 128U;
                    uint _S261 = e_8 % 128U;
                    bool _S262;
                    if(vi_12 >= vectors_0)
                    {
                        _S262 = true;
                    }
                    else
                    {
                        _S262 = ((*(&kernelContext_1)->vact_0)[vi_12]) == 0U;
                    }
                    if(_S262)
                    {
                        break;
                    }
                    uint _S263 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S264 = vi_12 / hpk_0;
                    uint _S265 = decode2Keys_0((&kernelContext_1)->p_2, _S263 + _S264);
                    uint _S266 = decode2WindowStart_0((&kernelContext_1)->p_2, _S265);
                    uint _S267 = min(b_2 + _S74, _S265) - b_2;
                    float _S268 = acc_0[9U][int(0)] * (*(&kernelContext_1)->va_0)[vi_12];
                    float _S269 = acc_0[9U][int(1)] * (*(&kernelContext_1)->va_0)[vi_12];
                    j_0 = max(b_2, _S266) - b_2;
                    a0_0 = _S268;
                    a1_0 = _S269;
                    for(;;)
                    {
                        if(j_0 < _S267)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_9 = (*(&kernelContext_1)->ss_0)[vi_12 * 32U + j_0];
                        uint _S270 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S271 = (&kernelContext_1)->v_0+(_S270 + _S261);
                        float _S272 = fma(pj_9, attnLo_0(*_S271), a0_0);
                        float _S273 = fma(pj_9, attnHi_0(*_S271), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S272;
                        a1_0 = _S273;
                    }
                    acc_0[9U][int(0)] = a0_0;
                    acc_0[9U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_9 = t_0 + 5120U;
                    uint vi_13 = e_9 / 128U;
                    uint _S274 = e_9 % 128U;
                    bool _S275;
                    if(vi_13 >= vectors_0)
                    {
                        _S275 = true;
                    }
                    else
                    {
                        _S275 = ((*(&kernelContext_1)->vact_0)[vi_13]) == 0U;
                    }
                    if(_S275)
                    {
                        break;
                    }
                    uint _S276 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S277 = vi_13 / hpk_0;
                    uint _S278 = decode2Keys_0((&kernelContext_1)->p_2, _S276 + _S277);
                    uint _S279 = decode2WindowStart_0((&kernelContext_1)->p_2, _S278);
                    uint _S280 = min(b_2 + _S74, _S278) - b_2;
                    float _S281 = acc_0[10U][int(0)] * (*(&kernelContext_1)->va_0)[vi_13];
                    float _S282 = acc_0[10U][int(1)] * (*(&kernelContext_1)->va_0)[vi_13];
                    j_0 = max(b_2, _S279) - b_2;
                    a0_0 = _S281;
                    a1_0 = _S282;
                    for(;;)
                    {
                        if(j_0 < _S280)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_10 = (*(&kernelContext_1)->ss_0)[vi_13 * 32U + j_0];
                        uint _S283 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S284 = (&kernelContext_1)->v_0+(_S283 + _S274);
                        float _S285 = fma(pj_10, attnLo_0(*_S284), a0_0);
                        float _S286 = fma(pj_10, attnHi_0(*_S284), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S285;
                        a1_0 = _S286;
                    }
                    acc_0[10U][int(0)] = a0_0;
                    acc_0[10U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_10 = t_0 + 5632U;
                    uint vi_14 = e_10 / 128U;
                    uint _S287 = e_10 % 128U;
                    bool _S288;
                    if(vi_14 >= vectors_0)
                    {
                        _S288 = true;
                    }
                    else
                    {
                        _S288 = ((*(&kernelContext_1)->vact_0)[vi_14]) == 0U;
                    }
                    if(_S288)
                    {
                        break;
                    }
                    uint _S289 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S290 = vi_14 / hpk_0;
                    uint _S291 = decode2Keys_0((&kernelContext_1)->p_2, _S289 + _S290);
                    uint _S292 = decode2WindowStart_0((&kernelContext_1)->p_2, _S291);
                    uint _S293 = min(b_2 + _S74, _S291) - b_2;
                    float _S294 = acc_0[11U][int(0)] * (*(&kernelContext_1)->va_0)[vi_14];
                    float _S295 = acc_0[11U][int(1)] * (*(&kernelContext_1)->va_0)[vi_14];
                    j_0 = max(b_2, _S292) - b_2;
                    a0_0 = _S294;
                    a1_0 = _S295;
                    for(;;)
                    {
                        if(j_0 < _S293)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_11 = (*(&kernelContext_1)->ss_0)[vi_14 * 32U + j_0];
                        uint _S296 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S297 = (&kernelContext_1)->v_0+(_S296 + _S287);
                        float _S298 = fma(pj_11, attnLo_0(*_S297), a0_0);
                        float _S299 = fma(pj_11, attnHi_0(*_S297), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S298;
                        a1_0 = _S299;
                    }
                    acc_0[11U][int(0)] = a0_0;
                    acc_0[11U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_11 = t_0 + 6144U;
                    uint vi_15 = e_11 / 128U;
                    uint _S300 = e_11 % 128U;
                    bool _S301;
                    if(vi_15 >= vectors_0)
                    {
                        _S301 = true;
                    }
                    else
                    {
                        _S301 = ((*(&kernelContext_1)->vact_0)[vi_15]) == 0U;
                    }
                    if(_S301)
                    {
                        break;
                    }
                    uint _S302 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S303 = vi_15 / hpk_0;
                    uint _S304 = decode2Keys_0((&kernelContext_1)->p_2, _S302 + _S303);
                    uint _S305 = decode2WindowStart_0((&kernelContext_1)->p_2, _S304);
                    uint _S306 = min(b_2 + _S74, _S304) - b_2;
                    float _S307 = acc_0[12U][int(0)] * (*(&kernelContext_1)->va_0)[vi_15];
                    float _S308 = acc_0[12U][int(1)] * (*(&kernelContext_1)->va_0)[vi_15];
                    j_0 = max(b_2, _S305) - b_2;
                    a0_0 = _S307;
                    a1_0 = _S308;
                    for(;;)
                    {
                        if(j_0 < _S306)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_12 = (*(&kernelContext_1)->ss_0)[vi_15 * 32U + j_0];
                        uint _S309 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S310 = (&kernelContext_1)->v_0+(_S309 + _S300);
                        float _S311 = fma(pj_12, attnLo_0(*_S310), a0_0);
                        float _S312 = fma(pj_12, attnHi_0(*_S310), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S311;
                        a1_0 = _S312;
                    }
                    acc_0[12U][int(0)] = a0_0;
                    acc_0[12U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_12 = t_0 + 6656U;
                    uint vi_16 = e_12 / 128U;
                    uint _S313 = e_12 % 128U;
                    bool _S314;
                    if(vi_16 >= vectors_0)
                    {
                        _S314 = true;
                    }
                    else
                    {
                        _S314 = ((*(&kernelContext_1)->vact_0)[vi_16]) == 0U;
                    }
                    if(_S314)
                    {
                        break;
                    }
                    uint _S315 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S316 = vi_16 / hpk_0;
                    uint _S317 = decode2Keys_0((&kernelContext_1)->p_2, _S315 + _S316);
                    uint _S318 = decode2WindowStart_0((&kernelContext_1)->p_2, _S317);
                    uint _S319 = min(b_2 + _S74, _S317) - b_2;
                    float _S320 = acc_0[13U][int(0)] * (*(&kernelContext_1)->va_0)[vi_16];
                    float _S321 = acc_0[13U][int(1)] * (*(&kernelContext_1)->va_0)[vi_16];
                    j_0 = max(b_2, _S318) - b_2;
                    a0_0 = _S320;
                    a1_0 = _S321;
                    for(;;)
                    {
                        if(j_0 < _S319)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_13 = (*(&kernelContext_1)->ss_0)[vi_16 * 32U + j_0];
                        uint _S322 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S323 = (&kernelContext_1)->v_0+(_S322 + _S313);
                        float _S324 = fma(pj_13, attnLo_0(*_S323), a0_0);
                        float _S325 = fma(pj_13, attnHi_0(*_S323), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S324;
                        a1_0 = _S325;
                    }
                    acc_0[13U][int(0)] = a0_0;
                    acc_0[13U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_13 = t_0 + 7168U;
                    uint vi_17 = e_13 / 128U;
                    uint _S326 = e_13 % 128U;
                    bool _S327;
                    if(vi_17 >= vectors_0)
                    {
                        _S327 = true;
                    }
                    else
                    {
                        _S327 = ((*(&kernelContext_1)->vact_0)[vi_17]) == 0U;
                    }
                    if(_S327)
                    {
                        break;
                    }
                    uint _S328 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S329 = vi_17 / hpk_0;
                    uint _S330 = decode2Keys_0((&kernelContext_1)->p_2, _S328 + _S329);
                    uint _S331 = decode2WindowStart_0((&kernelContext_1)->p_2, _S330);
                    uint _S332 = min(b_2 + _S74, _S330) - b_2;
                    float _S333 = acc_0[14U][int(0)] * (*(&kernelContext_1)->va_0)[vi_17];
                    float _S334 = acc_0[14U][int(1)] * (*(&kernelContext_1)->va_0)[vi_17];
                    j_0 = max(b_2, _S331) - b_2;
                    a0_0 = _S333;
                    a1_0 = _S334;
                    for(;;)
                    {
                        if(j_0 < _S332)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_14 = (*(&kernelContext_1)->ss_0)[vi_17 * 32U + j_0];
                        uint _S335 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S336 = (&kernelContext_1)->v_0+(_S335 + _S326);
                        float _S337 = fma(pj_14, attnLo_0(*_S336), a0_0);
                        float _S338 = fma(pj_14, attnHi_0(*_S336), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S337;
                        a1_0 = _S338;
                    }
                    acc_0[14U][int(0)] = a0_0;
                    acc_0[14U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint e_14 = t_0 + 7680U;
                    uint vi_18 = e_14 / 128U;
                    uint _S339 = e_14 % 128U;
                    bool _S340;
                    if(vi_18 >= vectors_0)
                    {
                        _S340 = true;
                    }
                    else
                    {
                        _S340 = ((*(&kernelContext_1)->vact_0)[vi_18]) == 0U;
                    }
                    if(_S340)
                    {
                        break;
                    }
                    uint _S341 = (&kernelContext_1)->p_2->rowFirst_0;
                    uint _S342 = vi_18 / hpk_0;
                    uint _S343 = decode2Keys_0((&kernelContext_1)->p_2, _S341 + _S342);
                    uint _S344 = decode2WindowStart_0((&kernelContext_1)->p_2, _S343);
                    uint _S345 = min(b_2 + _S74, _S343) - b_2;
                    float _S346 = acc_0[15U][int(0)] * (*(&kernelContext_1)->va_0)[vi_18];
                    float _S347 = acc_0[15U][int(1)] * (*(&kernelContext_1)->va_0)[vi_18];
                    j_0 = max(b_2, _S344) - b_2;
                    a0_0 = _S346;
                    a1_0 = _S347;
                    for(;;)
                    {
                        if(j_0 < _S345)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_15 = (*(&kernelContext_1)->ss_0)[vi_18 * 32U + j_0];
                        uint _S348 = kvRow_0(_S13, b_2 + j_0, &kernelContext_1);
                        uint device* _S349 = (&kernelContext_1)->v_0+(_S348 + _S339);
                        float _S350 = fma(pj_15, attnLo_0(*_S349), a0_0);
                        float _S351 = fma(pj_15, attnHi_0(*_S349), a1_0);
                        j_0 = j_0 + 1U;
                        a0_0 = _S350;
                        a1_0 = _S351;
                    }
                    acc_0[15U][int(0)] = a0_0;
                    acc_0[15U][int(1)] = a1_0;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S352 = decode2AccBase_0((&kernelContext_1)->p_2);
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
                uint _S353 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S354 = simd_0 / hpk_0;
                uint row_6 = _S353 + _S354;
                uint _S355 = decode2Keys_0((&kernelContext_1)->p_2, row_6);
                if(start_0 >= _S355)
                {
                    break;
                }
                uint _S356 = simd_0 % hpk_0;
                uint _S357 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S28 + _S356, part_1);
                uint _S358 = 2U * _S357;
                *((&kernelContext_1)->partials_0+_S358) = m_0[0U];
                *((&kernelContext_1)->partials_0+(_S358 + 1U)) = l_0[0U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_19 = simd_0 + 16U;
                if(vi_19 >= vectors_0)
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
                uint _S359 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S360 = vi_19 / hpk_0;
                uint row_7 = _S359 + _S360;
                uint _S361 = decode2Keys_0((&kernelContext_1)->p_2, row_7);
                if(start_0 >= _S361)
                {
                    break;
                }
                uint _S362 = vi_19 % hpk_0;
                uint _S363 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S28 + _S362, part_1);
                uint _S364 = 2U * _S363;
                *((&kernelContext_1)->partials_0+_S364) = m_0[1U];
                *((&kernelContext_1)->partials_0+(_S364 + 1U)) = l_0[1U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_20 = simd_0 + 32U;
                if(vi_20 >= vectors_0)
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
                uint _S365 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S366 = vi_20 / hpk_0;
                uint row_8 = _S365 + _S366;
                uint _S367 = decode2Keys_0((&kernelContext_1)->p_2, row_8);
                if(start_0 >= _S367)
                {
                    break;
                }
                uint _S368 = vi_20 % hpk_0;
                uint _S369 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S28 + _S368, part_1);
                uint _S370 = 2U * _S369;
                *((&kernelContext_1)->partials_0+_S370) = m_0[2U];
                *((&kernelContext_1)->partials_0+(_S370 + 1U)) = l_0[2U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint vi_21 = simd_0 + 48U;
                if(vi_21 >= vectors_0)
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
                uint _S371 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S372 = vi_21 / hpk_0;
                uint row_9 = _S371 + _S372;
                uint _S373 = decode2Keys_0((&kernelContext_1)->p_2, row_9);
                if(start_0 >= _S373)
                {
                    break;
                }
                uint _S374 = vi_21 % hpk_0;
                uint _S375 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S28 + _S374, part_1);
                uint _S376 = 2U * _S375;
                *((&kernelContext_1)->partials_0+_S376) = m_0[3U];
                *((&kernelContext_1)->partials_0+(_S376 + 1U)) = l_0[3U];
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
                uint vi_22 = t_0 / 128U;
                uint w_2 = t_0 % 128U;
                if(vi_22 >= vectors_0)
                {
                    break;
                }
                uint _S377 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S378 = vi_22 / hpk_0;
                uint row_10 = _S377 + _S378;
                uint _S379 = decode2Keys_0((&kernelContext_1)->p_2, row_10);
                if(start_0 >= _S379)
                {
                    break;
                }
                uint _S380 = vi_22 % hpk_0;
                uint _S381 = decode2Partial_0((&kernelContext_1)->p_2, row_10, _S28 + _S380, part_1);
                uint _S382 = _S352 + _S381 * 256U + 2U * w_2;
                *((&kernelContext_1)->partials_0+_S382) = acc_0[0U][int(0)];
                *((&kernelContext_1)->partials_0+(_S382 + 1U)) = acc_0[0U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_15 = t_0 + 512U;
                uint vi_23 = e_15 / 128U;
                uint w_3 = e_15 % 128U;
                if(vi_23 >= vectors_0)
                {
                    break;
                }
                uint _S383 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S384 = vi_23 / hpk_0;
                uint row_11 = _S383 + _S384;
                uint _S385 = decode2Keys_0((&kernelContext_1)->p_2, row_11);
                if(start_0 >= _S385)
                {
                    break;
                }
                uint _S386 = vi_23 % hpk_0;
                uint _S387 = decode2Partial_0((&kernelContext_1)->p_2, row_11, _S28 + _S386, part_1);
                uint _S388 = _S352 + _S387 * 256U + 2U * w_3;
                *((&kernelContext_1)->partials_0+_S388) = acc_0[1U][int(0)];
                *((&kernelContext_1)->partials_0+(_S388 + 1U)) = acc_0[1U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_16 = t_0 + 1024U;
                uint vi_24 = e_16 / 128U;
                uint w_4 = e_16 % 128U;
                if(vi_24 >= vectors_0)
                {
                    break;
                }
                uint _S389 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S390 = vi_24 / hpk_0;
                uint row_12 = _S389 + _S390;
                uint _S391 = decode2Keys_0((&kernelContext_1)->p_2, row_12);
                if(start_0 >= _S391)
                {
                    break;
                }
                uint _S392 = vi_24 % hpk_0;
                uint _S393 = decode2Partial_0((&kernelContext_1)->p_2, row_12, _S28 + _S392, part_1);
                uint _S394 = _S352 + _S393 * 256U + 2U * w_4;
                *((&kernelContext_1)->partials_0+_S394) = acc_0[2U][int(0)];
                *((&kernelContext_1)->partials_0+(_S394 + 1U)) = acc_0[2U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_17 = t_0 + 1536U;
                uint vi_25 = e_17 / 128U;
                uint w_5 = e_17 % 128U;
                if(vi_25 >= vectors_0)
                {
                    break;
                }
                uint _S395 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S396 = vi_25 / hpk_0;
                uint row_13 = _S395 + _S396;
                uint _S397 = decode2Keys_0((&kernelContext_1)->p_2, row_13);
                if(start_0 >= _S397)
                {
                    break;
                }
                uint _S398 = vi_25 % hpk_0;
                uint _S399 = decode2Partial_0((&kernelContext_1)->p_2, row_13, _S28 + _S398, part_1);
                uint _S400 = _S352 + _S399 * 256U + 2U * w_5;
                *((&kernelContext_1)->partials_0+_S400) = acc_0[3U][int(0)];
                *((&kernelContext_1)->partials_0+(_S400 + 1U)) = acc_0[3U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_18 = t_0 + 2048U;
                uint vi_26 = e_18 / 128U;
                uint w_6 = e_18 % 128U;
                if(vi_26 >= vectors_0)
                {
                    break;
                }
                uint _S401 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S402 = vi_26 / hpk_0;
                uint row_14 = _S401 + _S402;
                uint _S403 = decode2Keys_0((&kernelContext_1)->p_2, row_14);
                if(start_0 >= _S403)
                {
                    break;
                }
                uint _S404 = vi_26 % hpk_0;
                uint _S405 = decode2Partial_0((&kernelContext_1)->p_2, row_14, _S28 + _S404, part_1);
                uint _S406 = _S352 + _S405 * 256U + 2U * w_6;
                *((&kernelContext_1)->partials_0+_S406) = acc_0[4U][int(0)];
                *((&kernelContext_1)->partials_0+(_S406 + 1U)) = acc_0[4U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_19 = t_0 + 2560U;
                uint vi_27 = e_19 / 128U;
                uint w_7 = e_19 % 128U;
                if(vi_27 >= vectors_0)
                {
                    break;
                }
                uint _S407 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S408 = vi_27 / hpk_0;
                uint row_15 = _S407 + _S408;
                uint _S409 = decode2Keys_0((&kernelContext_1)->p_2, row_15);
                if(start_0 >= _S409)
                {
                    break;
                }
                uint _S410 = vi_27 % hpk_0;
                uint _S411 = decode2Partial_0((&kernelContext_1)->p_2, row_15, _S28 + _S410, part_1);
                uint _S412 = _S352 + _S411 * 256U + 2U * w_7;
                *((&kernelContext_1)->partials_0+_S412) = acc_0[5U][int(0)];
                *((&kernelContext_1)->partials_0+(_S412 + 1U)) = acc_0[5U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_20 = t_0 + 3072U;
                uint vi_28 = e_20 / 128U;
                uint w_8 = e_20 % 128U;
                if(vi_28 >= vectors_0)
                {
                    break;
                }
                uint _S413 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S414 = vi_28 / hpk_0;
                uint row_16 = _S413 + _S414;
                uint _S415 = decode2Keys_0((&kernelContext_1)->p_2, row_16);
                if(start_0 >= _S415)
                {
                    break;
                }
                uint _S416 = vi_28 % hpk_0;
                uint _S417 = decode2Partial_0((&kernelContext_1)->p_2, row_16, _S28 + _S416, part_1);
                uint _S418 = _S352 + _S417 * 256U + 2U * w_8;
                *((&kernelContext_1)->partials_0+_S418) = acc_0[6U][int(0)];
                *((&kernelContext_1)->partials_0+(_S418 + 1U)) = acc_0[6U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_21 = t_0 + 3584U;
                uint vi_29 = e_21 / 128U;
                uint w_9 = e_21 % 128U;
                if(vi_29 >= vectors_0)
                {
                    break;
                }
                uint _S419 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S420 = vi_29 / hpk_0;
                uint row_17 = _S419 + _S420;
                uint _S421 = decode2Keys_0((&kernelContext_1)->p_2, row_17);
                if(start_0 >= _S421)
                {
                    break;
                }
                uint _S422 = vi_29 % hpk_0;
                uint _S423 = decode2Partial_0((&kernelContext_1)->p_2, row_17, _S28 + _S422, part_1);
                uint _S424 = _S352 + _S423 * 256U + 2U * w_9;
                *((&kernelContext_1)->partials_0+_S424) = acc_0[7U][int(0)];
                *((&kernelContext_1)->partials_0+(_S424 + 1U)) = acc_0[7U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_22 = t_0 + 4096U;
                uint vi_30 = e_22 / 128U;
                uint w_10 = e_22 % 128U;
                if(vi_30 >= vectors_0)
                {
                    break;
                }
                uint _S425 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S426 = vi_30 / hpk_0;
                uint row_18 = _S425 + _S426;
                uint _S427 = decode2Keys_0((&kernelContext_1)->p_2, row_18);
                if(start_0 >= _S427)
                {
                    break;
                }
                uint _S428 = vi_30 % hpk_0;
                uint _S429 = decode2Partial_0((&kernelContext_1)->p_2, row_18, _S28 + _S428, part_1);
                uint _S430 = _S352 + _S429 * 256U + 2U * w_10;
                *((&kernelContext_1)->partials_0+_S430) = acc_0[8U][int(0)];
                *((&kernelContext_1)->partials_0+(_S430 + 1U)) = acc_0[8U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_23 = t_0 + 4608U;
                uint vi_31 = e_23 / 128U;
                uint w_11 = e_23 % 128U;
                if(vi_31 >= vectors_0)
                {
                    break;
                }
                uint _S431 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S432 = vi_31 / hpk_0;
                uint row_19 = _S431 + _S432;
                uint _S433 = decode2Keys_0((&kernelContext_1)->p_2, row_19);
                if(start_0 >= _S433)
                {
                    break;
                }
                uint _S434 = vi_31 % hpk_0;
                uint _S435 = decode2Partial_0((&kernelContext_1)->p_2, row_19, _S28 + _S434, part_1);
                uint _S436 = _S352 + _S435 * 256U + 2U * w_11;
                *((&kernelContext_1)->partials_0+_S436) = acc_0[9U][int(0)];
                *((&kernelContext_1)->partials_0+(_S436 + 1U)) = acc_0[9U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_24 = t_0 + 5120U;
                uint vi_32 = e_24 / 128U;
                uint w_12 = e_24 % 128U;
                if(vi_32 >= vectors_0)
                {
                    break;
                }
                uint _S437 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S438 = vi_32 / hpk_0;
                uint row_20 = _S437 + _S438;
                uint _S439 = decode2Keys_0((&kernelContext_1)->p_2, row_20);
                if(start_0 >= _S439)
                {
                    break;
                }
                uint _S440 = vi_32 % hpk_0;
                uint _S441 = decode2Partial_0((&kernelContext_1)->p_2, row_20, _S28 + _S440, part_1);
                uint _S442 = _S352 + _S441 * 256U + 2U * w_12;
                *((&kernelContext_1)->partials_0+_S442) = acc_0[10U][int(0)];
                *((&kernelContext_1)->partials_0+(_S442 + 1U)) = acc_0[10U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_25 = t_0 + 5632U;
                uint vi_33 = e_25 / 128U;
                uint w_13 = e_25 % 128U;
                if(vi_33 >= vectors_0)
                {
                    break;
                }
                uint _S443 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S444 = vi_33 / hpk_0;
                uint row_21 = _S443 + _S444;
                uint _S445 = decode2Keys_0((&kernelContext_1)->p_2, row_21);
                if(start_0 >= _S445)
                {
                    break;
                }
                uint _S446 = vi_33 % hpk_0;
                uint _S447 = decode2Partial_0((&kernelContext_1)->p_2, row_21, _S28 + _S446, part_1);
                uint _S448 = _S352 + _S447 * 256U + 2U * w_13;
                *((&kernelContext_1)->partials_0+_S448) = acc_0[11U][int(0)];
                *((&kernelContext_1)->partials_0+(_S448 + 1U)) = acc_0[11U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_26 = t_0 + 6144U;
                uint vi_34 = e_26 / 128U;
                uint w_14 = e_26 % 128U;
                if(vi_34 >= vectors_0)
                {
                    break;
                }
                uint _S449 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S450 = vi_34 / hpk_0;
                uint row_22 = _S449 + _S450;
                uint _S451 = decode2Keys_0((&kernelContext_1)->p_2, row_22);
                if(start_0 >= _S451)
                {
                    break;
                }
                uint _S452 = vi_34 % hpk_0;
                uint _S453 = decode2Partial_0((&kernelContext_1)->p_2, row_22, _S28 + _S452, part_1);
                uint _S454 = _S352 + _S453 * 256U + 2U * w_14;
                *((&kernelContext_1)->partials_0+_S454) = acc_0[12U][int(0)];
                *((&kernelContext_1)->partials_0+(_S454 + 1U)) = acc_0[12U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_27 = t_0 + 6656U;
                uint vi_35 = e_27 / 128U;
                uint w_15 = e_27 % 128U;
                if(vi_35 >= vectors_0)
                {
                    break;
                }
                uint _S455 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S456 = vi_35 / hpk_0;
                uint row_23 = _S455 + _S456;
                uint _S457 = decode2Keys_0((&kernelContext_1)->p_2, row_23);
                if(start_0 >= _S457)
                {
                    break;
                }
                uint _S458 = vi_35 % hpk_0;
                uint _S459 = decode2Partial_0((&kernelContext_1)->p_2, row_23, _S28 + _S458, part_1);
                uint _S460 = _S352 + _S459 * 256U + 2U * w_15;
                *((&kernelContext_1)->partials_0+_S460) = acc_0[13U][int(0)];
                *((&kernelContext_1)->partials_0+(_S460 + 1U)) = acc_0[13U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_28 = t_0 + 7168U;
                uint vi_36 = e_28 / 128U;
                uint w_16 = e_28 % 128U;
                if(vi_36 >= vectors_0)
                {
                    break;
                }
                uint _S461 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S462 = vi_36 / hpk_0;
                uint row_24 = _S461 + _S462;
                uint _S463 = decode2Keys_0((&kernelContext_1)->p_2, row_24);
                if(start_0 >= _S463)
                {
                    break;
                }
                uint _S464 = vi_36 % hpk_0;
                uint _S465 = decode2Partial_0((&kernelContext_1)->p_2, row_24, _S28 + _S464, part_1);
                uint _S466 = _S352 + _S465 * 256U + 2U * w_16;
                *((&kernelContext_1)->partials_0+_S466) = acc_0[14U][int(0)];
                *((&kernelContext_1)->partials_0+(_S466 + 1U)) = acc_0[14U][int(1)];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_29 = t_0 + 7680U;
                uint vi_37 = e_29 / 128U;
                uint w_17 = e_29 % 128U;
                if(vi_37 >= vectors_0)
                {
                    break;
                }
                uint _S467 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S468 = vi_37 / hpk_0;
                uint row_25 = _S467 + _S468;
                uint _S469 = decode2Keys_0((&kernelContext_1)->p_2, row_25);
                if(start_0 >= _S469)
                {
                    break;
                }
                uint _S470 = vi_37 % hpk_0;
                uint _S471 = decode2Partial_0((&kernelContext_1)->p_2, row_25, _S28 + _S470, part_1);
                uint _S472 = _S352 + _S471 * 256U + 2U * w_17;
                *((&kernelContext_1)->partials_0+_S472) = acc_0[15U][int(0)];
                *((&kernelContext_1)->partials_0+(_S472 + 1U)) = acc_0[15U][int(1)];
                break;
            }
            break;
        }
        break;
    }
    return;
}

