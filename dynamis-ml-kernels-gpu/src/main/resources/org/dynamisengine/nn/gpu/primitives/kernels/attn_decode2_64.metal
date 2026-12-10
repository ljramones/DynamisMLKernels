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
    array<uint, int(512)> threadgroup* qs_0;
    array<float, int(16)> threadgroup* vm_0;
    array<float, int(16)> threadgroup* vl_0;
    array<uint, int(1024)> threadgroup* kvs_0;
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
    return (_S2 + _S3) * 32U + pr_0;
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

[[kernel]] void attn_decode2_64(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    threadgroup array<uint, int(512)> qs_1;
    (&kernelContext_1)->qs_0 = &qs_1;
    threadgroup array<float, int(16)> vm_1;
    (&kernelContext_1)->vm_0 = &vm_1;
    threadgroup array<float, int(16)> vl_1;
    (&kernelContext_1)->vl_0 = &vl_1;
    threadgroup array<uint, int(1024)> kvs_1;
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
        uint _S17 = _S14 * 32U;
        _S12 = _S17;
        if(w_2 < _S17)
        {
        }
        else
        {
            break;
        }
        uint vi_0 = w_2 / 32U;
        uint pr_1 = w_2 % 32U;
        uint _S18 = kvHead_1 * hpk_0;
        uint _S19 = vi_0 % hpk_0;
        uint head_1 = _S18 + _S19;
        uint _S20 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S21 = vi_0 / hpk_0;
        (*(&kernelContext_1)->qs_0)[w_2] = *((&kernelContext_1)->q_0+((head_1 * (&kernelContext_1)->p_1->queries_0 + (_S20 + _S21)) * 32U + pr_1));
        w_2 = w_2 + 128U;
    }
    if(t_0 < 16U)
    {
        (*(&kernelContext_1)->vm_0)[t_0] = (as_type<float>((4286578688U)));
        (*(&kernelContext_1)->vl_0)[t_0] = 0.0;
    }
    thread array<float, int(8)> acc_0;
    acc_0[0U] = 0.0;
    acc_0[1U] = 0.0;
    acc_0[2U] = 0.0;
    acc_0[3U] = 0.0;
    acc_0[4U] = 0.0;
    acc_0[5U] = 0.0;
    acc_0[6U] = 0.0;
    acc_0[7U] = 0.0;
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
        uint _S22 = min(32U, _S16 - b_2);
        w_2 = t_0;
        for(;;)
        {
            uint _S23 = _S22 * 32U;
            _S13 = _S23;
            if(w_2 < _S23)
            {
            }
            else
            {
                break;
            }
            uint _S24 = kvWord_0(kvHead_1, b_2 + w_2 / 32U, w_2 % 32U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_2] = *((&kernelContext_1)->k_0+_S24);
            w_2 = w_2 + 128U;
        }
        bool _S25 = t_0 < _S14;
        uint e_0;
        uint pr_2;
        if(_S25)
        {
            uint _S26 = (&kernelContext_1)->p_1->rowFirst_0;
            uint _S27 = t_0 / hpk_0;
            uint _S28 = decode2Keys_0((&kernelContext_1)->p_1, _S26 + _S27);
            uint _S29 = decode2WindowStart_0((&kernelContext_1)->p_1, _S28);
            uint _S30 = max(b_2, _S29);
            uint _S31 = min(b_2 + 32U, min(_S16, _S28));
            bool _S32 = _S30 < _S31;
            if(_S32)
            {
                e_0 = _S30 - b_2;
            }
            else
            {
                e_0 = 0U;
            }
            (*(&kernelContext_1)->vlo_0)[t_0] = e_0;
            if(_S32)
            {
                pr_2 = _S31 - b_2;
            }
            else
            {
                pr_2 = 0U;
            }
            (*(&kernelContext_1)->vhi_0)[t_0] = pr_2;
        }
        float s_0;
        bool _S33;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        e_0 = t_0;
        for(;;)
        {
            if(e_0 < _S12)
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
                _S33 = jj_0 < (*(&kernelContext_1)->vhi_0)[vi_1];
            }
            else
            {
                _S33 = false;
            }
            if(_S33)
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
                    if(pr_2 < 32U)
                    {
                    }
                    else
                    {
                        break;
                    }
                    uint _S34 = vi_1 * 32U + pr_2;
                    uint qw_0 = (*(&kernelContext_1)->qs_0)[_S34];
                    uint _S35 = jj_0 * 32U + pr_2;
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
        if(_S25)
        {
            _S33 = ((*(&kernelContext_1)->vlo_0)[t_0]) < (*(&kernelContext_1)->vhi_0)[t_0];
        }
        else
        {
            _S33 = false;
        }
        float _S36;
        if(_S33)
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
            if(pr_2 < _S12)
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
            if(w_3 < _S13)
            {
            }
            else
            {
                break;
            }
            uint _S41 = kvWord_0(kvHead_1, b_2 + w_3 / 32U, w_3 % 32U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_3] = *((&kernelContext_1)->v_0+_S41);
            w_3 = w_3 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S25)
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
        uint vi_3 = t_0 / 64U;
        uint _S44 = t_0 % 64U;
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
                uint w_4 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S44 / 2U];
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
        uint vi_4 = e_1 / 64U;
        uint _S49 = e_1 % 64U;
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
                uint w_5 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S49 / 2U];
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
        uint vi_5 = e_2 / 64U;
        uint _S54 = e_2 % 64U;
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
                uint w_6 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S54 / 2U];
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
        uint vi_6 = e_3 / 64U;
        uint _S59 = e_3 % 64U;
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
                uint w_7 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S59 / 2U];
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
        uint vi_7 = e_4 / 64U;
        uint _S64 = e_4 % 64U;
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
                uint w_8 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S64 / 2U];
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
        uint vi_8 = e_5 / 64U;
        uint _S69 = e_5 % 64U;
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
                uint w_9 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S69 / 2U];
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
        uint vi_9 = e_6 / 64U;
        uint _S74 = e_6 % 64U;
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
                uint w_10 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S74 / 2U];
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
        uint vi_10 = e_7 / 64U;
        uint _S79 = e_7 % 64U;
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
                uint w_11 = (*(&kernelContext_1)->kvs_0)[jj_2 * 32U + _S79 / 2U];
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
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S84 = decode2AccBase_0((&kernelContext_1)->p_1);
    if(t_0 < _S14)
    {
        uint _S85 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S86 = t_0 / hpk_0;
        uint row_2 = _S85 + _S86;
        uint _S87 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
        if(start_0 < _S87)
        {
            uint _S88 = kvHead_1 * hpk_0;
            uint _S89 = t_0 % hpk_0;
            uint _S90 = decode2Partial_0((&kernelContext_1)->p_1, row_2, _S88 + _S89, part_1);
            uint _S91 = 2U * _S90;
            *((&kernelContext_1)->partials_0+_S91) = (*(&kernelContext_1)->vm_0)[t_0];
            *((&kernelContext_1)->partials_0+(_S91 + 1U)) = (*(&kernelContext_1)->vl_0)[t_0];
        }
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint vi_11 = t_0 / 64U;
                uint d_0 = t_0 % 64U;
                if(vi_11 >= _S14)
                {
                    break;
                }
                uint _S92 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S93 = vi_11 / hpk_0;
                uint row_3 = _S92 + _S93;
                uint _S94 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                if(start_0 < _S94)
                {
                    uint _S95 = kvHead_1 * hpk_0;
                    uint _S96 = vi_11 % hpk_0;
                    uint _S97 = decode2Partial_0((&kernelContext_1)->p_1, row_3, _S95 + _S96, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S97 * 64U + d_0)) = acc_0[0U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_8 = t_0 + 128U;
                uint vi_12 = e_8 / 64U;
                uint d_1 = e_8 % 64U;
                if(vi_12 >= _S14)
                {
                    break;
                }
                uint _S98 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S99 = vi_12 / hpk_0;
                uint row_4 = _S98 + _S99;
                uint _S100 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                if(start_0 < _S100)
                {
                    uint _S101 = kvHead_1 * hpk_0;
                    uint _S102 = vi_12 % hpk_0;
                    uint _S103 = decode2Partial_0((&kernelContext_1)->p_1, row_4, _S101 + _S102, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S103 * 64U + d_1)) = acc_0[1U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_9 = t_0 + 256U;
                uint vi_13 = e_9 / 64U;
                uint d_2 = e_9 % 64U;
                if(vi_13 >= _S14)
                {
                    break;
                }
                uint _S104 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S105 = vi_13 / hpk_0;
                uint row_5 = _S104 + _S105;
                uint _S106 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                if(start_0 < _S106)
                {
                    uint _S107 = kvHead_1 * hpk_0;
                    uint _S108 = vi_13 % hpk_0;
                    uint _S109 = decode2Partial_0((&kernelContext_1)->p_1, row_5, _S107 + _S108, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S109 * 64U + d_2)) = acc_0[2U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_10 = t_0 + 384U;
                uint vi_14 = e_10 / 64U;
                uint d_3 = e_10 % 64U;
                if(vi_14 >= _S14)
                {
                    break;
                }
                uint _S110 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S111 = vi_14 / hpk_0;
                uint row_6 = _S110 + _S111;
                uint _S112 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 < _S112)
                {
                    uint _S113 = kvHead_1 * hpk_0;
                    uint _S114 = vi_14 % hpk_0;
                    uint _S115 = decode2Partial_0((&kernelContext_1)->p_1, row_6, _S113 + _S114, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S115 * 64U + d_3)) = acc_0[3U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_11 = t_0 + 512U;
                uint vi_15 = e_11 / 64U;
                uint d_4 = e_11 % 64U;
                if(vi_15 >= _S14)
                {
                    break;
                }
                uint _S116 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S117 = vi_15 / hpk_0;
                uint row_7 = _S116 + _S117;
                uint _S118 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 < _S118)
                {
                    uint _S119 = kvHead_1 * hpk_0;
                    uint _S120 = vi_15 % hpk_0;
                    uint _S121 = decode2Partial_0((&kernelContext_1)->p_1, row_7, _S119 + _S120, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S121 * 64U + d_4)) = acc_0[4U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_12 = t_0 + 640U;
                uint vi_16 = e_12 / 64U;
                uint d_5 = e_12 % 64U;
                if(vi_16 >= _S14)
                {
                    break;
                }
                uint _S122 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S123 = vi_16 / hpk_0;
                uint row_8 = _S122 + _S123;
                uint _S124 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 < _S124)
                {
                    uint _S125 = kvHead_1 * hpk_0;
                    uint _S126 = vi_16 % hpk_0;
                    uint _S127 = decode2Partial_0((&kernelContext_1)->p_1, row_8, _S125 + _S126, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S127 * 64U + d_5)) = acc_0[5U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_13 = t_0 + 768U;
                uint vi_17 = e_13 / 64U;
                uint d_6 = e_13 % 64U;
                if(vi_17 >= _S14)
                {
                    break;
                }
                uint _S128 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S129 = vi_17 / hpk_0;
                uint row_9 = _S128 + _S129;
                uint _S130 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 < _S130)
                {
                    uint _S131 = kvHead_1 * hpk_0;
                    uint _S132 = vi_17 % hpk_0;
                    uint _S133 = decode2Partial_0((&kernelContext_1)->p_1, row_9, _S131 + _S132, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S133 * 64U + d_6)) = acc_0[6U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_14 = t_0 + 896U;
                uint vi_18 = e_14 / 64U;
                uint d_7 = e_14 % 64U;
                if(vi_18 >= _S14)
                {
                    break;
                }
                uint _S134 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S135 = vi_18 / hpk_0;
                uint row_10 = _S134 + _S135;
                uint _S136 = decode2Keys_0((&kernelContext_1)->p_1, row_10);
                if(start_0 < _S136)
                {
                    uint _S137 = kvHead_1 * hpk_0;
                    uint _S138 = vi_18 % hpk_0;
                    uint _S139 = decode2Partial_0((&kernelContext_1)->p_1, row_10, _S137 + _S138, part_1);
                    *((&kernelContext_1)->partials_0+(_S84 + _S139 * 64U + d_7)) = acc_0[7U];
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

