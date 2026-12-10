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

[[kernel]] void attn_decode2_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    uint _S41;
    uint _S42;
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
    uint _S43 = min((&kernelContext_1)->p_1->rowCount_0 * hpk_0, VTIER_0);
    uint start_0 = part_1 * (&kernelContext_1)->p_1->partSize_0;
    uint _S44 = decode2Keys_0((&kernelContext_1)->p_1, (&kernelContext_1)->p_1->rowFirst_0 + (&kernelContext_1)->p_1->rowCount_0 - 1U);
    if(start_0 >= _S44)
    {
        return;
    }
    uint _S45 = min(start_0 + (&kernelContext_1)->p_1->partSize_0, _S44);
    uint w_2 = t_0;
    for(;;)
    {
        if(w_2 < (_S43 * 64U))
        {
        }
        else
        {
            break;
        }
        uint vi_0 = w_2 / 64U;
        uint pr_1 = w_2 % 64U;
        uint _S46 = kvHead_1 * hpk_0;
        uint _S47 = vi_0 % hpk_0;
        uint head_1 = _S46 + _S47;
        uint _S48 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S49 = vi_0 / hpk_0;
        (*(&kernelContext_1)->qs_0)[w_2] = *((&kernelContext_1)->q_0+((head_1 * (&kernelContext_1)->p_1->queries_0 + (_S48 + _S49)) * 64U + pr_1));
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
        if(b_2 < _S45)
        {
        }
        else
        {
            break;
        }
        uint _S50 = min(32U, _S45 - b_2);
        w_2 = t_0;
        for(;;)
        {
            uint _S51 = _S50 * 64U;
            _S41 = _S51;
            if(w_2 < _S51)
            {
            }
            else
            {
                break;
            }
            uint _S52 = kvWord_0(kvHead_1, b_2 + w_2 / 64U, w_2 % 64U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_2] = *((&kernelContext_1)->k_0+_S52);
            w_2 = w_2 + 128U;
        }
        bool _S53 = t_0 < _S43;
        uint e_0;
        uint e_1;
        if(_S53)
        {
            uint _S54 = (&kernelContext_1)->p_1->rowFirst_0;
            uint _S55 = t_0 / hpk_0;
            uint _S56 = decode2Keys_0((&kernelContext_1)->p_1, _S54 + _S55);
            uint _S57 = decode2WindowStart_0((&kernelContext_1)->p_1, _S56);
            uint _S58 = max(b_2, _S57);
            uint _S59 = min(b_2 + 32U, min(_S45, _S56));
            bool _S60 = _S58 < _S59;
            if(_S60)
            {
                e_0 = _S58 - b_2;
            }
            else
            {
                e_0 = 0U;
            }
            (*(&kernelContext_1)->vlo_0)[t_0] = e_0;
            if(_S60)
            {
                e_1 = _S59 - b_2;
            }
            else
            {
                e_1 = 0U;
            }
            (*(&kernelContext_1)->vhi_0)[t_0] = e_1;
        }
        float s_0;
        bool _S61;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        e_0 = t_0;
        for(;;)
        {
            uint _S62 = _S43 * 32U;
            _S42 = _S62;
            if(e_0 < _S62)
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
                _S61 = jj_0 < (*(&kernelContext_1)->vhi_0)[vi_1];
            }
            else
            {
                _S61 = false;
            }
            if(_S61)
            {
                uint _S63 = vi_1 * 64U;
                uint _S64 = jj_0 * 64U;
                thread array<float, int(32)> lane_1;
                lane_1[0U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 1U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 1U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 1U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 1U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64]), 0.0))));
                lane_1[1U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 3U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 3U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 3U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 3U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 2U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 2U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 2U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 2U]), 0.0))));
                lane_1[2U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 5U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 5U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 5U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 5U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 4U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 4U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 4U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 4U]), 0.0))));
                lane_1[3U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 7U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 7U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 7U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 7U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 6U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 6U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 6U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 6U]), 0.0))));
                lane_1[4U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 9U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 9U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 9U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 9U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 8U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 8U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 8U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 8U]), 0.0))));
                lane_1[5U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 11U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 11U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 11U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 11U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 10U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 10U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 10U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 10U]), 0.0))));
                lane_1[6U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 13U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 13U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 13U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 13U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 12U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 12U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 12U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 12U]), 0.0))));
                lane_1[7U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 15U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 15U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 15U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 15U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 14U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 14U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 14U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 14U]), 0.0))));
                lane_1[8U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 17U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 17U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 17U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 17U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 16U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 16U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 16U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 16U]), 0.0))));
                lane_1[9U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 19U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 19U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 19U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 19U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 18U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 18U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 18U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 18U]), 0.0))));
                lane_1[10U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 21U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 21U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 21U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 21U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 20U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 20U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 20U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 20U]), 0.0))));
                lane_1[11U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 23U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 23U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 23U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 23U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 22U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 22U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 22U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 22U]), 0.0))));
                lane_1[12U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 25U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 25U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 25U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 25U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 24U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 24U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 24U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 24U]), 0.0))));
                lane_1[13U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 27U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 27U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 27U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 27U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 26U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 26U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 26U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 26U]), 0.0))));
                lane_1[14U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 29U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 29U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 29U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 29U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 28U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 28U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 28U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 28U]), 0.0))));
                lane_1[15U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 31U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 31U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 31U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 31U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 30U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 30U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 30U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 30U]), 0.0))));
                lane_1[16U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 33U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 33U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 33U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 33U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 32U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 32U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 32U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 32U]), 0.0))));
                lane_1[17U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 35U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 35U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 35U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 35U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 34U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 34U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 34U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 34U]), 0.0))));
                lane_1[18U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 37U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 37U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 37U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 37U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 36U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 36U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 36U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 36U]), 0.0))));
                lane_1[19U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 39U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 39U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 39U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 39U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 38U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 38U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 38U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 38U]), 0.0))));
                lane_1[20U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 41U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 41U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 41U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 41U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 40U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 40U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 40U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 40U]), 0.0))));
                lane_1[21U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 43U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 43U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 43U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 43U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 42U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 42U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 42U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 42U]), 0.0))));
                lane_1[22U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 45U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 45U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 45U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 45U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 44U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 44U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 44U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 44U]), 0.0))));
                lane_1[23U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 47U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 47U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 47U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 47U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 46U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 46U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 46U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 46U]), 0.0))));
                lane_1[24U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 49U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 49U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 49U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 49U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 48U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 48U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 48U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 48U]), 0.0))));
                lane_1[25U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 51U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 51U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 51U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 51U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 50U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 50U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 50U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 50U]), 0.0))));
                lane_1[26U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 53U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 53U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 53U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 53U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 52U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 52U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 52U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 52U]), 0.0))));
                lane_1[27U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 55U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 55U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 55U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 55U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 54U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 54U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 54U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 54U]), 0.0))));
                lane_1[28U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 57U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 57U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 57U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 57U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 56U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 56U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 56U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 56U]), 0.0))));
                lane_1[29U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 59U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 59U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 59U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 59U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 58U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 58U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 58U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 58U]), 0.0))));
                lane_1[30U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 61U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 61U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 61U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 61U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 60U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 60U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 60U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 60U]), 0.0))));
                lane_1[31U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 63U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 63U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 63U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 63U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 62U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 62U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 62U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 62U]), 0.0))));
                float _S65 = (&kernelContext_1)->p_1->scale_0;
                thread array<float, int(32)> _S66 = lane_1;
                float _S67 = decode2Tree32_0(&_S66);
                s_0 = _S65 * _S67;
            }
            else
            {
                s_0 = 0.0;
            }
            (*(&kernelContext_1)->ss_0)[e_0] = s_0;
            e_0 = e_0 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S53)
        {
            _S61 = ((*(&kernelContext_1)->vlo_0)[t_0]) < (*(&kernelContext_1)->vhi_0)[t_0];
        }
        else
        {
            _S61 = false;
        }
        float _S68;
        if(_S61)
        {
            float _S69 = (as_type<float>((4286578688U)));
            e_1 = (*(&kernelContext_1)->vlo_0)[t_0];
            s_0 = _S69;
            for(;;)
            {
                if(e_1 < (*(&kernelContext_1)->vhi_0)[t_0])
                {
                }
                else
                {
                    break;
                }
                float _S70 = max(s_0, (*(&kernelContext_1)->ss_0)[t_0 * 32U + e_1]);
                e_1 = e_1 + 1U;
                s_0 = _S70;
            }
            float m0_0 = (*(&kernelContext_1)->vm_0)[t_0];
            float _S71 = max((*(&kernelContext_1)->vm_0)[t_0], s_0);
            if(((*(&kernelContext_1)->vm_0)[t_0]) == _S69)
            {
                _S68 = 0.0;
            }
            else
            {
                _S68 = attentionExp_0(m0_0 - _S71);
            }
            (*(&kernelContext_1)->va_0)[t_0] = _S68;
            (*(&kernelContext_1)->vm_0)[t_0] = _S71;
        }
        bool _S72;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        e_1 = t_0;
        for(;;)
        {
            if(e_1 < _S42)
            {
            }
            else
            {
                break;
            }
            uint vi_2 = e_1 / 32U;
            uint jj_1 = e_1 % 32U;
            if(jj_1 >= (*(&kernelContext_1)->vlo_0)[vi_2])
            {
                _S72 = jj_1 < (*(&kernelContext_1)->vhi_0)[vi_2];
            }
            else
            {
                _S72 = false;
            }
            if(_S72)
            {
                (*(&kernelContext_1)->ss_0)[e_1] = attentionExp_0((*(&kernelContext_1)->ss_0)[e_1] - (*(&kernelContext_1)->vm_0)[vi_2]);
            }
            e_1 = e_1 + 128U;
        }
        uint w_3 = t_0;
        for(;;)
        {
            if(w_3 < _S41)
            {
            }
            else
            {
                break;
            }
            uint _S73 = kvWord_0(kvHead_1, b_2 + w_3 / 64U, w_3 % 64U, &kernelContext_1);
            (*(&kernelContext_1)->kvs_0)[w_3] = *((&kernelContext_1)->v_0+_S73);
            w_3 = w_3 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S53)
        {
            _S72 = ((*(&kernelContext_1)->vlo_0)[t_0]) < (*(&kernelContext_1)->vhi_0)[t_0];
        }
        else
        {
            _S72 = false;
        }
        uint jj_2;
        if(_S72)
        {
            float _S74 = (*(&kernelContext_1)->vl_0)[t_0] * (*(&kernelContext_1)->va_0)[t_0];
            jj_2 = (*(&kernelContext_1)->vlo_0)[t_0];
            s_0 = _S74;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[t_0])
                {
                }
                else
                {
                    break;
                }
                float _S75 = s_0 + (*(&kernelContext_1)->ss_0)[t_0 * 32U + jj_2];
                jj_2 = jj_2 + 1U;
                s_0 = _S75;
            }
            (*(&kernelContext_1)->vl_0)[t_0] = s_0;
        }
        uint vi_3 = t_0 / 128U;
        uint _S76 = t_0 % 128U;
        bool _S77;
        if(vi_3 < _S43)
        {
            _S77 = ((*(&kernelContext_1)->vlo_0)[vi_3]) < (*(&kernelContext_1)->vhi_0)[vi_3];
        }
        else
        {
            _S77 = false;
        }
        if(_S77)
        {
            float _S78 = acc_0[0U] * (*(&kernelContext_1)->va_0)[vi_3];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_3];
            s_0 = _S78;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_3])
                {
                }
                else
                {
                    break;
                }
                uint w_4 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S76 / 2U];
                float _S79 = (*(&kernelContext_1)->ss_0)[vi_3 * 32U + jj_2];
                if((_S76 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_4);
                }
                else
                {
                    _S68 = attnLo_0(w_4);
                }
                float _S80 = fma(_S79, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S80;
            }
            acc_0[0U] = s_0;
        }
        uint e_2 = t_0 + 128U;
        uint vi_4 = e_2 / 128U;
        uint _S81 = e_2 % 128U;
        bool _S82;
        if(vi_4 < _S43)
        {
            _S82 = ((*(&kernelContext_1)->vlo_0)[vi_4]) < (*(&kernelContext_1)->vhi_0)[vi_4];
        }
        else
        {
            _S82 = false;
        }
        if(_S82)
        {
            float _S83 = acc_0[1U] * (*(&kernelContext_1)->va_0)[vi_4];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_4];
            s_0 = _S83;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_4])
                {
                }
                else
                {
                    break;
                }
                uint w_5 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S81 / 2U];
                float _S84 = (*(&kernelContext_1)->ss_0)[vi_4 * 32U + jj_2];
                if((_S81 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_5);
                }
                else
                {
                    _S68 = attnLo_0(w_5);
                }
                float _S85 = fma(_S84, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S85;
            }
            acc_0[1U] = s_0;
        }
        uint e_3 = t_0 + 256U;
        uint vi_5 = e_3 / 128U;
        uint _S86 = e_3 % 128U;
        bool _S87;
        if(vi_5 < _S43)
        {
            _S87 = ((*(&kernelContext_1)->vlo_0)[vi_5]) < (*(&kernelContext_1)->vhi_0)[vi_5];
        }
        else
        {
            _S87 = false;
        }
        if(_S87)
        {
            float _S88 = acc_0[2U] * (*(&kernelContext_1)->va_0)[vi_5];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_5];
            s_0 = _S88;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_5])
                {
                }
                else
                {
                    break;
                }
                uint w_6 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S86 / 2U];
                float _S89 = (*(&kernelContext_1)->ss_0)[vi_5 * 32U + jj_2];
                if((_S86 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_6);
                }
                else
                {
                    _S68 = attnLo_0(w_6);
                }
                float _S90 = fma(_S89, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S90;
            }
            acc_0[2U] = s_0;
        }
        uint e_4 = t_0 + 384U;
        uint vi_6 = e_4 / 128U;
        uint _S91 = e_4 % 128U;
        bool _S92;
        if(vi_6 < _S43)
        {
            _S92 = ((*(&kernelContext_1)->vlo_0)[vi_6]) < (*(&kernelContext_1)->vhi_0)[vi_6];
        }
        else
        {
            _S92 = false;
        }
        if(_S92)
        {
            float _S93 = acc_0[3U] * (*(&kernelContext_1)->va_0)[vi_6];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_6];
            s_0 = _S93;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_6])
                {
                }
                else
                {
                    break;
                }
                uint w_7 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S91 / 2U];
                float _S94 = (*(&kernelContext_1)->ss_0)[vi_6 * 32U + jj_2];
                if((_S91 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_7);
                }
                else
                {
                    _S68 = attnLo_0(w_7);
                }
                float _S95 = fma(_S94, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S95;
            }
            acc_0[3U] = s_0;
        }
        uint e_5 = t_0 + 512U;
        uint vi_7 = e_5 / 128U;
        uint _S96 = e_5 % 128U;
        bool _S97;
        if(vi_7 < _S43)
        {
            _S97 = ((*(&kernelContext_1)->vlo_0)[vi_7]) < (*(&kernelContext_1)->vhi_0)[vi_7];
        }
        else
        {
            _S97 = false;
        }
        if(_S97)
        {
            float _S98 = acc_0[4U] * (*(&kernelContext_1)->va_0)[vi_7];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_7];
            s_0 = _S98;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_7])
                {
                }
                else
                {
                    break;
                }
                uint w_8 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S96 / 2U];
                float _S99 = (*(&kernelContext_1)->ss_0)[vi_7 * 32U + jj_2];
                if((_S96 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_8);
                }
                else
                {
                    _S68 = attnLo_0(w_8);
                }
                float _S100 = fma(_S99, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S100;
            }
            acc_0[4U] = s_0;
        }
        uint e_6 = t_0 + 640U;
        uint vi_8 = e_6 / 128U;
        uint _S101 = e_6 % 128U;
        bool _S102;
        if(vi_8 < _S43)
        {
            _S102 = ((*(&kernelContext_1)->vlo_0)[vi_8]) < (*(&kernelContext_1)->vhi_0)[vi_8];
        }
        else
        {
            _S102 = false;
        }
        if(_S102)
        {
            float _S103 = acc_0[5U] * (*(&kernelContext_1)->va_0)[vi_8];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_8];
            s_0 = _S103;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_8])
                {
                }
                else
                {
                    break;
                }
                uint w_9 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S101 / 2U];
                float _S104 = (*(&kernelContext_1)->ss_0)[vi_8 * 32U + jj_2];
                if((_S101 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_9);
                }
                else
                {
                    _S68 = attnLo_0(w_9);
                }
                float _S105 = fma(_S104, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S105;
            }
            acc_0[5U] = s_0;
        }
        uint e_7 = t_0 + 768U;
        uint vi_9 = e_7 / 128U;
        uint _S106 = e_7 % 128U;
        bool _S107;
        if(vi_9 < _S43)
        {
            _S107 = ((*(&kernelContext_1)->vlo_0)[vi_9]) < (*(&kernelContext_1)->vhi_0)[vi_9];
        }
        else
        {
            _S107 = false;
        }
        if(_S107)
        {
            float _S108 = acc_0[6U] * (*(&kernelContext_1)->va_0)[vi_9];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_9];
            s_0 = _S108;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_9])
                {
                }
                else
                {
                    break;
                }
                uint w_10 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S106 / 2U];
                float _S109 = (*(&kernelContext_1)->ss_0)[vi_9 * 32U + jj_2];
                if((_S106 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_10);
                }
                else
                {
                    _S68 = attnLo_0(w_10);
                }
                float _S110 = fma(_S109, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S110;
            }
            acc_0[6U] = s_0;
        }
        uint e_8 = t_0 + 896U;
        uint vi_10 = e_8 / 128U;
        uint _S111 = e_8 % 128U;
        bool _S112;
        if(vi_10 < _S43)
        {
            _S112 = ((*(&kernelContext_1)->vlo_0)[vi_10]) < (*(&kernelContext_1)->vhi_0)[vi_10];
        }
        else
        {
            _S112 = false;
        }
        if(_S112)
        {
            float _S113 = acc_0[7U] * (*(&kernelContext_1)->va_0)[vi_10];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_10];
            s_0 = _S113;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_10])
                {
                }
                else
                {
                    break;
                }
                uint w_11 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S111 / 2U];
                float _S114 = (*(&kernelContext_1)->ss_0)[vi_10 * 32U + jj_2];
                if((_S111 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_11);
                }
                else
                {
                    _S68 = attnLo_0(w_11);
                }
                float _S115 = fma(_S114, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S115;
            }
            acc_0[7U] = s_0;
        }
        uint e_9 = t_0 + 1024U;
        uint vi_11 = e_9 / 128U;
        uint _S116 = e_9 % 128U;
        bool _S117;
        if(vi_11 < _S43)
        {
            _S117 = ((*(&kernelContext_1)->vlo_0)[vi_11]) < (*(&kernelContext_1)->vhi_0)[vi_11];
        }
        else
        {
            _S117 = false;
        }
        if(_S117)
        {
            float _S118 = acc_0[8U] * (*(&kernelContext_1)->va_0)[vi_11];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_11];
            s_0 = _S118;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_11])
                {
                }
                else
                {
                    break;
                }
                uint w_12 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S116 / 2U];
                float _S119 = (*(&kernelContext_1)->ss_0)[vi_11 * 32U + jj_2];
                if((_S116 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_12);
                }
                else
                {
                    _S68 = attnLo_0(w_12);
                }
                float _S120 = fma(_S119, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S120;
            }
            acc_0[8U] = s_0;
        }
        uint e_10 = t_0 + 1152U;
        uint vi_12 = e_10 / 128U;
        uint _S121 = e_10 % 128U;
        bool _S122;
        if(vi_12 < _S43)
        {
            _S122 = ((*(&kernelContext_1)->vlo_0)[vi_12]) < (*(&kernelContext_1)->vhi_0)[vi_12];
        }
        else
        {
            _S122 = false;
        }
        if(_S122)
        {
            float _S123 = acc_0[9U] * (*(&kernelContext_1)->va_0)[vi_12];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_12];
            s_0 = _S123;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_12])
                {
                }
                else
                {
                    break;
                }
                uint w_13 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S121 / 2U];
                float _S124 = (*(&kernelContext_1)->ss_0)[vi_12 * 32U + jj_2];
                if((_S121 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_13);
                }
                else
                {
                    _S68 = attnLo_0(w_13);
                }
                float _S125 = fma(_S124, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S125;
            }
            acc_0[9U] = s_0;
        }
        uint e_11 = t_0 + 1280U;
        uint vi_13 = e_11 / 128U;
        uint _S126 = e_11 % 128U;
        bool _S127;
        if(vi_13 < _S43)
        {
            _S127 = ((*(&kernelContext_1)->vlo_0)[vi_13]) < (*(&kernelContext_1)->vhi_0)[vi_13];
        }
        else
        {
            _S127 = false;
        }
        if(_S127)
        {
            float _S128 = acc_0[10U] * (*(&kernelContext_1)->va_0)[vi_13];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_13];
            s_0 = _S128;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_13])
                {
                }
                else
                {
                    break;
                }
                uint w_14 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S126 / 2U];
                float _S129 = (*(&kernelContext_1)->ss_0)[vi_13 * 32U + jj_2];
                if((_S126 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_14);
                }
                else
                {
                    _S68 = attnLo_0(w_14);
                }
                float _S130 = fma(_S129, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S130;
            }
            acc_0[10U] = s_0;
        }
        uint e_12 = t_0 + 1408U;
        uint vi_14 = e_12 / 128U;
        uint _S131 = e_12 % 128U;
        bool _S132;
        if(vi_14 < _S43)
        {
            _S132 = ((*(&kernelContext_1)->vlo_0)[vi_14]) < (*(&kernelContext_1)->vhi_0)[vi_14];
        }
        else
        {
            _S132 = false;
        }
        if(_S132)
        {
            float _S133 = acc_0[11U] * (*(&kernelContext_1)->va_0)[vi_14];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_14];
            s_0 = _S133;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_14])
                {
                }
                else
                {
                    break;
                }
                uint w_15 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S131 / 2U];
                float _S134 = (*(&kernelContext_1)->ss_0)[vi_14 * 32U + jj_2];
                if((_S131 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_15);
                }
                else
                {
                    _S68 = attnLo_0(w_15);
                }
                float _S135 = fma(_S134, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S135;
            }
            acc_0[11U] = s_0;
        }
        uint e_13 = t_0 + 1536U;
        uint vi_15 = e_13 / 128U;
        uint _S136 = e_13 % 128U;
        bool _S137;
        if(vi_15 < _S43)
        {
            _S137 = ((*(&kernelContext_1)->vlo_0)[vi_15]) < (*(&kernelContext_1)->vhi_0)[vi_15];
        }
        else
        {
            _S137 = false;
        }
        if(_S137)
        {
            float _S138 = acc_0[12U] * (*(&kernelContext_1)->va_0)[vi_15];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_15];
            s_0 = _S138;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_15])
                {
                }
                else
                {
                    break;
                }
                uint w_16 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S136 / 2U];
                float _S139 = (*(&kernelContext_1)->ss_0)[vi_15 * 32U + jj_2];
                if((_S136 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_16);
                }
                else
                {
                    _S68 = attnLo_0(w_16);
                }
                float _S140 = fma(_S139, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S140;
            }
            acc_0[12U] = s_0;
        }
        uint e_14 = t_0 + 1664U;
        uint vi_16 = e_14 / 128U;
        uint _S141 = e_14 % 128U;
        bool _S142;
        if(vi_16 < _S43)
        {
            _S142 = ((*(&kernelContext_1)->vlo_0)[vi_16]) < (*(&kernelContext_1)->vhi_0)[vi_16];
        }
        else
        {
            _S142 = false;
        }
        if(_S142)
        {
            float _S143 = acc_0[13U] * (*(&kernelContext_1)->va_0)[vi_16];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_16];
            s_0 = _S143;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_16])
                {
                }
                else
                {
                    break;
                }
                uint w_17 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S141 / 2U];
                float _S144 = (*(&kernelContext_1)->ss_0)[vi_16 * 32U + jj_2];
                if((_S141 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_17);
                }
                else
                {
                    _S68 = attnLo_0(w_17);
                }
                float _S145 = fma(_S144, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S145;
            }
            acc_0[13U] = s_0;
        }
        uint e_15 = t_0 + 1792U;
        uint vi_17 = e_15 / 128U;
        uint _S146 = e_15 % 128U;
        bool _S147;
        if(vi_17 < _S43)
        {
            _S147 = ((*(&kernelContext_1)->vlo_0)[vi_17]) < (*(&kernelContext_1)->vhi_0)[vi_17];
        }
        else
        {
            _S147 = false;
        }
        if(_S147)
        {
            float _S148 = acc_0[14U] * (*(&kernelContext_1)->va_0)[vi_17];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_17];
            s_0 = _S148;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_17])
                {
                }
                else
                {
                    break;
                }
                uint w_18 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S146 / 2U];
                float _S149 = (*(&kernelContext_1)->ss_0)[vi_17 * 32U + jj_2];
                if((_S146 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_18);
                }
                else
                {
                    _S68 = attnLo_0(w_18);
                }
                float _S150 = fma(_S149, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S150;
            }
            acc_0[14U] = s_0;
        }
        uint e_16 = t_0 + 1920U;
        uint vi_18 = e_16 / 128U;
        uint _S151 = e_16 % 128U;
        bool _S152;
        if(vi_18 < _S43)
        {
            _S152 = ((*(&kernelContext_1)->vlo_0)[vi_18]) < (*(&kernelContext_1)->vhi_0)[vi_18];
        }
        else
        {
            _S152 = false;
        }
        if(_S152)
        {
            float _S153 = acc_0[15U] * (*(&kernelContext_1)->va_0)[vi_18];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_18];
            s_0 = _S153;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_18])
                {
                }
                else
                {
                    break;
                }
                uint w_19 = (*(&kernelContext_1)->kvs_0)[jj_2 * 64U + _S151 / 2U];
                float _S154 = (*(&kernelContext_1)->ss_0)[vi_18 * 32U + jj_2];
                if((_S151 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_19);
                }
                else
                {
                    _S68 = attnLo_0(w_19);
                }
                float _S155 = fma(_S154, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S155;
            }
            acc_0[15U] = s_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S156 = decode2AccBase_0((&kernelContext_1)->p_1);
    if(t_0 < _S43)
    {
        uint _S157 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S158 = t_0 / hpk_0;
        uint row_2 = _S157 + _S158;
        uint _S159 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
        if(start_0 < _S159)
        {
            uint _S160 = kvHead_1 * hpk_0;
            uint _S161 = t_0 % hpk_0;
            uint _S162 = decode2Partial_0((&kernelContext_1)->p_1, row_2, _S160 + _S161, part_1);
            uint _S163 = 2U * _S162;
            *((&kernelContext_1)->partials_0+_S163) = (*(&kernelContext_1)->vm_0)[t_0];
            *((&kernelContext_1)->partials_0+(_S163 + 1U)) = (*(&kernelContext_1)->vl_0)[t_0];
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
                if(vi_19 >= _S43)
                {
                    break;
                }
                uint _S164 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S165 = vi_19 / hpk_0;
                uint row_3 = _S164 + _S165;
                uint _S166 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                if(start_0 < _S166)
                {
                    uint _S167 = kvHead_1 * hpk_0;
                    uint _S168 = vi_19 % hpk_0;
                    uint _S169 = decode2Partial_0((&kernelContext_1)->p_1, row_3, _S167 + _S168, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S169 * 128U + d_0)) = acc_0[0U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_17 = t_0 + 128U;
                uint vi_20 = e_17 / 128U;
                uint d_1 = e_17 % 128U;
                if(vi_20 >= _S43)
                {
                    break;
                }
                uint _S170 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S171 = vi_20 / hpk_0;
                uint row_4 = _S170 + _S171;
                uint _S172 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                if(start_0 < _S172)
                {
                    uint _S173 = kvHead_1 * hpk_0;
                    uint _S174 = vi_20 % hpk_0;
                    uint _S175 = decode2Partial_0((&kernelContext_1)->p_1, row_4, _S173 + _S174, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S175 * 128U + d_1)) = acc_0[1U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_18 = t_0 + 256U;
                uint vi_21 = e_18 / 128U;
                uint d_2 = e_18 % 128U;
                if(vi_21 >= _S43)
                {
                    break;
                }
                uint _S176 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S177 = vi_21 / hpk_0;
                uint row_5 = _S176 + _S177;
                uint _S178 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                if(start_0 < _S178)
                {
                    uint _S179 = kvHead_1 * hpk_0;
                    uint _S180 = vi_21 % hpk_0;
                    uint _S181 = decode2Partial_0((&kernelContext_1)->p_1, row_5, _S179 + _S180, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S181 * 128U + d_2)) = acc_0[2U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_19 = t_0 + 384U;
                uint vi_22 = e_19 / 128U;
                uint d_3 = e_19 % 128U;
                if(vi_22 >= _S43)
                {
                    break;
                }
                uint _S182 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S183 = vi_22 / hpk_0;
                uint row_6 = _S182 + _S183;
                uint _S184 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 < _S184)
                {
                    uint _S185 = kvHead_1 * hpk_0;
                    uint _S186 = vi_22 % hpk_0;
                    uint _S187 = decode2Partial_0((&kernelContext_1)->p_1, row_6, _S185 + _S186, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S187 * 128U + d_3)) = acc_0[3U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_20 = t_0 + 512U;
                uint vi_23 = e_20 / 128U;
                uint d_4 = e_20 % 128U;
                if(vi_23 >= _S43)
                {
                    break;
                }
                uint _S188 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S189 = vi_23 / hpk_0;
                uint row_7 = _S188 + _S189;
                uint _S190 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 < _S190)
                {
                    uint _S191 = kvHead_1 * hpk_0;
                    uint _S192 = vi_23 % hpk_0;
                    uint _S193 = decode2Partial_0((&kernelContext_1)->p_1, row_7, _S191 + _S192, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S193 * 128U + d_4)) = acc_0[4U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_21 = t_0 + 640U;
                uint vi_24 = e_21 / 128U;
                uint d_5 = e_21 % 128U;
                if(vi_24 >= _S43)
                {
                    break;
                }
                uint _S194 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S195 = vi_24 / hpk_0;
                uint row_8 = _S194 + _S195;
                uint _S196 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 < _S196)
                {
                    uint _S197 = kvHead_1 * hpk_0;
                    uint _S198 = vi_24 % hpk_0;
                    uint _S199 = decode2Partial_0((&kernelContext_1)->p_1, row_8, _S197 + _S198, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S199 * 128U + d_5)) = acc_0[5U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_22 = t_0 + 768U;
                uint vi_25 = e_22 / 128U;
                uint d_6 = e_22 % 128U;
                if(vi_25 >= _S43)
                {
                    break;
                }
                uint _S200 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S201 = vi_25 / hpk_0;
                uint row_9 = _S200 + _S201;
                uint _S202 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 < _S202)
                {
                    uint _S203 = kvHead_1 * hpk_0;
                    uint _S204 = vi_25 % hpk_0;
                    uint _S205 = decode2Partial_0((&kernelContext_1)->p_1, row_9, _S203 + _S204, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S205 * 128U + d_6)) = acc_0[6U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_23 = t_0 + 896U;
                uint vi_26 = e_23 / 128U;
                uint d_7 = e_23 % 128U;
                if(vi_26 >= _S43)
                {
                    break;
                }
                uint _S206 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S207 = vi_26 / hpk_0;
                uint row_10 = _S206 + _S207;
                uint _S208 = decode2Keys_0((&kernelContext_1)->p_1, row_10);
                if(start_0 < _S208)
                {
                    uint _S209 = kvHead_1 * hpk_0;
                    uint _S210 = vi_26 % hpk_0;
                    uint _S211 = decode2Partial_0((&kernelContext_1)->p_1, row_10, _S209 + _S210, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S211 * 128U + d_7)) = acc_0[7U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_24 = t_0 + 1024U;
                uint vi_27 = e_24 / 128U;
                uint d_8 = e_24 % 128U;
                if(vi_27 >= _S43)
                {
                    break;
                }
                uint _S212 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S213 = vi_27 / hpk_0;
                uint row_11 = _S212 + _S213;
                uint _S214 = decode2Keys_0((&kernelContext_1)->p_1, row_11);
                if(start_0 < _S214)
                {
                    uint _S215 = kvHead_1 * hpk_0;
                    uint _S216 = vi_27 % hpk_0;
                    uint _S217 = decode2Partial_0((&kernelContext_1)->p_1, row_11, _S215 + _S216, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S217 * 128U + d_8)) = acc_0[8U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_25 = t_0 + 1152U;
                uint vi_28 = e_25 / 128U;
                uint d_9 = e_25 % 128U;
                if(vi_28 >= _S43)
                {
                    break;
                }
                uint _S218 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S219 = vi_28 / hpk_0;
                uint row_12 = _S218 + _S219;
                uint _S220 = decode2Keys_0((&kernelContext_1)->p_1, row_12);
                if(start_0 < _S220)
                {
                    uint _S221 = kvHead_1 * hpk_0;
                    uint _S222 = vi_28 % hpk_0;
                    uint _S223 = decode2Partial_0((&kernelContext_1)->p_1, row_12, _S221 + _S222, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S223 * 128U + d_9)) = acc_0[9U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_26 = t_0 + 1280U;
                uint vi_29 = e_26 / 128U;
                uint d_10 = e_26 % 128U;
                if(vi_29 >= _S43)
                {
                    break;
                }
                uint _S224 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S225 = vi_29 / hpk_0;
                uint row_13 = _S224 + _S225;
                uint _S226 = decode2Keys_0((&kernelContext_1)->p_1, row_13);
                if(start_0 < _S226)
                {
                    uint _S227 = kvHead_1 * hpk_0;
                    uint _S228 = vi_29 % hpk_0;
                    uint _S229 = decode2Partial_0((&kernelContext_1)->p_1, row_13, _S227 + _S228, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S229 * 128U + d_10)) = acc_0[10U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_27 = t_0 + 1408U;
                uint vi_30 = e_27 / 128U;
                uint d_11 = e_27 % 128U;
                if(vi_30 >= _S43)
                {
                    break;
                }
                uint _S230 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S231 = vi_30 / hpk_0;
                uint row_14 = _S230 + _S231;
                uint _S232 = decode2Keys_0((&kernelContext_1)->p_1, row_14);
                if(start_0 < _S232)
                {
                    uint _S233 = kvHead_1 * hpk_0;
                    uint _S234 = vi_30 % hpk_0;
                    uint _S235 = decode2Partial_0((&kernelContext_1)->p_1, row_14, _S233 + _S234, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S235 * 128U + d_11)) = acc_0[11U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_28 = t_0 + 1536U;
                uint vi_31 = e_28 / 128U;
                uint d_12 = e_28 % 128U;
                if(vi_31 >= _S43)
                {
                    break;
                }
                uint _S236 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S237 = vi_31 / hpk_0;
                uint row_15 = _S236 + _S237;
                uint _S238 = decode2Keys_0((&kernelContext_1)->p_1, row_15);
                if(start_0 < _S238)
                {
                    uint _S239 = kvHead_1 * hpk_0;
                    uint _S240 = vi_31 % hpk_0;
                    uint _S241 = decode2Partial_0((&kernelContext_1)->p_1, row_15, _S239 + _S240, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S241 * 128U + d_12)) = acc_0[12U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_29 = t_0 + 1664U;
                uint vi_32 = e_29 / 128U;
                uint d_13 = e_29 % 128U;
                if(vi_32 >= _S43)
                {
                    break;
                }
                uint _S242 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S243 = vi_32 / hpk_0;
                uint row_16 = _S242 + _S243;
                uint _S244 = decode2Keys_0((&kernelContext_1)->p_1, row_16);
                if(start_0 < _S244)
                {
                    uint _S245 = kvHead_1 * hpk_0;
                    uint _S246 = vi_32 % hpk_0;
                    uint _S247 = decode2Partial_0((&kernelContext_1)->p_1, row_16, _S245 + _S246, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S247 * 128U + d_13)) = acc_0[13U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_30 = t_0 + 1792U;
                uint vi_33 = e_30 / 128U;
                uint d_14 = e_30 % 128U;
                if(vi_33 >= _S43)
                {
                    break;
                }
                uint _S248 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S249 = vi_33 / hpk_0;
                uint row_17 = _S248 + _S249;
                uint _S250 = decode2Keys_0((&kernelContext_1)->p_1, row_17);
                if(start_0 < _S250)
                {
                    uint _S251 = kvHead_1 * hpk_0;
                    uint _S252 = vi_33 % hpk_0;
                    uint _S253 = decode2Partial_0((&kernelContext_1)->p_1, row_17, _S251 + _S252, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S253 * 128U + d_14)) = acc_0[14U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_31 = t_0 + 1920U;
                uint vi_34 = e_31 / 128U;
                uint d_15 = e_31 % 128U;
                if(vi_34 >= _S43)
                {
                    break;
                }
                uint _S254 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S255 = vi_34 / hpk_0;
                uint row_18 = _S254 + _S255;
                uint _S256 = decode2Keys_0((&kernelContext_1)->p_1, row_18);
                if(start_0 < _S256)
                {
                    uint _S257 = kvHead_1 * hpk_0;
                    uint _S258 = vi_34 % hpk_0;
                    uint _S259 = decode2Partial_0((&kernelContext_1)->p_1, row_18, _S257 + _S258, part_1);
                    *((&kernelContext_1)->partials_0+(_S156 + _S259 * 128U + d_15)) = acc_0[15U];
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

