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
    array<uint, int(1024)> threadgroup* qs_0;
    array<float, int(16)> threadgroup* vm_0;
    array<float, int(16)> threadgroup* vl_0;
    array<uint, int(2048)> threadgroup* kvs_0;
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
    return (_S2 + _S3) * 64U + pr_0;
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

[[kernel]] void attn_decode2_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    threadgroup array<uint, int(1024)> qs_1;
    (&kernelContext_1)->qs_0 = &qs_1;
    threadgroup array<float, int(16)> vm_1;
    (&kernelContext_1)->vm_0 = &vm_1;
    threadgroup array<float, int(16)> vl_1;
    (&kernelContext_1)->vl_0 = &vl_1;
    threadgroup array<uint, int(2048)> kvs_1;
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
        if(w_2 < (_S14 * 64U))
        {
        }
        else
        {
            break;
        }
        uint vi_0 = w_2 / 64U;
        uint pr_1 = w_2 % 64U;
        uint _S17 = kvHead_1 * hpk_0;
        uint _S18 = vi_0 % hpk_0;
        uint head_1 = _S17 + _S18;
        uint _S19 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S20 = vi_0 / hpk_0;
        (*(&kernelContext_1)->qs_0)[w_2] = *((&kernelContext_1)->q_0+((head_1 * (&kernelContext_1)->p_1->queries_0 + (_S19 + _S20)) * 64U + pr_1));
        w_2 = w_2 + 128U;
    }
    if(t_0 < 16U)
    {
        (*(&kernelContext_1)->vm_0)[t_0] = (as_type<float>((4286578688U)));
        (*(&kernelContext_1)->vl_0)[t_0] = 0.0;
    }
    thread array<float, int(16)> acc_0;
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
            uint _S22 = _S21 * 64U;
            _S12 = _S22;
            if(w_2 < _S22)
            {
            }
            else
            {
                break;
            }
            uint _S23 = kvWord_0(kvHead_1, b_2 + w_2 / 64U, w_2 % 64U, &kernelContext_1);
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
                    if(pr_2 < 64U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    uint _S34 = vi_1 * 64U + pr_2;
                    uint qw_0 = (*(&kernelContext_1)->qs_0)[_S34];
                    uint _S35 = jj_0 * 64U + pr_2;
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
            uint _S41 = kvWord_0(kvHead_1, b_2 + w_3 / 64U, w_3 % 64U, &kernelContext_1);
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
        uint vi_3 = t_0 / 128U;
        uint _S44 = t_0 % 128U;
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
                uint w_4 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S44 / 2U];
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
        uint vi_4 = e_1 / 128U;
        uint _S49 = e_1 % 128U;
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
                uint w_5 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S49 / 2U];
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
        uint vi_5 = e_2 / 128U;
        uint _S54 = e_2 % 128U;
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
                uint w_6 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S54 / 2U];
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
        uint vi_6 = e_3 / 128U;
        uint _S59 = e_3 % 128U;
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
                uint w_7 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S59 / 2U];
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
        uint vi_7 = e_4 / 128U;
        uint _S64 = e_4 % 128U;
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
                uint w_8 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S64 / 2U];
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
        uint vi_8 = e_5 / 128U;
        uint _S69 = e_5 % 128U;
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
                uint w_9 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S69 / 2U];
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
        uint vi_9 = e_6 / 128U;
        uint _S74 = e_6 % 128U;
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
                uint w_10 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S74 / 2U];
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
        uint vi_10 = e_7 / 128U;
        uint _S79 = e_7 % 128U;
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
                uint w_11 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S79 / 2U];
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
        uint vi_11 = e_8 / 128U;
        uint _S84 = e_8 % 128U;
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
                uint w_12 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S84 / 2U];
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
        uint vi_12 = e_9 / 128U;
        uint _S89 = e_9 % 128U;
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
                uint w_13 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S89 / 2U];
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
        uint vi_13 = e_10 / 128U;
        uint _S94 = e_10 % 128U;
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
                uint w_14 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S94 / 2U];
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
        uint vi_14 = e_11 / 128U;
        uint _S99 = e_11 % 128U;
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
                uint w_15 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S99 / 2U];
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
        uint vi_15 = e_12 / 128U;
        uint _S104 = e_12 % 128U;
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
                uint w_16 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S104 / 2U];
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
        uint vi_16 = e_13 / 128U;
        uint _S109 = e_13 % 128U;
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
                uint w_17 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S109 / 2U];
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
        uint vi_17 = e_14 / 128U;
        uint _S114 = e_14 % 128U;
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
                uint w_18 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S114 / 2U];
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
        uint vi_18 = e_15 / 128U;
        uint _S119 = e_15 % 128U;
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
                uint w_19 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S119 / 2U];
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
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S124 = decode2AccBase_0((&kernelContext_1)->p_1);
    if(t_0 < _S14)
    {
        uint _S125 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S126 = t_0 / hpk_0;
        uint row_2 = _S125 + _S126;
        uint _S127 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
        if(start_0 < _S127)
        {
            uint _S128 = kvHead_1 * hpk_0;
            uint _S129 = t_0 % hpk_0;
            uint _S130 = decode2Partial_0((&kernelContext_1)->p_1, row_2, _S128 + _S129, part_1);
            uint _S131 = 2U * _S130;
            *((&kernelContext_1)->partials_0+_S131) = (*(&kernelContext_1)->vm_0)[t_0];
            *((&kernelContext_1)->partials_0+(_S131 + 1U)) = (*(&kernelContext_1)->vl_0)[t_0];
        }
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint vi_19 = t_0 / 128U;
                uint d_0 = t_0 % 128U;
                if(vi_19 >= _S14)
                {
                    break;
                }
                uint _S132 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S133 = vi_19 / hpk_0;
                uint row_3 = _S132 + _S133;
                uint _S134 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                if(start_0 < _S134)
                {
                    uint _S135 = kvHead_1 * hpk_0;
                    uint _S136 = vi_19 % hpk_0;
                    uint _S137 = decode2Partial_0((&kernelContext_1)->p_1, row_3, _S135 + _S136, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S137 * 128U + d_0)) = acc_0[0U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_16 = t_0 + 128U;
                uint vi_20 = e_16 / 128U;
                uint d_1 = e_16 % 128U;
                if(vi_20 >= _S14)
                {
                    break;
                }
                uint _S138 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S139 = vi_20 / hpk_0;
                uint row_4 = _S138 + _S139;
                uint _S140 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                if(start_0 < _S140)
                {
                    uint _S141 = kvHead_1 * hpk_0;
                    uint _S142 = vi_20 % hpk_0;
                    uint _S143 = decode2Partial_0((&kernelContext_1)->p_1, row_4, _S141 + _S142, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S143 * 128U + d_1)) = acc_0[1U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_17 = t_0 + 256U;
                uint vi_21 = e_17 / 128U;
                uint d_2 = e_17 % 128U;
                if(vi_21 >= _S14)
                {
                    break;
                }
                uint _S144 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S145 = vi_21 / hpk_0;
                uint row_5 = _S144 + _S145;
                uint _S146 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                if(start_0 < _S146)
                {
                    uint _S147 = kvHead_1 * hpk_0;
                    uint _S148 = vi_21 % hpk_0;
                    uint _S149 = decode2Partial_0((&kernelContext_1)->p_1, row_5, _S147 + _S148, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S149 * 128U + d_2)) = acc_0[2U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_18 = t_0 + 384U;
                uint vi_22 = e_18 / 128U;
                uint d_3 = e_18 % 128U;
                if(vi_22 >= _S14)
                {
                    break;
                }
                uint _S150 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S151 = vi_22 / hpk_0;
                uint row_6 = _S150 + _S151;
                uint _S152 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 < _S152)
                {
                    uint _S153 = kvHead_1 * hpk_0;
                    uint _S154 = vi_22 % hpk_0;
                    uint _S155 = decode2Partial_0((&kernelContext_1)->p_1, row_6, _S153 + _S154, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S155 * 128U + d_3)) = acc_0[3U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_19 = t_0 + 512U;
                uint vi_23 = e_19 / 128U;
                uint d_4 = e_19 % 128U;
                if(vi_23 >= _S14)
                {
                    break;
                }
                uint _S156 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S157 = vi_23 / hpk_0;
                uint row_7 = _S156 + _S157;
                uint _S158 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 < _S158)
                {
                    uint _S159 = kvHead_1 * hpk_0;
                    uint _S160 = vi_23 % hpk_0;
                    uint _S161 = decode2Partial_0((&kernelContext_1)->p_1, row_7, _S159 + _S160, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S161 * 128U + d_4)) = acc_0[4U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_20 = t_0 + 640U;
                uint vi_24 = e_20 / 128U;
                uint d_5 = e_20 % 128U;
                if(vi_24 >= _S14)
                {
                    break;
                }
                uint _S162 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S163 = vi_24 / hpk_0;
                uint row_8 = _S162 + _S163;
                uint _S164 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 < _S164)
                {
                    uint _S165 = kvHead_1 * hpk_0;
                    uint _S166 = vi_24 % hpk_0;
                    uint _S167 = decode2Partial_0((&kernelContext_1)->p_1, row_8, _S165 + _S166, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S167 * 128U + d_5)) = acc_0[5U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_21 = t_0 + 768U;
                uint vi_25 = e_21 / 128U;
                uint d_6 = e_21 % 128U;
                if(vi_25 >= _S14)
                {
                    break;
                }
                uint _S168 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S169 = vi_25 / hpk_0;
                uint row_9 = _S168 + _S169;
                uint _S170 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 < _S170)
                {
                    uint _S171 = kvHead_1 * hpk_0;
                    uint _S172 = vi_25 % hpk_0;
                    uint _S173 = decode2Partial_0((&kernelContext_1)->p_1, row_9, _S171 + _S172, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S173 * 128U + d_6)) = acc_0[6U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_22 = t_0 + 896U;
                uint vi_26 = e_22 / 128U;
                uint d_7 = e_22 % 128U;
                if(vi_26 >= _S14)
                {
                    break;
                }
                uint _S174 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S175 = vi_26 / hpk_0;
                uint row_10 = _S174 + _S175;
                uint _S176 = decode2Keys_0((&kernelContext_1)->p_1, row_10);
                if(start_0 < _S176)
                {
                    uint _S177 = kvHead_1 * hpk_0;
                    uint _S178 = vi_26 % hpk_0;
                    uint _S179 = decode2Partial_0((&kernelContext_1)->p_1, row_10, _S177 + _S178, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S179 * 128U + d_7)) = acc_0[7U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_23 = t_0 + 1024U;
                uint vi_27 = e_23 / 128U;
                uint d_8 = e_23 % 128U;
                if(vi_27 >= _S14)
                {
                    break;
                }
                uint _S180 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S181 = vi_27 / hpk_0;
                uint row_11 = _S180 + _S181;
                uint _S182 = decode2Keys_0((&kernelContext_1)->p_1, row_11);
                if(start_0 < _S182)
                {
                    uint _S183 = kvHead_1 * hpk_0;
                    uint _S184 = vi_27 % hpk_0;
                    uint _S185 = decode2Partial_0((&kernelContext_1)->p_1, row_11, _S183 + _S184, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S185 * 128U + d_8)) = acc_0[8U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_24 = t_0 + 1152U;
                uint vi_28 = e_24 / 128U;
                uint d_9 = e_24 % 128U;
                if(vi_28 >= _S14)
                {
                    break;
                }
                uint _S186 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S187 = vi_28 / hpk_0;
                uint row_12 = _S186 + _S187;
                uint _S188 = decode2Keys_0((&kernelContext_1)->p_1, row_12);
                if(start_0 < _S188)
                {
                    uint _S189 = kvHead_1 * hpk_0;
                    uint _S190 = vi_28 % hpk_0;
                    uint _S191 = decode2Partial_0((&kernelContext_1)->p_1, row_12, _S189 + _S190, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S191 * 128U + d_9)) = acc_0[9U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_25 = t_0 + 1280U;
                uint vi_29 = e_25 / 128U;
                uint d_10 = e_25 % 128U;
                if(vi_29 >= _S14)
                {
                    break;
                }
                uint _S192 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S193 = vi_29 / hpk_0;
                uint row_13 = _S192 + _S193;
                uint _S194 = decode2Keys_0((&kernelContext_1)->p_1, row_13);
                if(start_0 < _S194)
                {
                    uint _S195 = kvHead_1 * hpk_0;
                    uint _S196 = vi_29 % hpk_0;
                    uint _S197 = decode2Partial_0((&kernelContext_1)->p_1, row_13, _S195 + _S196, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S197 * 128U + d_10)) = acc_0[10U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_26 = t_0 + 1408U;
                uint vi_30 = e_26 / 128U;
                uint d_11 = e_26 % 128U;
                if(vi_30 >= _S14)
                {
                    break;
                }
                uint _S198 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S199 = vi_30 / hpk_0;
                uint row_14 = _S198 + _S199;
                uint _S200 = decode2Keys_0((&kernelContext_1)->p_1, row_14);
                if(start_0 < _S200)
                {
                    uint _S201 = kvHead_1 * hpk_0;
                    uint _S202 = vi_30 % hpk_0;
                    uint _S203 = decode2Partial_0((&kernelContext_1)->p_1, row_14, _S201 + _S202, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S203 * 128U + d_11)) = acc_0[11U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_27 = t_0 + 1536U;
                uint vi_31 = e_27 / 128U;
                uint d_12 = e_27 % 128U;
                if(vi_31 >= _S14)
                {
                    break;
                }
                uint _S204 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S205 = vi_31 / hpk_0;
                uint row_15 = _S204 + _S205;
                uint _S206 = decode2Keys_0((&kernelContext_1)->p_1, row_15);
                if(start_0 < _S206)
                {
                    uint _S207 = kvHead_1 * hpk_0;
                    uint _S208 = vi_31 % hpk_0;
                    uint _S209 = decode2Partial_0((&kernelContext_1)->p_1, row_15, _S207 + _S208, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S209 * 128U + d_12)) = acc_0[12U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_28 = t_0 + 1664U;
                uint vi_32 = e_28 / 128U;
                uint d_13 = e_28 % 128U;
                if(vi_32 >= _S14)
                {
                    break;
                }
                uint _S210 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S211 = vi_32 / hpk_0;
                uint row_16 = _S210 + _S211;
                uint _S212 = decode2Keys_0((&kernelContext_1)->p_1, row_16);
                if(start_0 < _S212)
                {
                    uint _S213 = kvHead_1 * hpk_0;
                    uint _S214 = vi_32 % hpk_0;
                    uint _S215 = decode2Partial_0((&kernelContext_1)->p_1, row_16, _S213 + _S214, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S215 * 128U + d_13)) = acc_0[13U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_29 = t_0 + 1792U;
                uint vi_33 = e_29 / 128U;
                uint d_14 = e_29 % 128U;
                if(vi_33 >= _S14)
                {
                    break;
                }
                uint _S216 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S217 = vi_33 / hpk_0;
                uint row_17 = _S216 + _S217;
                uint _S218 = decode2Keys_0((&kernelContext_1)->p_1, row_17);
                if(start_0 < _S218)
                {
                    uint _S219 = kvHead_1 * hpk_0;
                    uint _S220 = vi_33 % hpk_0;
                    uint _S221 = decode2Partial_0((&kernelContext_1)->p_1, row_17, _S219 + _S220, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S221 * 128U + d_14)) = acc_0[14U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_30 = t_0 + 1920U;
                uint vi_34 = e_30 / 128U;
                uint d_15 = e_30 % 128U;
                if(vi_34 >= _S14)
                {
                    break;
                }
                uint _S222 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S223 = vi_34 / hpk_0;
                uint row_18 = _S222 + _S223;
                uint _S224 = decode2Keys_0((&kernelContext_1)->p_1, row_18);
                if(start_0 < _S224)
                {
                    uint _S225 = kvHead_1 * hpk_0;
                    uint _S226 = vi_34 % hpk_0;
                    uint _S227 = decode2Partial_0((&kernelContext_1)->p_1, row_18, _S225 + _S226, part_1);
                    *((&kernelContext_1)->partials_0+(_S124 + _S227 * 128U + d_15)) = acc_0[15U];
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

