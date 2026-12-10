#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_VTIER_0 [[function_constant(0)]];
constant uint VTIER_0 = is_function_constant_defined(fc_VTIER_0) ? fc_VTIER_0 : 16U;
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
    uint device* q_0;
    uint device* table_0;
    uint device* k_0;
    uint device* v_0;
    float device* partials_0;
    array<uint, int(2048)> threadgroup* qs_0;
    array<float, int(16)> threadgroup* vm_0;
    array<float, int(16)> threadgroup* vl_0;
    array<uint, int(4096)> threadgroup* kvs_0;
    array<uint, int(16)> threadgroup* vlo_0;
    array<uint, int(16)> threadgroup* vhi_0;
    array<float, int(512)> threadgroup* ss_0;
    array<float, int(16)> threadgroup* va_0;
};

uint kvWord_0(uint kvHead_0, uint key_0, uint pr_0, KernelContext_0 thread* kernelContext_0)
{
    uint _S1 = key_0 / kernelContext_0->p_1->pageSize_0;
    uint _S2 = (*(kernelContext_0->table_0+_S1) * kernelContext_0->p_1->kvHeads_0 + kvHead_0) * kernelContext_0->p_1->pageSize_0;
    uint _S3 = key_0 % kernelContext_0->p_1->pageSize_0;
    return (_S2 + _S3) * 128U + pr_0;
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

[[kernel]] void attn_decode2_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    uint _S12;
    uint _S13;
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_1 = p_5;
    (&kernelContext_1)->q_0 = q_1;
    (&kernelContext_1)->table_0 = table_1;
    (&kernelContext_1)->k_0 = k_2;
    (&kernelContext_1)->v_0 = v_1;
    (&kernelContext_1)->partials_0 = partials_1;
    threadgroup array<uint, int(2048)> qs_1;
    (&kernelContext_1)->qs_0 = &qs_1;
    threadgroup array<float, int(16)> vm_1;
    (&kernelContext_1)->vm_0 = &vm_1;
    threadgroup array<float, int(16)> vl_1;
    (&kernelContext_1)->vl_0 = &vl_1;
    threadgroup array<uint, int(4096)> kvs_1;
    (&kernelContext_1)->kvs_0 = &kvs_1;
    threadgroup array<uint, int(16)> vlo_1;
    (&kernelContext_1)->vlo_0 = &vlo_1;
    threadgroup array<uint, int(16)> vhi_1;
    (&kernelContext_1)->vhi_0 = &vhi_1;
    threadgroup array<float, int(512)> ss_1;
    (&kernelContext_1)->ss_0 = &ss_1;
    threadgroup array<float, int(16)> va_1;
    (&kernelContext_1)->va_0 = &va_1;
    uint t_0 = local_0.x;
    uint part_1 = group_0.x;
    uint kvHead_1 = group_0.y;
    uint hpk_0 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S14 = min((&kernelContext_1)->p_1->rowCount_0 * hpk_0, VTIER_0);
    uint start_0 = part_1 * (&kernelContext_1)->p_1->partSize_0;
    uint _S15 = decode2Keys_0((&kernelContext_1)->p_1, (&kernelContext_1)->p_1->rowFirst_0 + (&kernelContext_1)->p_1->rowCount_0 - 1U);
    if(start_0 >= _S15)
    {
        return;
    }
    uint _S16 = min(start_0 + (&kernelContext_1)->p_1->partSize_0, _S15);
    uint w_2 = t_0;
    for(;;)
    {
        if(w_2 < (_S14 * 128U))
        {
        }
        else
        {
            break;
        }
        uint vi_0 = w_2 / 128U;
        uint pr_1 = w_2 % 128U;
        uint _S17 = kvHead_1 * hpk_0;
        uint _S18 = vi_0 % hpk_0;
        uint head_1 = _S17 + _S18;
        uint _S19 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S20 = vi_0 / hpk_0;
        (*(&kernelContext_1)->qs_0)[w_2] = *((&kernelContext_1)->q_0+((head_1 * (&kernelContext_1)->p_1->queries_0 + (_S19 + _S20)) * 128U + pr_1));
        w_2 = w_2 + 128U;
    }
    if(t_0 < 16U)
    {
        (*(&kernelContext_1)->vm_0)[t_0] = (as_type<float>((4286578688U)));
        (*(&kernelContext_1)->vl_0)[t_0] = 0.0;
    }
    thread array<float, int(32)> acc_0;
    acc_0[0U] = 0.0;
    acc_0[1U] = 0.0;
    acc_0[2U] = 0.0;
    acc_0[3U] = 0.0;
    acc_0[4U] = 0.0;
    acc_0[5U] = 0.0;
    acc_0[6U] = 0.0;
    acc_0[7U] = 0.0;
    acc_0[8U] = 0.0;
    acc_0[9U] = 0.0;
    acc_0[10U] = 0.0;
    acc_0[11U] = 0.0;
    acc_0[12U] = 0.0;
    acc_0[13U] = 0.0;
    acc_0[14U] = 0.0;
    acc_0[15U] = 0.0;
    acc_0[16U] = 0.0;
    acc_0[17U] = 0.0;
    acc_0[18U] = 0.0;
    acc_0[19U] = 0.0;
    acc_0[20U] = 0.0;
    acc_0[21U] = 0.0;
    acc_0[22U] = 0.0;
    acc_0[23U] = 0.0;
    acc_0[24U] = 0.0;
    acc_0[25U] = 0.0;
    acc_0[26U] = 0.0;
    acc_0[27U] = 0.0;
    acc_0[28U] = 0.0;
    acc_0[29U] = 0.0;
    acc_0[30U] = 0.0;
    acc_0[31U] = 0.0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint b_2 = start_0;
    for(;;)
    {
        if(b_2 < _S16)
        {
        }
        else
        {
            break;
        }
        uint _S21 = min(32U, _S16 - b_2);
        w_2 = t_0;
        for(;;)
        {
            uint _S22 = _S21 * 128U;
            _S12 = _S22;
            if(w_2 < _S22)
            {
            }
            else
            {
                break;
            }
            uint _S23 = kvWord_0(kvHead_1, b_2 + w_2 / 128U, w_2 % 128U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_2] = *((&kernelContext_1)->k_0+_S23);
            w_2 = w_2 + 128U;
        }
        bool _S24 = t_0 < _S14;
        uint e_0;
        uint pr_2;
        if(_S24)
        {
            uint _S25 = (&kernelContext_1)->p_1->rowFirst_0;
            uint _S26 = t_0 / hpk_0;
            uint _S27 = decode2Keys_0((&kernelContext_1)->p_1, _S25 + _S26);
            uint _S28 = decode2WindowStart_0((&kernelContext_1)->p_1, _S27);
            uint _S29 = max(b_2, _S28);
            uint _S30 = min(b_2 + 32U, min(_S16, _S27));
            bool _S31 = _S29 < _S30;
            if(_S31)
            {
                e_0 = _S29 - b_2;
            }
            else
            {
                e_0 = 0U;
            }
            (*(&kernelContext_1)->vlo_0)[t_0] = e_0;
            if(_S31)
            {
                pr_2 = _S30 - b_2;
            }
            else
            {
                pr_2 = 0U;
            }
            (*(&kernelContext_1)->vhi_0)[t_0] = pr_2;
        }
        float s_0;
        bool _S32;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        e_0 = t_0;
        for(;;)
        {
            uint _S33 = _S14 * 32U;
            _S13 = _S33;
            if(e_0 < _S33)
            {
            }
            else
            {
                break;
            }
            uint vi_1 = e_0 / 32U;
            uint jj_0 = e_0 % 32U;
            if(jj_0 >= (*(&kernelContext_1)->vlo_0)[vi_1])
            {
                _S32 = jj_0 < (*(&kernelContext_1)->vhi_0)[vi_1];
            }
            else
            {
                _S32 = false;
            }
            if(_S32)
            {
                thread array<float, int(8)> lane_0;
                lane_0[0U] = 0.0;
                lane_0[1U] = 0.0;
                lane_0[2U] = 0.0;
                lane_0[3U] = 0.0;
                lane_0[4U] = 0.0;
                lane_0[5U] = 0.0;
                lane_0[6U] = 0.0;
                lane_0[7U] = 0.0;
                pr_2 = 0U;
                for(;;)
                {
                    if(pr_2 < 128U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    uint _S34 = vi_1 * 128U + pr_2;
                    uint qw_0 = (*(&kernelContext_1)->qs_0)[_S34];
                    uint _S35 = jj_0 * 128U + pr_2;
                    uint kw_0 = (*(&kernelContext_1)->kvs_0)[_S35];
                    lane_0[0U] = fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S34]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S35]), lane_0[0U]);
                    lane_0[1U] = fma(attnHi_0(qw_0), attnHi_0(kw_0), lane_0[1U]);
                    uint qw_1 = (*(&kernelContext_1)->qs_0)[_S34 + 1U];
                    uint kw_1 = (*(&kernelContext_1)->kvs_0)[_S35 + 1U];
                    lane_0[2U] = fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S34 + 1U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S35 + 1U]), lane_0[2U]);
                    lane_0[3U] = fma(attnHi_0(qw_1), attnHi_0(kw_1), lane_0[3U]);
                    uint qw_2 = (*(&kernelContext_1)->qs_0)[_S34 + 2U];
                    uint kw_2 = (*(&kernelContext_1)->kvs_0)[_S35 + 2U];
                    lane_0[4U] = fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S34 + 2U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S35 + 2U]), lane_0[4U]);
                    lane_0[5U] = fma(attnHi_0(qw_2), attnHi_0(kw_2), lane_0[5U]);
                    uint qw_3 = (*(&kernelContext_1)->qs_0)[_S34 + 3U];
                    uint kw_3 = (*(&kernelContext_1)->kvs_0)[_S35 + 3U];
                    lane_0[6U] = fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S34 + 3U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S35 + 3U]), lane_0[6U]);
                    lane_0[7U] = fma(attnHi_0(qw_3), attnHi_0(kw_3), lane_0[7U]);
                    pr_2 = pr_2 + 4U;
                }
                s_0 = (&kernelContext_1)->p_1->scale_0 * combineLanes_0(lane_0[int(0)], lane_0[int(1)], lane_0[int(2)], lane_0[int(3)], lane_0[int(4)], lane_0[int(5)], lane_0[int(6)], lane_0[int(7)]);
            }
            else
            {
                s_0 = 0.0;
            }
            (*(&kernelContext_1)->ss_0)[e_0] = s_0;
            e_0 = e_0 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S24)
        {
            _S32 = ((*(&kernelContext_1)->vlo_0)[t_0]) < (*(&kernelContext_1)->vhi_0)[t_0];
        }
        else
        {
            _S32 = false;
        }
        float _S36;
        if(_S32)
        {
            float _S37 = (as_type<float>((4286578688U)));
            pr_2 = (*(&kernelContext_1)->vlo_0)[t_0];
            s_0 = _S37;
            for(;;)
            {
                if(pr_2 < (*(&kernelContext_1)->vhi_0)[t_0])
                {
                }
                else
                {
                    break;
                }
                float _S38 = max(s_0, (*(&kernelContext_1)->ss_0)[t_0 * 32U + pr_2]);
                pr_2 = pr_2 + 1U;
                s_0 = _S38;
            }
            float m0_0 = (*(&kernelContext_1)->vm_0)[t_0];
            float _S39 = max((*(&kernelContext_1)->vm_0)[t_0], s_0);
            if(((*(&kernelContext_1)->vm_0)[t_0]) == _S37)
            {
                _S36 = 0.0;
            }
            else
            {
                _S36 = attentionExp_0(m0_0 - _S39);
            }
            (*(&kernelContext_1)->va_0)[t_0] = _S36;
            (*(&kernelContext_1)->vm_0)[t_0] = _S39;
        }
        bool _S40;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        pr_2 = t_0;
        for(;;)
        {
            if(pr_2 < _S13)
            {
            }
            else
            {
                break;
            }
            uint vi_2 = pr_2 / 32U;
            uint jj_1 = pr_2 % 32U;
            if(jj_1 >= (*(&kernelContext_1)->vlo_0)[vi_2])
            {
                _S40 = jj_1 < (*(&kernelContext_1)->vhi_0)[vi_2];
            }
            else
            {
                _S40 = false;
            }
            if(_S40)
            {
                (*(&kernelContext_1)->ss_0)[pr_2] = attentionExp_0((*(&kernelContext_1)->ss_0)[pr_2] - (*(&kernelContext_1)->vm_0)[vi_2]);
            }
            pr_2 = pr_2 + 128U;
        }
        uint w_3 = t_0;
        for(;;)
        {
            if(w_3 < _S12)
            {
            }
            else
            {
                break;
            }
            uint _S41 = kvWord_0(kvHead_1, b_2 + w_3 / 128U, w_3 % 128U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_3] = *((&kernelContext_1)->v_0+_S41);
            w_3 = w_3 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S24)
        {
            _S40 = ((*(&kernelContext_1)->vlo_0)[t_0]) < (*(&kernelContext_1)->vhi_0)[t_0];
        }
        else
        {
            _S40 = false;
        }
        uint jj_2;
        if(_S40)
        {
            float _S42 = (*(&kernelContext_1)->vl_0)[t_0] * (*(&kernelContext_1)->va_0)[t_0];
            jj_2 = (*(&kernelContext_1)->vlo_0)[t_0];
            s_0 = _S42;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[t_0])
                {
                }
                else
                {
                    break;
                }
                float _S43 = s_0 + (*(&kernelContext_1)->ss_0)[t_0 * 32U + jj_2];
                jj_2 = jj_2 + 1U;
                s_0 = _S43;
            }
            (*(&kernelContext_1)->vl_0)[t_0] = s_0;
        }
        uint vi_3 = t_0 / 256U;
        uint _S44 = t_0 % 256U;
        bool _S45;
        if(vi_3 < _S14)
        {
            _S45 = ((*(&kernelContext_1)->vlo_0)[vi_3]) < (*(&kernelContext_1)->vhi_0)[vi_3];
        }
        else
        {
            _S45 = false;
        }
        if(_S45)
        {
            float _S46 = acc_0[0U] * (*(&kernelContext_1)->va_0)[vi_3];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_3];
            s_0 = _S46;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_3])
                {
                }
                else
                {
                    break;
                }
                uint w_4 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S44 / 2U];
                float _S47 = (*(&kernelContext_1)->ss_0)[vi_3 * 32U + jj_2];
                if((_S44 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_4);
                }
                else
                {
                    _S36 = attnLo_0(w_4);
                }
                float _S48 = fma(_S47, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S48;
            }
            acc_0[0U] = s_0;
        }
        uint e_1 = t_0 + 128U;
        uint vi_4 = e_1 / 256U;
        uint _S49 = e_1 % 256U;
        bool _S50;
        if(vi_4 < _S14)
        {
            _S50 = ((*(&kernelContext_1)->vlo_0)[vi_4]) < (*(&kernelContext_1)->vhi_0)[vi_4];
        }
        else
        {
            _S50 = false;
        }
        if(_S50)
        {
            float _S51 = acc_0[1U] * (*(&kernelContext_1)->va_0)[vi_4];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_4];
            s_0 = _S51;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_4])
                {
                }
                else
                {
                    break;
                }
                uint w_5 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S49 / 2U];
                float _S52 = (*(&kernelContext_1)->ss_0)[vi_4 * 32U + jj_2];
                if((_S49 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_5);
                }
                else
                {
                    _S36 = attnLo_0(w_5);
                }
                float _S53 = fma(_S52, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S53;
            }
            acc_0[1U] = s_0;
        }
        uint e_2 = t_0 + 256U;
        uint vi_5 = e_2 / 256U;
        uint _S54 = e_2 % 256U;
        bool _S55;
        if(vi_5 < _S14)
        {
            _S55 = ((*(&kernelContext_1)->vlo_0)[vi_5]) < (*(&kernelContext_1)->vhi_0)[vi_5];
        }
        else
        {
            _S55 = false;
        }
        if(_S55)
        {
            float _S56 = acc_0[2U] * (*(&kernelContext_1)->va_0)[vi_5];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_5];
            s_0 = _S56;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_5])
                {
                }
                else
                {
                    break;
                }
                uint w_6 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S54 / 2U];
                float _S57 = (*(&kernelContext_1)->ss_0)[vi_5 * 32U + jj_2];
                if((_S54 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_6);
                }
                else
                {
                    _S36 = attnLo_0(w_6);
                }
                float _S58 = fma(_S57, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S58;
            }
            acc_0[2U] = s_0;
        }
        uint e_3 = t_0 + 384U;
        uint vi_6 = e_3 / 256U;
        uint _S59 = e_3 % 256U;
        bool _S60;
        if(vi_6 < _S14)
        {
            _S60 = ((*(&kernelContext_1)->vlo_0)[vi_6]) < (*(&kernelContext_1)->vhi_0)[vi_6];
        }
        else
        {
            _S60 = false;
        }
        if(_S60)
        {
            float _S61 = acc_0[3U] * (*(&kernelContext_1)->va_0)[vi_6];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_6];
            s_0 = _S61;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_6])
                {
                }
                else
                {
                    break;
                }
                uint w_7 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S59 / 2U];
                float _S62 = (*(&kernelContext_1)->ss_0)[vi_6 * 32U + jj_2];
                if((_S59 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_7);
                }
                else
                {
                    _S36 = attnLo_0(w_7);
                }
                float _S63 = fma(_S62, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S63;
            }
            acc_0[3U] = s_0;
        }
        uint e_4 = t_0 + 512U;
        uint vi_7 = e_4 / 256U;
        uint _S64 = e_4 % 256U;
        bool _S65;
        if(vi_7 < _S14)
        {
            _S65 = ((*(&kernelContext_1)->vlo_0)[vi_7]) < (*(&kernelContext_1)->vhi_0)[vi_7];
        }
        else
        {
            _S65 = false;
        }
        if(_S65)
        {
            float _S66 = acc_0[4U] * (*(&kernelContext_1)->va_0)[vi_7];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_7];
            s_0 = _S66;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_7])
                {
                }
                else
                {
                    break;
                }
                uint w_8 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S64 / 2U];
                float _S67 = (*(&kernelContext_1)->ss_0)[vi_7 * 32U + jj_2];
                if((_S64 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_8);
                }
                else
                {
                    _S36 = attnLo_0(w_8);
                }
                float _S68 = fma(_S67, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S68;
            }
            acc_0[4U] = s_0;
        }
        uint e_5 = t_0 + 640U;
        uint vi_8 = e_5 / 256U;
        uint _S69 = e_5 % 256U;
        bool _S70;
        if(vi_8 < _S14)
        {
            _S70 = ((*(&kernelContext_1)->vlo_0)[vi_8]) < (*(&kernelContext_1)->vhi_0)[vi_8];
        }
        else
        {
            _S70 = false;
        }
        if(_S70)
        {
            float _S71 = acc_0[5U] * (*(&kernelContext_1)->va_0)[vi_8];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_8];
            s_0 = _S71;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_8])
                {
                }
                else
                {
                    break;
                }
                uint w_9 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S69 / 2U];
                float _S72 = (*(&kernelContext_1)->ss_0)[vi_8 * 32U + jj_2];
                if((_S69 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_9);
                }
                else
                {
                    _S36 = attnLo_0(w_9);
                }
                float _S73 = fma(_S72, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S73;
            }
            acc_0[5U] = s_0;
        }
        uint e_6 = t_0 + 768U;
        uint vi_9 = e_6 / 256U;
        uint _S74 = e_6 % 256U;
        bool _S75;
        if(vi_9 < _S14)
        {
            _S75 = ((*(&kernelContext_1)->vlo_0)[vi_9]) < (*(&kernelContext_1)->vhi_0)[vi_9];
        }
        else
        {
            _S75 = false;
        }
        if(_S75)
        {
            float _S76 = acc_0[6U] * (*(&kernelContext_1)->va_0)[vi_9];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_9];
            s_0 = _S76;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_9])
                {
                }
                else
                {
                    break;
                }
                uint w_10 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S74 / 2U];
                float _S77 = (*(&kernelContext_1)->ss_0)[vi_9 * 32U + jj_2];
                if((_S74 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_10);
                }
                else
                {
                    _S36 = attnLo_0(w_10);
                }
                float _S78 = fma(_S77, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S78;
            }
            acc_0[6U] = s_0;
        }
        uint e_7 = t_0 + 896U;
        uint vi_10 = e_7 / 256U;
        uint _S79 = e_7 % 256U;
        bool _S80;
        if(vi_10 < _S14)
        {
            _S80 = ((*(&kernelContext_1)->vlo_0)[vi_10]) < (*(&kernelContext_1)->vhi_0)[vi_10];
        }
        else
        {
            _S80 = false;
        }
        if(_S80)
        {
            float _S81 = acc_0[7U] * (*(&kernelContext_1)->va_0)[vi_10];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_10];
            s_0 = _S81;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_10])
                {
                }
                else
                {
                    break;
                }
                uint w_11 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S79 / 2U];
                float _S82 = (*(&kernelContext_1)->ss_0)[vi_10 * 32U + jj_2];
                if((_S79 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_11);
                }
                else
                {
                    _S36 = attnLo_0(w_11);
                }
                float _S83 = fma(_S82, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S83;
            }
            acc_0[7U] = s_0;
        }
        uint e_8 = t_0 + 1024U;
        uint vi_11 = e_8 / 256U;
        uint _S84 = e_8 % 256U;
        bool _S85;
        if(vi_11 < _S14)
        {
            _S85 = ((*(&kernelContext_1)->vlo_0)[vi_11]) < (*(&kernelContext_1)->vhi_0)[vi_11];
        }
        else
        {
            _S85 = false;
        }
        if(_S85)
        {
            float _S86 = acc_0[8U] * (*(&kernelContext_1)->va_0)[vi_11];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_11];
            s_0 = _S86;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_11])
                {
                }
                else
                {
                    break;
                }
                uint w_12 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S84 / 2U];
                float _S87 = (*(&kernelContext_1)->ss_0)[vi_11 * 32U + jj_2];
                if((_S84 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_12);
                }
                else
                {
                    _S36 = attnLo_0(w_12);
                }
                float _S88 = fma(_S87, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S88;
            }
            acc_0[8U] = s_0;
        }
        uint e_9 = t_0 + 1152U;
        uint vi_12 = e_9 / 256U;
        uint _S89 = e_9 % 256U;
        bool _S90;
        if(vi_12 < _S14)
        {
            _S90 = ((*(&kernelContext_1)->vlo_0)[vi_12]) < (*(&kernelContext_1)->vhi_0)[vi_12];
        }
        else
        {
            _S90 = false;
        }
        if(_S90)
        {
            float _S91 = acc_0[9U] * (*(&kernelContext_1)->va_0)[vi_12];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_12];
            s_0 = _S91;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_12])
                {
                }
                else
                {
                    break;
                }
                uint w_13 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S89 / 2U];
                float _S92 = (*(&kernelContext_1)->ss_0)[vi_12 * 32U + jj_2];
                if((_S89 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_13);
                }
                else
                {
                    _S36 = attnLo_0(w_13);
                }
                float _S93 = fma(_S92, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S93;
            }
            acc_0[9U] = s_0;
        }
        uint e_10 = t_0 + 1280U;
        uint vi_13 = e_10 / 256U;
        uint _S94 = e_10 % 256U;
        bool _S95;
        if(vi_13 < _S14)
        {
            _S95 = ((*(&kernelContext_1)->vlo_0)[vi_13]) < (*(&kernelContext_1)->vhi_0)[vi_13];
        }
        else
        {
            _S95 = false;
        }
        if(_S95)
        {
            float _S96 = acc_0[10U] * (*(&kernelContext_1)->va_0)[vi_13];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_13];
            s_0 = _S96;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_13])
                {
                }
                else
                {
                    break;
                }
                uint w_14 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S94 / 2U];
                float _S97 = (*(&kernelContext_1)->ss_0)[vi_13 * 32U + jj_2];
                if((_S94 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_14);
                }
                else
                {
                    _S36 = attnLo_0(w_14);
                }
                float _S98 = fma(_S97, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S98;
            }
            acc_0[10U] = s_0;
        }
        uint e_11 = t_0 + 1408U;
        uint vi_14 = e_11 / 256U;
        uint _S99 = e_11 % 256U;
        bool _S100;
        if(vi_14 < _S14)
        {
            _S100 = ((*(&kernelContext_1)->vlo_0)[vi_14]) < (*(&kernelContext_1)->vhi_0)[vi_14];
        }
        else
        {
            _S100 = false;
        }
        if(_S100)
        {
            float _S101 = acc_0[11U] * (*(&kernelContext_1)->va_0)[vi_14];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_14];
            s_0 = _S101;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_14])
                {
                }
                else
                {
                    break;
                }
                uint w_15 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S99 / 2U];
                float _S102 = (*(&kernelContext_1)->ss_0)[vi_14 * 32U + jj_2];
                if((_S99 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_15);
                }
                else
                {
                    _S36 = attnLo_0(w_15);
                }
                float _S103 = fma(_S102, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S103;
            }
            acc_0[11U] = s_0;
        }
        uint e_12 = t_0 + 1536U;
        uint vi_15 = e_12 / 256U;
        uint _S104 = e_12 % 256U;
        bool _S105;
        if(vi_15 < _S14)
        {
            _S105 = ((*(&kernelContext_1)->vlo_0)[vi_15]) < (*(&kernelContext_1)->vhi_0)[vi_15];
        }
        else
        {
            _S105 = false;
        }
        if(_S105)
        {
            float _S106 = acc_0[12U] * (*(&kernelContext_1)->va_0)[vi_15];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_15];
            s_0 = _S106;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_15])
                {
                }
                else
                {
                    break;
                }
                uint w_16 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S104 / 2U];
                float _S107 = (*(&kernelContext_1)->ss_0)[vi_15 * 32U + jj_2];
                if((_S104 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_16);
                }
                else
                {
                    _S36 = attnLo_0(w_16);
                }
                float _S108 = fma(_S107, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S108;
            }
            acc_0[12U] = s_0;
        }
        uint e_13 = t_0 + 1664U;
        uint vi_16 = e_13 / 256U;
        uint _S109 = e_13 % 256U;
        bool _S110;
        if(vi_16 < _S14)
        {
            _S110 = ((*(&kernelContext_1)->vlo_0)[vi_16]) < (*(&kernelContext_1)->vhi_0)[vi_16];
        }
        else
        {
            _S110 = false;
        }
        if(_S110)
        {
            float _S111 = acc_0[13U] * (*(&kernelContext_1)->va_0)[vi_16];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_16];
            s_0 = _S111;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_16])
                {
                }
                else
                {
                    break;
                }
                uint w_17 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S109 / 2U];
                float _S112 = (*(&kernelContext_1)->ss_0)[vi_16 * 32U + jj_2];
                if((_S109 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_17);
                }
                else
                {
                    _S36 = attnLo_0(w_17);
                }
                float _S113 = fma(_S112, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S113;
            }
            acc_0[13U] = s_0;
        }
        uint e_14 = t_0 + 1792U;
        uint vi_17 = e_14 / 256U;
        uint _S114 = e_14 % 256U;
        bool _S115;
        if(vi_17 < _S14)
        {
            _S115 = ((*(&kernelContext_1)->vlo_0)[vi_17]) < (*(&kernelContext_1)->vhi_0)[vi_17];
        }
        else
        {
            _S115 = false;
        }
        if(_S115)
        {
            float _S116 = acc_0[14U] * (*(&kernelContext_1)->va_0)[vi_17];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_17];
            s_0 = _S116;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_17])
                {
                }
                else
                {
                    break;
                }
                uint w_18 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S114 / 2U];
                float _S117 = (*(&kernelContext_1)->ss_0)[vi_17 * 32U + jj_2];
                if((_S114 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_18);
                }
                else
                {
                    _S36 = attnLo_0(w_18);
                }
                float _S118 = fma(_S117, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S118;
            }
            acc_0[14U] = s_0;
        }
        uint e_15 = t_0 + 1920U;
        uint vi_18 = e_15 / 256U;
        uint _S119 = e_15 % 256U;
        bool _S120;
        if(vi_18 < _S14)
        {
            _S120 = ((*(&kernelContext_1)->vlo_0)[vi_18]) < (*(&kernelContext_1)->vhi_0)[vi_18];
        }
        else
        {
            _S120 = false;
        }
        if(_S120)
        {
            float _S121 = acc_0[15U] * (*(&kernelContext_1)->va_0)[vi_18];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_18];
            s_0 = _S121;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_18])
                {
                }
                else
                {
                    break;
                }
                uint w_19 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S119 / 2U];
                float _S122 = (*(&kernelContext_1)->ss_0)[vi_18 * 32U + jj_2];
                if((_S119 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_19);
                }
                else
                {
                    _S36 = attnLo_0(w_19);
                }
                float _S123 = fma(_S122, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S123;
            }
            acc_0[15U] = s_0;
        }
        uint e_16 = t_0 + 2048U;
        uint vi_19 = e_16 / 256U;
        uint _S124 = e_16 % 256U;
        bool _S125;
        if(vi_19 < _S14)
        {
            _S125 = ((*(&kernelContext_1)->vlo_0)[vi_19]) < (*(&kernelContext_1)->vhi_0)[vi_19];
        }
        else
        {
            _S125 = false;
        }
        if(_S125)
        {
            float _S126 = acc_0[16U] * (*(&kernelContext_1)->va_0)[vi_19];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_19];
            s_0 = _S126;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_19])
                {
                }
                else
                {
                    break;
                }
                uint w_20 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S124 / 2U];
                float _S127 = (*(&kernelContext_1)->ss_0)[vi_19 * 32U + jj_2];
                if((_S124 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_20);
                }
                else
                {
                    _S36 = attnLo_0(w_20);
                }
                float _S128 = fma(_S127, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S128;
            }
            acc_0[16U] = s_0;
        }
        uint e_17 = t_0 + 2176U;
        uint vi_20 = e_17 / 256U;
        uint _S129 = e_17 % 256U;
        bool _S130;
        if(vi_20 < _S14)
        {
            _S130 = ((*(&kernelContext_1)->vlo_0)[vi_20]) < (*(&kernelContext_1)->vhi_0)[vi_20];
        }
        else
        {
            _S130 = false;
        }
        if(_S130)
        {
            float _S131 = acc_0[17U] * (*(&kernelContext_1)->va_0)[vi_20];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_20];
            s_0 = _S131;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_20])
                {
                }
                else
                {
                    break;
                }
                uint w_21 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S129 / 2U];
                float _S132 = (*(&kernelContext_1)->ss_0)[vi_20 * 32U + jj_2];
                if((_S129 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_21);
                }
                else
                {
                    _S36 = attnLo_0(w_21);
                }
                float _S133 = fma(_S132, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S133;
            }
            acc_0[17U] = s_0;
        }
        uint e_18 = t_0 + 2304U;
        uint vi_21 = e_18 / 256U;
        uint _S134 = e_18 % 256U;
        bool _S135;
        if(vi_21 < _S14)
        {
            _S135 = ((*(&kernelContext_1)->vlo_0)[vi_21]) < (*(&kernelContext_1)->vhi_0)[vi_21];
        }
        else
        {
            _S135 = false;
        }
        if(_S135)
        {
            float _S136 = acc_0[18U] * (*(&kernelContext_1)->va_0)[vi_21];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_21];
            s_0 = _S136;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_21])
                {
                }
                else
                {
                    break;
                }
                uint w_22 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S134 / 2U];
                float _S137 = (*(&kernelContext_1)->ss_0)[vi_21 * 32U + jj_2];
                if((_S134 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_22);
                }
                else
                {
                    _S36 = attnLo_0(w_22);
                }
                float _S138 = fma(_S137, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S138;
            }
            acc_0[18U] = s_0;
        }
        uint e_19 = t_0 + 2432U;
        uint vi_22 = e_19 / 256U;
        uint _S139 = e_19 % 256U;
        bool _S140;
        if(vi_22 < _S14)
        {
            _S140 = ((*(&kernelContext_1)->vlo_0)[vi_22]) < (*(&kernelContext_1)->vhi_0)[vi_22];
        }
        else
        {
            _S140 = false;
        }
        if(_S140)
        {
            float _S141 = acc_0[19U] * (*(&kernelContext_1)->va_0)[vi_22];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_22];
            s_0 = _S141;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_22])
                {
                }
                else
                {
                    break;
                }
                uint w_23 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S139 / 2U];
                float _S142 = (*(&kernelContext_1)->ss_0)[vi_22 * 32U + jj_2];
                if((_S139 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_23);
                }
                else
                {
                    _S36 = attnLo_0(w_23);
                }
                float _S143 = fma(_S142, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S143;
            }
            acc_0[19U] = s_0;
        }
        uint e_20 = t_0 + 2560U;
        uint vi_23 = e_20 / 256U;
        uint _S144 = e_20 % 256U;
        bool _S145;
        if(vi_23 < _S14)
        {
            _S145 = ((*(&kernelContext_1)->vlo_0)[vi_23]) < (*(&kernelContext_1)->vhi_0)[vi_23];
        }
        else
        {
            _S145 = false;
        }
        if(_S145)
        {
            float _S146 = acc_0[20U] * (*(&kernelContext_1)->va_0)[vi_23];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_23];
            s_0 = _S146;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_23])
                {
                }
                else
                {
                    break;
                }
                uint w_24 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S144 / 2U];
                float _S147 = (*(&kernelContext_1)->ss_0)[vi_23 * 32U + jj_2];
                if((_S144 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_24);
                }
                else
                {
                    _S36 = attnLo_0(w_24);
                }
                float _S148 = fma(_S147, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S148;
            }
            acc_0[20U] = s_0;
        }
        uint e_21 = t_0 + 2688U;
        uint vi_24 = e_21 / 256U;
        uint _S149 = e_21 % 256U;
        bool _S150;
        if(vi_24 < _S14)
        {
            _S150 = ((*(&kernelContext_1)->vlo_0)[vi_24]) < (*(&kernelContext_1)->vhi_0)[vi_24];
        }
        else
        {
            _S150 = false;
        }
        if(_S150)
        {
            float _S151 = acc_0[21U] * (*(&kernelContext_1)->va_0)[vi_24];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_24];
            s_0 = _S151;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_24])
                {
                }
                else
                {
                    break;
                }
                uint w_25 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S149 / 2U];
                float _S152 = (*(&kernelContext_1)->ss_0)[vi_24 * 32U + jj_2];
                if((_S149 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_25);
                }
                else
                {
                    _S36 = attnLo_0(w_25);
                }
                float _S153 = fma(_S152, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S153;
            }
            acc_0[21U] = s_0;
        }
        uint e_22 = t_0 + 2816U;
        uint vi_25 = e_22 / 256U;
        uint _S154 = e_22 % 256U;
        bool _S155;
        if(vi_25 < _S14)
        {
            _S155 = ((*(&kernelContext_1)->vlo_0)[vi_25]) < (*(&kernelContext_1)->vhi_0)[vi_25];
        }
        else
        {
            _S155 = false;
        }
        if(_S155)
        {
            float _S156 = acc_0[22U] * (*(&kernelContext_1)->va_0)[vi_25];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_25];
            s_0 = _S156;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_25])
                {
                }
                else
                {
                    break;
                }
                uint w_26 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S154 / 2U];
                float _S157 = (*(&kernelContext_1)->ss_0)[vi_25 * 32U + jj_2];
                if((_S154 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_26);
                }
                else
                {
                    _S36 = attnLo_0(w_26);
                }
                float _S158 = fma(_S157, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S158;
            }
            acc_0[22U] = s_0;
        }
        uint e_23 = t_0 + 2944U;
        uint vi_26 = e_23 / 256U;
        uint _S159 = e_23 % 256U;
        bool _S160;
        if(vi_26 < _S14)
        {
            _S160 = ((*(&kernelContext_1)->vlo_0)[vi_26]) < (*(&kernelContext_1)->vhi_0)[vi_26];
        }
        else
        {
            _S160 = false;
        }
        if(_S160)
        {
            float _S161 = acc_0[23U] * (*(&kernelContext_1)->va_0)[vi_26];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_26];
            s_0 = _S161;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_26])
                {
                }
                else
                {
                    break;
                }
                uint w_27 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S159 / 2U];
                float _S162 = (*(&kernelContext_1)->ss_0)[vi_26 * 32U + jj_2];
                if((_S159 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_27);
                }
                else
                {
                    _S36 = attnLo_0(w_27);
                }
                float _S163 = fma(_S162, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S163;
            }
            acc_0[23U] = s_0;
        }
        uint e_24 = t_0 + 3072U;
        uint vi_27 = e_24 / 256U;
        uint _S164 = e_24 % 256U;
        bool _S165;
        if(vi_27 < _S14)
        {
            _S165 = ((*(&kernelContext_1)->vlo_0)[vi_27]) < (*(&kernelContext_1)->vhi_0)[vi_27];
        }
        else
        {
            _S165 = false;
        }
        if(_S165)
        {
            float _S166 = acc_0[24U] * (*(&kernelContext_1)->va_0)[vi_27];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_27];
            s_0 = _S166;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_27])
                {
                }
                else
                {
                    break;
                }
                uint w_28 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S164 / 2U];
                float _S167 = (*(&kernelContext_1)->ss_0)[vi_27 * 32U + jj_2];
                if((_S164 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_28);
                }
                else
                {
                    _S36 = attnLo_0(w_28);
                }
                float _S168 = fma(_S167, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S168;
            }
            acc_0[24U] = s_0;
        }
        uint e_25 = t_0 + 3200U;
        uint vi_28 = e_25 / 256U;
        uint _S169 = e_25 % 256U;
        bool _S170;
        if(vi_28 < _S14)
        {
            _S170 = ((*(&kernelContext_1)->vlo_0)[vi_28]) < (*(&kernelContext_1)->vhi_0)[vi_28];
        }
        else
        {
            _S170 = false;
        }
        if(_S170)
        {
            float _S171 = acc_0[25U] * (*(&kernelContext_1)->va_0)[vi_28];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_28];
            s_0 = _S171;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_28])
                {
                }
                else
                {
                    break;
                }
                uint w_29 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S169 / 2U];
                float _S172 = (*(&kernelContext_1)->ss_0)[vi_28 * 32U + jj_2];
                if((_S169 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_29);
                }
                else
                {
                    _S36 = attnLo_0(w_29);
                }
                float _S173 = fma(_S172, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S173;
            }
            acc_0[25U] = s_0;
        }
        uint e_26 = t_0 + 3328U;
        uint vi_29 = e_26 / 256U;
        uint _S174 = e_26 % 256U;
        bool _S175;
        if(vi_29 < _S14)
        {
            _S175 = ((*(&kernelContext_1)->vlo_0)[vi_29]) < (*(&kernelContext_1)->vhi_0)[vi_29];
        }
        else
        {
            _S175 = false;
        }
        if(_S175)
        {
            float _S176 = acc_0[26U] * (*(&kernelContext_1)->va_0)[vi_29];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_29];
            s_0 = _S176;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_29])
                {
                }
                else
                {
                    break;
                }
                uint w_30 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S174 / 2U];
                float _S177 = (*(&kernelContext_1)->ss_0)[vi_29 * 32U + jj_2];
                if((_S174 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_30);
                }
                else
                {
                    _S36 = attnLo_0(w_30);
                }
                float _S178 = fma(_S177, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S178;
            }
            acc_0[26U] = s_0;
        }
        uint e_27 = t_0 + 3456U;
        uint vi_30 = e_27 / 256U;
        uint _S179 = e_27 % 256U;
        bool _S180;
        if(vi_30 < _S14)
        {
            _S180 = ((*(&kernelContext_1)->vlo_0)[vi_30]) < (*(&kernelContext_1)->vhi_0)[vi_30];
        }
        else
        {
            _S180 = false;
        }
        if(_S180)
        {
            float _S181 = acc_0[27U] * (*(&kernelContext_1)->va_0)[vi_30];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_30];
            s_0 = _S181;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_30])
                {
                }
                else
                {
                    break;
                }
                uint w_31 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S179 / 2U];
                float _S182 = (*(&kernelContext_1)->ss_0)[vi_30 * 32U + jj_2];
                if((_S179 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_31);
                }
                else
                {
                    _S36 = attnLo_0(w_31);
                }
                float _S183 = fma(_S182, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S183;
            }
            acc_0[27U] = s_0;
        }
        uint e_28 = t_0 + 3584U;
        uint vi_31 = e_28 / 256U;
        uint _S184 = e_28 % 256U;
        bool _S185;
        if(vi_31 < _S14)
        {
            _S185 = ((*(&kernelContext_1)->vlo_0)[vi_31]) < (*(&kernelContext_1)->vhi_0)[vi_31];
        }
        else
        {
            _S185 = false;
        }
        if(_S185)
        {
            float _S186 = acc_0[28U] * (*(&kernelContext_1)->va_0)[vi_31];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_31];
            s_0 = _S186;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_31])
                {
                }
                else
                {
                    break;
                }
                uint w_32 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S184 / 2U];
                float _S187 = (*(&kernelContext_1)->ss_0)[vi_31 * 32U + jj_2];
                if((_S184 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_32);
                }
                else
                {
                    _S36 = attnLo_0(w_32);
                }
                float _S188 = fma(_S187, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S188;
            }
            acc_0[28U] = s_0;
        }
        uint e_29 = t_0 + 3712U;
        uint vi_32 = e_29 / 256U;
        uint _S189 = e_29 % 256U;
        bool _S190;
        if(vi_32 < _S14)
        {
            _S190 = ((*(&kernelContext_1)->vlo_0)[vi_32]) < (*(&kernelContext_1)->vhi_0)[vi_32];
        }
        else
        {
            _S190 = false;
        }
        if(_S190)
        {
            float _S191 = acc_0[29U] * (*(&kernelContext_1)->va_0)[vi_32];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_32];
            s_0 = _S191;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_32])
                {
                }
                else
                {
                    break;
                }
                uint w_33 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S189 / 2U];
                float _S192 = (*(&kernelContext_1)->ss_0)[vi_32 * 32U + jj_2];
                if((_S189 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_33);
                }
                else
                {
                    _S36 = attnLo_0(w_33);
                }
                float _S193 = fma(_S192, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S193;
            }
            acc_0[29U] = s_0;
        }
        uint e_30 = t_0 + 3840U;
        uint vi_33 = e_30 / 256U;
        uint _S194 = e_30 % 256U;
        bool _S195;
        if(vi_33 < _S14)
        {
            _S195 = ((*(&kernelContext_1)->vlo_0)[vi_33]) < (*(&kernelContext_1)->vhi_0)[vi_33];
        }
        else
        {
            _S195 = false;
        }
        if(_S195)
        {
            float _S196 = acc_0[30U] * (*(&kernelContext_1)->va_0)[vi_33];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_33];
            s_0 = _S196;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_33])
                {
                }
                else
                {
                    break;
                }
                uint w_34 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S194 / 2U];
                float _S197 = (*(&kernelContext_1)->ss_0)[vi_33 * 32U + jj_2];
                if((_S194 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_34);
                }
                else
                {
                    _S36 = attnLo_0(w_34);
                }
                float _S198 = fma(_S197, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S198;
            }
            acc_0[30U] = s_0;
        }
        uint e_31 = t_0 + 3968U;
        uint vi_34 = e_31 / 256U;
        uint _S199 = e_31 % 256U;
        bool _S200;
        if(vi_34 < _S14)
        {
            _S200 = ((*(&kernelContext_1)->vlo_0)[vi_34]) < (*(&kernelContext_1)->vhi_0)[vi_34];
        }
        else
        {
            _S200 = false;
        }
        if(_S200)
        {
            float _S201 = acc_0[31U] * (*(&kernelContext_1)->va_0)[vi_34];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_34];
            s_0 = _S201;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_34])
                {
                }
                else
                {
                    break;
                }
                uint w_35 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S199 / 2U];
                float _S202 = (*(&kernelContext_1)->ss_0)[vi_34 * 32U + jj_2];
                if((_S199 & 1U) != 0U)
                {
                    _S36 = attnHi_0(w_35);
                }
                else
                {
                    _S36 = attnLo_0(w_35);
                }
                float _S203 = fma(_S202, _S36, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S203;
            }
            acc_0[31U] = s_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S204 = decode2AccBase_0((&kernelContext_1)->p_1);
    if(t_0 < _S14)
    {
        uint _S205 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S206 = t_0 / hpk_0;
        uint row_2 = _S205 + _S206;
        uint _S207 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
        if(start_0 < _S207)
        {
            uint _S208 = kvHead_1 * hpk_0;
            uint _S209 = t_0 % hpk_0;
            uint _S210 = decode2Partial_0((&kernelContext_1)->p_1, row_2, _S208 + _S209, part_1);
            uint _S211 = 2U * _S210;
            *((&kernelContext_1)->partials_0+_S211) = (*(&kernelContext_1)->vm_0)[t_0];
            *((&kernelContext_1)->partials_0+(_S211 + 1U)) = (*(&kernelContext_1)->vl_0)[t_0];
        }
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint vi_35 = t_0 / 256U;
                uint d_0 = t_0 % 256U;
                if(vi_35 >= _S14)
                {
                    break;
                }
                uint _S212 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S213 = vi_35 / hpk_0;
                uint row_3 = _S212 + _S213;
                uint _S214 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                if(start_0 < _S214)
                {
                    uint _S215 = kvHead_1 * hpk_0;
                    uint _S216 = vi_35 % hpk_0;
                    uint _S217 = decode2Partial_0((&kernelContext_1)->p_1, row_3, _S215 + _S216, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S217 * 256U + d_0)) = acc_0[0U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_32 = t_0 + 128U;
                uint vi_36 = e_32 / 256U;
                uint d_1 = e_32 % 256U;
                if(vi_36 >= _S14)
                {
                    break;
                }
                uint _S218 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S219 = vi_36 / hpk_0;
                uint row_4 = _S218 + _S219;
                uint _S220 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                if(start_0 < _S220)
                {
                    uint _S221 = kvHead_1 * hpk_0;
                    uint _S222 = vi_36 % hpk_0;
                    uint _S223 = decode2Partial_0((&kernelContext_1)->p_1, row_4, _S221 + _S222, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S223 * 256U + d_1)) = acc_0[1U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_33 = t_0 + 256U;
                uint vi_37 = e_33 / 256U;
                uint d_2 = e_33 % 256U;
                if(vi_37 >= _S14)
                {
                    break;
                }
                uint _S224 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S225 = vi_37 / hpk_0;
                uint row_5 = _S224 + _S225;
                uint _S226 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                if(start_0 < _S226)
                {
                    uint _S227 = kvHead_1 * hpk_0;
                    uint _S228 = vi_37 % hpk_0;
                    uint _S229 = decode2Partial_0((&kernelContext_1)->p_1, row_5, _S227 + _S228, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S229 * 256U + d_2)) = acc_0[2U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_34 = t_0 + 384U;
                uint vi_38 = e_34 / 256U;
                uint d_3 = e_34 % 256U;
                if(vi_38 >= _S14)
                {
                    break;
                }
                uint _S230 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S231 = vi_38 / hpk_0;
                uint row_6 = _S230 + _S231;
                uint _S232 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 < _S232)
                {
                    uint _S233 = kvHead_1 * hpk_0;
                    uint _S234 = vi_38 % hpk_0;
                    uint _S235 = decode2Partial_0((&kernelContext_1)->p_1, row_6, _S233 + _S234, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S235 * 256U + d_3)) = acc_0[3U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_35 = t_0 + 512U;
                uint vi_39 = e_35 / 256U;
                uint d_4 = e_35 % 256U;
                if(vi_39 >= _S14)
                {
                    break;
                }
                uint _S236 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S237 = vi_39 / hpk_0;
                uint row_7 = _S236 + _S237;
                uint _S238 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 < _S238)
                {
                    uint _S239 = kvHead_1 * hpk_0;
                    uint _S240 = vi_39 % hpk_0;
                    uint _S241 = decode2Partial_0((&kernelContext_1)->p_1, row_7, _S239 + _S240, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S241 * 256U + d_4)) = acc_0[4U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_36 = t_0 + 640U;
                uint vi_40 = e_36 / 256U;
                uint d_5 = e_36 % 256U;
                if(vi_40 >= _S14)
                {
                    break;
                }
                uint _S242 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S243 = vi_40 / hpk_0;
                uint row_8 = _S242 + _S243;
                uint _S244 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 < _S244)
                {
                    uint _S245 = kvHead_1 * hpk_0;
                    uint _S246 = vi_40 % hpk_0;
                    uint _S247 = decode2Partial_0((&kernelContext_1)->p_1, row_8, _S245 + _S246, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S247 * 256U + d_5)) = acc_0[5U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_37 = t_0 + 768U;
                uint vi_41 = e_37 / 256U;
                uint d_6 = e_37 % 256U;
                if(vi_41 >= _S14)
                {
                    break;
                }
                uint _S248 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S249 = vi_41 / hpk_0;
                uint row_9 = _S248 + _S249;
                uint _S250 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 < _S250)
                {
                    uint _S251 = kvHead_1 * hpk_0;
                    uint _S252 = vi_41 % hpk_0;
                    uint _S253 = decode2Partial_0((&kernelContext_1)->p_1, row_9, _S251 + _S252, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S253 * 256U + d_6)) = acc_0[6U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_38 = t_0 + 896U;
                uint vi_42 = e_38 / 256U;
                uint d_7 = e_38 % 256U;
                if(vi_42 >= _S14)
                {
                    break;
                }
                uint _S254 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S255 = vi_42 / hpk_0;
                uint row_10 = _S254 + _S255;
                uint _S256 = decode2Keys_0((&kernelContext_1)->p_1, row_10);
                if(start_0 < _S256)
                {
                    uint _S257 = kvHead_1 * hpk_0;
                    uint _S258 = vi_42 % hpk_0;
                    uint _S259 = decode2Partial_0((&kernelContext_1)->p_1, row_10, _S257 + _S258, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S259 * 256U + d_7)) = acc_0[7U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_39 = t_0 + 1024U;
                uint vi_43 = e_39 / 256U;
                uint d_8 = e_39 % 256U;
                if(vi_43 >= _S14)
                {
                    break;
                }
                uint _S260 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S261 = vi_43 / hpk_0;
                uint row_11 = _S260 + _S261;
                uint _S262 = decode2Keys_0((&kernelContext_1)->p_1, row_11);
                if(start_0 < _S262)
                {
                    uint _S263 = kvHead_1 * hpk_0;
                    uint _S264 = vi_43 % hpk_0;
                    uint _S265 = decode2Partial_0((&kernelContext_1)->p_1, row_11, _S263 + _S264, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S265 * 256U + d_8)) = acc_0[8U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_40 = t_0 + 1152U;
                uint vi_44 = e_40 / 256U;
                uint d_9 = e_40 % 256U;
                if(vi_44 >= _S14)
                {
                    break;
                }
                uint _S266 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S267 = vi_44 / hpk_0;
                uint row_12 = _S266 + _S267;
                uint _S268 = decode2Keys_0((&kernelContext_1)->p_1, row_12);
                if(start_0 < _S268)
                {
                    uint _S269 = kvHead_1 * hpk_0;
                    uint _S270 = vi_44 % hpk_0;
                    uint _S271 = decode2Partial_0((&kernelContext_1)->p_1, row_12, _S269 + _S270, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S271 * 256U + d_9)) = acc_0[9U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_41 = t_0 + 1280U;
                uint vi_45 = e_41 / 256U;
                uint d_10 = e_41 % 256U;
                if(vi_45 >= _S14)
                {
                    break;
                }
                uint _S272 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S273 = vi_45 / hpk_0;
                uint row_13 = _S272 + _S273;
                uint _S274 = decode2Keys_0((&kernelContext_1)->p_1, row_13);
                if(start_0 < _S274)
                {
                    uint _S275 = kvHead_1 * hpk_0;
                    uint _S276 = vi_45 % hpk_0;
                    uint _S277 = decode2Partial_0((&kernelContext_1)->p_1, row_13, _S275 + _S276, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S277 * 256U + d_10)) = acc_0[10U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_42 = t_0 + 1408U;
                uint vi_46 = e_42 / 256U;
                uint d_11 = e_42 % 256U;
                if(vi_46 >= _S14)
                {
                    break;
                }
                uint _S278 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S279 = vi_46 / hpk_0;
                uint row_14 = _S278 + _S279;
                uint _S280 = decode2Keys_0((&kernelContext_1)->p_1, row_14);
                if(start_0 < _S280)
                {
                    uint _S281 = kvHead_1 * hpk_0;
                    uint _S282 = vi_46 % hpk_0;
                    uint _S283 = decode2Partial_0((&kernelContext_1)->p_1, row_14, _S281 + _S282, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S283 * 256U + d_11)) = acc_0[11U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_43 = t_0 + 1536U;
                uint vi_47 = e_43 / 256U;
                uint d_12 = e_43 % 256U;
                if(vi_47 >= _S14)
                {
                    break;
                }
                uint _S284 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S285 = vi_47 / hpk_0;
                uint row_15 = _S284 + _S285;
                uint _S286 = decode2Keys_0((&kernelContext_1)->p_1, row_15);
                if(start_0 < _S286)
                {
                    uint _S287 = kvHead_1 * hpk_0;
                    uint _S288 = vi_47 % hpk_0;
                    uint _S289 = decode2Partial_0((&kernelContext_1)->p_1, row_15, _S287 + _S288, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S289 * 256U + d_12)) = acc_0[12U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_44 = t_0 + 1664U;
                uint vi_48 = e_44 / 256U;
                uint d_13 = e_44 % 256U;
                if(vi_48 >= _S14)
                {
                    break;
                }
                uint _S290 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S291 = vi_48 / hpk_0;
                uint row_16 = _S290 + _S291;
                uint _S292 = decode2Keys_0((&kernelContext_1)->p_1, row_16);
                if(start_0 < _S292)
                {
                    uint _S293 = kvHead_1 * hpk_0;
                    uint _S294 = vi_48 % hpk_0;
                    uint _S295 = decode2Partial_0((&kernelContext_1)->p_1, row_16, _S293 + _S294, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S295 * 256U + d_13)) = acc_0[13U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_45 = t_0 + 1792U;
                uint vi_49 = e_45 / 256U;
                uint d_14 = e_45 % 256U;
                if(vi_49 >= _S14)
                {
                    break;
                }
                uint _S296 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S297 = vi_49 / hpk_0;
                uint row_17 = _S296 + _S297;
                uint _S298 = decode2Keys_0((&kernelContext_1)->p_1, row_17);
                if(start_0 < _S298)
                {
                    uint _S299 = kvHead_1 * hpk_0;
                    uint _S300 = vi_49 % hpk_0;
                    uint _S301 = decode2Partial_0((&kernelContext_1)->p_1, row_17, _S299 + _S300, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S301 * 256U + d_14)) = acc_0[14U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_46 = t_0 + 1920U;
                uint vi_50 = e_46 / 256U;
                uint d_15 = e_46 % 256U;
                if(vi_50 >= _S14)
                {
                    break;
                }
                uint _S302 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S303 = vi_50 / hpk_0;
                uint row_18 = _S302 + _S303;
                uint _S304 = decode2Keys_0((&kernelContext_1)->p_1, row_18);
                if(start_0 < _S304)
                {
                    uint _S305 = kvHead_1 * hpk_0;
                    uint _S306 = vi_50 % hpk_0;
                    uint _S307 = decode2Partial_0((&kernelContext_1)->p_1, row_18, _S305 + _S306, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S307 * 256U + d_15)) = acc_0[15U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_47 = t_0 + 2048U;
                uint vi_51 = e_47 / 256U;
                uint d_16 = e_47 % 256U;
                if(vi_51 >= _S14)
                {
                    break;
                }
                uint _S308 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S309 = vi_51 / hpk_0;
                uint row_19 = _S308 + _S309;
                uint _S310 = decode2Keys_0((&kernelContext_1)->p_1, row_19);
                if(start_0 < _S310)
                {
                    uint _S311 = kvHead_1 * hpk_0;
                    uint _S312 = vi_51 % hpk_0;
                    uint _S313 = decode2Partial_0((&kernelContext_1)->p_1, row_19, _S311 + _S312, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S313 * 256U + d_16)) = acc_0[16U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_48 = t_0 + 2176U;
                uint vi_52 = e_48 / 256U;
                uint d_17 = e_48 % 256U;
                if(vi_52 >= _S14)
                {
                    break;
                }
                uint _S314 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S315 = vi_52 / hpk_0;
                uint row_20 = _S314 + _S315;
                uint _S316 = decode2Keys_0((&kernelContext_1)->p_1, row_20);
                if(start_0 < _S316)
                {
                    uint _S317 = kvHead_1 * hpk_0;
                    uint _S318 = vi_52 % hpk_0;
                    uint _S319 = decode2Partial_0((&kernelContext_1)->p_1, row_20, _S317 + _S318, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S319 * 256U + d_17)) = acc_0[17U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_49 = t_0 + 2304U;
                uint vi_53 = e_49 / 256U;
                uint d_18 = e_49 % 256U;
                if(vi_53 >= _S14)
                {
                    break;
                }
                uint _S320 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S321 = vi_53 / hpk_0;
                uint row_21 = _S320 + _S321;
                uint _S322 = decode2Keys_0((&kernelContext_1)->p_1, row_21);
                if(start_0 < _S322)
                {
                    uint _S323 = kvHead_1 * hpk_0;
                    uint _S324 = vi_53 % hpk_0;
                    uint _S325 = decode2Partial_0((&kernelContext_1)->p_1, row_21, _S323 + _S324, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S325 * 256U + d_18)) = acc_0[18U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_50 = t_0 + 2432U;
                uint vi_54 = e_50 / 256U;
                uint d_19 = e_50 % 256U;
                if(vi_54 >= _S14)
                {
                    break;
                }
                uint _S326 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S327 = vi_54 / hpk_0;
                uint row_22 = _S326 + _S327;
                uint _S328 = decode2Keys_0((&kernelContext_1)->p_1, row_22);
                if(start_0 < _S328)
                {
                    uint _S329 = kvHead_1 * hpk_0;
                    uint _S330 = vi_54 % hpk_0;
                    uint _S331 = decode2Partial_0((&kernelContext_1)->p_1, row_22, _S329 + _S330, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S331 * 256U + d_19)) = acc_0[19U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_51 = t_0 + 2560U;
                uint vi_55 = e_51 / 256U;
                uint d_20 = e_51 % 256U;
                if(vi_55 >= _S14)
                {
                    break;
                }
                uint _S332 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S333 = vi_55 / hpk_0;
                uint row_23 = _S332 + _S333;
                uint _S334 = decode2Keys_0((&kernelContext_1)->p_1, row_23);
                if(start_0 < _S334)
                {
                    uint _S335 = kvHead_1 * hpk_0;
                    uint _S336 = vi_55 % hpk_0;
                    uint _S337 = decode2Partial_0((&kernelContext_1)->p_1, row_23, _S335 + _S336, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S337 * 256U + d_20)) = acc_0[20U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_52 = t_0 + 2688U;
                uint vi_56 = e_52 / 256U;
                uint d_21 = e_52 % 256U;
                if(vi_56 >= _S14)
                {
                    break;
                }
                uint _S338 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S339 = vi_56 / hpk_0;
                uint row_24 = _S338 + _S339;
                uint _S340 = decode2Keys_0((&kernelContext_1)->p_1, row_24);
                if(start_0 < _S340)
                {
                    uint _S341 = kvHead_1 * hpk_0;
                    uint _S342 = vi_56 % hpk_0;
                    uint _S343 = decode2Partial_0((&kernelContext_1)->p_1, row_24, _S341 + _S342, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S343 * 256U + d_21)) = acc_0[21U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_53 = t_0 + 2816U;
                uint vi_57 = e_53 / 256U;
                uint d_22 = e_53 % 256U;
                if(vi_57 >= _S14)
                {
                    break;
                }
                uint _S344 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S345 = vi_57 / hpk_0;
                uint row_25 = _S344 + _S345;
                uint _S346 = decode2Keys_0((&kernelContext_1)->p_1, row_25);
                if(start_0 < _S346)
                {
                    uint _S347 = kvHead_1 * hpk_0;
                    uint _S348 = vi_57 % hpk_0;
                    uint _S349 = decode2Partial_0((&kernelContext_1)->p_1, row_25, _S347 + _S348, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S349 * 256U + d_22)) = acc_0[22U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_54 = t_0 + 2944U;
                uint vi_58 = e_54 / 256U;
                uint d_23 = e_54 % 256U;
                if(vi_58 >= _S14)
                {
                    break;
                }
                uint _S350 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S351 = vi_58 / hpk_0;
                uint row_26 = _S350 + _S351;
                uint _S352 = decode2Keys_0((&kernelContext_1)->p_1, row_26);
                if(start_0 < _S352)
                {
                    uint _S353 = kvHead_1 * hpk_0;
                    uint _S354 = vi_58 % hpk_0;
                    uint _S355 = decode2Partial_0((&kernelContext_1)->p_1, row_26, _S353 + _S354, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S355 * 256U + d_23)) = acc_0[23U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_55 = t_0 + 3072U;
                uint vi_59 = e_55 / 256U;
                uint d_24 = e_55 % 256U;
                if(vi_59 >= _S14)
                {
                    break;
                }
                uint _S356 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S357 = vi_59 / hpk_0;
                uint row_27 = _S356 + _S357;
                uint _S358 = decode2Keys_0((&kernelContext_1)->p_1, row_27);
                if(start_0 < _S358)
                {
                    uint _S359 = kvHead_1 * hpk_0;
                    uint _S360 = vi_59 % hpk_0;
                    uint _S361 = decode2Partial_0((&kernelContext_1)->p_1, row_27, _S359 + _S360, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S361 * 256U + d_24)) = acc_0[24U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_56 = t_0 + 3200U;
                uint vi_60 = e_56 / 256U;
                uint d_25 = e_56 % 256U;
                if(vi_60 >= _S14)
                {
                    break;
                }
                uint _S362 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S363 = vi_60 / hpk_0;
                uint row_28 = _S362 + _S363;
                uint _S364 = decode2Keys_0((&kernelContext_1)->p_1, row_28);
                if(start_0 < _S364)
                {
                    uint _S365 = kvHead_1 * hpk_0;
                    uint _S366 = vi_60 % hpk_0;
                    uint _S367 = decode2Partial_0((&kernelContext_1)->p_1, row_28, _S365 + _S366, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S367 * 256U + d_25)) = acc_0[25U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_57 = t_0 + 3328U;
                uint vi_61 = e_57 / 256U;
                uint d_26 = e_57 % 256U;
                if(vi_61 >= _S14)
                {
                    break;
                }
                uint _S368 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S369 = vi_61 / hpk_0;
                uint row_29 = _S368 + _S369;
                uint _S370 = decode2Keys_0((&kernelContext_1)->p_1, row_29);
                if(start_0 < _S370)
                {
                    uint _S371 = kvHead_1 * hpk_0;
                    uint _S372 = vi_61 % hpk_0;
                    uint _S373 = decode2Partial_0((&kernelContext_1)->p_1, row_29, _S371 + _S372, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S373 * 256U + d_26)) = acc_0[26U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_58 = t_0 + 3456U;
                uint vi_62 = e_58 / 256U;
                uint d_27 = e_58 % 256U;
                if(vi_62 >= _S14)
                {
                    break;
                }
                uint _S374 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S375 = vi_62 / hpk_0;
                uint row_30 = _S374 + _S375;
                uint _S376 = decode2Keys_0((&kernelContext_1)->p_1, row_30);
                if(start_0 < _S376)
                {
                    uint _S377 = kvHead_1 * hpk_0;
                    uint _S378 = vi_62 % hpk_0;
                    uint _S379 = decode2Partial_0((&kernelContext_1)->p_1, row_30, _S377 + _S378, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S379 * 256U + d_27)) = acc_0[27U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_59 = t_0 + 3584U;
                uint vi_63 = e_59 / 256U;
                uint d_28 = e_59 % 256U;
                if(vi_63 >= _S14)
                {
                    break;
                }
                uint _S380 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S381 = vi_63 / hpk_0;
                uint row_31 = _S380 + _S381;
                uint _S382 = decode2Keys_0((&kernelContext_1)->p_1, row_31);
                if(start_0 < _S382)
                {
                    uint _S383 = kvHead_1 * hpk_0;
                    uint _S384 = vi_63 % hpk_0;
                    uint _S385 = decode2Partial_0((&kernelContext_1)->p_1, row_31, _S383 + _S384, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S385 * 256U + d_28)) = acc_0[28U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_60 = t_0 + 3712U;
                uint vi_64 = e_60 / 256U;
                uint d_29 = e_60 % 256U;
                if(vi_64 >= _S14)
                {
                    break;
                }
                uint _S386 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S387 = vi_64 / hpk_0;
                uint row_32 = _S386 + _S387;
                uint _S388 = decode2Keys_0((&kernelContext_1)->p_1, row_32);
                if(start_0 < _S388)
                {
                    uint _S389 = kvHead_1 * hpk_0;
                    uint _S390 = vi_64 % hpk_0;
                    uint _S391 = decode2Partial_0((&kernelContext_1)->p_1, row_32, _S389 + _S390, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S391 * 256U + d_29)) = acc_0[29U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_61 = t_0 + 3840U;
                uint vi_65 = e_61 / 256U;
                uint d_30 = e_61 % 256U;
                if(vi_65 >= _S14)
                {
                    break;
                }
                uint _S392 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S393 = vi_65 / hpk_0;
                uint row_33 = _S392 + _S393;
                uint _S394 = decode2Keys_0((&kernelContext_1)->p_1, row_33);
                if(start_0 < _S394)
                {
                    uint _S395 = kvHead_1 * hpk_0;
                    uint _S396 = vi_65 % hpk_0;
                    uint _S397 = decode2Partial_0((&kernelContext_1)->p_1, row_33, _S395 + _S396, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S397 * 256U + d_30)) = acc_0[30U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_62 = t_0 + 3968U;
                uint vi_66 = e_62 / 256U;
                uint d_31 = e_62 % 256U;
                if(vi_66 >= _S14)
                {
                    break;
                }
                uint _S398 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S399 = vi_66 / hpk_0;
                uint row_34 = _S398 + _S399;
                uint _S400 = decode2Keys_0((&kernelContext_1)->p_1, row_34);
                if(start_0 < _S400)
                {
                    uint _S401 = kvHead_1 * hpk_0;
                    uint _S402 = vi_66 % hpk_0;
                    uint _S403 = decode2Partial_0((&kernelContext_1)->p_1, row_34, _S401 + _S402, part_1);
                    *((&kernelContext_1)->partials_0+(_S204 + _S403 * 256U + d_31)) = acc_0[31U];
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

