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
    array<float, int(2)> threadgroup* sm_0;
    array<float, int(2)> threadgroup* sl_0;
    array<array<float, int(256)>, int(2)> threadgroup* sacc_0;
};

uint kvRow_0(uint kvHead_0, uint key_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S5 = key_0 / kernelContext_0->p_2->pageSize_0;
    uint _S6 = (*(kernelContext_0->table_0+_S5) * kernelContext_0->p_2->kvHeads_0 + kvHead_0) * kernelContext_0->p_2->pageSize_0;
    uint _S7 = key_0 % kernelContext_0->p_2->pageSize_0;
    return (_S6 + _S7) * 128U;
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

[[kernel]] void attn_decode3_256_2(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_3 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    bool _S13;
    float scored_0;
    uint j0_0;
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_2 = p_3;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<float, int(2)> sm_1;
    (&kernelContext_1)->sm_0 = &sm_1;
    threadgroup array<float, int(2)> sl_1;
    (&kernelContext_1)->sl_0 = &sl_1;
    threadgroup array<array<float, int(256)>, int(2)> sacc_1;
    (&kernelContext_1)->sacc_0 = &sacc_1;
    uint tid_0 = local_0.x;
    uint lane_0 = tid_0 % 32U;
    uint s_0 = tid_0 / 32U;
    uint g_0 = group_0.x;
    uint head_0 = group_0.y;
    uint row_1 = p_3->rowFirst_0 + group_0.z;
    uint _S14 = p_3->heads_0 / p_3->kvHeads_0;
    uint _S15 = head_0 / _S14;
    uint _S16 = decode2Keys_0((&kernelContext_1)->p_2, row_1);
    uint _S17 = decode2WindowStart_0((&kernelContext_1)->p_2, _S16);
    uint stream_0 = g_0 * 2U + s_0;
    uint _S18 = (_S16 + 32U - 1U) / 32U;
    float negInf_0 = (as_type<float>((4286578688U)));
    uint _S19 = lane_0 % 4U;
    uint _S20 = lane_0 / 4U;
    uint _S21 = (head_0 * (&kernelContext_1)->p_2->queries_0 + row_1) * 256U;
    uint _S22 = _S19 * 8U;
    thread array<array<float, int(8)>, int(8)> qc_0;
    qc_0[0U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S22) / 2U), _S22);
    uint dim_0 = _S22 + 1U;
    qc_0[0U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_0) / 2U), dim_0);
    uint dim_1 = _S22 + 2U;
    qc_0[0U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_1) / 2U), dim_1);
    uint dim_2 = _S22 + 3U;
    qc_0[0U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_2) / 2U), dim_2);
    uint dim_3 = _S22 + 4U;
    qc_0[0U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_3) / 2U), dim_3);
    uint dim_4 = _S22 + 5U;
    qc_0[0U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_4) / 2U), dim_4);
    uint dim_5 = _S22 + 6U;
    qc_0[0U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_5) / 2U), dim_5);
    uint dim_6 = _S22 + 7U;
    qc_0[0U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_6) / 2U), dim_6);
    uint _S23 = _S19 + 4U;
    uint _S24 = _S23 * 8U;
    qc_0[1U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S24) / 2U), _S24);
    uint dim_7 = _S24 + 1U;
    qc_0[1U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_7) / 2U), dim_7);
    uint dim_8 = _S24 + 2U;
    qc_0[1U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_8) / 2U), dim_8);
    uint dim_9 = _S24 + 3U;
    qc_0[1U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_9) / 2U), dim_9);
    uint dim_10 = _S24 + 4U;
    qc_0[1U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_10) / 2U), dim_10);
    uint dim_11 = _S24 + 5U;
    qc_0[1U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_11) / 2U), dim_11);
    uint dim_12 = _S24 + 6U;
    qc_0[1U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_12) / 2U), dim_12);
    uint dim_13 = _S24 + 7U;
    qc_0[1U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_13) / 2U), dim_13);
    uint _S25 = _S19 + 8U;
    uint _S26 = _S25 * 8U;
    qc_0[2U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S26) / 2U), _S26);
    uint dim_14 = _S26 + 1U;
    qc_0[2U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_14) / 2U), dim_14);
    uint dim_15 = _S26 + 2U;
    qc_0[2U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_15) / 2U), dim_15);
    uint dim_16 = _S26 + 3U;
    qc_0[2U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_16) / 2U), dim_16);
    uint dim_17 = _S26 + 4U;
    qc_0[2U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_17) / 2U), dim_17);
    uint dim_18 = _S26 + 5U;
    qc_0[2U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_18) / 2U), dim_18);
    uint dim_19 = _S26 + 6U;
    qc_0[2U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_19) / 2U), dim_19);
    uint dim_20 = _S26 + 7U;
    qc_0[2U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_20) / 2U), dim_20);
    uint _S27 = _S19 + 12U;
    uint _S28 = _S27 * 8U;
    qc_0[3U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S28) / 2U), _S28);
    uint dim_21 = _S28 + 1U;
    qc_0[3U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_21) / 2U), dim_21);
    uint dim_22 = _S28 + 2U;
    qc_0[3U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_22) / 2U), dim_22);
    uint dim_23 = _S28 + 3U;
    qc_0[3U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_23) / 2U), dim_23);
    uint dim_24 = _S28 + 4U;
    qc_0[3U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_24) / 2U), dim_24);
    uint dim_25 = _S28 + 5U;
    qc_0[3U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_25) / 2U), dim_25);
    uint dim_26 = _S28 + 6U;
    qc_0[3U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_26) / 2U), dim_26);
    uint dim_27 = _S28 + 7U;
    qc_0[3U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_27) / 2U), dim_27);
    uint _S29 = _S19 + 16U;
    uint _S30 = _S29 * 8U;
    qc_0[4U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S30) / 2U), _S30);
    uint dim_28 = _S30 + 1U;
    qc_0[4U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_28) / 2U), dim_28);
    uint dim_29 = _S30 + 2U;
    qc_0[4U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_29) / 2U), dim_29);
    uint dim_30 = _S30 + 3U;
    qc_0[4U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_30) / 2U), dim_30);
    uint dim_31 = _S30 + 4U;
    qc_0[4U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_31) / 2U), dim_31);
    uint dim_32 = _S30 + 5U;
    qc_0[4U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_32) / 2U), dim_32);
    uint dim_33 = _S30 + 6U;
    qc_0[4U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_33) / 2U), dim_33);
    uint dim_34 = _S30 + 7U;
    qc_0[4U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_34) / 2U), dim_34);
    uint _S31 = _S19 + 20U;
    uint _S32 = _S31 * 8U;
    qc_0[5U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S32) / 2U), _S32);
    uint dim_35 = _S32 + 1U;
    qc_0[5U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_35) / 2U), dim_35);
    uint dim_36 = _S32 + 2U;
    qc_0[5U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_36) / 2U), dim_36);
    uint dim_37 = _S32 + 3U;
    qc_0[5U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_37) / 2U), dim_37);
    uint dim_38 = _S32 + 4U;
    qc_0[5U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_38) / 2U), dim_38);
    uint dim_39 = _S32 + 5U;
    qc_0[5U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_39) / 2U), dim_39);
    uint dim_40 = _S32 + 6U;
    qc_0[5U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_40) / 2U), dim_40);
    uint dim_41 = _S32 + 7U;
    qc_0[5U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_41) / 2U), dim_41);
    uint _S33 = _S19 + 24U;
    uint _S34 = _S33 * 8U;
    qc_0[6U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S34) / 2U), _S34);
    uint dim_42 = _S34 + 1U;
    qc_0[6U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_42) / 2U), dim_42);
    uint dim_43 = _S34 + 2U;
    qc_0[6U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_43) / 2U), dim_43);
    uint dim_44 = _S34 + 3U;
    qc_0[6U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_44) / 2U), dim_44);
    uint dim_45 = _S34 + 4U;
    qc_0[6U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_45) / 2U), dim_45);
    uint dim_46 = _S34 + 5U;
    qc_0[6U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_46) / 2U), dim_46);
    uint dim_47 = _S34 + 6U;
    qc_0[6U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_47) / 2U), dim_47);
    uint dim_48 = _S34 + 7U;
    qc_0[6U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_48) / 2U), dim_48);
    uint _S35 = _S19 + 28U;
    uint _S36 = _S35 * 8U;
    qc_0[7U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + _S36) / 2U), _S36);
    uint dim_49 = _S36 + 1U;
    qc_0[7U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_49) / 2U), dim_49);
    uint dim_50 = _S36 + 2U;
    qc_0[7U][2U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_50) / 2U), dim_50);
    uint dim_51 = _S36 + 3U;
    qc_0[7U][3U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_51) / 2U), dim_51);
    uint dim_52 = _S36 + 4U;
    qc_0[7U][4U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_52) / 2U), dim_52);
    uint dim_53 = _S36 + 5U;
    qc_0[7U][5U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_53) / 2U), dim_53);
    uint dim_54 = _S36 + 6U;
    qc_0[7U][6U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_54) / 2U), dim_54);
    uint dim_55 = _S36 + 7U;
    qc_0[7U][7U] = half16_0(*((&kernelContext_1)->q_0+(_S21 + dim_55) / 2U), dim_55);
    thread array<float, int(8)> acc_0;
    acc_0[0U] = 0.0;
    acc_0[1U] = 0.0;
    acc_0[2U] = 0.0;
    acc_0[3U] = 0.0;
    acc_0[4U] = 0.0;
    acc_0[5U] = 0.0;
    acc_0[6U] = 0.0;
    acc_0[7U] = 0.0;
    uint c_1 = stream_0;
    float m_0 = negInf_0;
    float l_0 = 0.0;
    for(;;)
    {
        if(c_1 < _S18)
        {
        }
        else
        {
            break;
        }
        uint b_2 = c_1 * 32U;
        uint _S37 = max(b_2, _S17);
        uint _S38 = min(b_2 + 32U, _S16);
        float l_1;
        if(_S37 >= _S38)
        {
            l_1 = l_0;
            c_1 = c_1 + 64U;
            l_0 = l_1;
            continue;
        }
        uint key_1 = b_2 + _S20;
        thread array<float, int(8)> ch_0;
        ch_0[0U] = 0.0;
        ch_0[1U] = 0.0;
        ch_0[2U] = 0.0;
        ch_0[3U] = 0.0;
        ch_0[4U] = 0.0;
        ch_0[5U] = 0.0;
        ch_0[6U] = 0.0;
        ch_0[7U] = 0.0;
        bool _S39 = key_1 < _S38;
        if(_S39)
        {
            _S13 = key_1 >= _S37;
        }
        else
        {
            _S13 = false;
        }
        if(_S13)
        {
            uint _S40 = kvRow_0(_S15, key_1, &kernelContext_1);
            thread array<uint, int(4)> kw_0;
            uint _S41 = _S40 + _S19 * 4U;
            uint device* _S42 = (&kernelContext_1)->k_0+_S41;
            kw_0[0U] = *_S42;
            uint device* _S43 = (&kernelContext_1)->k_0+(_S41 + 1U);
            kw_0[1U] = *_S43;
            uint device* _S44 = (&kernelContext_1)->k_0+(_S41 + 2U);
            kw_0[2U] = *_S44;
            uint device* _S45 = (&kernelContext_1)->k_0+(_S41 + 3U);
            kw_0[3U] = *_S45;
            ch_0[0U] = fma(qc_0[0U][7U], attnHi_0(*_S45), fma(qc_0[0U][6U], attnLo_0(*_S45), fma(qc_0[0U][5U], attnHi_0(*_S44), fma(qc_0[0U][4U], attnLo_0(*_S44), fma(qc_0[0U][3U], attnHi_0(*_S43), fma(qc_0[0U][2U], attnLo_0(*_S43), fma(qc_0[0U][1U], attnHi_0(*_S42), fma(qc_0[0U][0U], attnLo_0(*_S42), ch_0[0U]))))))));
            thread array<uint, int(4)> kw_1;
            uint _S46 = _S40 + _S23 * 4U;
            uint device* _S47 = (&kernelContext_1)->k_0+_S46;
            kw_1[0U] = *_S47;
            uint device* _S48 = (&kernelContext_1)->k_0+(_S46 + 1U);
            kw_1[1U] = *_S48;
            uint device* _S49 = (&kernelContext_1)->k_0+(_S46 + 2U);
            kw_1[2U] = *_S49;
            uint device* _S50 = (&kernelContext_1)->k_0+(_S46 + 3U);
            kw_1[3U] = *_S50;
            ch_0[1U] = fma(qc_0[1U][7U], attnHi_0(*_S50), fma(qc_0[1U][6U], attnLo_0(*_S50), fma(qc_0[1U][5U], attnHi_0(*_S49), fma(qc_0[1U][4U], attnLo_0(*_S49), fma(qc_0[1U][3U], attnHi_0(*_S48), fma(qc_0[1U][2U], attnLo_0(*_S48), fma(qc_0[1U][1U], attnHi_0(*_S47), fma(qc_0[1U][0U], attnLo_0(*_S47), ch_0[1U]))))))));
            thread array<uint, int(4)> kw_2;
            uint _S51 = _S40 + _S25 * 4U;
            uint device* _S52 = (&kernelContext_1)->k_0+_S51;
            kw_2[0U] = *_S52;
            uint device* _S53 = (&kernelContext_1)->k_0+(_S51 + 1U);
            kw_2[1U] = *_S53;
            uint device* _S54 = (&kernelContext_1)->k_0+(_S51 + 2U);
            kw_2[2U] = *_S54;
            uint device* _S55 = (&kernelContext_1)->k_0+(_S51 + 3U);
            kw_2[3U] = *_S55;
            ch_0[2U] = fma(qc_0[2U][7U], attnHi_0(*_S55), fma(qc_0[2U][6U], attnLo_0(*_S55), fma(qc_0[2U][5U], attnHi_0(*_S54), fma(qc_0[2U][4U], attnLo_0(*_S54), fma(qc_0[2U][3U], attnHi_0(*_S53), fma(qc_0[2U][2U], attnLo_0(*_S53), fma(qc_0[2U][1U], attnHi_0(*_S52), fma(qc_0[2U][0U], attnLo_0(*_S52), ch_0[2U]))))))));
            thread array<uint, int(4)> kw_3;
            uint _S56 = _S40 + _S27 * 4U;
            uint device* _S57 = (&kernelContext_1)->k_0+_S56;
            kw_3[0U] = *_S57;
            uint device* _S58 = (&kernelContext_1)->k_0+(_S56 + 1U);
            kw_3[1U] = *_S58;
            uint device* _S59 = (&kernelContext_1)->k_0+(_S56 + 2U);
            kw_3[2U] = *_S59;
            uint device* _S60 = (&kernelContext_1)->k_0+(_S56 + 3U);
            kw_3[3U] = *_S60;
            ch_0[3U] = fma(qc_0[3U][7U], attnHi_0(*_S60), fma(qc_0[3U][6U], attnLo_0(*_S60), fma(qc_0[3U][5U], attnHi_0(*_S59), fma(qc_0[3U][4U], attnLo_0(*_S59), fma(qc_0[3U][3U], attnHi_0(*_S58), fma(qc_0[3U][2U], attnLo_0(*_S58), fma(qc_0[3U][1U], attnHi_0(*_S57), fma(qc_0[3U][0U], attnLo_0(*_S57), ch_0[3U]))))))));
            thread array<uint, int(4)> kw_4;
            uint _S61 = _S40 + _S29 * 4U;
            uint device* _S62 = (&kernelContext_1)->k_0+_S61;
            kw_4[0U] = *_S62;
            uint device* _S63 = (&kernelContext_1)->k_0+(_S61 + 1U);
            kw_4[1U] = *_S63;
            uint device* _S64 = (&kernelContext_1)->k_0+(_S61 + 2U);
            kw_4[2U] = *_S64;
            uint device* _S65 = (&kernelContext_1)->k_0+(_S61 + 3U);
            kw_4[3U] = *_S65;
            ch_0[4U] = fma(qc_0[4U][7U], attnHi_0(*_S65), fma(qc_0[4U][6U], attnLo_0(*_S65), fma(qc_0[4U][5U], attnHi_0(*_S64), fma(qc_0[4U][4U], attnLo_0(*_S64), fma(qc_0[4U][3U], attnHi_0(*_S63), fma(qc_0[4U][2U], attnLo_0(*_S63), fma(qc_0[4U][1U], attnHi_0(*_S62), fma(qc_0[4U][0U], attnLo_0(*_S62), ch_0[4U]))))))));
            thread array<uint, int(4)> kw_5;
            uint _S66 = _S40 + _S31 * 4U;
            uint device* _S67 = (&kernelContext_1)->k_0+_S66;
            kw_5[0U] = *_S67;
            uint device* _S68 = (&kernelContext_1)->k_0+(_S66 + 1U);
            kw_5[1U] = *_S68;
            uint device* _S69 = (&kernelContext_1)->k_0+(_S66 + 2U);
            kw_5[2U] = *_S69;
            uint device* _S70 = (&kernelContext_1)->k_0+(_S66 + 3U);
            kw_5[3U] = *_S70;
            ch_0[5U] = fma(qc_0[5U][7U], attnHi_0(*_S70), fma(qc_0[5U][6U], attnLo_0(*_S70), fma(qc_0[5U][5U], attnHi_0(*_S69), fma(qc_0[5U][4U], attnLo_0(*_S69), fma(qc_0[5U][3U], attnHi_0(*_S68), fma(qc_0[5U][2U], attnLo_0(*_S68), fma(qc_0[5U][1U], attnHi_0(*_S67), fma(qc_0[5U][0U], attnLo_0(*_S67), ch_0[5U]))))))));
            thread array<uint, int(4)> kw_6;
            uint _S71 = _S40 + _S33 * 4U;
            uint device* _S72 = (&kernelContext_1)->k_0+_S71;
            kw_6[0U] = *_S72;
            uint device* _S73 = (&kernelContext_1)->k_0+(_S71 + 1U);
            kw_6[1U] = *_S73;
            uint device* _S74 = (&kernelContext_1)->k_0+(_S71 + 2U);
            kw_6[2U] = *_S74;
            uint device* _S75 = (&kernelContext_1)->k_0+(_S71 + 3U);
            kw_6[3U] = *_S75;
            ch_0[6U] = fma(qc_0[6U][7U], attnHi_0(*_S75), fma(qc_0[6U][6U], attnLo_0(*_S75), fma(qc_0[6U][5U], attnHi_0(*_S74), fma(qc_0[6U][4U], attnLo_0(*_S74), fma(qc_0[6U][3U], attnHi_0(*_S73), fma(qc_0[6U][2U], attnLo_0(*_S73), fma(qc_0[6U][1U], attnHi_0(*_S72), fma(qc_0[6U][0U], attnLo_0(*_S72), ch_0[6U]))))))));
            thread array<uint, int(4)> kw_7;
            uint _S76 = _S40 + _S35 * 4U;
            uint device* _S77 = (&kernelContext_1)->k_0+_S76;
            kw_7[0U] = *_S77;
            uint device* _S78 = (&kernelContext_1)->k_0+(_S76 + 1U);
            kw_7[1U] = *_S78;
            uint device* _S79 = (&kernelContext_1)->k_0+(_S76 + 2U);
            kw_7[2U] = *_S79;
            uint device* _S80 = (&kernelContext_1)->k_0+(_S76 + 3U);
            kw_7[3U] = *_S80;
            ch_0[7U] = fma(qc_0[7U][7U], attnHi_0(*_S80), fma(qc_0[7U][6U], attnLo_0(*_S80), fma(qc_0[7U][5U], attnHi_0(*_S79), fma(qc_0[7U][4U], attnLo_0(*_S79), fma(qc_0[7U][3U], attnHi_0(*_S78), fma(qc_0[7U][2U], attnLo_0(*_S78), fma(qc_0[7U][1U], attnHi_0(*_S77), fma(qc_0[7U][0U], attnLo_0(*_S77), ch_0[7U]))))))));
        }
        float _S81 = ch_0[0U] + ch_0[4U];
        float _S82 = ch_0[1U] + ch_0[5U];
        float _S83 = ch_0[2U] + ch_0[6U];
        ch_0[2U] = _S83;
        float _S84 = ch_0[3U] + ch_0[7U];
        ch_0[3U] = _S84;
        ch_0[0U] = _S81 + _S83;
        ch_0[1U] = _S82 + _S84;
        float a_2 = ch_0[int(0)] + ch_0[int(1)];
        int _S85 = int(lane_0 ^ 2U);
        float _S86 = (simd_shuffle((a_2), ushort((_S85))));
        float a_3 = a_2 + _S86;
        int _S87 = int(lane_0 ^ 1U);
        float _S88 = (simd_shuffle((a_3), ushort((_S87))));
        float a_4 = a_3 + _S88;
        bool _S89;
        if(_S39)
        {
            _S89 = key_1 >= _S37;
        }
        else
        {
            _S89 = false;
        }
        if(_S89)
        {
            scored_0 = (&kernelContext_1)->p_2->scale_0 * a_4;
        }
        else
        {
            scored_0 = negInf_0;
        }
        int _S90 = int(4U * (lane_0 % 8U));
        float mine_0 = (simd_shuffle((scored_0), ushort((_S90))));
        float sj_0;
        if((lane_0 / 8U) == 0U)
        {
            sj_0 = mine_0;
        }
        else
        {
            sj_0 = negInf_0;
        }
        uint key_2 = b_2 + (8U + _S20);
        thread array<float, int(8)> ch_1;
        ch_1[0U] = 0.0;
        ch_1[1U] = 0.0;
        ch_1[2U] = 0.0;
        ch_1[3U] = 0.0;
        ch_1[4U] = 0.0;
        ch_1[5U] = 0.0;
        ch_1[6U] = 0.0;
        ch_1[7U] = 0.0;
        bool _S91 = key_2 < _S38;
        bool _S92;
        if(_S91)
        {
            _S92 = key_2 >= _S37;
        }
        else
        {
            _S92 = false;
        }
        if(_S92)
        {
            uint _S93 = kvRow_0(_S15, key_2, &kernelContext_1);
            thread array<uint, int(4)> kw_8;
            uint _S94 = _S93 + _S19 * 4U;
            uint device* _S95 = (&kernelContext_1)->k_0+_S94;
            kw_8[0U] = *_S95;
            uint device* _S96 = (&kernelContext_1)->k_0+(_S94 + 1U);
            kw_8[1U] = *_S96;
            uint device* _S97 = (&kernelContext_1)->k_0+(_S94 + 2U);
            kw_8[2U] = *_S97;
            uint device* _S98 = (&kernelContext_1)->k_0+(_S94 + 3U);
            kw_8[3U] = *_S98;
            ch_1[0U] = fma(qc_0[0U][7U], attnHi_0(*_S98), fma(qc_0[0U][6U], attnLo_0(*_S98), fma(qc_0[0U][5U], attnHi_0(*_S97), fma(qc_0[0U][4U], attnLo_0(*_S97), fma(qc_0[0U][3U], attnHi_0(*_S96), fma(qc_0[0U][2U], attnLo_0(*_S96), fma(qc_0[0U][1U], attnHi_0(*_S95), fma(qc_0[0U][0U], attnLo_0(*_S95), ch_1[0U]))))))));
            thread array<uint, int(4)> kw_9;
            uint _S99 = _S93 + _S23 * 4U;
            uint device* _S100 = (&kernelContext_1)->k_0+_S99;
            kw_9[0U] = *_S100;
            uint device* _S101 = (&kernelContext_1)->k_0+(_S99 + 1U);
            kw_9[1U] = *_S101;
            uint device* _S102 = (&kernelContext_1)->k_0+(_S99 + 2U);
            kw_9[2U] = *_S102;
            uint device* _S103 = (&kernelContext_1)->k_0+(_S99 + 3U);
            kw_9[3U] = *_S103;
            ch_1[1U] = fma(qc_0[1U][7U], attnHi_0(*_S103), fma(qc_0[1U][6U], attnLo_0(*_S103), fma(qc_0[1U][5U], attnHi_0(*_S102), fma(qc_0[1U][4U], attnLo_0(*_S102), fma(qc_0[1U][3U], attnHi_0(*_S101), fma(qc_0[1U][2U], attnLo_0(*_S101), fma(qc_0[1U][1U], attnHi_0(*_S100), fma(qc_0[1U][0U], attnLo_0(*_S100), ch_1[1U]))))))));
            thread array<uint, int(4)> kw_10;
            uint _S104 = _S93 + _S25 * 4U;
            uint device* _S105 = (&kernelContext_1)->k_0+_S104;
            kw_10[0U] = *_S105;
            uint device* _S106 = (&kernelContext_1)->k_0+(_S104 + 1U);
            kw_10[1U] = *_S106;
            uint device* _S107 = (&kernelContext_1)->k_0+(_S104 + 2U);
            kw_10[2U] = *_S107;
            uint device* _S108 = (&kernelContext_1)->k_0+(_S104 + 3U);
            kw_10[3U] = *_S108;
            ch_1[2U] = fma(qc_0[2U][7U], attnHi_0(*_S108), fma(qc_0[2U][6U], attnLo_0(*_S108), fma(qc_0[2U][5U], attnHi_0(*_S107), fma(qc_0[2U][4U], attnLo_0(*_S107), fma(qc_0[2U][3U], attnHi_0(*_S106), fma(qc_0[2U][2U], attnLo_0(*_S106), fma(qc_0[2U][1U], attnHi_0(*_S105), fma(qc_0[2U][0U], attnLo_0(*_S105), ch_1[2U]))))))));
            thread array<uint, int(4)> kw_11;
            uint _S109 = _S93 + _S27 * 4U;
            uint device* _S110 = (&kernelContext_1)->k_0+_S109;
            kw_11[0U] = *_S110;
            uint device* _S111 = (&kernelContext_1)->k_0+(_S109 + 1U);
            kw_11[1U] = *_S111;
            uint device* _S112 = (&kernelContext_1)->k_0+(_S109 + 2U);
            kw_11[2U] = *_S112;
            uint device* _S113 = (&kernelContext_1)->k_0+(_S109 + 3U);
            kw_11[3U] = *_S113;
            ch_1[3U] = fma(qc_0[3U][7U], attnHi_0(*_S113), fma(qc_0[3U][6U], attnLo_0(*_S113), fma(qc_0[3U][5U], attnHi_0(*_S112), fma(qc_0[3U][4U], attnLo_0(*_S112), fma(qc_0[3U][3U], attnHi_0(*_S111), fma(qc_0[3U][2U], attnLo_0(*_S111), fma(qc_0[3U][1U], attnHi_0(*_S110), fma(qc_0[3U][0U], attnLo_0(*_S110), ch_1[3U]))))))));
            thread array<uint, int(4)> kw_12;
            uint _S114 = _S93 + _S29 * 4U;
            uint device* _S115 = (&kernelContext_1)->k_0+_S114;
            kw_12[0U] = *_S115;
            uint device* _S116 = (&kernelContext_1)->k_0+(_S114 + 1U);
            kw_12[1U] = *_S116;
            uint device* _S117 = (&kernelContext_1)->k_0+(_S114 + 2U);
            kw_12[2U] = *_S117;
            uint device* _S118 = (&kernelContext_1)->k_0+(_S114 + 3U);
            kw_12[3U] = *_S118;
            ch_1[4U] = fma(qc_0[4U][7U], attnHi_0(*_S118), fma(qc_0[4U][6U], attnLo_0(*_S118), fma(qc_0[4U][5U], attnHi_0(*_S117), fma(qc_0[4U][4U], attnLo_0(*_S117), fma(qc_0[4U][3U], attnHi_0(*_S116), fma(qc_0[4U][2U], attnLo_0(*_S116), fma(qc_0[4U][1U], attnHi_0(*_S115), fma(qc_0[4U][0U], attnLo_0(*_S115), ch_1[4U]))))))));
            thread array<uint, int(4)> kw_13;
            uint _S119 = _S93 + _S31 * 4U;
            uint device* _S120 = (&kernelContext_1)->k_0+_S119;
            kw_13[0U] = *_S120;
            uint device* _S121 = (&kernelContext_1)->k_0+(_S119 + 1U);
            kw_13[1U] = *_S121;
            uint device* _S122 = (&kernelContext_1)->k_0+(_S119 + 2U);
            kw_13[2U] = *_S122;
            uint device* _S123 = (&kernelContext_1)->k_0+(_S119 + 3U);
            kw_13[3U] = *_S123;
            ch_1[5U] = fma(qc_0[5U][7U], attnHi_0(*_S123), fma(qc_0[5U][6U], attnLo_0(*_S123), fma(qc_0[5U][5U], attnHi_0(*_S122), fma(qc_0[5U][4U], attnLo_0(*_S122), fma(qc_0[5U][3U], attnHi_0(*_S121), fma(qc_0[5U][2U], attnLo_0(*_S121), fma(qc_0[5U][1U], attnHi_0(*_S120), fma(qc_0[5U][0U], attnLo_0(*_S120), ch_1[5U]))))))));
            thread array<uint, int(4)> kw_14;
            uint _S124 = _S93 + _S33 * 4U;
            uint device* _S125 = (&kernelContext_1)->k_0+_S124;
            kw_14[0U] = *_S125;
            uint device* _S126 = (&kernelContext_1)->k_0+(_S124 + 1U);
            kw_14[1U] = *_S126;
            uint device* _S127 = (&kernelContext_1)->k_0+(_S124 + 2U);
            kw_14[2U] = *_S127;
            uint device* _S128 = (&kernelContext_1)->k_0+(_S124 + 3U);
            kw_14[3U] = *_S128;
            ch_1[6U] = fma(qc_0[6U][7U], attnHi_0(*_S128), fma(qc_0[6U][6U], attnLo_0(*_S128), fma(qc_0[6U][5U], attnHi_0(*_S127), fma(qc_0[6U][4U], attnLo_0(*_S127), fma(qc_0[6U][3U], attnHi_0(*_S126), fma(qc_0[6U][2U], attnLo_0(*_S126), fma(qc_0[6U][1U], attnHi_0(*_S125), fma(qc_0[6U][0U], attnLo_0(*_S125), ch_1[6U]))))))));
            thread array<uint, int(4)> kw_15;
            uint _S129 = _S93 + _S35 * 4U;
            uint device* _S130 = (&kernelContext_1)->k_0+_S129;
            kw_15[0U] = *_S130;
            uint device* _S131 = (&kernelContext_1)->k_0+(_S129 + 1U);
            kw_15[1U] = *_S131;
            uint device* _S132 = (&kernelContext_1)->k_0+(_S129 + 2U);
            kw_15[2U] = *_S132;
            uint device* _S133 = (&kernelContext_1)->k_0+(_S129 + 3U);
            kw_15[3U] = *_S133;
            ch_1[7U] = fma(qc_0[7U][7U], attnHi_0(*_S133), fma(qc_0[7U][6U], attnLo_0(*_S133), fma(qc_0[7U][5U], attnHi_0(*_S132), fma(qc_0[7U][4U], attnLo_0(*_S132), fma(qc_0[7U][3U], attnHi_0(*_S131), fma(qc_0[7U][2U], attnLo_0(*_S131), fma(qc_0[7U][1U], attnHi_0(*_S130), fma(qc_0[7U][0U], attnLo_0(*_S130), ch_1[7U]))))))));
        }
        float _S134 = ch_1[0U] + ch_1[4U];
        float _S135 = ch_1[1U] + ch_1[5U];
        float _S136 = ch_1[2U] + ch_1[6U];
        ch_1[2U] = _S136;
        float _S137 = ch_1[3U] + ch_1[7U];
        ch_1[3U] = _S137;
        ch_1[0U] = _S134 + _S136;
        ch_1[1U] = _S135 + _S137;
        float a_5 = ch_1[int(0)] + ch_1[int(1)];
        float _S138 = (simd_shuffle((a_5), ushort((_S85))));
        float a_6 = a_5 + _S138;
        float _S139 = (simd_shuffle((a_6), ushort((_S87))));
        float a_7 = a_6 + _S139;
        bool _S140;
        if(_S91)
        {
            _S140 = key_2 >= _S37;
        }
        else
        {
            _S140 = false;
        }
        float scored_1;
        if(_S140)
        {
            scored_1 = (&kernelContext_1)->p_2->scale_0 * a_7;
        }
        else
        {
            scored_1 = negInf_0;
        }
        float mine_1 = (simd_shuffle((scored_1), ushort((_S90))));
        float sj_1;
        if((lane_0 / 8U) == 1U)
        {
            sj_1 = mine_1;
        }
        else
        {
            sj_1 = sj_0;
        }
        uint key_3 = b_2 + (16U + _S20);
        thread array<float, int(8)> ch_2;
        ch_2[0U] = 0.0;
        ch_2[1U] = 0.0;
        ch_2[2U] = 0.0;
        ch_2[3U] = 0.0;
        ch_2[4U] = 0.0;
        ch_2[5U] = 0.0;
        ch_2[6U] = 0.0;
        ch_2[7U] = 0.0;
        bool _S141 = key_3 < _S38;
        bool _S142;
        if(_S141)
        {
            _S142 = key_3 >= _S37;
        }
        else
        {
            _S142 = false;
        }
        if(_S142)
        {
            uint _S143 = kvRow_0(_S15, key_3, &kernelContext_1);
            thread array<uint, int(4)> kw_16;
            uint _S144 = _S143 + _S19 * 4U;
            uint device* _S145 = (&kernelContext_1)->k_0+_S144;
            kw_16[0U] = *_S145;
            uint device* _S146 = (&kernelContext_1)->k_0+(_S144 + 1U);
            kw_16[1U] = *_S146;
            uint device* _S147 = (&kernelContext_1)->k_0+(_S144 + 2U);
            kw_16[2U] = *_S147;
            uint device* _S148 = (&kernelContext_1)->k_0+(_S144 + 3U);
            kw_16[3U] = *_S148;
            ch_2[0U] = fma(qc_0[0U][7U], attnHi_0(*_S148), fma(qc_0[0U][6U], attnLo_0(*_S148), fma(qc_0[0U][5U], attnHi_0(*_S147), fma(qc_0[0U][4U], attnLo_0(*_S147), fma(qc_0[0U][3U], attnHi_0(*_S146), fma(qc_0[0U][2U], attnLo_0(*_S146), fma(qc_0[0U][1U], attnHi_0(*_S145), fma(qc_0[0U][0U], attnLo_0(*_S145), ch_2[0U]))))))));
            thread array<uint, int(4)> kw_17;
            uint _S149 = _S143 + _S23 * 4U;
            uint device* _S150 = (&kernelContext_1)->k_0+_S149;
            kw_17[0U] = *_S150;
            uint device* _S151 = (&kernelContext_1)->k_0+(_S149 + 1U);
            kw_17[1U] = *_S151;
            uint device* _S152 = (&kernelContext_1)->k_0+(_S149 + 2U);
            kw_17[2U] = *_S152;
            uint device* _S153 = (&kernelContext_1)->k_0+(_S149 + 3U);
            kw_17[3U] = *_S153;
            ch_2[1U] = fma(qc_0[1U][7U], attnHi_0(*_S153), fma(qc_0[1U][6U], attnLo_0(*_S153), fma(qc_0[1U][5U], attnHi_0(*_S152), fma(qc_0[1U][4U], attnLo_0(*_S152), fma(qc_0[1U][3U], attnHi_0(*_S151), fma(qc_0[1U][2U], attnLo_0(*_S151), fma(qc_0[1U][1U], attnHi_0(*_S150), fma(qc_0[1U][0U], attnLo_0(*_S150), ch_2[1U]))))))));
            thread array<uint, int(4)> kw_18;
            uint _S154 = _S143 + _S25 * 4U;
            uint device* _S155 = (&kernelContext_1)->k_0+_S154;
            kw_18[0U] = *_S155;
            uint device* _S156 = (&kernelContext_1)->k_0+(_S154 + 1U);
            kw_18[1U] = *_S156;
            uint device* _S157 = (&kernelContext_1)->k_0+(_S154 + 2U);
            kw_18[2U] = *_S157;
            uint device* _S158 = (&kernelContext_1)->k_0+(_S154 + 3U);
            kw_18[3U] = *_S158;
            ch_2[2U] = fma(qc_0[2U][7U], attnHi_0(*_S158), fma(qc_0[2U][6U], attnLo_0(*_S158), fma(qc_0[2U][5U], attnHi_0(*_S157), fma(qc_0[2U][4U], attnLo_0(*_S157), fma(qc_0[2U][3U], attnHi_0(*_S156), fma(qc_0[2U][2U], attnLo_0(*_S156), fma(qc_0[2U][1U], attnHi_0(*_S155), fma(qc_0[2U][0U], attnLo_0(*_S155), ch_2[2U]))))))));
            thread array<uint, int(4)> kw_19;
            uint _S159 = _S143 + _S27 * 4U;
            uint device* _S160 = (&kernelContext_1)->k_0+_S159;
            kw_19[0U] = *_S160;
            uint device* _S161 = (&kernelContext_1)->k_0+(_S159 + 1U);
            kw_19[1U] = *_S161;
            uint device* _S162 = (&kernelContext_1)->k_0+(_S159 + 2U);
            kw_19[2U] = *_S162;
            uint device* _S163 = (&kernelContext_1)->k_0+(_S159 + 3U);
            kw_19[3U] = *_S163;
            ch_2[3U] = fma(qc_0[3U][7U], attnHi_0(*_S163), fma(qc_0[3U][6U], attnLo_0(*_S163), fma(qc_0[3U][5U], attnHi_0(*_S162), fma(qc_0[3U][4U], attnLo_0(*_S162), fma(qc_0[3U][3U], attnHi_0(*_S161), fma(qc_0[3U][2U], attnLo_0(*_S161), fma(qc_0[3U][1U], attnHi_0(*_S160), fma(qc_0[3U][0U], attnLo_0(*_S160), ch_2[3U]))))))));
            thread array<uint, int(4)> kw_20;
            uint _S164 = _S143 + _S29 * 4U;
            uint device* _S165 = (&kernelContext_1)->k_0+_S164;
            kw_20[0U] = *_S165;
            uint device* _S166 = (&kernelContext_1)->k_0+(_S164 + 1U);
            kw_20[1U] = *_S166;
            uint device* _S167 = (&kernelContext_1)->k_0+(_S164 + 2U);
            kw_20[2U] = *_S167;
            uint device* _S168 = (&kernelContext_1)->k_0+(_S164 + 3U);
            kw_20[3U] = *_S168;
            ch_2[4U] = fma(qc_0[4U][7U], attnHi_0(*_S168), fma(qc_0[4U][6U], attnLo_0(*_S168), fma(qc_0[4U][5U], attnHi_0(*_S167), fma(qc_0[4U][4U], attnLo_0(*_S167), fma(qc_0[4U][3U], attnHi_0(*_S166), fma(qc_0[4U][2U], attnLo_0(*_S166), fma(qc_0[4U][1U], attnHi_0(*_S165), fma(qc_0[4U][0U], attnLo_0(*_S165), ch_2[4U]))))))));
            thread array<uint, int(4)> kw_21;
            uint _S169 = _S143 + _S31 * 4U;
            uint device* _S170 = (&kernelContext_1)->k_0+_S169;
            kw_21[0U] = *_S170;
            uint device* _S171 = (&kernelContext_1)->k_0+(_S169 + 1U);
            kw_21[1U] = *_S171;
            uint device* _S172 = (&kernelContext_1)->k_0+(_S169 + 2U);
            kw_21[2U] = *_S172;
            uint device* _S173 = (&kernelContext_1)->k_0+(_S169 + 3U);
            kw_21[3U] = *_S173;
            ch_2[5U] = fma(qc_0[5U][7U], attnHi_0(*_S173), fma(qc_0[5U][6U], attnLo_0(*_S173), fma(qc_0[5U][5U], attnHi_0(*_S172), fma(qc_0[5U][4U], attnLo_0(*_S172), fma(qc_0[5U][3U], attnHi_0(*_S171), fma(qc_0[5U][2U], attnLo_0(*_S171), fma(qc_0[5U][1U], attnHi_0(*_S170), fma(qc_0[5U][0U], attnLo_0(*_S170), ch_2[5U]))))))));
            thread array<uint, int(4)> kw_22;
            uint _S174 = _S143 + _S33 * 4U;
            uint device* _S175 = (&kernelContext_1)->k_0+_S174;
            kw_22[0U] = *_S175;
            uint device* _S176 = (&kernelContext_1)->k_0+(_S174 + 1U);
            kw_22[1U] = *_S176;
            uint device* _S177 = (&kernelContext_1)->k_0+(_S174 + 2U);
            kw_22[2U] = *_S177;
            uint device* _S178 = (&kernelContext_1)->k_0+(_S174 + 3U);
            kw_22[3U] = *_S178;
            ch_2[6U] = fma(qc_0[6U][7U], attnHi_0(*_S178), fma(qc_0[6U][6U], attnLo_0(*_S178), fma(qc_0[6U][5U], attnHi_0(*_S177), fma(qc_0[6U][4U], attnLo_0(*_S177), fma(qc_0[6U][3U], attnHi_0(*_S176), fma(qc_0[6U][2U], attnLo_0(*_S176), fma(qc_0[6U][1U], attnHi_0(*_S175), fma(qc_0[6U][0U], attnLo_0(*_S175), ch_2[6U]))))))));
            thread array<uint, int(4)> kw_23;
            uint _S179 = _S143 + _S35 * 4U;
            uint device* _S180 = (&kernelContext_1)->k_0+_S179;
            kw_23[0U] = *_S180;
            uint device* _S181 = (&kernelContext_1)->k_0+(_S179 + 1U);
            kw_23[1U] = *_S181;
            uint device* _S182 = (&kernelContext_1)->k_0+(_S179 + 2U);
            kw_23[2U] = *_S182;
            uint device* _S183 = (&kernelContext_1)->k_0+(_S179 + 3U);
            kw_23[3U] = *_S183;
            ch_2[7U] = fma(qc_0[7U][7U], attnHi_0(*_S183), fma(qc_0[7U][6U], attnLo_0(*_S183), fma(qc_0[7U][5U], attnHi_0(*_S182), fma(qc_0[7U][4U], attnLo_0(*_S182), fma(qc_0[7U][3U], attnHi_0(*_S181), fma(qc_0[7U][2U], attnLo_0(*_S181), fma(qc_0[7U][1U], attnHi_0(*_S180), fma(qc_0[7U][0U], attnLo_0(*_S180), ch_2[7U]))))))));
        }
        float _S184 = ch_2[0U] + ch_2[4U];
        float _S185 = ch_2[1U] + ch_2[5U];
        float _S186 = ch_2[2U] + ch_2[6U];
        ch_2[2U] = _S186;
        float _S187 = ch_2[3U] + ch_2[7U];
        ch_2[3U] = _S187;
        ch_2[0U] = _S184 + _S186;
        ch_2[1U] = _S185 + _S187;
        float a_8 = ch_2[int(0)] + ch_2[int(1)];
        float _S188 = (simd_shuffle((a_8), ushort((_S85))));
        float a_9 = a_8 + _S188;
        float _S189 = (simd_shuffle((a_9), ushort((_S87))));
        float a_10 = a_9 + _S189;
        bool _S190;
        if(_S141)
        {
            _S190 = key_3 >= _S37;
        }
        else
        {
            _S190 = false;
        }
        float scored_2;
        if(_S190)
        {
            scored_2 = (&kernelContext_1)->p_2->scale_0 * a_10;
        }
        else
        {
            scored_2 = negInf_0;
        }
        float mine_2 = (simd_shuffle((scored_2), ushort((_S90))));
        float sj_2;
        if((lane_0 / 8U) == 2U)
        {
            sj_2 = mine_2;
        }
        else
        {
            sj_2 = sj_1;
        }
        uint key_4 = b_2 + (24U + _S20);
        thread array<float, int(8)> ch_3;
        ch_3[0U] = 0.0;
        ch_3[1U] = 0.0;
        ch_3[2U] = 0.0;
        ch_3[3U] = 0.0;
        ch_3[4U] = 0.0;
        ch_3[5U] = 0.0;
        ch_3[6U] = 0.0;
        ch_3[7U] = 0.0;
        bool _S191 = key_4 < _S38;
        bool _S192;
        if(_S191)
        {
            _S192 = key_4 >= _S37;
        }
        else
        {
            _S192 = false;
        }
        if(_S192)
        {
            uint _S193 = kvRow_0(_S15, key_4, &kernelContext_1);
            thread array<uint, int(4)> kw_24;
            uint _S194 = _S193 + _S19 * 4U;
            uint device* _S195 = (&kernelContext_1)->k_0+_S194;
            kw_24[0U] = *_S195;
            uint device* _S196 = (&kernelContext_1)->k_0+(_S194 + 1U);
            kw_24[1U] = *_S196;
            uint device* _S197 = (&kernelContext_1)->k_0+(_S194 + 2U);
            kw_24[2U] = *_S197;
            uint device* _S198 = (&kernelContext_1)->k_0+(_S194 + 3U);
            kw_24[3U] = *_S198;
            ch_3[0U] = fma(qc_0[0U][7U], attnHi_0(*_S198), fma(qc_0[0U][6U], attnLo_0(*_S198), fma(qc_0[0U][5U], attnHi_0(*_S197), fma(qc_0[0U][4U], attnLo_0(*_S197), fma(qc_0[0U][3U], attnHi_0(*_S196), fma(qc_0[0U][2U], attnLo_0(*_S196), fma(qc_0[0U][1U], attnHi_0(*_S195), fma(qc_0[0U][0U], attnLo_0(*_S195), ch_3[0U]))))))));
            thread array<uint, int(4)> kw_25;
            uint _S199 = _S193 + _S23 * 4U;
            uint device* _S200 = (&kernelContext_1)->k_0+_S199;
            kw_25[0U] = *_S200;
            uint device* _S201 = (&kernelContext_1)->k_0+(_S199 + 1U);
            kw_25[1U] = *_S201;
            uint device* _S202 = (&kernelContext_1)->k_0+(_S199 + 2U);
            kw_25[2U] = *_S202;
            uint device* _S203 = (&kernelContext_1)->k_0+(_S199 + 3U);
            kw_25[3U] = *_S203;
            ch_3[1U] = fma(qc_0[1U][7U], attnHi_0(*_S203), fma(qc_0[1U][6U], attnLo_0(*_S203), fma(qc_0[1U][5U], attnHi_0(*_S202), fma(qc_0[1U][4U], attnLo_0(*_S202), fma(qc_0[1U][3U], attnHi_0(*_S201), fma(qc_0[1U][2U], attnLo_0(*_S201), fma(qc_0[1U][1U], attnHi_0(*_S200), fma(qc_0[1U][0U], attnLo_0(*_S200), ch_3[1U]))))))));
            thread array<uint, int(4)> kw_26;
            uint _S204 = _S193 + _S25 * 4U;
            uint device* _S205 = (&kernelContext_1)->k_0+_S204;
            kw_26[0U] = *_S205;
            uint device* _S206 = (&kernelContext_1)->k_0+(_S204 + 1U);
            kw_26[1U] = *_S206;
            uint device* _S207 = (&kernelContext_1)->k_0+(_S204 + 2U);
            kw_26[2U] = *_S207;
            uint device* _S208 = (&kernelContext_1)->k_0+(_S204 + 3U);
            kw_26[3U] = *_S208;
            ch_3[2U] = fma(qc_0[2U][7U], attnHi_0(*_S208), fma(qc_0[2U][6U], attnLo_0(*_S208), fma(qc_0[2U][5U], attnHi_0(*_S207), fma(qc_0[2U][4U], attnLo_0(*_S207), fma(qc_0[2U][3U], attnHi_0(*_S206), fma(qc_0[2U][2U], attnLo_0(*_S206), fma(qc_0[2U][1U], attnHi_0(*_S205), fma(qc_0[2U][0U], attnLo_0(*_S205), ch_3[2U]))))))));
            thread array<uint, int(4)> kw_27;
            uint _S209 = _S193 + _S27 * 4U;
            uint device* _S210 = (&kernelContext_1)->k_0+_S209;
            kw_27[0U] = *_S210;
            uint device* _S211 = (&kernelContext_1)->k_0+(_S209 + 1U);
            kw_27[1U] = *_S211;
            uint device* _S212 = (&kernelContext_1)->k_0+(_S209 + 2U);
            kw_27[2U] = *_S212;
            uint device* _S213 = (&kernelContext_1)->k_0+(_S209 + 3U);
            kw_27[3U] = *_S213;
            ch_3[3U] = fma(qc_0[3U][7U], attnHi_0(*_S213), fma(qc_0[3U][6U], attnLo_0(*_S213), fma(qc_0[3U][5U], attnHi_0(*_S212), fma(qc_0[3U][4U], attnLo_0(*_S212), fma(qc_0[3U][3U], attnHi_0(*_S211), fma(qc_0[3U][2U], attnLo_0(*_S211), fma(qc_0[3U][1U], attnHi_0(*_S210), fma(qc_0[3U][0U], attnLo_0(*_S210), ch_3[3U]))))))));
            thread array<uint, int(4)> kw_28;
            uint _S214 = _S193 + _S29 * 4U;
            uint device* _S215 = (&kernelContext_1)->k_0+_S214;
            kw_28[0U] = *_S215;
            uint device* _S216 = (&kernelContext_1)->k_0+(_S214 + 1U);
            kw_28[1U] = *_S216;
            uint device* _S217 = (&kernelContext_1)->k_0+(_S214 + 2U);
            kw_28[2U] = *_S217;
            uint device* _S218 = (&kernelContext_1)->k_0+(_S214 + 3U);
            kw_28[3U] = *_S218;
            ch_3[4U] = fma(qc_0[4U][7U], attnHi_0(*_S218), fma(qc_0[4U][6U], attnLo_0(*_S218), fma(qc_0[4U][5U], attnHi_0(*_S217), fma(qc_0[4U][4U], attnLo_0(*_S217), fma(qc_0[4U][3U], attnHi_0(*_S216), fma(qc_0[4U][2U], attnLo_0(*_S216), fma(qc_0[4U][1U], attnHi_0(*_S215), fma(qc_0[4U][0U], attnLo_0(*_S215), ch_3[4U]))))))));
            thread array<uint, int(4)> kw_29;
            uint _S219 = _S193 + _S31 * 4U;
            uint device* _S220 = (&kernelContext_1)->k_0+_S219;
            kw_29[0U] = *_S220;
            uint device* _S221 = (&kernelContext_1)->k_0+(_S219 + 1U);
            kw_29[1U] = *_S221;
            uint device* _S222 = (&kernelContext_1)->k_0+(_S219 + 2U);
            kw_29[2U] = *_S222;
            uint device* _S223 = (&kernelContext_1)->k_0+(_S219 + 3U);
            kw_29[3U] = *_S223;
            ch_3[5U] = fma(qc_0[5U][7U], attnHi_0(*_S223), fma(qc_0[5U][6U], attnLo_0(*_S223), fma(qc_0[5U][5U], attnHi_0(*_S222), fma(qc_0[5U][4U], attnLo_0(*_S222), fma(qc_0[5U][3U], attnHi_0(*_S221), fma(qc_0[5U][2U], attnLo_0(*_S221), fma(qc_0[5U][1U], attnHi_0(*_S220), fma(qc_0[5U][0U], attnLo_0(*_S220), ch_3[5U]))))))));
            thread array<uint, int(4)> kw_30;
            uint _S224 = _S193 + _S33 * 4U;
            uint device* _S225 = (&kernelContext_1)->k_0+_S224;
            kw_30[0U] = *_S225;
            uint device* _S226 = (&kernelContext_1)->k_0+(_S224 + 1U);
            kw_30[1U] = *_S226;
            uint device* _S227 = (&kernelContext_1)->k_0+(_S224 + 2U);
            kw_30[2U] = *_S227;
            uint device* _S228 = (&kernelContext_1)->k_0+(_S224 + 3U);
            kw_30[3U] = *_S228;
            ch_3[6U] = fma(qc_0[6U][7U], attnHi_0(*_S228), fma(qc_0[6U][6U], attnLo_0(*_S228), fma(qc_0[6U][5U], attnHi_0(*_S227), fma(qc_0[6U][4U], attnLo_0(*_S227), fma(qc_0[6U][3U], attnHi_0(*_S226), fma(qc_0[6U][2U], attnLo_0(*_S226), fma(qc_0[6U][1U], attnHi_0(*_S225), fma(qc_0[6U][0U], attnLo_0(*_S225), ch_3[6U]))))))));
            thread array<uint, int(4)> kw_31;
            uint _S229 = _S193 + _S35 * 4U;
            uint device* _S230 = (&kernelContext_1)->k_0+_S229;
            kw_31[0U] = *_S230;
            uint device* _S231 = (&kernelContext_1)->k_0+(_S229 + 1U);
            kw_31[1U] = *_S231;
            uint device* _S232 = (&kernelContext_1)->k_0+(_S229 + 2U);
            kw_31[2U] = *_S232;
            uint device* _S233 = (&kernelContext_1)->k_0+(_S229 + 3U);
            kw_31[3U] = *_S233;
            ch_3[7U] = fma(qc_0[7U][7U], attnHi_0(*_S233), fma(qc_0[7U][6U], attnLo_0(*_S233), fma(qc_0[7U][5U], attnHi_0(*_S232), fma(qc_0[7U][4U], attnLo_0(*_S232), fma(qc_0[7U][3U], attnHi_0(*_S231), fma(qc_0[7U][2U], attnLo_0(*_S231), fma(qc_0[7U][1U], attnHi_0(*_S230), fma(qc_0[7U][0U], attnLo_0(*_S230), ch_3[7U]))))))));
        }
        float _S234 = ch_3[0U] + ch_3[4U];
        float _S235 = ch_3[1U] + ch_3[5U];
        float _S236 = ch_3[2U] + ch_3[6U];
        ch_3[2U] = _S236;
        float _S237 = ch_3[3U] + ch_3[7U];
        ch_3[3U] = _S237;
        ch_3[0U] = _S234 + _S236;
        ch_3[1U] = _S235 + _S237;
        float a_11 = ch_3[int(0)] + ch_3[int(1)];
        float _S238 = (simd_shuffle((a_11), ushort((_S85))));
        float a_12 = a_11 + _S238;
        float _S239 = (simd_shuffle((a_12), ushort((_S87))));
        float a_13 = a_12 + _S239;
        bool _S240;
        if(_S191)
        {
            _S240 = key_4 >= _S37;
        }
        else
        {
            _S240 = false;
        }
        float scored_3;
        if(_S240)
        {
            scored_3 = (&kernelContext_1)->p_2->scale_0 * a_13;
        }
        else
        {
            scored_3 = negInf_0;
        }
        float mine_3 = (simd_shuffle((scored_3), ushort((_S90))));
        float sj_3;
        if((lane_0 / 8U) == 3U)
        {
            sj_3 = mine_3;
        }
        else
        {
            sj_3 = sj_2;
        }
        float _S241 = simd_max(sj_3);
        float _S242 = max(m_0, _S241);
        float alpha_0;
        if(m_0 == negInf_0)
        {
            alpha_0 = 0.0;
        }
        else
        {
            alpha_0 = attentionExp_0(m_0 - _S242);
        }
        float _S243;
        if(sj_3 == negInf_0)
        {
            _S243 = 0.0;
        }
        else
        {
            _S243 = attentionExp_0(sj_3 - _S242);
        }
        float _S244 = l_0 * alpha_0;
        acc_0[0U] = acc_0[0U] * alpha_0;
        acc_0[1U] = acc_0[1U] * alpha_0;
        acc_0[2U] = acc_0[2U] * alpha_0;
        acc_0[3U] = acc_0[3U] * alpha_0;
        acc_0[4U] = acc_0[4U] * alpha_0;
        acc_0[5U] = acc_0[5U] * alpha_0;
        acc_0[6U] = acc_0[6U] * alpha_0;
        acc_0[7U] = acc_0[7U] * alpha_0;
        j0_0 = _S37 - b_2;
        l_1 = _S244;
        for(;;)
        {
            uint _S245 = _S38 - b_2;
            if(j0_0 < _S245)
            {
            }
            else
            {
                break;
            }
            thread array<array<uint, int(4)>, int(8)> vw_0;
            uint _S246 = _S245 - 1U;
            uint _S247 = kvRow_0(_S15, b_2 + min(j0_0, _S246), &kernelContext_1);
            uint _S248 = lane_0 * 4U;
            uint _S249 = _S247 + _S248;
            vw_0[0U][0U] = *((&kernelContext_1)->v_0+_S249);
            vw_0[0U][1U] = *((&kernelContext_1)->v_0+(_S249 + 1U));
            vw_0[0U][2U] = *((&kernelContext_1)->v_0+(_S249 + 2U));
            vw_0[0U][3U] = *((&kernelContext_1)->v_0+(_S249 + 3U));
            uint _S250 = j0_0 + 1U;
            uint _S251 = kvRow_0(_S15, b_2 + min(_S250, _S246), &kernelContext_1);
            uint _S252 = _S251 + _S248;
            vw_0[1U][0U] = *((&kernelContext_1)->v_0+_S252);
            vw_0[1U][1U] = *((&kernelContext_1)->v_0+(_S252 + 1U));
            vw_0[1U][2U] = *((&kernelContext_1)->v_0+(_S252 + 2U));
            vw_0[1U][3U] = *((&kernelContext_1)->v_0+(_S252 + 3U));
            uint _S253 = j0_0 + 2U;
            uint _S254 = kvRow_0(_S15, b_2 + min(_S253, _S246), &kernelContext_1);
            uint _S255 = _S254 + _S248;
            vw_0[2U][0U] = *((&kernelContext_1)->v_0+_S255);
            vw_0[2U][1U] = *((&kernelContext_1)->v_0+(_S255 + 1U));
            vw_0[2U][2U] = *((&kernelContext_1)->v_0+(_S255 + 2U));
            vw_0[2U][3U] = *((&kernelContext_1)->v_0+(_S255 + 3U));
            uint _S256 = j0_0 + 3U;
            uint _S257 = kvRow_0(_S15, b_2 + min(_S256, _S246), &kernelContext_1);
            uint _S258 = _S257 + _S248;
            vw_0[3U][0U] = *((&kernelContext_1)->v_0+_S258);
            vw_0[3U][1U] = *((&kernelContext_1)->v_0+(_S258 + 1U));
            vw_0[3U][2U] = *((&kernelContext_1)->v_0+(_S258 + 2U));
            vw_0[3U][3U] = *((&kernelContext_1)->v_0+(_S258 + 3U));
            uint _S259 = j0_0 + 4U;
            uint _S260 = kvRow_0(_S15, b_2 + min(_S259, _S246), &kernelContext_1);
            uint _S261 = _S260 + _S248;
            vw_0[4U][0U] = *((&kernelContext_1)->v_0+_S261);
            vw_0[4U][1U] = *((&kernelContext_1)->v_0+(_S261 + 1U));
            vw_0[4U][2U] = *((&kernelContext_1)->v_0+(_S261 + 2U));
            vw_0[4U][3U] = *((&kernelContext_1)->v_0+(_S261 + 3U));
            uint _S262 = j0_0 + 5U;
            uint _S263 = kvRow_0(_S15, b_2 + min(_S262, _S246), &kernelContext_1);
            uint _S264 = _S263 + _S248;
            vw_0[5U][0U] = *((&kernelContext_1)->v_0+_S264);
            vw_0[5U][1U] = *((&kernelContext_1)->v_0+(_S264 + 1U));
            vw_0[5U][2U] = *((&kernelContext_1)->v_0+(_S264 + 2U));
            vw_0[5U][3U] = *((&kernelContext_1)->v_0+(_S264 + 3U));
            uint _S265 = j0_0 + 6U;
            uint _S266 = kvRow_0(_S15, b_2 + min(_S265, _S246), &kernelContext_1);
            uint _S267 = _S266 + _S248;
            vw_0[6U][0U] = *((&kernelContext_1)->v_0+_S267);
            vw_0[6U][1U] = *((&kernelContext_1)->v_0+(_S267 + 1U));
            vw_0[6U][2U] = *((&kernelContext_1)->v_0+(_S267 + 2U));
            vw_0[6U][3U] = *((&kernelContext_1)->v_0+(_S267 + 3U));
            uint _S268 = j0_0 + 7U;
            uint _S269 = kvRow_0(_S15, b_2 + min(_S268, _S246), &kernelContext_1);
            uint _S270 = _S269 + _S248;
            vw_0[7U][0U] = *((&kernelContext_1)->v_0+_S270);
            vw_0[7U][1U] = *((&kernelContext_1)->v_0+(_S270 + 1U));
            vw_0[7U][2U] = *((&kernelContext_1)->v_0+(_S270 + 2U));
            vw_0[7U][3U] = *((&kernelContext_1)->v_0+(_S270 + 3U));
            for(;;)
            {
                float l_2;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_0 = (simd_shuffle((_S243), ushort((int(min(j0_0, 31U))))));
                        if(j0_0 >= _S245)
                        {
                            l_2 = l_1;
                            break;
                        }
                        float _S271 = l_1 + pj_0;
                        acc_0[0U] = fma(pj_0, attnLo_0(vw_0[0U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_0, attnHi_0(vw_0[0U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_0, attnLo_0(vw_0[0U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_0, attnHi_0(vw_0[0U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_0, attnLo_0(vw_0[0U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_0, attnHi_0(vw_0[0U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_0, attnLo_0(vw_0[0U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_0, attnHi_0(vw_0[0U][3U]), acc_0[7U]);
                        l_2 = _S271;
                        break;
                    }
                    break;
                }
                float l_3;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_1 = (simd_shuffle((_S243), ushort((int(min(_S250, 31U))))));
                        if(_S250 >= _S245)
                        {
                            l_3 = l_2;
                            break;
                        }
                        float _S272 = l_2 + pj_1;
                        acc_0[0U] = fma(pj_1, attnLo_0(vw_0[1U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_1, attnHi_0(vw_0[1U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_1, attnLo_0(vw_0[1U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_1, attnHi_0(vw_0[1U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_1, attnLo_0(vw_0[1U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_1, attnHi_0(vw_0[1U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_1, attnLo_0(vw_0[1U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_1, attnHi_0(vw_0[1U][3U]), acc_0[7U]);
                        l_3 = _S272;
                        break;
                    }
                    break;
                }
                float l_4;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_2 = (simd_shuffle((_S243), ushort((int(min(_S253, 31U))))));
                        if(_S253 >= _S245)
                        {
                            l_4 = l_3;
                            break;
                        }
                        float _S273 = l_3 + pj_2;
                        acc_0[0U] = fma(pj_2, attnLo_0(vw_0[2U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_2, attnHi_0(vw_0[2U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_2, attnLo_0(vw_0[2U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_2, attnHi_0(vw_0[2U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_2, attnLo_0(vw_0[2U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_2, attnHi_0(vw_0[2U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_2, attnLo_0(vw_0[2U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_2, attnHi_0(vw_0[2U][3U]), acc_0[7U]);
                        l_4 = _S273;
                        break;
                    }
                    break;
                }
                float l_5;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_3 = (simd_shuffle((_S243), ushort((int(min(_S256, 31U))))));
                        if(_S256 >= _S245)
                        {
                            l_5 = l_4;
                            break;
                        }
                        float _S274 = l_4 + pj_3;
                        acc_0[0U] = fma(pj_3, attnLo_0(vw_0[3U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_3, attnHi_0(vw_0[3U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_3, attnLo_0(vw_0[3U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_3, attnHi_0(vw_0[3U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_3, attnLo_0(vw_0[3U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_3, attnHi_0(vw_0[3U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_3, attnLo_0(vw_0[3U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_3, attnHi_0(vw_0[3U][3U]), acc_0[7U]);
                        l_5 = _S274;
                        break;
                    }
                    break;
                }
                float l_6;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_4 = (simd_shuffle((_S243), ushort((int(min(_S259, 31U))))));
                        if(_S259 >= _S245)
                        {
                            l_6 = l_5;
                            break;
                        }
                        float _S275 = l_5 + pj_4;
                        acc_0[0U] = fma(pj_4, attnLo_0(vw_0[4U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_4, attnHi_0(vw_0[4U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_4, attnLo_0(vw_0[4U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_4, attnHi_0(vw_0[4U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_4, attnLo_0(vw_0[4U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_4, attnHi_0(vw_0[4U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_4, attnLo_0(vw_0[4U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_4, attnHi_0(vw_0[4U][3U]), acc_0[7U]);
                        l_6 = _S275;
                        break;
                    }
                    break;
                }
                float l_7;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_5 = (simd_shuffle((_S243), ushort((int(min(_S262, 31U))))));
                        if(_S262 >= _S245)
                        {
                            l_7 = l_6;
                            break;
                        }
                        float _S276 = l_6 + pj_5;
                        acc_0[0U] = fma(pj_5, attnLo_0(vw_0[5U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_5, attnHi_0(vw_0[5U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_5, attnLo_0(vw_0[5U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_5, attnHi_0(vw_0[5U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_5, attnLo_0(vw_0[5U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_5, attnHi_0(vw_0[5U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_5, attnLo_0(vw_0[5U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_5, attnHi_0(vw_0[5U][3U]), acc_0[7U]);
                        l_7 = _S276;
                        break;
                    }
                    break;
                }
                float l_8;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_6 = (simd_shuffle((_S243), ushort((int(min(_S265, 31U))))));
                        if(_S265 >= _S245)
                        {
                            l_8 = l_7;
                            break;
                        }
                        float _S277 = l_7 + pj_6;
                        acc_0[0U] = fma(pj_6, attnLo_0(vw_0[6U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_6, attnHi_0(vw_0[6U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_6, attnLo_0(vw_0[6U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_6, attnHi_0(vw_0[6U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_6, attnLo_0(vw_0[6U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_6, attnHi_0(vw_0[6U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_6, attnLo_0(vw_0[6U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_6, attnHi_0(vw_0[6U][3U]), acc_0[7U]);
                        l_8 = _S277;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        float pj_7 = (simd_shuffle((_S243), ushort((int(min(_S268, 31U))))));
                        if(_S268 >= _S245)
                        {
                            l_1 = l_8;
                            break;
                        }
                        float _S278 = l_8 + pj_7;
                        acc_0[0U] = fma(pj_7, attnLo_0(vw_0[7U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_7, attnHi_0(vw_0[7U][0U]), acc_0[1U]);
                        acc_0[2U] = fma(pj_7, attnLo_0(vw_0[7U][1U]), acc_0[2U]);
                        acc_0[3U] = fma(pj_7, attnHi_0(vw_0[7U][1U]), acc_0[3U]);
                        acc_0[4U] = fma(pj_7, attnLo_0(vw_0[7U][2U]), acc_0[4U]);
                        acc_0[5U] = fma(pj_7, attnHi_0(vw_0[7U][2U]), acc_0[5U]);
                        acc_0[6U] = fma(pj_7, attnLo_0(vw_0[7U][3U]), acc_0[6U]);
                        acc_0[7U] = fma(pj_7, attnHi_0(vw_0[7U][3U]), acc_0[7U]);
                        l_1 = _S278;
                        break;
                    }
                    break;
                }
                break;
            }
            j0_0 = j0_0 + 8U;
        }
        m_0 = _S242;
        c_1 = c_1 + 64U;
        l_0 = l_1;
    }
    if(lane_0 == 0U)
    {
        (*(&kernelContext_1)->sm_0)[s_0] = m_0;
        (*(&kernelContext_1)->sl_0)[s_0] = l_0;
    }
    uint _S279 = lane_0 * 8U;
    (*(&kernelContext_1)->sacc_0)[s_0][_S279] = acc_0[0U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 1U] = acc_0[1U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 2U] = acc_0[2U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 3U] = acc_0[3U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 4U] = acc_0[4U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 5U] = acc_0[5U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 6U] = acc_0[6U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S279 + 7U] = acc_0[7U];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float _S280 = max(max(negInf_0, (*(&kernelContext_1)->sm_0)[0U]), (*(&kernelContext_1)->sm_0)[1U]);
    uint pi_0 = (row_1 * p_3->heads_0 + head_0) * 32U + g_0;
    uint _S281 = 2U * (&kernelContext_1)->p_2->queries_0 * p_3->heads_0 * 32U;
    bool _S282 = tid_0 == 0U;
    if(_S282)
    {
        *((&kernelContext_1)->partials_0+2U * pi_0) = _S280;
    }
    if(_S280 == negInf_0)
    {
        if(_S282)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = 0.0;
        }
        return;
    }
    thread array<float, int(2)> w_3;
    thread array<bool, int(2)> live_0;
    bool _S283 = ((*(&kernelContext_1)->sm_0)[0U]) != negInf_0;
    live_0[0U] = _S283;
    if(_S283)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[0U] - _S280);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[0U] = m_0;
    bool _S284 = ((*(&kernelContext_1)->sm_0)[1U]) != negInf_0;
    live_0[1U] = _S284;
    if(_S284)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[1U] - _S280);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[1U] = m_0;
    j0_0 = tid_0;
    for(;;)
    {
        if(j0_0 <= 256U)
        {
        }
        else
        {
            break;
        }
        thread array<float, int(2)> t_0;
        thread array<bool, int(2)> tl_0;
        tl_0[0U] = live_0[0U];
        if(live_0[0U])
        {
            if(j0_0 == 256U)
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
            if(j0_0 == 256U)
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
        if(tl_0[int(0)])
        {
            _S13 = tl_0[int(1)];
        }
        else
        {
            _S13 = false;
        }
        if(_S13)
        {
            scored_0 = t_0[int(0)] + t_0[int(1)];
        }
        else
        {
            if(tl_0[int(0)])
            {
                scored_0 = t_0[int(0)];
            }
            else
            {
                scored_0 = t_0[int(1)];
            }
        }
        if(j0_0 == 256U)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = scored_0;
        }
        else
        {
            *((&kernelContext_1)->partials_0+(_S281 + pi_0 * 256U + j0_0)) = scored_0;
        }
        j0_0 = j0_0 + 64U;
    }
    return;
}

