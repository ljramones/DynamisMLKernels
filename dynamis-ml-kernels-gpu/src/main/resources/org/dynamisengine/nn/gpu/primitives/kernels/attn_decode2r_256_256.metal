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

[[kernel]] void attn_decode2r_256_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    thread array<array<float, int(8)>, int(4)> qv_0;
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
    uint _S30 = _S12 * 4U;
    uint device* _S31 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S30);
    qv_0[0U][0U] = attnLo_0(*_S31);
    qv_0[0U][1U] = attnHi_0(*_S31);
    uint device* _S32 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S30 + 1U);
    qv_0[0U][2U] = attnLo_0(*_S32);
    qv_0[0U][3U] = attnHi_0(*_S32);
    uint device* _S33 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S30 + 2U);
    qv_0[0U][4U] = attnLo_0(*_S33);
    qv_0[0U][5U] = attnHi_0(*_S33);
    uint device* _S34 = (&kernelContext_1)->q_0+((_S27 * (&kernelContext_1)->p_2->queries_0 + row_2) * 128U + _S30 + 3U);
    qv_0[0U][6U] = attnLo_0(*_S34);
    qv_0[0U][7U] = attnHi_0(*_S34);
    uint vi_0 = _S20 + 1U;
    vu_0[1U] = vi_0 < _S15;
    uint _S35 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S36 = min(vi_0, _S22);
    uint _S37 = _S36 / hpk_0;
    uint row_3 = _S35 + _S37;
    uint _S38 = _S36 % hpk_0;
    uint _S39 = _S25 + _S38;
    uint _S40 = decode2Keys_0((&kernelContext_1)->p_2, row_3);
    vn_0[1U] = _S40;
    uint _S41 = decode2WindowStart_0((&kernelContext_1)->p_2, _S40);
    vw_0[1U] = _S41;
    uint device* _S42 = (&kernelContext_1)->q_0+((_S39 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S30);
    qv_0[1U][0U] = attnLo_0(*_S42);
    qv_0[1U][1U] = attnHi_0(*_S42);
    uint device* _S43 = (&kernelContext_1)->q_0+((_S39 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S30 + 1U);
    qv_0[1U][2U] = attnLo_0(*_S43);
    qv_0[1U][3U] = attnHi_0(*_S43);
    uint device* _S44 = (&kernelContext_1)->q_0+((_S39 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S30 + 2U);
    qv_0[1U][4U] = attnLo_0(*_S44);
    qv_0[1U][5U] = attnHi_0(*_S44);
    uint device* _S45 = (&kernelContext_1)->q_0+((_S39 * (&kernelContext_1)->p_2->queries_0 + row_3) * 128U + _S30 + 3U);
    qv_0[1U][6U] = attnLo_0(*_S45);
    qv_0[1U][7U] = attnHi_0(*_S45);
    uint vi_1 = _S20 + 2U;
    vu_0[2U] = vi_1 < _S15;
    uint _S46 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S47 = min(vi_1, _S22);
    uint _S48 = _S47 / hpk_0;
    uint row_4 = _S46 + _S48;
    uint _S49 = _S47 % hpk_0;
    uint _S50 = _S25 + _S49;
    uint _S51 = decode2Keys_0((&kernelContext_1)->p_2, row_4);
    vn_0[2U] = _S51;
    uint _S52 = decode2WindowStart_0((&kernelContext_1)->p_2, _S51);
    vw_0[2U] = _S52;
    uint device* _S53 = (&kernelContext_1)->q_0+((_S50 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S30);
    qv_0[2U][0U] = attnLo_0(*_S53);
    qv_0[2U][1U] = attnHi_0(*_S53);
    uint device* _S54 = (&kernelContext_1)->q_0+((_S50 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S30 + 1U);
    qv_0[2U][2U] = attnLo_0(*_S54);
    qv_0[2U][3U] = attnHi_0(*_S54);
    uint device* _S55 = (&kernelContext_1)->q_0+((_S50 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S30 + 2U);
    qv_0[2U][4U] = attnLo_0(*_S55);
    qv_0[2U][5U] = attnHi_0(*_S55);
    uint device* _S56 = (&kernelContext_1)->q_0+((_S50 * (&kernelContext_1)->p_2->queries_0 + row_4) * 128U + _S30 + 3U);
    qv_0[2U][6U] = attnLo_0(*_S56);
    qv_0[2U][7U] = attnHi_0(*_S56);
    uint vi_2 = _S20 + 3U;
    vu_0[3U] = vi_2 < _S15;
    uint _S57 = (&kernelContext_1)->p_2->rowFirst_0;
    uint _S58 = min(vi_2, _S22);
    uint _S59 = _S58 / hpk_0;
    uint row_5 = _S57 + _S59;
    uint _S60 = _S58 % hpk_0;
    uint _S61 = _S25 + _S60;
    uint _S62 = decode2Keys_0((&kernelContext_1)->p_2, row_5);
    vn_0[3U] = _S62;
    uint _S63 = decode2WindowStart_0((&kernelContext_1)->p_2, _S62);
    vw_0[3U] = _S63;
    uint device* _S64 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S30);
    qv_0[3U][0U] = attnLo_0(*_S64);
    qv_0[3U][1U] = attnHi_0(*_S64);
    uint device* _S65 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S30 + 1U);
    qv_0[3U][2U] = attnLo_0(*_S65);
    qv_0[3U][3U] = attnHi_0(*_S65);
    uint device* _S66 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S30 + 2U);
    qv_0[3U][4U] = attnLo_0(*_S66);
    qv_0[3U][5U] = attnHi_0(*_S66);
    uint device* _S67 = (&kernelContext_1)->q_0+((_S61 * (&kernelContext_1)->p_2->queries_0 + row_5) * 128U + _S30 + 3U);
    qv_0[3U][6U] = attnLo_0(*_S67);
    qv_0[3U][7U] = attnHi_0(*_S67);
    thread array<float, int(4)> m_0;
    m_0[0U] = _S18;
    thread array<float, int(4)> l_0;
    l_0[0U] = 0.0;
    thread array<array<float, int(8)>, int(4)> acc_0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    acc_0[0U][2U] = 0.0;
    acc_0[0U][3U] = 0.0;
    acc_0[0U][4U] = 0.0;
    acc_0[0U][5U] = 0.0;
    acc_0[0U][6U] = 0.0;
    acc_0[0U][7U] = 0.0;
    m_0[1U] = _S18;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    acc_0[1U][2U] = 0.0;
    acc_0[1U][3U] = 0.0;
    acc_0[1U][4U] = 0.0;
    acc_0[1U][5U] = 0.0;
    acc_0[1U][6U] = 0.0;
    acc_0[1U][7U] = 0.0;
    m_0[2U] = _S18;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    acc_0[2U][2U] = 0.0;
    acc_0[2U][3U] = 0.0;
    acc_0[2U][4U] = 0.0;
    acc_0[2U][5U] = 0.0;
    acc_0[2U][6U] = 0.0;
    acc_0[2U][7U] = 0.0;
    m_0[3U] = _S18;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    acc_0[3U][2U] = 0.0;
    acc_0[3U][3U] = 0.0;
    acc_0[3U][4U] = 0.0;
    acc_0[3U][5U] = 0.0;
    acc_0[3U][6U] = 0.0;
    acc_0[3U][7U] = 0.0;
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
        uint _S68 = min(32U, _S17 - b_2);
        thread array<float, int(4)> sj_0;
        bool _S69;
        bool attended_0;
        bool _S70;
        bool _S71;
        bool attended_1;
        bool _S72;
        bool _S73;
        bool attended_2;
        bool _S74;
        bool _S75;
        bool attended_3;
        sj_0[0U] = _S18;
        sj_0[1U] = _S18;
        sj_0[2U] = _S18;
        sj_0[3U] = _S18;
        uint j_0 = 0U;
        for(;;)
        {
            if(j_0 < _S68)
            {
            }
            else
            {
                break;
            }
            uint key_1 = b_2 + j_0;
            uint _S76 = kvRow_0(_S14, key_1, &kernelContext_1);
            uint _S77 = _S76 + _S30;
            thread array<float, int(8)> kf_1;
            uint device* _S78 = (&kernelContext_1)->k_0+_S77;
            float _S79 = attnLo_0(*_S78);
            kf_1[0U] = _S79;
            float _S80 = attnHi_0(*_S78);
            kf_1[1U] = _S80;
            uint device* _S81 = (&kernelContext_1)->k_0+(_S77 + 1U);
            float _S82 = attnLo_0(*_S81);
            kf_1[2U] = _S82;
            float _S83 = attnHi_0(*_S81);
            kf_1[3U] = _S83;
            uint device* _S84 = (&kernelContext_1)->k_0+(_S77 + 2U);
            float _S85 = attnLo_0(*_S84);
            kf_1[4U] = _S85;
            float _S86 = attnHi_0(*_S84);
            kf_1[5U] = _S86;
            uint device* _S87 = (&kernelContext_1)->k_0+(_S77 + 3U);
            float _S88 = attnLo_0(*_S87);
            kf_1[6U] = _S88;
            float _S89 = attnHi_0(*_S87);
            kf_1[7U] = _S89;
            float a_2 = fma(qv_0[0U][7U], _S89, fma(qv_0[0U][6U], _S88, fma(qv_0[0U][5U], _S86, fma(qv_0[0U][4U], _S85, fma(qv_0[0U][3U], _S83, fma(qv_0[0U][2U], _S82, fma(qv_0[0U][1U], _S80, fma(qv_0[0U][0U], _S79, 0.0))))))));
            int _S90 = int(_S12 ^ 16U);
            float _S91 = (simd_shuffle((a_2), ushort((_S90))));
            float a_3 = a_2 + _S91;
            int _S92 = int(_S12 ^ 8U);
            float _S93 = (simd_shuffle((a_3), ushort((_S92))));
            float a_4 = a_3 + _S93;
            int _S94 = int(_S12 ^ 4U);
            float _S95 = (simd_shuffle((a_4), ushort((_S94))));
            float a_5 = a_4 + _S95;
            int _S96 = int(_S12 ^ 2U);
            float _S97 = (simd_shuffle((a_5), ushort((_S96))));
            float a_6 = a_5 + _S97;
            int _S98 = int(_S12 ^ 1U);
            float _S99 = (simd_shuffle((a_6), ushort((_S98))));
            float a_7 = a_6 + _S99;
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
            bool _S100 = _S12 == j_0;
            if(_S100)
            {
                _S75 = attended_3;
            }
            else
            {
                _S75 = false;
            }
            if(_S75)
            {
                sj_0[0U] = (&kernelContext_1)->p_2->scale_0 * a_7;
            }
            float a_8 = fma(qv_0[1U][7U], kf_1[7U], fma(qv_0[1U][6U], kf_1[6U], fma(qv_0[1U][5U], kf_1[5U], fma(qv_0[1U][4U], kf_1[4U], fma(qv_0[1U][3U], kf_1[3U], fma(qv_0[1U][2U], kf_1[2U], fma(qv_0[1U][1U], kf_1[1U], fma(qv_0[1U][0U], kf_1[0U], 0.0))))))));
            float _S101 = (simd_shuffle((a_8), ushort((_S90))));
            float a_9 = a_8 + _S101;
            float _S102 = (simd_shuffle((a_9), ushort((_S92))));
            float a_10 = a_9 + _S102;
            float _S103 = (simd_shuffle((a_10), ushort((_S94))));
            float a_11 = a_10 + _S103;
            float _S104 = (simd_shuffle((a_11), ushort((_S96))));
            float a_12 = a_11 + _S104;
            float _S105 = (simd_shuffle((a_12), ushort((_S98))));
            float a_13 = a_12 + _S105;
            if(vu_0[1U])
            {
                _S74 = key_1 < vn_0[1U];
            }
            else
            {
                _S74 = false;
            }
            if(_S74)
            {
                attended_2 = key_1 >= vw_0[1U];
            }
            else
            {
                attended_2 = false;
            }
            if(_S100)
            {
                _S73 = attended_2;
            }
            else
            {
                _S73 = false;
            }
            if(_S73)
            {
                sj_0[1U] = (&kernelContext_1)->p_2->scale_0 * a_13;
            }
            float a_14 = fma(qv_0[2U][7U], kf_1[7U], fma(qv_0[2U][6U], kf_1[6U], fma(qv_0[2U][5U], kf_1[5U], fma(qv_0[2U][4U], kf_1[4U], fma(qv_0[2U][3U], kf_1[3U], fma(qv_0[2U][2U], kf_1[2U], fma(qv_0[2U][1U], kf_1[1U], fma(qv_0[2U][0U], kf_1[0U], 0.0))))))));
            float _S106 = (simd_shuffle((a_14), ushort((_S90))));
            float a_15 = a_14 + _S106;
            float _S107 = (simd_shuffle((a_15), ushort((_S92))));
            float a_16 = a_15 + _S107;
            float _S108 = (simd_shuffle((a_16), ushort((_S94))));
            float a_17 = a_16 + _S108;
            float _S109 = (simd_shuffle((a_17), ushort((_S96))));
            float a_18 = a_17 + _S109;
            float _S110 = (simd_shuffle((a_18), ushort((_S98))));
            float a_19 = a_18 + _S110;
            if(vu_0[2U])
            {
                _S72 = key_1 < vn_0[2U];
            }
            else
            {
                _S72 = false;
            }
            if(_S72)
            {
                attended_1 = key_1 >= vw_0[2U];
            }
            else
            {
                attended_1 = false;
            }
            if(_S100)
            {
                _S71 = attended_1;
            }
            else
            {
                _S71 = false;
            }
            if(_S71)
            {
                sj_0[2U] = (&kernelContext_1)->p_2->scale_0 * a_19;
            }
            float a_20 = fma(qv_0[3U][7U], kf_1[7U], fma(qv_0[3U][6U], kf_1[6U], fma(qv_0[3U][5U], kf_1[5U], fma(qv_0[3U][4U], kf_1[4U], fma(qv_0[3U][3U], kf_1[3U], fma(qv_0[3U][2U], kf_1[2U], fma(qv_0[3U][1U], kf_1[1U], fma(qv_0[3U][0U], kf_1[0U], 0.0))))))));
            float _S111 = (simd_shuffle((a_20), ushort((_S90))));
            float a_21 = a_20 + _S111;
            float _S112 = (simd_shuffle((a_21), ushort((_S92))));
            float a_22 = a_21 + _S112;
            float _S113 = (simd_shuffle((a_22), ushort((_S94))));
            float a_23 = a_22 + _S113;
            float _S114 = (simd_shuffle((a_23), ushort((_S96))));
            float a_24 = a_23 + _S114;
            float _S115 = (simd_shuffle((a_24), ushort((_S98))));
            float a_25 = a_24 + _S115;
            if(vu_0[3U])
            {
                _S70 = key_1 < vn_0[3U];
            }
            else
            {
                _S70 = false;
            }
            if(_S70)
            {
                attended_0 = key_1 >= vw_0[3U];
            }
            else
            {
                attended_0 = false;
            }
            if(_S100)
            {
                _S69 = attended_0;
            }
            else
            {
                _S69 = false;
            }
            if(_S69)
            {
                sj_0[3U] = (&kernelContext_1)->p_2->scale_0 * a_25;
            }
            j_0 = j_0 + 1U;
        }
        thread array<float, int(4)> pw_0;
        thread array<float, int(4)> av_0;
        thread array<uint, int(4)> lo_0;
        thread array<uint, int(4)> hi_0;
        uint _S116 = max(b_2, vw_0[0U]);
        uint _S117 = b_2 + _S68;
        uint _S118 = min(_S117, vn_0[0U]);
        bool _S119 = _S116 < _S118;
        if(_S119)
        {
            _S19 = vu_0[0U];
        }
        else
        {
            _S19 = false;
        }
        uint _S120;
        if(_S19)
        {
            _S120 = _S116 - b_2;
        }
        else
        {
            _S120 = 0U;
        }
        lo_0[0U] = _S120;
        if(_S119)
        {
            attended_3 = vu_0[0U];
        }
        else
        {
            attended_3 = false;
        }
        uint _S121;
        if(attended_3)
        {
            _S121 = _S118 - b_2;
        }
        else
        {
            _S121 = 0U;
        }
        hi_0[0U] = _S121;
        pw_0[0U] = 0.0;
        av_0[0U] = 1.0;
        float _S122;
        float _S123;
        if((lo_0[0U]) < _S121)
        {
            float _S124 = simd_max(sj_0[0U]);
            float _S125 = max(m_0[0U], _S124);
            if((m_0[0U]) == _S18)
            {
                _S122 = 0.0;
            }
            else
            {
                _S122 = attentionExp_0(m_0[0U] - _S125);
            }
            av_0[0U] = _S122;
            if((sj_0[0U]) == _S18)
            {
                _S123 = 0.0;
            }
            else
            {
                _S123 = attentionExp_0(sj_0[0U] - _S125);
            }
            pw_0[0U] = _S123;
            m_0[0U] = _S125;
            l_0[0U] = l_0[0U] * av_0[0U];
            acc_0[0U][0U] = acc_0[0U][0U] * av_0[0U];
            acc_0[0U][1U] = acc_0[0U][1U] * av_0[0U];
            acc_0[0U][2U] = acc_0[0U][2U] * av_0[0U];
            acc_0[0U][3U] = acc_0[0U][3U] * av_0[0U];
            acc_0[0U][4U] = acc_0[0U][4U] * av_0[0U];
            acc_0[0U][5U] = acc_0[0U][5U] * av_0[0U];
            acc_0[0U][6U] = acc_0[0U][6U] * av_0[0U];
            acc_0[0U][7U] = acc_0[0U][7U] * av_0[0U];
        }
        uint _S126 = max(b_2, vw_0[1U]);
        uint _S127 = min(_S117, vn_0[1U]);
        bool _S128 = _S126 < _S127;
        if(_S128)
        {
            _S75 = vu_0[1U];
        }
        else
        {
            _S75 = false;
        }
        uint _S129;
        if(_S75)
        {
            _S129 = _S126 - b_2;
        }
        else
        {
            _S129 = 0U;
        }
        lo_0[1U] = _S129;
        if(_S128)
        {
            _S74 = vu_0[1U];
        }
        else
        {
            _S74 = false;
        }
        uint _S130;
        if(_S74)
        {
            _S130 = _S127 - b_2;
        }
        else
        {
            _S130 = 0U;
        }
        hi_0[1U] = _S130;
        pw_0[1U] = 0.0;
        av_0[1U] = 1.0;
        if((lo_0[1U]) < _S130)
        {
            float _S131 = simd_max(sj_0[1U]);
            float _S132 = max(m_0[1U], _S131);
            if((m_0[1U]) == _S18)
            {
                _S122 = 0.0;
            }
            else
            {
                _S122 = attentionExp_0(m_0[1U] - _S132);
            }
            av_0[1U] = _S122;
            if((sj_0[1U]) == _S18)
            {
                _S123 = 0.0;
            }
            else
            {
                _S123 = attentionExp_0(sj_0[1U] - _S132);
            }
            pw_0[1U] = _S123;
            m_0[1U] = _S132;
            l_0[1U] = l_0[1U] * av_0[1U];
            acc_0[1U][0U] = acc_0[1U][0U] * av_0[1U];
            acc_0[1U][1U] = acc_0[1U][1U] * av_0[1U];
            acc_0[1U][2U] = acc_0[1U][2U] * av_0[1U];
            acc_0[1U][3U] = acc_0[1U][3U] * av_0[1U];
            acc_0[1U][4U] = acc_0[1U][4U] * av_0[1U];
            acc_0[1U][5U] = acc_0[1U][5U] * av_0[1U];
            acc_0[1U][6U] = acc_0[1U][6U] * av_0[1U];
            acc_0[1U][7U] = acc_0[1U][7U] * av_0[1U];
        }
        uint _S133 = max(b_2, vw_0[2U]);
        uint _S134 = min(_S117, vn_0[2U]);
        bool _S135 = _S133 < _S134;
        if(_S135)
        {
            attended_2 = vu_0[2U];
        }
        else
        {
            attended_2 = false;
        }
        uint _S136;
        if(attended_2)
        {
            _S136 = _S133 - b_2;
        }
        else
        {
            _S136 = 0U;
        }
        lo_0[2U] = _S136;
        if(_S135)
        {
            _S73 = vu_0[2U];
        }
        else
        {
            _S73 = false;
        }
        uint _S137;
        if(_S73)
        {
            _S137 = _S134 - b_2;
        }
        else
        {
            _S137 = 0U;
        }
        hi_0[2U] = _S137;
        pw_0[2U] = 0.0;
        av_0[2U] = 1.0;
        if((lo_0[2U]) < _S137)
        {
            float _S138 = simd_max(sj_0[2U]);
            float _S139 = max(m_0[2U], _S138);
            if((m_0[2U]) == _S18)
            {
                _S122 = 0.0;
            }
            else
            {
                _S122 = attentionExp_0(m_0[2U] - _S139);
            }
            av_0[2U] = _S122;
            if((sj_0[2U]) == _S18)
            {
                _S123 = 0.0;
            }
            else
            {
                _S123 = attentionExp_0(sj_0[2U] - _S139);
            }
            pw_0[2U] = _S123;
            m_0[2U] = _S139;
            l_0[2U] = l_0[2U] * av_0[2U];
            acc_0[2U][0U] = acc_0[2U][0U] * av_0[2U];
            acc_0[2U][1U] = acc_0[2U][1U] * av_0[2U];
            acc_0[2U][2U] = acc_0[2U][2U] * av_0[2U];
            acc_0[2U][3U] = acc_0[2U][3U] * av_0[2U];
            acc_0[2U][4U] = acc_0[2U][4U] * av_0[2U];
            acc_0[2U][5U] = acc_0[2U][5U] * av_0[2U];
            acc_0[2U][6U] = acc_0[2U][6U] * av_0[2U];
            acc_0[2U][7U] = acc_0[2U][7U] * av_0[2U];
        }
        uint _S140 = max(b_2, vw_0[3U]);
        uint _S141 = min(_S117, vn_0[3U]);
        bool _S142 = _S140 < _S141;
        if(_S142)
        {
            _S72 = vu_0[3U];
        }
        else
        {
            _S72 = false;
        }
        uint _S143;
        if(_S72)
        {
            _S143 = _S140 - b_2;
        }
        else
        {
            _S143 = 0U;
        }
        lo_0[3U] = _S143;
        if(_S142)
        {
            attended_1 = vu_0[3U];
        }
        else
        {
            attended_1 = false;
        }
        uint _S144;
        if(attended_1)
        {
            _S144 = _S141 - b_2;
        }
        else
        {
            _S144 = 0U;
        }
        hi_0[3U] = _S144;
        pw_0[3U] = 0.0;
        av_0[3U] = 1.0;
        if((lo_0[3U]) < _S144)
        {
            float _S145 = simd_max(sj_0[3U]);
            float _S146 = max(m_0[3U], _S145);
            if((m_0[3U]) == _S18)
            {
                _S122 = 0.0;
            }
            else
            {
                _S122 = attentionExp_0(m_0[3U] - _S146);
            }
            av_0[3U] = _S122;
            if((sj_0[3U]) == _S18)
            {
                _S123 = 0.0;
            }
            else
            {
                _S123 = attentionExp_0(sj_0[3U] - _S146);
            }
            pw_0[3U] = _S123;
            m_0[3U] = _S146;
            l_0[3U] = l_0[3U] * av_0[3U];
            acc_0[3U][0U] = acc_0[3U][0U] * av_0[3U];
            acc_0[3U][1U] = acc_0[3U][1U] * av_0[3U];
            acc_0[3U][2U] = acc_0[3U][2U] * av_0[3U];
            acc_0[3U][3U] = acc_0[3U][3U] * av_0[3U];
            acc_0[3U][4U] = acc_0[3U][4U] * av_0[3U];
            acc_0[3U][5U] = acc_0[3U][5U] * av_0[3U];
            acc_0[3U][6U] = acc_0[3U][6U] * av_0[3U];
            acc_0[3U][7U] = acc_0[3U][7U] * av_0[3U];
        }
        uint j_1 = 0U;
        for(;;)
        {
            if(j_1 < _S68)
            {
            }
            else
            {
                break;
            }
            uint _S147 = kvRow_0(_S14, b_2 + j_1, &kernelContext_1);
            uint _S148 = _S147 + _S30;
            thread array<float, int(8)> vf_0;
            uint device* _S149 = (&kernelContext_1)->v_0+_S148;
            vf_0[0U] = attnLo_0(*_S149);
            vf_0[1U] = attnHi_0(*_S149);
            uint device* _S150 = (&kernelContext_1)->v_0+(_S148 + 1U);
            vf_0[2U] = attnLo_0(*_S150);
            vf_0[3U] = attnHi_0(*_S150);
            uint device* _S151 = (&kernelContext_1)->v_0+(_S148 + 2U);
            vf_0[4U] = attnLo_0(*_S151);
            vf_0[5U] = attnHi_0(*_S151);
            uint device* _S152 = (&kernelContext_1)->v_0+(_S148 + 3U);
            vf_0[6U] = attnLo_0(*_S152);
            vf_0[7U] = attnHi_0(*_S152);
            for(;;)
            {
                for(;;)
                {
                    for(;;)
                    {
                        if(j_1 < lo_0[0U])
                        {
                            _S71 = true;
                        }
                        else
                        {
                            _S71 = j_1 >= hi_0[0U];
                        }
                        if(_S71)
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((pw_0[0U]), ushort((int(j_1)))));
                        l_0[0U] = l_0[0U] + pj_0;
                        acc_0[0U][0U] = fma(pj_0, vf_0[0U], acc_0[0U][0U]);
                        acc_0[0U][1U] = fma(pj_0, vf_0[1U], acc_0[0U][1U]);
                        acc_0[0U][2U] = fma(pj_0, vf_0[2U], acc_0[0U][2U]);
                        acc_0[0U][3U] = fma(pj_0, vf_0[3U], acc_0[0U][3U]);
                        acc_0[0U][4U] = fma(pj_0, vf_0[4U], acc_0[0U][4U]);
                        acc_0[0U][5U] = fma(pj_0, vf_0[5U], acc_0[0U][5U]);
                        acc_0[0U][6U] = fma(pj_0, vf_0[6U], acc_0[0U][6U]);
                        acc_0[0U][7U] = fma(pj_0, vf_0[7U], acc_0[0U][7U]);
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
                            _S70 = true;
                        }
                        else
                        {
                            _S70 = j_1 >= hi_0[1U];
                        }
                        if(_S70)
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((pw_0[1U]), ushort((int(j_1)))));
                        l_0[1U] = l_0[1U] + pj_1;
                        acc_0[1U][0U] = fma(pj_1, vf_0[0U], acc_0[1U][0U]);
                        acc_0[1U][1U] = fma(pj_1, vf_0[1U], acc_0[1U][1U]);
                        acc_0[1U][2U] = fma(pj_1, vf_0[2U], acc_0[1U][2U]);
                        acc_0[1U][3U] = fma(pj_1, vf_0[3U], acc_0[1U][3U]);
                        acc_0[1U][4U] = fma(pj_1, vf_0[4U], acc_0[1U][4U]);
                        acc_0[1U][5U] = fma(pj_1, vf_0[5U], acc_0[1U][5U]);
                        acc_0[1U][6U] = fma(pj_1, vf_0[6U], acc_0[1U][6U]);
                        acc_0[1U][7U] = fma(pj_1, vf_0[7U], acc_0[1U][7U]);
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
                        acc_0[2U][4U] = fma(pj_2, vf_0[4U], acc_0[2U][4U]);
                        acc_0[2U][5U] = fma(pj_2, vf_0[5U], acc_0[2U][5U]);
                        acc_0[2U][6U] = fma(pj_2, vf_0[6U], acc_0[2U][6U]);
                        acc_0[2U][7U] = fma(pj_2, vf_0[7U], acc_0[2U][7U]);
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
                            _S69 = true;
                        }
                        else
                        {
                            _S69 = j_1 >= hi_0[3U];
                        }
                        if(_S69)
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((pw_0[3U]), ushort((int(j_1)))));
                        l_0[3U] = l_0[3U] + pj_3;
                        acc_0[3U][0U] = fma(pj_3, vf_0[0U], acc_0[3U][0U]);
                        acc_0[3U][1U] = fma(pj_3, vf_0[1U], acc_0[3U][1U]);
                        acc_0[3U][2U] = fma(pj_3, vf_0[2U], acc_0[3U][2U]);
                        acc_0[3U][3U] = fma(pj_3, vf_0[3U], acc_0[3U][3U]);
                        acc_0[3U][4U] = fma(pj_3, vf_0[4U], acc_0[3U][4U]);
                        acc_0[3U][5U] = fma(pj_3, vf_0[5U], acc_0[3U][5U]);
                        acc_0[3U][6U] = fma(pj_3, vf_0[6U], acc_0[3U][6U]);
                        acc_0[3U][7U] = fma(pj_3, vf_0[7U], acc_0[3U][7U]);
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
    uint _S153 = decode2AccBase_0((&kernelContext_1)->p_2);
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
                uint _S154 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S155 = _S20 / hpk_0;
                uint row_6 = _S154 + _S155;
                uint _S156 = _S20 % hpk_0;
                uint _S157 = decode2Partial_0((&kernelContext_1)->p_2, row_6, _S25 + _S156, part_1);
                if(_S12 == 0U)
                {
                    uint _S158 = 2U * _S157;
                    *((&kernelContext_1)->partials_0+_S158) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S158 + 1U)) = l_0[0U];
                }
                uint _S159 = _S153 + _S157 * 256U + _S12 * 2U * 4U;
                *((&kernelContext_1)->partials_0+_S159) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S159 + 1U)) = acc_0[0U][1U];
                *((&kernelContext_1)->partials_0+(_S159 + 2U)) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S159 + 3U)) = acc_0[0U][3U];
                *((&kernelContext_1)->partials_0+(_S159 + 4U)) = acc_0[0U][4U];
                *((&kernelContext_1)->partials_0+(_S159 + 5U)) = acc_0[0U][5U];
                *((&kernelContext_1)->partials_0+(_S159 + 6U)) = acc_0[0U][6U];
                *((&kernelContext_1)->partials_0+(_S159 + 7U)) = acc_0[0U][7U];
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
                uint _S160 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S161 = vi_0 / hpk_0;
                uint row_7 = _S160 + _S161;
                uint _S162 = vi_0 % hpk_0;
                uint _S163 = decode2Partial_0((&kernelContext_1)->p_2, row_7, _S25 + _S162, part_1);
                if(_S12 == 0U)
                {
                    uint _S164 = 2U * _S163;
                    *((&kernelContext_1)->partials_0+_S164) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S164 + 1U)) = l_0[1U];
                }
                uint _S165 = _S153 + _S163 * 256U + _S12 * 2U * 4U;
                *((&kernelContext_1)->partials_0+_S165) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S165 + 1U)) = acc_0[1U][1U];
                *((&kernelContext_1)->partials_0+(_S165 + 2U)) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S165 + 3U)) = acc_0[1U][3U];
                *((&kernelContext_1)->partials_0+(_S165 + 4U)) = acc_0[1U][4U];
                *((&kernelContext_1)->partials_0+(_S165 + 5U)) = acc_0[1U][5U];
                *((&kernelContext_1)->partials_0+(_S165 + 6U)) = acc_0[1U][6U];
                *((&kernelContext_1)->partials_0+(_S165 + 7U)) = acc_0[1U][7U];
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
                uint _S166 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S167 = vi_1 / hpk_0;
                uint row_8 = _S166 + _S167;
                uint _S168 = vi_1 % hpk_0;
                uint _S169 = decode2Partial_0((&kernelContext_1)->p_2, row_8, _S25 + _S168, part_1);
                if(_S12 == 0U)
                {
                    uint _S170 = 2U * _S169;
                    *((&kernelContext_1)->partials_0+_S170) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S170 + 1U)) = l_0[2U];
                }
                uint _S171 = _S153 + _S169 * 256U + _S12 * 2U * 4U;
                *((&kernelContext_1)->partials_0+_S171) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S171 + 1U)) = acc_0[2U][1U];
                *((&kernelContext_1)->partials_0+(_S171 + 2U)) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S171 + 3U)) = acc_0[2U][3U];
                *((&kernelContext_1)->partials_0+(_S171 + 4U)) = acc_0[2U][4U];
                *((&kernelContext_1)->partials_0+(_S171 + 5U)) = acc_0[2U][5U];
                *((&kernelContext_1)->partials_0+(_S171 + 6U)) = acc_0[2U][6U];
                *((&kernelContext_1)->partials_0+(_S171 + 7U)) = acc_0[2U][7U];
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
                uint _S172 = (&kernelContext_1)->p_2->rowFirst_0;
                uint _S173 = vi_2 / hpk_0;
                uint row_9 = _S172 + _S173;
                uint _S174 = vi_2 % hpk_0;
                uint _S175 = decode2Partial_0((&kernelContext_1)->p_2, row_9, _S25 + _S174, part_1);
                if(_S12 == 0U)
                {
                    uint _S176 = 2U * _S175;
                    *((&kernelContext_1)->partials_0+_S176) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S176 + 1U)) = l_0[3U];
                }
                uint _S177 = _S153 + _S175 * 256U + _S12 * 2U * 4U;
                *((&kernelContext_1)->partials_0+_S177) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S177 + 1U)) = acc_0[3U][1U];
                *((&kernelContext_1)->partials_0+(_S177 + 2U)) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S177 + 3U)) = acc_0[3U][3U];
                *((&kernelContext_1)->partials_0+(_S177 + 4U)) = acc_0[3U][4U];
                *((&kernelContext_1)->partials_0+(_S177 + 5U)) = acc_0[3U][5U];
                *((&kernelContext_1)->partials_0+(_S177 + 6U)) = acc_0[3U][6U];
                *((&kernelContext_1)->partials_0+(_S177 + 7U)) = acc_0[3U][7U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

