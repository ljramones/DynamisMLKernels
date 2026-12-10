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

float combineLanes_0(float a0_0, float a1_0, float a2_0, float a3_0, float a4_0, float a5_0, float a6_0, float a7_0)
{
    return a0_0 + a4_0 + (a2_0 + a6_0) + (a1_0 + a5_0 + (a3_0 + a7_0));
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
    uint _S12 = t_0 % 32U;
    uint _S13 = t_0 / 32U * VPS_0;
    uint vi_0 = _S13 + 3U;
    uint vi_1 = _S13 + 2U;
    uint vi_2 = _S13 + 1U;
    uint part_1 = group_0.x;
    uint _S14 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S15 = vi_0 % hpk_0;
    uint _S16 = vi_0 / hpk_0;
    uint _S17 = vi_1 % hpk_0;
    uint _S18 = vi_1 / hpk_0;
    uint _S19 = vi_2 % hpk_0;
    uint _S20 = vi_2 / hpk_0;
    uint _S21 = _S13 % hpk_0;
    uint _S22 = _S13 / hpk_0;
    uint _S23 = (&kernelContext_1)->p_1->rowCount_0 * hpk_0;
    bool _S24 = vi_0 >= _S23;
    bool _S25 = vi_1 >= _S23;
    bool _S26 = vi_2 >= _S23;
    bool _S27 = _S13 >= _S23;
    uint start_0 = part_1 * (&kernelContext_1)->p_1->partSize_0;
    uint _S28 = decode2Keys_0((&kernelContext_1)->p_1, (&kernelContext_1)->p_1->rowFirst_0 + (&kernelContext_1)->p_1->rowCount_0 - 1U);
    if(start_0 >= _S28)
    {
        return;
    }
    uint _S29 = min(start_0 + (&kernelContext_1)->p_1->partSize_0, _S28);
    float _S30 = (as_type<float>((4286578688U)));
    thread array<float, int(4)> m_0;
    thread array<float, int(4)> l_0;
    thread array<array<float, int(4)>, int(4)> acc_0;
    m_0[0U] = _S30;
    l_0[0U] = 0.0;
    acc_0[0U][0U] = 0.0;
    acc_0[0U][1U] = 0.0;
    acc_0[0U][2U] = 0.0;
    acc_0[0U][3U] = 0.0;
    m_0[1U] = _S30;
    l_0[1U] = 0.0;
    acc_0[1U][0U] = 0.0;
    acc_0[1U][1U] = 0.0;
    acc_0[1U][2U] = 0.0;
    acc_0[1U][3U] = 0.0;
    m_0[2U] = _S30;
    l_0[2U] = 0.0;
    acc_0[2U][0U] = 0.0;
    acc_0[2U][1U] = 0.0;
    acc_0[2U][2U] = 0.0;
    acc_0[2U][3U] = 0.0;
    m_0[3U] = _S30;
    l_0[3U] = 0.0;
    acc_0[3U][0U] = 0.0;
    acc_0[3U][1U] = 0.0;
    acc_0[3U][2U] = 0.0;
    acc_0[3U][3U] = 0.0;
    thread array<uint4, int(4)> pk_0;
    thread array<uint4, int(4)> pv_0;
    uint _S31 = min(32U, _S29 - start_0) * 16U;
    if(t_0 < _S31)
    {
        uint _S32 = t_0 % 16U;
        uint _S33 = kvWord4_0(_S14, start_0 + t_0 / 16U, _S32, &kernelContext_1);
        pk_0[0U] = *((&kernelContext_1)->k_0+_S33);
        uint _S34 = kvWord4_0(_S14, start_0 + t_0 / 16U, _S32, &kernelContext_1);
        pv_0[0U] = *((&kernelContext_1)->v_0+_S34);
    }
    uint idx_0 = t_0 + 128U;
    if(idx_0 < _S31)
    {
        uint _S35 = idx_0 % 16U;
        uint _S36 = kvWord4_0(_S14, start_0 + idx_0 / 16U, _S35, &kernelContext_1);
        pk_0[1U] = *((&kernelContext_1)->k_0+_S36);
        uint _S37 = kvWord4_0(_S14, start_0 + idx_0 / 16U, _S35, &kernelContext_1);
        pv_0[1U] = *((&kernelContext_1)->v_0+_S37);
    }
    uint idx_1 = t_0 + 256U;
    if(idx_1 < _S31)
    {
        uint _S38 = idx_1 % 16U;
        uint _S39 = kvWord4_0(_S14, start_0 + idx_1 / 16U, _S38, &kernelContext_1);
        pk_0[2U] = *((&kernelContext_1)->k_0+_S39);
        uint _S40 = kvWord4_0(_S14, start_0 + idx_1 / 16U, _S38, &kernelContext_1);
        pv_0[2U] = *((&kernelContext_1)->v_0+_S40);
    }
    uint idx_2 = t_0 + 384U;
    if(idx_2 < _S31)
    {
        uint _S41 = idx_2 % 16U;
        uint _S42 = kvWord4_0(_S14, start_0 + idx_2 / 16U, _S41, &kernelContext_1);
        pk_0[3U] = *((&kernelContext_1)->k_0+_S42);
        uint _S43 = kvWord4_0(_S14, start_0 + idx_2 / 16U, _S41, &kernelContext_1);
        pv_0[3U] = *((&kernelContext_1)->v_0+_S43);
    }
    bool _S44;
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S29)
        {
        }
        else
        {
            break;
        }
        uint _S45 = _S29 - b_2;
        uint _S46 = min(32U, _S45);
        uint _S47 = _S46 * 16U;
        if(t_0 < _S47)
        {
            uint base_0 = t_0 / 16U * 65U + 4U * (t_0 % 16U);
            (*(&kernelContext_1)->ks_0)[base_0] = pk_0[0U].x;
            uint _S48 = base_0 + 1U;
            (*(&kernelContext_1)->ks_0)[_S48] = pk_0[0U].y;
            uint _S49 = base_0 + 2U;
            (*(&kernelContext_1)->ks_0)[_S49] = pk_0[0U].z;
            uint _S50 = base_0 + 3U;
            (*(&kernelContext_1)->ks_0)[_S50] = pk_0[0U].w;
            (*(&kernelContext_1)->vs_0)[base_0] = pv_0[0U].x;
            (*(&kernelContext_1)->vs_0)[_S48] = pv_0[0U].y;
            (*(&kernelContext_1)->vs_0)[_S49] = pv_0[0U].z;
            (*(&kernelContext_1)->vs_0)[_S50] = pv_0[0U].w;
        }
        if(idx_0 < _S47)
        {
            uint base_1 = idx_0 / 16U * 65U + 4U * (idx_0 % 16U);
            (*(&kernelContext_1)->ks_0)[base_1] = pk_0[1U].x;
            uint _S51 = base_1 + 1U;
            (*(&kernelContext_1)->ks_0)[_S51] = pk_0[1U].y;
            uint _S52 = base_1 + 2U;
            (*(&kernelContext_1)->ks_0)[_S52] = pk_0[1U].z;
            uint _S53 = base_1 + 3U;
            (*(&kernelContext_1)->ks_0)[_S53] = pk_0[1U].w;
            (*(&kernelContext_1)->vs_0)[base_1] = pv_0[1U].x;
            (*(&kernelContext_1)->vs_0)[_S51] = pv_0[1U].y;
            (*(&kernelContext_1)->vs_0)[_S52] = pv_0[1U].z;
            (*(&kernelContext_1)->vs_0)[_S53] = pv_0[1U].w;
        }
        if(idx_1 < _S47)
        {
            uint base_2 = idx_1 / 16U * 65U + 4U * (idx_1 % 16U);
            (*(&kernelContext_1)->ks_0)[base_2] = pk_0[2U].x;
            uint _S54 = base_2 + 1U;
            (*(&kernelContext_1)->ks_0)[_S54] = pk_0[2U].y;
            uint _S55 = base_2 + 2U;
            (*(&kernelContext_1)->ks_0)[_S55] = pk_0[2U].z;
            uint _S56 = base_2 + 3U;
            (*(&kernelContext_1)->ks_0)[_S56] = pk_0[2U].w;
            (*(&kernelContext_1)->vs_0)[base_2] = pv_0[2U].x;
            (*(&kernelContext_1)->vs_0)[_S54] = pv_0[2U].y;
            (*(&kernelContext_1)->vs_0)[_S55] = pv_0[2U].z;
            (*(&kernelContext_1)->vs_0)[_S56] = pv_0[2U].w;
        }
        if(idx_2 < _S47)
        {
            uint base_3 = idx_2 / 16U * 65U + 4U * (idx_2 % 16U);
            (*(&kernelContext_1)->ks_0)[base_3] = pk_0[3U].x;
            uint _S57 = base_3 + 1U;
            (*(&kernelContext_1)->ks_0)[_S57] = pk_0[3U].y;
            uint _S58 = base_3 + 2U;
            (*(&kernelContext_1)->ks_0)[_S58] = pk_0[3U].z;
            uint _S59 = base_3 + 3U;
            (*(&kernelContext_1)->ks_0)[_S59] = pk_0[3U].w;
            (*(&kernelContext_1)->vs_0)[base_3] = pv_0[3U].x;
            (*(&kernelContext_1)->vs_0)[_S57] = pv_0[3U].y;
            (*(&kernelContext_1)->vs_0)[_S58] = pv_0[3U].z;
            (*(&kernelContext_1)->vs_0)[_S59] = pv_0[3U].w;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint _S60 = b_2 + 32U;
        if(_S60 < _S29)
        {
            uint _S61 = min(32U, _S45 - 32U) * 16U;
            if(t_0 < _S61)
            {
                uint _S62 = t_0 % 16U;
                uint _S63 = kvWord4_0(_S14, _S60 + t_0 / 16U, _S62, &kernelContext_1);
                pk_0[0U] = *((&kernelContext_1)->k_0+_S63);
                uint _S64 = kvWord4_0(_S14, _S60 + t_0 / 16U, _S62, &kernelContext_1);
                pv_0[0U] = *((&kernelContext_1)->v_0+_S64);
            }
            if(idx_0 < _S61)
            {
                uint _S65 = idx_0 % 16U;
                uint _S66 = kvWord4_0(_S14, _S60 + idx_0 / 16U, _S65, &kernelContext_1);
                pk_0[1U] = *((&kernelContext_1)->k_0+_S66);
                uint _S67 = kvWord4_0(_S14, _S60 + idx_0 / 16U, _S65, &kernelContext_1);
                pv_0[1U] = *((&kernelContext_1)->v_0+_S67);
            }
            if(idx_1 < _S61)
            {
                uint _S68 = idx_1 % 16U;
                uint _S69 = kvWord4_0(_S14, _S60 + idx_1 / 16U, _S68, &kernelContext_1);
                pk_0[2U] = *((&kernelContext_1)->k_0+_S69);
                uint _S70 = kvWord4_0(_S14, _S60 + idx_1 / 16U, _S68, &kernelContext_1);
                pv_0[2U] = *((&kernelContext_1)->v_0+_S70);
            }
            if(idx_2 < _S61)
            {
                uint _S71 = idx_2 % 16U;
                uint _S72 = kvWord4_0(_S14, _S60 + idx_2 / 16U, _S71, &kernelContext_1);
                pk_0[3U] = *((&kernelContext_1)->k_0+_S72);
                uint _S73 = kvWord4_0(_S14, _S60 + idx_2 / 16U, _S71, &kernelContext_1);
                pv_0[3U] = *((&kernelContext_1)->v_0+_S73);
            }
        }
        for(;;)
        {
            float ll_0;
            float _S74;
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
                        _S44 = true;
                    }
                    else
                    {
                        _S44 = _S27;
                    }
                    if(_S44)
                    {
                        break;
                    }
                    uint row_2 = (&kernelContext_1)->p_1->rowFirst_0 + _S22;
                    uint head_1 = _S14 * hpk_0 + _S21;
                    uint _S75 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
                    uint _S76 = decode2WindowStart_0((&kernelContext_1)->p_1, _S75);
                    uint _S77 = max(b_2, _S76);
                    uint _S78 = min(_S60, min(_S29, _S75));
                    if(_S77 >= _S78)
                    {
                        break;
                    }
                    uint lo_0 = _S77 - b_2;
                    uint hi_0 = _S78 - b_2;
                    if(_S12 >= lo_0)
                    {
                        valid_0 = _S12 < hi_0;
                    }
                    else
                    {
                        valid_0 = false;
                    }
                    if(valid_0)
                    {
                        thread array<float, int(8)> ln_0;
                        ln_0[0U] = 0.0;
                        ln_0[1U] = 0.0;
                        ln_0[2U] = 0.0;
                        ln_0[3U] = 0.0;
                        ln_0[4U] = 0.0;
                        ln_0[5U] = 0.0;
                        ln_0[6U] = 0.0;
                        ln_0[7U] = 0.0;
                        uint _S79 = (head_1 * (&kernelContext_1)->p_1->queries_0 + row_2) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S80 = _S79 + j_0;
                            uint _S81 = _S80 + 3U;
                            uint _S82 = _S80 + 2U;
                            uint _S83 = _S80 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S84 = (&kernelContext_1)->q_0+_S80;
                            uint _S85 = _S12 * 65U + j_0;
                            uint kw_0 = (*(&kernelContext_1)->ks_0)[_S85];
                            ln_0[0U] = fma(attnLo_0(*_S84), attnLo_0((*(&kernelContext_1)->ks_0)[_S85]), ln_0[0U]);
                            ln_0[1U] = fma(attnHi_0(*_S84), attnHi_0(kw_0), ln_0[1U]);
                            uint device* _S86 = (&kernelContext_1)->q_0+_S83;
                            uint kw_1 = (*(&kernelContext_1)->ks_0)[_S85 + 1U];
                            ln_0[2U] = fma(attnLo_0(*_S86), attnLo_0((*(&kernelContext_1)->ks_0)[_S85 + 1U]), ln_0[2U]);
                            ln_0[3U] = fma(attnHi_0(*_S86), attnHi_0(kw_1), ln_0[3U]);
                            uint device* _S87 = (&kernelContext_1)->q_0+_S82;
                            uint kw_2 = (*(&kernelContext_1)->ks_0)[_S85 + 2U];
                            ln_0[4U] = fma(attnLo_0(*_S87), attnLo_0((*(&kernelContext_1)->ks_0)[_S85 + 2U]), ln_0[4U]);
                            ln_0[5U] = fma(attnHi_0(*_S87), attnHi_0(kw_2), ln_0[5U]);
                            uint device* _S88 = (&kernelContext_1)->q_0+_S81;
                            uint kw_3 = (*(&kernelContext_1)->ks_0)[_S85 + 3U];
                            ln_0[6U] = fma(attnLo_0(*_S88), attnLo_0((*(&kernelContext_1)->ks_0)[_S85 + 3U]), ln_0[6U]);
                            ln_0[7U] = fma(attnHi_0(*_S88), attnHi_0(kw_3), ln_0[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_0[int(0)], ln_0[int(1)], ln_0[int(2)], ln_0[int(3)], ln_0[int(4)], ln_0[int(5)], ln_0[int(6)], ln_0[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S89 = simd_max(s_0);
                    float _S90 = max(m_0[0U], _S89);
                    if((m_0[0U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[0U] - _S90);
                    }
                    if(valid_0)
                    {
                        _S74 = attentionExp_0(s_0 - _S90);
                    }
                    else
                    {
                        _S74 = 0.0;
                    }
                    float _S91 = l_0[0U] * a_2;
                    thread array<float, int(4)> av_0;
                    av_0[0U] = acc_0[0U][0U] * a_2;
                    av_0[1U] = acc_0[0U][1U] * a_2;
                    av_0[2U] = acc_0[0U][2U] * a_2;
                    av_0[3U] = acc_0[0U][3U] * a_2;
                    j_0 = lo_0;
                    ll_0 = _S91;
                    for(;;)
                    {
                        if(j_0 < hi_0)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_0 = (simd_shuffle((_S74), ushort((int(j_0)))));
                        float _S92 = ll_0 + pj_0;
                        uint _S93 = j_0 * 65U + _S12;
                        uint w_2 = (*(&kernelContext_1)->vs_0)[_S93];
                        av_0[0U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S93]), av_0[0U]);
                        av_0[1U] = fma(pj_0, attnHi_0(w_2), av_0[1U]);
                        uint w_3 = (*(&kernelContext_1)->vs_0)[_S93 + 32U];
                        av_0[2U] = fma(pj_0, attnLo_0((*(&kernelContext_1)->vs_0)[_S93 + 32U]), av_0[2U]);
                        av_0[3U] = fma(pj_0, attnHi_0(w_3), av_0[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S92;
                    }
                    l_0[0U] = ll_0;
                    m_0[0U] = _S90;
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
                        valid_0 = _S26;
                    }
                    if(valid_0)
                    {
                        break;
                    }
                    uint row_3 = (&kernelContext_1)->p_1->rowFirst_0 + _S20;
                    uint head_2 = _S14 * hpk_0 + _S19;
                    uint _S94 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                    uint _S95 = decode2WindowStart_0((&kernelContext_1)->p_1, _S94);
                    uint _S96 = max(b_2, _S95);
                    uint _S97 = min(_S60, min(_S29, _S94));
                    if(_S96 >= _S97)
                    {
                        break;
                    }
                    uint lo_1 = _S96 - b_2;
                    uint hi_1 = _S97 - b_2;
                    if(_S12 >= lo_1)
                    {
                        valid_1 = _S12 < hi_1;
                    }
                    else
                    {
                        valid_1 = false;
                    }
                    if(valid_1)
                    {
                        thread array<float, int(8)> ln_1;
                        ln_1[0U] = 0.0;
                        ln_1[1U] = 0.0;
                        ln_1[2U] = 0.0;
                        ln_1[3U] = 0.0;
                        ln_1[4U] = 0.0;
                        ln_1[5U] = 0.0;
                        ln_1[6U] = 0.0;
                        ln_1[7U] = 0.0;
                        uint _S98 = (head_2 * (&kernelContext_1)->p_1->queries_0 + row_3) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S99 = _S98 + j_0;
                            uint _S100 = _S99 + 3U;
                            uint _S101 = _S99 + 2U;
                            uint _S102 = _S99 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S103 = (&kernelContext_1)->q_0+_S99;
                            uint _S104 = _S12 * 65U + j_0;
                            uint kw_4 = (*(&kernelContext_1)->ks_0)[_S104];
                            ln_1[0U] = fma(attnLo_0(*_S103), attnLo_0((*(&kernelContext_1)->ks_0)[_S104]), ln_1[0U]);
                            ln_1[1U] = fma(attnHi_0(*_S103), attnHi_0(kw_4), ln_1[1U]);
                            uint device* _S105 = (&kernelContext_1)->q_0+_S102;
                            uint kw_5 = (*(&kernelContext_1)->ks_0)[_S104 + 1U];
                            ln_1[2U] = fma(attnLo_0(*_S105), attnLo_0((*(&kernelContext_1)->ks_0)[_S104 + 1U]), ln_1[2U]);
                            ln_1[3U] = fma(attnHi_0(*_S105), attnHi_0(kw_5), ln_1[3U]);
                            uint device* _S106 = (&kernelContext_1)->q_0+_S101;
                            uint kw_6 = (*(&kernelContext_1)->ks_0)[_S104 + 2U];
                            ln_1[4U] = fma(attnLo_0(*_S106), attnLo_0((*(&kernelContext_1)->ks_0)[_S104 + 2U]), ln_1[4U]);
                            ln_1[5U] = fma(attnHi_0(*_S106), attnHi_0(kw_6), ln_1[5U]);
                            uint device* _S107 = (&kernelContext_1)->q_0+_S100;
                            uint kw_7 = (*(&kernelContext_1)->ks_0)[_S104 + 3U];
                            ln_1[6U] = fma(attnLo_0(*_S107), attnLo_0((*(&kernelContext_1)->ks_0)[_S104 + 3U]), ln_1[6U]);
                            ln_1[7U] = fma(attnHi_0(*_S107), attnHi_0(kw_7), ln_1[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_1[int(0)], ln_1[int(1)], ln_1[int(2)], ln_1[int(3)], ln_1[int(4)], ln_1[int(5)], ln_1[int(6)], ln_1[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S108 = simd_max(s_0);
                    float _S109 = max(m_0[1U], _S108);
                    if((m_0[1U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[1U] - _S109);
                    }
                    if(valid_1)
                    {
                        _S74 = attentionExp_0(s_0 - _S109);
                    }
                    else
                    {
                        _S74 = 0.0;
                    }
                    float _S110 = l_0[1U] * a_2;
                    thread array<float, int(4)> av_1;
                    av_1[0U] = acc_0[1U][0U] * a_2;
                    av_1[1U] = acc_0[1U][1U] * a_2;
                    av_1[2U] = acc_0[1U][2U] * a_2;
                    av_1[3U] = acc_0[1U][3U] * a_2;
                    j_0 = lo_1;
                    ll_0 = _S110;
                    for(;;)
                    {
                        if(j_0 < hi_1)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_1 = (simd_shuffle((_S74), ushort((int(j_0)))));
                        float _S111 = ll_0 + pj_1;
                        uint _S112 = j_0 * 65U + _S12;
                        uint w_4 = (*(&kernelContext_1)->vs_0)[_S112];
                        av_1[0U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S112]), av_1[0U]);
                        av_1[1U] = fma(pj_1, attnHi_0(w_4), av_1[1U]);
                        uint w_5 = (*(&kernelContext_1)->vs_0)[_S112 + 32U];
                        av_1[2U] = fma(pj_1, attnLo_0((*(&kernelContext_1)->vs_0)[_S112 + 32U]), av_1[2U]);
                        av_1[3U] = fma(pj_1, attnHi_0(w_5), av_1[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S111;
                    }
                    l_0[1U] = ll_0;
                    m_0[1U] = _S109;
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
                        valid_1 = _S25;
                    }
                    if(valid_1)
                    {
                        break;
                    }
                    uint row_4 = (&kernelContext_1)->p_1->rowFirst_0 + _S18;
                    uint head_3 = _S14 * hpk_0 + _S17;
                    uint _S113 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                    uint _S114 = decode2WindowStart_0((&kernelContext_1)->p_1, _S113);
                    uint _S115 = max(b_2, _S114);
                    uint _S116 = min(_S60, min(_S29, _S113));
                    if(_S115 >= _S116)
                    {
                        break;
                    }
                    uint lo_2 = _S115 - b_2;
                    uint hi_2 = _S116 - b_2;
                    if(_S12 >= lo_2)
                    {
                        valid_2 = _S12 < hi_2;
                    }
                    else
                    {
                        valid_2 = false;
                    }
                    if(valid_2)
                    {
                        thread array<float, int(8)> ln_2;
                        ln_2[0U] = 0.0;
                        ln_2[1U] = 0.0;
                        ln_2[2U] = 0.0;
                        ln_2[3U] = 0.0;
                        ln_2[4U] = 0.0;
                        ln_2[5U] = 0.0;
                        ln_2[6U] = 0.0;
                        ln_2[7U] = 0.0;
                        uint _S117 = (head_3 * (&kernelContext_1)->p_1->queries_0 + row_4) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S118 = _S117 + j_0;
                            uint _S119 = _S118 + 3U;
                            uint _S120 = _S118 + 2U;
                            uint _S121 = _S118 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S122 = (&kernelContext_1)->q_0+_S118;
                            uint _S123 = _S12 * 65U + j_0;
                            uint kw_8 = (*(&kernelContext_1)->ks_0)[_S123];
                            ln_2[0U] = fma(attnLo_0(*_S122), attnLo_0((*(&kernelContext_1)->ks_0)[_S123]), ln_2[0U]);
                            ln_2[1U] = fma(attnHi_0(*_S122), attnHi_0(kw_8), ln_2[1U]);
                            uint device* _S124 = (&kernelContext_1)->q_0+_S121;
                            uint kw_9 = (*(&kernelContext_1)->ks_0)[_S123 + 1U];
                            ln_2[2U] = fma(attnLo_0(*_S124), attnLo_0((*(&kernelContext_1)->ks_0)[_S123 + 1U]), ln_2[2U]);
                            ln_2[3U] = fma(attnHi_0(*_S124), attnHi_0(kw_9), ln_2[3U]);
                            uint device* _S125 = (&kernelContext_1)->q_0+_S120;
                            uint kw_10 = (*(&kernelContext_1)->ks_0)[_S123 + 2U];
                            ln_2[4U] = fma(attnLo_0(*_S125), attnLo_0((*(&kernelContext_1)->ks_0)[_S123 + 2U]), ln_2[4U]);
                            ln_2[5U] = fma(attnHi_0(*_S125), attnHi_0(kw_10), ln_2[5U]);
                            uint device* _S126 = (&kernelContext_1)->q_0+_S119;
                            uint kw_11 = (*(&kernelContext_1)->ks_0)[_S123 + 3U];
                            ln_2[6U] = fma(attnLo_0(*_S126), attnLo_0((*(&kernelContext_1)->ks_0)[_S123 + 3U]), ln_2[6U]);
                            ln_2[7U] = fma(attnHi_0(*_S126), attnHi_0(kw_11), ln_2[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_2[int(0)], ln_2[int(1)], ln_2[int(2)], ln_2[int(3)], ln_2[int(4)], ln_2[int(5)], ln_2[int(6)], ln_2[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S127 = simd_max(s_0);
                    float _S128 = max(m_0[2U], _S127);
                    if((m_0[2U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[2U] - _S128);
                    }
                    if(valid_2)
                    {
                        _S74 = attentionExp_0(s_0 - _S128);
                    }
                    else
                    {
                        _S74 = 0.0;
                    }
                    float _S129 = l_0[2U] * a_2;
                    thread array<float, int(4)> av_2;
                    av_2[0U] = acc_0[2U][0U] * a_2;
                    av_2[1U] = acc_0[2U][1U] * a_2;
                    av_2[2U] = acc_0[2U][2U] * a_2;
                    av_2[3U] = acc_0[2U][3U] * a_2;
                    j_0 = lo_2;
                    ll_0 = _S129;
                    for(;;)
                    {
                        if(j_0 < hi_2)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_2 = (simd_shuffle((_S74), ushort((int(j_0)))));
                        float _S130 = ll_0 + pj_2;
                        uint _S131 = j_0 * 65U + _S12;
                        uint w_6 = (*(&kernelContext_1)->vs_0)[_S131];
                        av_2[0U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S131]), av_2[0U]);
                        av_2[1U] = fma(pj_2, attnHi_0(w_6), av_2[1U]);
                        uint w_7 = (*(&kernelContext_1)->vs_0)[_S131 + 32U];
                        av_2[2U] = fma(pj_2, attnLo_0((*(&kernelContext_1)->vs_0)[_S131 + 32U]), av_2[2U]);
                        av_2[3U] = fma(pj_2, attnHi_0(w_7), av_2[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S130;
                    }
                    l_0[2U] = ll_0;
                    m_0[2U] = _S128;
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
                        valid_2 = _S24;
                    }
                    if(valid_2)
                    {
                        break;
                    }
                    uint row_5 = (&kernelContext_1)->p_1->rowFirst_0 + _S16;
                    uint head_4 = _S14 * hpk_0 + _S15;
                    uint _S132 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                    uint _S133 = decode2WindowStart_0((&kernelContext_1)->p_1, _S132);
                    uint _S134 = max(b_2, _S133);
                    uint _S135 = min(_S60, min(_S29, _S132));
                    if(_S134 >= _S135)
                    {
                        break;
                    }
                    uint lo_3 = _S134 - b_2;
                    uint hi_3 = _S135 - b_2;
                    bool valid_3;
                    if(_S12 >= lo_3)
                    {
                        valid_3 = _S12 < hi_3;
                    }
                    else
                    {
                        valid_3 = false;
                    }
                    if(valid_3)
                    {
                        thread array<float, int(8)> ln_3;
                        ln_3[0U] = 0.0;
                        ln_3[1U] = 0.0;
                        ln_3[2U] = 0.0;
                        ln_3[3U] = 0.0;
                        ln_3[4U] = 0.0;
                        ln_3[5U] = 0.0;
                        ln_3[6U] = 0.0;
                        ln_3[7U] = 0.0;
                        uint _S136 = (head_4 * (&kernelContext_1)->p_1->queries_0 + row_5) * 64U;
                        j_0 = 0U;
                        for(;;)
                        {
                            uint _S137 = _S136 + j_0;
                            uint _S138 = _S137 + 3U;
                            uint _S139 = _S137 + 2U;
                            uint _S140 = _S137 + 1U;
                            if(j_0 < 64U)
                            {
                            }
                            else
                            {
                                break;
                            }
                            uint device* _S141 = (&kernelContext_1)->q_0+_S137;
                            uint _S142 = _S12 * 65U + j_0;
                            uint kw_12 = (*(&kernelContext_1)->ks_0)[_S142];
                            ln_3[0U] = fma(attnLo_0(*_S141), attnLo_0((*(&kernelContext_1)->ks_0)[_S142]), ln_3[0U]);
                            ln_3[1U] = fma(attnHi_0(*_S141), attnHi_0(kw_12), ln_3[1U]);
                            uint device* _S143 = (&kernelContext_1)->q_0+_S140;
                            uint kw_13 = (*(&kernelContext_1)->ks_0)[_S142 + 1U];
                            ln_3[2U] = fma(attnLo_0(*_S143), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 1U]), ln_3[2U]);
                            ln_3[3U] = fma(attnHi_0(*_S143), attnHi_0(kw_13), ln_3[3U]);
                            uint device* _S144 = (&kernelContext_1)->q_0+_S139;
                            uint kw_14 = (*(&kernelContext_1)->ks_0)[_S142 + 2U];
                            ln_3[4U] = fma(attnLo_0(*_S144), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 2U]), ln_3[4U]);
                            ln_3[5U] = fma(attnHi_0(*_S144), attnHi_0(kw_14), ln_3[5U]);
                            uint device* _S145 = (&kernelContext_1)->q_0+_S138;
                            uint kw_15 = (*(&kernelContext_1)->ks_0)[_S142 + 3U];
                            ln_3[6U] = fma(attnLo_0(*_S145), attnLo_0((*(&kernelContext_1)->ks_0)[_S142 + 3U]), ln_3[6U]);
                            ln_3[7U] = fma(attnHi_0(*_S145), attnHi_0(kw_15), ln_3[7U]);
                            j_0 = j_0 + 4U;
                        }
                        s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(ln_3[int(0)], ln_3[int(1)], ln_3[int(2)], ln_3[int(3)], ln_3[int(4)], ln_3[int(5)], ln_3[int(6)], ln_3[int(7)]);
                    }
                    else
                    {
                        s_0 = _S30;
                    }
                    float _S146 = simd_max(s_0);
                    float _S147 = max(m_0[3U], _S146);
                    if((m_0[3U]) == _S30)
                    {
                        a_2 = 0.0;
                    }
                    else
                    {
                        a_2 = attentionExp_0(m_0[3U] - _S147);
                    }
                    if(valid_3)
                    {
                        _S74 = attentionExp_0(s_0 - _S147);
                    }
                    else
                    {
                        _S74 = 0.0;
                    }
                    float _S148 = l_0[3U] * a_2;
                    thread array<float, int(4)> av_3;
                    av_3[0U] = acc_0[3U][0U] * a_2;
                    av_3[1U] = acc_0[3U][1U] * a_2;
                    av_3[2U] = acc_0[3U][2U] * a_2;
                    av_3[3U] = acc_0[3U][3U] * a_2;
                    j_0 = lo_3;
                    ll_0 = _S148;
                    for(;;)
                    {
                        if(j_0 < hi_3)
                        {
                        }
                        else
                        {
                            break;
                        }
                        float pj_3 = (simd_shuffle((_S74), ushort((int(j_0)))));
                        float _S149 = ll_0 + pj_3;
                        uint _S150 = j_0 * 65U + _S12;
                        uint w_8 = (*(&kernelContext_1)->vs_0)[_S150];
                        av_3[0U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S150]), av_3[0U]);
                        av_3[1U] = fma(pj_3, attnHi_0(w_8), av_3[1U]);
                        uint w_9 = (*(&kernelContext_1)->vs_0)[_S150 + 32U];
                        av_3[2U] = fma(pj_3, attnLo_0((*(&kernelContext_1)->vs_0)[_S150 + 32U]), av_3[2U]);
                        av_3[3U] = fma(pj_3, attnHi_0(w_9), av_3[3U]);
                        j_0 = j_0 + 1U;
                        ll_0 = _S149;
                    }
                    l_0[3U] = ll_0;
                    m_0[3U] = _S147;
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
        b_2 = _S60;
    }
    uint _S151 = decode2AccBase_0((&kernelContext_1)->p_1);
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(0U >= VPS_0)
                {
                    _S44 = true;
                }
                else
                {
                    _S44 = _S27;
                }
                if(_S44)
                {
                    break;
                }
                uint row_6 = (&kernelContext_1)->p_1->rowFirst_0 + _S22;
                uint head_5 = _S14 * hpk_0 + _S21;
                uint _S152 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 >= _S152)
                {
                    break;
                }
                uint _S153 = decode2Partial_0((&kernelContext_1)->p_1, row_6, head_5, part_1);
                if(_S12 == 0U)
                {
                    uint _S154 = 2U * _S153;
                    *((&kernelContext_1)->partials_0+_S154) = m_0[0U];
                    *((&kernelContext_1)->partials_0+(_S154 + 1U)) = l_0[0U];
                }
                uint _S155 = _S151 + _S153 * 128U;
                uint _S156 = _S155 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S156) = acc_0[0U][0U];
                *((&kernelContext_1)->partials_0+(_S156 + 1U)) = acc_0[0U][1U];
                uint _S157 = _S155 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S157) = acc_0[0U][2U];
                *((&kernelContext_1)->partials_0+(_S157 + 1U)) = acc_0[0U][3U];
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
                    _S44 = true;
                }
                else
                {
                    _S44 = _S26;
                }
                if(_S44)
                {
                    break;
                }
                uint row_7 = (&kernelContext_1)->p_1->rowFirst_0 + _S20;
                uint head_6 = _S14 * hpk_0 + _S19;
                uint _S158 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 >= _S158)
                {
                    break;
                }
                uint _S159 = decode2Partial_0((&kernelContext_1)->p_1, row_7, head_6, part_1);
                if(_S12 == 0U)
                {
                    uint _S160 = 2U * _S159;
                    *((&kernelContext_1)->partials_0+_S160) = m_0[1U];
                    *((&kernelContext_1)->partials_0+(_S160 + 1U)) = l_0[1U];
                }
                uint _S161 = _S151 + _S159 * 128U;
                uint _S162 = _S161 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S162) = acc_0[1U][0U];
                *((&kernelContext_1)->partials_0+(_S162 + 1U)) = acc_0[1U][1U];
                uint _S163 = _S161 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S163) = acc_0[1U][2U];
                *((&kernelContext_1)->partials_0+(_S163 + 1U)) = acc_0[1U][3U];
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
                    _S44 = true;
                }
                else
                {
                    _S44 = _S25;
                }
                if(_S44)
                {
                    break;
                }
                uint row_8 = (&kernelContext_1)->p_1->rowFirst_0 + _S18;
                uint head_7 = _S14 * hpk_0 + _S17;
                uint _S164 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 >= _S164)
                {
                    break;
                }
                uint _S165 = decode2Partial_0((&kernelContext_1)->p_1, row_8, head_7, part_1);
                if(_S12 == 0U)
                {
                    uint _S166 = 2U * _S165;
                    *((&kernelContext_1)->partials_0+_S166) = m_0[2U];
                    *((&kernelContext_1)->partials_0+(_S166 + 1U)) = l_0[2U];
                }
                uint _S167 = _S151 + _S165 * 128U;
                uint _S168 = _S167 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S168) = acc_0[2U][0U];
                *((&kernelContext_1)->partials_0+(_S168 + 1U)) = acc_0[2U][1U];
                uint _S169 = _S167 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S169) = acc_0[2U][2U];
                *((&kernelContext_1)->partials_0+(_S169 + 1U)) = acc_0[2U][3U];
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
                    _S44 = true;
                }
                else
                {
                    _S44 = _S24;
                }
                if(_S44)
                {
                    break;
                }
                uint row_9 = (&kernelContext_1)->p_1->rowFirst_0 + _S16;
                uint head_8 = _S14 * hpk_0 + _S15;
                uint _S170 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 >= _S170)
                {
                    break;
                }
                uint _S171 = decode2Partial_0((&kernelContext_1)->p_1, row_9, head_8, part_1);
                if(_S12 == 0U)
                {
                    uint _S172 = 2U * _S171;
                    *((&kernelContext_1)->partials_0+_S172) = m_0[3U];
                    *((&kernelContext_1)->partials_0+(_S172 + 1U)) = l_0[3U];
                }
                uint _S173 = _S151 + _S171 * 128U;
                uint _S174 = _S173 + 2U * _S12;
                *((&kernelContext_1)->partials_0+_S174) = acc_0[3U][0U];
                *((&kernelContext_1)->partials_0+(_S174 + 1U)) = acc_0[3U][1U];
                uint _S175 = _S173 + 2U * (_S12 + 32U);
                *((&kernelContext_1)->partials_0+_S175) = acc_0[3U][2U];
                *((&kernelContext_1)->partials_0+(_S175 + 1U)) = acc_0[3U][3U];
                break;
            }
            break;
        }
        break;
    }
    return;
}

