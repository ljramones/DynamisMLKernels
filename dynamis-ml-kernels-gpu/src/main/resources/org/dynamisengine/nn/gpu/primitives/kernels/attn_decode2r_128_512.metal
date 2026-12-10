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

[[kernel]] void attn_decode2r_128_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_2 = p_5;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->partials_0 = partials_1;
    uint t_0 = local_0.x;
    uint _S12 = t_0 % 32U;
    uint _S13 = t_0 / 32U;
    uint part_1 = group_0.x;
    uint _S14 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S15 = (&kernelContext_1)->p_2->rowCount_0 * hpk_0;
    uint start_0 = part_1 * (&kernelContext_1)->p_2->partSize_0;
    uint _S16 = decode2Keys_0((&kernelContext_1)->p_2, (&kernelContext_1)->p_2->rowFirst_0 + (&kernelContext_1)->p_2->rowCount_0 - 1U);
    if(start_0 >= _S16)
    {
        return;
    }
    uint _S17 = min(start_0 + (&kernelContext_1)->p_2->partSize_0, _S16);
    float _S18 = (as_type<float>((4286578688U)));
    thread array<array<float, int(4)>, int(4)> qv_0;
    thread array<uint, int(4)> vn_0;
    thread array<uint, int(4)> vw_0;
    thread array<bool, int(4)> vu_0;
    bool _S19;
    uint _S20 = _S13 * 4U;
    vu_0[0U] = _S20 < _S15;
    uint _S21 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S22 = _S15 - 1U;
    uint _S23 = min(_S20, _S22);
    uint _S24 = _S23 / hpk_0;
    uint row_2 = _S21 + _S24;
    uint _S25 = _S14 * hpk_0;
    uint _S26 = _S23 % hpk_0;
    uint _S27 = _S25 + _S26;
    uint _S28 = decode2Keys_0((&kernelContext_1)->p_2, row_2);
    vn_0[0U] = _S28;
    uint _S29 = decode2WindowStart_0((&kernelContext_1)->p_2, _S28);
    vw_0[0U] = _S29;
    uint _S30 = _S12 * 2U;
    uint device* _S31 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 64U + _S30);
    qv_0[0U][0U] = attnLo_0(*_S31);
    qv_0[0U][1U] = attnHi_0(*_S31);
    uint device* _S32 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 64U + _S30 + 1U);
    qv_0[0U][2U] = attnLo_0(*_S32);
    qv_0[0U][3U] = attnHi_0(*_S32);
    uint vi_0 = _S20 + 1U;
    vu_0[1U] = vi_0 < _S15;
    uint _S33 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S34 = min(vi_0, _S22);
    uint _S35 = _S34 / hpk_0;
    uint row_3 = _S33 + _S35;
    uint _S36 = _S34 % hpk_0;
    uint _S37 = _S25 + _S36;
    uint _S38 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S38;
    uint _S39 = decode2WindowStart_0((&kernelContext_1)->p_2, _S38);
    vw_0[1U] = _S39;
    uint device* _S40 = (&kernelContext_1)->q_0+((_S37 * (&kernelContext_1)->p_2->queries_0 + row_3) * 64U + _S30);
    qv_0[1U][0U] = attnLo_0(*_S40);
    qv_0[1U][1U] = attnHi_0(*_S40);
    uint device* _S41 = (&kernelContext_1)->q_0+((_S37 * (&kernelContext_1)->p_2->queries_0 + row_3) * 64U + _S30 + 1U);
    qv_0[1U][2U] = attnLo_0(*_S41);
    qv_0[1U][3U] = attnHi_0(*_S41);
    uint vi_1 = _S20 + 2U;
    vu_0[2U] = vi_1 < _S15;
    uint _S42 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S43 = min(vi_1, _S22);
    uint _S44 = _S43 / hpk_0;
    uint row_4 = _S42 + _S44;
    uint _S45 = _S43 % hpk_0;
    uint _S46 = _S25 + _S45;
    uint _S47 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S47;
    uint _S48 = decode2WindowStart_0((&kernelContext_1)->p_2, _S47);
    vw_0[2U] = _S48;
    uint device* _S49 = (&kernelContext_1)->q_0+((_S46 * (&kernelContext_1)->p_2->queries_0 + row_4) * 64U + _S30);
    qv_0[2U][0U] = attnLo_0(*_S49);
    qv_0[2U][1U] = attnHi_0(*_S49);
    uint device* _S50 = (&kernelContext_1)->q_0+((_S46 * (&kernelContext_1)->p_2->queries_0 + row_4) * 64U + _S30 + 1U);
    qv_0[2U][2U] = attnLo_0(*_S50);
    qv_0[2U][3U] = attnHi_0(*_S50);
    uint vi_2 = _S20 + 3U;
    vu_0[3U] = vi_2 < _S15;
    uint _S51 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S52 = min(vi_2, _S22);
    uint _S53 = _S52 / hpk_0;
    uint row_5 = _S51 + _S53;
    uint _S54 = _S52 % hpk_0;
    uint _S55 = _S25 + _S54;
    uint _S56 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S56;
    uint _S57 = decode2WindowStart_0((&kernelContext_1)->p_2, _S56);
    vw_0[3U] = _S57;
    uint device* _S58 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_5) * 64U + _S30);
    qv_0[3U][0U] = attnLo_0(*_S58);
    qv_0[3U][1U] = attnHi_0(*_S58);
    uint device* _S59 = (&kernelContext_1)->q_0+((_S55 * (&kernelContext_1)->p_2->queries_0 + row_5) * 64U + _S30 + 1U);
    qv_0[3U][2U] = attnLo_0(*_S59);
    qv_0[3U][3U] = attnHi_0(*_S59);
    thread array<float, int(4)> m_0;
    m_0[0U] = _S18;
    thread array<float, int(4)> l_0;
    l_0[0U] = 0.0;
    thread array<array<float, int(4)>, int(4)> acc_0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    acc_0[0U][2U] = 0.0;
    acc_0[0U][3U] = 0.0;
    m_0[1U] = _S18;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    acc_0[1U][2U] = 0.0;
    acc_0[1U][3U] = 0.0;
    m_0[2U] = _S18;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    acc_0[2U][2U] = 0.0;
    acc_0[2U][3U] = 0.0;
    m_0[3U] = _S18;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    acc_0[3U][2U] = 0.0;
    acc_0[3U][3U] = 0.0;
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S17)
        {
        }
        else
        {
            break;
        }
        uint _S60 = min(32U, _S17 - b_2);
        thread array<float, int(4)> sj_0;
        bool _S61;
        bool attended_0;
        bool _S62;
        bool _S63;
        bool attended_1;
        bool _S64;
        bool _S65;
        bool attended_2;
        bool _S66;
        bool _S67;
        bool attended_3;
        sj_0[0U] = _S18;
        sj_0[1U] = _S18;
        sj_0[2U] = _S18;
        sj_0[3U] = _S18;
        uint j_0 = 0U;
        for(;;)
        {
            if(j_0 < _S60)
            {
            }
            else
            {
                break;
            }
            uint key_1 = b_2 + j_0;
            uint _S68 = kvRow_0(_S14, key_1, &kernelContext_1);
            uint _S69 = _S68 + _S30;
            thread array<float, int(4)> kf_1;
            uint device* _S70 = (&kernelContext_1)->k_0+_S69;
            float _S71 = attnLo_0(*_S70);
            kf_1[0U] = _S71;
            float _S72 = attnHi_0(*_S70);
            kf_1[1U] = _S72;
            uint device* _S73 = (&kernelContext_1)->k_0+(_S69 + 1U);
            float _S74 = attnLo_0(*_S73);
            kf_1[2U] = _S74;
            float _S75 = attnHi_0(*_S73);
            kf_1[3U] = _S75;
            float a_2 = fma(qv_0[0U][3U], _S75, fma(qv_0[0U][2U], _S74, fma(qv_0[0U][1U], _S72, fma(qv_0[0U][0U], _S71, 0.0))));
            int _S76 = int(_S12 ^ 16U);
            float _S77 = (simd_shuffle((a_2), ushort((_S76))));
            float a_3 = a_2 + _S77;
            int _S78 = int(_S12 ^ 8U);
            float _S79 = (simd_shuffle((a_3), ushort((_S78))));
            float a_4 = a_3 + _S79;
            int _S80 = int(_S12 ^ 4U);
            float _S81 = (simd_shuffle((a_4), ushort((_S80))));
            float a_5 = a_4 + _S81;
            int _S82 = int(_S12 ^ 2U);
            float _S83 = (simd_shuffle((a_5), ushort((_S82))));
            float a_6 = a_5 + _S83;
            int _S84 = int(_S12 ^ 1U);
            float _S85 = (simd_shuffle((a_6), ushort((_S84))));
            float a_7 = a_6 + _S85;
            if(vu_0[0U])
            {
                _S19 = key_1 < vn_0[0U];
            }
            else
            {
                _S19 = false;
            }
            if(_S19)
            {
                attended_3 = key_1 >= vw_0[0U];
            }
            else
            {
                attended_3 = false;
            }
            bool _S86 = _S12 == j_0;
            if(_S86)
            {
                _S67 = attended_3;
            }
            else
            {
                _S67 = false;
            }
            if(_S67)
            {
                sj_0[0U] = (&kernelContext_1)->p_2->scale_0 * a_7;
            }
            float a_8 = fma(qv_0[1U][3U], kf_1[3U], fma(qv_0[1U][2U], kf_1[2U], fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0))));
            float _S87 = (simd_shuffle((a_8), ushort((_S76))));
            float a_9 = a_8 + _S87;
            float _S88 = (simd_shuffle((a_9), ushort((_S78))));
            float a_10 = a_9 + _S88;
            float _S89 = (simd_shuffle((a_10), ushort((_S80))));
            float a_11 = a_10 + _S89;
            float _S90 = (simd_shuffle((a_11), ushort((_S82))));
            float a_12 = a_11 + _S90;
            float _S91 = (simd_shuffle((a_12), ushort((_S84))));
            float a_13 = a_12 + _S91;
            if(vu_0[1U])
            {
                _S66 = key_1 < vn_0[1U];
            }
            else
            {
                _S66 = false;
            }
            if(_S66)
            {
                attended_2 = key_1 >= vw_0[1U];
            }
            else
            {
                attended_2 = false;
            }
            if(_S86)
            {
                _S65 = attended_2;
            }
            else
            {
                _S65 = false;
            }
            if(_S65)
            {
                sj_0[1U] = (&kernelContext_1)->p_2->scale_0 * a_13;
            }
            float a_14 = fma(qv_0[2U][3U], kf_1[3U], fma(qv_0[2U][2U], kf_1[2U], fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0))));
            float _S92 = (simd_shuffle((a_14), ushort((_S76))));
            float a_15 = a_14 + _S92;
            float _S93 = (simd_shuffle((a_15), ushort((_S78))));
            float a_16 = a_15 + _S93;
            float _S94 = (simd_shuffle((a_16), ushort((_S80))));
            float a_17 = a_16 + _S94;
            float _S95 = (simd_shuffle((a_17), ushort((_S82))));
            float a_18 = a_17 + _S95;
            float _S96 = (simd_shuffle((a_18), ushort((_S84))));
            float a_19 = a_18 + _S96;
            if(vu_0[2U])
            {
                _S64 = key_1 < vn_0[2U];
            }
            else
            {
                _S64 = false;
            }
            if(_S64)
            {
                attended_1 = key_1 >= vw_0[2U];
            }
            else
            {
                attended_1 = false;
            }
            if(_S86)
            {
                _S63 = attended_1;
            }
            else
            {
                _S63 = false;
            }
            if(_S63)
            {
                sj_0[2U] = (&kernelContext_1)->p_2->scale_0 * a_19;
            }
            float a_20 = fma(qv_0[3U][3U], kf_1[3U], fma(qv_0[3U][2U], kf_1[2U], fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0))));
            float _S97 = (simd_shuffle((a_20), ushort((_S76))));
            float a_21 = a_20 + _S97;
            float _S98 = (simd_shuffle((a_21), ushort((_S78))));
            float a_22 = a_21 + _S98;
            float _S99 = (simd_shuffle((a_22), ushort((_S80))));
            float a_23 = a_22 + _S99;
            float _S100 = (simd_shuffle((a_23), ushort((_S82))));
            float a_24 = a_23 + _S100;
            float _S101 = (simd_shuffle((a_24), ushort((_S84))));
            float a_25 = a_24 + _S101;
            if(vu_0[3U])
            {
                _S62 = key_1 < vn_0[3U];
            }
            else
            {
                _S62 = false;
            }
            if(_S62)
            {
                attended_0 = key_1 >= vw_0[3U];
            }
            else
            {
                attended_0 = false;
            }
            if(_S86)
            {
                _S61 = attended_0;
            }
            else
            {
                _S61 = false;
            }
            if(_S61)
            {
                sj_0[3U] = (&kernelContext_1)->p_2->scale_0 * a_25;
            }
            j_0 = j_0 + 1U;
        }
        thread array<float, int(4)> pw_0;
        thread array<float, int(4)> av_0;
        thread array<uint, int(4)> lo_0;
        thread array<uint, int(4)> hi_0;
        uint _S102 = max(b_2, vw_0[0U]);
        uint _S103 = b_2 + _S60;
        uint _S104 = min(_S103, vn_0[0U]);
        bool _S105 = _S102 < _S104;
        if(_S105)
        {
            _S19 = vu_0[0U];
        }
        else
        {
            _S19 = false;
        }
        uint _S106;
        if(_S19)
        {
            _S106 = _S102 - b_2;
        }
        else
        {
            _S106 = 0U;
        }
        lo_0[0U] = _S106;
        if(_S105)
        {
            attended_3 = vu_0[0U];
        }
        else
        {
            attended_3 = false;
        }
        uint _S107;
        if(attended_3)
        {
            _S107 = _S104 - b_2;
        }
        else
        {
            _S107 = 0U;
        }
        hi_0[0U] = _S107;
        pw_0[0U] = 0.0;
        av_0[0U] = 1.0;
        float _S108;
        float _S109;
        if((lo_0[0U]) < _S107)
        {
            float _S110 = simd_max(sj_0[0U]);
            float _S111 = max(m_0[0U], _S110);
            if((m_0[0U]) == _S18)
            {
                _S108 = 0.0;
            }
            else
            {
                _S108 = attentionExp_0(m_0[0U] - _S111);
            }
            av_0[0U] = _S108;
            if((sj_0[0U]) == _S18)
            {
                _S109 = 0.0;
            }
            else
            {
                _S109 = attentionExp_0(sj_0[0U] - _S111);
            }
            pw_0[0U] = _S109;
            m_0[0U] = _S111;
            l_0[0U] = l_0[0U] * av_0[0U];
            acc_0[0U][0U] = acc_0[0U][0U] * av_0[0U];
            acc_0[0U][1U] = acc_0[0U][1U] * av_0[0U];
            acc_0[0U][2U] = acc_0[0U][2U] * av_0[0U];
            acc_0[0U][3U] = acc_0[0U][3U] * av_0[0U];
        }
        uint _S112 = max(b_2, vw_0[1U]);
        uint _S113 = min(_S103, vn_0[1U]);
        bool _S114 = _S112 < _S113;
        if(_S114)
        {
            _S67 = vu_0[1U];
        }
        else
        {
            _S67 = false;
        }
        uint _S115;
        if(_S67)
        {
            _S115 = _S112 - b_2;
        }
        else
        {
            _S115 = 0U;
        }
        lo_0[1U] = _S115;
        if(_S114)
        {
            _S66 = vu_0[1U];
        }
        else
        {
            _S66 = false;
        }
        uint _S116;
        if(_S66)
        {
            _S116 = _S113 - b_2;
        }
        else
        {
            _S116 = 0U;
        }
        hi_0[1U] = _S116;
        pw_0[1U] = 0.0;
        av_0[1U] = 1.0;
        if((lo_0[1U]) < _S116)
        {
            float _S117 = simd_max(sj_0[1U]);
            float _S118 = max(m_0[1U], _S117);
            if((m_0[1U]) == _S18)
            {
                _S108 = 0.0;
            }
            else
            {
                _S108 = attentionExp_0(m_0[1U] - _S118);
            }
            av_0[1U] = _S108;
            if((sj_0[1U]) == _S18)
            {
                _S109 = 0.0;
            }
            else
            {
                _S109 = attentionExp_0(sj_0[1U] - _S118);
            }
            pw_0[1U] = _S109;
            m_0[1U] = _S118;
            l_0[1U] = l_0[1U] * av_0[1U];
            acc_0[1U][0U] = acc_0[1U][0U] * av_0[1U];
            acc_0[1U][1U] = acc_0[1U][1U] * av_0[1U];
            acc_0[1U][2U] = acc_0[1U][2U] * av_0[1U];
            acc_0[1U][3U] = acc_0[1U][3U] * av_0[1U];
        }
        uint _S119 = max(b_2, vw_0[2U]);
        uint _S120 = min(_S103, vn_0[2U]);
        bool _S121 = _S119 < _S120;
        if(_S121)
        {
            attended_2 = vu_0[2U];
        }
        else
        {
            attended_2 = false;
        }
        uint _S122;
        if(attended_2)
        {
            _S122 = _S119 - b_2;
        }
        else
        {
            _S122 = 0U;
        }
        lo_0[2U] = _S122;
        if(_S121)
        {
            _S65 = vu_0[2U];
        }
        else
        {
            _S65 = false;
        }
        uint _S123;
        if(_S65)
        {
            _S123 = _S120 - b_2;
        }
        else
        {
            _S123 = 0U;
        }
        hi_0[2U] = _S123;
        pw_0[2U] = 0.0;
        av_0[2U] = 1.0;
        if((lo_0[2U]) < _S123)
        {
            float _S124 = simd_max(sj_0[2U]);
            float _S125 = max(m_0[2U], _S124);
            if((m_0[2U]) == _S18)
            {
                _S108 = 0.0;
            }
            else
            {
                _S108 = attentionExp_0(m_0[2U] - _S125);
            }
            av_0[2U] = _S108;
            if((sj_0[2U]) == _S18)
            {
                _S109 = 0.0;
            }
            else
            {
                _S109 = attentionExp_0(sj_0[2U] - _S125);
            }
            pw_0[2U] = _S109;
            m_0[2U] = _S125;
            l_0[2U] = l_0[2U] * av_0[2U];
            acc_0[2U][0U] = acc_0[2U][0U] * av_0[2U];
            acc_0[2U][1U] = acc_0[2U][1U] * av_0[2U];
            acc_0[2U][2U] = acc_0[2U][2U] * av_0[2U];
            acc_0[2U][3U] = acc_0[2U][3U] * av_0[2U];
        }
        uint _S126 = max(b_2, vw_0[3U]);
        uint _S127 = min(_S103, vn_0[3U]);
        bool _S128 = _S126 < _S127;
        if(_S128)
        {
            _S64 = vu_0[3U];
        }
        else
        {
            _S64 = false;
        }
        uint _S129;
        if(_S64)
        {
            _S129 = _S126 - b_2;
        }
        else
        {
            _S129 = 0U;
        }
        lo_0[3U] = _S129;
        if(_S128)
        {
            attended_1 = vu_0[3U];
        }
        else
        {
            attended_1 = false;
        }
        uint _S130;
        if(attended_1)
        {
            _S130 = _S127 - b_2;
        }
        else
        {
            _S130 = 0U;
        }
        hi_0[3U] = _S130;
        pw_0[3U] = 0.0;
        av_0[3U] = 1.0;
        if((lo_0[3U]) < _S130)
        {
            float _S131 = simd_max(sj_0[3U]);
            float _S132 = max(m_0[3U], _S131);
            if((m_0[3U]) == _S18)
            {
                _S108 = 0.0;
            }
            else
            {
                _S108 = attentionExp_0(m_0[3U] - _S132);
            }
            av_0[3U] = _S108;
            if((sj_0[3U]) == _S18)
            {
                _S109 = 0.0;
            }
            else
            {
                _S109 = attentionExp_0(sj_0[3U] - _S132);
            }
            pw_0[3U] = _S109;
            m_0[3U] = _S132;
            l_0[3U] = l_0[3U] * av_0[3U];
            acc_0[3U][0U] = acc_0[3U][0U] * av_0[3U];
            acc_0[3U][1U] = acc_0[3U][1U] * av_0[3U];
            acc_0[3U][2U] = acc_0[3U][2U] * av_0[3U];
            acc_0[3U][3U] = acc_0[3U][3U] * av_0[3U];
        }
        uint j_1 = 0U;
        for(;;)
        {
            if(j_1 < _S60)
            {
            }
            else
            {
                break;
            }
            uint _S133 = kvRow_0(_S14, b_2 + j_1, &kernelContext_1);
            uint _S134 = _S133 + _S30;
            thread array<float, int(4)> vf_0;
            uint device* _S135 = (&kernelContext_1)->v_0+_S134;
            vf_0[0U] = attnLo_0(*_S135);
            vf_0[1U] = attnHi_0(*_S135);
            uint device* _S136 = (&kernelContext_1)->v_0+(_S134 + 1U);
            vf_0[2U] = attnLo_0(*_S136);
            vf_0[3U] = attnHi_0(*_S136);
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[0U])
                        {
                            _S63 = true;
                        }
                        else
                        {
                            _S63 = j_1 >= hi_0[0U];
                        }
                        if(_S63)
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((pw_0[0U]), ushort((int(j_1)))));
                        l_0[0U] = l_0[0U] + pj_0;
                        acc_0[0U][0U] = fma(pj_0, vf_0[0U], acc_0[0U][0U]);
                        acc_0[0U][1U] = fma(pj_0, vf_0[1U], acc_0[0U][1U]);
                        acc_0[0U][2U] = fma(pj_0, vf_0[2U], acc_0[0U][2U]);
                        acc_0[0U][3U] = fma(pj_0, vf_0[3U], acc_0[0U][3U]);
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[1U])
                        {
                            _S62 = true;
                        }
                        else
                        {
                            _S62 = j_1 >= hi_0[1U];
                        }
                        if(_S62)
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((pw_0[1U]), ushort((int(j_1)))));
                        l_0[1U] = l_0[1U] + pj_1;
                        acc_0[1U][0U] = fma(pj_1, vf_0[0U], acc_0[1U][0U]);
                        acc_0[1U][1U] = fma(pj_1, vf_0[1U], acc_0[1U][1U]);
                        acc_0[1U][2U] = fma(pj_1, vf_0[2U], acc_0[1U][2U]);
                        acc_0[1U][3U] = fma(pj_1, vf_0[3U], acc_0[1U][3U]);
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[2U])
                        {
                            attended_0 = true;
                        }
                        else
                        {
                            attended_0 = j_1 >= hi_0[2U];
                        }
                        if(attended_0)
                        {
                            break;
                        }
                        float pj_2 = (simd_shuffle((pw_0[2U]), ushort((int(j_1)))));
                        l_0[2U] = l_0[2U] + pj_2;
                        acc_0[2U][0U] = fma(pj_2, vf_0[0U], acc_0[2U][0U]);
                        acc_0[2U][1U] = fma(pj_2, vf_0[1U], acc_0[2U][1U]);
                        acc_0[2U][2U] = fma(pj_2, vf_0[2U], acc_0[2U][2U]);
                        acc_0[2U][3U] = fma(pj_2, vf_0[3U], acc_0[2U][3U]);
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[3U])
                        {
                            _S61 = true;
                        }
                        else
                        {
                            _S61 = j_1 >= hi_0[3U];
                        }
                        if(_S61)
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((pw_0[3U]), ushort((int(j_1)))));
                        l_0[3U] = l_0[3U] + pj_3;
                        acc_0[3U][0U] = fma(pj_3, vf_0[0U], acc_0[3U][0U]);
                        acc_0[3U][1U] = fma(pj_3, vf_0[1U], acc_0[3U][1U]);
                        acc_0[3U][2U] = fma(pj_3, vf_0[2U], acc_0[3U][2U]);
                        acc_0[3U][3U] = fma(pj_3, vf_0[3U], acc_0[3U][3U]);
                        break;
                    }
                    break;
                }
                break;
            }
            j_1 = j_1 + 1U;
        }
        b_2 = b_2 + 32U;
    }
    uint _S137 = decode2AccBase_0((&kernelContext_1)->p_2);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(!vu_0[0U])
                {
                    _S19 = true;
                }
                else
                {
                    _S19 = start_0 >= vn_0[0U];
                }
                if(_S19)
                {
                    break;
                }
                uint _S138 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S139 = _S20 / hpk_0;
                uint row_6 = _S138 + _S139;
                uint _S140 = _S20 % hpk_0;
                uint _S141 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S25 + _S140, part_1);
                if(_S12 == 0U)
                {
                    uint _S142 = 2U * _S141;
                    *((&kernelContext_1)->partials_0+_S142) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S142 + 1U)) = l_0[0U];
                }
                uint _S143 = _S137 + _S141 * 128U + _S30 * 2U;
                *((&kernelContext_1)->partials_0+_S143) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S143 + 1U)) = acc_0[0U][1U];
                *((&kernelContext_1)->partials_0+(_S143 + 2U)) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S143 + 3U)) = acc_0[0U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(!vu_0[1U])
                {
                    _S19 = true;
                }
                else
                {
                    _S19 = start_0 >= vn_0[1U];
                }
                if(_S19)
                {
                    break;
                }
                uint _S144 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S145 = vi_0 / hpk_0;
                uint row_7 = _S144 + _S145;
                uint _S146 = vi_0 % hpk_0;
                uint _S147 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S25 + _S146, part_1);
                if(_S12 == 0U)
                {
                    uint _S148 = 2U * _S147;
                    *((&kernelContext_1)->partials_0+_S148) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S148 + 1U)) = l_0[1U];
                }
                uint _S149 = _S137 + _S147 * 128U + _S30 * 2U;
                *((&kernelContext_1)->partials_0+_S149) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S149 + 1U)) = acc_0[1U][1U];
                *((&kernelContext_1)->partials_0+(_S149 + 2U)) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S149 + 3U)) = acc_0[1U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(!vu_0[2U])
                {
                    _S19 = true;
                }
                else
                {
                    _S19 = start_0 >= vn_0[2U];
                }
                if(_S19)
                {
                    break;
                }
                uint _S150 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S151 = vi_1 / hpk_0;
                uint row_8 = _S150 + _S151;
                uint _S152 = vi_1 % hpk_0;
                uint _S153 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S25 + _S152, part_1);
                if(_S12 == 0U)
                {
                    uint _S154 = 2U * _S153;
                    *((&kernelContext_1)->partials_0+_S154) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S154 + 1U)) = l_0[2U];
                }
                uint _S155 = _S137 + _S153 * 128U + _S30 * 2U;
                *((&kernelContext_1)->partials_0+_S155) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S155 + 1U)) = acc_0[2U][1U];
                *((&kernelContext_1)->partials_0+(_S155 + 2U)) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S155 + 3U)) = acc_0[2U][3U];
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                if(!vu_0[3U])
                {
                    _S19 = true;
                }
                else
                {
                    _S19 = start_0 >= vn_0[3U];
                }
                if(_S19)
                {
                    break;
                }
                uint _S156 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S157 = vi_2 / hpk_0;
                uint row_9 = _S156 + _S157;
                uint _S158 = vi_2 % hpk_0;
                uint _S159 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S25 + _S158, part_1);
                if(_S12 == 0U)
                {
                    uint _S160 = 2U * _S159;
                    *((&kernelContext_1)->partials_0+_S160) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S160 + 1U)) = l_0[3U];
                }
                uint _S161 = _S137 + _S159 * 128U + _S30 * 2U;
                *((&kernelContext_1)->partials_0+_S161) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S161 + 1U)) = acc_0[3U][1U];
                *((&kernelContext_1)->partials_0+(_S161 + 2U)) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S161 + 3U)) = acc_0[3U][3U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

