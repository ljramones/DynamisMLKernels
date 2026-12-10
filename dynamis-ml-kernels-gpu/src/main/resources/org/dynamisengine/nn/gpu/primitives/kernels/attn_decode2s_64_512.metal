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
    array<uint, int(1056)> threadgroup* ks_0;
    array<uint, int(1056)> threadgroup* vs_0;
};

uint kvWord4_0(uint kvHead_0, uint key_0, uint c4_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S1 = key_0 / kernelContext_0->p_1->pageSize_0;
    uint _S2 = (*(kernelContext_0->table_0+_S1) * kernelContext_0->p_1->kvHeads_0 + kvHead_0) * kernelContext_0->p_1->pageSize_0;
    uint _S3 = key_0 % kernelContext_0->p_1->pageSize_0;
    return (_S2 + _S3) * 8U + c4_0;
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

float decode2Tree32_0(const array<float, int(32)> thread* lane_0)
{
    thread array<float, int(32)> _S7 = *lane_0;
    float _S8 = _S7[0U] + _S7[16U];
    float _S9 = _S7[1U] + _S7[17U];
    float _S10 = _S7[2U] + _S7[18U];
    float _S11 = _S7[3U] + _S7[19U];
    float _S12 = _S7[4U] + _S7[20U];
    float _S13 = _S7[5U] + _S7[21U];
    float _S14 = _S7[6U] + _S7[22U];
    float _S15 = _S7[7U] + _S7[23U];
    float _S16 = _S7[8U] + _S7[24U];
    _S7[8U] = _S16;
    float _S17 = _S7[9U] + _S7[25U];
    _S7[9U] = _S17;
    float _S18 = _S7[10U] + _S7[26U];
    _S7[10U] = _S18;
    float _S19 = _S7[11U] + _S7[27U];
    _S7[11U] = _S19;
    float _S20 = _S7[12U] + _S7[28U];
    _S7[12U] = _S20;
    float _S21 = _S7[13U] + _S7[29U];
    _S7[13U] = _S21;
    float _S22 = _S7[14U] + _S7[30U];
    _S7[14U] = _S22;
    float _S23 = _S7[15U] + _S7[31U];
    _S7[15U] = _S23;
    float _S24 = _S8 + _S16;
    float _S25 = _S9 + _S17;
    float _S26 = _S10 + _S18;
    float _S27 = _S11 + _S19;
    float _S28 = _S12 + _S20;
    _S7[4U] = _S28;
    float _S29 = _S13 + _S21;
    _S7[5U] = _S29;
    float _S30 = _S14 + _S22;
    _S7[6U] = _S30;
    float _S31 = _S15 + _S23;
    _S7[7U] = _S31;
    float _S32 = _S24 + _S28;
    float _S33 = _S25 + _S29;
    float _S34 = _S26 + _S30;
    _S7[2U] = _S34;
    float _S35 = _S27 + _S31;
    _S7[3U] = _S35;
    _S7[0U] = _S32 + _S34;
    _S7[1U] = _S33 + _S35;
    return _S7[int(0)] + _S7[int(1)];
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S36;
    if(a_0 == 0.0)
    {
        _S36 = b_0 == 0.0;
    }
    else
    {
        _S36 = false;
    }
    if(_S36)
    {
        _S36 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S36 = false;
    }
    if(_S36)
    {
        return b_0;
    }
    float _S37;
    if(a_0 >= b_0)
    {
        _S37 = a_0;
    }
    else
    {
        _S37 = b_0;
    }
    return _S37;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S38;
    if(a_1 == 0.0)
    {
        _S38 = b_1 == 0.0;
    }
    else
    {
        _S38 = false;
    }
    if(_S38)
    {
        _S38 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S38 = false;
    }
    if(_S38)
    {
        return b_1;
    }
    float _S39;
    if(a_1 <= b_1)
    {
        _S39 = a_1;
    }
    else
    {
        _S39 = b_1;
    }
    return _S39;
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
    float _S40;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S40 = reproducibleExp_0(x_1);
    }
    else
    {
        _S40 = exp(x_1);
    }
    return _S40;
}

uint decode2AccBase_0(const Decode2Params_0 constant* p_3)
{
    return 2U * p_3->queries_0 * p_3->heads_0 * p_3->partStride_0;
}

uint decode2Partial_0(const Decode2Params_0 constant* p_4, uint row_1, uint head_0, uint part_0)
{
    return (row_1 * p_4->heads_0 + head_0) * p_4->partStride_0 + part_0;
}

[[kernel]] void attn_decode2s_64_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* table_1 [[buffer(4)]], uint4 device* k_2 [[buffer(1)]], uint4 device* v_1 [[buffer(2)]], uint device* q_1 [[buffer(0)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_1 = p_5;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<uint, int(1056)> ks_1;
    (&kernelContext_1)->ks_0 = &ks_1;
    threadgroup array<uint, int(1056)> vs_1;
    (&kernelContext_1)->vs_0 = &vs_1;
    uint t_0 = local_0.x;
    uint _S41 = t_0 % 32U;
    uint _S42 = t_0 / 32U * VPS_0;
    uint vi_0 = _S42 + 3U;
    uint vi_1 = _S42 + 2U;
    uint vi_2 = _S42 + 1U;
    uint part_1 = group_0.x;
    uint _S43 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S44 = vi_0 % hpk_0;
    uint _S45 = vi_0 / hpk_0;
    uint _S46 = vi_1 % hpk_0;
    uint _S47 = vi_1 / hpk_0;
    uint _S48 = vi_2 % hpk_0;
    uint _S49 = vi_2 / hpk_0;
    uint _S50 = _S42 % hpk_0;
    uint _S51 = _S42 / hpk_0;
    uint _S52 = (&kernelContext_1)->p_1->rowCount_0 * hpk_0;
    bool _S53 = vi_0 >= _S52;
    bool _S54 = vi_1 >= _S52;
    bool _S55 = vi_2 >= _S52;
    bool _S56 = _S42 >= _S52;
    uint start_0 = part_1 * (&kernelContext_1)->p_1->partSize_0;
    uint _S57 = decode2Keys_0((&kernelContext_1)->p_1, (&kernelContext_1)->p_1->rowFirst_0 + (&kernelContext_1)->p_1->rowCount_0 - 1U);
    if(start_0 >= _S57)
    {
        return;
    }
    uint _S58 = min(start_0 + (&kernelContext_1)->p_1->partSize_0, _S57);
    float _S59 = (as_type<float>((4286578688U)));
    thread array<float, int(4)> m_0;
    thread array<float, int(4)> l_0;
    thread array<array<float, int(2)>, int(4)> acc_0;
    m_0[0U] = _S59;
    l_0[0U] = 0.0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    m_0[1U] = _S59;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    m_0[2U] = _S59;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    m_0[3U] = _S59;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    thread array<uint4, int(1)> pk_0;
    thread array<uint4, int(1)> pv_0;
    if(t_0 < (min(32U, _S58 - start_0) * 8U))
    {
        uint _S60 = t_0 % 8U;
        uint _S61 = kvWord4_0(_S43, start_0 + t_0 / 8U, _S60, &kernelContext_1);
        pk_0[0U] = *((&kernelContext_1)->k_0+_S61);
        uint _S62 = kvWord4_0(_S43, start_0 + t_0 / 8U, _S60, &kernelContext_1);
        pv_0[0U] = *((&kernelContext_1)->v_0+_S62);
    }
    bool _S63;
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S58)
        {
        }
        else
        {
            break;
        }
        uint _S64 = _S58 - b_2;
        uint _S65 = min(32U, _S64);
        if(t_0 < (_S65 * 8U))
        {
            uint base_0 = t_0 / 8U * 33U + 4U * (t_0 % 8U);
            (*(&kernelContext_1)->ks_0)[base_0] = pk_0[0U].x;
            uint _S66 = base_0 + 1U;
            (*(&kernelContext_1)->ks_0)[_S66] = pk_0[0U].y;
            uint _S67 = base_0 + 2U;
            (*(&kernelContext_1)->ks_0)[_S67] = pk_0[0U].z;
            uint _S68 = base_0 + 3U;
            (*(&kernelContext_1)->ks_0)[_S68] = pk_0[0U].w;
            (*(&kernelContext_1)->vs_0)[base_0] = pv_0[0U].x;
            (*(&kernelContext_1)->vs_0)[_S66] = pv_0[0U].y;
            (*(&kernelContext_1)->vs_0)[_S67] = pv_0[0U].z;
            (*(&kernelContext_1)->vs_0)[_S68] = pv_0[0U].w;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint _S69 = b_2 + 32U;
        if(_S69 < _S58)
        {
            if(t_0 < (min(32U, _S64 - 32U) * 8U))
            {
                uint _S70 = t_0 % 8U;
                uint _S71 = kvWord4_0(_S43, _S69 + t_0 / 8U, _S70, &kernelContext_1);
                pk_0[0U] = *((&kernelContext_1)->k_0+_S71);
                uint _S72 = kvWord4_0(_S43, _S69 + t_0 / 8U, _S70, &kernelContext_1);
                pv_0[0U] = *((&kernelContext_1)->v_0+_S72);
            }
        }
        for(;;)
        {
            float ll_0;
            float _S73;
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
                        _S63 = true;
                    }
                    else
                    {
                        _S63 = _S56;
                    }
                    if(_S63)
                    {
                        break;
                    }
                    uint row_2 = (&kernelContext_1)->p_1->rowFirst_0 + _S51;
                    uint head_1 = _S43 * hpk_0 + _S50;
                    uint _S74 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
                    uint _S75 = decode2WindowStart_0((&kernelContext_1)->p_1, _S74);
                    uint _S76 = max(b_2, _S75);
                    uint _S77 = min(_S69, min(_S58, _S74));
                    if(_S76 >= _S77)
                    {
                        break;
                    }
                    uint lo_0 = _S76 - b_2;
                    uint hi_0 = _S77 - b_2;
                    if(_S41 >= lo_0)
                    {
                        valid_0 = _S41 < hi_0;
                    }
                    else
                    {
                        valid_0 = false;
                    }
                    if(valid_0)
                    {
                        uint _S78 = (head_1 * (&kernelContext_1)->p_1->queries_0 + row_2) * 32U;
                        uint _S79 = _S78 + 31U;
                        uint _S80 = _S78 + 30U;
                        uint _S81 = _S78 + 29U;
                        uint _S82 = _S78 + 28U;
                        uint _S83 = _S78 + 27U;
                        uint _S84 = _S78 + 26U;
                        uint _S85 = _S78 + 25U;
                        uint _S86 = _S78 + 24U;
                        uint _S87 = _S78 + 23U;
                        uint _S88 = _S78 + 22U;
                        uint _S89 = _S78 + 21U;
                        uint _S90 = _S78 + 20U;
                        uint _S91 = _S78 + 19U;
                        uint _S92 = _S78 + 18U;
                        uint _S93 = _S78 + 17U;
                        uint _S94 = _S78 + 16U;
                        uint _S95 = _S78 + 15U;
                        uint _S96 = _S78 + 14U;
                        uint _S97 = _S78 + 13U;
                        uint _S98 = _S78 + 12U;
                        uint _S99 = _S78 + 11U;
                        uint _S100 = _S78 + 10U;
                        uint _S101 = _S78 + 9U;
                        uint _S102 = _S78 + 8U;
                        uint _S103 = _S78 + 7U;
                        uint _S104 = _S78 + 6U;
                        uint _S105 = _S78 + 5U;
                        uint _S106 = _S78 + 4U;
                        uint _S107 = _S78 + 3U;
                        uint _S108 = _S78 + 2U;
                        uint _S109 = _S78 + 1U;
                        uint device* _S110 = (&kernelContext_1)->q_0+_S78;
                        uint _S111 = _S41 * 33U;
                        thread array<float, int(32)> ln_0;
                        ln_0[0U] = fma(attnHi_0(*_S110), attnHi_0((*(&kernelContext_1)->ks_0)[_S111]), fma(attnLo_0(*_S110), attnLo_0((*(&kernelContext_1)->ks_0)[_S111]), 0.0));
                        uint device* _S112 = (&kernelContext_1)->q_0+_S109;
                        ln_0[1U] = fma(attnHi_0(*_S112), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 1U]), fma(attnLo_0(*_S112), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 1U]), 0.0));
                        uint device* _S113 = (&kernelContext_1)->q_0+_S108;
                        ln_0[2U] = fma(attnHi_0(*_S113), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 2U]), fma(attnLo_0(*_S113), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 2U]), 0.0));
                        uint device* _S114 = (&kernelContext_1)->q_0+_S107;
                        ln_0[3U] = fma(attnHi_0(*_S114), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 3U]), fma(attnLo_0(*_S114), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 3U]), 0.0));
                        uint device* _S115 = (&kernelContext_1)->q_0+_S106;
                        ln_0[4U] = fma(attnHi_0(*_S115), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 4U]), fma(attnLo_0(*_S115), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 4U]), 0.0));
                        uint device* _S116 = (&kernelContext_1)->q_0+_S105;
                        ln_0[5U] = fma(attnHi_0(*_S116), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 5U]), fma(attnLo_0(*_S116), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 5U]), 0.0));
                        uint device* _S117 = (&kernelContext_1)->q_0+_S104;
                        ln_0[6U] = fma(attnHi_0(*_S117), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 6U]), fma(attnLo_0(*_S117), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 6U]), 0.0));
                        uint device* _S118 = (&kernelContext_1)->q_0+_S103;
                        ln_0[7U] = fma(attnHi_0(*_S118), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 7U]), fma(attnLo_0(*_S118), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 7U]), 0.0));
                        uint device* _S119 = (&kernelContext_1)->q_0+_S102;
                        ln_0[8U] = fma(attnHi_0(*_S119), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 8U]), fma(attnLo_0(*_S119), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 8U]), 0.0));
                        uint device* _S120 = (&kernelContext_1)->q_0+_S101;
                        ln_0[9U] = fma(attnHi_0(*_S120), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 9U]), fma(attnLo_0(*_S120), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 9U]), 0.0));
                        uint device* _S121 = (&kernelContext_1)->q_0+_S100;
                        ln_0[10U] = fma(attnHi_0(*_S121), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 10U]), fma(attnLo_0(*_S121), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 10U]), 0.0));
                        uint device* _S122 = (&kernelContext_1)->q_0+_S99;
                        ln_0[11U] = fma(attnHi_0(*_S122), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 11U]), fma(attnLo_0(*_S122), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 11U]), 0.0));
                        uint device* _S123 = (&kernelContext_1)->q_0+_S98;
                        ln_0[12U] = fma(attnHi_0(*_S123), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 12U]), fma(attnLo_0(*_S123), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 12U]), 0.0));
                        uint device* _S124 = (&kernelContext_1)->q_0+_S97;
                        ln_0[13U] = fma(attnHi_0(*_S124), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 13U]), fma(attnLo_0(*_S124), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 13U]), 0.0));
                        uint device* _S125 = (&kernelContext_1)->q_0+_S96;
                        ln_0[14U] = fma(attnHi_0(*_S125), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 14U]), fma(attnLo_0(*_S125), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 14U]), 0.0));
                        uint device* _S126 = (&kernelContext_1)->q_0+_S95;
                        ln_0[15U] = fma(attnHi_0(*_S126), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 15U]), fma(attnLo_0(*_S126), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 15U]), 0.0));
                        uint device* _S127 = (&kernelContext_1)->q_0+_S94;
                        ln_0[16U] = fma(attnHi_0(*_S127), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 16U]), fma(attnLo_0(*_S127), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 16U]), 0.0));
                        uint device* _S128 = (&kernelContext_1)->q_0+_S93;
                        ln_0[17U] = fma(attnHi_0(*_S128), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 17U]), fma(attnLo_0(*_S128), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 17U]), 0.0));
                        uint device* _S129 = (&kernelContext_1)->q_0+_S92;
                        ln_0[18U] = fma(attnHi_0(*_S129), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 18U]), fma(attnLo_0(*_S129), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 18U]), 0.0));
                        uint device* _S130 = (&kernelContext_1)->q_0+_S91;
                        ln_0[19U] = fma(attnHi_0(*_S130), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 19U]), fma(attnLo_0(*_S130), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 19U]), 0.0));
                        uint device* _S131 = (&kernelContext_1)->q_0+_S90;
                        ln_0[20U] = fma(attnHi_0(*_S131), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 20U]), fma(attnLo_0(*_S131), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 20U]), 0.0));
                        uint device* _S132 = (&kernelContext_1)->q_0+_S89;
                        ln_0[21U] = fma(attnHi_0(*_S132), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 21U]), fma(attnLo_0(*_S132), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 21U]), 0.0));
                        uint device* _S133 = (&kernelContext_1)->q_0+_S88;
                        ln_0[22U] = fma(attnHi_0(*_S133), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 22U]), fma(attnLo_0(*_S133), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 22U]), 0.0));
                        uint device* _S134 = (&kernelContext_1)->q_0+_S87;
                        ln_0[23U] = fma(attnHi_0(*_S134), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 23U]), fma(attnLo_0(*_S134), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 23U]), 0.0));
                        uint device* _S135 = (&kernelContext_1)->q_0+_S86;
                        ln_0[24U] = fma(attnHi_0(*_S135), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 24U]), fma(attnLo_0(*_S135), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 24U]), 0.0));
                        uint device* _S136 = (&kernelContext_1)->q_0+_S85;
                        ln_0[25U] = fma(attnHi_0(*_S136), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 25U]), fma(attnLo_0(*_S136), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 25U]), 0.0));
                        uint device* _S137 = (&kernelContext_1)->q_0+_S84;
                        ln_0[26U] = fma(attnHi_0(*_S137), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 26U]), fma(attnLo_0(*_S137), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 26U]), 0.0));
                        uint device* _S138 = (&kernelContext_1)->q_0+_S83;
                        ln_0[27U] = fma(attnHi_0(*_S138), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 27U]), fma(attnLo_0(*_S138), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 27U]), 0.0));
                        uint device* _S139 = (&kernelContext_1)->q_0+_S82;
                        ln_0[28U] = fma(attnHi_0(*_S139), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 28U]), fma(attnLo_0(*_S139), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 28U]), 0.0));
                        uint device* _S140 = (&kernelContext_1)->q_0+_S81;
                        ln_0[29U] = fma(attnHi_0(*_S140), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 29U]), fma(attnLo_0(*_S140), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 29U]), 0.0));
                        uint device* _S141 = (&kernelContext_1)->q_0+_S80;
                        ln_0[30U] = fma(attnHi_0(*_S141), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 30U]), fma(attnLo_0(*_S141), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 30U]), 0.0));
                        uint device* _S142 = (&kernelContext_1)->q_0+_S79;
                        ln_0[31U] = fma(attnHi_0(*_S142), attnHi_0((*(&kernelContext_1)->ks_0)[_S111 + 31U]), fma(attnLo_0(*_S142), attnLo_0((*(&kernelContext_1)->ks_0)[_S111 + 31U]), 0.0));
                        float _S143 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S144 = ln_0;
                        float _S145 = decode2Tree32_0(&_S144);
                        s_0 = _S143 * _S145;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S146 = simd_max(s_0);
                    float _S147 = max(m_0[0U], _S146);
                    if((m_0[0U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[0U] - _S147);
                    }
                    if(valid_0)
                    {
                        _S73 = attentionExp_0(s_0 - _S147);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S148 = l_0[0U] * a_2;
                    thread array<float, int(2)> av_0;
                    av_0[0U] = acc_0[0U][0U] * a_2;
                    av_0[1U] = acc_0[0U][1U] * a_2;
                    j_0 = lo_0;
                    ll_0 = _S148;
                    for(;;)
                    {
                        if(j_0 < hi_0)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((_S73), ushort((int(j_0)))));
                        float _S149 = ll_0 + pj_0;
                        uint w_2 = (*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41];
                        av_0[0U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41]), av_0[0U]);
                        av_0[1U] = fma(pj_0, attnHi_0(w_2), av_0[1U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S149;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S147;
                    acc_0[0U][0U] = av_0[0U];
                    acc_0[0U][1U] = av_0[1U];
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
                        valid_0 = _S55;
                    }
                    if(valid_0)
                    {
                        break;
                    }
                    uint row_3 = (&kernelContext_1)->p_1->rowFirst_0 + _S49;
                    uint head_2 = _S43 * hpk_0 + _S48;
                    uint _S150 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                    uint _S151 = decode2WindowStart_0((&kernelContext_1)->p_1, _S150);
                    uint _S152 = max(b_2, _S151);
                    uint _S153 = min(_S69, min(_S58, _S150));
                    if(_S152 >= _S153)
                    {
                        break;
                    }
                    uint lo_1 = _S152 - b_2;
                    uint hi_1 = _S153 - b_2;
                    if(_S41 >= lo_1)
                    {
                        valid_1 = _S41 < hi_1;
                    }
                    else
                    {
                        valid_1 = false;
                    }
                    if(valid_1)
                    {
                        uint _S154 = (head_2 * (&kernelContext_1)->p_1->queries_0 + row_3) * 32U;
                        uint _S155 = _S154 + 31U;
                        uint _S156 = _S154 + 30U;
                        uint _S157 = _S154 + 29U;
                        uint _S158 = _S154 + 28U;
                        uint _S159 = _S154 + 27U;
                        uint _S160 = _S154 + 26U;
                        uint _S161 = _S154 + 25U;
                        uint _S162 = _S154 + 24U;
                        uint _S163 = _S154 + 23U;
                        uint _S164 = _S154 + 22U;
                        uint _S165 = _S154 + 21U;
                        uint _S166 = _S154 + 20U;
                        uint _S167 = _S154 + 19U;
                        uint _S168 = _S154 + 18U;
                        uint _S169 = _S154 + 17U;
                        uint _S170 = _S154 + 16U;
                        uint _S171 = _S154 + 15U;
                        uint _S172 = _S154 + 14U;
                        uint _S173 = _S154 + 13U;
                        uint _S174 = _S154 + 12U;
                        uint _S175 = _S154 + 11U;
                        uint _S176 = _S154 + 10U;
                        uint _S177 = _S154 + 9U;
                        uint _S178 = _S154 + 8U;
                        uint _S179 = _S154 + 7U;
                        uint _S180 = _S154 + 6U;
                        uint _S181 = _S154 + 5U;
                        uint _S182 = _S154 + 4U;
                        uint _S183 = _S154 + 3U;
                        uint _S184 = _S154 + 2U;
                        uint _S185 = _S154 + 1U;
                        uint device* _S186 = (&kernelContext_1)->q_0+_S154;
                        uint _S187 = _S41 * 33U;
                        thread array<float, int(32)> ln_1;
                        ln_1[0U] = fma(attnHi_0(*_S186), attnHi_0((*(&kernelContext_1)->ks_0)[_S187]), fma(attnLo_0(*_S186), attnLo_0((*(&kernelContext_1)->ks_0)[_S187]), 0.0));
                        uint device* _S188 = (&kernelContext_1)->q_0+_S185;
                        ln_1[1U] = fma(attnHi_0(*_S188), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 1U]), fma(attnLo_0(*_S188), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 1U]), 0.0));
                        uint device* _S189 = (&kernelContext_1)->q_0+_S184;
                        ln_1[2U] = fma(attnHi_0(*_S189), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 2U]), fma(attnLo_0(*_S189), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 2U]), 0.0));
                        uint device* _S190 = (&kernelContext_1)->q_0+_S183;
                        ln_1[3U] = fma(attnHi_0(*_S190), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 3U]), fma(attnLo_0(*_S190), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 3U]), 0.0));
                        uint device* _S191 = (&kernelContext_1)->q_0+_S182;
                        ln_1[4U] = fma(attnHi_0(*_S191), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 4U]), fma(attnLo_0(*_S191), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 4U]), 0.0));
                        uint device* _S192 = (&kernelContext_1)->q_0+_S181;
                        ln_1[5U] = fma(attnHi_0(*_S192), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 5U]), fma(attnLo_0(*_S192), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 5U]), 0.0));
                        uint device* _S193 = (&kernelContext_1)->q_0+_S180;
                        ln_1[6U] = fma(attnHi_0(*_S193), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 6U]), fma(attnLo_0(*_S193), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 6U]), 0.0));
                        uint device* _S194 = (&kernelContext_1)->q_0+_S179;
                        ln_1[7U] = fma(attnHi_0(*_S194), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 7U]), fma(attnLo_0(*_S194), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 7U]), 0.0));
                        uint device* _S195 = (&kernelContext_1)->q_0+_S178;
                        ln_1[8U] = fma(attnHi_0(*_S195), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 8U]), fma(attnLo_0(*_S195), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 8U]), 0.0));
                        uint device* _S196 = (&kernelContext_1)->q_0+_S177;
                        ln_1[9U] = fma(attnHi_0(*_S196), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 9U]), fma(attnLo_0(*_S196), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 9U]), 0.0));
                        uint device* _S197 = (&kernelContext_1)->q_0+_S176;
                        ln_1[10U] = fma(attnHi_0(*_S197), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 10U]), fma(attnLo_0(*_S197), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 10U]), 0.0));
                        uint device* _S198 = (&kernelContext_1)->q_0+_S175;
                        ln_1[11U] = fma(attnHi_0(*_S198), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 11U]), fma(attnLo_0(*_S198), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 11U]), 0.0));
                        uint device* _S199 = (&kernelContext_1)->q_0+_S174;
                        ln_1[12U] = fma(attnHi_0(*_S199), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 12U]), fma(attnLo_0(*_S199), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 12U]), 0.0));
                        uint device* _S200 = (&kernelContext_1)->q_0+_S173;
                        ln_1[13U] = fma(attnHi_0(*_S200), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 13U]), fma(attnLo_0(*_S200), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 13U]), 0.0));
                        uint device* _S201 = (&kernelContext_1)->q_0+_S172;
                        ln_1[14U] = fma(attnHi_0(*_S201), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 14U]), fma(attnLo_0(*_S201), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 14U]), 0.0));
                        uint device* _S202 = (&kernelContext_1)->q_0+_S171;
                        ln_1[15U] = fma(attnHi_0(*_S202), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 15U]), fma(attnLo_0(*_S202), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 15U]), 0.0));
                        uint device* _S203 = (&kernelContext_1)->q_0+_S170;
                        ln_1[16U] = fma(attnHi_0(*_S203), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 16U]), fma(attnLo_0(*_S203), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 16U]), 0.0));
                        uint device* _S204 = (&kernelContext_1)->q_0+_S169;
                        ln_1[17U] = fma(attnHi_0(*_S204), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 17U]), fma(attnLo_0(*_S204), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 17U]), 0.0));
                        uint device* _S205 = (&kernelContext_1)->q_0+_S168;
                        ln_1[18U] = fma(attnHi_0(*_S205), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 18U]), fma(attnLo_0(*_S205), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 18U]), 0.0));
                        uint device* _S206 = (&kernelContext_1)->q_0+_S167;
                        ln_1[19U] = fma(attnHi_0(*_S206), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 19U]), fma(attnLo_0(*_S206), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 19U]), 0.0));
                        uint device* _S207 = (&kernelContext_1)->q_0+_S166;
                        ln_1[20U] = fma(attnHi_0(*_S207), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 20U]), fma(attnLo_0(*_S207), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 20U]), 0.0));
                        uint device* _S208 = (&kernelContext_1)->q_0+_S165;
                        ln_1[21U] = fma(attnHi_0(*_S208), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 21U]), fma(attnLo_0(*_S208), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 21U]), 0.0));
                        uint device* _S209 = (&kernelContext_1)->q_0+_S164;
                        ln_1[22U] = fma(attnHi_0(*_S209), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 22U]), fma(attnLo_0(*_S209), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 22U]), 0.0));
                        uint device* _S210 = (&kernelContext_1)->q_0+_S163;
                        ln_1[23U] = fma(attnHi_0(*_S210), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 23U]), fma(attnLo_0(*_S210), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 23U]), 0.0));
                        uint device* _S211 = (&kernelContext_1)->q_0+_S162;
                        ln_1[24U] = fma(attnHi_0(*_S211), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 24U]), fma(attnLo_0(*_S211), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 24U]), 0.0));
                        uint device* _S212 = (&kernelContext_1)->q_0+_S161;
                        ln_1[25U] = fma(attnHi_0(*_S212), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 25U]), fma(attnLo_0(*_S212), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 25U]), 0.0));
                        uint device* _S213 = (&kernelContext_1)->q_0+_S160;
                        ln_1[26U] = fma(attnHi_0(*_S213), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 26U]), fma(attnLo_0(*_S213), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 26U]), 0.0));
                        uint device* _S214 = (&kernelContext_1)->q_0+_S159;
                        ln_1[27U] = fma(attnHi_0(*_S214), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 27U]), fma(attnLo_0(*_S214), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 27U]), 0.0));
                        uint device* _S215 = (&kernelContext_1)->q_0+_S158;
                        ln_1[28U] = fma(attnHi_0(*_S215), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 28U]), fma(attnLo_0(*_S215), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 28U]), 0.0));
                        uint device* _S216 = (&kernelContext_1)->q_0+_S157;
                        ln_1[29U] = fma(attnHi_0(*_S216), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 29U]), fma(attnLo_0(*_S216), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 29U]), 0.0));
                        uint device* _S217 = (&kernelContext_1)->q_0+_S156;
                        ln_1[30U] = fma(attnHi_0(*_S217), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 30U]), fma(attnLo_0(*_S217), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 30U]), 0.0));
                        uint device* _S218 = (&kernelContext_1)->q_0+_S155;
                        ln_1[31U] = fma(attnHi_0(*_S218), attnHi_0((*(&kernelContext_1)->ks_0)[_S187 + 31U]), fma(attnLo_0(*_S218), attnLo_0((*(&kernelContext_1)->ks_0)[_S187 + 31U]), 0.0));
                        float _S219 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S220 = ln_1;
                        float _S221 = decode2Tree32_0(&_S220);
                        s_0 = _S219 * _S221;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S222 = simd_max(s_0);
                    float _S223 = max(m_0[1U], _S222);
                    if((m_0[1U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[1U] - _S223);
                    }
                    if(valid_1)
                    {
                        _S73 = attentionExp_0(s_0 - _S223);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S224 = l_0[1U] * a_2;
                    thread array<float, int(2)> av_1;
                    av_1[0U] = acc_0[1U][0U] * a_2;
                    av_1[1U] = acc_0[1U][1U] * a_2;
                    j_0 = lo_1;
                    ll_0 = _S224;
                    for(;;)
                    {
                        if(j_0 < hi_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((_S73), ushort((int(j_0)))));
                        float _S225 = ll_0 + pj_1;
                        uint w_3 = (*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41];
                        av_1[0U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41]), av_1[0U]);
                        av_1[1U] = fma(pj_1, attnHi_0(w_3), av_1[1U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S225;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S223;
                    acc_0[1U][0U] = av_1[0U];
                    acc_0[1U][1U] = av_1[1U];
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
                        valid_1 = _S54;
                    }
                    if(valid_1)
                    {
                        break;
                    }
                    uint row_4 = (&kernelContext_1)->p_1->rowFirst_0 + _S47;
                    uint head_3 = _S43 * hpk_0 + _S46;
                    uint _S226 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                    uint _S227 = decode2WindowStart_0((&kernelContext_1)->p_1, _S226);
                    uint _S228 = max(b_2, _S227);
                    uint _S229 = min(_S69, min(_S58, _S226));
                    if(_S228 >= _S229)
                    {
                        break;
                    }
                    uint lo_2 = _S228 - b_2;
                    uint hi_2 = _S229 - b_2;
                    if(_S41 >= lo_2)
                    {
                        valid_2 = _S41 < hi_2;
                    }
                    else
                    {
                        valid_2 = false;
                    }
                    if(valid_2)
                    {
                        uint _S230 = (head_3 * (&kernelContext_1)->p_1->queries_0 + row_4) * 32U;
                        uint _S231 = _S230 + 31U;
                        uint _S232 = _S230 + 30U;
                        uint _S233 = _S230 + 29U;
                        uint _S234 = _S230 + 28U;
                        uint _S235 = _S230 + 27U;
                        uint _S236 = _S230 + 26U;
                        uint _S237 = _S230 + 25U;
                        uint _S238 = _S230 + 24U;
                        uint _S239 = _S230 + 23U;
                        uint _S240 = _S230 + 22U;
                        uint _S241 = _S230 + 21U;
                        uint _S242 = _S230 + 20U;
                        uint _S243 = _S230 + 19U;
                        uint _S244 = _S230 + 18U;
                        uint _S245 = _S230 + 17U;
                        uint _S246 = _S230 + 16U;
                        uint _S247 = _S230 + 15U;
                        uint _S248 = _S230 + 14U;
                        uint _S249 = _S230 + 13U;
                        uint _S250 = _S230 + 12U;
                        uint _S251 = _S230 + 11U;
                        uint _S252 = _S230 + 10U;
                        uint _S253 = _S230 + 9U;
                        uint _S254 = _S230 + 8U;
                        uint _S255 = _S230 + 7U;
                        uint _S256 = _S230 + 6U;
                        uint _S257 = _S230 + 5U;
                        uint _S258 = _S230 + 4U;
                        uint _S259 = _S230 + 3U;
                        uint _S260 = _S230 + 2U;
                        uint _S261 = _S230 + 1U;
                        uint device* _S262 = (&kernelContext_1)->q_0+_S230;
                        uint _S263 = _S41 * 33U;
                        thread array<float, int(32)> ln_2;
                        ln_2[0U] = fma(attnHi_0(*_S262), attnHi_0((*(&kernelContext_1)->ks_0)[_S263]), fma(attnLo_0(*_S262), attnLo_0((*(&kernelContext_1)->ks_0)[_S263]), 0.0));
                        uint device* _S264 = (&kernelContext_1)->q_0+_S261;
                        ln_2[1U] = fma(attnHi_0(*_S264), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 1U]), fma(attnLo_0(*_S264), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 1U]), 0.0));
                        uint device* _S265 = (&kernelContext_1)->q_0+_S260;
                        ln_2[2U] = fma(attnHi_0(*_S265), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 2U]), fma(attnLo_0(*_S265), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 2U]), 0.0));
                        uint device* _S266 = (&kernelContext_1)->q_0+_S259;
                        ln_2[3U] = fma(attnHi_0(*_S266), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 3U]), fma(attnLo_0(*_S266), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 3U]), 0.0));
                        uint device* _S267 = (&kernelContext_1)->q_0+_S258;
                        ln_2[4U] = fma(attnHi_0(*_S267), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 4U]), fma(attnLo_0(*_S267), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 4U]), 0.0));
                        uint device* _S268 = (&kernelContext_1)->q_0+_S257;
                        ln_2[5U] = fma(attnHi_0(*_S268), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 5U]), fma(attnLo_0(*_S268), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 5U]), 0.0));
                        uint device* _S269 = (&kernelContext_1)->q_0+_S256;
                        ln_2[6U] = fma(attnHi_0(*_S269), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 6U]), fma(attnLo_0(*_S269), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 6U]), 0.0));
                        uint device* _S270 = (&kernelContext_1)->q_0+_S255;
                        ln_2[7U] = fma(attnHi_0(*_S270), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 7U]), fma(attnLo_0(*_S270), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 7U]), 0.0));
                        uint device* _S271 = (&kernelContext_1)->q_0+_S254;
                        ln_2[8U] = fma(attnHi_0(*_S271), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 8U]), fma(attnLo_0(*_S271), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 8U]), 0.0));
                        uint device* _S272 = (&kernelContext_1)->q_0+_S253;
                        ln_2[9U] = fma(attnHi_0(*_S272), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 9U]), fma(attnLo_0(*_S272), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 9U]), 0.0));
                        uint device* _S273 = (&kernelContext_1)->q_0+_S252;
                        ln_2[10U] = fma(attnHi_0(*_S273), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 10U]), fma(attnLo_0(*_S273), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 10U]), 0.0));
                        uint device* _S274 = (&kernelContext_1)->q_0+_S251;
                        ln_2[11U] = fma(attnHi_0(*_S274), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 11U]), fma(attnLo_0(*_S274), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 11U]), 0.0));
                        uint device* _S275 = (&kernelContext_1)->q_0+_S250;
                        ln_2[12U] = fma(attnHi_0(*_S275), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 12U]), fma(attnLo_0(*_S275), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 12U]), 0.0));
                        uint device* _S276 = (&kernelContext_1)->q_0+_S249;
                        ln_2[13U] = fma(attnHi_0(*_S276), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 13U]), fma(attnLo_0(*_S276), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 13U]), 0.0));
                        uint device* _S277 = (&kernelContext_1)->q_0+_S248;
                        ln_2[14U] = fma(attnHi_0(*_S277), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 14U]), fma(attnLo_0(*_S277), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 14U]), 0.0));
                        uint device* _S278 = (&kernelContext_1)->q_0+_S247;
                        ln_2[15U] = fma(attnHi_0(*_S278), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 15U]), fma(attnLo_0(*_S278), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 15U]), 0.0));
                        uint device* _S279 = (&kernelContext_1)->q_0+_S246;
                        ln_2[16U] = fma(attnHi_0(*_S279), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 16U]), fma(attnLo_0(*_S279), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 16U]), 0.0));
                        uint device* _S280 = (&kernelContext_1)->q_0+_S245;
                        ln_2[17U] = fma(attnHi_0(*_S280), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 17U]), fma(attnLo_0(*_S280), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 17U]), 0.0));
                        uint device* _S281 = (&kernelContext_1)->q_0+_S244;
                        ln_2[18U] = fma(attnHi_0(*_S281), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 18U]), fma(attnLo_0(*_S281), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 18U]), 0.0));
                        uint device* _S282 = (&kernelContext_1)->q_0+_S243;
                        ln_2[19U] = fma(attnHi_0(*_S282), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 19U]), fma(attnLo_0(*_S282), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 19U]), 0.0));
                        uint device* _S283 = (&kernelContext_1)->q_0+_S242;
                        ln_2[20U] = fma(attnHi_0(*_S283), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 20U]), fma(attnLo_0(*_S283), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 20U]), 0.0));
                        uint device* _S284 = (&kernelContext_1)->q_0+_S241;
                        ln_2[21U] = fma(attnHi_0(*_S284), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 21U]), fma(attnLo_0(*_S284), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 21U]), 0.0));
                        uint device* _S285 = (&kernelContext_1)->q_0+_S240;
                        ln_2[22U] = fma(attnHi_0(*_S285), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 22U]), fma(attnLo_0(*_S285), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 22U]), 0.0));
                        uint device* _S286 = (&kernelContext_1)->q_0+_S239;
                        ln_2[23U] = fma(attnHi_0(*_S286), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 23U]), fma(attnLo_0(*_S286), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 23U]), 0.0));
                        uint device* _S287 = (&kernelContext_1)->q_0+_S238;
                        ln_2[24U] = fma(attnHi_0(*_S287), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 24U]), fma(attnLo_0(*_S287), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 24U]), 0.0));
                        uint device* _S288 = (&kernelContext_1)->q_0+_S237;
                        ln_2[25U] = fma(attnHi_0(*_S288), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 25U]), fma(attnLo_0(*_S288), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 25U]), 0.0));
                        uint device* _S289 = (&kernelContext_1)->q_0+_S236;
                        ln_2[26U] = fma(attnHi_0(*_S289), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 26U]), fma(attnLo_0(*_S289), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 26U]), 0.0));
                        uint device* _S290 = (&kernelContext_1)->q_0+_S235;
                        ln_2[27U] = fma(attnHi_0(*_S290), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 27U]), fma(attnLo_0(*_S290), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 27U]), 0.0));
                        uint device* _S291 = (&kernelContext_1)->q_0+_S234;
                        ln_2[28U] = fma(attnHi_0(*_S291), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 28U]), fma(attnLo_0(*_S291), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 28U]), 0.0));
                        uint device* _S292 = (&kernelContext_1)->q_0+_S233;
                        ln_2[29U] = fma(attnHi_0(*_S292), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 29U]), fma(attnLo_0(*_S292), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 29U]), 0.0));
                        uint device* _S293 = (&kernelContext_1)->q_0+_S232;
                        ln_2[30U] = fma(attnHi_0(*_S293), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 30U]), fma(attnLo_0(*_S293), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 30U]), 0.0));
                        uint device* _S294 = (&kernelContext_1)->q_0+_S231;
                        ln_2[31U] = fma(attnHi_0(*_S294), attnHi_0((*(&kernelContext_1)->ks_0)[_S263 + 31U]), fma(attnLo_0(*_S294), attnLo_0((*(&kernelContext_1)->ks_0)[_S263 + 31U]), 0.0));
                        float _S295 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S296 = ln_2;
                        float _S297 = decode2Tree32_0(&_S296);
                        s_0 = _S295 * _S297;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S298 = simd_max(s_0);
                    float _S299 = max(m_0[2U], _S298);
                    if((m_0[2U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[2U] - _S299);
                    }
                    if(valid_2)
                    {
                        _S73 = attentionExp_0(s_0 - _S299);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S300 = l_0[2U] * a_2;
                    thread array<float, int(2)> av_2;
                    av_2[0U] = acc_0[2U][0U] * a_2;
                    av_2[1U] = acc_0[2U][1U] * a_2;
                    j_0 = lo_2;
                    ll_0 = _S300;
                    for(;;)
                    {
                        if(j_0 < hi_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (simd_shuffle((_S73), ushort((int(j_0)))));
                        float _S301 = ll_0 + pj_2;
                        uint w_4 = (*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41];
                        av_2[0U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41]), av_2[0U]);
                        av_2[1U] = fma(pj_2, attnHi_0(w_4), av_2[1U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S301;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S299;
                    acc_0[2U][0U] = av_2[0U];
                    acc_0[2U][1U] = av_2[1U];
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
                        valid_2 = _S53;
                    }
                    if(valid_2)
                    {
                        break;
                    }
                    uint row_5 = (&kernelContext_1)->p_1->rowFirst_0 + _S45;
                    uint head_4 = _S43 * hpk_0 + _S44;
                    uint _S302 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                    uint _S303 = decode2WindowStart_0((&kernelContext_1)->p_1, _S302);
                    uint _S304 = max(b_2, _S303);
                    uint _S305 = min(_S69, min(_S58, _S302));
                    if(_S304 >= _S305)
                    {
                        break;
                    }
                    uint lo_3 = _S304 - b_2;
                    uint hi_3 = _S305 - b_2;
                    bool valid_3;
                    if(_S41 >= lo_3)
                    {
                        valid_3 = _S41 < hi_3;
                    }
                    else
                    {
                        valid_3 = false;
                    }
                    if(valid_3)
                    {
                        uint _S306 = (head_4 * (&kernelContext_1)->p_1->queries_0 + row_5) * 32U;
                        uint _S307 = _S306 + 31U;
                        uint _S308 = _S306 + 30U;
                        uint _S309 = _S306 + 29U;
                        uint _S310 = _S306 + 28U;
                        uint _S311 = _S306 + 27U;
                        uint _S312 = _S306 + 26U;
                        uint _S313 = _S306 + 25U;
                        uint _S314 = _S306 + 24U;
                        uint _S315 = _S306 + 23U;
                        uint _S316 = _S306 + 22U;
                        uint _S317 = _S306 + 21U;
                        uint _S318 = _S306 + 20U;
                        uint _S319 = _S306 + 19U;
                        uint _S320 = _S306 + 18U;
                        uint _S321 = _S306 + 17U;
                        uint _S322 = _S306 + 16U;
                        uint _S323 = _S306 + 15U;
                        uint _S324 = _S306 + 14U;
                        uint _S325 = _S306 + 13U;
                        uint _S326 = _S306 + 12U;
                        uint _S327 = _S306 + 11U;
                        uint _S328 = _S306 + 10U;
                        uint _S329 = _S306 + 9U;
                        uint _S330 = _S306 + 8U;
                        uint _S331 = _S306 + 7U;
                        uint _S332 = _S306 + 6U;
                        uint _S333 = _S306 + 5U;
                        uint _S334 = _S306 + 4U;
                        uint _S335 = _S306 + 3U;
                        uint _S336 = _S306 + 2U;
                        uint _S337 = _S306 + 1U;
                        uint device* _S338 = (&kernelContext_1)->q_0+_S306;
                        uint _S339 = _S41 * 33U;
                        thread array<float, int(32)> ln_3;
                        ln_3[0U] = fma(attnHi_0(*_S338), attnHi_0((*(&kernelContext_1)->ks_0)[_S339]), fma(attnLo_0(*_S338), attnLo_0((*(&kernelContext_1)->ks_0)[_S339]), 0.0));
                        uint device* _S340 = (&kernelContext_1)->q_0+_S337;
                        ln_3[1U] = fma(attnHi_0(*_S340), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 1U]), fma(attnLo_0(*_S340), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 1U]), 0.0));
                        uint device* _S341 = (&kernelContext_1)->q_0+_S336;
                        ln_3[2U] = fma(attnHi_0(*_S341), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 2U]), fma(attnLo_0(*_S341), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 2U]), 0.0));
                        uint device* _S342 = (&kernelContext_1)->q_0+_S335;
                        ln_3[3U] = fma(attnHi_0(*_S342), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 3U]), fma(attnLo_0(*_S342), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 3U]), 0.0));
                        uint device* _S343 = (&kernelContext_1)->q_0+_S334;
                        ln_3[4U] = fma(attnHi_0(*_S343), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 4U]), fma(attnLo_0(*_S343), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 4U]), 0.0));
                        uint device* _S344 = (&kernelContext_1)->q_0+_S333;
                        ln_3[5U] = fma(attnHi_0(*_S344), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 5U]), fma(attnLo_0(*_S344), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 5U]), 0.0));
                        uint device* _S345 = (&kernelContext_1)->q_0+_S332;
                        ln_3[6U] = fma(attnHi_0(*_S345), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 6U]), fma(attnLo_0(*_S345), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 6U]), 0.0));
                        uint device* _S346 = (&kernelContext_1)->q_0+_S331;
                        ln_3[7U] = fma(attnHi_0(*_S346), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 7U]), fma(attnLo_0(*_S346), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 7U]), 0.0));
                        uint device* _S347 = (&kernelContext_1)->q_0+_S330;
                        ln_3[8U] = fma(attnHi_0(*_S347), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 8U]), fma(attnLo_0(*_S347), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 8U]), 0.0));
                        uint device* _S348 = (&kernelContext_1)->q_0+_S329;
                        ln_3[9U] = fma(attnHi_0(*_S348), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 9U]), fma(attnLo_0(*_S348), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 9U]), 0.0));
                        uint device* _S349 = (&kernelContext_1)->q_0+_S328;
                        ln_3[10U] = fma(attnHi_0(*_S349), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 10U]), fma(attnLo_0(*_S349), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 10U]), 0.0));
                        uint device* _S350 = (&kernelContext_1)->q_0+_S327;
                        ln_3[11U] = fma(attnHi_0(*_S350), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 11U]), fma(attnLo_0(*_S350), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 11U]), 0.0));
                        uint device* _S351 = (&kernelContext_1)->q_0+_S326;
                        ln_3[12U] = fma(attnHi_0(*_S351), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 12U]), fma(attnLo_0(*_S351), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 12U]), 0.0));
                        uint device* _S352 = (&kernelContext_1)->q_0+_S325;
                        ln_3[13U] = fma(attnHi_0(*_S352), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 13U]), fma(attnLo_0(*_S352), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 13U]), 0.0));
                        uint device* _S353 = (&kernelContext_1)->q_0+_S324;
                        ln_3[14U] = fma(attnHi_0(*_S353), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 14U]), fma(attnLo_0(*_S353), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 14U]), 0.0));
                        uint device* _S354 = (&kernelContext_1)->q_0+_S323;
                        ln_3[15U] = fma(attnHi_0(*_S354), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 15U]), fma(attnLo_0(*_S354), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 15U]), 0.0));
                        uint device* _S355 = (&kernelContext_1)->q_0+_S322;
                        ln_3[16U] = fma(attnHi_0(*_S355), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 16U]), fma(attnLo_0(*_S355), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 16U]), 0.0));
                        uint device* _S356 = (&kernelContext_1)->q_0+_S321;
                        ln_3[17U] = fma(attnHi_0(*_S356), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 17U]), fma(attnLo_0(*_S356), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 17U]), 0.0));
                        uint device* _S357 = (&kernelContext_1)->q_0+_S320;
                        ln_3[18U] = fma(attnHi_0(*_S357), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 18U]), fma(attnLo_0(*_S357), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 18U]), 0.0));
                        uint device* _S358 = (&kernelContext_1)->q_0+_S319;
                        ln_3[19U] = fma(attnHi_0(*_S358), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 19U]), fma(attnLo_0(*_S358), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 19U]), 0.0));
                        uint device* _S359 = (&kernelContext_1)->q_0+_S318;
                        ln_3[20U] = fma(attnHi_0(*_S359), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 20U]), fma(attnLo_0(*_S359), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 20U]), 0.0));
                        uint device* _S360 = (&kernelContext_1)->q_0+_S317;
                        ln_3[21U] = fma(attnHi_0(*_S360), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 21U]), fma(attnLo_0(*_S360), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 21U]), 0.0));
                        uint device* _S361 = (&kernelContext_1)->q_0+_S316;
                        ln_3[22U] = fma(attnHi_0(*_S361), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 22U]), fma(attnLo_0(*_S361), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 22U]), 0.0));
                        uint device* _S362 = (&kernelContext_1)->q_0+_S315;
                        ln_3[23U] = fma(attnHi_0(*_S362), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 23U]), fma(attnLo_0(*_S362), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 23U]), 0.0));
                        uint device* _S363 = (&kernelContext_1)->q_0+_S314;
                        ln_3[24U] = fma(attnHi_0(*_S363), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 24U]), fma(attnLo_0(*_S363), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 24U]), 0.0));
                        uint device* _S364 = (&kernelContext_1)->q_0+_S313;
                        ln_3[25U] = fma(attnHi_0(*_S364), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 25U]), fma(attnLo_0(*_S364), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 25U]), 0.0));
                        uint device* _S365 = (&kernelContext_1)->q_0+_S312;
                        ln_3[26U] = fma(attnHi_0(*_S365), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 26U]), fma(attnLo_0(*_S365), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 26U]), 0.0));
                        uint device* _S366 = (&kernelContext_1)->q_0+_S311;
                        ln_3[27U] = fma(attnHi_0(*_S366), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 27U]), fma(attnLo_0(*_S366), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 27U]), 0.0));
                        uint device* _S367 = (&kernelContext_1)->q_0+_S310;
                        ln_3[28U] = fma(attnHi_0(*_S367), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 28U]), fma(attnLo_0(*_S367), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 28U]), 0.0));
                        uint device* _S368 = (&kernelContext_1)->q_0+_S309;
                        ln_3[29U] = fma(attnHi_0(*_S368), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 29U]), fma(attnLo_0(*_S368), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 29U]), 0.0));
                        uint device* _S369 = (&kernelContext_1)->q_0+_S308;
                        ln_3[30U] = fma(attnHi_0(*_S369), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 30U]), fma(attnLo_0(*_S369), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 30U]), 0.0));
                        uint device* _S370 = (&kernelContext_1)->q_0+_S307;
                        ln_3[31U] = fma(attnHi_0(*_S370), attnHi_0((*(&kernelContext_1)->ks_0)[_S339 + 31U]), fma(attnLo_0(*_S370), attnLo_0((*(&kernelContext_1)->ks_0)[_S339 + 31U]), 0.0));
                        float _S371 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S372 = ln_3;
                        float _S373 = decode2Tree32_0(&_S372);
                        s_0 = _S371 * _S373;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S374 = simd_max(s_0);
                    float _S375 = max(m_0[3U], _S374);
                    if((m_0[3U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[3U] - _S375);
                    }
                    if(valid_3)
                    {
                        _S73 = attentionExp_0(s_0 - _S375);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S376 = l_0[3U] * a_2;
                    thread array<float, int(2)> av_3;
                    av_3[0U] = acc_0[3U][0U] * a_2;
                    av_3[1U] = acc_0[3U][1U] * a_2;
                    j_0 = lo_3;
                    ll_0 = _S376;
                    for(;;)
                    {
                        if(j_0 < hi_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((_S73), ushort((int(j_0)))));
                        float _S377 = ll_0 + pj_3;
                        uint w_5 = (*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41];
                        av_3[0U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[j_0 * 33U + _S41]), av_3[0U]);
                        av_3[1U] = fma(pj_3, attnHi_0(w_5), av_3[1U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S377;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S375;
                    acc_0[3U][0U] = av_3[0U];
                    acc_0[3U][1U] = av_3[1U];
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = _S69;
    }
    uint _S378 = decode2AccBase_0((&kernelContext_1)->p_1);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(0U >= VPS_0)
                {
                    _S63 = true;
                }
                else
                {
                    _S63 = _S56;
                }
                if(_S63)
                {
                    break;
                }
                uint row_6 = (&kernelContext_1)->p_1->rowFirst_0 + _S51;
                uint head_5 = _S43 * hpk_0 + _S50;
                uint _S379 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 >= _S379)
                {
                    break;
                }
                uint _S380 = decode2Partial_0((&kernelContext_1)->p_1, row_6, head_5, part_1);
                if(_S41 == 0U)
                {
                    uint _S381 = 2U * _S380;
                    *((&kernelContext_1)->partials_0+_S381) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S381 + 1U)) = l_0[0U];
                }
                uint _S382 = _S378 + _S380 * 64U + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S382) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S382 + 1U)) = acc_0[0U][1U];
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
                    _S63 = true;
                }
                else
                {
                    _S63 = _S55;
                }
                if(_S63)
                {
                    break;
                }
                uint row_7 = (&kernelContext_1)->p_1->rowFirst_0 + _S49;
                uint head_6 = _S43 * hpk_0 + _S48;
                uint _S383 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 >= _S383)
                {
                    break;
                }
                uint _S384 = decode2Partial_0((&kernelContext_1)->p_1, row_7, head_6, part_1);
                if(_S41 == 0U)
                {
                    uint _S385 = 2U * _S384;
                    *((&kernelContext_1)->partials_0+_S385) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S385 + 1U)) = l_0[1U];
                }
                uint _S386 = _S378 + _S384 * 64U + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S386) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S386 + 1U)) = acc_0[1U][1U];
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
                    _S63 = true;
                }
                else
                {
                    _S63 = _S54;
                }
                if(_S63)
                {
                    break;
                }
                uint row_8 = (&kernelContext_1)->p_1->rowFirst_0 + _S47;
                uint head_7 = _S43 * hpk_0 + _S46;
                uint _S387 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 >= _S387)
                {
                    break;
                }
                uint _S388 = decode2Partial_0((&kernelContext_1)->p_1, row_8, head_7, part_1);
                if(_S41 == 0U)
                {
                    uint _S389 = 2U * _S388;
                    *((&kernelContext_1)->partials_0+_S389) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S389 + 1U)) = l_0[2U];
                }
                uint _S390 = _S378 + _S388 * 64U + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S390) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S390 + 1U)) = acc_0[2U][1U];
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
                    _S63 = true;
                }
                else
                {
                    _S63 = _S53;
                }
                if(_S63)
                {
                    break;
                }
                uint row_9 = (&kernelContext_1)->p_1->rowFirst_0 + _S45;
                uint head_8 = _S43 * hpk_0 + _S44;
                uint _S391 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 >= _S391)
                {
                    break;
                }
                uint _S392 = decode2Partial_0((&kernelContext_1)->p_1, row_9, head_8, part_1);
                if(_S41 == 0U)
                {
                    uint _S393 = 2U * _S392;
                    *((&kernelContext_1)->partials_0+_S393) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S393 + 1U)) = l_0[3U];
                }
                uint _S394 = _S378 + _S392 * 64U + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S394) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S394 + 1U)) = acc_0[3U][1U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

