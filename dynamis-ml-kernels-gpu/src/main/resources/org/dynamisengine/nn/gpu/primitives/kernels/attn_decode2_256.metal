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

[[kernel]] void attn_decode2_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(5)]], uint device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
        if(w_2 < (_S43 * 128U))
        {
        }
        else
        {
            break;
        }
        uint vi_0 = w_2 / 128U;
        uint pr_1 = w_2 % 128U;
        uint _S46 = kvHead_1 * hpk_0;
        uint _S47 = vi_0 % hpk_0;
        uint head_1 = _S46 + _S47;
        uint _S48 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S49 = vi_0 / hpk_0;
        (*(&kernelContext_1)->qs_0)[w_2] = *((&kernelContext_1)->q_0+((head_1 * (&kernelContext_1)->p_1->queries_0 + (_S48 + _S49)) * 128U + pr_1));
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
            uint _S51 = _S50 * 128U;
            _S41 = _S51;
            if(w_2 < _S51)
            {
            }
            else
            {
                break;
            }
            uint _S52 = kvWord_0(kvHead_1, b_2 + w_2 / 128U, w_2 % 128U, &kernelContext_1);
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
                uint _S63 = vi_1 * 128U;
                uint _S64 = jj_0 * 128U;
                thread array<float, int(32)> lane_1;
                lane_1[0U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 3U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 3U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 3U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 3U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 2U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 2U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 2U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 2U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 1U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 1U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 1U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 1U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64]), 0.0))))))));
                lane_1[1U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 7U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 7U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 7U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 7U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 6U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 6U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 6U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 6U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 5U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 5U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 5U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 5U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 4U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 4U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 4U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 4U]), 0.0))))))));
                lane_1[2U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 11U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 11U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 11U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 11U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 10U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 10U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 10U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 10U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 9U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 9U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 9U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 9U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 8U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 8U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 8U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 8U]), 0.0))))))));
                lane_1[3U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 15U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 15U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 15U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 15U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 14U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 14U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 14U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 14U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 13U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 13U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 13U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 13U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 12U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 12U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 12U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 12U]), 0.0))))))));
                lane_1[4U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 19U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 19U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 19U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 19U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 18U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 18U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 18U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 18U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 17U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 17U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 17U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 17U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 16U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 16U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 16U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 16U]), 0.0))))))));
                lane_1[5U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 23U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 23U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 23U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 23U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 22U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 22U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 22U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 22U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 21U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 21U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 21U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 21U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 20U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 20U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 20U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 20U]), 0.0))))))));
                lane_1[6U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 27U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 27U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 27U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 27U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 26U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 26U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 26U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 26U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 25U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 25U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 25U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 25U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 24U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 24U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 24U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 24U]), 0.0))))))));
                lane_1[7U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 31U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 31U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 31U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 31U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 30U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 30U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 30U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 30U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 29U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 29U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 29U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 29U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 28U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 28U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 28U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 28U]), 0.0))))))));
                lane_1[8U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 35U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 35U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 35U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 35U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 34U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 34U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 34U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 34U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 33U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 33U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 33U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 33U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 32U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 32U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 32U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 32U]), 0.0))))))));
                lane_1[9U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 39U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 39U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 39U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 39U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 38U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 38U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 38U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 38U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 37U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 37U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 37U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 37U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 36U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 36U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 36U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 36U]), 0.0))))))));
                lane_1[10U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 43U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 43U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 43U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 43U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 42U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 42U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 42U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 42U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 41U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 41U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 41U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 41U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 40U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 40U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 40U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 40U]), 0.0))))))));
                lane_1[11U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 47U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 47U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 47U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 47U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 46U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 46U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 46U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 46U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 45U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 45U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 45U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 45U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 44U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 44U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 44U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 44U]), 0.0))))))));
                lane_1[12U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 51U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 51U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 51U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 51U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 50U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 50U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 50U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 50U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 49U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 49U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 49U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 49U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 48U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 48U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 48U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 48U]), 0.0))))))));
                lane_1[13U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 55U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 55U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 55U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 55U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 54U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 54U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 54U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 54U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 53U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 53U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 53U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 53U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 52U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 52U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 52U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 52U]), 0.0))))))));
                lane_1[14U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 59U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 59U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 59U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 59U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 58U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 58U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 58U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 58U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 57U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 57U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 57U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 57U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 56U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 56U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 56U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 56U]), 0.0))))))));
                lane_1[15U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 63U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 63U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 63U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 63U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 62U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 62U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 62U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 62U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 61U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 61U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 61U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 61U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 60U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 60U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 60U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 60U]), 0.0))))))));
                lane_1[16U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 67U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 67U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 67U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 67U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 66U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 66U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 66U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 66U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 65U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 65U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 65U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 65U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 64U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 64U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 64U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 64U]), 0.0))))))));
                lane_1[17U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 71U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 71U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 71U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 71U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 70U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 70U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 70U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 70U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 69U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 69U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 69U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 69U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 68U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 68U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 68U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 68U]), 0.0))))))));
                lane_1[18U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 75U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 75U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 75U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 75U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 74U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 74U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 74U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 74U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 73U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 73U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 73U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 73U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 72U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 72U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 72U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 72U]), 0.0))))))));
                lane_1[19U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 79U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 79U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 79U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 79U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 78U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 78U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 78U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 78U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 77U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 77U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 77U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 77U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 76U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 76U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 76U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 76U]), 0.0))))))));
                lane_1[20U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 83U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 83U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 83U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 83U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 82U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 82U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 82U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 82U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 81U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 81U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 81U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 81U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 80U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 80U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 80U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 80U]), 0.0))))))));
                lane_1[21U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 87U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 87U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 87U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 87U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 86U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 86U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 86U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 86U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 85U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 85U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 85U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 85U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 84U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 84U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 84U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 84U]), 0.0))))))));
                lane_1[22U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 91U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 91U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 91U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 91U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 90U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 90U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 90U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 90U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 89U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 89U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 89U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 89U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 88U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 88U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 88U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 88U]), 0.0))))))));
                lane_1[23U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 95U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 95U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 95U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 95U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 94U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 94U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 94U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 94U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 93U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 93U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 93U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 93U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 92U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 92U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 92U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 92U]), 0.0))))))));
                lane_1[24U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 99U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 99U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 99U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 99U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 98U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 98U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 98U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 98U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 97U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 97U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 97U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 97U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 96U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 96U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 96U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 96U]), 0.0))))))));
                lane_1[25U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 103U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 103U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 103U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 103U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 102U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 102U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 102U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 102U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 101U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 101U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 101U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 101U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 100U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 100U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 100U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 100U]), 0.0))))))));
                lane_1[26U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 107U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 107U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 107U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 107U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 106U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 106U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 106U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 106U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 105U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 105U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 105U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 105U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 104U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 104U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 104U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 104U]), 0.0))))))));
                lane_1[27U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 111U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 111U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 111U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 111U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 110U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 110U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 110U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 110U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 109U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 109U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 109U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 109U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 108U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 108U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 108U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 108U]), 0.0))))))));
                lane_1[28U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 115U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 115U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 115U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 115U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 114U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 114U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 114U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 114U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 113U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 113U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 113U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 113U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 112U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 112U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 112U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 112U]), 0.0))))))));
                lane_1[29U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 119U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 119U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 119U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 119U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 118U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 118U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 118U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 118U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 117U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 117U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 117U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 117U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 116U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 116U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 116U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 116U]), 0.0))))))));
                lane_1[30U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 123U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 123U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 123U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 123U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 122U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 122U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 122U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 122U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 121U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 121U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 121U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 121U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 120U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 120U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 120U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 120U]), 0.0))))))));
                lane_1[31U] = fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 127U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 127U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 127U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 127U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 126U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 126U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 126U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 126U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 125U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 125U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 125U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 125U]), fma(attnHi_0((*(&kernelContext_1)->qs_0)[_S63 + 124U]), attnHi_0((*(&kernelContext_1)->kvs_0)[_S64 + 124U]), fma(attnLo_0((*(&kernelContext_1)->qs_0)[_S63 + 124U]), attnLo_0((*(&kernelContext_1)->kvs_0)[_S64 + 124U]), 0.0))))))));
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
            uint _S73 = kvWord_0(kvHead_1, b_2 + w_3 / 128U, w_3 % 128U, &kernelContext_1);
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
        uint vi_3 = t_0 / 256U;
        uint _S76 = t_0 % 256U;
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
                uint w_4 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S76 / 2U];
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
        uint vi_4 = e_2 / 256U;
        uint _S81 = e_2 % 256U;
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
                uint w_5 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S81 / 2U];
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
        uint vi_5 = e_3 / 256U;
        uint _S86 = e_3 % 256U;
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
                uint w_6 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S86 / 2U];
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
        uint vi_6 = e_4 / 256U;
        uint _S91 = e_4 % 256U;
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
                uint w_7 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S91 / 2U];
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
        uint vi_7 = e_5 / 256U;
        uint _S96 = e_5 % 256U;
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
                uint w_8 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S96 / 2U];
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
        uint vi_8 = e_6 / 256U;
        uint _S101 = e_6 % 256U;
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
                uint w_9 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S101 / 2U];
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
        uint vi_9 = e_7 / 256U;
        uint _S106 = e_7 % 256U;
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
                uint w_10 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S106 / 2U];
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
        uint vi_10 = e_8 / 256U;
        uint _S111 = e_8 % 256U;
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
                uint w_11 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S111 / 2U];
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
        uint vi_11 = e_9 / 256U;
        uint _S116 = e_9 % 256U;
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
                uint w_12 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S116 / 2U];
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
        uint vi_12 = e_10 / 256U;
        uint _S121 = e_10 % 256U;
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
                uint w_13 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S121 / 2U];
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
        uint vi_13 = e_11 / 256U;
        uint _S126 = e_11 % 256U;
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
                uint w_14 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S126 / 2U];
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
        uint vi_14 = e_12 / 256U;
        uint _S131 = e_12 % 256U;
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
                uint w_15 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S131 / 2U];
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
        uint vi_15 = e_13 / 256U;
        uint _S136 = e_13 % 256U;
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
                uint w_16 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S136 / 2U];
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
        uint vi_16 = e_14 / 256U;
        uint _S141 = e_14 % 256U;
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
                uint w_17 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S141 / 2U];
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
        uint vi_17 = e_15 / 256U;
        uint _S146 = e_15 % 256U;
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
                uint w_18 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S146 / 2U];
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
        uint vi_18 = e_16 / 256U;
        uint _S151 = e_16 % 256U;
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
                uint w_19 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S151 / 2U];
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
        uint e_17 = t_0 + 2048U;
        uint vi_19 = e_17 / 256U;
        uint _S156 = e_17 % 256U;
        bool _S157;
        if(vi_19 < _S43)
        {
            _S157 = ((*(&kernelContext_1)->vlo_0)[vi_19]) < (*(&kernelContext_1)->vhi_0)[vi_19];
        }
        else
        {
            _S157 = false;
        }
        if(_S157)
        {
            float _S158 = acc_0[16U] * (*(&kernelContext_1)->va_0)[vi_19];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_19];
            s_0 = _S158;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_19])
                {
                }
                else
                {
                    break;
                }
                uint w_20 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S156 / 2U];
                float _S159 = (*(&kernelContext_1)->ss_0)[vi_19 * 32U + jj_2];
                if((_S156 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_20);
                }
                else
                {
                    _S68 = attnLo_0(w_20);
                }
                float _S160 = fma(_S159, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S160;
            }
            acc_0[16U] = s_0;
        }
        uint e_18 = t_0 + 2176U;
        uint vi_20 = e_18 / 256U;
        uint _S161 = e_18 % 256U;
        bool _S162;
        if(vi_20 < _S43)
        {
            _S162 = ((*(&kernelContext_1)->vlo_0)[vi_20]) < (*(&kernelContext_1)->vhi_0)[vi_20];
        }
        else
        {
            _S162 = false;
        }
        if(_S162)
        {
            float _S163 = acc_0[17U] * (*(&kernelContext_1)->va_0)[vi_20];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_20];
            s_0 = _S163;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_20])
                {
                }
                else
                {
                    break;
                }
                uint w_21 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S161 / 2U];
                float _S164 = (*(&kernelContext_1)->ss_0)[vi_20 * 32U + jj_2];
                if((_S161 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_21);
                }
                else
                {
                    _S68 = attnLo_0(w_21);
                }
                float _S165 = fma(_S164, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S165;
            }
            acc_0[17U] = s_0;
        }
        uint e_19 = t_0 + 2304U;
        uint vi_21 = e_19 / 256U;
        uint _S166 = e_19 % 256U;
        bool _S167;
        if(vi_21 < _S43)
        {
            _S167 = ((*(&kernelContext_1)->vlo_0)[vi_21]) < (*(&kernelContext_1)->vhi_0)[vi_21];
        }
        else
        {
            _S167 = false;
        }
        if(_S167)
        {
            float _S168 = acc_0[18U] * (*(&kernelContext_1)->va_0)[vi_21];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_21];
            s_0 = _S168;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_21])
                {
                }
                else
                {
                    break;
                }
                uint w_22 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S166 / 2U];
                float _S169 = (*(&kernelContext_1)->ss_0)[vi_21 * 32U + jj_2];
                if((_S166 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_22);
                }
                else
                {
                    _S68 = attnLo_0(w_22);
                }
                float _S170 = fma(_S169, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S170;
            }
            acc_0[18U] = s_0;
        }
        uint e_20 = t_0 + 2432U;
        uint vi_22 = e_20 / 256U;
        uint _S171 = e_20 % 256U;
        bool _S172;
        if(vi_22 < _S43)
        {
            _S172 = ((*(&kernelContext_1)->vlo_0)[vi_22]) < (*(&kernelContext_1)->vhi_0)[vi_22];
        }
        else
        {
            _S172 = false;
        }
        if(_S172)
        {
            float _S173 = acc_0[19U] * (*(&kernelContext_1)->va_0)[vi_22];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_22];
            s_0 = _S173;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_22])
                {
                }
                else
                {
                    break;
                }
                uint w_23 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S171 / 2U];
                float _S174 = (*(&kernelContext_1)->ss_0)[vi_22 * 32U + jj_2];
                if((_S171 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_23);
                }
                else
                {
                    _S68 = attnLo_0(w_23);
                }
                float _S175 = fma(_S174, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S175;
            }
            acc_0[19U] = s_0;
        }
        uint e_21 = t_0 + 2560U;
        uint vi_23 = e_21 / 256U;
        uint _S176 = e_21 % 256U;
        bool _S177;
        if(vi_23 < _S43)
        {
            _S177 = ((*(&kernelContext_1)->vlo_0)[vi_23]) < (*(&kernelContext_1)->vhi_0)[vi_23];
        }
        else
        {
            _S177 = false;
        }
        if(_S177)
        {
            float _S178 = acc_0[20U] * (*(&kernelContext_1)->va_0)[vi_23];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_23];
            s_0 = _S178;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_23])
                {
                }
                else
                {
                    break;
                }
                uint w_24 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S176 / 2U];
                float _S179 = (*(&kernelContext_1)->ss_0)[vi_23 * 32U + jj_2];
                if((_S176 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_24);
                }
                else
                {
                    _S68 = attnLo_0(w_24);
                }
                float _S180 = fma(_S179, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S180;
            }
            acc_0[20U] = s_0;
        }
        uint e_22 = t_0 + 2688U;
        uint vi_24 = e_22 / 256U;
        uint _S181 = e_22 % 256U;
        bool _S182;
        if(vi_24 < _S43)
        {
            _S182 = ((*(&kernelContext_1)->vlo_0)[vi_24]) < (*(&kernelContext_1)->vhi_0)[vi_24];
        }
        else
        {
            _S182 = false;
        }
        if(_S182)
        {
            float _S183 = acc_0[21U] * (*(&kernelContext_1)->va_0)[vi_24];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_24];
            s_0 = _S183;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_24])
                {
                }
                else
                {
                    break;
                }
                uint w_25 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S181 / 2U];
                float _S184 = (*(&kernelContext_1)->ss_0)[vi_24 * 32U + jj_2];
                if((_S181 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_25);
                }
                else
                {
                    _S68 = attnLo_0(w_25);
                }
                float _S185 = fma(_S184, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S185;
            }
            acc_0[21U] = s_0;
        }
        uint e_23 = t_0 + 2816U;
        uint vi_25 = e_23 / 256U;
        uint _S186 = e_23 % 256U;
        bool _S187;
        if(vi_25 < _S43)
        {
            _S187 = ((*(&kernelContext_1)->vlo_0)[vi_25]) < (*(&kernelContext_1)->vhi_0)[vi_25];
        }
        else
        {
            _S187 = false;
        }
        if(_S187)
        {
            float _S188 = acc_0[22U] * (*(&kernelContext_1)->va_0)[vi_25];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_25];
            s_0 = _S188;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_25])
                {
                }
                else
                {
                    break;
                }
                uint w_26 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S186 / 2U];
                float _S189 = (*(&kernelContext_1)->ss_0)[vi_25 * 32U + jj_2];
                if((_S186 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_26);
                }
                else
                {
                    _S68 = attnLo_0(w_26);
                }
                float _S190 = fma(_S189, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S190;
            }
            acc_0[22U] = s_0;
        }
        uint e_24 = t_0 + 2944U;
        uint vi_26 = e_24 / 256U;
        uint _S191 = e_24 % 256U;
        bool _S192;
        if(vi_26 < _S43)
        {
            _S192 = ((*(&kernelContext_1)->vlo_0)[vi_26]) < (*(&kernelContext_1)->vhi_0)[vi_26];
        }
        else
        {
            _S192 = false;
        }
        if(_S192)
        {
            float _S193 = acc_0[23U] * (*(&kernelContext_1)->va_0)[vi_26];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_26];
            s_0 = _S193;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_26])
                {
                }
                else
                {
                    break;
                }
                uint w_27 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S191 / 2U];
                float _S194 = (*(&kernelContext_1)->ss_0)[vi_26 * 32U + jj_2];
                if((_S191 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_27);
                }
                else
                {
                    _S68 = attnLo_0(w_27);
                }
                float _S195 = fma(_S194, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S195;
            }
            acc_0[23U] = s_0;
        }
        uint e_25 = t_0 + 3072U;
        uint vi_27 = e_25 / 256U;
        uint _S196 = e_25 % 256U;
        bool _S197;
        if(vi_27 < _S43)
        {
            _S197 = ((*(&kernelContext_1)->vlo_0)[vi_27]) < (*(&kernelContext_1)->vhi_0)[vi_27];
        }
        else
        {
            _S197 = false;
        }
        if(_S197)
        {
            float _S198 = acc_0[24U] * (*(&kernelContext_1)->va_0)[vi_27];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_27];
            s_0 = _S198;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_27])
                {
                }
                else
                {
                    break;
                }
                uint w_28 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S196 / 2U];
                float _S199 = (*(&kernelContext_1)->ss_0)[vi_27 * 32U + jj_2];
                if((_S196 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_28);
                }
                else
                {
                    _S68 = attnLo_0(w_28);
                }
                float _S200 = fma(_S199, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S200;
            }
            acc_0[24U] = s_0;
        }
        uint e_26 = t_0 + 3200U;
        uint vi_28 = e_26 / 256U;
        uint _S201 = e_26 % 256U;
        bool _S202;
        if(vi_28 < _S43)
        {
            _S202 = ((*(&kernelContext_1)->vlo_0)[vi_28]) < (*(&kernelContext_1)->vhi_0)[vi_28];
        }
        else
        {
            _S202 = false;
        }
        if(_S202)
        {
            float _S203 = acc_0[25U] * (*(&kernelContext_1)->va_0)[vi_28];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_28];
            s_0 = _S203;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_28])
                {
                }
                else
                {
                    break;
                }
                uint w_29 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S201 / 2U];
                float _S204 = (*(&kernelContext_1)->ss_0)[vi_28 * 32U + jj_2];
                if((_S201 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_29);
                }
                else
                {
                    _S68 = attnLo_0(w_29);
                }
                float _S205 = fma(_S204, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S205;
            }
            acc_0[25U] = s_0;
        }
        uint e_27 = t_0 + 3328U;
        uint vi_29 = e_27 / 256U;
        uint _S206 = e_27 % 256U;
        bool _S207;
        if(vi_29 < _S43)
        {
            _S207 = ((*(&kernelContext_1)->vlo_0)[vi_29]) < (*(&kernelContext_1)->vhi_0)[vi_29];
        }
        else
        {
            _S207 = false;
        }
        if(_S207)
        {
            float _S208 = acc_0[26U] * (*(&kernelContext_1)->va_0)[vi_29];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_29];
            s_0 = _S208;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_29])
                {
                }
                else
                {
                    break;
                }
                uint w_30 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S206 / 2U];
                float _S209 = (*(&kernelContext_1)->ss_0)[vi_29 * 32U + jj_2];
                if((_S206 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_30);
                }
                else
                {
                    _S68 = attnLo_0(w_30);
                }
                float _S210 = fma(_S209, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S210;
            }
            acc_0[26U] = s_0;
        }
        uint e_28 = t_0 + 3456U;
        uint vi_30 = e_28 / 256U;
        uint _S211 = e_28 % 256U;
        bool _S212;
        if(vi_30 < _S43)
        {
            _S212 = ((*(&kernelContext_1)->vlo_0)[vi_30]) < (*(&kernelContext_1)->vhi_0)[vi_30];
        }
        else
        {
            _S212 = false;
        }
        if(_S212)
        {
            float _S213 = acc_0[27U] * (*(&kernelContext_1)->va_0)[vi_30];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_30];
            s_0 = _S213;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_30])
                {
                }
                else
                {
                    break;
                }
                uint w_31 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S211 / 2U];
                float _S214 = (*(&kernelContext_1)->ss_0)[vi_30 * 32U + jj_2];
                if((_S211 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_31);
                }
                else
                {
                    _S68 = attnLo_0(w_31);
                }
                float _S215 = fma(_S214, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S215;
            }
            acc_0[27U] = s_0;
        }
        uint e_29 = t_0 + 3584U;
        uint vi_31 = e_29 / 256U;
        uint _S216 = e_29 % 256U;
        bool _S217;
        if(vi_31 < _S43)
        {
            _S217 = ((*(&kernelContext_1)->vlo_0)[vi_31]) < (*(&kernelContext_1)->vhi_0)[vi_31];
        }
        else
        {
            _S217 = false;
        }
        if(_S217)
        {
            float _S218 = acc_0[28U] * (*(&kernelContext_1)->va_0)[vi_31];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_31];
            s_0 = _S218;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_31])
                {
                }
                else
                {
                    break;
                }
                uint w_32 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S216 / 2U];
                float _S219 = (*(&kernelContext_1)->ss_0)[vi_31 * 32U + jj_2];
                if((_S216 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_32);
                }
                else
                {
                    _S68 = attnLo_0(w_32);
                }
                float _S220 = fma(_S219, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S220;
            }
            acc_0[28U] = s_0;
        }
        uint e_30 = t_0 + 3712U;
        uint vi_32 = e_30 / 256U;
        uint _S221 = e_30 % 256U;
        bool _S222;
        if(vi_32 < _S43)
        {
            _S222 = ((*(&kernelContext_1)->vlo_0)[vi_32]) < (*(&kernelContext_1)->vhi_0)[vi_32];
        }
        else
        {
            _S222 = false;
        }
        if(_S222)
        {
            float _S223 = acc_0[29U] * (*(&kernelContext_1)->va_0)[vi_32];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_32];
            s_0 = _S223;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_32])
                {
                }
                else
                {
                    break;
                }
                uint w_33 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S221 / 2U];
                float _S224 = (*(&kernelContext_1)->ss_0)[vi_32 * 32U + jj_2];
                if((_S221 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_33);
                }
                else
                {
                    _S68 = attnLo_0(w_33);
                }
                float _S225 = fma(_S224, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S225;
            }
            acc_0[29U] = s_0;
        }
        uint e_31 = t_0 + 3840U;
        uint vi_33 = e_31 / 256U;
        uint _S226 = e_31 % 256U;
        bool _S227;
        if(vi_33 < _S43)
        {
            _S227 = ((*(&kernelContext_1)->vlo_0)[vi_33]) < (*(&kernelContext_1)->vhi_0)[vi_33];
        }
        else
        {
            _S227 = false;
        }
        if(_S227)
        {
            float _S228 = acc_0[30U] * (*(&kernelContext_1)->va_0)[vi_33];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_33];
            s_0 = _S228;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_33])
                {
                }
                else
                {
                    break;
                }
                uint w_34 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S226 / 2U];
                float _S229 = (*(&kernelContext_1)->ss_0)[vi_33 * 32U + jj_2];
                if((_S226 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_34);
                }
                else
                {
                    _S68 = attnLo_0(w_34);
                }
                float _S230 = fma(_S229, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S230;
            }
            acc_0[30U] = s_0;
        }
        uint e_32 = t_0 + 3968U;
        uint vi_34 = e_32 / 256U;
        uint _S231 = e_32 % 256U;
        bool _S232;
        if(vi_34 < _S43)
        {
            _S232 = ((*(&kernelContext_1)->vlo_0)[vi_34]) < (*(&kernelContext_1)->vhi_0)[vi_34];
        }
        else
        {
            _S232 = false;
        }
        if(_S232)
        {
            float _S233 = acc_0[31U] * (*(&kernelContext_1)->va_0)[vi_34];
            jj_2 = (*(&kernelContext_1)->vlo_0)[vi_34];
            s_0 = _S233;
            for(;;)
            {
                if(jj_2 < (*(&kernelContext_1)->vhi_0)[vi_34])
                {
                }
                else
                {
                    break;
                }
                uint w_35 = (*(&kernelContext_1)->kvs_0)[jj_2 * 128U + _S231 / 2U];
                float _S234 = (*(&kernelContext_1)->ss_0)[vi_34 * 32U + jj_2];
                if((_S231 & 1U) != 0U)
                {
                    _S68 = attnHi_0(w_35);
                }
                else
                {
                    _S68 = attnLo_0(w_35);
                }
                float _S235 = fma(_S234, _S68, s_0);
                jj_2 = jj_2 + 1U;
                s_0 = _S235;
            }
            acc_0[31U] = s_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        b_2 = b_2 + 32U;
    }
    uint _S236 = decode2AccBase_0((&kernelContext_1)->p_1);
    if(t_0 < _S43)
    {
        uint _S237 = (&kernelContext_1)->p_1->rowFirst_0;
        uint _S238 = t_0 / hpk_0;
        uint row_2 = _S237 + _S238;
        uint _S239 = decode2Keys_0((&kernelContext_1)->p_1, row_2);
        if(start_0 < _S239)
        {
            uint _S240 = kvHead_1 * hpk_0;
            uint _S241 = t_0 % hpk_0;
            uint _S242 = decode2Partial_0((&kernelContext_1)->p_1, row_2, _S240 + _S241, part_1);
            uint _S243 = 2U * _S242;
            *((&kernelContext_1)->partials_0+_S243) = (*(&kernelContext_1)->vm_0)[t_0];
            *((&kernelContext_1)->partials_0+(_S243 + 1U)) = (*(&kernelContext_1)->vl_0)[t_0];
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
                if(vi_35 >= _S43)
                {
                    break;
                }
                uint _S244 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S245 = vi_35 / hpk_0;
                uint row_3 = _S244 + _S245;
                uint _S246 = decode2Keys_0((&kernelContext_1)->p_1, row_3);
                if(start_0 < _S246)
                {
                    uint _S247 = kvHead_1 * hpk_0;
                    uint _S248 = vi_35 % hpk_0;
                    uint _S249 = decode2Partial_0((&kernelContext_1)->p_1, row_3, _S247 + _S248, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S249 * 256U + d_0)) = acc_0[0U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_33 = t_0 + 128U;
                uint vi_36 = e_33 / 256U;
                uint d_1 = e_33 % 256U;
                if(vi_36 >= _S43)
                {
                    break;
                }
                uint _S250 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S251 = vi_36 / hpk_0;
                uint row_4 = _S250 + _S251;
                uint _S252 = decode2Keys_0((&kernelContext_1)->p_1, row_4);
                if(start_0 < _S252)
                {
                    uint _S253 = kvHead_1 * hpk_0;
                    uint _S254 = vi_36 % hpk_0;
                    uint _S255 = decode2Partial_0((&kernelContext_1)->p_1, row_4, _S253 + _S254, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S255 * 256U + d_1)) = acc_0[1U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_34 = t_0 + 256U;
                uint vi_37 = e_34 / 256U;
                uint d_2 = e_34 % 256U;
                if(vi_37 >= _S43)
                {
                    break;
                }
                uint _S256 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S257 = vi_37 / hpk_0;
                uint row_5 = _S256 + _S257;
                uint _S258 = decode2Keys_0((&kernelContext_1)->p_1, row_5);
                if(start_0 < _S258)
                {
                    uint _S259 = kvHead_1 * hpk_0;
                    uint _S260 = vi_37 % hpk_0;
                    uint _S261 = decode2Partial_0((&kernelContext_1)->p_1, row_5, _S259 + _S260, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S261 * 256U + d_2)) = acc_0[2U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_35 = t_0 + 384U;
                uint vi_38 = e_35 / 256U;
                uint d_3 = e_35 % 256U;
                if(vi_38 >= _S43)
                {
                    break;
                }
                uint _S262 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S263 = vi_38 / hpk_0;
                uint row_6 = _S262 + _S263;
                uint _S264 = decode2Keys_0((&kernelContext_1)->p_1, row_6);
                if(start_0 < _S264)
                {
                    uint _S265 = kvHead_1 * hpk_0;
                    uint _S266 = vi_38 % hpk_0;
                    uint _S267 = decode2Partial_0((&kernelContext_1)->p_1, row_6, _S265 + _S266, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S267 * 256U + d_3)) = acc_0[3U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_36 = t_0 + 512U;
                uint vi_39 = e_36 / 256U;
                uint d_4 = e_36 % 256U;
                if(vi_39 >= _S43)
                {
                    break;
                }
                uint _S268 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S269 = vi_39 / hpk_0;
                uint row_7 = _S268 + _S269;
                uint _S270 = decode2Keys_0((&kernelContext_1)->p_1, row_7);
                if(start_0 < _S270)
                {
                    uint _S271 = kvHead_1 * hpk_0;
                    uint _S272 = vi_39 % hpk_0;
                    uint _S273 = decode2Partial_0((&kernelContext_1)->p_1, row_7, _S271 + _S272, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S273 * 256U + d_4)) = acc_0[4U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_37 = t_0 + 640U;
                uint vi_40 = e_37 / 256U;
                uint d_5 = e_37 % 256U;
                if(vi_40 >= _S43)
                {
                    break;
                }
                uint _S274 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S275 = vi_40 / hpk_0;
                uint row_8 = _S274 + _S275;
                uint _S276 = decode2Keys_0((&kernelContext_1)->p_1, row_8);
                if(start_0 < _S276)
                {
                    uint _S277 = kvHead_1 * hpk_0;
                    uint _S278 = vi_40 % hpk_0;
                    uint _S279 = decode2Partial_0((&kernelContext_1)->p_1, row_8, _S277 + _S278, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S279 * 256U + d_5)) = acc_0[5U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_38 = t_0 + 768U;
                uint vi_41 = e_38 / 256U;
                uint d_6 = e_38 % 256U;
                if(vi_41 >= _S43)
                {
                    break;
                }
                uint _S280 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S281 = vi_41 / hpk_0;
                uint row_9 = _S280 + _S281;
                uint _S282 = decode2Keys_0((&kernelContext_1)->p_1, row_9);
                if(start_0 < _S282)
                {
                    uint _S283 = kvHead_1 * hpk_0;
                    uint _S284 = vi_41 % hpk_0;
                    uint _S285 = decode2Partial_0((&kernelContext_1)->p_1, row_9, _S283 + _S284, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S285 * 256U + d_6)) = acc_0[6U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_39 = t_0 + 896U;
                uint vi_42 = e_39 / 256U;
                uint d_7 = e_39 % 256U;
                if(vi_42 >= _S43)
                {
                    break;
                }
                uint _S286 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S287 = vi_42 / hpk_0;
                uint row_10 = _S286 + _S287;
                uint _S288 = decode2Keys_0((&kernelContext_1)->p_1, row_10);
                if(start_0 < _S288)
                {
                    uint _S289 = kvHead_1 * hpk_0;
                    uint _S290 = vi_42 % hpk_0;
                    uint _S291 = decode2Partial_0((&kernelContext_1)->p_1, row_10, _S289 + _S290, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S291 * 256U + d_7)) = acc_0[7U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_40 = t_0 + 1024U;
                uint vi_43 = e_40 / 256U;
                uint d_8 = e_40 % 256U;
                if(vi_43 >= _S43)
                {
                    break;
                }
                uint _S292 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S293 = vi_43 / hpk_0;
                uint row_11 = _S292 + _S293;
                uint _S294 = decode2Keys_0((&kernelContext_1)->p_1, row_11);
                if(start_0 < _S294)
                {
                    uint _S295 = kvHead_1 * hpk_0;
                    uint _S296 = vi_43 % hpk_0;
                    uint _S297 = decode2Partial_0((&kernelContext_1)->p_1, row_11, _S295 + _S296, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S297 * 256U + d_8)) = acc_0[8U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_41 = t_0 + 1152U;
                uint vi_44 = e_41 / 256U;
                uint d_9 = e_41 % 256U;
                if(vi_44 >= _S43)
                {
                    break;
                }
                uint _S298 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S299 = vi_44 / hpk_0;
                uint row_12 = _S298 + _S299;
                uint _S300 = decode2Keys_0((&kernelContext_1)->p_1, row_12);
                if(start_0 < _S300)
                {
                    uint _S301 = kvHead_1 * hpk_0;
                    uint _S302 = vi_44 % hpk_0;
                    uint _S303 = decode2Partial_0((&kernelContext_1)->p_1, row_12, _S301 + _S302, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S303 * 256U + d_9)) = acc_0[9U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_42 = t_0 + 1280U;
                uint vi_45 = e_42 / 256U;
                uint d_10 = e_42 % 256U;
                if(vi_45 >= _S43)
                {
                    break;
                }
                uint _S304 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S305 = vi_45 / hpk_0;
                uint row_13 = _S304 + _S305;
                uint _S306 = decode2Keys_0((&kernelContext_1)->p_1, row_13);
                if(start_0 < _S306)
                {
                    uint _S307 = kvHead_1 * hpk_0;
                    uint _S308 = vi_45 % hpk_0;
                    uint _S309 = decode2Partial_0((&kernelContext_1)->p_1, row_13, _S307 + _S308, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S309 * 256U + d_10)) = acc_0[10U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_43 = t_0 + 1408U;
                uint vi_46 = e_43 / 256U;
                uint d_11 = e_43 % 256U;
                if(vi_46 >= _S43)
                {
                    break;
                }
                uint _S310 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S311 = vi_46 / hpk_0;
                uint row_14 = _S310 + _S311;
                uint _S312 = decode2Keys_0((&kernelContext_1)->p_1, row_14);
                if(start_0 < _S312)
                {
                    uint _S313 = kvHead_1 * hpk_0;
                    uint _S314 = vi_46 % hpk_0;
                    uint _S315 = decode2Partial_0((&kernelContext_1)->p_1, row_14, _S313 + _S314, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S315 * 256U + d_11)) = acc_0[11U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_44 = t_0 + 1536U;
                uint vi_47 = e_44 / 256U;
                uint d_12 = e_44 % 256U;
                if(vi_47 >= _S43)
                {
                    break;
                }
                uint _S316 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S317 = vi_47 / hpk_0;
                uint row_15 = _S316 + _S317;
                uint _S318 = decode2Keys_0((&kernelContext_1)->p_1, row_15);
                if(start_0 < _S318)
                {
                    uint _S319 = kvHead_1 * hpk_0;
                    uint _S320 = vi_47 % hpk_0;
                    uint _S321 = decode2Partial_0((&kernelContext_1)->p_1, row_15, _S319 + _S320, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S321 * 256U + d_12)) = acc_0[12U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_45 = t_0 + 1664U;
                uint vi_48 = e_45 / 256U;
                uint d_13 = e_45 % 256U;
                if(vi_48 >= _S43)
                {
                    break;
                }
                uint _S322 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S323 = vi_48 / hpk_0;
                uint row_16 = _S322 + _S323;
                uint _S324 = decode2Keys_0((&kernelContext_1)->p_1, row_16);
                if(start_0 < _S324)
                {
                    uint _S325 = kvHead_1 * hpk_0;
                    uint _S326 = vi_48 % hpk_0;
                    uint _S327 = decode2Partial_0((&kernelContext_1)->p_1, row_16, _S325 + _S326, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S327 * 256U + d_13)) = acc_0[13U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_46 = t_0 + 1792U;
                uint vi_49 = e_46 / 256U;
                uint d_14 = e_46 % 256U;
                if(vi_49 >= _S43)
                {
                    break;
                }
                uint _S328 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S329 = vi_49 / hpk_0;
                uint row_17 = _S328 + _S329;
                uint _S330 = decode2Keys_0((&kernelContext_1)->p_1, row_17);
                if(start_0 < _S330)
                {
                    uint _S331 = kvHead_1 * hpk_0;
                    uint _S332 = vi_49 % hpk_0;
                    uint _S333 = decode2Partial_0((&kernelContext_1)->p_1, row_17, _S331 + _S332, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S333 * 256U + d_14)) = acc_0[14U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_47 = t_0 + 1920U;
                uint vi_50 = e_47 / 256U;
                uint d_15 = e_47 % 256U;
                if(vi_50 >= _S43)
                {
                    break;
                }
                uint _S334 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S335 = vi_50 / hpk_0;
                uint row_18 = _S334 + _S335;
                uint _S336 = decode2Keys_0((&kernelContext_1)->p_1, row_18);
                if(start_0 < _S336)
                {
                    uint _S337 = kvHead_1 * hpk_0;
                    uint _S338 = vi_50 % hpk_0;
                    uint _S339 = decode2Partial_0((&kernelContext_1)->p_1, row_18, _S337 + _S338, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S339 * 256U + d_15)) = acc_0[15U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_48 = t_0 + 2048U;
                uint vi_51 = e_48 / 256U;
                uint d_16 = e_48 % 256U;
                if(vi_51 >= _S43)
                {
                    break;
                }
                uint _S340 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S341 = vi_51 / hpk_0;
                uint row_19 = _S340 + _S341;
                uint _S342 = decode2Keys_0((&kernelContext_1)->p_1, row_19);
                if(start_0 < _S342)
                {
                    uint _S343 = kvHead_1 * hpk_0;
                    uint _S344 = vi_51 % hpk_0;
                    uint _S345 = decode2Partial_0((&kernelContext_1)->p_1, row_19, _S343 + _S344, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S345 * 256U + d_16)) = acc_0[16U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_49 = t_0 + 2176U;
                uint vi_52 = e_49 / 256U;
                uint d_17 = e_49 % 256U;
                if(vi_52 >= _S43)
                {
                    break;
                }
                uint _S346 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S347 = vi_52 / hpk_0;
                uint row_20 = _S346 + _S347;
                uint _S348 = decode2Keys_0((&kernelContext_1)->p_1, row_20);
                if(start_0 < _S348)
                {
                    uint _S349 = kvHead_1 * hpk_0;
                    uint _S350 = vi_52 % hpk_0;
                    uint _S351 = decode2Partial_0((&kernelContext_1)->p_1, row_20, _S349 + _S350, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S351 * 256U + d_17)) = acc_0[17U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_50 = t_0 + 2304U;
                uint vi_53 = e_50 / 256U;
                uint d_18 = e_50 % 256U;
                if(vi_53 >= _S43)
                {
                    break;
                }
                uint _S352 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S353 = vi_53 / hpk_0;
                uint row_21 = _S352 + _S353;
                uint _S354 = decode2Keys_0((&kernelContext_1)->p_1, row_21);
                if(start_0 < _S354)
                {
                    uint _S355 = kvHead_1 * hpk_0;
                    uint _S356 = vi_53 % hpk_0;
                    uint _S357 = decode2Partial_0((&kernelContext_1)->p_1, row_21, _S355 + _S356, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S357 * 256U + d_18)) = acc_0[18U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_51 = t_0 + 2432U;
                uint vi_54 = e_51 / 256U;
                uint d_19 = e_51 % 256U;
                if(vi_54 >= _S43)
                {
                    break;
                }
                uint _S358 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S359 = vi_54 / hpk_0;
                uint row_22 = _S358 + _S359;
                uint _S360 = decode2Keys_0((&kernelContext_1)->p_1, row_22);
                if(start_0 < _S360)
                {
                    uint _S361 = kvHead_1 * hpk_0;
                    uint _S362 = vi_54 % hpk_0;
                    uint _S363 = decode2Partial_0((&kernelContext_1)->p_1, row_22, _S361 + _S362, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S363 * 256U + d_19)) = acc_0[19U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_52 = t_0 + 2560U;
                uint vi_55 = e_52 / 256U;
                uint d_20 = e_52 % 256U;
                if(vi_55 >= _S43)
                {
                    break;
                }
                uint _S364 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S365 = vi_55 / hpk_0;
                uint row_23 = _S364 + _S365;
                uint _S366 = decode2Keys_0((&kernelContext_1)->p_1, row_23);
                if(start_0 < _S366)
                {
                    uint _S367 = kvHead_1 * hpk_0;
                    uint _S368 = vi_55 % hpk_0;
                    uint _S369 = decode2Partial_0((&kernelContext_1)->p_1, row_23, _S367 + _S368, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S369 * 256U + d_20)) = acc_0[20U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_53 = t_0 + 2688U;
                uint vi_56 = e_53 / 256U;
                uint d_21 = e_53 % 256U;
                if(vi_56 >= _S43)
                {
                    break;
                }
                uint _S370 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S371 = vi_56 / hpk_0;
                uint row_24 = _S370 + _S371;
                uint _S372 = decode2Keys_0((&kernelContext_1)->p_1, row_24);
                if(start_0 < _S372)
                {
                    uint _S373 = kvHead_1 * hpk_0;
                    uint _S374 = vi_56 % hpk_0;
                    uint _S375 = decode2Partial_0((&kernelContext_1)->p_1, row_24, _S373 + _S374, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S375 * 256U + d_21)) = acc_0[21U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_54 = t_0 + 2816U;
                uint vi_57 = e_54 / 256U;
                uint d_22 = e_54 % 256U;
                if(vi_57 >= _S43)
                {
                    break;
                }
                uint _S376 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S377 = vi_57 / hpk_0;
                uint row_25 = _S376 + _S377;
                uint _S378 = decode2Keys_0((&kernelContext_1)->p_1, row_25);
                if(start_0 < _S378)
                {
                    uint _S379 = kvHead_1 * hpk_0;
                    uint _S380 = vi_57 % hpk_0;
                    uint _S381 = decode2Partial_0((&kernelContext_1)->p_1, row_25, _S379 + _S380, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S381 * 256U + d_22)) = acc_0[22U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_55 = t_0 + 2944U;
                uint vi_58 = e_55 / 256U;
                uint d_23 = e_55 % 256U;
                if(vi_58 >= _S43)
                {
                    break;
                }
                uint _S382 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S383 = vi_58 / hpk_0;
                uint row_26 = _S382 + _S383;
                uint _S384 = decode2Keys_0((&kernelContext_1)->p_1, row_26);
                if(start_0 < _S384)
                {
                    uint _S385 = kvHead_1 * hpk_0;
                    uint _S386 = vi_58 % hpk_0;
                    uint _S387 = decode2Partial_0((&kernelContext_1)->p_1, row_26, _S385 + _S386, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S387 * 256U + d_23)) = acc_0[23U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_56 = t_0 + 3072U;
                uint vi_59 = e_56 / 256U;
                uint d_24 = e_56 % 256U;
                if(vi_59 >= _S43)
                {
                    break;
                }
                uint _S388 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S389 = vi_59 / hpk_0;
                uint row_27 = _S388 + _S389;
                uint _S390 = decode2Keys_0((&kernelContext_1)->p_1, row_27);
                if(start_0 < _S390)
                {
                    uint _S391 = kvHead_1 * hpk_0;
                    uint _S392 = vi_59 % hpk_0;
                    uint _S393 = decode2Partial_0((&kernelContext_1)->p_1, row_27, _S391 + _S392, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S393 * 256U + d_24)) = acc_0[24U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_57 = t_0 + 3200U;
                uint vi_60 = e_57 / 256U;
                uint d_25 = e_57 % 256U;
                if(vi_60 >= _S43)
                {
                    break;
                }
                uint _S394 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S395 = vi_60 / hpk_0;
                uint row_28 = _S394 + _S395;
                uint _S396 = decode2Keys_0((&kernelContext_1)->p_1, row_28);
                if(start_0 < _S396)
                {
                    uint _S397 = kvHead_1 * hpk_0;
                    uint _S398 = vi_60 % hpk_0;
                    uint _S399 = decode2Partial_0((&kernelContext_1)->p_1, row_28, _S397 + _S398, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S399 * 256U + d_25)) = acc_0[25U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_58 = t_0 + 3328U;
                uint vi_61 = e_58 / 256U;
                uint d_26 = e_58 % 256U;
                if(vi_61 >= _S43)
                {
                    break;
                }
                uint _S400 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S401 = vi_61 / hpk_0;
                uint row_29 = _S400 + _S401;
                uint _S402 = decode2Keys_0((&kernelContext_1)->p_1, row_29);
                if(start_0 < _S402)
                {
                    uint _S403 = kvHead_1 * hpk_0;
                    uint _S404 = vi_61 % hpk_0;
                    uint _S405 = decode2Partial_0((&kernelContext_1)->p_1, row_29, _S403 + _S404, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S405 * 256U + d_26)) = acc_0[26U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_59 = t_0 + 3456U;
                uint vi_62 = e_59 / 256U;
                uint d_27 = e_59 % 256U;
                if(vi_62 >= _S43)
                {
                    break;
                }
                uint _S406 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S407 = vi_62 / hpk_0;
                uint row_30 = _S406 + _S407;
                uint _S408 = decode2Keys_0((&kernelContext_1)->p_1, row_30);
                if(start_0 < _S408)
                {
                    uint _S409 = kvHead_1 * hpk_0;
                    uint _S410 = vi_62 % hpk_0;
                    uint _S411 = decode2Partial_0((&kernelContext_1)->p_1, row_30, _S409 + _S410, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S411 * 256U + d_27)) = acc_0[27U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_60 = t_0 + 3584U;
                uint vi_63 = e_60 / 256U;
                uint d_28 = e_60 % 256U;
                if(vi_63 >= _S43)
                {
                    break;
                }
                uint _S412 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S413 = vi_63 / hpk_0;
                uint row_31 = _S412 + _S413;
                uint _S414 = decode2Keys_0((&kernelContext_1)->p_1, row_31);
                if(start_0 < _S414)
                {
                    uint _S415 = kvHead_1 * hpk_0;
                    uint _S416 = vi_63 % hpk_0;
                    uint _S417 = decode2Partial_0((&kernelContext_1)->p_1, row_31, _S415 + _S416, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S417 * 256U + d_28)) = acc_0[28U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_61 = t_0 + 3712U;
                uint vi_64 = e_61 / 256U;
                uint d_29 = e_61 % 256U;
                if(vi_64 >= _S43)
                {
                    break;
                }
                uint _S418 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S419 = vi_64 / hpk_0;
                uint row_32 = _S418 + _S419;
                uint _S420 = decode2Keys_0((&kernelContext_1)->p_1, row_32);
                if(start_0 < _S420)
                {
                    uint _S421 = kvHead_1 * hpk_0;
                    uint _S422 = vi_64 % hpk_0;
                    uint _S423 = decode2Partial_0((&kernelContext_1)->p_1, row_32, _S421 + _S422, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S423 * 256U + d_29)) = acc_0[29U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_62 = t_0 + 3840U;
                uint vi_65 = e_62 / 256U;
                uint d_30 = e_62 % 256U;
                if(vi_65 >= _S43)
                {
                    break;
                }
                uint _S424 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S425 = vi_65 / hpk_0;
                uint row_33 = _S424 + _S425;
                uint _S426 = decode2Keys_0((&kernelContext_1)->p_1, row_33);
                if(start_0 < _S426)
                {
                    uint _S427 = kvHead_1 * hpk_0;
                    uint _S428 = vi_65 % hpk_0;
                    uint _S429 = decode2Partial_0((&kernelContext_1)->p_1, row_33, _S427 + _S428, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S429 * 256U + d_30)) = acc_0[30U];
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint e_63 = t_0 + 3968U;
                uint vi_66 = e_63 / 256U;
                uint d_31 = e_63 % 256U;
                if(vi_66 >= _S43)
                {
                    break;
                }
                uint _S430 = (&kernelContext_1)->p_1->rowFirst_0;
                uint _S431 = vi_66 / hpk_0;
                uint row_34 = _S430 + _S431;
                uint _S432 = decode2Keys_0((&kernelContext_1)->p_1, row_34);
                if(start_0 < _S432)
                {
                    uint _S433 = kvHead_1 * hpk_0;
                    uint _S434 = vi_66 % hpk_0;
                    uint _S435 = decode2Partial_0((&kernelContext_1)->p_1, row_34, _S433 + _S434, part_1);
                    *((&kernelContext_1)->partials_0+(_S236 + _S435 * 256U + d_31)) = acc_0[31U];
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

