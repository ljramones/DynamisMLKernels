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
    array<array<float, int(64)>, int(4)> threadgroup* sacc_0;
};

uint kvRow_0(uint kvHead_0, uint key_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S5 = key_0 / kernelContext_0->p_2->pageSize_0;
    uint _S6 = (*(kernelContext_0->table_0+_S5) * kernelContext_0->p_2->kvHeads_0 + kvHead_0) * kernelContext_0->p_2->pageSize_0;
    uint _S7 = key_0 % kernelContext_0->p_2->pageSize_0;
    return (_S6 + _S7) * 32U;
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

[[kernel]] void attn_decode3_64_4(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_3 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    threadgroup array<array<float, int(64)>, int(4)> sacc_1;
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
    uint _S23 = (head_0 * (&kernelContext_1)->p_2->queries_0 + row_1) * 64U;
    uint _S24 = _S21 * 2U;
    thread array<array<float, int(2)>, int(8)> qc_0;
    qc_0[0U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S24) / 2U), _S24);
    uint dim_0 = _S24 + 1U;
    qc_0[0U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_0) / 2U), dim_0);
    uint _S25 = _S21 + 4U;
    uint _S26 = _S25 * 2U;
    qc_0[1U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S26) / 2U), _S26);
    uint dim_1 = _S26 + 1U;
    qc_0[1U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_1) / 2U), dim_1);
    uint _S27 = _S21 + 8U;
    uint _S28 = _S27 * 2U;
    qc_0[2U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S28) / 2U), _S28);
    uint dim_2 = _S28 + 1U;
    qc_0[2U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_2) / 2U), dim_2);
    uint _S29 = _S21 + 12U;
    uint _S30 = _S29 * 2U;
    qc_0[3U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S30) / 2U), _S30);
    uint dim_3 = _S30 + 1U;
    qc_0[3U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_3) / 2U), dim_3);
    uint _S31 = _S21 + 16U;
    uint _S32 = _S31 * 2U;
    qc_0[4U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S32) / 2U), _S32);
    uint dim_4 = _S32 + 1U;
    qc_0[4U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_4) / 2U), dim_4);
    uint _S33 = _S21 + 20U;
    uint _S34 = _S33 * 2U;
    qc_0[5U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S34) / 2U), _S34);
    uint dim_5 = _S34 + 1U;
    qc_0[5U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_5) / 2U), dim_5);
    uint _S35 = _S21 + 24U;
    uint _S36 = _S35 * 2U;
    qc_0[6U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S36) / 2U), _S36);
    uint dim_6 = _S36 + 1U;
    qc_0[6U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_6) / 2U), dim_6);
    uint _S37 = _S21 + 28U;
    uint _S38 = _S37 * 2U;
    qc_0[7U][0U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + _S38) / 2U), _S38);
    uint dim_7 = _S38 + 1U;
    qc_0[7U][1U] = half16_0(*((&kernelContext_1)->q_0+(_S23 + dim_7) / 2U), dim_7);
    thread array<float, int(2)> acc_0;
    acc_0[0U] = 0.0;
    acc_0[1U] = 0.0;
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
            uint device* _S43 = (&kernelContext_1)->k_0+(_S42 + _S21);
            ch_0[0U] = fma(qc_0[0U][1U], attnHi_0(*_S43), fma(qc_0[0U][0U], attnLo_0(*_S43), ch_0[0U]));
            uint device* _S44 = (&kernelContext_1)->k_0+(_S42 + _S25);
            ch_0[1U] = fma(qc_0[1U][1U], attnHi_0(*_S44), fma(qc_0[1U][0U], attnLo_0(*_S44), ch_0[1U]));
            uint device* _S45 = (&kernelContext_1)->k_0+(_S42 + _S27);
            ch_0[2U] = fma(qc_0[2U][1U], attnHi_0(*_S45), fma(qc_0[2U][0U], attnLo_0(*_S45), ch_0[2U]));
            uint device* _S46 = (&kernelContext_1)->k_0+(_S42 + _S29);
            ch_0[3U] = fma(qc_0[3U][1U], attnHi_0(*_S46), fma(qc_0[3U][0U], attnLo_0(*_S46), ch_0[3U]));
            uint device* _S47 = (&kernelContext_1)->k_0+(_S42 + _S31);
            ch_0[4U] = fma(qc_0[4U][1U], attnHi_0(*_S47), fma(qc_0[4U][0U], attnLo_0(*_S47), ch_0[4U]));
            uint device* _S48 = (&kernelContext_1)->k_0+(_S42 + _S33);
            ch_0[5U] = fma(qc_0[5U][1U], attnHi_0(*_S48), fma(qc_0[5U][0U], attnLo_0(*_S48), ch_0[5U]));
            uint device* _S49 = (&kernelContext_1)->k_0+(_S42 + _S35);
            ch_0[6U] = fma(qc_0[6U][1U], attnHi_0(*_S49), fma(qc_0[6U][0U], attnLo_0(*_S49), ch_0[6U]));
            uint device* _S50 = (&kernelContext_1)->k_0+(_S42 + _S37);
            ch_0[7U] = fma(qc_0[7U][1U], attnHi_0(*_S50), fma(qc_0[7U][0U], attnLo_0(*_S50), ch_0[7U]));
        }
        float _S51 = ch_0[0U] + ch_0[4U];
        float _S52 = ch_0[1U] + ch_0[5U];
        float _S53 = ch_0[2U] + ch_0[6U];
        ch_0[2U] = _S53;
        float _S54 = ch_0[3U] + ch_0[7U];
        ch_0[3U] = _S54;
        ch_0[0U] = _S51 + _S53;
        ch_0[1U] = _S52 + _S54;
        float a_2 = ch_0[int(0)] + ch_0[int(1)];
        int _S55 = int(lane_0 ^ 2U);
        float _S56 = (simd_shuffle((a_2), ushort((_S55))));
        float a_3 = a_2 + _S56;
        int _S57 = int(lane_0 ^ 1U);
        float _S58 = (simd_shuffle((a_3), ushort((_S57))));
        float a_4 = a_3 + _S58;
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
        int _S59 = int(4U * (lane_0 % 8U));
        float mine_0 = (simd_shuffle((scored_2), ushort((_S59))));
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
        bool _S60 = key_2 < _S40;
        if(_S60)
        {
            _S14 = key_2 >= _S39;
        }
        else
        {
            _S14 = false;
        }
        if(_S14)
        {
            uint _S61 = kvRow_0(_S17, key_2, &kernelContext_1);
            uint device* _S62 = (&kernelContext_1)->k_0+(_S61 + _S21);
            ch_1[0U] = fma(qc_0[0U][1U], attnHi_0(*_S62), fma(qc_0[0U][0U], attnLo_0(*_S62), ch_1[0U]));
            uint device* _S63 = (&kernelContext_1)->k_0+(_S61 + _S25);
            ch_1[1U] = fma(qc_0[1U][1U], attnHi_0(*_S63), fma(qc_0[1U][0U], attnLo_0(*_S63), ch_1[1U]));
            uint device* _S64 = (&kernelContext_1)->k_0+(_S61 + _S27);
            ch_1[2U] = fma(qc_0[2U][1U], attnHi_0(*_S64), fma(qc_0[2U][0U], attnLo_0(*_S64), ch_1[2U]));
            uint device* _S65 = (&kernelContext_1)->k_0+(_S61 + _S29);
            ch_1[3U] = fma(qc_0[3U][1U], attnHi_0(*_S65), fma(qc_0[3U][0U], attnLo_0(*_S65), ch_1[3U]));
            uint device* _S66 = (&kernelContext_1)->k_0+(_S61 + _S31);
            ch_1[4U] = fma(qc_0[4U][1U], attnHi_0(*_S66), fma(qc_0[4U][0U], attnLo_0(*_S66), ch_1[4U]));
            uint device* _S67 = (&kernelContext_1)->k_0+(_S61 + _S33);
            ch_1[5U] = fma(qc_0[5U][1U], attnHi_0(*_S67), fma(qc_0[5U][0U], attnLo_0(*_S67), ch_1[5U]));
            uint device* _S68 = (&kernelContext_1)->k_0+(_S61 + _S35);
            ch_1[6U] = fma(qc_0[6U][1U], attnHi_0(*_S68), fma(qc_0[6U][0U], attnLo_0(*_S68), ch_1[6U]));
            uint device* _S69 = (&kernelContext_1)->k_0+(_S61 + _S37);
            ch_1[7U] = fma(qc_0[7U][1U], attnHi_0(*_S69), fma(qc_0[7U][0U], attnLo_0(*_S69), ch_1[7U]));
        }
        float _S70 = ch_1[0U] + ch_1[4U];
        float _S71 = ch_1[1U] + ch_1[5U];
        float _S72 = ch_1[2U] + ch_1[6U];
        ch_1[2U] = _S72;
        float _S73 = ch_1[3U] + ch_1[7U];
        ch_1[3U] = _S73;
        ch_1[0U] = _S70 + _S72;
        ch_1[1U] = _S71 + _S73;
        float a_5 = ch_1[int(0)] + ch_1[int(1)];
        float _S74 = (simd_shuffle((a_5), ushort((_S55))));
        float a_6 = a_5 + _S74;
        float _S75 = (simd_shuffle((a_6), ushort((_S57))));
        float a_7 = a_6 + _S75;
        if(_S60)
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
        float mine_1 = (simd_shuffle((scored_1), ushort((_S59))));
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
        bool _S76 = key_3 < _S40;
        if(_S76)
        {
            _S13 = key_3 >= _S39;
        }
        else
        {
            _S13 = false;
        }
        if(_S13)
        {
            uint _S77 = kvRow_0(_S17, key_3, &kernelContext_1);
            uint device* _S78 = (&kernelContext_1)->k_0+(_S77 + _S21);
            ch_2[0U] = fma(qc_0[0U][1U], attnHi_0(*_S78), fma(qc_0[0U][0U], attnLo_0(*_S78), ch_2[0U]));
            uint device* _S79 = (&kernelContext_1)->k_0+(_S77 + _S25);
            ch_2[1U] = fma(qc_0[1U][1U], attnHi_0(*_S79), fma(qc_0[1U][0U], attnLo_0(*_S79), ch_2[1U]));
            uint device* _S80 = (&kernelContext_1)->k_0+(_S77 + _S27);
            ch_2[2U] = fma(qc_0[2U][1U], attnHi_0(*_S80), fma(qc_0[2U][0U], attnLo_0(*_S80), ch_2[2U]));
            uint device* _S81 = (&kernelContext_1)->k_0+(_S77 + _S29);
            ch_2[3U] = fma(qc_0[3U][1U], attnHi_0(*_S81), fma(qc_0[3U][0U], attnLo_0(*_S81), ch_2[3U]));
            uint device* _S82 = (&kernelContext_1)->k_0+(_S77 + _S31);
            ch_2[4U] = fma(qc_0[4U][1U], attnHi_0(*_S82), fma(qc_0[4U][0U], attnLo_0(*_S82), ch_2[4U]));
            uint device* _S83 = (&kernelContext_1)->k_0+(_S77 + _S33);
            ch_2[5U] = fma(qc_0[5U][1U], attnHi_0(*_S83), fma(qc_0[5U][0U], attnLo_0(*_S83), ch_2[5U]));
            uint device* _S84 = (&kernelContext_1)->k_0+(_S77 + _S35);
            ch_2[6U] = fma(qc_0[6U][1U], attnHi_0(*_S84), fma(qc_0[6U][0U], attnLo_0(*_S84), ch_2[6U]));
            uint device* _S85 = (&kernelContext_1)->k_0+(_S77 + _S37);
            ch_2[7U] = fma(qc_0[7U][1U], attnHi_0(*_S85), fma(qc_0[7U][0U], attnLo_0(*_S85), ch_2[7U]));
        }
        float _S86 = ch_2[0U] + ch_2[4U];
        float _S87 = ch_2[1U] + ch_2[5U];
        float _S88 = ch_2[2U] + ch_2[6U];
        ch_2[2U] = _S88;
        float _S89 = ch_2[3U] + ch_2[7U];
        ch_2[3U] = _S89;
        ch_2[0U] = _S86 + _S88;
        ch_2[1U] = _S87 + _S89;
        float a_8 = ch_2[int(0)] + ch_2[int(1)];
        float _S90 = (simd_shuffle((a_8), ushort((_S55))));
        float a_9 = a_8 + _S90;
        float _S91 = (simd_shuffle((a_9), ushort((_S57))));
        float a_10 = a_9 + _S91;
        bool _S92;
        if(_S76)
        {
            _S92 = key_3 >= _S39;
        }
        else
        {
            _S92 = false;
        }
        if(_S92)
        {
            scored_0 = (&kernelContext_1)->p_2->scale_0 * a_10;
        }
        else
        {
            scored_0 = negInf_0;
        }
        float mine_2 = (simd_shuffle((scored_0), ushort((_S59))));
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
        bool _S93 = key_4 < _S40;
        bool _S94;
        if(_S93)
        {
            _S94 = key_4 >= _S39;
        }
        else
        {
            _S94 = false;
        }
        if(_S94)
        {
            uint _S95 = kvRow_0(_S17, key_4, &kernelContext_1);
            uint device* _S96 = (&kernelContext_1)->k_0+(_S95 + _S21);
            ch_3[0U] = fma(qc_0[0U][1U], attnHi_0(*_S96), fma(qc_0[0U][0U], attnLo_0(*_S96), ch_3[0U]));
            uint device* _S97 = (&kernelContext_1)->k_0+(_S95 + _S25);
            ch_3[1U] = fma(qc_0[1U][1U], attnHi_0(*_S97), fma(qc_0[1U][0U], attnLo_0(*_S97), ch_3[1U]));
            uint device* _S98 = (&kernelContext_1)->k_0+(_S95 + _S27);
            ch_3[2U] = fma(qc_0[2U][1U], attnHi_0(*_S98), fma(qc_0[2U][0U], attnLo_0(*_S98), ch_3[2U]));
            uint device* _S99 = (&kernelContext_1)->k_0+(_S95 + _S29);
            ch_3[3U] = fma(qc_0[3U][1U], attnHi_0(*_S99), fma(qc_0[3U][0U], attnLo_0(*_S99), ch_3[3U]));
            uint device* _S100 = (&kernelContext_1)->k_0+(_S95 + _S31);
            ch_3[4U] = fma(qc_0[4U][1U], attnHi_0(*_S100), fma(qc_0[4U][0U], attnLo_0(*_S100), ch_3[4U]));
            uint device* _S101 = (&kernelContext_1)->k_0+(_S95 + _S33);
            ch_3[5U] = fma(qc_0[5U][1U], attnHi_0(*_S101), fma(qc_0[5U][0U], attnLo_0(*_S101), ch_3[5U]));
            uint device* _S102 = (&kernelContext_1)->k_0+(_S95 + _S35);
            ch_3[6U] = fma(qc_0[6U][1U], attnHi_0(*_S102), fma(qc_0[6U][0U], attnLo_0(*_S102), ch_3[6U]));
            uint device* _S103 = (&kernelContext_1)->k_0+(_S95 + _S37);
            ch_3[7U] = fma(qc_0[7U][1U], attnHi_0(*_S103), fma(qc_0[7U][0U], attnLo_0(*_S103), ch_3[7U]));
        }
        float _S104 = ch_3[0U] + ch_3[4U];
        float _S105 = ch_3[1U] + ch_3[5U];
        float _S106 = ch_3[2U] + ch_3[6U];
        ch_3[2U] = _S106;
        float _S107 = ch_3[3U] + ch_3[7U];
        ch_3[3U] = _S107;
        ch_3[0U] = _S104 + _S106;
        ch_3[1U] = _S105 + _S107;
        float a_11 = ch_3[int(0)] + ch_3[int(1)];
        float _S108 = (simd_shuffle((a_11), ushort((_S55))));
        float a_12 = a_11 + _S108;
        float _S109 = (simd_shuffle((a_12), ushort((_S57))));
        float a_13 = a_12 + _S109;
        bool _S110;
        if(_S93)
        {
            _S110 = key_4 >= _S39;
        }
        else
        {
            _S110 = false;
        }
        float scored_3;
        if(_S110)
        {
            scored_3 = (&kernelContext_1)->p_2->scale_0 * a_13;
        }
        else
        {
            scored_3 = negInf_0;
        }
        float mine_3 = (simd_shuffle((scored_3), ushort((_S59))));
        float sj_3;
        if((lane_0 / 8U) == 3U)
        {
            sj_3 = mine_3;
        }
        else
        {
            sj_3 = sj_2;
        }
        float _S111 = simd_max(sj_3);
        float _S112 = max(m_0, _S111);
        float alpha_0;
        if(m_0 == negInf_0)
        {
            alpha_0 = 0.0;
        }
        else
        {
            alpha_0 = attentionExp_0(m_0 - _S112);
        }
        float _S113;
        if(sj_3 == negInf_0)
        {
            _S113 = 0.0;
        }
        else
        {
            _S113 = attentionExp_0(sj_3 - _S112);
        }
        float _S114 = l_0 * alpha_0;
        acc_0[0U] = acc_0[0U] * alpha_0;
        acc_0[1U] = acc_0[1U] * alpha_0;
        j0_0 = _S39 - b_2;
        l_1 = _S114;
        for(;;)
        {
            uint _S115 = _S40 - b_2;
            if(j0_0 < _S115)
            {
            }
            else
            {
                break;
            }
            thread array<array<uint, int(1)>, int(8)> vw_0;
            uint _S116 = _S115 - 1U;
            uint _S117 = kvRow_0(_S17, b_2 + min(j0_0, _S116), &kernelContext_1);
            vw_0[0U][0U] = *((&kernelContext_1)->v_0+(_S117 + lane_0));
            uint _S118 = j0_0 + 1U;
            uint _S119 = kvRow_0(_S17, b_2 + min(_S118, _S116), &kernelContext_1);
            vw_0[1U][0U] = *((&kernelContext_1)->v_0+(_S119 + lane_0));
            uint _S120 = j0_0 + 2U;
            uint _S121 = kvRow_0(_S17, b_2 + min(_S120, _S116), &kernelContext_1);
            vw_0[2U][0U] = *((&kernelContext_1)->v_0+(_S121 + lane_0));
            uint _S122 = j0_0 + 3U;
            uint _S123 = kvRow_0(_S17, b_2 + min(_S122, _S116), &kernelContext_1);
            vw_0[3U][0U] = *((&kernelContext_1)->v_0+(_S123 + lane_0));
            uint _S124 = j0_0 + 4U;
            uint _S125 = kvRow_0(_S17, b_2 + min(_S124, _S116), &kernelContext_1);
            vw_0[4U][0U] = *((&kernelContext_1)->v_0+(_S125 + lane_0));
            uint _S126 = j0_0 + 5U;
            uint _S127 = kvRow_0(_S17, b_2 + min(_S126, _S116), &kernelContext_1);
            vw_0[5U][0U] = *((&kernelContext_1)->v_0+(_S127 + lane_0));
            uint _S128 = j0_0 + 6U;
            uint _S129 = kvRow_0(_S17, b_2 + min(_S128, _S116), &kernelContext_1);
            vw_0[6U][0U] = *((&kernelContext_1)->v_0+(_S129 + lane_0));
            uint _S130 = j0_0 + 7U;
            uint _S131 = kvRow_0(_S17, b_2 + min(_S130, _S116), &kernelContext_1);
            vw_0[7U][0U] = *((&kernelContext_1)->v_0+(_S131 + lane_0));
            for(;;)
            {
                float l_2;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_0 = (simd_shuffle((_S113), ushort((int(min(j0_0, 31U))))));
                        if(j0_0 >= _S115)
                        {
                            l_2 = l_1;
                            break;
                        }
                        float _S132 = l_1 + pj_0;
                        acc_0[0U] = fma(pj_0, attnLo_0(vw_0[0U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_0, attnHi_0(vw_0[0U][0U]), acc_0[1U]);
                        l_2 = _S132;
                        break;
                    }
                    break;
                }
                float l_3;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_1 = (simd_shuffle((_S113), ushort((int(min(_S118, 31U))))));
                        if(_S118 >= _S115)
                        {
                            l_3 = l_2;
                            break;
                        }
                        float _S133 = l_2 + pj_1;
                        acc_0[0U] = fma(pj_1, attnLo_0(vw_0[1U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_1, attnHi_0(vw_0[1U][0U]), acc_0[1U]);
                        l_3 = _S133;
                        break;
                    }
                    break;
                }
                float l_4;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_2 = (simd_shuffle((_S113), ushort((int(min(_S120, 31U))))));
                        if(_S120 >= _S115)
                        {
                            l_4 = l_3;
                            break;
                        }
                        float _S134 = l_3 + pj_2;
                        acc_0[0U] = fma(pj_2, attnLo_0(vw_0[2U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_2, attnHi_0(vw_0[2U][0U]), acc_0[1U]);
                        l_4 = _S134;
                        break;
                    }
                    break;
                }
                float l_5;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_3 = (simd_shuffle((_S113), ushort((int(min(_S122, 31U))))));
                        if(_S122 >= _S115)
                        {
                            l_5 = l_4;
                            break;
                        }
                        float _S135 = l_4 + pj_3;
                        acc_0[0U] = fma(pj_3, attnLo_0(vw_0[3U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_3, attnHi_0(vw_0[3U][0U]), acc_0[1U]);
                        l_5 = _S135;
                        break;
                    }
                    break;
                }
                float l_6;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_4 = (simd_shuffle((_S113), ushort((int(min(_S124, 31U))))));
                        if(_S124 >= _S115)
                        {
                            l_6 = l_5;
                            break;
                        }
                        float _S136 = l_5 + pj_4;
                        acc_0[0U] = fma(pj_4, attnLo_0(vw_0[4U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_4, attnHi_0(vw_0[4U][0U]), acc_0[1U]);
                        l_6 = _S136;
                        break;
                    }
                    break;
                }
                float l_7;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_5 = (simd_shuffle((_S113), ushort((int(min(_S126, 31U))))));
                        if(_S126 >= _S115)
                        {
                            l_7 = l_6;
                            break;
                        }
                        float _S137 = l_6 + pj_5;
                        acc_0[0U] = fma(pj_5, attnLo_0(vw_0[5U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_5, attnHi_0(vw_0[5U][0U]), acc_0[1U]);
                        l_7 = _S137;
                        break;
                    }
                    break;
                }
                float l_8;
                for(;;)
                {
                    for(;;)
                    {
                        float pj_6 = (simd_shuffle((_S113), ushort((int(min(_S128, 31U))))));
                        if(_S128 >= _S115)
                        {
                            l_8 = l_7;
                            break;
                        }
                        float _S138 = l_7 + pj_6;
                        acc_0[0U] = fma(pj_6, attnLo_0(vw_0[6U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_6, attnHi_0(vw_0[6U][0U]), acc_0[1U]);
                        l_8 = _S138;
                        break;
                    }
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        float pj_7 = (simd_shuffle((_S113), ushort((int(min(_S130, 31U))))));
                        if(_S130 >= _S115)
                        {
                            l_1 = l_8;
                            break;
                        }
                        float _S139 = l_8 + pj_7;
                        acc_0[0U] = fma(pj_7, attnLo_0(vw_0[7U][0U]), acc_0[0U]);
                        acc_0[1U] = fma(pj_7, attnHi_0(vw_0[7U][0U]), acc_0[1U]);
                        l_1 = _S139;
                        break;
                    }
                    break;
                }
                break;
            }
            j0_0 = j0_0 + 8U;
        }
        m_0 = _S112;
        c_1 = c_1 + 128U;
        l_0 = l_1;
    }
    if(lane_0 == 0U)
    {
        (*(&kernelContext_1)->sm_0)[s_0] = m_0;
        (*(&kernelContext_1)->sl_0)[s_0] = l_0;
    }
    uint _S140 = lane_0 * 2U;
    (*(&kernelContext_1)->sacc_0)[s_0][_S140] = acc_0[0U];
    (*(&kernelContext_1)->sacc_0)[s_0][_S140 + 1U] = acc_0[1U];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float _S141 = max(max(max(max(negInf_0, (*(&kernelContext_1)->sm_0)[0U]), (*(&kernelContext_1)->sm_0)[1U]), (*(&kernelContext_1)->sm_0)[2U]), (*(&kernelContext_1)->sm_0)[3U]);
    uint pi_0 = (row_1 * p_3->heads_0 + head_0) * 32U + g_0;
    uint _S142 = 2U * (&kernelContext_1)->p_2->queries_0 * p_3->heads_0 * 32U;
    bool _S143 = tid_0 == 0U;
    if(_S143)
    {
        *((&kernelContext_1)->partials_0+2U * pi_0) = _S141;
    }
    if(_S141 == negInf_0)
    {
        if(_S143)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = 0.0;
        }
        return;
    }
    thread array<float, int(4)> w_3;
    thread array<bool, int(4)> live_0;
    bool _S144 = ((*(&kernelContext_1)->sm_0)[0U]) != negInf_0;
    live_0[0U] = _S144;
    if(_S144)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[0U] - _S141);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[0U] = m_0;
    bool _S145 = ((*(&kernelContext_1)->sm_0)[1U]) != negInf_0;
    live_0[1U] = _S145;
    if(_S145)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[1U] - _S141);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[1U] = m_0;
    bool _S146 = ((*(&kernelContext_1)->sm_0)[2U]) != negInf_0;
    live_0[2U] = _S146;
    if(_S146)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[2U] - _S141);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[2U] = m_0;
    bool _S147 = ((*(&kernelContext_1)->sm_0)[3U]) != negInf_0;
    live_0[3U] = _S147;
    if(_S147)
    {
        m_0 = attentionExp_0((*(&kernelContext_1)->sm_0)[3U] - _S141);
    }
    else
    {
        m_0 = 0.0;
    }
    w_3[3U] = m_0;
    j0_0 = tid_0;
    for(;;)
    {
        if(j0_0 <= 64U)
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
            if(j0_0 == 64U)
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
            if(j0_0 == 64U)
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
            if(j0_0 == 64U)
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
            if(j0_0 == 64U)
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
        if(j0_0 == 64U)
        {
            *((&kernelContext_1)->partials_0+(2U * pi_0 + 1U)) = scored_0;
        }
        else
        {
            *((&kernelContext_1)->partials_0+(_S142 + pi_0 * 64U + j0_0)) = scored_0;
        }
        j0_0 = j0_0 + 128U;
    }
    return;
}

