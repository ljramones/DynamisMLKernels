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

float attnHi_0(uint w_0)
{
    return (as_type<half>((ushort)((w_0 >> 16U))));
}

float attnLo_0(uint w_1)
{
    return (as_type<half>((ushort)((w_1 & 65535U))));
}

float half16_0(uint w_2, uint i_0)
{
    float _S4;
    if((i_0 & 1U) != 0U)
    {
        _S4 = attnHi_0(w_2);
    }
    else
    {
        _S4 = attnLo_0(w_2);
    }
    return _S4;
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_2;
    uint device* q_0;
    uint device* table_0;
    uint device* k_0;
    uint device* v_0;
    float device* partials_0;
    array<float, int(4)> threadgroup* sm_0;
    array<float, int(4)> threadgroup* sl_0;
    array<array<float, int(128)>, int(4)> threadgroup* sacc_0;
};

uint kvRow_0(uint kvHead_0, uint key_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S5 = key_0 / kernelContext_0->p_2->pageSize_0;
    uint _S6 = (*(kernelContext_0->table_0+_S5) * kernelContext_0->p_2->kvHeads_0 + kvHead_0) * kernelContext_0->p_2->pageSize_0;
    uint _S7 = key_0 % kernelContext_0->p_2->pageSize_0;
    return (_S6 + _S7) * 64U;
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S8;
    if(a_0 == 0.0)
    {
        _S8 = b_0 == 0.0;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        _S8 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        return b_0;
    }
    float _S9;
    if(a_0 >= b_0)
    {
        _S9 = a_0;
    }
    else
    {
        _S9 = b_0;
    }
    return _S9;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S10;
    if(a_1 == 0.0)
    {
        _S10 = b_1 == 0.0;
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        _S10 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        return b_1;
    }
    float _S11;
    if(a_1 <= b_1)
    {
        _S11 = a_1;
    }
    else
    {
        _S11 = b_1;
    }
    return _S11;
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
    float _S12;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S12 = reproducibleExp_0(x_1);
    }
    else
    {
        _S12 = exp(x_1);
    }
    return _S12;
}

[[kernel]] void attn_decode3_128_4(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_3 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    bool _S13;
    bool l23_0;
    bool _S14;
    bool l01_0;
    bool _S15;
    float scored_0;
    float sj_0;
    float scored_1;
    float sj_1;
    float scored_2;
    uint j0_0;
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_2 = p_3;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<float, int(4)> sm_1;
    (&kernelContext_1)->sm_0 = &sm_1;
    threadgroup array<float, int(4)> sl_1;
    (&kernelContext_1)->sl_0 = &sl_1;
    threadgroup array<array<float, int(128)>, int(4)> sacc_1;
    (&kernelContext_1)->sacc_0 = &sacc_1;
    uint tid_0 = local_0.x;
    uint lane_0 = tid_0 % 32U;
    uint s_0 = tid_0 / 32U;
    uint g_0 = group_0.x;
    uint head_0 = group_0.y;
    uint row_1 = p_3->rowFirst_0 + group_0.z;
    uint _S16 = p_3->heads_0 / p_3->kvHeads_0;
    uint _S17 = head_0 / _S16;
    uint _S18 = decode2Keys_0((&kernelContext_1)->p_2, row_1);
    uint _S19 = decode2WindowStart_0((&kernelContext_1)->p_2, _S18);
    uint stream_0 = g_0 * 4U + s_0;
    uint _S20 = (_S18 + 32U - 1U) / 32U;
    float negInf_0 = (as_type<float>((4286578688U)));
    uint _S21 = lane_0 % 4U;
    uint _S22 = lane_0 / 4U;
    uint _S23 = (head_0 * (&kernelContext_1)->p_2->queries_0 + row_1) * 128U;
    uint _S24 = _S21 * 4U;
    thread array<array<float, int(4)>, int(8)> qc_0;
    qc_0[0U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S24) / 2U), _S24);
    uint dim_0 = _S24 + 1U;
    qc_0[0U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_0) / 2U), dim_0);
    uint dim_1 = _S24 + 2U;
    qc_0[0U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_1) / 2U), dim_1);
    uint dim_2 = _S24 + 3U;
    qc_0[0U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_2) / 2U), dim_2);
    uint _S25 = _S21 + 4U;
    uint _S26 = _S25 * 4U;
    qc_0[1U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S26) / 2U), _S26);
    uint dim_3 = _S26 + 1U;
    qc_0[1U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_3) / 2U), dim_3);
    uint dim_4 = _S26 + 2U;
    qc_0[1U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_4) / 2U), dim_4);
    uint dim_5 = _S26 + 3U;
    qc_0[1U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_5) / 2U), dim_5);
    uint _S27 = _S21 + 8U;
    uint _S28 = _S27 * 4U;
    qc_0[2U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S28) / 2U), _S28);
    uint dim_6 = _S28 + 1U;
    qc_0[2U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_6) / 2U), dim_6);
    uint dim_7 = _S28 + 2U;
    qc_0[2U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_7) / 2U), dim_7);
    uint dim_8 = _S28 + 3U;
    qc_0[2U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_8) / 2U), dim_8);
    uint _S29 = _S21 + 12U;
    uint _S30 = _S29 * 4U;
    qc_0[3U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S30) / 2U), _S30);
    uint dim_9 = _S30 + 1U;
    qc_0[3U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_9) / 2U), dim_9);
    uint dim_10 = _S30 + 2U;
    qc_0[3U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_10) / 2U), dim_10);
    uint dim_11 = _S30 + 3U;
    qc_0[3U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_11) / 2U), dim_11);
    uint _S31 = _S21 + 16U;
    uint _S32 = _S31 * 4U;
    qc_0[4U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S32) / 2U), _S32);
    uint dim_12 = _S32 + 1U;
    qc_0[4U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_12) / 2U), dim_12);
    uint dim_13 = _S32 + 2U;
    qc_0[4U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_13) / 2U), dim_13);
    uint dim_14 = _S32 + 3U;
    qc_0[4U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_14) / 2U), dim_14);
    uint _S33 = _S21 + 20U;
    uint _S34 = _S33 * 4U;
    qc_0[5U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S34) / 2U), _S34);
    uint dim_15 = _S34 + 1U;
    qc_0[5U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_15) / 2U), dim_15);
    uint dim_16 = _S34 + 2U;
    qc_0[5U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_16) / 2U), dim_16);
    uint dim_17 = _S34 + 3U;
    qc_0[5U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_17) / 2U), dim_17);
    uint _S35 = _S21 + 24U;
    uint _S36 = _S35 * 4U;
    qc_0[6U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S36) / 2U), _S36);
    uint dim_18 = _S36 + 1U;
    qc_0[6U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_18) / 2U), dim_18);
    uint dim_19 = _S36 + 2U;
    qc_0[6U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_19) / 2U), dim_19);
    uint dim_20 = _S36 + 3U;
    qc_0[6U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_20) / 2U), dim_20);
    uint _S37 = _S21 + 28U;
    uint _S38 = _S37 * 4U;
    qc_0[7U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S38) / 2U), _S38);
    uint dim_21 = _S38 + 1U;
    qc_0[7U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_21) / 2U), dim_21);
    uint dim_22 = _S38 + 2U;
    qc_0[7U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_22) / 2U), dim_22);
    uint dim_23 = _S38 + 3U;
    qc_0[7U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_23) / 2U), dim_23);
    thread array<float, int(4)> acc_0;
    acc_0[0U] = 0.0;
    acc_0[1U] = 0.0;
    acc_0[2U] = 0.0;
    acc_0[3U] = 0.0;
    uint c_1 = stream_0;
    float m_0 = negInf_0;
    float l_0 = 0.0;
    for(;;)
    {
        if(c_1 < _S20)
        {
        }
        else
        {
            break;
        }
        uint b_2 = c_1 * 32U;
        uint _S39 = max(b_2, _S19);
        uint _S40 = min(b_2 + 32U, _S18);
        float l_1;
        if(_S39 >= _S40)
        {
            l_1 = l_0;
            c_1 = c_1 + 128U;
            l_0 = l_1;
            continue;
        }
        uint key_1 = b_2 + _S22;
        thread array<float, int(8)> ch_0;
        ch_0[0U] = 0.0;
        ch_0[1U] = 0.0;
        ch_0[2U] = 0.0;
        ch_0[3U] = 0.0;
        ch_0[4U] = 0.0;
        ch_0[5U] = 0.0;
        ch_0[6U] = 0.0;
        ch_0[7U] = 0.0;
        bool _S41 = key_1 < _S40;
        if(_S41)
        {
            _S15 = key_1 >= _S39;
        }
        else
        {
            _S15 = false;
        }
        if(_S15)
        {
            uint _S42 = kvRow_0(_S17, key_1, &kernelContext_1);
            thread array<uint, int(2)> kw_0;
            uint _S43 = _S42 + _S21 * 2U;
            uint device* _S44 = (&kernelContext_1)->k_0+_S43;
            kw_0[0U] = *_S44;
            uint device* _S45 = (&kernelContext_1)->k_0+(_S43 + 1U);
            kw_0[1U] = *_S45;
            ch_0[0U] = fma(qc_0[0U][3U], attnHi_0(*_S45), fma(qc_0[0U][2U], attnLo_0(*_S45), fma(qc_0[0U][1U], attnHi_0(*_S44), fma(qc_0[0U][0U], attnLo_0(*_S44), ch_0[0U]))));
            thread array<uint, int(2)> kw_1;
            uint _S46 = _S42 + _S25 * 2U;
            uint device* _S47 = (&kernelContext_1)->k_0+_S46;
            kw_1[0U] = *_S47;
            uint device* _S48 = (&kernelContext_1)->k_0+(_S46 + 1U);
            kw_1[1U] = *_S48;
            ch_0[1U] = fma(qc_0[1U][3U], attnHi_0(*_S48), fma(qc_0[1U][2U], attnLo_0(*_S48), fma(qc_0[1U][1U], attnHi_0(*_S47), fma(qc_0[1U][0U], attnLo_0(*_S47), ch_0[1U]))));
            thread array<uint, int(2)> kw_2;
            uint _S49 = _S42 + _S27 * 2U;
            uint device* _S50 = (&kernelContext_1)->k_0+_S49;
            kw_2[0U] = *_S50;
            uint device* _S51 = (&kernelContext_1)->k_0+(_S49 + 1U);
            kw_2[1U] = *_S51;
            ch_0[2U] = fma(qc_0[2U][3U], attnHi_0(*_S51), fma(qc_0[2U][2U], attnLo_0(*_S51), fma(qc_0[2U][1U], attnHi_0(*_S50), fma(qc_0[2U][0U], attnLo_0(*_S50), ch_0[2U]))));
            thread array<uint, int(2)> kw_3;
            uint _S52 = _S42 + _S29 * 2U;
            uint device* _S53 = (&kernelContext_1)->k_0+_S52;
            kw_3[0U] = *_S53;
            uint device* _S54 = (&kernelContext_1)->k_0+(_S52 + 1U);
            kw_3[1U] = *_S54;
            ch_0[3U] = fma(qc_0[3U][3U], attnHi_0(*_S54), fma(qc_0[3U][2U], attnLo_0(*_S54), fma(qc_0[3U][1U], attnHi_0(*_S53), fma(qc_0[3U][0U], attnLo_0(*_S53), ch_0[3U]))));
            thread array<uint, int(2)> kw_4;
            uint _S55 = _S42 + _S31 * 2U;
            uint device* _S56 = (&kernelContext_1)->k_0+_S55;
            kw_4[0U] = *_S56;
            uint device* _S57 = (&kernelContext_1)->k_0+(_S55 + 1U);
            kw_4[1U] = *_S57;
            ch_0[4U] = fma(qc_0[4U][3U], attnHi_0(*_S57), fma(qc_0[4U][2U], attnLo_0(*_S57), fma(qc_0[4U][1U], attnHi_0(*_S56), fma(qc_0[4U][0U], attnLo_0(*_S56), ch_0[4U]))));
            thread array<uint, int(2)> kw_5;
            uint _S58 = _S42 + _S33 * 2U;
            uint device* _S59 = (&kernelContext_1)->k_0+_S58;
            kw_5[0U] = *_S59;
            uint device* _S60 = (&kernelContext_1)->k_0+(_S58 + 1U);
            kw_5[1U] = *_S60;
            ch_0[5U] = fma(qc_0[5U][3U], attnHi_0(*_S60), fma(qc_0[5U][2U], attnLo_0(*_S60), fma(qc_0[5U][1U], attnHi_0(*_S59), fma(qc_0[5U][0U], attnLo_0(*_S59), ch_0[5U]))));
            thread array<uint, int(2)> kw_6;
            uint _S61 = _S42 + _S35 * 2U;
            uint device* _S62 = (&kernelContext_1)->k_0+_S61;
            kw_6[0U] = *_S62;
            uint device* _S63 = (&kernelContext_1)->k_0+(_S61 + 1U);
            kw_6[1U] = *_S63;
            ch_0[6U] = fma(qc_0[6U][3U], attnHi_0(*_S63), fma(qc_0[6U][2U], attnLo_0(*_S63), fma(qc_0[6U][1U], attnHi_0(*_S62), fma(qc_0[6U][0U], attnLo_0(*_S62), ch_0[6U]))));
            thread array<uint, int(2)> kw_7;
            uint _S64 = _S42 + _S37 * 2U;
            uint device* _S65 = (&kernelContext_1)->k_0+_S64;
            kw_7[0U] = *_S65;
            uint device* _S66 = (&kernelContext_1)->k_0+(_S64 + 1U);
            kw_7[1U] = *_S66;
            ch_0[7U] = fma(qc_0[7U][3U], attnHi_0(*_S66), fma(qc_0[7U][2U], attnLo_0(*_S66), fma(qc_0[7U][1U], attnHi_0(*_S65), fma(qc_0[7U][0U], attnLo_0(*_S65), ch_0[7U]))));
        }
        float _S67 = ch_0[0U] + ch_0[4U];
        float _S68 = ch_0[1U] + ch_0[5U];
        float _S69 = ch_0[2U] + ch_0[6U];
        ch_0[2U] = _S69;
        float _S70 = ch_0[3U] + ch_0[7U];
        ch_0[3U] = _S70;
        ch_0[0U] = _S67 + _S69;
        ch_0[1U] = _S68 + _S70;
        float a_2 = ch_0[int(0)] + ch_0[int(1)];
        int _S71 = int(lane_0 ^ 2U);
        float _S72 = (simd_shuffle((a_2), ushort((_S71))));
        float a_3 = a_2 + _S72;
        int _S73 = int(lane_0 ^ 1U);
        float _S74 = (simd_shuffle((a_3), ushort((_S73))));
        float a_4 = a_3 + _S74;
        if(_S41)
        {
            l01_0 = key_1 >= _S39;
        }
        else
        {
            l01_0 = false;
        }
        if(l01_0)
        {
            scored_2 = (&kernelContext_1)->p_2->scale_0 * a_4;
        }
        else
        {
            scored_2 = negInf_0;
        }
        int _S75 = int(4U * (lane_0 % 8U));
        float mine_0 = (simd_shuffle((scored_2), ushort((_S75))));
        if((lane_0 / 8U) == 0U)
        {
            sj_1 = mine_0;
        }
        else
        {
            sj_1 = negInf_0;
        }
        uint key_2 = b_2 + (8U + _S22);
        thread array<float, int(8)> ch_1;
        ch_1[0U] = 0.0;
        ch_1[1U] = 0.0;
        ch_1[2U] = 0.0;
        ch_1[3U] = 0.0;
        ch_1[4U] = 0.0;
        ch_1[5U] = 0.0;
        ch_1[6U] = 0.0;
        ch_1[7U] = 0.0;
        bool _S76 = key_2 < _S40;
        if(_S76)
        {
            _S14 = key_2 >= _S39;
        }
        else
        {
            _S14 = false;
        }
        if(_S14)
        {
            uint _S77 = kvRow_0(_S17, key_2, &kernelContext_1);
            thread array<uint, int(2)> kw_8;
            uint _S78 = _S77 + _S21 * 2U;
            uint device* _S79 = (&kernelContext_1)->k_0+_S78;
            kw_8[0U] = *_S79;
            uint device* _S80 = (&kernelContext_1)->k_0+(_S78 + 1U);
            kw_8[1U] = *_S80;
            ch_1[0U] = fma(qc_0[0U][3U], attnHi_0(*_S80), fma(qc_0[0U][2U], attnLo_0(*_S80), fma(qc_0[0U][1U], attnHi_0(*_S79), fma(qc_0[0U][0U], attnLo_0(*_S79), ch_1[0U]))));
            thread array<uint, int(2)> kw_9;
            uint _S81 = _S77 + _S25 * 2U;
            uint device* _S82 = (&kernelContext_1)->k_0+_S81;
            kw_9[0U] = *_S82;
            uint device* _S83 = (&kernelContext_1)->k_0+(_S81 + 1U);
            kw_9[1U] = *_S83;
            ch_1[1U] = fma(qc_0[1U][3U], attnHi_0(*_S83), fma(qc_0[1U][2U], attnLo_0(*_S83), fma(qc_0[1U][1U], attnHi_0(*_S82), fma(qc_0[1U][0U], attnLo_0(*_S82), ch_1[1U]))));
            thread array<uint, int(2)> kw_10;
            uint _S84 = _S77 + _S27 * 2U;
            uint device* _S85 = (&kernelContext_1)->k_0+_S84;
            kw_10[0U] = *_S85;
            uint device* _S86 = (&kernelContext_1)->k_0+(_S84 + 1U);
            kw_10[1U] = *_S86;
            ch_1[2U] = fma(qc_0[2U][3U], attnHi_0(*_S86), fma(qc_0[2U][2U], attnLo_0(*_S86), fma(qc_0[2U][1U], attnHi_0(*_S85), fma(qc_0[2U][0U], attnLo_0(*_S85), ch_1[2U]))));
            thread array<uint, int(2)> kw_11;
            uint _S87 = _S77 + _S29 * 2U;
            uint device* _S88 = (&kernelContext_1)->k_0+_S87;
            kw_11[0U] = *_S88;
            uint device* _S89 = (&kernelContext_1)->k_0+(_S87 + 1U);
            kw_11[1U] = *_S89;
            ch_1[3U] = fma(qc_0[3U][3U], attnHi_0(*_S89), fma(qc_0[3U][2U], attnLo_0(*_S89), fma(qc_0[3U][1U], attnHi_0(*_S88), fma(qc_0[3U][0U], attnLo_0(*_S88), ch_1[3U]))));
            thread array<uint, int(2)> kw_12;
            uint _S90 = _S77 + _S31 * 2U;
            uint device* _S91 = (&kernelContext_1)->k_0+_S90;
            kw_12[0U] = *_S91;
            uint device* _S92 = (&kernelContext_1)->k_0+(_S90 + 1U);
            kw_12[1U] = *_S92;
            ch_1[4U] = fma(qc_0[4U][3U], attnHi_0(*_S92), fma(qc_0[4U][2U], attnLo_0(*_S92), fma(qc_0[4U][1U], attnHi_0(*_S91), fma(qc_0[4U][0U], attnLo_0(*_S91), ch_1[4U]))));
            thread array<uint, int(2)> kw_13;
            uint _S93 = _S77 + _S33 * 2U;
            uint device* _S94 = (&kernelContext_1)->k_0+_S93;
            kw_13[0U] = *_S94;
            uint device* _S95 = (&kernelContext_1)->k_0+(_S93 + 1U);
            kw_13[1U] = *_S95;
            ch_1[5U] = fma(qc_0[5U][3U], attnHi_0(*_S95), fma(qc_0[5U][2U], attnLo_0(*_S95), fma(qc_0[5U][1U], attnHi_0(*_S94), fma(qc_0[5U][0U], attnLo_0(*_S94), ch_1[5U]))));
            thread array<uint, int(2)> kw_14;
            uint _S96 = _S77 + _S35 * 2U;
            uint device* _S97 = (&kernelContext_1)->k_0+_S96;
            kw_14[0U] = *_S97;
            uint device* _S98 = (&kernelContext_1)->k_0+(_S96 + 1U);
            kw_14[1U] = *_S98;
            ch_1[6U] = fma(qc_0[6U][3U], attnHi_0(*_S98), fma(qc_0[6U][2U], attnLo_0(*_S98), fma(qc_0[6U][1U], attnHi_0(*_S97), fma(qc_0[6U][0U], attnLo_0(*_S97), ch_1[6U]))));
            thread array<uint, int(2)> kw_15;
            uint _S99 = _S77 + _S37 * 2U;
            uint device* _S100 = (&kernelContext_1)->k_0+_S99;
            kw_15[0U] = *_S100;
            uint device* _S101 = (&kernelContext_1)->k_0+(_S99 + 1U);
            kw_15[1U] = *_S101;
            ch_1[7U] = fma(qc_0[7U][3U], attnHi_0(*_S101), fma(qc_0[7U][2U], attnLo_0(*_S101), fma(qc_0[7U][1U], attnHi_0(*_S100), fma(qc_0[7U][0U], attnLo_0(*_S100), ch_1[7U]))));
        }
        float _S102 = ch_1[0U] + ch_1[4U];
        float _S103 = ch_1[1U] + ch_1[5U];
        float _S104 = ch_1[2U] + ch_1[6U];
        ch_1[2U] = _S104;
        float _S105 = ch_1[3U] + ch_1[7U];
        ch_1[3U] = _S105;
        ch_1[0U] = _S102 + _S104;
        ch_1[1U] = _S103 + _S105;
        float a_5 = ch_1[int(0)] + ch_1[int(1)];
        float _S106 = (simd_shuffle((a_5), ushort((_S71))));
        float a_6 = a_5 + _S106;
        float _S107 = (simd_shuffle((a_6), ushort((_S73))));
        float a_7 = a_6 + _S107;
        if(_S76)
        {
            l23_0 = key_2 >= _S39;
        }
        else
        {
            l23_0 = false;
        }
        if(l23_0)
        {
            scored_1 = (&kernelContext_1)->p_2->scale_0 * a_7;
        }
        else
        {
            scored_1 = negInf_0;
        }
        float mine_1 = (simd_shuffle((scored_1), ushort((_S75))));
        if((lane_0 / 8U) == 1U)
        {
            sj_0 = mine_1;
        }
        else
        {
            sj_0 = sj_1;
        }
        uint key_3 = b_2 + (16U + _S22);
        thread array<float, int(8)> ch_2;
        ch_2[0U] = 0.0;
        ch_2[1U] = 0.0;
        ch_2[2U] = 0.0;
        ch_2[3U] = 0.0;
        ch_2[4U] = 0.0;
        ch_2[5U] = 0.0;
        ch_2[6U] = 0.0;
        ch_2[7U] = 0.0;
        bool _S108 = key_3 < _S40;
        if(_S108)
        {
            _S13 = key_3 >= _S39;
        }
        else
        {
            _S13 = false;
        }
        if(_S13)
        {
            uint _S109 = kvRow_0(_S17, key_3, &kernelContext_1);
            thread array<uint, int(2)> kw_16;
            uint _S110 = _S109 + _S21 * 2U;
            uint device* _S111 = (&kernelContext_1)->k_0+_S110;
            kw_16[0U] = *_S111;
            uint device* _S112 = (&kernelContext_1)->k_0+(_S110 + 1U);
            kw_16[1U] = *_S112;
            ch_2[0U] = fma(qc_0[0U][3U], attnHi_0(*_S112), fma(qc_0[0U][2U], attnLo_0(*_S112), fma(qc_0[0U][1U], attnHi_0(*_S111), fma(qc_0[0U][0U], attnLo_0(*_S111), ch_2[0U]))));
            thread array<uint, int(2)> kw_17;
            uint _S113 = _S109 + _S25 * 2U;
            uint device* _S114 = (&kernelContext_1)->k_0+_S113;
            kw_17[0U] = *_S114;
            uint device* _S115 = (&kernelContext_1)->k_0+(_S113 + 1U);
            kw_17[1U] = *_S115;
            ch_2[1U] = fma(qc_0[1U][3U], attnHi_0(*_S115), fma(qc_0[1U][2U], attnLo_0(*_S115), fma(qc_0[1U][1U], attnHi_0(*_S114), fma(qc_0[1U][0U], attnLo_0(*_S114), ch_2[1U]))));
            thread array<uint, int(2)> kw_18;
            uint _S116 = _S109 + _S27 * 2U;
            uint device* _S117 = (&kernelContext_1)->k_0+_S116;
            kw_18[0U] = *_S117;
            uint device* _S118 = (&kernelContext_1)->k_0+(_S116 + 1U);
            kw_18[1U] = *_S118;
            ch_2[2U] = fma(qc_0[2U][3U], attnHi_0(*_S118), fma(qc_0[2U][2U], attnLo_0(*_S118), fma(qc_0[2U][1U], attnHi_0(*_S117), fma(qc_0[2U][0U], attnLo_0(*_S117), ch_2[2U]))));
            thread array<uint, int(2)> kw_19;
            uint _S119 = _S109 + _S29 * 2U;
            uint device* _S120 = (&kernelContext_1)->k_0+_S119;
            kw_19[0U] = *_S120;
            uint device* _S121 = (&kernelContext_1)->k_0+(_S119 + 1U);
            kw_19[1U] = *_S121;
            ch_2[3U] = fma(qc_0[3U][3U], attnHi_0(*_S121), fma(qc_0[3U][2U], attnLo_0(*_S121), fma(qc_0[3U][1U], attnHi_0(*_S120), fma(qc_0[3U][0U], attnLo_0(*_S120), ch_2[3U]))));
            thread array<uint, int(2)> kw_20;
            uint _S122 = _S109 + _S31 * 2U;
            uint device* _S123 = (&kernelContext_1)->k_0+_S122;
            kw_20[0U] = *_S123;
            uint device* _S124 = (&kernelContext_1)->k_0+(_S122 + 1U);
            kw_20[1U] = *_S124;
            ch_2[4U] = fma(qc_0[4U][3U], attnHi_0(*_S124), fma(qc_0[4U][2U], attnLo_0(*_S124), fma(qc_0[4U][1U], attnHi_0(*_S123), fma(qc_0[4U][0U], attnLo_0(*_S123), ch_2[4U]))));
            thread array<uint, int(2)> kw_21;
            uint _S125 = _S109 + _S33 * 2U;
            uint device* _S126 = (&kernelContext_1)->k_0+_S125;
            kw_21[0U] = *_S126;
            uint device* _S127 = (&kernelContext_1)->k_0+(_S125 + 1U);
            kw_21[1U] = *_S127;
            ch_2[5U] = fma(qc_0[5U][3U], attnHi_0(*_S127), fma(qc_0[5U][2U], attnLo_0(*_S127), fma(qc_0[5U][1U], attnHi_0(*_S126), fma(qc_0[5U][0U], attnLo_0(*_S126), ch_2[5U]))));
            thread array<uint, int(2)> kw_22;
            uint _S128 = _S109 + _S35 * 2U;
            uint device* _S129 = (&kernelContext_1)->k_0+_S128;
            kw_22[0U] = *_S129;
            uint device* _S130 = (&kernelContext_1)->k_0+(_S128 + 1U);
            kw_22[1U] = *_S130;
            ch_2[6U] = fma(qc_0[6U][3U], attnHi_0(*_S130), fma(qc_0[6U][2U], attnLo_0(*_S130), fma(qc_0[6U][1U], attnHi_0(*_S129), fma(qc_0[6U][0U], attnLo_0(*_S129), ch_2[6U]))));
            thread array<uint, int(2)> kw_23;
            uint _S131 = _S109 + _S37 * 2U;
            uint device* _S132 = (&kernelContext_1)->k_0+_S131;
            kw_23[0U] = *_S132;
            uint device* _S133 = (&kernelContext_1)->k_0+(_S131 + 1U);
            kw_23[1U] = *_S133;
            ch_2[7U] = fma(qc_0[7U][3U], attnHi_0(*_S133), fma(qc_0[7U][2U], attnLo_0(*_S133), fma(qc_0[7U][1U], attnHi_0(*_S132), fma(qc_0[7U][0U], attnLo_0(*_S132), ch_2[7U]))));
        }
        float _S134 = ch_2[0U] + ch_2[4U];
        float _S135 = ch_2[1U] + ch_2[5U];
        float _S136 = ch_2[2U] + ch_2[6U];
        ch_2[2U] = _S136;
        float _S137 = ch_2[3U] + ch_2[7U];
        ch_2[3U] = _S137;
        ch_2[0U] = _S134 + _S136;
        ch_2[1U] = _S135 + _S137;
        float a_8 = ch_2[int(0)] + ch_2[int(1)];
        float _S138 = (simd_shuffle((a_8), ushort((_S71))));
        float a_9 = a_8 + _S138;
        float _S139 = (simd_shuffle((a_9), ushort((_S73))));
        float a_10 = a_9 + _S139;
        bool _S140;
        if(_S108)
        {
            _S140 = key_3 >= _S39;
        }
        else
        {
            _S140 = false;
        }
        if(_S140)
        {
            scored_0 = (&kernelContext_1)->p_2->scale_0 * a_10;
        }
        else
        {
            scored_0 = negInf_0;
        }
        float mine_2 = (simd_shuffle((scored_0), ushort((_S75))));
        float sj_2;
        if((lane_0 / 8U) == 2U)
        {
            sj_2 = mine_2;
        }
        else
        {
            sj_2 = sj_0;
        }
        uint key_4 = b_2 + (24U + _S22);
        thread array<float, int(8)> ch_3;
        ch_3[0U] = 0.0;
        ch_3[1U] = 0.0;
        ch_3[2U] = 0.0;
        ch_3[3U] = 0.0;
        ch_3[4U] = 0.0;
        ch_3[5U] = 0.0;
        ch_3[6U] = 0.0;
        ch_3[7U] = 0.0;
        bool _S141 = key_4 < _S40;
        bool _S142;
        if(_S141)
        {
            _S142 = key_4 >= _S39;
        }
        else
        {
            _S142 = false;
        }
        if(_S142)
        {
            uint _S143 = kvRow_0(_S17, key_4, &kernelContext_1);
            thread array<uint, int(2)> kw_24;
            uint _S144 = _S143 + _S21 * 2U;
            uint device* _S145 = (&kernelContext_1)->k_0+_S144;
            kw_24[0U] = *_S145;
            uint device* _S146 = (&kernelContext_1)->k_0+(_S144 + 1U);
            kw_24[1U] = *_S146;
            ch_3[0U] = fma(qc_0[0U][3U], attnHi_0(*_S146), fma(qc_0[0U][2U], attnLo_0(*_S146), fma(qc_0[0U][1U], attnHi_0(*_S145), fma(qc_0[0U][0U], attnLo_0(*_S145), ch_3[0U]))));
            thread array<uint, int(2)> kw_25;
            uint _S147 = _S143 + _S25 * 2U;
            uint device* _S148 = (&kernelContext_1)->k_0+_S147;
            kw_25[0U] = *_S148;
            uint device* _S149 = (&kernelContext_1)->k_0+(_S147 + 1U);
            kw_25[1U] = *_S149;
            ch_3[1U] = fma(qc_0[1U][3U], attnHi_0(*_S149), fma(qc_0[1U][2U], attnLo_0(*_S149), fma(qc_0[1U][1U], attnHi_0(*_S148), fma(qc_0[1U][0U], attnLo_0(*_S148), ch_3[1U]))));
            thread array<uint, int(2)> kw_26;
            uint _S150 = _S143 + _S27 * 2U;
            uint device* _S151 = (&kernelContext_1)->k_0+_S150;
            kw_26[0U] = *_S151;
            uint device* _S152 = (&kernelContext_1)->k_0+(_S150 + 1U);
            kw_26[1U] = *_S152;
            ch_3[2U] = fma(qc_0[2U][3U], attnHi_0(*_S152), fma(qc_0[2U][2U], attnLo_0(*_S152), fma(qc_0[2U][1U], attnHi_0(*_S151), fma(qc_0[2U][0U], attnLo_0(*_S151), ch_3[2U]))));
            thread array<uint, int(2)> kw_27;
            uint _S153 = _S143 + _S29 * 2U;
            uint device* _S154 = (&kernelContext_1)->k_0+_S153;
            kw_27[0U] = *_S154;
            uint device* _S155 = (&kernelContext_1)->k_0+(_S153 + 1U);
            kw_27[1U] = *_S155;
            ch_3[3U] = fma(qc_0[3U][3U], attnHi_0(*_S155), fma(qc_0[3U][2U], attnLo_0(*_S155), fma(qc_0[3U][1U], attnHi_0(*_S154), fma(qc_0[3U][0U], attnLo_0(*_S154), ch_3[3U]))));
            thread array<uint, int(2)> kw_28;
            uint _S156 = _S143 + _S31 * 2U;
            uint device* _S157 = (&kernelContext_1)->k_0+_S156;
            kw_28[0U] = *_S157;
            uint device* _S158 = (&kernelContext_1)->k_0+(_S156 + 1U);
            kw_28[1U] = *_S158;
            ch_3[4U] = fma(qc_0[4U][3U], attnHi_0(*_S158), fma(qc_0[4U][2U], attnLo_0(*_S158), fma(qc_0[4U][1U], attnHi_0(*_S157), fma(qc_0[4U][0U], attnLo_0(*_S157), ch_3[4U]))));
            thread array<uint, int(2)> kw_29;
            uint _S159 = _S143 + _S33 * 2U;
            uint device* _S160 = (&kernelContext_1)->k_0+_S159;
            kw_29[0U] = *_S160;
            uint device* _S161 = (&kernelContext_1)->k_0+(_S159 + 1U);
            kw_29[1U] = *_S161;
            ch_3[5U] = fma(qc_0[5U][3U], attnHi_0(*_S161), fma(qc_0[5U][2U], attnLo_0(*_S161), fma(qc_0[5U][1U], attnHi_0(*_S160), fma(qc_0[5U][0U], attnLo_0(*_S160), ch_3[5U]))));
            thread array<uint, int(2)> kw_30;
            uint _S162 = _S143 + _S35 * 2U;
            uint device* _S163 = (&kernelContext_1)->k_0+_S162;
            kw_30[0U] = *_S163;
            uint device* _S164 = (&kernelContext_1)->k_0+(_S162 + 1U);
            kw_30[1U] = *_S164;
            ch_3[6U] = fma(qc_0[6U][3U], attnHi_0(*_S164), fma(qc_0[6U][2U], attnLo_0(*_S164), fma(qc_0[6U][1U], attnHi_0(*_S163), fma(qc_0[6U][0U], attnLo_0(*_S163), ch_3[6U]))));
            thread array<uint, int(2)> kw_31;
            uint _S165 = _S143 + _S37 * 2U;
            uint device* _S166 = (&kernelContext_1)->k_0+_S165;
            kw_31[0U] = *_S166;
            uint device* _S167 = (&kernelContext_1)->k_0+(_S165 + 1U);
            kw_31[1U] = *_S167;
            ch_3[7U] = fma(qc_0[7U][3U], attnHi_0(*_S167), fma(qc_0[7U][2U], attnLo_0(*_S167), fma(qc_0[7U][1U], attnHi_0(*_S166), fma(qc_0[7U][0U], attnLo_0(*_S166), ch_3[7U]))));
        }
        float _S168 = ch_3[0U] + ch_3[4U];
        float _S169 = ch_3[1U] + ch_3[5U];
        float _S170 = ch_3[2U] + ch_3[6U];
        ch_3[2U] = _S170;
        float _S171 = ch_3[3U] + ch_3[7U];
        ch_3[3U] = _S171;
        ch_3[0U] = _S168 + _S170;
        ch_3[1U] = _S169 + _S171;
        float a_11 = ch_3[int(0)] + ch_3[int(1)];
        float _S172 = (simd_shuffle((a_11), ushort((_S71))));
        float a_12 = a_11 + _S172;
        float _S173 = (simd_shuffle((a_12), ushort((_S73))));
        float a_13 = a_12 + _S173;
        bool _S174;
        if(_S141)
        {
            _S174 = key_4 >= _S39;
        }
        else
        {
            _S174 = false;
        }
        float scored_3;
        if(_S174)
        {
            scored_3 = (&kernelContext_1)->p_2->scale_0 * a_13;
        }
        else
        {
            scored_3 = negInf_0;
        }
        float mine_3 = (simd_shuffle((scored_3), ushort((_S75))));
        float sj_3;
        if((lane_0 / 8U) == 3U)
        {
            sj_3 = mine_3;
        }
        else
        {
            sj_3 = sj_2;
        }
        float _S175 = simd_max(sj_3);
        float _S176 = max(m_0, _S175);
        float alpha_0;
        if(m_0 == negInf_0)
        {
            alpha_0 = 0.0;
        }
        else
        {
            alpha_0 = attentionExp_0(m_0 - _S176);
        }
        float _S177;
        if(sj_3 == negInf_0)
        {
            _S177 = 0.0;
        }
        else
        {
            _S177 = attentionExp_0(sj_3 - _S176);
        }
        float _S178 = l_0 * alpha_0;
        acc_0[0U] = acc_0[0U] * alpha_0;
        acc_0[1U] = acc_0[1U] * alpha_0;
        acc_0[2U] = acc_0[2U] * alpha_0;
        acc_0[3U] = acc_0[3U] * alpha_0;
        j0_0 = _S39 - b_2;
        l_1 = _S178;
        for(;;)
        {
            uint _S179 = _S40 - b_2;
            if(j0_0 < _S179)
            {
            }
            else
            {
                break;
            }
            thread array<array<uint, int(2)>, int(8)> vw_0;
            uint _S180 = _S179 - 1U;
            uint _S181 = kvRow_0(_S17, b_2 + min(j0_0, _S180), &kernelContext_1);
            uint _S182 = lane_0 * 2U;
            uint _S183 = _S181 + _S182;
            vw_0[0U][0U] = *((&kernelContext_1)->v_0+_S183);
            vw_0[0U][1U] = *((&kernelContext_1)->v_0+(_S183 + 1U));
            uint _S184 = j0_0 + 1U;
            uint _S185 = kvRow_0(_S17, b_2 + min(_S184, _S180), &kernelContext_1);
            uint _S186 = _S185 + _S182;
            vw_0[1U][0U] = *((&kernelContext_1)->v_0+_S186);
            vw_0[1U][1U] = *((&kernelContext_1)->v_0+(_S186 + 1U));
            uint _S187 = j0_0 + 2U;
            uint _S188 = kvRow_0(_S17, b_2 + min(_S187, _S180), &kernelContext_1);
            uint _S189 = _S188 + _S182;
            vw_0[2U][0U] = *((&kernelContext_1)->v_0+_S189);
            vw_0[2U][1U] = *((&kernelContext_1)->v_0+(_S189 + 1U));
            uint _S190 = j0_0 + 3U;
            uint _S191 = kvRow_0(_S17, b_2 + min(_S190, _S180), &kernelContext_1);
            uint _S192 = _S191 + _S182;
            vw_0[3U][0U] = *((&kernelContext_1)->v_0+_S192);
            vw_0[3U][1U] = *((&kernelContext_1)->v_0+(_S192 + 1U));
            uint _S193 = j0_0 + 4U;
            uint _S194 = kvRow_0(_S17, b_2 + min(_S193, _S180), &kernelContext_1);
            uint _S195 = _S194 + _S182;
            vw_0[4U][0U] = *((&kernelContext_1)->v_0+_S195);
            vw_0[4U][1U] = *((&kernelContext_1)->v_0+(_S195 + 1U));
            uint _S196 = j0_0 + 5U;
            uint _S197 = kvRow_0(_S17, b_2 + min(_S196, _S180), &kernelContext_1);
            uint _S198 = _S197 + _S182;
            vw_0[5U][0U] = *((&kernelContext_1)->v_0+_S198);
            vw_0[5U][1U] = *((&kernelContext_1)->v_0+(_S198 + 1U));
            uint _S199 = j0_0 + 6U;
            uint _S200 = kvRow_0(_S17, b_2 + min(_S199, _S180), &kernelContext_1);
            uint _S201 = _S200 + _S182;
            vw_0[6U][0U] = *((&kernelContext_1)->v_0+_S201);
            vw_0[6U][1U] = *((&kernelContext_1)->v_0+(_S201 + 1U));
            uint _S202 = j0_0 + 7U;
            uint _S203 = kvRow_0(_S17, b_2 + min(_S202, _S180), &kernelContext_1);
            uint _S204 = _S203 + _S182;
            vw_0[7U][0U] = *((&kernelContext_1)->v_0+_S204);
            vw_0[7U][1U] = *((&kernelContext_1)->v_0+(_S204 + 1U));
            for(;;)
            {
                float l_2;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_0 = (simd_shuffle((_S177), ushort((int(min(j0_0, 31U))))));
                        if(j0_0 >= _S179)
                        {
                            l_2 = l_1;
                            break;
                        }
                        float _S205 = l_1 + pj_0;
                        acc_0[0U] = fma(pj_0, attnLo_0(vw_0[0U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_0, attnHi_0(vw_0[0U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_0, attnLo_0(vw_0[0U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_0, attnHi_0(vw_0[0U][1U]), acc_0[3U]);
                        l_2 = _S205;
                        break;
                    }
                    break;
                }
                float l_3;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_1 = (simd_shuffle((_S177), ushort((int(min(_S184, 31U))))));
                        if(_S184 >= _S179)
                        {
                            l_3 = l_2;
                            break;
                        }
                        float _S206 = l_2 + pj_1;
                        acc_0[0U] = fma(pj_1, attnLo_0(vw_0[1U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_1, attnHi_0(vw_0[1U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_1, attnLo_0(vw_0[1U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_1, attnHi_0(vw_0[1U][1U]), acc_0[3U]);
                        l_3 = _S206;
                        break;
                    }
                    break;
                }
                float l_4;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_2 = (simd_shuffle((_S177), ushort((int(min(_S187, 31U))))));
                        if(_S187 >= _S179)
                        {
                            l_4 = l_3;
                            break;
                        }
                        float _S207 = l_3 + pj_2;
                        acc_0[0U] = fma(pj_2, attnLo_0(vw_0[2U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_2, attnHi_0(vw_0[2U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_2, attnLo_0(vw_0[2U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_2, attnHi_0(vw_0[2U][1U]), acc_0[3U]);
                        l_4 = _S207;
                        break;
                    }
                    break;
                }
                float l_5;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_3 = (simd_shuffle((_S177), ushort((int(min(_S190, 31U))))));
                        if(_S190 >= _S179)
                        {
                            l_5 = l_4;
                            break;
                        }
                        float _S208 = l_4 + pj_3;
                        acc_0[0U] = fma(pj_3, attnLo_0(vw_0[3U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_3, attnHi_0(vw_0[3U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_3, attnLo_0(vw_0[3U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_3, attnHi_0(vw_0[3U][1U]), acc_0[3U]);
                        l_5 = _S208;
                        break;
                    }
                    break;
                }
                float l_6;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_4 = (simd_shuffle((_S177), ushort((int(min(_S193, 31U))))));
                        if(_S193 >= _S179)
                        {
                            l_6 = l_5;
                            break;
                        }
                        float _S209 = l_5 + pj_4;
                        acc_0[0U] = fma(pj_4, attnLo_0(vw_0[4U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_4, attnHi_0(vw_0[4U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_4, attnLo_0(vw_0[4U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_4, attnHi_0(vw_0[4U][1U]), acc_0[3U]);
                        l_6 = _S209;
                        break;
                    }
                    break;
                }
                float l_7;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_5 = (simd_shuffle((_S177), ushort((int(min(_S196, 31U))))));
                        if(_S196 >= _S179)
                        {
                            l_7 = l_6;
                            break;
                        }
                        float _S210 = l_6 + pj_5;
                        acc_0[0U] = fma(pj_5, attnLo_0(vw_0[5U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_5, attnHi_0(vw_0[5U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_5, attnLo_0(vw_0[5U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_5, attnHi_0(vw_0[5U][1U]), acc_0[3U]);
                        l_7 = _S210;
                        break;
                    }
                    break;
                }
                float l_8;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_6 = (simd_shuffle((_S177), ushort((int(min(_S199, 31U))))));
                        if(_S199 >= _S179)
                        {
                            l_8 = l_7;
                            break;
                        }
                        float _S211 = l_7 + pj_6;
                        acc_0[0U] = fma(pj_6, attnLo_0(vw_0[6U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_6, attnHi_0(vw_0[6U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_6, attnLo_0(vw_0[6U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_6, attnHi_0(vw_0[6U][1U]), acc_0[3U]);
                        l_8 = _S211;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        float pj_7 = (simd_shuffle((_S177), ushort((int(min(_S202, 31U))))));
                        if(_S202 >= _S179)
                        {
                            l_1 = l_8;
                            break;
                        }
                        float _S212 = l_8 + pj_7;
                        acc_0[0U] = fma(pj_7, attnLo_0(vw_0[7U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_7, attnHi_0(vw_0[7U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_7, attnLo_0(vw_0[7U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_7, attnHi_0(vw_0[7U][1U]), acc_0[3U]);
                        l_1 = _S212;
                        break;
                    }
                    break;
                }
                break;
            }
            j0_0 = j0_0 + 8U;
        }
        m_0 = _S176;
        c_1 = c_1 + 128U;
        l_0 = l_1;
    }
    if(lane_0 == 0U)
    {
        (*(&kernelContext_1)->sm_0)[s_0] = m_0;
        (*(&kernelContext_1)->sl_0)[s_0] = l_0;
    }
    uint _S213 = lane_0 * 4U;
    (*(&kernelContext_1)->sacc_0)[s_0][_S213] = acc_0[0U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S213 + 1U] = acc_0[1U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S213 + 2U] = acc_0[2U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S213 + 3U] = acc_0[3U];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float _S214 = max(max(max(max(negInf_0, (*(&kernelContext_1)->sm_0)[0U]), (*(&kernelContext_1)->sm_0)[1U]), (*(&kernelContext_1)->sm_0)[2U]), (*(&kernelContext_1)->sm_0)[3U]);
    uint pi_0 = (row_1 * p_3->heads_0 + head_0) * 32U + g_0;
    uint _S215 = 2U * (&kernelContext_1)->p_2->queries_0 * p_3->heads_0 * 32U;
    bool _S216 = tid_0 == 0U;
    if(_S216)
    {
        *((&kernelContext_1)->partials_0+2U * pi_0) = _S214;
    }
    if(_S214 == negInf_0)
    {
        if(_S216)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = 0.0;
        }
        return;
    }
    thread array<float, int(4)> w_3;
    thread array<bool, int(4)> live_0;
    bool _S217 = ((*(&kernelContext_1)->sm_0)[0U]) != negInf_0;
    live_0[0U] = _S217;
    if(_S217)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[0U] - _S214);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[0U] = m_0;
    bool _S218 = ((*(&kernelContext_1)->sm_0)[1U]) != negInf_0;
    live_0[1U] = _S218;
    if(_S218)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[1U] - _S214);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[1U] = m_0;
    bool _S219 = ((*(&kernelContext_1)->sm_0)[2U]) != negInf_0;
    live_0[2U] = _S219;
    if(_S219)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[2U] - _S214);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[2U] = m_0;
    bool _S220 = ((*(&kernelContext_1)->sm_0)[3U]) != negInf_0;
    live_0[3U] = _S220;
    if(_S220)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[3U] - _S214);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[3U] = m_0;
    j0_0 = tid_0;
    for(;;)
    {
        if(j0_0 <= 128U)
        {
        }
        else
        {
            break;
        }
        thread array<float, int(4)> t_0;
        thread array<bool, int(4)> tl_0;
        tl_0[0U] = live_0[0U];
        if(live_0[0U])
        {
            if(j0_0 == 128U)
            {
                m_0 = (*(&kernelContext_1)->sl_0)[0U];
            }
            else
            {
                m_0 = (*(&kernelContext_1)->sacc_0)[0U][j0_0];
            }
            m_0 = m_0 * w_3[0U];
        }
        else
        {
            m_0 = 0.0;
        }
        t_0[0U] = m_0;
        tl_0[1U] = live_0[1U];
        if(live_0[1U])
        {
            if(j0_0 == 128U)
            {
                l_0 = (*(&kernelContext_1)->sl_0)[1U];
            }
            else
            {
                l_0 = (*(&kernelContext_1)->sacc_0)[1U][j0_0];
            }
            l_0 = l_0 * w_3[1U];
        }
        else
        {
            l_0 = 0.0;
        }
        t_0[1U] = l_0;
        tl_0[2U] = live_0[2U];
        if(live_0[2U])
        {
            if(j0_0 == 128U)
            {
                scored_2 = (*(&kernelContext_1)->sl_0)[2U];
            }
            else
            {
                scored_2 = (*(&kernelContext_1)->sacc_0)[2U][j0_0];
            }
            scored_2 = scored_2 * w_3[2U];
        }
        else
        {
            scored_2 = 0.0;
        }
        t_0[2U] = scored_2;
        tl_0[3U] = live_0[3U];
        if(live_0[3U])
        {
            if(j0_0 == 128U)
            {
                sj_1 = (*(&kernelContext_1)->sl_0)[3U];
            }
            else
            {
                sj_1 = (*(&kernelContext_1)->sacc_0)[3U][j0_0];
            }
            sj_1 = sj_1 * w_3[3U];
        }
        else
        {
            sj_1 = 0.0;
        }
        t_0[3U] = sj_1;
        if(tl_0[int(0)])
        {
            _S15 = tl_0[int(1)];
        }
        else
        {
            _S15 = false;
        }
        if(_S15)
        {
            scored_1 = t_0[int(0)] + t_0[int(1)];
        }
        else
        {
            if(tl_0[int(0)])
            {
                scored_1 = t_0[int(0)];
            }
            else
            {
                scored_1 = t_0[int(1)];
            }
        }
        if(tl_0[int(0)])
        {
            l01_0 = true;
        }
        else
        {
            l01_0 = tl_0[int(1)];
        }
        if(tl_0[int(2)])
        {
            _S14 = tl_0[int(3)];
        }
        else
        {
            _S14 = false;
        }
        if(_S14)
        {
            sj_0 = t_0[int(2)] + t_0[int(3)];
        }
        else
        {
            if(tl_0[int(2)])
            {
                sj_0 = t_0[int(2)];
            }
            else
            {
                sj_0 = t_0[int(3)];
            }
        }
        if(tl_0[int(2)])
        {
            l23_0 = true;
        }
        else
        {
            l23_0 = tl_0[int(3)];
        }
        if(l01_0)
        {
            _S13 = l23_0;
        }
        else
        {
            _S13 = false;
        }
        if(_S13)
        {
            scored_0 = scored_1 + sj_0;
        }
        else
        {
            if(l01_0)
            {
                scored_0 = scored_1;
            }
            else
            {
                scored_0 = sj_0;
            }
        }
        if(j0_0 == 128U)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = scored_0;
        }
        else
        {
            *((&kernelContext_1)->partials_0+(_S215 + pi_0 * 128U + j0_0)) = scored_0;
        }
        j0_0 = j0_0 + 128U;
    }
    return;
}

