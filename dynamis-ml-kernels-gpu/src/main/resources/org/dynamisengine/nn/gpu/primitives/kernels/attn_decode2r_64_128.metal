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

[[kernel]] void attn_decode2r_64_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    thread array<array<float, int(2)>, int(4)> qv_0;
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
    uint device* _S30 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 32U + _S12);
    qv_0[0U][0U] = attnLo_0(*_S30);
    qv_0[0U][1U] = attnHi_0(*_S30);
    uint vi_0 = _S20 + 1U;
    vu_0[1U] = vi_0 < _S15;
    uint _S31 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S32 = min(vi_0, _S22);
    uint _S33 = _S32 / hpk_0;
    uint row_3 = _S31 + _S33;
    uint _S34 = _S32 % hpk_0;
    uint _S35 = _S25 + _S34;
    uint _S36 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S36;
    uint _S37 = decode2WindowStart_0((&kernelContext_1)->p_2, _S36);
    vw_0[1U] = _S37;
    uint device* _S38 = (&kernelContext_1)->q_0+((_S35 * (&kernelContext_1)->p_2->queries_0 + row_3) * 32U + _S12);
    qv_0[1U][0U] = attnLo_0(*_S38);
    qv_0[1U][1U] = attnHi_0(*_S38);
    uint vi_1 = _S20 + 2U;
    vu_0[2U] = vi_1 < _S15;
    uint _S39 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S40 = min(vi_1, _S22);
    uint _S41 = _S40 / hpk_0;
    uint row_4 = _S39 + _S41;
    uint _S42 = _S40 % hpk_0;
    uint _S43 = _S25 + _S42;
    uint _S44 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S44;
    uint _S45 = decode2WindowStart_0((&kernelContext_1)->p_2, _S44);
    vw_0[2U] = _S45;
    uint device* _S46 = (&kernelContext_1)->q_0+((_S43 * (&kernelContext_1)->p_2->queries_0 + row_4) * 32U + _S12);
    qv_0[2U][0U] = attnLo_0(*_S46);
    qv_0[2U][1U] = attnHi_0(*_S46);
    uint vi_2 = _S20 + 3U;
    vu_0[3U] = vi_2 < _S15;
    uint _S47 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S48 = min(vi_2, _S22);
    uint _S49 = _S48 / hpk_0;
    uint row_5 = _S47 + _S49;
    uint _S50 = _S48 % hpk_0;
    uint _S51 = _S25 + _S50;
    uint _S52 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S52;
    uint _S53 = decode2WindowStart_0((&kernelContext_1)->p_2, _S52);
    vw_0[3U] = _S53;
    uint device* _S54 = (&kernelContext_1)->q_0+((_S51 * (&kernelContext_1)->p_2->queries_0 + row_5) * 32U + _S12);
    qv_0[3U][0U] = attnLo_0(*_S54);
    qv_0[3U][1U] = attnHi_0(*_S54);
    thread array<float, int(4)> m_0;
    m_0[0U] = _S18;
    thread array<float, int(4)> l_0;
    l_0[0U] = 0.0;
    thread array<array<float, int(2)>, int(4)> acc_0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    m_0[1U] = _S18;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    m_0[2U] = _S18;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    m_0[3U] = _S18;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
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
        uint _S55 = min(32U, _S17 - b_2);
        thread array<float, int(4)> sj_0;
        bool _S56;
        bool attended_0;
        bool _S57;
        bool _S58;
        bool attended_1;
        bool _S59;
        bool _S60;
        bool attended_2;
        bool _S61;
        bool _S62;
        bool attended_3;
        sj_0[0U] = _S18;
        sj_0[1U] = _S18;
        sj_0[2U] = _S18;
        sj_0[3U] = _S18;
        uint j_0 = 0U;
        for(;;)
        {
            if(j_0 < _S55)
            {
            }
            else
            {
                break;
            }
            uint key_1 = b_2 + j_0;
            uint _S63 = kvRow_0(_S14, key_1, &kernelContext_1);
            uint _S64 = _S63 + _S12;
            thread array<float, int(2)> kf_1;
            uint device* _S65 = (&kernelContext_1)->k_0+_S64;
            float _S66 = attnLo_0(*_S65);
            kf_1[0U] = _S66;
            float _S67 = attnHi_0(*_S65);
            kf_1[1U] = _S67;
            float a_2 = fma(qv_0[0U][1U], _S67, fma(qv_0[0U][0U], _S66, 0.0));
            int _S68 = int(_S12 ^ 16U);
            float _S69 = (simd_shuffle((a_2), ushort((_S68))));
            float a_3 = a_2 + _S69;
            int _S70 = int(_S12 ^ 8U);
            float _S71 = (simd_shuffle((a_3), ushort((_S70))));
            float a_4 = a_3 + _S71;
            int _S72 = int(_S12 ^ 4U);
            float _S73 = (simd_shuffle((a_4), ushort((_S72))));
            float a_5 = a_4 + _S73;
            int _S74 = int(_S12 ^ 2U);
            float _S75 = (simd_shuffle((a_5), ushort((_S74))));
            float a_6 = a_5 + _S75;
            int _S76 = int(_S12 ^ 1U);
            float _S77 = (simd_shuffle((a_6), ushort((_S76))));
            float a_7 = a_6 + _S77;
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
            bool _S78 = _S12 == j_0;
            if(_S78)
            {
                _S62 = attended_3;
            }
            else
            {
                _S62 = false;
            }
            if(_S62)
            {
                sj_0[0U] = (&kernelContext_1)->p_2->scale_0 * a_7;
            }
            float a_8 = fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0));
            float _S79 = (simd_shuffle((a_8), ushort((_S68))));
            float a_9 = a_8 + _S79;
            float _S80 = (simd_shuffle((a_9), ushort((_S70))));
            float a_10 = a_9 + _S80;
            float _S81 = (simd_shuffle((a_10), ushort((_S72))));
            float a_11 = a_10 + _S81;
            float _S82 = (simd_shuffle((a_11), ushort((_S74))));
            float a_12 = a_11 + _S82;
            float _S83 = (simd_shuffle((a_12), ushort((_S76))));
            float a_13 = a_12 + _S83;
            if(vu_0[1U])
            {
                _S61 = key_1 < vn_0[1U];
            }
            else
            {
                _S61 = false;
            }
            if(_S61)
            {
                attended_2 = key_1 >= vw_0[1U];
            }
            else
            {
                attended_2 = false;
            }
            if(_S78)
            {
                _S60 = attended_2;
            }
            else
            {
                _S60 = false;
            }
            if(_S60)
            {
                sj_0[1U] = (&kernelContext_1)->p_2->scale_0 * a_13;
            }
            float a_14 = fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0));
            float _S84 = (simd_shuffle((a_14), ushort((_S68))));
            float a_15 = a_14 + _S84;
            float _S85 = (simd_shuffle((a_15), ushort((_S70))));
            float a_16 = a_15 + _S85;
            float _S86 = (simd_shuffle((a_16), ushort((_S72))));
            float a_17 = a_16 + _S86;
            float _S87 = (simd_shuffle((a_17), ushort((_S74))));
            float a_18 = a_17 + _S87;
            float _S88 = (simd_shuffle((a_18), ushort((_S76))));
            float a_19 = a_18 + _S88;
            if(vu_0[2U])
            {
                _S59 = key_1 < vn_0[2U];
            }
            else
            {
                _S59 = false;
            }
            if(_S59)
            {
                attended_1 = key_1 >= vw_0[2U];
            }
            else
            {
                attended_1 = false;
            }
            if(_S78)
            {
                _S58 = attended_1;
            }
            else
            {
                _S58 = false;
            }
            if(_S58)
            {
                sj_0[2U] = (&kernelContext_1)->p_2->scale_0 * a_19;
            }
            float a_20 = fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0));
            float _S89 = (simd_shuffle((a_20), ushort((_S68))));
            float a_21 = a_20 + _S89;
            float _S90 = (simd_shuffle((a_21), ushort((_S70))));
            float a_22 = a_21 + _S90;
            float _S91 = (simd_shuffle((a_22), ushort((_S72))));
            float a_23 = a_22 + _S91;
            float _S92 = (simd_shuffle((a_23), ushort((_S74))));
            float a_24 = a_23 + _S92;
            float _S93 = (simd_shuffle((a_24), ushort((_S76))));
            float a_25 = a_24 + _S93;
            if(vu_0[3U])
            {
                _S57 = key_1 < vn_0[3U];
            }
            else
            {
                _S57 = false;
            }
            if(_S57)
            {
                attended_0 = key_1 >= vw_0[3U];
            }
            else
            {
                attended_0 = false;
            }
            if(_S78)
            {
                _S56 = attended_0;
            }
            else
            {
                _S56 = false;
            }
            if(_S56)
            {
                sj_0[3U] = (&kernelContext_1)->p_2->scale_0 * a_25;
            }
            j_0 = j_0 + 1U;
        }
        thread array<float, int(4)> pw_0;
        thread array<float, int(4)> av_0;
        thread array<uint, int(4)> lo_0;
        thread array<uint, int(4)> hi_0;
        uint _S94 = max(b_2, vw_0[0U]);
        uint _S95 = b_2 + _S55;
        uint _S96 = min(_S95, vn_0[0U]);
        bool _S97 = _S94 < _S96;
        if(_S97)
        {
            _S19 = vu_0[0U];
        }
        else
        {
            _S19 = false;
        }
        uint _S98;
        if(_S19)
        {
            _S98 = _S94 - b_2;
        }
        else
        {
            _S98 = 0U;
        }
        lo_0[0U] = _S98;
        if(_S97)
        {
            attended_3 = vu_0[0U];
        }
        else
        {
            attended_3 = false;
        }
        uint _S99;
        if(attended_3)
        {
            _S99 = _S96 - b_2;
        }
        else
        {
            _S99 = 0U;
        }
        hi_0[0U] = _S99;
        pw_0[0U] = 0.0;
        av_0[0U] = 1.0;
        float _S100;
        float _S101;
        if((lo_0[0U]) < _S99)
        {
            float _S102 = simd_max(sj_0[0U]);
            float _S103 = max(m_0[0U], _S102);
            if((m_0[0U]) == _S18)
            {
                _S100 = 0.0;
            }
            else
            {
                _S100 = attentionExp_0(m_0[0U] - _S103);
            }
            av_0[0U] = _S100;
            if((sj_0[0U]) == _S18)
            {
                _S101 = 0.0;
            }
            else
            {
                _S101 = attentionExp_0(sj_0[0U] - _S103);
            }
            pw_0[0U] = _S101;
            m_0[0U] = _S103;
            l_0[0U] = l_0[0U] * av_0[0U];
            acc_0[0U][0U] = acc_0[0U][0U] * av_0[0U];
            acc_0[0U][1U] = acc_0[0U][1U] * av_0[0U];
        }
        uint _S104 = max(b_2, vw_0[1U]);
        uint _S105 = min(_S95, vn_0[1U]);
        bool _S106 = _S104 < _S105;
        if(_S106)
        {
            _S62 = vu_0[1U];
        }
        else
        {
            _S62 = false;
        }
        uint _S107;
        if(_S62)
        {
            _S107 = _S104 - b_2;
        }
        else
        {
            _S107 = 0U;
        }
        lo_0[1U] = _S107;
        if(_S106)
        {
            _S61 = vu_0[1U];
        }
        else
        {
            _S61 = false;
        }
        uint _S108;
        if(_S61)
        {
            _S108 = _S105 - b_2;
        }
        else
        {
            _S108 = 0U;
        }
        hi_0[1U] = _S108;
        pw_0[1U] = 0.0;
        av_0[1U] = 1.0;
        if((lo_0[1U]) < _S108)
        {
            float _S109 = simd_max(sj_0[1U]);
            float _S110 = max(m_0[1U], _S109);
            if((m_0[1U]) == _S18)
            {
                _S100 = 0.0;
            }
            else
            {
                _S100 = attentionExp_0(m_0[1U] - _S110);
            }
            av_0[1U] = _S100;
            if((sj_0[1U]) == _S18)
            {
                _S101 = 0.0;
            }
            else
            {
                _S101 = attentionExp_0(sj_0[1U] - _S110);
            }
            pw_0[1U] = _S101;
            m_0[1U] = _S110;
            l_0[1U] = l_0[1U] * av_0[1U];
            acc_0[1U][0U] = acc_0[1U][0U] * av_0[1U];
            acc_0[1U][1U] = acc_0[1U][1U] * av_0[1U];
        }
        uint _S111 = max(b_2, vw_0[2U]);
        uint _S112 = min(_S95, vn_0[2U]);
        bool _S113 = _S111 < _S112;
        if(_S113)
        {
            attended_2 = vu_0[2U];
        }
        else
        {
            attended_2 = false;
        }
        uint _S114;
        if(attended_2)
        {
            _S114 = _S111 - b_2;
        }
        else
        {
            _S114 = 0U;
        }
        lo_0[2U] = _S114;
        if(_S113)
        {
            _S60 = vu_0[2U];
        }
        else
        {
            _S60 = false;
        }
        uint _S115;
        if(_S60)
        {
            _S115 = _S112 - b_2;
        }
        else
        {
            _S115 = 0U;
        }
        hi_0[2U] = _S115;
        pw_0[2U] = 0.0;
        av_0[2U] = 1.0;
        if((lo_0[2U]) < _S115)
        {
            float _S116 = simd_max(sj_0[2U]);
            float _S117 = max(m_0[2U], _S116);
            if((m_0[2U]) == _S18)
            {
                _S100 = 0.0;
            }
            else
            {
                _S100 = attentionExp_0(m_0[2U] - _S117);
            }
            av_0[2U] = _S100;
            if((sj_0[2U]) == _S18)
            {
                _S101 = 0.0;
            }
            else
            {
                _S101 = attentionExp_0(sj_0[2U] - _S117);
            }
            pw_0[2U] = _S101;
            m_0[2U] = _S117;
            l_0[2U] = l_0[2U] * av_0[2U];
            acc_0[2U][0U] = acc_0[2U][0U] * av_0[2U];
            acc_0[2U][1U] = acc_0[2U][1U] * av_0[2U];
        }
        uint _S118 = max(b_2, vw_0[3U]);
        uint _S119 = min(_S95, vn_0[3U]);
        bool _S120 = _S118 < _S119;
        if(_S120)
        {
            _S59 = vu_0[3U];
        }
        else
        {
            _S59 = false;
        }
        uint _S121;
        if(_S59)
        {
            _S121 = _S118 - b_2;
        }
        else
        {
            _S121 = 0U;
        }
        lo_0[3U] = _S121;
        if(_S120)
        {
            attended_1 = vu_0[3U];
        }
        else
        {
            attended_1 = false;
        }
        uint _S122;
        if(attended_1)
        {
            _S122 = _S119 - b_2;
        }
        else
        {
            _S122 = 0U;
        }
        hi_0[3U] = _S122;
        pw_0[3U] = 0.0;
        av_0[3U] = 1.0;
        if((lo_0[3U]) < _S122)
        {
            float _S123 = simd_max(sj_0[3U]);
            float _S124 = max(m_0[3U], _S123);
            if((m_0[3U]) == _S18)
            {
                _S100 = 0.0;
            }
            else
            {
                _S100 = attentionExp_0(m_0[3U] - _S124);
            }
            av_0[3U] = _S100;
            if((sj_0[3U]) == _S18)
            {
                _S101 = 0.0;
            }
            else
            {
                _S101 = attentionExp_0(sj_0[3U] - _S124);
            }
            pw_0[3U] = _S101;
            m_0[3U] = _S124;
            l_0[3U] = l_0[3U] * av_0[3U];
            acc_0[3U][0U] = acc_0[3U][0U] * av_0[3U];
            acc_0[3U][1U] = acc_0[3U][1U] * av_0[3U];
        }
        uint j_1 = 0U;
        for(;;)
        {
            if(j_1 < _S55)
            {
            }
            else
            {
                break;
            }
            uint _S125 = kvRow_0(_S14, b_2 + j_1, &kernelContext_1);
            uint _S126 = _S125 + _S12;
            thread array<float, int(2)> vf_0;
            uint device* _S127 = (&kernelContext_1)->v_0+_S126;
            vf_0[0U] = attnLo_0(*_S127);
            vf_0[1U] = attnHi_0(*_S127);
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[0U])
                        {
                            _S58 = true;
                        }
                        else
                        {
                            _S58 = j_1 >= hi_0[0U];
                        }
                        if(_S58)
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((pw_0[0U]), ushort((int(j_1)))));
                        l_0[0U] = l_0[0U] + pj_0;
                        acc_0[0U][0U] = fma(pj_0, vf_0[0U], acc_0[0U][0U]);
                        acc_0[0U][1U] = fma(pj_0, vf_0[1U], acc_0[0U][1U]);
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
                            _S57 = true;
                        }
                        else
                        {
                            _S57 = j_1 >= hi_0[1U];
                        }
                        if(_S57)
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((pw_0[1U]), ushort((int(j_1)))));
                        l_0[1U] = l_0[1U] + pj_1;
                        acc_0[1U][0U] = fma(pj_1, vf_0[0U], acc_0[1U][0U]);
                        acc_0[1U][1U] = fma(pj_1, vf_0[1U], acc_0[1U][1U]);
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
                            _S56 = true;
                        }
                        else
                        {
                            _S56 = j_1 >= hi_0[3U];
                        }
                        if(_S56)
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((pw_0[3U]), ushort((int(j_1)))));
                        l_0[3U] = l_0[3U] + pj_3;
                        acc_0[3U][0U] = fma(pj_3, vf_0[0U], acc_0[3U][0U]);
                        acc_0[3U][1U] = fma(pj_3, vf_0[1U], acc_0[3U][1U]);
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
    uint _S128 = decode2AccBase_0((&kernelContext_1)->p_2);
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
                uint _S129 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S130 = _S20 / hpk_0;
                uint row_6 = _S129 + _S130;
                uint _S131 = _S20 % hpk_0;
                uint _S132 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S25 + _S131, part_1);
                if(_S12 == 0U)
                {
                    uint _S133 = 2U * _S132;
                    *((&kernelContext_1)->partials_0+_S133) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S133 + 1U)) = l_0[0U];
                }
                uint _S134 = _S128 + _S132 * 64U + _S12 * 2U;
                *((&kernelContext_1)->partials_0+_S134) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S134 + 1U)) = acc_0[0U][1U];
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
                uint _S135 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S136 = vi_0 / hpk_0;
                uint row_7 = _S135 + _S136;
                uint _S137 = vi_0 % hpk_0;
                uint _S138 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S25 + _S137, part_1);
                if(_S12 == 0U)
                {
                    uint _S139 = 2U * _S138;
                    *((&kernelContext_1)->partials_0+_S139) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S139 + 1U)) = l_0[1U];
                }
                uint _S140 = _S128 + _S138 * 64U + _S12 * 2U;
                *((&kernelContext_1)->partials_0+_S140) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S140 + 1U)) = acc_0[1U][1U];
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
                uint _S141 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S142 = vi_1 / hpk_0;
                uint row_8 = _S141 + _S142;
                uint _S143 = vi_1 % hpk_0;
                uint _S144 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S25 + _S143, part_1);
                if(_S12 == 0U)
                {
                    uint _S145 = 2U * _S144;
                    *((&kernelContext_1)->partials_0+_S145) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S145 + 1U)) = l_0[2U];
                }
                uint _S146 = _S128 + _S144 * 64U + _S12 * 2U;
                *((&kernelContext_1)->partials_0+_S146) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S146 + 1U)) = acc_0[2U][1U];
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
                uint _S147 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S148 = vi_2 / hpk_0;
                uint row_9 = _S147 + _S148;
                uint _S149 = vi_2 % hpk_0;
                uint _S150 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S25 + _S149, part_1);
                if(_S12 == 0U)
                {
                    uint _S151 = 2U * _S150;
                    *((&kernelContext_1)->partials_0+_S151) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S151 + 1U)) = l_0[3U];
                }
                uint _S152 = _S128 + _S150 * 64U + _S12 * 2U;
                *((&kernelContext_1)->partials_0+_S152) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S152 + 1U)) = acc_0[3U][1U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

