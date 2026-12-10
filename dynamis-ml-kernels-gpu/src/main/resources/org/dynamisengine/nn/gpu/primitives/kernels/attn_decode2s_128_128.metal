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

[[kernel]] void attn_decode2s_128_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* table_1 [[buffer(4)]], uint4 device* k_2 [[buffer(1)]], uint4 device* v_1 [[buffer(2)]], uint device* q_1 [[buffer(0)]], float device* partials_1 [[buffer(3)]])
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
    thread array<uint4, int(4)> pk_0;
    thread array<uint4, int(4)> pv_0;
    uint _S60 = min(32U, _S58 - start_0) * 16U;
    if(t_0 < _S60)
    {
        uint _S61 = t_0 % 16U;
        uint _S62 = kvWord4_0(_S43, start_0 + t_0 / 16U, _S61, &kernelContext_1);
        pk_0[0U] = *((&kernelContext_1)->k_0+_S62);
        uint _S63 = kvWord4_0(_S43, start_0 + t_0 / 16U, _S61, &kernelContext_1);
        pv_0[0U] = *((&kernelContext_1)->v_0+_S63);
    }
    uint idx_0 = t_0 + 128U;
    if(idx_0 < _S60)
    {
        uint _S64 = idx_0 % 16U;
        uint _S65 = kvWord4_0(_S43, start_0 + idx_0 / 16U, _S64, &kernelContext_1);
        pk_0[1U] = *((&kernelContext_1)->k_0+_S65);
        uint _S66 = kvWord4_0(_S43, start_0 + idx_0 / 16U, _S64, &kernelContext_1);
        pv_0[1U] = *((&kernelContext_1)->v_0+_S66);
    }
    uint idx_1 = t_0 + 256U;
    if(idx_1 < _S60)
    {
        uint _S67 = idx_1 % 16U;
        uint _S68 = kvWord4_0(_S43, start_0 + idx_1 / 16U, _S67, &kernelContext_1);
        pk_0[2U] = *((&kernelContext_1)->k_0+_S68);
        uint _S69 = kvWord4_0(_S43, start_0 + idx_1 / 16U, _S67, &kernelContext_1);
        pv_0[2U] = *((&kernelContext_1)->v_0+_S69);
    }
    uint idx_2 = t_0 + 384U;
    if(idx_2 < _S60)
    {
        uint _S70 = idx_2 % 16U;
        uint _S71 = kvWord4_0(_S43, start_0 + idx_2 / 16U, _S70, &kernelContext_1);
        pk_0[3U] = *((&kernelContext_1)->k_0+_S71);
        uint _S72 = kvWord4_0(_S43, start_0 + idx_2 / 16U, _S70, &kernelContext_1);
        pv_0[3U] = *((&kernelContext_1)->v_0+_S72);
    }
    bool _S73;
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
        uint _S74 = _S58 - b_2;
        uint _S75 = min(32U, _S74);
        uint _S76 = _S75 * 16U;
        if(t_0 < _S76)
        {
            uint base_0 = t_0 / 16U * 65U + 4U * (t_0 % 16U);
            (*(&kernelContext_1)->ks_0)[base_0] = pk_0[0U].x;
            uint _S77 = base_0 + 1U;
            (*(&kernelContext_1)->ks_0)[_S77] = pk_0[0U].y;
            uint _S78 = base_0 + 2U;
            (*(&kernelContext_1)->ks_0)[_S78] = pk_0[0U].z;
            uint _S79 = base_0 + 3U;
            (*(&kernelContext_1)->ks_0)[_S79] = pk_0[0U].w;
            (*(&kernelContext_1)->vs_0)[base_0] = pv_0[0U].x;
            (*(&kernelContext_1)->vs_0)[_S77] = pv_0[0U].y;
            (*(&kernelContext_1)->vs_0)[_S78] = pv_0[0U].z;
            (*(&kernelContext_1)->vs_0)[_S79] = pv_0[0U].w;
        }
        if(idx_0 < _S76)
        {
            uint base_1 = idx_0 / 16U * 65U + 4U * (idx_0 % 16U);
            (*(&kernelContext_1)->ks_0)[base_1] = pk_0[1U].x;
            uint _S80 = base_1 + 1U;
            (*(&kernelContext_1)->ks_0)[_S80] = pk_0[1U].y;
            uint _S81 = base_1 + 2U;
            (*(&kernelContext_1)->ks_0)[_S81] = pk_0[1U].z;
            uint _S82 = base_1 + 3U;
            (*(&kernelContext_1)->ks_0)[_S82] = pk_0[1U].w;
            (*(&kernelContext_1)->vs_0)[base_1] = pv_0[1U].x;
            (*(&kernelContext_1)->vs_0)[_S80] = pv_0[1U].y;
            (*(&kernelContext_1)->vs_0)[_S81] = pv_0[1U].z;
            (*(&kernelContext_1)->vs_0)[_S82] = pv_0[1U].w;
        }
        if(idx_1 < _S76)
        {
            uint base_2 = idx_1 / 16U * 65U + 4U * (idx_1 % 16U);
            (*(&kernelContext_1)->ks_0)[base_2] = pk_0[2U].x;
            uint _S83 = base_2 + 1U;
            (*(&kernelContext_1)->ks_0)[_S83] = pk_0[2U].y;
            uint _S84 = base_2 + 2U;
            (*(&kernelContext_1)->ks_0)[_S84] = pk_0[2U].z;
            uint _S85 = base_2 + 3U;
            (*(&kernelContext_1)->ks_0)[_S85] = pk_0[2U].w;
            (*(&kernelContext_1)->vs_0)[base_2] = pv_0[2U].x;
            (*(&kernelContext_1)->vs_0)[_S83] = pv_0[2U].y;
            (*(&kernelContext_1)->vs_0)[_S84] = pv_0[2U].z;
            (*(&kernelContext_1)->vs_0)[_S85] = pv_0[2U].w;
        }
        if(idx_2 < _S76)
        {
            uint base_3 = idx_2 / 16U * 65U + 4U * (idx_2 % 16U);
            (*(&kernelContext_1)->ks_0)[base_3] = pk_0[3U].x;
            uint _S86 = base_3 + 1U;
            (*(&kernelContext_1)->ks_0)[_S86] = pk_0[3U].y;
            uint _S87 = base_3 + 2U;
            (*(&kernelContext_1)->ks_0)[_S87] = pk_0[3U].z;
            uint _S88 = base_3 + 3U;
            (*(&kernelContext_1)->ks_0)[_S88] = pk_0[3U].w;
            (*(&kernelContext_1)->vs_0)[base_3] = pv_0[3U].x;
            (*(&kernelContext_1)->vs_0)[_S86] = pv_0[3U].y;
            (*(&kernelContext_1)->vs_0)[_S87] = pv_0[3U].z;
            (*(&kernelContext_1)->vs_0)[_S88] = pv_0[3U].w;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint _S89 = b_2 + 32U;
        if(_S89 < _S58)
        {
            uint _S90 = min(32U, _S74 - 32U) * 16U;
            if(t_0 < _S90)
            {
                uint _S91 = t_0 % 16U;
                uint _S92 = kvWord4_0(_S43, _S89 + t_0 / 16U, _S91, &kernelContext_1);
                pk_0[0U] = *((&kernelContext_1)->k_0+_S92);
                uint _S93 = kvWord4_0(_S43, _S89 + t_0 / 16U, _S91, &kernelContext_1);
                pv_0[0U] = *((&kernelContext_1)->v_0+_S93);
            }
            if(idx_0 < _S90)
            {
                uint _S94 = idx_0 % 16U;
                uint _S95 = kvWord4_0(_S43, _S89 + idx_0 / 16U, _S94, &kernelContext_1);
                pk_0[1U] = *((&kernelContext_1)->k_0+_S95);
                uint _S96 = kvWord4_0(_S43, _S89 + idx_0 / 16U, _S94, &kernelContext_1);
                pv_0[1U] = *((&kernelContext_1)->v_0+_S96);
            }
            if(idx_1 < _S90)
            {
                uint _S97 = idx_1 % 16U;
                uint _S98 = kvWord4_0(_S43, _S89 + idx_1 / 16U, _S97, &kernelContext_1);
                pk_0[2U] = *((&kernelContext_1)->k_0+_S98);
                uint _S99 = kvWord4_0(_S43, _S89 + idx_1 / 16U, _S97, &kernelContext_1);
                pv_0[2U] = *((&kernelContext_1)->v_0+_S99);
            }
            if(idx_2 < _S90)
            {
                uint _S100 = idx_2 % 16U;
                uint _S101 = kvWord4_0(_S43, _S89 + idx_2 / 16U, _S100, &kernelContext_1);
                pk_0[3U] = *((&kernelContext_1)->k_0+_S101);
                uint _S102 = kvWord4_0(_S43, _S89 + idx_2 / 16U, _S100, &kernelContext_1);
                pv_0[3U] = *((&kernelContext_1)->v_0+_S102);
            }
        }
        for(;;)
        {
            float ll_0;
            float _S103;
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
                        _S73 = true;
                    }
                    else
                    {
                        _S73 = _S56;
                    }
                    if(_S73)
                    {
                        break;
                    }
                    uint row_2 = (&kernelContext_1)->p_1->rowFirst_0 + _S51;
                    uint head_1 = _S43 * hpk_0 + _S50;
                    uint _S104 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
                    uint _S105 = decode2WindowStart_0((&kernelContext_1)->p_1, _S104);
                    uint _S106 = max(b_2, _S105);
                    uint _S107 = min(_S89, min(_S58, _S104));
                    if(_S106 >= _S107)
                    {
                        break;
                    }
                    uint lo_0 = _S106 - b_2;
                    uint hi_0 = _S107 - b_2;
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
                        uint _S108 = (head_1 * (&kernelContext_1)->p_1->queries_0 + row_2) * 64U;
                        uint _S109 = _S108 + 63U;
                        uint _S110 = _S108 + 62U;
                        uint _S111 = _S108 + 61U;
                        uint _S112 = _S108 + 60U;
                        uint _S113 = _S108 + 59U;
                        uint _S114 = _S108 + 58U;
                        uint _S115 = _S108 + 57U;
                        uint _S116 = _S108 + 56U;
                        uint _S117 = _S108 + 55U;
                        uint _S118 = _S108 + 54U;
                        uint _S119 = _S108 + 53U;
                        uint _S120 = _S108 + 52U;
                        uint _S121 = _S108 + 51U;
                        uint _S122 = _S108 + 50U;
                        uint _S123 = _S108 + 49U;
                        uint _S124 = _S108 + 48U;
                        uint _S125 = _S108 + 47U;
                        uint _S126 = _S108 + 46U;
                        uint _S127 = _S108 + 45U;
                        uint _S128 = _S108 + 44U;
                        uint _S129 = _S108 + 43U;
                        uint _S130 = _S108 + 42U;
                        uint _S131 = _S108 + 41U;
                        uint _S132 = _S108 + 40U;
                        uint _S133 = _S108 + 39U;
                        uint _S134 = _S108 + 38U;
                        uint _S135 = _S108 + 37U;
                        uint _S136 = _S108 + 36U;
                        uint _S137 = _S108 + 35U;
                        uint _S138 = _S108 + 34U;
                        uint _S139 = _S108 + 33U;
                        uint _S140 = _S108 + 32U;
                        uint _S141 = _S108 + 31U;
                        uint _S142 = _S108 + 30U;
                        uint _S143 = _S108 + 29U;
                        uint _S144 = _S108 + 28U;
                        uint _S145 = _S108 + 27U;
                        uint _S146 = _S108 + 26U;
                        uint _S147 = _S108 + 25U;
                        uint _S148 = _S108 + 24U;
                        uint _S149 = _S108 + 23U;
                        uint _S150 = _S108 + 22U;
                        uint _S151 = _S108 + 21U;
                        uint _S152 = _S108 + 20U;
                        uint _S153 = _S108 + 19U;
                        uint _S154 = _S108 + 18U;
                        uint _S155 = _S108 + 17U;
                        uint _S156 = _S108 + 16U;
                        uint _S157 = _S108 + 15U;
                        uint _S158 = _S108 + 14U;
                        uint _S159 = _S108 + 13U;
                        uint _S160 = _S108 + 12U;
                        uint _S161 = _S108 + 11U;
                        uint _S162 = _S108 + 10U;
                        uint _S163 = _S108 + 9U;
                        uint _S164 = _S108 + 8U;
                        uint _S165 = _S108 + 7U;
                        uint _S166 = _S108 + 6U;
                        uint _S167 = _S108 + 5U;
                        uint _S168 = _S108 + 4U;
                        uint _S169 = _S108 + 3U;
                        uint _S170 = _S108 + 2U;
                        uint device* _S171 = (&kernelContext_1)->q_0+_S108;
                        uint _S172 = _S41 * 65U;
                        uint device* _S173 = (&kernelContext_1)->q_0+(_S108 + 1U);
                        thread array<float, int(32)> ln_0;
                        ln_0[0U] = fma(attnHi_0(*_S173), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 1U]), fma(attnLo_0(*_S173), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 1U]), fma(attnHi_0(*_S171), attnHi_0((*(&kernelContext_1)->ks_0)[_S172]), fma(attnLo_0(*_S171), attnLo_0((*(&kernelContext_1)->ks_0)[_S172]), 0.0))));
                        uint device* _S174 = (&kernelContext_1)->q_0+_S170;
                        uint device* _S175 = (&kernelContext_1)->q_0+_S169;
                        ln_0[1U] = fma(attnHi_0(*_S175), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 3U]), fma(attnLo_0(*_S175), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 3U]), fma(attnHi_0(*_S174), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 2U]), fma(attnLo_0(*_S174), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 2U]), 0.0))));
                        uint device* _S176 = (&kernelContext_1)->q_0+_S168;
                        uint device* _S177 = (&kernelContext_1)->q_0+_S167;
                        ln_0[2U] = fma(attnHi_0(*_S177), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 5U]), fma(attnLo_0(*_S177), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 5U]), fma(attnHi_0(*_S176), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 4U]), fma(attnLo_0(*_S176), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 4U]), 0.0))));
                        uint device* _S178 = (&kernelContext_1)->q_0+_S166;
                        uint device* _S179 = (&kernelContext_1)->q_0+_S165;
                        ln_0[3U] = fma(attnHi_0(*_S179), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 7U]), fma(attnLo_0(*_S179), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 7U]), fma(attnHi_0(*_S178), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 6U]), fma(attnLo_0(*_S178), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 6U]), 0.0))));
                        uint device* _S180 = (&kernelContext_1)->q_0+_S164;
                        uint device* _S181 = (&kernelContext_1)->q_0+_S163;
                        ln_0[4U] = fma(attnHi_0(*_S181), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 9U]), fma(attnLo_0(*_S181), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 9U]), fma(attnHi_0(*_S180), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 8U]), fma(attnLo_0(*_S180), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 8U]), 0.0))));
                        uint device* _S182 = (&kernelContext_1)->q_0+_S162;
                        uint device* _S183 = (&kernelContext_1)->q_0+_S161;
                        ln_0[5U] = fma(attnHi_0(*_S183), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 11U]), fma(attnLo_0(*_S183), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 11U]), fma(attnHi_0(*_S182), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 10U]), fma(attnLo_0(*_S182), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 10U]), 0.0))));
                        uint device* _S184 = (&kernelContext_1)->q_0+_S160;
                        uint device* _S185 = (&kernelContext_1)->q_0+_S159;
                        ln_0[6U] = fma(attnHi_0(*_S185), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 13U]), fma(attnLo_0(*_S185), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 13U]), fma(attnHi_0(*_S184), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 12U]), fma(attnLo_0(*_S184), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 12U]), 0.0))));
                        uint device* _S186 = (&kernelContext_1)->q_0+_S158;
                        uint device* _S187 = (&kernelContext_1)->q_0+_S157;
                        ln_0[7U] = fma(attnHi_0(*_S187), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 15U]), fma(attnLo_0(*_S187), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 15U]), fma(attnHi_0(*_S186), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 14U]), fma(attnLo_0(*_S186), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 14U]), 0.0))));
                        uint device* _S188 = (&kernelContext_1)->q_0+_S156;
                        uint device* _S189 = (&kernelContext_1)->q_0+_S155;
                        ln_0[8U] = fma(attnHi_0(*_S189), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 17U]), fma(attnLo_0(*_S189), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 17U]), fma(attnHi_0(*_S188), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 16U]), fma(attnLo_0(*_S188), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 16U]), 0.0))));
                        uint device* _S190 = (&kernelContext_1)->q_0+_S154;
                        uint device* _S191 = (&kernelContext_1)->q_0+_S153;
                        ln_0[9U] = fma(attnHi_0(*_S191), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 19U]), fma(attnLo_0(*_S191), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 19U]), fma(attnHi_0(*_S190), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 18U]), fma(attnLo_0(*_S190), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 18U]), 0.0))));
                        uint device* _S192 = (&kernelContext_1)->q_0+_S152;
                        uint device* _S193 = (&kernelContext_1)->q_0+_S151;
                        ln_0[10U] = fma(attnHi_0(*_S193), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 21U]), fma(attnLo_0(*_S193), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 21U]), fma(attnHi_0(*_S192), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 20U]), fma(attnLo_0(*_S192), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 20U]), 0.0))));
                        uint device* _S194 = (&kernelContext_1)->q_0+_S150;
                        uint device* _S195 = (&kernelContext_1)->q_0+_S149;
                        ln_0[11U] = fma(attnHi_0(*_S195), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 23U]), fma(attnLo_0(*_S195), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 23U]), fma(attnHi_0(*_S194), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 22U]), fma(attnLo_0(*_S194), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 22U]), 0.0))));
                        uint device* _S196 = (&kernelContext_1)->q_0+_S148;
                        uint device* _S197 = (&kernelContext_1)->q_0+_S147;
                        ln_0[12U] = fma(attnHi_0(*_S197), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 25U]), fma(attnLo_0(*_S197), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 25U]), fma(attnHi_0(*_S196), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 24U]), fma(attnLo_0(*_S196), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 24U]), 0.0))));
                        uint device* _S198 = (&kernelContext_1)->q_0+_S146;
                        uint device* _S199 = (&kernelContext_1)->q_0+_S145;
                        ln_0[13U] = fma(attnHi_0(*_S199), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 27U]), fma(attnLo_0(*_S199), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 27U]), fma(attnHi_0(*_S198), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 26U]), fma(attnLo_0(*_S198), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 26U]), 0.0))));
                        uint device* _S200 = (&kernelContext_1)->q_0+_S144;
                        uint device* _S201 = (&kernelContext_1)->q_0+_S143;
                        ln_0[14U] = fma(attnHi_0(*_S201), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 29U]), fma(attnLo_0(*_S201), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 29U]), fma(attnHi_0(*_S200), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 28U]), fma(attnLo_0(*_S200), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 28U]), 0.0))));
                        uint device* _S202 = (&kernelContext_1)->q_0+_S142;
                        uint device* _S203 = (&kernelContext_1)->q_0+_S141;
                        ln_0[15U] = fma(attnHi_0(*_S203), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 31U]), fma(attnLo_0(*_S203), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 31U]), fma(attnHi_0(*_S202), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 30U]), fma(attnLo_0(*_S202), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 30U]), 0.0))));
                        uint device* _S204 = (&kernelContext_1)->q_0+_S140;
                        uint device* _S205 = (&kernelContext_1)->q_0+_S139;
                        ln_0[16U] = fma(attnHi_0(*_S205), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 33U]), fma(attnLo_0(*_S205), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 33U]), fma(attnHi_0(*_S204), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 32U]), fma(attnLo_0(*_S204), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 32U]), 0.0))));
                        uint device* _S206 = (&kernelContext_1)->q_0+_S138;
                        uint device* _S207 = (&kernelContext_1)->q_0+_S137;
                        ln_0[17U] = fma(attnHi_0(*_S207), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 35U]), fma(attnLo_0(*_S207), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 35U]), fma(attnHi_0(*_S206), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 34U]), fma(attnLo_0(*_S206), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 34U]), 0.0))));
                        uint device* _S208 = (&kernelContext_1)->q_0+_S136;
                        uint device* _S209 = (&kernelContext_1)->q_0+_S135;
                        ln_0[18U] = fma(attnHi_0(*_S209), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 37U]), fma(attnLo_0(*_S209), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 37U]), fma(attnHi_0(*_S208), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 36U]), fma(attnLo_0(*_S208), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 36U]), 0.0))));
                        uint device* _S210 = (&kernelContext_1)->q_0+_S134;
                        uint device* _S211 = (&kernelContext_1)->q_0+_S133;
                        ln_0[19U] = fma(attnHi_0(*_S211), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 39U]), fma(attnLo_0(*_S211), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 39U]), fma(attnHi_0(*_S210), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 38U]), fma(attnLo_0(*_S210), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 38U]), 0.0))));
                        uint device* _S212 = (&kernelContext_1)->q_0+_S132;
                        uint device* _S213 = (&kernelContext_1)->q_0+_S131;
                        ln_0[20U] = fma(attnHi_0(*_S213), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 41U]), fma(attnLo_0(*_S213), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 41U]), fma(attnHi_0(*_S212), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 40U]), fma(attnLo_0(*_S212), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 40U]), 0.0))));
                        uint device* _S214 = (&kernelContext_1)->q_0+_S130;
                        uint device* _S215 = (&kernelContext_1)->q_0+_S129;
                        ln_0[21U] = fma(attnHi_0(*_S215), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 43U]), fma(attnLo_0(*_S215), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 43U]), fma(attnHi_0(*_S214), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 42U]), fma(attnLo_0(*_S214), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 42U]), 0.0))));
                        uint device* _S216 = (&kernelContext_1)->q_0+_S128;
                        uint device* _S217 = (&kernelContext_1)->q_0+_S127;
                        ln_0[22U] = fma(attnHi_0(*_S217), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 45U]), fma(attnLo_0(*_S217), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 45U]), fma(attnHi_0(*_S216), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 44U]), fma(attnLo_0(*_S216), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 44U]), 0.0))));
                        uint device* _S218 = (&kernelContext_1)->q_0+_S126;
                        uint device* _S219 = (&kernelContext_1)->q_0+_S125;
                        ln_0[23U] = fma(attnHi_0(*_S219), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 47U]), fma(attnLo_0(*_S219), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 47U]), fma(attnHi_0(*_S218), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 46U]), fma(attnLo_0(*_S218), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 46U]), 0.0))));
                        uint device* _S220 = (&kernelContext_1)->q_0+_S124;
                        uint device* _S221 = (&kernelContext_1)->q_0+_S123;
                        ln_0[24U] = fma(attnHi_0(*_S221), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 49U]), fma(attnLo_0(*_S221), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 49U]), fma(attnHi_0(*_S220), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 48U]), fma(attnLo_0(*_S220), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 48U]), 0.0))));
                        uint device* _S222 = (&kernelContext_1)->q_0+_S122;
                        uint device* _S223 = (&kernelContext_1)->q_0+_S121;
                        ln_0[25U] = fma(attnHi_0(*_S223), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 51U]), fma(attnLo_0(*_S223), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 51U]), fma(attnHi_0(*_S222), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 50U]), fma(attnLo_0(*_S222), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 50U]), 0.0))));
                        uint device* _S224 = (&kernelContext_1)->q_0+_S120;
                        uint device* _S225 = (&kernelContext_1)->q_0+_S119;
                        ln_0[26U] = fma(attnHi_0(*_S225), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 53U]), fma(attnLo_0(*_S225), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 53U]), fma(attnHi_0(*_S224), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 52U]), fma(attnLo_0(*_S224), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 52U]), 0.0))));
                        uint device* _S226 = (&kernelContext_1)->q_0+_S118;
                        uint device* _S227 = (&kernelContext_1)->q_0+_S117;
                        ln_0[27U] = fma(attnHi_0(*_S227), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 55U]), fma(attnLo_0(*_S227), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 55U]), fma(attnHi_0(*_S226), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 54U]), fma(attnLo_0(*_S226), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 54U]), 0.0))));
                        uint device* _S228 = (&kernelContext_1)->q_0+_S116;
                        uint device* _S229 = (&kernelContext_1)->q_0+_S115;
                        ln_0[28U] = fma(attnHi_0(*_S229), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 57U]), fma(attnLo_0(*_S229), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 57U]), fma(attnHi_0(*_S228), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 56U]), fma(attnLo_0(*_S228), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 56U]), 0.0))));
                        uint device* _S230 = (&kernelContext_1)->q_0+_S114;
                        uint device* _S231 = (&kernelContext_1)->q_0+_S113;
                        ln_0[29U] = fma(attnHi_0(*_S231), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 59U]), fma(attnLo_0(*_S231), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 59U]), fma(attnHi_0(*_S230), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 58U]), fma(attnLo_0(*_S230), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 58U]), 0.0))));
                        uint device* _S232 = (&kernelContext_1)->q_0+_S112;
                        uint device* _S233 = (&kernelContext_1)->q_0+_S111;
                        ln_0[30U] = fma(attnHi_0(*_S233), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 61U]), fma(attnLo_0(*_S233), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 61U]), fma(attnHi_0(*_S232), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 60U]), fma(attnLo_0(*_S232), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 60U]), 0.0))));
                        uint device* _S234 = (&kernelContext_1)->q_0+_S110;
                        uint device* _S235 = (&kernelContext_1)->q_0+_S109;
                        ln_0[31U] = fma(attnHi_0(*_S235), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 63U]), fma(attnLo_0(*_S235), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 63U]), fma(attnHi_0(*_S234), attnHi_0((*(&kernelContext_1)->ks_0)[_S172 + 62U]), fma(attnLo_0(*_S234), attnLo_0((*(&kernelContext_1)->ks_0)[_S172 + 62U]), 0.0))));
                        float _S236 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S237 = ln_0;
                        float _S238 = decode2Tree32_0(&_S237);
                        s_0 = _S236 * _S238;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S239 = simd_max(s_0);
                    float _S240 = max(m_0[0U], _S239);
                    if((m_0[0U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[0U] - _S240);
                    }
                    if(valid_0)
                    {
                        _S103 = attentionExp_0(s_0 - _S240);
                    }
                    else
                    {
                        _S103 = 0.0;
                    }
                    float _S241 = l_0[0U] * a_2;
                    thread array<float, int(4)> av_0;
                    av_0[0U] = acc_0[0U][0U] * a_2;
                    av_0[1U] = acc_0[0U][1U] * a_2;
                    av_0[2U] = acc_0[0U][2U] * a_2;
                    av_0[3U] = acc_0[0U][3U] * a_2;
                    j_0 = lo_0;
                    ll_0 = _S241;
                    for(;;)
                    {
                        if(j_0 < hi_0)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((_S103), ushort((int(j_0)))));
                        float _S242 = ll_0 + pj_0;
                        uint _S243 = j_0 * 65U + _S41;
                        uint w_2 = (*(&kernelContext_1)->vs_0)[_S243];
                        av_0[0U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S243]), av_0[0U]);
                        av_0[1U] = fma(pj_0, attnHi_0(w_2), av_0[1U]);
                        uint w_3 = (*(&kernelContext_1)->vs_0)[_S243 + 32U];
                        av_0[2U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S243 + 32U]), av_0[2U]);
                        av_0[3U] = fma(pj_0, attnHi_0(w_3), av_0[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S242;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S240;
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
                    uint _S244 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                    uint _S245 = decode2WindowStart_0((&kernelContext_1)->p_1, _S244);
                    uint _S246 = max(b_2, _S245);
                    uint _S247 = min(_S89, min(_S58, _S244));
                    if(_S246 >= _S247)
                    {
                        break;
                    }
                    uint lo_1 = _S246 - b_2;
                    uint hi_1 = _S247 - b_2;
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
                        uint _S248 = (head_2 * (&kernelContext_1)->p_1->queries_0 + row_3) * 64U;
                        uint _S249 = _S248 + 63U;
                        uint _S250 = _S248 + 62U;
                        uint _S251 = _S248 + 61U;
                        uint _S252 = _S248 + 60U;
                        uint _S253 = _S248 + 59U;
                        uint _S254 = _S248 + 58U;
                        uint _S255 = _S248 + 57U;
                        uint _S256 = _S248 + 56U;
                        uint _S257 = _S248 + 55U;
                        uint _S258 = _S248 + 54U;
                        uint _S259 = _S248 + 53U;
                        uint _S260 = _S248 + 52U;
                        uint _S261 = _S248 + 51U;
                        uint _S262 = _S248 + 50U;
                        uint _S263 = _S248 + 49U;
                        uint _S264 = _S248 + 48U;
                        uint _S265 = _S248 + 47U;
                        uint _S266 = _S248 + 46U;
                        uint _S267 = _S248 + 45U;
                        uint _S268 = _S248 + 44U;
                        uint _S269 = _S248 + 43U;
                        uint _S270 = _S248 + 42U;
                        uint _S271 = _S248 + 41U;
                        uint _S272 = _S248 + 40U;
                        uint _S273 = _S248 + 39U;
                        uint _S274 = _S248 + 38U;
                        uint _S275 = _S248 + 37U;
                        uint _S276 = _S248 + 36U;
                        uint _S277 = _S248 + 35U;
                        uint _S278 = _S248 + 34U;
                        uint _S279 = _S248 + 33U;
                        uint _S280 = _S248 + 32U;
                        uint _S281 = _S248 + 31U;
                        uint _S282 = _S248 + 30U;
                        uint _S283 = _S248 + 29U;
                        uint _S284 = _S248 + 28U;
                        uint _S285 = _S248 + 27U;
                        uint _S286 = _S248 + 26U;
                        uint _S287 = _S248 + 25U;
                        uint _S288 = _S248 + 24U;
                        uint _S289 = _S248 + 23U;
                        uint _S290 = _S248 + 22U;
                        uint _S291 = _S248 + 21U;
                        uint _S292 = _S248 + 20U;
                        uint _S293 = _S248 + 19U;
                        uint _S294 = _S248 + 18U;
                        uint _S295 = _S248 + 17U;
                        uint _S296 = _S248 + 16U;
                        uint _S297 = _S248 + 15U;
                        uint _S298 = _S248 + 14U;
                        uint _S299 = _S248 + 13U;
                        uint _S300 = _S248 + 12U;
                        uint _S301 = _S248 + 11U;
                        uint _S302 = _S248 + 10U;
                        uint _S303 = _S248 + 9U;
                        uint _S304 = _S248 + 8U;
                        uint _S305 = _S248 + 7U;
                        uint _S306 = _S248 + 6U;
                        uint _S307 = _S248 + 5U;
                        uint _S308 = _S248 + 4U;
                        uint _S309 = _S248 + 3U;
                        uint _S310 = _S248 + 2U;
                        uint device* _S311 = (&kernelContext_1)->q_0+_S248;
                        uint _S312 = _S41 * 65U;
                        uint device* _S313 = (&kernelContext_1)->q_0+(_S248 + 1U);
                        thread array<float, int(32)> ln_1;
                        ln_1[0U] = fma(attnHi_0(*_S313), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 1U]), fma(attnLo_0(*_S313), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 1U]), fma(attnHi_0(*_S311), attnHi_0((*(&kernelContext_1)->ks_0)[_S312]), fma(attnLo_0(*_S311), attnLo_0((*(&kernelContext_1)->ks_0)[_S312]), 0.0))));
                        uint device* _S314 = (&kernelContext_1)->q_0+_S310;
                        uint device* _S315 = (&kernelContext_1)->q_0+_S309;
                        ln_1[1U] = fma(attnHi_0(*_S315), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 3U]), fma(attnLo_0(*_S315), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 3U]), fma(attnHi_0(*_S314), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 2U]), fma(attnLo_0(*_S314), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 2U]), 0.0))));
                        uint device* _S316 = (&kernelContext_1)->q_0+_S308;
                        uint device* _S317 = (&kernelContext_1)->q_0+_S307;
                        ln_1[2U] = fma(attnHi_0(*_S317), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 5U]), fma(attnLo_0(*_S317), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 5U]), fma(attnHi_0(*_S316), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 4U]), fma(attnLo_0(*_S316), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 4U]), 0.0))));
                        uint device* _S318 = (&kernelContext_1)->q_0+_S306;
                        uint device* _S319 = (&kernelContext_1)->q_0+_S305;
                        ln_1[3U] = fma(attnHi_0(*_S319), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 7U]), fma(attnLo_0(*_S319), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 7U]), fma(attnHi_0(*_S318), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 6U]), fma(attnLo_0(*_S318), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 6U]), 0.0))));
                        uint device* _S320 = (&kernelContext_1)->q_0+_S304;
                        uint device* _S321 = (&kernelContext_1)->q_0+_S303;
                        ln_1[4U] = fma(attnHi_0(*_S321), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 9U]), fma(attnLo_0(*_S321), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 9U]), fma(attnHi_0(*_S320), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 8U]), fma(attnLo_0(*_S320), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 8U]), 0.0))));
                        uint device* _S322 = (&kernelContext_1)->q_0+_S302;
                        uint device* _S323 = (&kernelContext_1)->q_0+_S301;
                        ln_1[5U] = fma(attnHi_0(*_S323), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 11U]), fma(attnLo_0(*_S323), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 11U]), fma(attnHi_0(*_S322), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 10U]), fma(attnLo_0(*_S322), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 10U]), 0.0))));
                        uint device* _S324 = (&kernelContext_1)->q_0+_S300;
                        uint device* _S325 = (&kernelContext_1)->q_0+_S299;
                        ln_1[6U] = fma(attnHi_0(*_S325), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 13U]), fma(attnLo_0(*_S325), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 13U]), fma(attnHi_0(*_S324), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 12U]), fma(attnLo_0(*_S324), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 12U]), 0.0))));
                        uint device* _S326 = (&kernelContext_1)->q_0+_S298;
                        uint device* _S327 = (&kernelContext_1)->q_0+_S297;
                        ln_1[7U] = fma(attnHi_0(*_S327), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 15U]), fma(attnLo_0(*_S327), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 15U]), fma(attnHi_0(*_S326), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 14U]), fma(attnLo_0(*_S326), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 14U]), 0.0))));
                        uint device* _S328 = (&kernelContext_1)->q_0+_S296;
                        uint device* _S329 = (&kernelContext_1)->q_0+_S295;
                        ln_1[8U] = fma(attnHi_0(*_S329), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 17U]), fma(attnLo_0(*_S329), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 17U]), fma(attnHi_0(*_S328), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 16U]), fma(attnLo_0(*_S328), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 16U]), 0.0))));
                        uint device* _S330 = (&kernelContext_1)->q_0+_S294;
                        uint device* _S331 = (&kernelContext_1)->q_0+_S293;
                        ln_1[9U] = fma(attnHi_0(*_S331), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 19U]), fma(attnLo_0(*_S331), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 19U]), fma(attnHi_0(*_S330), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 18U]), fma(attnLo_0(*_S330), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 18U]), 0.0))));
                        uint device* _S332 = (&kernelContext_1)->q_0+_S292;
                        uint device* _S333 = (&kernelContext_1)->q_0+_S291;
                        ln_1[10U] = fma(attnHi_0(*_S333), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 21U]), fma(attnLo_0(*_S333), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 21U]), fma(attnHi_0(*_S332), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 20U]), fma(attnLo_0(*_S332), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 20U]), 0.0))));
                        uint device* _S334 = (&kernelContext_1)->q_0+_S290;
                        uint device* _S335 = (&kernelContext_1)->q_0+_S289;
                        ln_1[11U] = fma(attnHi_0(*_S335), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 23U]), fma(attnLo_0(*_S335), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 23U]), fma(attnHi_0(*_S334), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 22U]), fma(attnLo_0(*_S334), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 22U]), 0.0))));
                        uint device* _S336 = (&kernelContext_1)->q_0+_S288;
                        uint device* _S337 = (&kernelContext_1)->q_0+_S287;
                        ln_1[12U] = fma(attnHi_0(*_S337), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 25U]), fma(attnLo_0(*_S337), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 25U]), fma(attnHi_0(*_S336), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 24U]), fma(attnLo_0(*_S336), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 24U]), 0.0))));
                        uint device* _S338 = (&kernelContext_1)->q_0+_S286;
                        uint device* _S339 = (&kernelContext_1)->q_0+_S285;
                        ln_1[13U] = fma(attnHi_0(*_S339), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 27U]), fma(attnLo_0(*_S339), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 27U]), fma(attnHi_0(*_S338), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 26U]), fma(attnLo_0(*_S338), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 26U]), 0.0))));
                        uint device* _S340 = (&kernelContext_1)->q_0+_S284;
                        uint device* _S341 = (&kernelContext_1)->q_0+_S283;
                        ln_1[14U] = fma(attnHi_0(*_S341), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 29U]), fma(attnLo_0(*_S341), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 29U]), fma(attnHi_0(*_S340), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 28U]), fma(attnLo_0(*_S340), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 28U]), 0.0))));
                        uint device* _S342 = (&kernelContext_1)->q_0+_S282;
                        uint device* _S343 = (&kernelContext_1)->q_0+_S281;
                        ln_1[15U] = fma(attnHi_0(*_S343), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 31U]), fma(attnLo_0(*_S343), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 31U]), fma(attnHi_0(*_S342), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 30U]), fma(attnLo_0(*_S342), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 30U]), 0.0))));
                        uint device* _S344 = (&kernelContext_1)->q_0+_S280;
                        uint device* _S345 = (&kernelContext_1)->q_0+_S279;
                        ln_1[16U] = fma(attnHi_0(*_S345), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 33U]), fma(attnLo_0(*_S345), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 33U]), fma(attnHi_0(*_S344), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 32U]), fma(attnLo_0(*_S344), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 32U]), 0.0))));
                        uint device* _S346 = (&kernelContext_1)->q_0+_S278;
                        uint device* _S347 = (&kernelContext_1)->q_0+_S277;
                        ln_1[17U] = fma(attnHi_0(*_S347), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 35U]), fma(attnLo_0(*_S347), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 35U]), fma(attnHi_0(*_S346), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 34U]), fma(attnLo_0(*_S346), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 34U]), 0.0))));
                        uint device* _S348 = (&kernelContext_1)->q_0+_S276;
                        uint device* _S349 = (&kernelContext_1)->q_0+_S275;
                        ln_1[18U] = fma(attnHi_0(*_S349), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 37U]), fma(attnLo_0(*_S349), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 37U]), fma(attnHi_0(*_S348), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 36U]), fma(attnLo_0(*_S348), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 36U]), 0.0))));
                        uint device* _S350 = (&kernelContext_1)->q_0+_S274;
                        uint device* _S351 = (&kernelContext_1)->q_0+_S273;
                        ln_1[19U] = fma(attnHi_0(*_S351), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 39U]), fma(attnLo_0(*_S351), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 39U]), fma(attnHi_0(*_S350), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 38U]), fma(attnLo_0(*_S350), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 38U]), 0.0))));
                        uint device* _S352 = (&kernelContext_1)->q_0+_S272;
                        uint device* _S353 = (&kernelContext_1)->q_0+_S271;
                        ln_1[20U] = fma(attnHi_0(*_S353), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 41U]), fma(attnLo_0(*_S353), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 41U]), fma(attnHi_0(*_S352), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 40U]), fma(attnLo_0(*_S352), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 40U]), 0.0))));
                        uint device* _S354 = (&kernelContext_1)->q_0+_S270;
                        uint device* _S355 = (&kernelContext_1)->q_0+_S269;
                        ln_1[21U] = fma(attnHi_0(*_S355), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 43U]), fma(attnLo_0(*_S355), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 43U]), fma(attnHi_0(*_S354), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 42U]), fma(attnLo_0(*_S354), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 42U]), 0.0))));
                        uint device* _S356 = (&kernelContext_1)->q_0+_S268;
                        uint device* _S357 = (&kernelContext_1)->q_0+_S267;
                        ln_1[22U] = fma(attnHi_0(*_S357), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 45U]), fma(attnLo_0(*_S357), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 45U]), fma(attnHi_0(*_S356), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 44U]), fma(attnLo_0(*_S356), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 44U]), 0.0))));
                        uint device* _S358 = (&kernelContext_1)->q_0+_S266;
                        uint device* _S359 = (&kernelContext_1)->q_0+_S265;
                        ln_1[23U] = fma(attnHi_0(*_S359), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 47U]), fma(attnLo_0(*_S359), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 47U]), fma(attnHi_0(*_S358), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 46U]), fma(attnLo_0(*_S358), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 46U]), 0.0))));
                        uint device* _S360 = (&kernelContext_1)->q_0+_S264;
                        uint device* _S361 = (&kernelContext_1)->q_0+_S263;
                        ln_1[24U] = fma(attnHi_0(*_S361), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 49U]), fma(attnLo_0(*_S361), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 49U]), fma(attnHi_0(*_S360), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 48U]), fma(attnLo_0(*_S360), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 48U]), 0.0))));
                        uint device* _S362 = (&kernelContext_1)->q_0+_S262;
                        uint device* _S363 = (&kernelContext_1)->q_0+_S261;
                        ln_1[25U] = fma(attnHi_0(*_S363), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 51U]), fma(attnLo_0(*_S363), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 51U]), fma(attnHi_0(*_S362), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 50U]), fma(attnLo_0(*_S362), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 50U]), 0.0))));
                        uint device* _S364 = (&kernelContext_1)->q_0+_S260;
                        uint device* _S365 = (&kernelContext_1)->q_0+_S259;
                        ln_1[26U] = fma(attnHi_0(*_S365), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 53U]), fma(attnLo_0(*_S365), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 53U]), fma(attnHi_0(*_S364), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 52U]), fma(attnLo_0(*_S364), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 52U]), 0.0))));
                        uint device* _S366 = (&kernelContext_1)->q_0+_S258;
                        uint device* _S367 = (&kernelContext_1)->q_0+_S257;
                        ln_1[27U] = fma(attnHi_0(*_S367), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 55U]), fma(attnLo_0(*_S367), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 55U]), fma(attnHi_0(*_S366), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 54U]), fma(attnLo_0(*_S366), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 54U]), 0.0))));
                        uint device* _S368 = (&kernelContext_1)->q_0+_S256;
                        uint device* _S369 = (&kernelContext_1)->q_0+_S255;
                        ln_1[28U] = fma(attnHi_0(*_S369), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 57U]), fma(attnLo_0(*_S369), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 57U]), fma(attnHi_0(*_S368), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 56U]), fma(attnLo_0(*_S368), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 56U]), 0.0))));
                        uint device* _S370 = (&kernelContext_1)->q_0+_S254;
                        uint device* _S371 = (&kernelContext_1)->q_0+_S253;
                        ln_1[29U] = fma(attnHi_0(*_S371), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 59U]), fma(attnLo_0(*_S371), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 59U]), fma(attnHi_0(*_S370), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 58U]), fma(attnLo_0(*_S370), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 58U]), 0.0))));
                        uint device* _S372 = (&kernelContext_1)->q_0+_S252;
                        uint device* _S373 = (&kernelContext_1)->q_0+_S251;
                        ln_1[30U] = fma(attnHi_0(*_S373), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 61U]), fma(attnLo_0(*_S373), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 61U]), fma(attnHi_0(*_S372), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 60U]), fma(attnLo_0(*_S372), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 60U]), 0.0))));
                        uint device* _S374 = (&kernelContext_1)->q_0+_S250;
                        uint device* _S375 = (&kernelContext_1)->q_0+_S249;
                        ln_1[31U] = fma(attnHi_0(*_S375), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 63U]), fma(attnLo_0(*_S375), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 63U]), fma(attnHi_0(*_S374), attnHi_0((*(&kernelContext_1)->ks_0)[_S312 + 62U]), fma(attnLo_0(*_S374), attnLo_0((*(&kernelContext_1)->ks_0)[_S312 + 62U]), 0.0))));
                        float _S376 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S377 = ln_1;
                        float _S378 = decode2Tree32_0(&_S377);
                        s_0 = _S376 * _S378;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S379 = simd_max(s_0);
                    float _S380 = max(m_0[1U], _S379);
                    if((m_0[1U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[1U] - _S380);
                    }
                    if(valid_1)
                    {
                        _S103 = attentionExp_0(s_0 - _S380);
                    }
                    else
                    {
                        _S103 = 0.0;
                    }
                    float _S381 = l_0[1U] * a_2;
                    thread array<float, int(4)> av_1;
                    av_1[0U] = acc_0[1U][0U] * a_2;
                    av_1[1U] = acc_0[1U][1U] * a_2;
                    av_1[2U] = acc_0[1U][2U] * a_2;
                    av_1[3U] = acc_0[1U][3U] * a_2;
                    j_0 = lo_1;
                    ll_0 = _S381;
                    for(;;)
                    {
                        if(j_0 < hi_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((_S103), ushort((int(j_0)))));
                        float _S382 = ll_0 + pj_1;
                        uint _S383 = j_0 * 65U + _S41;
                        uint w_4 = (*(&kernelContext_1)->vs_0)[_S383];
                        av_1[0U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S383]), av_1[0U]);
                        av_1[1U] = fma(pj_1, attnHi_0(w_4), av_1[1U]);
                        uint w_5 = (*(&kernelContext_1)->vs_0)[_S383 + 32U];
                        av_1[2U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S383 + 32U]), av_1[2U]);
                        av_1[3U] = fma(pj_1, attnHi_0(w_5), av_1[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S382;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S380;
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
                    uint _S384 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                    uint _S385 = decode2WindowStart_0((&kernelContext_1)->p_1, _S384);
                    uint _S386 = max(b_2, _S385);
                    uint _S387 = min(_S89, min(_S58, _S384));
                    if(_S386 >= _S387)
                    {
                        break;
                    }
                    uint lo_2 = _S386 - b_2;
                    uint hi_2 = _S387 - b_2;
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
                        uint _S388 = (head_3 * (&kernelContext_1)->p_1->queries_0 + row_4) * 64U;
                        uint _S389 = _S388 + 63U;
                        uint _S390 = _S388 + 62U;
                        uint _S391 = _S388 + 61U;
                        uint _S392 = _S388 + 60U;
                        uint _S393 = _S388 + 59U;
                        uint _S394 = _S388 + 58U;
                        uint _S395 = _S388 + 57U;
                        uint _S396 = _S388 + 56U;
                        uint _S397 = _S388 + 55U;
                        uint _S398 = _S388 + 54U;
                        uint _S399 = _S388 + 53U;
                        uint _S400 = _S388 + 52U;
                        uint _S401 = _S388 + 51U;
                        uint _S402 = _S388 + 50U;
                        uint _S403 = _S388 + 49U;
                        uint _S404 = _S388 + 48U;
                        uint _S405 = _S388 + 47U;
                        uint _S406 = _S388 + 46U;
                        uint _S407 = _S388 + 45U;
                        uint _S408 = _S388 + 44U;
                        uint _S409 = _S388 + 43U;
                        uint _S410 = _S388 + 42U;
                        uint _S411 = _S388 + 41U;
                        uint _S412 = _S388 + 40U;
                        uint _S413 = _S388 + 39U;
                        uint _S414 = _S388 + 38U;
                        uint _S415 = _S388 + 37U;
                        uint _S416 = _S388 + 36U;
                        uint _S417 = _S388 + 35U;
                        uint _S418 = _S388 + 34U;
                        uint _S419 = _S388 + 33U;
                        uint _S420 = _S388 + 32U;
                        uint _S421 = _S388 + 31U;
                        uint _S422 = _S388 + 30U;
                        uint _S423 = _S388 + 29U;
                        uint _S424 = _S388 + 28U;
                        uint _S425 = _S388 + 27U;
                        uint _S426 = _S388 + 26U;
                        uint _S427 = _S388 + 25U;
                        uint _S428 = _S388 + 24U;
                        uint _S429 = _S388 + 23U;
                        uint _S430 = _S388 + 22U;
                        uint _S431 = _S388 + 21U;
                        uint _S432 = _S388 + 20U;
                        uint _S433 = _S388 + 19U;
                        uint _S434 = _S388 + 18U;
                        uint _S435 = _S388 + 17U;
                        uint _S436 = _S388 + 16U;
                        uint _S437 = _S388 + 15U;
                        uint _S438 = _S388 + 14U;
                        uint _S439 = _S388 + 13U;
                        uint _S440 = _S388 + 12U;
                        uint _S441 = _S388 + 11U;
                        uint _S442 = _S388 + 10U;
                        uint _S443 = _S388 + 9U;
                        uint _S444 = _S388 + 8U;
                        uint _S445 = _S388 + 7U;
                        uint _S446 = _S388 + 6U;
                        uint _S447 = _S388 + 5U;
                        uint _S448 = _S388 + 4U;
                        uint _S449 = _S388 + 3U;
                        uint _S450 = _S388 + 2U;
                        uint device* _S451 = (&kernelContext_1)->q_0+_S388;
                        uint _S452 = _S41 * 65U;
                        uint device* _S453 = (&kernelContext_1)->q_0+(_S388 + 1U);
                        thread array<float, int(32)> ln_2;
                        ln_2[0U] = fma(attnHi_0(*_S453), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 1U]), fma(attnLo_0(*_S453), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 1U]), fma(attnHi_0(*_S451), attnHi_0((*(&kernelContext_1)->ks_0)[_S452]), fma(attnLo_0(*_S451), attnLo_0((*(&kernelContext_1)->ks_0)[_S452]), 0.0))));
                        uint device* _S454 = (&kernelContext_1)->q_0+_S450;
                        uint device* _S455 = (&kernelContext_1)->q_0+_S449;
                        ln_2[1U] = fma(attnHi_0(*_S455), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 3U]), fma(attnLo_0(*_S455), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 3U]), fma(attnHi_0(*_S454), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 2U]), fma(attnLo_0(*_S454), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 2U]), 0.0))));
                        uint device* _S456 = (&kernelContext_1)->q_0+_S448;
                        uint device* _S457 = (&kernelContext_1)->q_0+_S447;
                        ln_2[2U] = fma(attnHi_0(*_S457), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 5U]), fma(attnLo_0(*_S457), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 5U]), fma(attnHi_0(*_S456), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 4U]), fma(attnLo_0(*_S456), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 4U]), 0.0))));
                        uint device* _S458 = (&kernelContext_1)->q_0+_S446;
                        uint device* _S459 = (&kernelContext_1)->q_0+_S445;
                        ln_2[3U] = fma(attnHi_0(*_S459), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 7U]), fma(attnLo_0(*_S459), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 7U]), fma(attnHi_0(*_S458), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 6U]), fma(attnLo_0(*_S458), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 6U]), 0.0))));
                        uint device* _S460 = (&kernelContext_1)->q_0+_S444;
                        uint device* _S461 = (&kernelContext_1)->q_0+_S443;
                        ln_2[4U] = fma(attnHi_0(*_S461), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 9U]), fma(attnLo_0(*_S461), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 9U]), fma(attnHi_0(*_S460), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 8U]), fma(attnLo_0(*_S460), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 8U]), 0.0))));
                        uint device* _S462 = (&kernelContext_1)->q_0+_S442;
                        uint device* _S463 = (&kernelContext_1)->q_0+_S441;
                        ln_2[5U] = fma(attnHi_0(*_S463), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 11U]), fma(attnLo_0(*_S463), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 11U]), fma(attnHi_0(*_S462), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 10U]), fma(attnLo_0(*_S462), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 10U]), 0.0))));
                        uint device* _S464 = (&kernelContext_1)->q_0+_S440;
                        uint device* _S465 = (&kernelContext_1)->q_0+_S439;
                        ln_2[6U] = fma(attnHi_0(*_S465), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 13U]), fma(attnLo_0(*_S465), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 13U]), fma(attnHi_0(*_S464), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 12U]), fma(attnLo_0(*_S464), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 12U]), 0.0))));
                        uint device* _S466 = (&kernelContext_1)->q_0+_S438;
                        uint device* _S467 = (&kernelContext_1)->q_0+_S437;
                        ln_2[7U] = fma(attnHi_0(*_S467), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 15U]), fma(attnLo_0(*_S467), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 15U]), fma(attnHi_0(*_S466), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 14U]), fma(attnLo_0(*_S466), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 14U]), 0.0))));
                        uint device* _S468 = (&kernelContext_1)->q_0+_S436;
                        uint device* _S469 = (&kernelContext_1)->q_0+_S435;
                        ln_2[8U] = fma(attnHi_0(*_S469), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 17U]), fma(attnLo_0(*_S469), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 17U]), fma(attnHi_0(*_S468), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 16U]), fma(attnLo_0(*_S468), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 16U]), 0.0))));
                        uint device* _S470 = (&kernelContext_1)->q_0+_S434;
                        uint device* _S471 = (&kernelContext_1)->q_0+_S433;
                        ln_2[9U] = fma(attnHi_0(*_S471), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 19U]), fma(attnLo_0(*_S471), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 19U]), fma(attnHi_0(*_S470), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 18U]), fma(attnLo_0(*_S470), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 18U]), 0.0))));
                        uint device* _S472 = (&kernelContext_1)->q_0+_S432;
                        uint device* _S473 = (&kernelContext_1)->q_0+_S431;
                        ln_2[10U] = fma(attnHi_0(*_S473), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 21U]), fma(attnLo_0(*_S473), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 21U]), fma(attnHi_0(*_S472), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 20U]), fma(attnLo_0(*_S472), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 20U]), 0.0))));
                        uint device* _S474 = (&kernelContext_1)->q_0+_S430;
                        uint device* _S475 = (&kernelContext_1)->q_0+_S429;
                        ln_2[11U] = fma(attnHi_0(*_S475), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 23U]), fma(attnLo_0(*_S475), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 23U]), fma(attnHi_0(*_S474), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 22U]), fma(attnLo_0(*_S474), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 22U]), 0.0))));
                        uint device* _S476 = (&kernelContext_1)->q_0+_S428;
                        uint device* _S477 = (&kernelContext_1)->q_0+_S427;
                        ln_2[12U] = fma(attnHi_0(*_S477), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 25U]), fma(attnLo_0(*_S477), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 25U]), fma(attnHi_0(*_S476), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 24U]), fma(attnLo_0(*_S476), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 24U]), 0.0))));
                        uint device* _S478 = (&kernelContext_1)->q_0+_S426;
                        uint device* _S479 = (&kernelContext_1)->q_0+_S425;
                        ln_2[13U] = fma(attnHi_0(*_S479), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 27U]), fma(attnLo_0(*_S479), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 27U]), fma(attnHi_0(*_S478), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 26U]), fma(attnLo_0(*_S478), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 26U]), 0.0))));
                        uint device* _S480 = (&kernelContext_1)->q_0+_S424;
                        uint device* _S481 = (&kernelContext_1)->q_0+_S423;
                        ln_2[14U] = fma(attnHi_0(*_S481), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 29U]), fma(attnLo_0(*_S481), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 29U]), fma(attnHi_0(*_S480), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 28U]), fma(attnLo_0(*_S480), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 28U]), 0.0))));
                        uint device* _S482 = (&kernelContext_1)->q_0+_S422;
                        uint device* _S483 = (&kernelContext_1)->q_0+_S421;
                        ln_2[15U] = fma(attnHi_0(*_S483), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 31U]), fma(attnLo_0(*_S483), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 31U]), fma(attnHi_0(*_S482), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 30U]), fma(attnLo_0(*_S482), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 30U]), 0.0))));
                        uint device* _S484 = (&kernelContext_1)->q_0+_S420;
                        uint device* _S485 = (&kernelContext_1)->q_0+_S419;
                        ln_2[16U] = fma(attnHi_0(*_S485), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 33U]), fma(attnLo_0(*_S485), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 33U]), fma(attnHi_0(*_S484), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 32U]), fma(attnLo_0(*_S484), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 32U]), 0.0))));
                        uint device* _S486 = (&kernelContext_1)->q_0+_S418;
                        uint device* _S487 = (&kernelContext_1)->q_0+_S417;
                        ln_2[17U] = fma(attnHi_0(*_S487), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 35U]), fma(attnLo_0(*_S487), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 35U]), fma(attnHi_0(*_S486), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 34U]), fma(attnLo_0(*_S486), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 34U]), 0.0))));
                        uint device* _S488 = (&kernelContext_1)->q_0+_S416;
                        uint device* _S489 = (&kernelContext_1)->q_0+_S415;
                        ln_2[18U] = fma(attnHi_0(*_S489), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 37U]), fma(attnLo_0(*_S489), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 37U]), fma(attnHi_0(*_S488), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 36U]), fma(attnLo_0(*_S488), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 36U]), 0.0))));
                        uint device* _S490 = (&kernelContext_1)->q_0+_S414;
                        uint device* _S491 = (&kernelContext_1)->q_0+_S413;
                        ln_2[19U] = fma(attnHi_0(*_S491), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 39U]), fma(attnLo_0(*_S491), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 39U]), fma(attnHi_0(*_S490), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 38U]), fma(attnLo_0(*_S490), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 38U]), 0.0))));
                        uint device* _S492 = (&kernelContext_1)->q_0+_S412;
                        uint device* _S493 = (&kernelContext_1)->q_0+_S411;
                        ln_2[20U] = fma(attnHi_0(*_S493), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 41U]), fma(attnLo_0(*_S493), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 41U]), fma(attnHi_0(*_S492), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 40U]), fma(attnLo_0(*_S492), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 40U]), 0.0))));
                        uint device* _S494 = (&kernelContext_1)->q_0+_S410;
                        uint device* _S495 = (&kernelContext_1)->q_0+_S409;
                        ln_2[21U] = fma(attnHi_0(*_S495), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 43U]), fma(attnLo_0(*_S495), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 43U]), fma(attnHi_0(*_S494), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 42U]), fma(attnLo_0(*_S494), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 42U]), 0.0))));
                        uint device* _S496 = (&kernelContext_1)->q_0+_S408;
                        uint device* _S497 = (&kernelContext_1)->q_0+_S407;
                        ln_2[22U] = fma(attnHi_0(*_S497), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 45U]), fma(attnLo_0(*_S497), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 45U]), fma(attnHi_0(*_S496), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 44U]), fma(attnLo_0(*_S496), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 44U]), 0.0))));
                        uint device* _S498 = (&kernelContext_1)->q_0+_S406;
                        uint device* _S499 = (&kernelContext_1)->q_0+_S405;
                        ln_2[23U] = fma(attnHi_0(*_S499), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 47U]), fma(attnLo_0(*_S499), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 47U]), fma(attnHi_0(*_S498), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 46U]), fma(attnLo_0(*_S498), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 46U]), 0.0))));
                        uint device* _S500 = (&kernelContext_1)->q_0+_S404;
                        uint device* _S501 = (&kernelContext_1)->q_0+_S403;
                        ln_2[24U] = fma(attnHi_0(*_S501), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 49U]), fma(attnLo_0(*_S501), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 49U]), fma(attnHi_0(*_S500), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 48U]), fma(attnLo_0(*_S500), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 48U]), 0.0))));
                        uint device* _S502 = (&kernelContext_1)->q_0+_S402;
                        uint device* _S503 = (&kernelContext_1)->q_0+_S401;
                        ln_2[25U] = fma(attnHi_0(*_S503), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 51U]), fma(attnLo_0(*_S503), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 51U]), fma(attnHi_0(*_S502), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 50U]), fma(attnLo_0(*_S502), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 50U]), 0.0))));
                        uint device* _S504 = (&kernelContext_1)->q_0+_S400;
                        uint device* _S505 = (&kernelContext_1)->q_0+_S399;
                        ln_2[26U] = fma(attnHi_0(*_S505), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 53U]), fma(attnLo_0(*_S505), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 53U]), fma(attnHi_0(*_S504), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 52U]), fma(attnLo_0(*_S504), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 52U]), 0.0))));
                        uint device* _S506 = (&kernelContext_1)->q_0+_S398;
                        uint device* _S507 = (&kernelContext_1)->q_0+_S397;
                        ln_2[27U] = fma(attnHi_0(*_S507), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 55U]), fma(attnLo_0(*_S507), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 55U]), fma(attnHi_0(*_S506), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 54U]), fma(attnLo_0(*_S506), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 54U]), 0.0))));
                        uint device* _S508 = (&kernelContext_1)->q_0+_S396;
                        uint device* _S509 = (&kernelContext_1)->q_0+_S395;
                        ln_2[28U] = fma(attnHi_0(*_S509), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 57U]), fma(attnLo_0(*_S509), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 57U]), fma(attnHi_0(*_S508), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 56U]), fma(attnLo_0(*_S508), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 56U]), 0.0))));
                        uint device* _S510 = (&kernelContext_1)->q_0+_S394;
                        uint device* _S511 = (&kernelContext_1)->q_0+_S393;
                        ln_2[29U] = fma(attnHi_0(*_S511), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 59U]), fma(attnLo_0(*_S511), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 59U]), fma(attnHi_0(*_S510), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 58U]), fma(attnLo_0(*_S510), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 58U]), 0.0))));
                        uint device* _S512 = (&kernelContext_1)->q_0+_S392;
                        uint device* _S513 = (&kernelContext_1)->q_0+_S391;
                        ln_2[30U] = fma(attnHi_0(*_S513), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 61U]), fma(attnLo_0(*_S513), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 61U]), fma(attnHi_0(*_S512), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 60U]), fma(attnLo_0(*_S512), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 60U]), 0.0))));
                        uint device* _S514 = (&kernelContext_1)->q_0+_S390;
                        uint device* _S515 = (&kernelContext_1)->q_0+_S389;
                        ln_2[31U] = fma(attnHi_0(*_S515), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 63U]), fma(attnLo_0(*_S515), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 63U]), fma(attnHi_0(*_S514), attnHi_0((*(&kernelContext_1)->ks_0)[_S452 + 62U]), fma(attnLo_0(*_S514), attnLo_0((*(&kernelContext_1)->ks_0)[_S452 + 62U]), 0.0))));
                        float _S516 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S517 = ln_2;
                        float _S518 = decode2Tree32_0(&_S517);
                        s_0 = _S516 * _S518;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S519 = simd_max(s_0);
                    float _S520 = max(m_0[2U], _S519);
                    if((m_0[2U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[2U] - _S520);
                    }
                    if(valid_2)
                    {
                        _S103 = attentionExp_0(s_0 - _S520);
                    }
                    else
                    {
                        _S103 = 0.0;
                    }
                    float _S521 = l_0[2U] * a_2;
                    thread array<float, int(4)> av_2;
                    av_2[0U] = acc_0[2U][0U] * a_2;
                    av_2[1U] = acc_0[2U][1U] * a_2;
                    av_2[2U] = acc_0[2U][2U] * a_2;
                    av_2[3U] = acc_0[2U][3U] * a_2;
                    j_0 = lo_2;
                    ll_0 = _S521;
                    for(;;)
                    {
                        if(j_0 < hi_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (simd_shuffle((_S103), ushort((int(j_0)))));
                        float _S522 = ll_0 + pj_2;
                        uint _S523 = j_0 * 65U + _S41;
                        uint w_6 = (*(&kernelContext_1)->vs_0)[_S523];
                        av_2[0U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S523]), av_2[0U]);
                        av_2[1U] = fma(pj_2, attnHi_0(w_6), av_2[1U]);
                        uint w_7 = (*(&kernelContext_1)->vs_0)[_S523 + 32U];
                        av_2[2U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S523 + 32U]), av_2[2U]);
                        av_2[3U] = fma(pj_2, attnHi_0(w_7), av_2[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S522;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S520;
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
                    uint _S524 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                    uint _S525 = decode2WindowStart_0((&kernelContext_1)->p_1, _S524);
                    uint _S526 = max(b_2, _S525);
                    uint _S527 = min(_S89, min(_S58, _S524));
                    if(_S526 >= _S527)
                    {
                        break;
                    }
                    uint lo_3 = _S526 - b_2;
                    uint hi_3 = _S527 - b_2;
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
                        uint _S528 = (head_4 * (&kernelContext_1)->p_1->queries_0 + row_5) * 64U;
                        uint _S529 = _S528 + 63U;
                        uint _S530 = _S528 + 62U;
                        uint _S531 = _S528 + 61U;
                        uint _S532 = _S528 + 60U;
                        uint _S533 = _S528 + 59U;
                        uint _S534 = _S528 + 58U;
                        uint _S535 = _S528 + 57U;
                        uint _S536 = _S528 + 56U;
                        uint _S537 = _S528 + 55U;
                        uint _S538 = _S528 + 54U;
                        uint _S539 = _S528 + 53U;
                        uint _S540 = _S528 + 52U;
                        uint _S541 = _S528 + 51U;
                        uint _S542 = _S528 + 50U;
                        uint _S543 = _S528 + 49U;
                        uint _S544 = _S528 + 48U;
                        uint _S545 = _S528 + 47U;
                        uint _S546 = _S528 + 46U;
                        uint _S547 = _S528 + 45U;
                        uint _S548 = _S528 + 44U;
                        uint _S549 = _S528 + 43U;
                        uint _S550 = _S528 + 42U;
                        uint _S551 = _S528 + 41U;
                        uint _S552 = _S528 + 40U;
                        uint _S553 = _S528 + 39U;
                        uint _S554 = _S528 + 38U;
                        uint _S555 = _S528 + 37U;
                        uint _S556 = _S528 + 36U;
                        uint _S557 = _S528 + 35U;
                        uint _S558 = _S528 + 34U;
                        uint _S559 = _S528 + 33U;
                        uint _S560 = _S528 + 32U;
                        uint _S561 = _S528 + 31U;
                        uint _S562 = _S528 + 30U;
                        uint _S563 = _S528 + 29U;
                        uint _S564 = _S528 + 28U;
                        uint _S565 = _S528 + 27U;
                        uint _S566 = _S528 + 26U;
                        uint _S567 = _S528 + 25U;
                        uint _S568 = _S528 + 24U;
                        uint _S569 = _S528 + 23U;
                        uint _S570 = _S528 + 22U;
                        uint _S571 = _S528 + 21U;
                        uint _S572 = _S528 + 20U;
                        uint _S573 = _S528 + 19U;
                        uint _S574 = _S528 + 18U;
                        uint _S575 = _S528 + 17U;
                        uint _S576 = _S528 + 16U;
                        uint _S577 = _S528 + 15U;
                        uint _S578 = _S528 + 14U;
                        uint _S579 = _S528 + 13U;
                        uint _S580 = _S528 + 12U;
                        uint _S581 = _S528 + 11U;
                        uint _S582 = _S528 + 10U;
                        uint _S583 = _S528 + 9U;
                        uint _S584 = _S528 + 8U;
                        uint _S585 = _S528 + 7U;
                        uint _S586 = _S528 + 6U;
                        uint _S587 = _S528 + 5U;
                        uint _S588 = _S528 + 4U;
                        uint _S589 = _S528 + 3U;
                        uint _S590 = _S528 + 2U;
                        uint device* _S591 = (&kernelContext_1)->q_0+_S528;
                        uint _S592 = _S41 * 65U;
                        uint device* _S593 = (&kernelContext_1)->q_0+(_S528 + 1U);
                        thread array<float, int(32)> ln_3;
                        ln_3[0U] = fma(attnHi_0(*_S593), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 1U]), fma(attnLo_0(*_S593), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 1U]), fma(attnHi_0(*_S591), attnHi_0((*(&kernelContext_1)->ks_0)[_S592]), fma(attnLo_0(*_S591), attnLo_0((*(&kernelContext_1)->ks_0)[_S592]), 0.0))));
                        uint device* _S594 = (&kernelContext_1)->q_0+_S590;
                        uint device* _S595 = (&kernelContext_1)->q_0+_S589;
                        ln_3[1U] = fma(attnHi_0(*_S595), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 3U]), fma(attnLo_0(*_S595), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 3U]), fma(attnHi_0(*_S594), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 2U]), fma(attnLo_0(*_S594), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 2U]), 0.0))));
                        uint device* _S596 = (&kernelContext_1)->q_0+_S588;
                        uint device* _S597 = (&kernelContext_1)->q_0+_S587;
                        ln_3[2U] = fma(attnHi_0(*_S597), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 5U]), fma(attnLo_0(*_S597), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 5U]), fma(attnHi_0(*_S596), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 4U]), fma(attnLo_0(*_S596), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 4U]), 0.0))));
                        uint device* _S598 = (&kernelContext_1)->q_0+_S586;
                        uint device* _S599 = (&kernelContext_1)->q_0+_S585;
                        ln_3[3U] = fma(attnHi_0(*_S599), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 7U]), fma(attnLo_0(*_S599), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 7U]), fma(attnHi_0(*_S598), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 6U]), fma(attnLo_0(*_S598), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 6U]), 0.0))));
                        uint device* _S600 = (&kernelContext_1)->q_0+_S584;
                        uint device* _S601 = (&kernelContext_1)->q_0+_S583;
                        ln_3[4U] = fma(attnHi_0(*_S601), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 9U]), fma(attnLo_0(*_S601), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 9U]), fma(attnHi_0(*_S600), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 8U]), fma(attnLo_0(*_S600), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 8U]), 0.0))));
                        uint device* _S602 = (&kernelContext_1)->q_0+_S582;
                        uint device* _S603 = (&kernelContext_1)->q_0+_S581;
                        ln_3[5U] = fma(attnHi_0(*_S603), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 11U]), fma(attnLo_0(*_S603), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 11U]), fma(attnHi_0(*_S602), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 10U]), fma(attnLo_0(*_S602), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 10U]), 0.0))));
                        uint device* _S604 = (&kernelContext_1)->q_0+_S580;
                        uint device* _S605 = (&kernelContext_1)->q_0+_S579;
                        ln_3[6U] = fma(attnHi_0(*_S605), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 13U]), fma(attnLo_0(*_S605), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 13U]), fma(attnHi_0(*_S604), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 12U]), fma(attnLo_0(*_S604), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 12U]), 0.0))));
                        uint device* _S606 = (&kernelContext_1)->q_0+_S578;
                        uint device* _S607 = (&kernelContext_1)->q_0+_S577;
                        ln_3[7U] = fma(attnHi_0(*_S607), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 15U]), fma(attnLo_0(*_S607), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 15U]), fma(attnHi_0(*_S606), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 14U]), fma(attnLo_0(*_S606), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 14U]), 0.0))));
                        uint device* _S608 = (&kernelContext_1)->q_0+_S576;
                        uint device* _S609 = (&kernelContext_1)->q_0+_S575;
                        ln_3[8U] = fma(attnHi_0(*_S609), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 17U]), fma(attnLo_0(*_S609), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 17U]), fma(attnHi_0(*_S608), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 16U]), fma(attnLo_0(*_S608), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 16U]), 0.0))));
                        uint device* _S610 = (&kernelContext_1)->q_0+_S574;
                        uint device* _S611 = (&kernelContext_1)->q_0+_S573;
                        ln_3[9U] = fma(attnHi_0(*_S611), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 19U]), fma(attnLo_0(*_S611), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 19U]), fma(attnHi_0(*_S610), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 18U]), fma(attnLo_0(*_S610), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 18U]), 0.0))));
                        uint device* _S612 = (&kernelContext_1)->q_0+_S572;
                        uint device* _S613 = (&kernelContext_1)->q_0+_S571;
                        ln_3[10U] = fma(attnHi_0(*_S613), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 21U]), fma(attnLo_0(*_S613), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 21U]), fma(attnHi_0(*_S612), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 20U]), fma(attnLo_0(*_S612), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 20U]), 0.0))));
                        uint device* _S614 = (&kernelContext_1)->q_0+_S570;
                        uint device* _S615 = (&kernelContext_1)->q_0+_S569;
                        ln_3[11U] = fma(attnHi_0(*_S615), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 23U]), fma(attnLo_0(*_S615), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 23U]), fma(attnHi_0(*_S614), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 22U]), fma(attnLo_0(*_S614), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 22U]), 0.0))));
                        uint device* _S616 = (&kernelContext_1)->q_0+_S568;
                        uint device* _S617 = (&kernelContext_1)->q_0+_S567;
                        ln_3[12U] = fma(attnHi_0(*_S617), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 25U]), fma(attnLo_0(*_S617), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 25U]), fma(attnHi_0(*_S616), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 24U]), fma(attnLo_0(*_S616), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 24U]), 0.0))));
                        uint device* _S618 = (&kernelContext_1)->q_0+_S566;
                        uint device* _S619 = (&kernelContext_1)->q_0+_S565;
                        ln_3[13U] = fma(attnHi_0(*_S619), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 27U]), fma(attnLo_0(*_S619), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 27U]), fma(attnHi_0(*_S618), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 26U]), fma(attnLo_0(*_S618), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 26U]), 0.0))));
                        uint device* _S620 = (&kernelContext_1)->q_0+_S564;
                        uint device* _S621 = (&kernelContext_1)->q_0+_S563;
                        ln_3[14U] = fma(attnHi_0(*_S621), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 29U]), fma(attnLo_0(*_S621), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 29U]), fma(attnHi_0(*_S620), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 28U]), fma(attnLo_0(*_S620), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 28U]), 0.0))));
                        uint device* _S622 = (&kernelContext_1)->q_0+_S562;
                        uint device* _S623 = (&kernelContext_1)->q_0+_S561;
                        ln_3[15U] = fma(attnHi_0(*_S623), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 31U]), fma(attnLo_0(*_S623), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 31U]), fma(attnHi_0(*_S622), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 30U]), fma(attnLo_0(*_S622), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 30U]), 0.0))));
                        uint device* _S624 = (&kernelContext_1)->q_0+_S560;
                        uint device* _S625 = (&kernelContext_1)->q_0+_S559;
                        ln_3[16U] = fma(attnHi_0(*_S625), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 33U]), fma(attnLo_0(*_S625), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 33U]), fma(attnHi_0(*_S624), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 32U]), fma(attnLo_0(*_S624), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 32U]), 0.0))));
                        uint device* _S626 = (&kernelContext_1)->q_0+_S558;
                        uint device* _S627 = (&kernelContext_1)->q_0+_S557;
                        ln_3[17U] = fma(attnHi_0(*_S627), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 35U]), fma(attnLo_0(*_S627), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 35U]), fma(attnHi_0(*_S626), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 34U]), fma(attnLo_0(*_S626), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 34U]), 0.0))));
                        uint device* _S628 = (&kernelContext_1)->q_0+_S556;
                        uint device* _S629 = (&kernelContext_1)->q_0+_S555;
                        ln_3[18U] = fma(attnHi_0(*_S629), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 37U]), fma(attnLo_0(*_S629), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 37U]), fma(attnHi_0(*_S628), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 36U]), fma(attnLo_0(*_S628), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 36U]), 0.0))));
                        uint device* _S630 = (&kernelContext_1)->q_0+_S554;
                        uint device* _S631 = (&kernelContext_1)->q_0+_S553;
                        ln_3[19U] = fma(attnHi_0(*_S631), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 39U]), fma(attnLo_0(*_S631), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 39U]), fma(attnHi_0(*_S630), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 38U]), fma(attnLo_0(*_S630), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 38U]), 0.0))));
                        uint device* _S632 = (&kernelContext_1)->q_0+_S552;
                        uint device* _S633 = (&kernelContext_1)->q_0+_S551;
                        ln_3[20U] = fma(attnHi_0(*_S633), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 41U]), fma(attnLo_0(*_S633), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 41U]), fma(attnHi_0(*_S632), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 40U]), fma(attnLo_0(*_S632), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 40U]), 0.0))));
                        uint device* _S634 = (&kernelContext_1)->q_0+_S550;
                        uint device* _S635 = (&kernelContext_1)->q_0+_S549;
                        ln_3[21U] = fma(attnHi_0(*_S635), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 43U]), fma(attnLo_0(*_S635), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 43U]), fma(attnHi_0(*_S634), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 42U]), fma(attnLo_0(*_S634), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 42U]), 0.0))));
                        uint device* _S636 = (&kernelContext_1)->q_0+_S548;
                        uint device* _S637 = (&kernelContext_1)->q_0+_S547;
                        ln_3[22U] = fma(attnHi_0(*_S637), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 45U]), fma(attnLo_0(*_S637), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 45U]), fma(attnHi_0(*_S636), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 44U]), fma(attnLo_0(*_S636), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 44U]), 0.0))));
                        uint device* _S638 = (&kernelContext_1)->q_0+_S546;
                        uint device* _S639 = (&kernelContext_1)->q_0+_S545;
                        ln_3[23U] = fma(attnHi_0(*_S639), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 47U]), fma(attnLo_0(*_S639), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 47U]), fma(attnHi_0(*_S638), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 46U]), fma(attnLo_0(*_S638), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 46U]), 0.0))));
                        uint device* _S640 = (&kernelContext_1)->q_0+_S544;
                        uint device* _S641 = (&kernelContext_1)->q_0+_S543;
                        ln_3[24U] = fma(attnHi_0(*_S641), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 49U]), fma(attnLo_0(*_S641), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 49U]), fma(attnHi_0(*_S640), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 48U]), fma(attnLo_0(*_S640), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 48U]), 0.0))));
                        uint device* _S642 = (&kernelContext_1)->q_0+_S542;
                        uint device* _S643 = (&kernelContext_1)->q_0+_S541;
                        ln_3[25U] = fma(attnHi_0(*_S643), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 51U]), fma(attnLo_0(*_S643), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 51U]), fma(attnHi_0(*_S642), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 50U]), fma(attnLo_0(*_S642), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 50U]), 0.0))));
                        uint device* _S644 = (&kernelContext_1)->q_0+_S540;
                        uint device* _S645 = (&kernelContext_1)->q_0+_S539;
                        ln_3[26U] = fma(attnHi_0(*_S645), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 53U]), fma(attnLo_0(*_S645), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 53U]), fma(attnHi_0(*_S644), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 52U]), fma(attnLo_0(*_S644), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 52U]), 0.0))));
                        uint device* _S646 = (&kernelContext_1)->q_0+_S538;
                        uint device* _S647 = (&kernelContext_1)->q_0+_S537;
                        ln_3[27U] = fma(attnHi_0(*_S647), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 55U]), fma(attnLo_0(*_S647), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 55U]), fma(attnHi_0(*_S646), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 54U]), fma(attnLo_0(*_S646), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 54U]), 0.0))));
                        uint device* _S648 = (&kernelContext_1)->q_0+_S536;
                        uint device* _S649 = (&kernelContext_1)->q_0+_S535;
                        ln_3[28U] = fma(attnHi_0(*_S649), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 57U]), fma(attnLo_0(*_S649), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 57U]), fma(attnHi_0(*_S648), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 56U]), fma(attnLo_0(*_S648), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 56U]), 0.0))));
                        uint device* _S650 = (&kernelContext_1)->q_0+_S534;
                        uint device* _S651 = (&kernelContext_1)->q_0+_S533;
                        ln_3[29U] = fma(attnHi_0(*_S651), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 59U]), fma(attnLo_0(*_S651), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 59U]), fma(attnHi_0(*_S650), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 58U]), fma(attnLo_0(*_S650), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 58U]), 0.0))));
                        uint device* _S652 = (&kernelContext_1)->q_0+_S532;
                        uint device* _S653 = (&kernelContext_1)->q_0+_S531;
                        ln_3[30U] = fma(attnHi_0(*_S653), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 61U]), fma(attnLo_0(*_S653), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 61U]), fma(attnHi_0(*_S652), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 60U]), fma(attnLo_0(*_S652), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 60U]), 0.0))));
                        uint device* _S654 = (&kernelContext_1)->q_0+_S530;
                        uint device* _S655 = (&kernelContext_1)->q_0+_S529;
                        ln_3[31U] = fma(attnHi_0(*_S655), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 63U]), fma(attnLo_0(*_S655), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 63U]), fma(attnHi_0(*_S654), attnHi_0((*(&kernelContext_1)->ks_0)[_S592 + 62U]), fma(attnLo_0(*_S654), attnLo_0((*(&kernelContext_1)->ks_0)[_S592 + 62U]), 0.0))));
                        float _S656 = (&kernelContext_1)->p_1->scale_0;
                        thread array<float, int(32)> _S657 = ln_3;
                        float _S658 = decode2Tree32_0(&_S657);
                        s_0 = _S656 * _S658;
                    }
                    else
                    {
                        s_0 = _S59;
                    }
                    float _S659 = simd_max(s_0);
                    float _S660 = max(m_0[3U], _S659);
                    if((m_0[3U]) == _S59)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[3U] - _S660);
                    }
                    if(valid_3)
                    {
                        _S103 = attentionExp_0(s_0 - _S660);
                    }
                    else
                    {
                        _S103 = 0.0;
                    }
                    float _S661 = l_0[3U] * a_2;
                    thread array<float, int(4)> av_3;
                    av_3[0U] = acc_0[3U][0U] * a_2;
                    av_3[1U] = acc_0[3U][1U] * a_2;
                    av_3[2U] = acc_0[3U][2U] * a_2;
                    av_3[3U] = acc_0[3U][3U] * a_2;
                    j_0 = lo_3;
                    ll_0 = _S661;
                    for(;;)
                    {
                        if(j_0 < hi_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((_S103), ushort((int(j_0)))));
                        float _S662 = ll_0 + pj_3;
                        uint _S663 = j_0 * 65U + _S41;
                        uint w_8 = (*(&kernelContext_1)->vs_0)[_S663];
                        av_3[0U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S663]), av_3[0U]);
                        av_3[1U] = fma(pj_3, attnHi_0(w_8), av_3[1U]);
                        uint w_9 = (*(&kernelContext_1)->vs_0)[_S663 + 32U];
                        av_3[2U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S663 + 32U]), av_3[2U]);
                        av_3[3U] = fma(pj_3, attnHi_0(w_9), av_3[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S662;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S660;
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
        b_2 = _S89;
    }
    uint _S664 = decode2AccBase_0((&kernelContext_1)->p_1);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(0U >= VPS_0)
                {
                    _S73 = true;
                }
                else
                {
                    _S73 = _S56;
                }
                if(_S73)
                {
                    break;
                }
                uint row_6 = (&kernelContext_1)->p_1->rowFirst_0 + _S51;
                uint head_5 = _S43 * hpk_0 + _S50;
                uint _S665 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 >= _S665)
                {
                    break;
                }
                uint _S666 = decode2Partial_0((&kernelContext_1)->p_1, row_6, head_5, part_1);
                if(_S41 == 0U)
                {
                    uint _S667 = 2U * _S666;
                    *((&kernelContext_1)->partials_0+_S667) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S667 + 1U)) = l_0[0U];
                }
                uint _S668 = _S664 + _S666 * 128U;
                uint _S669 = _S668 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S669) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S669 + 1U)) = acc_0[0U][1U];
                uint _S670 = _S668 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S670) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S670 + 1U)) = acc_0[0U][3U];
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
                    _S73 = true;
                }
                else
                {
                    _S73 = _S55;
                }
                if(_S73)
                {
                    break;
                }
                uint row_7 = (&kernelContext_1)->p_1->rowFirst_0 + _S49;
                uint head_6 = _S43 * hpk_0 + _S48;
                uint _S671 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 >= _S671)
                {
                    break;
                }
                uint _S672 = decode2Partial_0((&kernelContext_1)->p_1, row_7, head_6, part_1);
                if(_S41 == 0U)
                {
                    uint _S673 = 2U * _S672;
                    *((&kernelContext_1)->partials_0+_S673) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S673 + 1U)) = l_0[1U];
                }
                uint _S674 = _S664 + _S672 * 128U;
                uint _S675 = _S674 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S675) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S675 + 1U)) = acc_0[1U][1U];
                uint _S676 = _S674 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S676) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S676 + 1U)) = acc_0[1U][3U];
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
                    _S73 = true;
                }
                else
                {
                    _S73 = _S54;
                }
                if(_S73)
                {
                    break;
                }
                uint row_8 = (&kernelContext_1)->p_1->rowFirst_0 + _S47;
                uint head_7 = _S43 * hpk_0 + _S46;
                uint _S677 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 >= _S677)
                {
                    break;
                }
                uint _S678 = decode2Partial_0((&kernelContext_1)->p_1, row_8, head_7, part_1);
                if(_S41 == 0U)
                {
                    uint _S679 = 2U * _S678;
                    *((&kernelContext_1)->partials_0+_S679) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S679 + 1U)) = l_0[2U];
                }
                uint _S680 = _S664 + _S678 * 128U;
                uint _S681 = _S680 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S681) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S681 + 1U)) = acc_0[2U][1U];
                uint _S682 = _S680 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S682) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S682 + 1U)) = acc_0[2U][3U];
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
                    _S73 = true;
                }
                else
                {
                    _S73 = _S53;
                }
                if(_S73)
                {
                    break;
                }
                uint row_9 = (&kernelContext_1)->p_1->rowFirst_0 + _S45;
                uint head_8 = _S43 * hpk_0 + _S44;
                uint _S683 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 >= _S683)
                {
                    break;
                }
                uint _S684 = decode2Partial_0((&kernelContext_1)->p_1, row_9, head_8, part_1);
                if(_S41 == 0U)
                {
                    uint _S685 = 2U * _S684;
                    *((&kernelContext_1)->partials_0+_S685) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S685 + 1U)) = l_0[3U];
                }
                uint _S686 = _S664 + _S684 * 128U;
                uint _S687 = _S686 + 2U * _S41;
                *((&kernelContext_1)->partials_0+_S687) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S687 + 1U)) = acc_0[3U][1U];
                uint _S688 = _S686 + 2U * (_S41 + 32U);
                *((&kernelContext_1)->partials_0+_S688) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S688 + 1U)) = acc_0[3U][3U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

