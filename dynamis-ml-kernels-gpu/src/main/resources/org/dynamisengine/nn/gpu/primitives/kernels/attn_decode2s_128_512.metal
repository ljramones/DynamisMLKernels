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
    array<uint, int(2080)> threadgroup* ks_0;
    array<uint, int(2080)> threadgroup* vs_0;
};

uint kvWord4_0(uint kvHead_0, uint key_0, uint c4_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S1 = key_0 / kernelContext_0->p_1->pageSize_0;
    uint _S2 = (*(kernelContext_0->table_0+_S1) * kernelContext_0->p_1->kvHeads_0 + kvHead_0) * kernelContext_0->p_1->pageSize_0;
    uint _S3 = key_0 % kernelContext_0->p_1->pageSize_0;
    return (_S2 + _S3) * 16U + c4_0;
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

[[kernel]] void attn_decode2s_128_512(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* table_1 [[buffer(4)]], uint4 device* k_2 [[buffer(1)]], uint4 device* v_1 [[buffer(2)]], uint device* q_1 [[buffer(0)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_1 = p_5;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<uint, int(2080)> ks_1;
    (&kernelContext_1)->ks_0 = &ks_1;
    threadgroup array<uint, int(2080)> vs_1;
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
    thread array<array<float, int(4)>, int(4)> acc_0;
    m_0[0U] = _S59;
    l_0[0U] = 0.0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    acc_0[0U][2U] = 0.0;
    acc_0[0U][3U] = 0.0;
    m_0[1U] = _S59;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    acc_0[1U][2U] = 0.0;
    acc_0[1U][3U] = 0.0;
    m_0[2U] = _S59;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    acc_0[2U][2U] = 0.0;
    acc_0[2U][3U] = 0.0;
    m_0[3U] = _S59;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    acc_0[3U][2U] = 0.0;
    acc_0[3U][3U] = 0.0;
    thread array<uint4, int(1)> pk_0;
    thread array<uint4, int(1)> pv_0;
    if(t_0 < (min(32U, _S58 - start_0) * 16U))
    {
        uint _S60 = t_0 % 16U;
        uint _S61 = kvWord4_0(_S43, start_0 + t_0 / 16U, _S60, &kernelContext_1);
        pk_0[0U] = *((&kernelContext_1)->k_0+_S61);
        uint _S62 = kvWord4_0(_S43, start_0 + t_0 / 16U, _S60, &kernelContext_1);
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
        if(t_0 < (_S65 * 16U))
        {
            uint base_0 = t_0 / 16U * 65U + 4U * (t_0 % 16U);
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
            if(t_0 < (min(32U, _S64 - 32U) * 16U))
            {
                uint _S70 = t_0 % 16U;
                uint _S71 = kvWord4_0(_S43, _S69 + t_0 / 16U, _S70, &kernelContext_1);
                pk_0[0U] = *((&kernelContext_1)->k_0+_S71);
                uint _S72 = kvWord4_0(_S43, _S69 + t_0 / 16U, _S70, &kernelContext_1);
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
                        uint _S78 = (head_1 * (&kernelContext_1)->p_1->queries_0 + row_2) * 64U;
                        uint _S79 = _S78 + 63U;
                        uint _S80 = _S78 + 62U;
                        uint _S81 = _S78 + 61U;
                        uint _S82 = _S78 + 60U;
                        uint _S83 = _S78 + 59U;
                        uint _S84 = _S78 + 58U;
                        uint _S85 = _S78 + 57U;
                        uint _S86 = _S78 + 56U;
                        uint _S87 = _S78 + 55U;
                        uint _S88 = _S78 + 54U;
                        uint _S89 = _S78 + 53U;
                        uint _S90 = _S78 + 52U;
                        uint _S91 = _S78 + 51U;
                        uint _S92 = _S78 + 50U;
                        uint _S93 = _S78 + 49U;
                        uint _S94 = _S78 + 48U;
                        uint _S95 = _S78 + 47U;
                        uint _S96 = _S78 + 46U;
                        uint _S97 = _S78 + 45U;
                        uint _S98 = _S78 + 44U;
                        uint _S99 = _S78 + 43U;
                        uint _S100 = _S78 + 42U;
                        uint _S101 = _S78 + 41U;
                        uint _S102 = _S78 + 40U;
                        uint _S103 = _S78 + 39U;
                        uint _S104 = _S78 + 38U;
                        uint _S105 = _S78 + 37U;
                        uint _S106 = _S78 + 36U;
                        uint _S107 = _S78 + 35U;
                        uint _S108 = _S78 + 34U;
                        uint _S109 = _S78 + 33U;
                        uint _S110 = _S78 + 32U;
                        uint _S111 = _S78 + 31U;
                        uint _S112 = _S78 + 30U;
                        uint _S113 = _S78 + 29U;
                        uint _S114 = _S78 + 28U;
                        uint _S115 = _S78 + 27U;
                        uint _S116 = _S78 + 26U;
                        uint _S117 = _S78 + 25U;
                        uint _S118 = _S78 + 24U;
                        uint _S119 = _S78 + 23U;
                        uint _S120 = _S78 + 22U;
                        uint _S121 = _S78 + 21U;
                        uint _S122 = _S78 + 20U;
                        uint _S123 = _S78 + 19U;
                        uint _S124 = _S78 + 18U;
                        uint _S125 = _S78 + 17U;
                        uint _S126 = _S78 + 16U;
                        uint _S127 = _S78 + 15U;
                        uint _S128 = _S78 + 14U;
                        uint _S129 = _S78 + 13U;
                        uint _S130 = _S78 + 12U;
                        uint _S131 = _S78 + 11U;
                        uint _S132 = _S78 + 10U;
                        uint _S133 = _S78 + 9U;
                        uint _S134 = _S78 + 8U;
                        uint _S135 = _S78 + 7U;
                        uint _S136 = _S78 + 6U;
                        uint _S137 = _S78 + 5U;
                        uint _S138 = _S78 + 4U;
                        uint _S139 = _S78 + 3U;
                        uint _S140 = _S78 + 2U;
                        uint device* _S141 = (&kernelContext_1)->q_0+_S78;
                        uint _S142 = _S41 * 65U;
                        uint device* _S143 = (&kernelContext_1)->q_0+(_S78 + 1U);
                        thread array<float, int(32)> ln_0;
                        ln_0[0U] = fma(attnHi_0(*_S143), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 1U]), fma(attnLo_0(*_S143), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 1U]), fma(attnHi_0(*_S141), attnHi_0((*(&kernelContext_1)->ks_0)[_S142]), fma(attnLo_0(*_S141), attnLo_0((*(&kernelContext_1)->ks_0)[_S142]), 0.0))));
                        uint device* _S144 = (&kernelContext_1)->q_0+_S140;
                        uint device* _S145 = (&kernelContext_1)->q_0+_S139;
                        ln_0[1U] = fma(attnHi_0(*_S145), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 3U]), fma(attnLo_0(*_S145), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 3U]), fma(attnHi_0(*_S144), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 2U]), fma(attnLo_0(*_S144), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 2U]), 0.0))));
                        uint device* _S146 = (&kernelContext_1)->q_0+_S138;
                        uint device* _S147 = (&kernelContext_1)->q_0+_S137;
                        ln_0[2U] = fma(attnHi_0(*_S147), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 5U]), fma(attnLo_0(*_S147), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 5U]), fma(attnHi_0(*_S146), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 4U]), fma(attnLo_0(*_S146), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 4U]), 0.0))));
                        uint device* _S148 = (&kernelContext_1)->q_0+_S136;
                        uint device* _S149 = (&kernelContext_1)->q_0+_S135;
                        ln_0[3U] = fma(attnHi_0(*_S149), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 7U]), fma(attnLo_0(*_S149), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 7U]), fma(attnHi_0(*_S148), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 6U]), fma(attnLo_0(*_S148), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 6U]), 0.0))));
                        uint device* _S150 = (&kernelContext_1)->q_0+_S134;
                        uint device* _S151 = (&kernelContext_1)->q_0+_S133;
                        ln_0[4U] = fma(attnHi_0(*_S151), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 9U]), fma(attnLo_0(*_S151), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 9U]), fma(attnHi_0(*_S150), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 8U]), fma(attnLo_0(*_S150), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 8U]), 0.0))));
                        uint device* _S152 = (&kernelContext_1)->q_0+_S132;
                        uint device* _S153 = (&kernelContext_1)->q_0+_S131;
                        ln_0[5U] = fma(attnHi_0(*_S153), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 11U]), fma(attnLo_0(*_S153), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 11U]), fma(attnHi_0(*_S152), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 10U]), fma(attnLo_0(*_S152), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 10U]), 0.0))));
                        uint device* _S154 = (&kernelContext_1)->q_0+_S130;
                        uint device* _S155 = (&kernelContext_1)->q_0+_S129;
                        ln_0[6U] = fma(attnHi_0(*_S155), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 13U]), fma(attnLo_0(*_S155), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 13U]), fma(attnHi_0(*_S154), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 12U]), fma(attnLo_0(*_S154), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 12U]), 0.0))));
                        uint device* _S156 = (&kernelContext_1)->q_0+_S128;
                        uint device* _S157 = (&kernelContext_1)->q_0+_S127;
                        ln_0[7U] = fma(attnHi_0(*_S157), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 15U]), fma(attnLo_0(*_S157), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 15U]), fma(attnHi_0(*_S156), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 14U]), fma(attnLo_0(*_S156), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 14U]), 0.0))));
                        uint device* _S158 = (&kernelContext_1)->q_0+_S126;
                        uint device* _S159 = (&kernelContext_1)->q_0+_S125;
                        ln_0[8U] = fma(attnHi_0(*_S159), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 17U]), fma(attnLo_0(*_S159), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 17U]), fma(attnHi_0(*_S158), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 16U]), fma(attnLo_0(*_S158), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 16U]), 0.0))));
                        uint device* _S160 = (&kernelContext_1)->q_0+_S124;
                        uint device* _S161 = (&kernelContext_1)->q_0+_S123;
                        ln_0[9U] = fma(attnHi_0(*_S161), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 19U]), fma(attnLo_0(*_S161), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 19U]), fma(attnHi_0(*_S160), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 18U]), fma(attnLo_0(*_S160), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 18U]), 0.0))));
                        uint device* _S162 = (&kernelContext_1)->q_0+_S122;
                        uint device* _S163 = (&kernelContext_1)->q_0+_S121;
                        ln_0[10U] = fma(attnHi_0(*_S163), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 21U]), fma(attnLo_0(*_S163), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 21U]), fma(attnHi_0(*_S162), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 20U]), fma(attnLo_0(*_S162), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 20U]), 0.0))));
                        uint device* _S164 = (&kernelContext_1)->q_0+_S120;
                        uint device* _S165 = (&kernelContext_1)->q_0+_S119;
                        ln_0[11U] = fma(attnHi_0(*_S165), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 23U]), fma(attnLo_0(*_S165), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 23U]), fma(attnHi_0(*_S164), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 22U]), fma(attnLo_0(*_S164), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 22U]), 0.0))));
                        uint device* _S166 = (&kernelContext_1)->q_0+_S118;
                        uint device* _S167 = (&kernelContext_1)->q_0+_S117;
                        ln_0[12U] = fma(attnHi_0(*_S167), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 25U]), fma(attnLo_0(*_S167), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 25U]), fma(attnHi_0(*_S166), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 24U]), fma(attnLo_0(*_S166), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 24U]), 0.0))));
                        uint device* _S168 = (&kernelContext_1)->q_0+_S116;
                        uint device* _S169 = (&kernelContext_1)->q_0+_S115;
                        ln_0[13U] = fma(attnHi_0(*_S169), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 27U]), fma(attnLo_0(*_S169), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 27U]), fma(attnHi_0(*_S168), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 26U]), fma(attnLo_0(*_S168), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 26U]), 0.0))));
                        uint device* _S170 = (&kernelContext_1)->q_0+_S114;
                        uint device* _S171 = (&kernelContext_1)->q_0+_S113;
                        ln_0[14U] = fma(attnHi_0(*_S171), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 29U]), fma(attnLo_0(*_S171), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 29U]), fma(attnHi_0(*_S170), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 28U]), fma(attnLo_0(*_S170), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 28U]), 0.0))));
                        uint device* _S172 = (&kernelContext_1)->q_0+_S112;
                        uint device* _S173 = (&kernelContext_1)->q_0+_S111;
                        ln_0[15U] = fma(attnHi_0(*_S173), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 31U]), fma(attnLo_0(*_S173), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 31U]), fma(attnHi_0(*_S172), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 30U]), fma(attnLo_0(*_S172), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 30U]), 0.0))));
                        uint device* _S174 = (&kernelContext_1)->q_0+_S110;
                        uint device* _S175 = (&kernelContext_1)->q_0+_S109;
                        ln_0[16U] = fma(attnHi_0(*_S175), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 33U]), fma(attnLo_0(*_S175), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 33U]), fma(attnHi_0(*_S174), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 32U]), fma(attnLo_0(*_S174), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 32U]), 0.0))));
                        uint device* _S176 = (&kernelContext_1)->q_0+_S108;
                        uint device* _S177 = (&kernelContext_1)->q_0+_S107;
                        ln_0[17U] = fma(attnHi_0(*_S177), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 35U]), fma(attnLo_0(*_S177), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 35U]), fma(attnHi_0(*_S176), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 34U]), fma(attnLo_0(*_S176), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 34U]), 0.0))));
                        uint device* _S178 = (&kernelContext_1)->q_0+_S106;
                        uint device* _S179 = (&kernelContext_1)->q_0+_S105;
                        ln_0[18U] = fma(attnHi_0(*_S179), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 37U]), fma(attnLo_0(*_S179), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 37U]), fma(attnHi_0(*_S178), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 36U]), fma(attnLo_0(*_S178), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 36U]), 0.0))));
                        uint device* _S180 = (&kernelContext_1)->q_0+_S104;
                        uint device* _S181 = (&kernelContext_1)->q_0+_S103;
                        ln_0[19U] = fma(attnHi_0(*_S181), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 39U]), fma(attnLo_0(*_S181), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 39U]), fma(attnHi_0(*_S180), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 38U]), fma(attnLo_0(*_S180), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 38U]), 0.0))));
                        uint device* _S182 = (&kernelContext_1)->q_0+_S102;
                        uint device* _S183 = (&kernelContext_1)->q_0+_S101;
                        ln_0[20U] = fma(attnHi_0(*_S183), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 41U]), fma(attnLo_0(*_S183), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 41U]), fma(attnHi_0(*_S182), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 40U]), fma(attnLo_0(*_S182), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 40U]), 0.0))));
                        uint device* _S184 = (&kernelContext_1)->q_0+_S100;
                        uint device* _S185 = (&kernelContext_1)->q_0+_S99;
                        ln_0[21U] = fma(attnHi_0(*_S185), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 43U]), fma(attnLo_0(*_S185), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 43U]), fma(attnHi_0(*_S184), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 42U]), fma(attnLo_0(*_S184), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 42U]), 0.0))));
                        uint device* _S186 = (&kernelContext_1)->q_0+_S98;
                        uint device* _S187 = (&kernelContext_1)->q_0+_S97;
                        ln_0[22U] = fma(attnHi_0(*_S187), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 45U]), fma(attnLo_0(*_S187), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 45U]), fma(attnHi_0(*_S186), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 44U]), fma(attnLo_0(*_S186), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 44U]), 0.0))));
                        uint device* _S188 = (&kernelContext_1)->q_0+_S96;
                        uint device* _S189 = (&kernelContext_1)->q_0+_S95;
                        ln_0[23U] = fma(attnHi_0(*_S189), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 47U]), fma(attnLo_0(*_S189), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 47U]), fma(attnHi_0(*_S188), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 46U]), fma(attnLo_0(*_S188), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 46U]), 0.0))));
                        uint device* _S190 = (&kernelContext_1)->q_0+_S94;
                        uint device* _S191 = (&kernelContext_1)->q_0+_S93;
                        ln_0[24U] = fma(attnHi_0(*_S191), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 49U]), fma(attnLo_0(*_S191), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 49U]), fma(attnHi_0(*_S190), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 48U]), fma(attnLo_0(*_S190), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 48U]), 0.0))));
                        uint device* _S192 = (&kernelContext_1)->q_0+_S92;
                        uint device* _S193 = (&kernelContext_1)->q_0+_S91;
                        ln_0[25U] = fma(attnHi_0(*_S193), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 51U]), fma(attnLo_0(*_S193), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 51U]), fma(attnHi_0(*_S192), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 50U]), fma(attnLo_0(*_S192), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 50U]), 0.0))));
                        uint device* _S194 = (&kernelContext_1)->q_0+_S90;
                        uint device* _S195 = (&kernelContext_1)->q_0+_S89;
                        ln_0[26U] = fma(attnHi_0(*_S195), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 53U]), fma(attnLo_0(*_S195), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 53U]), fma(attnHi_0(*_S194), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 52U]), fma(attnLo_0(*_S194), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 52U]), 0.0))));
                        uint device* _S196 = (&kernelContext_1)->q_0+_S88;
                        uint device* _S197 = (&kernelContext_1)->q_0+_S87;
                        ln_0[27U] = fma(attnHi_0(*_S197), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 55U]), fma(attnLo_0(*_S197), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 55U]), fma(attnHi_0(*_S196), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 54U]), fma(attnLo_0(*_S196), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 54U]), 0.0))));
                        uint device* _S198 = (&kernelContext_1)->q_0+_S86;
                        uint device* _S199 = (&kernelContext_1)->q_0+_S85;
                        ln_0[28U] = fma(attnHi_0(*_S199), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 57U]), fma(attnLo_0(*_S199), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 57U]), fma(attnHi_0(*_S198), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 56U]), fma(attnLo_0(*_S198), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 56U]), 0.0))));
                        uint device* _S200 = (&kernelContext_1)->q_0+_S84;
                        uint device* _S201 = (&kernelContext_1)->q_0+_S83;
                        ln_0[29U] = fma(attnHi_0(*_S201), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 59U]), fma(attnLo_0(*_S201), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 59U]), fma(attnHi_0(*_S200), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 58U]), fma(attnLo_0(*_S200), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 58U]), 0.0))));
                        uint device* _S202 = (&kernelContext_1)->q_0+_S82;
                        uint device* _S203 = (&kernelContext_1)->q_0+_S81;
                        ln_0[30U] = fma(attnHi_0(*_S203), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 61U]), fma(attnLo_0(*_S203), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 61U]), fma(attnHi_0(*_S202), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 60U]), fma(attnLo_0(*_S202), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 60U]), 0.0))));
                        uint device* _S204 = (&kernelContext_1)->q_0+_S80;
                        uint device* _S205 = (&kernelContext_1)->q_0+_S79;
                        ln_0[31U] = fma(attnHi_0(*_S205), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 63U]), fma(attnLo_0(*_S205), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 63U]), fma(attnHi_0(*_S204), attnHi_0((*(&kernelContext_1)->ks_0)[_S142 + 62U]), fma(attnLo_0(*_S204), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 62U]), 0.0))));
                        float _S206 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S207 = ln_0;
                        float _S208 = decode2Tree32_0(&_S207);
                        s_0 = _S206 * _S208;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S209 = simd_max(s_0);
                    float _S210 = max(m_0[0U], _S209);
                    if((m_0[0U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[0U] - _S210);
                    }
                    if(valid_0)
                    {
                        _S73 = attentionExp_0(s_0 - _S210);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S211 = l_0[0U] * a_2;
                    thread array<float, int(4)> av_0;
                    av_0[0U] = acc_0[0U][0U] * a_2;
                    av_0[1U] = acc_0[0U][1U] * a_2;
                    av_0[2U] = acc_0[0U][2U] * a_2;
                    av_0[3U] = acc_0[0U][3U] * a_2;
                    j_0 = lo_0;
                    ll_0 = _S211;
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
                        float _S212 = ll_0 + pj_0;
                        uint _S213 = j_0 * 65U + _S41;
                        uint w_2 = (*(&kernelContext_1)->vs_0)[_S213];
                        av_0[0U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S213]), av_0[0U]);
                        av_0[1U] = fma(pj_0, attnHi_0(w_2), av_0[1U]);
                        uint w_3 = (*(&kernelContext_1)->vs_0)[_S213 + 32U];
                        av_0[2U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S213 + 32U]), av_0[2U]);
                        av_0[3U] = fma(pj_0, attnHi_0(w_3), av_0[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S212;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S210;
                    acc_0[0U][0U] = av_0[0U];
                    acc_0[0U][1U] = av_0[1U];
                    acc_0[0U][2U] = av_0[2U];
                    acc_0[0U][3U] = av_0[3U];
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
                    uint _S214 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                    uint _S215 = decode2WindowStart_0((&kernelContext_1)->p_1, _S214);
                    uint _S216 = max(b_2, _S215);
                    uint _S217 = min(_S69, min(_S58, _S214));
                    if(_S216 >= _S217)
                    {
                        break;
                    }
                    uint lo_1 = _S216 - b_2;
                    uint hi_1 = _S217 - b_2;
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
                        uint _S218 = (head_2 * (&kernelContext_1)->p_1->queries_0 + row_3) * 64U;
                        uint _S219 = _S218 + 63U;
                        uint _S220 = _S218 + 62U;
                        uint _S221 = _S218 + 61U;
                        uint _S222 = _S218 + 60U;
                        uint _S223 = _S218 + 59U;
                        uint _S224 = _S218 + 58U;
                        uint _S225 = _S218 + 57U;
                        uint _S226 = _S218 + 56U;
                        uint _S227 = _S218 + 55U;
                        uint _S228 = _S218 + 54U;
                        uint _S229 = _S218 + 53U;
                        uint _S230 = _S218 + 52U;
                        uint _S231 = _S218 + 51U;
                        uint _S232 = _S218 + 50U;
                        uint _S233 = _S218 + 49U;
                        uint _S234 = _S218 + 48U;
                        uint _S235 = _S218 + 47U;
                        uint _S236 = _S218 + 46U;
                        uint _S237 = _S218 + 45U;
                        uint _S238 = _S218 + 44U;
                        uint _S239 = _S218 + 43U;
                        uint _S240 = _S218 + 42U;
                        uint _S241 = _S218 + 41U;
                        uint _S242 = _S218 + 40U;
                        uint _S243 = _S218 + 39U;
                        uint _S244 = _S218 + 38U;
                        uint _S245 = _S218 + 37U;
                        uint _S246 = _S218 + 36U;
                        uint _S247 = _S218 + 35U;
                        uint _S248 = _S218 + 34U;
                        uint _S249 = _S218 + 33U;
                        uint _S250 = _S218 + 32U;
                        uint _S251 = _S218 + 31U;
                        uint _S252 = _S218 + 30U;
                        uint _S253 = _S218 + 29U;
                        uint _S254 = _S218 + 28U;
                        uint _S255 = _S218 + 27U;
                        uint _S256 = _S218 + 26U;
                        uint _S257 = _S218 + 25U;
                        uint _S258 = _S218 + 24U;
                        uint _S259 = _S218 + 23U;
                        uint _S260 = _S218 + 22U;
                        uint _S261 = _S218 + 21U;
                        uint _S262 = _S218 + 20U;
                        uint _S263 = _S218 + 19U;
                        uint _S264 = _S218 + 18U;
                        uint _S265 = _S218 + 17U;
                        uint _S266 = _S218 + 16U;
                        uint _S267 = _S218 + 15U;
                        uint _S268 = _S218 + 14U;
                        uint _S269 = _S218 + 13U;
                        uint _S270 = _S218 + 12U;
                        uint _S271 = _S218 + 11U;
                        uint _S272 = _S218 + 10U;
                        uint _S273 = _S218 + 9U;
                        uint _S274 = _S218 + 8U;
                        uint _S275 = _S218 + 7U;
                        uint _S276 = _S218 + 6U;
                        uint _S277 = _S218 + 5U;
                        uint _S278 = _S218 + 4U;
                        uint _S279 = _S218 + 3U;
                        uint _S280 = _S218 + 2U;
                        uint device* _S281 = (&kernelContext_1)->q_0+_S218;
                        uint _S282 = _S41 * 65U;
                        uint device* _S283 = (&kernelContext_1)->q_0+(_S218 + 1U);
                        thread array<float, int(32)> ln_1;
                        ln_1[0U] = fma(attnHi_0(*_S283), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 1U]), fma(attnLo_0(*_S283), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 1U]), fma(attnHi_0(*_S281), attnHi_0((*(&kernelContext_1)->ks_0)[_S282]), fma(attnLo_0(*_S281), attnLo_0((*(&kernelContext_1)->ks_0)[_S282]), 0.0))));
                        uint device* _S284 = (&kernelContext_1)->q_0+_S280;
                        uint device* _S285 = (&kernelContext_1)->q_0+_S279;
                        ln_1[1U] = fma(attnHi_0(*_S285), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 3U]), fma(attnLo_0(*_S285), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 3U]), fma(attnHi_0(*_S284), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 2U]), fma(attnLo_0(*_S284), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 2U]), 0.0))));
                        uint device* _S286 = (&kernelContext_1)->q_0+_S278;
                        uint device* _S287 = (&kernelContext_1)->q_0+_S277;
                        ln_1[2U] = fma(attnHi_0(*_S287), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 5U]), fma(attnLo_0(*_S287), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 5U]), fma(attnHi_0(*_S286), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 4U]), fma(attnLo_0(*_S286), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 4U]), 0.0))));
                        uint device* _S288 = (&kernelContext_1)->q_0+_S276;
                        uint device* _S289 = (&kernelContext_1)->q_0+_S275;
                        ln_1[3U] = fma(attnHi_0(*_S289), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 7U]), fma(attnLo_0(*_S289), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 7U]), fma(attnHi_0(*_S288), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 6U]), fma(attnLo_0(*_S288), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 6U]), 0.0))));
                        uint device* _S290 = (&kernelContext_1)->q_0+_S274;
                        uint device* _S291 = (&kernelContext_1)->q_0+_S273;
                        ln_1[4U] = fma(attnHi_0(*_S291), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 9U]), fma(attnLo_0(*_S291), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 9U]), fma(attnHi_0(*_S290), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 8U]), fma(attnLo_0(*_S290), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 8U]), 0.0))));
                        uint device* _S292 = (&kernelContext_1)->q_0+_S272;
                        uint device* _S293 = (&kernelContext_1)->q_0+_S271;
                        ln_1[5U] = fma(attnHi_0(*_S293), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 11U]), fma(attnLo_0(*_S293), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 11U]), fma(attnHi_0(*_S292), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 10U]), fma(attnLo_0(*_S292), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 10U]), 0.0))));
                        uint device* _S294 = (&kernelContext_1)->q_0+_S270;
                        uint device* _S295 = (&kernelContext_1)->q_0+_S269;
                        ln_1[6U] = fma(attnHi_0(*_S295), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 13U]), fma(attnLo_0(*_S295), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 13U]), fma(attnHi_0(*_S294), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 12U]), fma(attnLo_0(*_S294), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 12U]), 0.0))));
                        uint device* _S296 = (&kernelContext_1)->q_0+_S268;
                        uint device* _S297 = (&kernelContext_1)->q_0+_S267;
                        ln_1[7U] = fma(attnHi_0(*_S297), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 15U]), fma(attnLo_0(*_S297), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 15U]), fma(attnHi_0(*_S296), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 14U]), fma(attnLo_0(*_S296), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 14U]), 0.0))));
                        uint device* _S298 = (&kernelContext_1)->q_0+_S266;
                        uint device* _S299 = (&kernelContext_1)->q_0+_S265;
                        ln_1[8U] = fma(attnHi_0(*_S299), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 17U]), fma(attnLo_0(*_S299), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 17U]), fma(attnHi_0(*_S298), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 16U]), fma(attnLo_0(*_S298), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 16U]), 0.0))));
                        uint device* _S300 = (&kernelContext_1)->q_0+_S264;
                        uint device* _S301 = (&kernelContext_1)->q_0+_S263;
                        ln_1[9U] = fma(attnHi_0(*_S301), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 19U]), fma(attnLo_0(*_S301), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 19U]), fma(attnHi_0(*_S300), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 18U]), fma(attnLo_0(*_S300), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 18U]), 0.0))));
                        uint device* _S302 = (&kernelContext_1)->q_0+_S262;
                        uint device* _S303 = (&kernelContext_1)->q_0+_S261;
                        ln_1[10U] = fma(attnHi_0(*_S303), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 21U]), fma(attnLo_0(*_S303), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 21U]), fma(attnHi_0(*_S302), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 20U]), fma(attnLo_0(*_S302), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 20U]), 0.0))));
                        uint device* _S304 = (&kernelContext_1)->q_0+_S260;
                        uint device* _S305 = (&kernelContext_1)->q_0+_S259;
                        ln_1[11U] = fma(attnHi_0(*_S305), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 23U]), fma(attnLo_0(*_S305), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 23U]), fma(attnHi_0(*_S304), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 22U]), fma(attnLo_0(*_S304), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 22U]), 0.0))));
                        uint device* _S306 = (&kernelContext_1)->q_0+_S258;
                        uint device* _S307 = (&kernelContext_1)->q_0+_S257;
                        ln_1[12U] = fma(attnHi_0(*_S307), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 25U]), fma(attnLo_0(*_S307), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 25U]), fma(attnHi_0(*_S306), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 24U]), fma(attnLo_0(*_S306), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 24U]), 0.0))));
                        uint device* _S308 = (&kernelContext_1)->q_0+_S256;
                        uint device* _S309 = (&kernelContext_1)->q_0+_S255;
                        ln_1[13U] = fma(attnHi_0(*_S309), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 27U]), fma(attnLo_0(*_S309), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 27U]), fma(attnHi_0(*_S308), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 26U]), fma(attnLo_0(*_S308), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 26U]), 0.0))));
                        uint device* _S310 = (&kernelContext_1)->q_0+_S254;
                        uint device* _S311 = (&kernelContext_1)->q_0+_S253;
                        ln_1[14U] = fma(attnHi_0(*_S311), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 29U]), fma(attnLo_0(*_S311), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 29U]), fma(attnHi_0(*_S310), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 28U]), fma(attnLo_0(*_S310), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 28U]), 0.0))));
                        uint device* _S312 = (&kernelContext_1)->q_0+_S252;
                        uint device* _S313 = (&kernelContext_1)->q_0+_S251;
                        ln_1[15U] = fma(attnHi_0(*_S313), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 31U]), fma(attnLo_0(*_S313), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 31U]), fma(attnHi_0(*_S312), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 30U]), fma(attnLo_0(*_S312), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 30U]), 0.0))));
                        uint device* _S314 = (&kernelContext_1)->q_0+_S250;
                        uint device* _S315 = (&kernelContext_1)->q_0+_S249;
                        ln_1[16U] = fma(attnHi_0(*_S315), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 33U]), fma(attnLo_0(*_S315), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 33U]), fma(attnHi_0(*_S314), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 32U]), fma(attnLo_0(*_S314), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 32U]), 0.0))));
                        uint device* _S316 = (&kernelContext_1)->q_0+_S248;
                        uint device* _S317 = (&kernelContext_1)->q_0+_S247;
                        ln_1[17U] = fma(attnHi_0(*_S317), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 35U]), fma(attnLo_0(*_S317), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 35U]), fma(attnHi_0(*_S316), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 34U]), fma(attnLo_0(*_S316), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 34U]), 0.0))));
                        uint device* _S318 = (&kernelContext_1)->q_0+_S246;
                        uint device* _S319 = (&kernelContext_1)->q_0+_S245;
                        ln_1[18U] = fma(attnHi_0(*_S319), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 37U]), fma(attnLo_0(*_S319), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 37U]), fma(attnHi_0(*_S318), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 36U]), fma(attnLo_0(*_S318), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 36U]), 0.0))));
                        uint device* _S320 = (&kernelContext_1)->q_0+_S244;
                        uint device* _S321 = (&kernelContext_1)->q_0+_S243;
                        ln_1[19U] = fma(attnHi_0(*_S321), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 39U]), fma(attnLo_0(*_S321), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 39U]), fma(attnHi_0(*_S320), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 38U]), fma(attnLo_0(*_S320), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 38U]), 0.0))));
                        uint device* _S322 = (&kernelContext_1)->q_0+_S242;
                        uint device* _S323 = (&kernelContext_1)->q_0+_S241;
                        ln_1[20U] = fma(attnHi_0(*_S323), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 41U]), fma(attnLo_0(*_S323), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 41U]), fma(attnHi_0(*_S322), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 40U]), fma(attnLo_0(*_S322), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 40U]), 0.0))));
                        uint device* _S324 = (&kernelContext_1)->q_0+_S240;
                        uint device* _S325 = (&kernelContext_1)->q_0+_S239;
                        ln_1[21U] = fma(attnHi_0(*_S325), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 43U]), fma(attnLo_0(*_S325), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 43U]), fma(attnHi_0(*_S324), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 42U]), fma(attnLo_0(*_S324), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 42U]), 0.0))));
                        uint device* _S326 = (&kernelContext_1)->q_0+_S238;
                        uint device* _S327 = (&kernelContext_1)->q_0+_S237;
                        ln_1[22U] = fma(attnHi_0(*_S327), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 45U]), fma(attnLo_0(*_S327), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 45U]), fma(attnHi_0(*_S326), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 44U]), fma(attnLo_0(*_S326), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 44U]), 0.0))));
                        uint device* _S328 = (&kernelContext_1)->q_0+_S236;
                        uint device* _S329 = (&kernelContext_1)->q_0+_S235;
                        ln_1[23U] = fma(attnHi_0(*_S329), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 47U]), fma(attnLo_0(*_S329), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 47U]), fma(attnHi_0(*_S328), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 46U]), fma(attnLo_0(*_S328), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 46U]), 0.0))));
                        uint device* _S330 = (&kernelContext_1)->q_0+_S234;
                        uint device* _S331 = (&kernelContext_1)->q_0+_S233;
                        ln_1[24U] = fma(attnHi_0(*_S331), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 49U]), fma(attnLo_0(*_S331), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 49U]), fma(attnHi_0(*_S330), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 48U]), fma(attnLo_0(*_S330), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 48U]), 0.0))));
                        uint device* _S332 = (&kernelContext_1)->q_0+_S232;
                        uint device* _S333 = (&kernelContext_1)->q_0+_S231;
                        ln_1[25U] = fma(attnHi_0(*_S333), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 51U]), fma(attnLo_0(*_S333), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 51U]), fma(attnHi_0(*_S332), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 50U]), fma(attnLo_0(*_S332), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 50U]), 0.0))));
                        uint device* _S334 = (&kernelContext_1)->q_0+_S230;
                        uint device* _S335 = (&kernelContext_1)->q_0+_S229;
                        ln_1[26U] = fma(attnHi_0(*_S335), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 53U]), fma(attnLo_0(*_S335), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 53U]), fma(attnHi_0(*_S334), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 52U]), fma(attnLo_0(*_S334), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 52U]), 0.0))));
                        uint device* _S336 = (&kernelContext_1)->q_0+_S228;
                        uint device* _S337 = (&kernelContext_1)->q_0+_S227;
                        ln_1[27U] = fma(attnHi_0(*_S337), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 55U]), fma(attnLo_0(*_S337), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 55U]), fma(attnHi_0(*_S336), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 54U]), fma(attnLo_0(*_S336), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 54U]), 0.0))));
                        uint device* _S338 = (&kernelContext_1)->q_0+_S226;
                        uint device* _S339 = (&kernelContext_1)->q_0+_S225;
                        ln_1[28U] = fma(attnHi_0(*_S339), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 57U]), fma(attnLo_0(*_S339), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 57U]), fma(attnHi_0(*_S338), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 56U]), fma(attnLo_0(*_S338), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 56U]), 0.0))));
                        uint device* _S340 = (&kernelContext_1)->q_0+_S224;
                        uint device* _S341 = (&kernelContext_1)->q_0+_S223;
                        ln_1[29U] = fma(attnHi_0(*_S341), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 59U]), fma(attnLo_0(*_S341), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 59U]), fma(attnHi_0(*_S340), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 58U]), fma(attnLo_0(*_S340), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 58U]), 0.0))));
                        uint device* _S342 = (&kernelContext_1)->q_0+_S222;
                        uint device* _S343 = (&kernelContext_1)->q_0+_S221;
                        ln_1[30U] = fma(attnHi_0(*_S343), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 61U]), fma(attnLo_0(*_S343), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 61U]), fma(attnHi_0(*_S342), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 60U]), fma(attnLo_0(*_S342), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 60U]), 0.0))));
                        uint device* _S344 = (&kernelContext_1)->q_0+_S220;
                        uint device* _S345 = (&kernelContext_1)->q_0+_S219;
                        ln_1[31U] = fma(attnHi_0(*_S345), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 63U]), fma(attnLo_0(*_S345), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 63U]), fma(attnHi_0(*_S344), attnHi_0((*(&kernelContext_1)->ks_0)[_S282 + 62U]), fma(attnLo_0(*_S344), attnLo_0((*(&kernelContext_1)->ks_0)[_S282 + 62U]), 0.0))));
                        float _S346 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S347 = ln_1;
                        float _S348 = decode2Tree32_0(&_S347);
                        s_0 = _S346 * _S348;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S349 = simd_max(s_0);
                    float _S350 = max(m_0[1U], _S349);
                    if((m_0[1U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[1U] - _S350);
                    }
                    if(valid_1)
                    {
                        _S73 = attentionExp_0(s_0 - _S350);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S351 = l_0[1U] * a_2;
                    thread array<float, int(4)> av_1;
                    av_1[0U] = acc_0[1U][0U] * a_2;
                    av_1[1U] = acc_0[1U][1U] * a_2;
                    av_1[2U] = acc_0[1U][2U] * a_2;
                    av_1[3U] = acc_0[1U][3U] * a_2;
                    j_0 = lo_1;
                    ll_0 = _S351;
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
                        float _S352 = ll_0 + pj_1;
                        uint _S353 = j_0 * 65U + _S41;
                        uint w_4 = (*(&kernelContext_1)->vs_0)[_S353];
                        av_1[0U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S353]), av_1[0U]);
                        av_1[1U] = fma(pj_1, attnHi_0(w_4), av_1[1U]);
                        uint w_5 = (*(&kernelContext_1)->vs_0)[_S353 + 32U];
                        av_1[2U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S353 + 32U]), av_1[2U]);
                        av_1[3U] = fma(pj_1, attnHi_0(w_5), av_1[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S352;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S350;
                    acc_0[1U][0U] = av_1[0U];
                    acc_0[1U][1U] = av_1[1U];
                    acc_0[1U][2U] = av_1[2U];
                    acc_0[1U][3U] = av_1[3U];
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
                    uint _S354 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                    uint _S355 = decode2WindowStart_0((&kernelContext_1)->p_1, _S354);
                    uint _S356 = max(b_2, _S355);
                    uint _S357 = min(_S69, min(_S58, _S354));
                    if(_S356 >= _S357)
                    {
                        break;
                    }
                    uint lo_2 = _S356 - b_2;
                    uint hi_2 = _S357 - b_2;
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
                        uint _S358 = (head_3 * (&kernelContext_1)->p_1->queries_0 + row_4) * 64U;
                        uint _S359 = _S358 + 63U;
                        uint _S360 = _S358 + 62U;
                        uint _S361 = _S358 + 61U;
                        uint _S362 = _S358 + 60U;
                        uint _S363 = _S358 + 59U;
                        uint _S364 = _S358 + 58U;
                        uint _S365 = _S358 + 57U;
                        uint _S366 = _S358 + 56U;
                        uint _S367 = _S358 + 55U;
                        uint _S368 = _S358 + 54U;
                        uint _S369 = _S358 + 53U;
                        uint _S370 = _S358 + 52U;
                        uint _S371 = _S358 + 51U;
                        uint _S372 = _S358 + 50U;
                        uint _S373 = _S358 + 49U;
                        uint _S374 = _S358 + 48U;
                        uint _S375 = _S358 + 47U;
                        uint _S376 = _S358 + 46U;
                        uint _S377 = _S358 + 45U;
                        uint _S378 = _S358 + 44U;
                        uint _S379 = _S358 + 43U;
                        uint _S380 = _S358 + 42U;
                        uint _S381 = _S358 + 41U;
                        uint _S382 = _S358 + 40U;
                        uint _S383 = _S358 + 39U;
                        uint _S384 = _S358 + 38U;
                        uint _S385 = _S358 + 37U;
                        uint _S386 = _S358 + 36U;
                        uint _S387 = _S358 + 35U;
                        uint _S388 = _S358 + 34U;
                        uint _S389 = _S358 + 33U;
                        uint _S390 = _S358 + 32U;
                        uint _S391 = _S358 + 31U;
                        uint _S392 = _S358 + 30U;
                        uint _S393 = _S358 + 29U;
                        uint _S394 = _S358 + 28U;
                        uint _S395 = _S358 + 27U;
                        uint _S396 = _S358 + 26U;
                        uint _S397 = _S358 + 25U;
                        uint _S398 = _S358 + 24U;
                        uint _S399 = _S358 + 23U;
                        uint _S400 = _S358 + 22U;
                        uint _S401 = _S358 + 21U;
                        uint _S402 = _S358 + 20U;
                        uint _S403 = _S358 + 19U;
                        uint _S404 = _S358 + 18U;
                        uint _S405 = _S358 + 17U;
                        uint _S406 = _S358 + 16U;
                        uint _S407 = _S358 + 15U;
                        uint _S408 = _S358 + 14U;
                        uint _S409 = _S358 + 13U;
                        uint _S410 = _S358 + 12U;
                        uint _S411 = _S358 + 11U;
                        uint _S412 = _S358 + 10U;
                        uint _S413 = _S358 + 9U;
                        uint _S414 = _S358 + 8U;
                        uint _S415 = _S358 + 7U;
                        uint _S416 = _S358 + 6U;
                        uint _S417 = _S358 + 5U;
                        uint _S418 = _S358 + 4U;
                        uint _S419 = _S358 + 3U;
                        uint _S420 = _S358 + 2U;
                        uint device* _S421 = (&kernelContext_1)->q_0+_S358;
                        uint _S422 = _S41 * 65U;
                        uint device* _S423 = (&kernelContext_1)->q_0+(_S358 + 1U);
                        thread array<float, int(32)> ln_2;
                        ln_2[0U] = fma(attnHi_0(*_S423), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 1U]), fma(attnLo_0(*_S423), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 1U]), fma(attnHi_0(*_S421), attnHi_0((*(&kernelContext_1)->ks_0)[_S422]), fma(attnLo_0(*_S421), attnLo_0((*(&kernelContext_1)->ks_0)[_S422]), 0.0))));
                        uint device* _S424 = (&kernelContext_1)->q_0+_S420;
                        uint device* _S425 = (&kernelContext_1)->q_0+_S419;
                        ln_2[1U] = fma(attnHi_0(*_S425), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 3U]), fma(attnLo_0(*_S425), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 3U]), fma(attnHi_0(*_S424), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 2U]), fma(attnLo_0(*_S424), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 2U]), 0.0))));
                        uint device* _S426 = (&kernelContext_1)->q_0+_S418;
                        uint device* _S427 = (&kernelContext_1)->q_0+_S417;
                        ln_2[2U] = fma(attnHi_0(*_S427), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 5U]), fma(attnLo_0(*_S427), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 5U]), fma(attnHi_0(*_S426), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 4U]), fma(attnLo_0(*_S426), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 4U]), 0.0))));
                        uint device* _S428 = (&kernelContext_1)->q_0+_S416;
                        uint device* _S429 = (&kernelContext_1)->q_0+_S415;
                        ln_2[3U] = fma(attnHi_0(*_S429), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 7U]), fma(attnLo_0(*_S429), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 7U]), fma(attnHi_0(*_S428), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 6U]), fma(attnLo_0(*_S428), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 6U]), 0.0))));
                        uint device* _S430 = (&kernelContext_1)->q_0+_S414;
                        uint device* _S431 = (&kernelContext_1)->q_0+_S413;
                        ln_2[4U] = fma(attnHi_0(*_S431), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 9U]), fma(attnLo_0(*_S431), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 9U]), fma(attnHi_0(*_S430), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 8U]), fma(attnLo_0(*_S430), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 8U]), 0.0))));
                        uint device* _S432 = (&kernelContext_1)->q_0+_S412;
                        uint device* _S433 = (&kernelContext_1)->q_0+_S411;
                        ln_2[5U] = fma(attnHi_0(*_S433), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 11U]), fma(attnLo_0(*_S433), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 11U]), fma(attnHi_0(*_S432), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 10U]), fma(attnLo_0(*_S432), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 10U]), 0.0))));
                        uint device* _S434 = (&kernelContext_1)->q_0+_S410;
                        uint device* _S435 = (&kernelContext_1)->q_0+_S409;
                        ln_2[6U] = fma(attnHi_0(*_S435), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 13U]), fma(attnLo_0(*_S435), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 13U]), fma(attnHi_0(*_S434), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 12U]), fma(attnLo_0(*_S434), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 12U]), 0.0))));
                        uint device* _S436 = (&kernelContext_1)->q_0+_S408;
                        uint device* _S437 = (&kernelContext_1)->q_0+_S407;
                        ln_2[7U] = fma(attnHi_0(*_S437), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 15U]), fma(attnLo_0(*_S437), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 15U]), fma(attnHi_0(*_S436), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 14U]), fma(attnLo_0(*_S436), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 14U]), 0.0))));
                        uint device* _S438 = (&kernelContext_1)->q_0+_S406;
                        uint device* _S439 = (&kernelContext_1)->q_0+_S405;
                        ln_2[8U] = fma(attnHi_0(*_S439), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 17U]), fma(attnLo_0(*_S439), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 17U]), fma(attnHi_0(*_S438), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 16U]), fma(attnLo_0(*_S438), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 16U]), 0.0))));
                        uint device* _S440 = (&kernelContext_1)->q_0+_S404;
                        uint device* _S441 = (&kernelContext_1)->q_0+_S403;
                        ln_2[9U] = fma(attnHi_0(*_S441), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 19U]), fma(attnLo_0(*_S441), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 19U]), fma(attnHi_0(*_S440), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 18U]), fma(attnLo_0(*_S440), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 18U]), 0.0))));
                        uint device* _S442 = (&kernelContext_1)->q_0+_S402;
                        uint device* _S443 = (&kernelContext_1)->q_0+_S401;
                        ln_2[10U] = fma(attnHi_0(*_S443), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 21U]), fma(attnLo_0(*_S443), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 21U]), fma(attnHi_0(*_S442), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 20U]), fma(attnLo_0(*_S442), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 20U]), 0.0))));
                        uint device* _S444 = (&kernelContext_1)->q_0+_S400;
                        uint device* _S445 = (&kernelContext_1)->q_0+_S399;
                        ln_2[11U] = fma(attnHi_0(*_S445), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 23U]), fma(attnLo_0(*_S445), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 23U]), fma(attnHi_0(*_S444), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 22U]), fma(attnLo_0(*_S444), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 22U]), 0.0))));
                        uint device* _S446 = (&kernelContext_1)->q_0+_S398;
                        uint device* _S447 = (&kernelContext_1)->q_0+_S397;
                        ln_2[12U] = fma(attnHi_0(*_S447), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 25U]), fma(attnLo_0(*_S447), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 25U]), fma(attnHi_0(*_S446), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 24U]), fma(attnLo_0(*_S446), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 24U]), 0.0))));
                        uint device* _S448 = (&kernelContext_1)->q_0+_S396;
                        uint device* _S449 = (&kernelContext_1)->q_0+_S395;
                        ln_2[13U] = fma(attnHi_0(*_S449), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 27U]), fma(attnLo_0(*_S449), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 27U]), fma(attnHi_0(*_S448), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 26U]), fma(attnLo_0(*_S448), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 26U]), 0.0))));
                        uint device* _S450 = (&kernelContext_1)->q_0+_S394;
                        uint device* _S451 = (&kernelContext_1)->q_0+_S393;
                        ln_2[14U] = fma(attnHi_0(*_S451), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 29U]), fma(attnLo_0(*_S451), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 29U]), fma(attnHi_0(*_S450), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 28U]), fma(attnLo_0(*_S450), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 28U]), 0.0))));
                        uint device* _S452 = (&kernelContext_1)->q_0+_S392;
                        uint device* _S453 = (&kernelContext_1)->q_0+_S391;
                        ln_2[15U] = fma(attnHi_0(*_S453), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 31U]), fma(attnLo_0(*_S453), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 31U]), fma(attnHi_0(*_S452), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 30U]), fma(attnLo_0(*_S452), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 30U]), 0.0))));
                        uint device* _S454 = (&kernelContext_1)->q_0+_S390;
                        uint device* _S455 = (&kernelContext_1)->q_0+_S389;
                        ln_2[16U] = fma(attnHi_0(*_S455), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 33U]), fma(attnLo_0(*_S455), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 33U]), fma(attnHi_0(*_S454), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 32U]), fma(attnLo_0(*_S454), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 32U]), 0.0))));
                        uint device* _S456 = (&kernelContext_1)->q_0+_S388;
                        uint device* _S457 = (&kernelContext_1)->q_0+_S387;
                        ln_2[17U] = fma(attnHi_0(*_S457), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 35U]), fma(attnLo_0(*_S457), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 35U]), fma(attnHi_0(*_S456), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 34U]), fma(attnLo_0(*_S456), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 34U]), 0.0))));
                        uint device* _S458 = (&kernelContext_1)->q_0+_S386;
                        uint device* _S459 = (&kernelContext_1)->q_0+_S385;
                        ln_2[18U] = fma(attnHi_0(*_S459), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 37U]), fma(attnLo_0(*_S459), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 37U]), fma(attnHi_0(*_S458), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 36U]), fma(attnLo_0(*_S458), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 36U]), 0.0))));
                        uint device* _S460 = (&kernelContext_1)->q_0+_S384;
                        uint device* _S461 = (&kernelContext_1)->q_0+_S383;
                        ln_2[19U] = fma(attnHi_0(*_S461), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 39U]), fma(attnLo_0(*_S461), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 39U]), fma(attnHi_0(*_S460), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 38U]), fma(attnLo_0(*_S460), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 38U]), 0.0))));
                        uint device* _S462 = (&kernelContext_1)->q_0+_S382;
                        uint device* _S463 = (&kernelContext_1)->q_0+_S381;
                        ln_2[20U] = fma(attnHi_0(*_S463), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 41U]), fma(attnLo_0(*_S463), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 41U]), fma(attnHi_0(*_S462), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 40U]), fma(attnLo_0(*_S462), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 40U]), 0.0))));
                        uint device* _S464 = (&kernelContext_1)->q_0+_S380;
                        uint device* _S465 = (&kernelContext_1)->q_0+_S379;
                        ln_2[21U] = fma(attnHi_0(*_S465), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 43U]), fma(attnLo_0(*_S465), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 43U]), fma(attnHi_0(*_S464), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 42U]), fma(attnLo_0(*_S464), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 42U]), 0.0))));
                        uint device* _S466 = (&kernelContext_1)->q_0+_S378;
                        uint device* _S467 = (&kernelContext_1)->q_0+_S377;
                        ln_2[22U] = fma(attnHi_0(*_S467), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 45U]), fma(attnLo_0(*_S467), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 45U]), fma(attnHi_0(*_S466), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 44U]), fma(attnLo_0(*_S466), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 44U]), 0.0))));
                        uint device* _S468 = (&kernelContext_1)->q_0+_S376;
                        uint device* _S469 = (&kernelContext_1)->q_0+_S375;
                        ln_2[23U] = fma(attnHi_0(*_S469), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 47U]), fma(attnLo_0(*_S469), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 47U]), fma(attnHi_0(*_S468), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 46U]), fma(attnLo_0(*_S468), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 46U]), 0.0))));
                        uint device* _S470 = (&kernelContext_1)->q_0+_S374;
                        uint device* _S471 = (&kernelContext_1)->q_0+_S373;
                        ln_2[24U] = fma(attnHi_0(*_S471), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 49U]), fma(attnLo_0(*_S471), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 49U]), fma(attnHi_0(*_S470), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 48U]), fma(attnLo_0(*_S470), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 48U]), 0.0))));
                        uint device* _S472 = (&kernelContext_1)->q_0+_S372;
                        uint device* _S473 = (&kernelContext_1)->q_0+_S371;
                        ln_2[25U] = fma(attnHi_0(*_S473), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 51U]), fma(attnLo_0(*_S473), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 51U]), fma(attnHi_0(*_S472), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 50U]), fma(attnLo_0(*_S472), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 50U]), 0.0))));
                        uint device* _S474 = (&kernelContext_1)->q_0+_S370;
                        uint device* _S475 = (&kernelContext_1)->q_0+_S369;
                        ln_2[26U] = fma(attnHi_0(*_S475), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 53U]), fma(attnLo_0(*_S475), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 53U]), fma(attnHi_0(*_S474), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 52U]), fma(attnLo_0(*_S474), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 52U]), 0.0))));
                        uint device* _S476 = (&kernelContext_1)->q_0+_S368;
                        uint device* _S477 = (&kernelContext_1)->q_0+_S367;
                        ln_2[27U] = fma(attnHi_0(*_S477), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 55U]), fma(attnLo_0(*_S477), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 55U]), fma(attnHi_0(*_S476), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 54U]), fma(attnLo_0(*_S476), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 54U]), 0.0))));
                        uint device* _S478 = (&kernelContext_1)->q_0+_S366;
                        uint device* _S479 = (&kernelContext_1)->q_0+_S365;
                        ln_2[28U] = fma(attnHi_0(*_S479), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 57U]), fma(attnLo_0(*_S479), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 57U]), fma(attnHi_0(*_S478), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 56U]), fma(attnLo_0(*_S478), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 56U]), 0.0))));
                        uint device* _S480 = (&kernelContext_1)->q_0+_S364;
                        uint device* _S481 = (&kernelContext_1)->q_0+_S363;
                        ln_2[29U] = fma(attnHi_0(*_S481), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 59U]), fma(attnLo_0(*_S481), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 59U]), fma(attnHi_0(*_S480), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 58U]), fma(attnLo_0(*_S480), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 58U]), 0.0))));
                        uint device* _S482 = (&kernelContext_1)->q_0+_S362;
                        uint device* _S483 = (&kernelContext_1)->q_0+_S361;
                        ln_2[30U] = fma(attnHi_0(*_S483), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 61U]), fma(attnLo_0(*_S483), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 61U]), fma(attnHi_0(*_S482), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 60U]), fma(attnLo_0(*_S482), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 60U]), 0.0))));
                        uint device* _S484 = (&kernelContext_1)->q_0+_S360;
                        uint device* _S485 = (&kernelContext_1)->q_0+_S359;
                        ln_2[31U] = fma(attnHi_0(*_S485), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 63U]), fma(attnLo_0(*_S485), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 63U]), fma(attnHi_0(*_S484), attnHi_0((*(&kernelContext_1)->ks_0)[_S422 + 62U]), fma(attnLo_0(*_S484), attnLo_0((*(&kernelContext_1)->ks_0)[_S422 + 62U]), 0.0))));
                        float _S486 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S487 = ln_2;
                        float _S488 = decode2Tree32_0(&_S487);
                        s_0 = _S486 * _S488;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S489 = simd_max(s_0);
                    float _S490 = max(m_0[2U], _S489);
                    if((m_0[2U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[2U] - _S490);
                    }
                    if(valid_2)
                    {
                        _S73 = attentionExp_0(s_0 - _S490);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S491 = l_0[2U] * a_2;
                    thread array<float, int(4)> av_2;
                    av_2[0U] = acc_0[2U][0U] * a_2;
                    av_2[1U] = acc_0[2U][1U] * a_2;
                    av_2[2U] = acc_0[2U][2U] * a_2;
                    av_2[3U] = acc_0[2U][3U] * a_2;
                    j_0 = lo_2;
                    ll_0 = _S491;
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
                        float _S492 = ll_0 + pj_2;
                        uint _S493 = j_0 * 65U + _S41;
                        uint w_6 = (*(&kernelContext_1)->vs_0)[_S493];
                        av_2[0U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S493]), av_2[0U]);
                        av_2[1U] = fma(pj_2, attnHi_0(w_6), av_2[1U]);
                        uint w_7 = (*(&kernelContext_1)->vs_0)[_S493 + 32U];
                        av_2[2U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S493 + 32U]), av_2[2U]);
                        av_2[3U] = fma(pj_2, attnHi_0(w_7), av_2[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S492;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S490;
                    acc_0[2U][0U] = av_2[0U];
                    acc_0[2U][1U] = av_2[1U];
                    acc_0[2U][2U] = av_2[2U];
                    acc_0[2U][3U] = av_2[3U];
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
                    uint _S494 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                    uint _S495 = decode2WindowStart_0((&kernelContext_1)->p_1, _S494);
                    uint _S496 = max(b_2, _S495);
                    uint _S497 = min(_S69, min(_S58, _S494));
                    if(_S496 >= _S497)
                    {
                        break;
                    }
                    uint lo_3 = _S496 - b_2;
                    uint hi_3 = _S497 - b_2;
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
                        uint _S498 = (head_4 * (&kernelContext_1)->p_1->queries_0 + row_5) * 64U;
                        uint _S499 = _S498 + 63U;
                        uint _S500 = _S498 + 62U;
                        uint _S501 = _S498 + 61U;
                        uint _S502 = _S498 + 60U;
                        uint _S503 = _S498 + 59U;
                        uint _S504 = _S498 + 58U;
                        uint _S505 = _S498 + 57U;
                        uint _S506 = _S498 + 56U;
                        uint _S507 = _S498 + 55U;
                        uint _S508 = _S498 + 54U;
                        uint _S509 = _S498 + 53U;
                        uint _S510 = _S498 + 52U;
                        uint _S511 = _S498 + 51U;
                        uint _S512 = _S498 + 50U;
                        uint _S513 = _S498 + 49U;
                        uint _S514 = _S498 + 48U;
                        uint _S515 = _S498 + 47U;
                        uint _S516 = _S498 + 46U;
                        uint _S517 = _S498 + 45U;
                        uint _S518 = _S498 + 44U;
                        uint _S519 = _S498 + 43U;
                        uint _S520 = _S498 + 42U;
                        uint _S521 = _S498 + 41U;
                        uint _S522 = _S498 + 40U;
                        uint _S523 = _S498 + 39U;
                        uint _S524 = _S498 + 38U;
                        uint _S525 = _S498 + 37U;
                        uint _S526 = _S498 + 36U;
                        uint _S527 = _S498 + 35U;
                        uint _S528 = _S498 + 34U;
                        uint _S529 = _S498 + 33U;
                        uint _S530 = _S498 + 32U;
                        uint _S531 = _S498 + 31U;
                        uint _S532 = _S498 + 30U;
                        uint _S533 = _S498 + 29U;
                        uint _S534 = _S498 + 28U;
                        uint _S535 = _S498 + 27U;
                        uint _S536 = _S498 + 26U;
                        uint _S537 = _S498 + 25U;
                        uint _S538 = _S498 + 24U;
                        uint _S539 = _S498 + 23U;
                        uint _S540 = _S498 + 22U;
                        uint _S541 = _S498 + 21U;
                        uint _S542 = _S498 + 20U;
                        uint _S543 = _S498 + 19U;
                        uint _S544 = _S498 + 18U;
                        uint _S545 = _S498 + 17U;
                        uint _S546 = _S498 + 16U;
                        uint _S547 = _S498 + 15U;
                        uint _S548 = _S498 + 14U;
                        uint _S549 = _S498 + 13U;
                        uint _S550 = _S498 + 12U;
                        uint _S551 = _S498 + 11U;
                        uint _S552 = _S498 + 10U;
                        uint _S553 = _S498 + 9U;
                        uint _S554 = _S498 + 8U;
                        uint _S555 = _S498 + 7U;
                        uint _S556 = _S498 + 6U;
                        uint _S557 = _S498 + 5U;
                        uint _S558 = _S498 + 4U;
                        uint _S559 = _S498 + 3U;
                        uint _S560 = _S498 + 2U;
                        uint device* _S561 = (&kernelContext_1)->q_0+_S498;
                        uint _S562 = _S41 * 65U;
                        uint device* _S563 = (&kernelContext_1)->q_0+(_S498 + 1U);
                        thread array<float, int(32)> ln_3;
                        ln_3[0U] = fma(attnHi_0(*_S563), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 1U]), fma(attnLo_0(*_S563), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 1U]), fma(attnHi_0(*_S561), attnHi_0((*(&kernelContext_1)->ks_0)[_S562]), fma(attnLo_0(*_S561), attnLo_0((*(&kernelContext_1)->ks_0)[_S562]), 0.0))));
                        uint device* _S564 = (&kernelContext_1)->q_0+_S560;
                        uint device* _S565 = (&kernelContext_1)->q_0+_S559;
                        ln_3[1U] = fma(attnHi_0(*_S565), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 3U]), fma(attnLo_0(*_S565), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 3U]), fma(attnHi_0(*_S564), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 2U]), fma(attnLo_0(*_S564), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 2U]), 0.0))));
                        uint device* _S566 = (&kernelContext_1)->q_0+_S558;
                        uint device* _S567 = (&kernelContext_1)->q_0+_S557;
                        ln_3[2U] = fma(attnHi_0(*_S567), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 5U]), fma(attnLo_0(*_S567), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 5U]), fma(attnHi_0(*_S566), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 4U]), fma(attnLo_0(*_S566), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 4U]), 0.0))));
                        uint device* _S568 = (&kernelContext_1)->q_0+_S556;
                        uint device* _S569 = (&kernelContext_1)->q_0+_S555;
                        ln_3[3U] = fma(attnHi_0(*_S569), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 7U]), fma(attnLo_0(*_S569), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 7U]), fma(attnHi_0(*_S568), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 6U]), fma(attnLo_0(*_S568), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 6U]), 0.0))));
                        uint device* _S570 = (&kernelContext_1)->q_0+_S554;
                        uint device* _S571 = (&kernelContext_1)->q_0+_S553;
                        ln_3[4U] = fma(attnHi_0(*_S571), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 9U]), fma(attnLo_0(*_S571), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 9U]), fma(attnHi_0(*_S570), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 8U]), fma(attnLo_0(*_S570), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 8U]), 0.0))));
                        uint device* _S572 = (&kernelContext_1)->q_0+_S552;
                        uint device* _S573 = (&kernelContext_1)->q_0+_S551;
                        ln_3[5U] = fma(attnHi_0(*_S573), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 11U]), fma(attnLo_0(*_S573), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 11U]), fma(attnHi_0(*_S572), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 10U]), fma(attnLo_0(*_S572), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 10U]), 0.0))));
                        uint device* _S574 = (&kernelContext_1)->q_0+_S550;
                        uint device* _S575 = (&kernelContext_1)->q_0+_S549;
                        ln_3[6U] = fma(attnHi_0(*_S575), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 13U]), fma(attnLo_0(*_S575), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 13U]), fma(attnHi_0(*_S574), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 12U]), fma(attnLo_0(*_S574), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 12U]), 0.0))));
                        uint device* _S576 = (&kernelContext_1)->q_0+_S548;
                        uint device* _S577 = (&kernelContext_1)->q_0+_S547;
                        ln_3[7U] = fma(attnHi_0(*_S577), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 15U]), fma(attnLo_0(*_S577), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 15U]), fma(attnHi_0(*_S576), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 14U]), fma(attnLo_0(*_S576), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 14U]), 0.0))));
                        uint device* _S578 = (&kernelContext_1)->q_0+_S546;
                        uint device* _S579 = (&kernelContext_1)->q_0+_S545;
                        ln_3[8U] = fma(attnHi_0(*_S579), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 17U]), fma(attnLo_0(*_S579), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 17U]), fma(attnHi_0(*_S578), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 16U]), fma(attnLo_0(*_S578), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 16U]), 0.0))));
                        uint device* _S580 = (&kernelContext_1)->q_0+_S544;
                        uint device* _S581 = (&kernelContext_1)->q_0+_S543;
                        ln_3[9U] = fma(attnHi_0(*_S581), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 19U]), fma(attnLo_0(*_S581), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 19U]), fma(attnHi_0(*_S580), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 18U]), fma(attnLo_0(*_S580), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 18U]), 0.0))));
                        uint device* _S582 = (&kernelContext_1)->q_0+_S542;
                        uint device* _S583 = (&kernelContext_1)->q_0+_S541;
                        ln_3[10U] = fma(attnHi_0(*_S583), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 21U]), fma(attnLo_0(*_S583), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 21U]), fma(attnHi_0(*_S582), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 20U]), fma(attnLo_0(*_S582), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 20U]), 0.0))));
                        uint device* _S584 = (&kernelContext_1)->q_0+_S540;
                        uint device* _S585 = (&kernelContext_1)->q_0+_S539;
                        ln_3[11U] = fma(attnHi_0(*_S585), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 23U]), fma(attnLo_0(*_S585), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 23U]), fma(attnHi_0(*_S584), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 22U]), fma(attnLo_0(*_S584), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 22U]), 0.0))));
                        uint device* _S586 = (&kernelContext_1)->q_0+_S538;
                        uint device* _S587 = (&kernelContext_1)->q_0+_S537;
                        ln_3[12U] = fma(attnHi_0(*_S587), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 25U]), fma(attnLo_0(*_S587), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 25U]), fma(attnHi_0(*_S586), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 24U]), fma(attnLo_0(*_S586), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 24U]), 0.0))));
                        uint device* _S588 = (&kernelContext_1)->q_0+_S536;
                        uint device* _S589 = (&kernelContext_1)->q_0+_S535;
                        ln_3[13U] = fma(attnHi_0(*_S589), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 27U]), fma(attnLo_0(*_S589), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 27U]), fma(attnHi_0(*_S588), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 26U]), fma(attnLo_0(*_S588), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 26U]), 0.0))));
                        uint device* _S590 = (&kernelContext_1)->q_0+_S534;
                        uint device* _S591 = (&kernelContext_1)->q_0+_S533;
                        ln_3[14U] = fma(attnHi_0(*_S591), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 29U]), fma(attnLo_0(*_S591), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 29U]), fma(attnHi_0(*_S590), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 28U]), fma(attnLo_0(*_S590), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 28U]), 0.0))));
                        uint device* _S592 = (&kernelContext_1)->q_0+_S532;
                        uint device* _S593 = (&kernelContext_1)->q_0+_S531;
                        ln_3[15U] = fma(attnHi_0(*_S593), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 31U]), fma(attnLo_0(*_S593), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 31U]), fma(attnHi_0(*_S592), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 30U]), fma(attnLo_0(*_S592), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 30U]), 0.0))));
                        uint device* _S594 = (&kernelContext_1)->q_0+_S530;
                        uint device* _S595 = (&kernelContext_1)->q_0+_S529;
                        ln_3[16U] = fma(attnHi_0(*_S595), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 33U]), fma(attnLo_0(*_S595), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 33U]), fma(attnHi_0(*_S594), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 32U]), fma(attnLo_0(*_S594), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 32U]), 0.0))));
                        uint device* _S596 = (&kernelContext_1)->q_0+_S528;
                        uint device* _S597 = (&kernelContext_1)->q_0+_S527;
                        ln_3[17U] = fma(attnHi_0(*_S597), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 35U]), fma(attnLo_0(*_S597), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 35U]), fma(attnHi_0(*_S596), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 34U]), fma(attnLo_0(*_S596), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 34U]), 0.0))));
                        uint device* _S598 = (&kernelContext_1)->q_0+_S526;
                        uint device* _S599 = (&kernelContext_1)->q_0+_S525;
                        ln_3[18U] = fma(attnHi_0(*_S599), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 37U]), fma(attnLo_0(*_S599), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 37U]), fma(attnHi_0(*_S598), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 36U]), fma(attnLo_0(*_S598), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 36U]), 0.0))));
                        uint device* _S600 = (&kernelContext_1)->q_0+_S524;
                        uint device* _S601 = (&kernelContext_1)->q_0+_S523;
                        ln_3[19U] = fma(attnHi_0(*_S601), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 39U]), fma(attnLo_0(*_S601), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 39U]), fma(attnHi_0(*_S600), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 38U]), fma(attnLo_0(*_S600), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 38U]), 0.0))));
                        uint device* _S602 = (&kernelContext_1)->q_0+_S522;
                        uint device* _S603 = (&kernelContext_1)->q_0+_S521;
                        ln_3[20U] = fma(attnHi_0(*_S603), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 41U]), fma(attnLo_0(*_S603), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 41U]), fma(attnHi_0(*_S602), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 40U]), fma(attnLo_0(*_S602), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 40U]), 0.0))));
                        uint device* _S604 = (&kernelContext_1)->q_0+_S520;
                        uint device* _S605 = (&kernelContext_1)->q_0+_S519;
                        ln_3[21U] = fma(attnHi_0(*_S605), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 43U]), fma(attnLo_0(*_S605), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 43U]), fma(attnHi_0(*_S604), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 42U]), fma(attnLo_0(*_S604), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 42U]), 0.0))));
                        uint device* _S606 = (&kernelContext_1)->q_0+_S518;
                        uint device* _S607 = (&kernelContext_1)->q_0+_S517;
                        ln_3[22U] = fma(attnHi_0(*_S607), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 45U]), fma(attnLo_0(*_S607), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 45U]), fma(attnHi_0(*_S606), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 44U]), fma(attnLo_0(*_S606), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 44U]), 0.0))));
                        uint device* _S608 = (&kernelContext_1)->q_0+_S516;
                        uint device* _S609 = (&kernelContext_1)->q_0+_S515;
                        ln_3[23U] = fma(attnHi_0(*_S609), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 47U]), fma(attnLo_0(*_S609), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 47U]), fma(attnHi_0(*_S608), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 46U]), fma(attnLo_0(*_S608), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 46U]), 0.0))));
                        uint device* _S610 = (&kernelContext_1)->q_0+_S514;
                        uint device* _S611 = (&kernelContext_1)->q_0+_S513;
                        ln_3[24U] = fma(attnHi_0(*_S611), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 49U]), fma(attnLo_0(*_S611), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 49U]), fma(attnHi_0(*_S610), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 48U]), fma(attnLo_0(*_S610), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 48U]), 0.0))));
                        uint device* _S612 = (&kernelContext_1)->q_0+_S512;
                        uint device* _S613 = (&kernelContext_1)->q_0+_S511;
                        ln_3[25U] = fma(attnHi_0(*_S613), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 51U]), fma(attnLo_0(*_S613), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 51U]), fma(attnHi_0(*_S612), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 50U]), fma(attnLo_0(*_S612), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 50U]), 0.0))));
                        uint device* _S614 = (&kernelContext_1)->q_0+_S510;
                        uint device* _S615 = (&kernelContext_1)->q_0+_S509;
                        ln_3[26U] = fma(attnHi_0(*_S615), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 53U]), fma(attnLo_0(*_S615), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 53U]), fma(attnHi_0(*_S614), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 52U]), fma(attnLo_0(*_S614), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 52U]), 0.0))));
                        uint device* _S616 = (&kernelContext_1)->q_0+_S508;
                        uint device* _S617 = (&kernelContext_1)->q_0+_S507;
                        ln_3[27U] = fma(attnHi_0(*_S617), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 55U]), fma(attnLo_0(*_S617), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 55U]), fma(attnHi_0(*_S616), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 54U]), fma(attnLo_0(*_S616), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 54U]), 0.0))));
                        uint device* _S618 = (&kernelContext_1)->q_0+_S506;
                        uint device* _S619 = (&kernelContext_1)->q_0+_S505;
                        ln_3[28U] = fma(attnHi_0(*_S619), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 57U]), fma(attnLo_0(*_S619), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 57U]), fma(attnHi_0(*_S618), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 56U]), fma(attnLo_0(*_S618), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 56U]), 0.0))));
                        uint device* _S620 = (&kernelContext_1)->q_0+_S504;
                        uint device* _S621 = (&kernelContext_1)->q_0+_S503;
                        ln_3[29U] = fma(attnHi_0(*_S621), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 59U]), fma(attnLo_0(*_S621), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 59U]), fma(attnHi_0(*_S620), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 58U]), fma(attnLo_0(*_S620), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 58U]), 0.0))));
                        uint device* _S622 = (&kernelContext_1)->q_0+_S502;
                        uint device* _S623 = (&kernelContext_1)->q_0+_S501;
                        ln_3[30U] = fma(attnHi_0(*_S623), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 61U]), fma(attnLo_0(*_S623), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 61U]), fma(attnHi_0(*_S622), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 60U]), fma(attnLo_0(*_S622), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 60U]), 0.0))));
                        uint device* _S624 = (&kernelContext_1)->q_0+_S500;
                        uint device* _S625 = (&kernelContext_1)->q_0+_S499;
                        ln_3[31U] = fma(attnHi_0(*_S625), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 63U]), fma(attnLo_0(*_S625), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 63U]), fma(attnHi_0(*_S624), attnHi_0((*(&kernelContext_1)->ks_0)[_S562 + 62U]), fma(attnLo_0(*_S624), attnLo_0((*(&kernelContext_1)->ks_0)[_S562 + 62U]), 0.0))));
                        float _S626 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S627 = ln_3;
                        float _S628 = decode2Tree32_0(&_S627);
                        s_0 = _S626 * _S628;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S629 = simd_max(s_0);
                    float _S630 = max(m_0[3U], _S629);
                    if((m_0[3U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[3U] - _S630);
                    }
                    if(valid_3)
                    {
                        _S73 = attentionExp_0(s_0 - _S630);
                    }
                    else
                    {
                        _S73 = 0.0;
                    }
                    float _S631 = l_0[3U] * a_2;
                    thread array<float, int(4)> av_3;
                    av_3[0U] = acc_0[3U][0U] * a_2;
                    av_3[1U] = acc_0[3U][1U] * a_2;
                    av_3[2U] = acc_0[3U][2U] * a_2;
                    av_3[3U] = acc_0[3U][3U] * a_2;
                    j_0 = lo_3;
                    ll_0 = _S631;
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
                        float _S632 = ll_0 + pj_3;
                        uint _S633 = j_0 * 65U + _S41;
                        uint w_8 = (*(&kernelContext_1)->vs_0)[_S633];
                        av_3[0U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S633]), av_3[0U]);
                        av_3[1U] = fma(pj_3, attnHi_0(w_8), av_3[1U]);
                        uint w_9 = (*(&kernelContext_1)->vs_0)[_S633 + 32U];
                        av_3[2U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S633 + 32U]), av_3[2U]);
                        av_3[3U] = fma(pj_3, attnHi_0(w_9), av_3[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S632;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S630;
                    acc_0[3U][0U] = av_3[0U];
                    acc_0[3U][1U] = av_3[1U];
                    acc_0[3U][2U] = av_3[2U];
                    acc_0[3U][3U] = av_3[3U];
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = _S69;
    }
    uint _S634 = decode2AccBase_0((&kernelContext_1)->p_1);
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
                uint _S635 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 >= _S635)
                {
                    break;
                }
                uint _S636 = decode2Partial_0((&kernelContext_1)->p_1, row_6, head_5, part_1);
                if(_S41 == 0U)
                {
                    uint _S637 = 2U * _S636;
                    *((&kernelContext_1)->partials_0+_S637) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S637 + 1U)) = l_0[0U];
                }
                uint _S638 = _S634 + _S636 * 128U;
                uint _S639 = _S638 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S639) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S639 + 1U)) = acc_0[0U][1U];
                uint _S640 = _S638 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S640) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S640 + 1U)) = acc_0[0U][3U];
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
                uint _S641 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 >= _S641)
                {
                    break;
                }
                uint _S642 = decode2Partial_0((&kernelContext_1)->p_1, row_7, head_6, part_1);
                if(_S41 == 0U)
                {
                    uint _S643 = 2U * _S642;
                    *((&kernelContext_1)->partials_0+_S643) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S643 + 1U)) = l_0[1U];
                }
                uint _S644 = _S634 + _S642 * 128U;
                uint _S645 = _S644 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S645) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S645 + 1U)) = acc_0[1U][1U];
                uint _S646 = _S644 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S646) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S646 + 1U)) = acc_0[1U][3U];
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
                uint _S647 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 >= _S647)
                {
                    break;
                }
                uint _S648 = decode2Partial_0((&kernelContext_1)->p_1, row_8, head_7, part_1);
                if(_S41 == 0U)
                {
                    uint _S649 = 2U * _S648;
                    *((&kernelContext_1)->partials_0+_S649) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S649 + 1U)) = l_0[2U];
                }
                uint _S650 = _S634 + _S648 * 128U;
                uint _S651 = _S650 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S651) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S651 + 1U)) = acc_0[2U][1U];
                uint _S652 = _S650 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S652) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S652 + 1U)) = acc_0[2U][3U];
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
                uint _S653 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 >= _S653)
                {
                    break;
                }
                uint _S654 = decode2Partial_0((&kernelContext_1)->p_1, row_9, head_8, part_1);
                if(_S41 == 0U)
                {
                    uint _S655 = 2U * _S654;
                    *((&kernelContext_1)->partials_0+_S655) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S655 + 1U)) = l_0[3U];
                }
                uint _S656 = _S634 + _S654 * 128U;
                uint _S657 = _S656 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S657) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S657 + 1U)) = acc_0[3U][1U];
                uint _S658 = _S656 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S658) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S658 + 1U)) = acc_0[3U][3U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

