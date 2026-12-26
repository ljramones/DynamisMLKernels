#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint attnKeyEnd_0(uint device* lens_0, uint lengthGroup_0, uint firstHead_0, uint lastHead_0, uint end_0)
{
    if(lengthGroup_0 == 0U)
    {
        return end_0;
    }
    uint first_0 = firstHead_0 / lengthGroup_0;
    uint _S1 = lastHead_0 / lengthGroup_0;
    uint _S2 = first_0 + 1U;
    uint longest_0 = *(lens_0+first_0);
    uint i_0 = _S2;
    for(;;)
    {
        if(i_0 <= _S1)
        {
        }
        else
        {
            break;
        }
        uint _S3 = max(longest_0, *(lens_0+i_0));
        uint _S4 = i_0 + 1U;
        longest_0 = _S3;
        i_0 = _S4;
    }
    return min(end_0, longest_0);
}

float dg_negative_infinity_0()
{
    return (as_type<float>((4286578688U)));
}

float attnLo_0(uint w_0)
{
    return (as_type<half>((ushort)((w_0 & 65535U))));
}

float attnHi_0(uint w_1)
{
    return (as_type<half>((ushort)((w_1 >> 16U))));
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
constant uint fc_ABLATE_0 [[function_constant(29)]];
constant uint ABLATE_0 = is_function_constant_defined(fc_ABLATE_0) ? fc_ABLATE_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S5;
    if(a_0 == 0.0)
    {
        _S5 = b_0 == 0.0;
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        _S5 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        return b_0;
    }
    float _S6;
    if(a_0 >= b_0)
    {
        _S6 = a_0;
    }
    else
    {
        _S6 = b_0;
    }
    return _S6;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S7;
    if(a_1 == 0.0)
    {
        _S7 = b_1 == 0.0;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        _S7 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        return b_1;
    }
    float _S8;
    if(a_1 <= b_1)
    {
        _S8 = a_1;
    }
    else
    {
        _S8 = b_1;
    }
    return _S8;
}

float reproducibleExp_0(float x_0)
{
    float c_0 = jmin_0(jmax_0(x_0, -104.0), 89.0);
    float kf_0 = c_0 * 1.4426950216293335 + 1.2582912e+07 - 1.2582912e+07;
    float r_0 = fma(kf_0, 0.00021219444170129, fma(kf_0, -0.693359375, c_0));
    int k_0 = int(kf_0);
    int k1_0 = k_0 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_0 - k1_0 + int(127)) << 23U))));
}

float flashExp_0(float x_1)
{
    float _S9;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        if((ABLATE_0 & 1U) == 0U && x_1 < -70.0)
        {
            _S9 = 0.0;
        }
        else
        {
            _S9 = reproducibleExp_0(x_1);
        }
    }
    else
    {
        _S9 = exp(x_1);
    }
    return _S9;
}

uint attnAccBase_0(uint splits_0, uint rows_0)
{
    return 2U * splits_0 * rows_0;
}

float logReduced_0(float f_0, int e_0)
{
    float s_0 = f_0 / (2.0 + f_0);
    float z_0 = s_0 * s_0;
    float ef_0 = float(e_0);
    return fma(ef_0, 0.693359375, fma(ef_0, -0.00021219444170129, 2.0 * fma(s_0, z_0 * fma(fma(fma(0.1111111119389534, z_0, 0.1428571492433548), z_0, 0.20000000298023224), z_0, 0.3333333432674408), s_0)));
}

float reproducibleLog_0(float x_2)
{
    bool _S10;
    if(!(x_2 > 0.0))
    {
        _S10 = true;
    }
    else
    {
        _S10 = x_2 == (as_type<float>((2139095040U)));
    }
    float m_0;
    if(_S10)
    {
        if(x_2 == 0.0)
        {
            m_0 = (as_type<float>((4286578688U)));
        }
        else
        {
            if(x_2 == (as_type<float>((2139095040U))))
            {
                m_0 = x_2;
            }
            else
            {
                m_0 = (as_type<float>((2143289344U)));
            }
        }
        return m_0;
    }
    int sub_0;
    if(x_2 < (as_type<float>((8388608U))))
    {
        float _S11 = x_2 * 8.388608e+06;
        sub_0 = int(23);
        m_0 = _S11;
    }
    else
    {
        sub_0 = int(0);
        m_0 = x_2;
    }
    int bits_0 = (as_type<int>((m_0)));
    int e_1 = (bits_0 >> 23U) - int(127) - sub_0;
    float m_1 = (as_type<float>((uint((bits_0 & int(8388607)) | int(1065353216)))));
    int e_2;
    if(m_1 > 1.41421353816986084)
    {
        int e_3 = e_1 + int(1);
        m_0 = m_1 * 0.5;
        e_2 = e_3;
    }
    else
    {
        m_0 = m_1;
        e_2 = e_1;
    }
    return logReduced_0(m_0 - 1.0, e_2);
}

float attentionLog_0(float x_3)
{
    float _S12;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S12 = reproducibleLog_0(x_3);
    }
    else
    {
        _S12 = log(x_3);
    }
    return _S12;
}

float attentionNormalize_0(float acc_0, float l_0)
{
    float _S13;
    if(REPRODUCIBLE_MATH_0 != 0U && (ABLATE_0 & 2U) == 0U)
    {
        _S13 = acc_0 * (1.0 / l_0);
    }
    else
    {
        _S13 = acc_0 / l_0;
    }
    return _S13;
}

struct AttnParams_0
{
    uint heads_0;
    uint kvHeads_0;
    uint queries_0;
    uint keys_0;
    uint headDim_0;
    uint cacheKeys_0;
    float scale_0;
    uint causal_0;
    uint splits_1;
    uint splitKeys_0;
    uint rowBlocks_0;
    uint pageSize_0;
    uint batch_0;
    uint writeLse_0;
    uint lengthGroup_1;
};

struct KernelContext_0
{
    AttnParams_0 constant* p_0;
    uint device* q_0;
    uint device* lens_1;
    uint device* table_0;
    uint device* k_1;
    uint device* v_0;
    float device* partials_0;
    float device* lse_0;
    float device* o_0;
    array<uint, int(528)> threadgroup* qs_0;
    array<uint, int(1056)> threadgroup* ks_0;
    array<uint, int(1056)> threadgroup* vs_0;
    array<float, int(512)> threadgroup* ss_0;
    array<float, int(512)> threadgroup* ps_0;
};

[[kernel]] void attn_flash_64_f32(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], AttnParams_0 constant* p_1 [[buffer(8)]], uint device* q_1 [[buffer(0)]], uint device* lens_2 [[buffer(7)]], uint device* table_1 [[buffer(5)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(4)]], float device* lse_1 [[buffer(6)]], float device* o_1 [[buffer(3)]])
{
    uint _S14;
    uint _S15;
    uint _S16;
    uint _S17;
    uint _S18;
    uint _S19;
    uint _S20;
    uint _S21;
    uint _S22;
    uint _S23;
    uint _S24;
    uint _S25;
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->q_0 = q_1;
    (&kernelContext_0)->lens_1 = lens_2;
    (&kernelContext_0)->table_0 = table_1;
    (&kernelContext_0)->k_1 = k_2;
    (&kernelContext_0)->v_0 = v_1;
    (&kernelContext_0)->partials_0 = partials_1;
    (&kernelContext_0)->lse_0 = lse_1;
    (&kernelContext_0)->o_0 = o_1;
    threadgroup array<uint, int(528)> qs_1;
    (&kernelContext_0)->qs_0 = &qs_1;
    threadgroup array<uint, int(1056)> ks_1;
    (&kernelContext_0)->ks_0 = &ks_1;
    threadgroup array<uint, int(1056)> vs_1;
    (&kernelContext_0)->vs_0 = &vs_1;
    threadgroup array<float, int(512)> ss_1;
    (&kernelContext_0)->ss_0 = &ss_1;
    threadgroup array<float, int(512)> ps_1;
    (&kernelContext_0)->ps_0 = &ps_1;
    uint t_0 = local_0.x;
    uint lr_0 = t_0 / 8U;
    uint kk_0 = t_0 % 8U;
    uint kvHead_0 = group_0.y;
    uint split_0 = group_0.z;
    uint hpk_0 = p_1->heads_0 / p_1->kvHeads_0;
    uint rowsKv_0 = hpk_0 * (&kernelContext_0)->p_0->queries_0;
    uint r0_0 = group_0.x * 16U;
    uint r_1 = r0_0 + lr_0;
    bool live_0 = r_1 < rowsKv_0;
    uint _S26 = kvHead_0 * hpk_0;
    uint qi_0;
    if(live_0)
    {
        uint _S27 = r_1 / (&kernelContext_0)->p_0->queries_0;
        qi_0 = _S27;
    }
    else
    {
        qi_0 = 0U;
    }
    uint head_0 = _S26 + qi_0;
    if(live_0)
    {
        uint _S28 = r_1 % (&kernelContext_0)->p_0->queries_0;
        qi_0 = _S28;
    }
    else
    {
        qi_0 = 0U;
    }
    bool ok_0;
    uint w_2;
    uint _S29 = (&kernelContext_0)->p_0->headDim_0 / 2U;
    uint offset_0 = (&kernelContext_0)->p_0->keys_0 - (&kernelContext_0)->p_0->queries_0;
    uint e_4 = t_0;
    for(;;)
    {
        if(e_4 < 512U)
        {
        }
        else
        {
            break;
        }
        uint row_0 = r0_0 + e_4 / 32U;
        uint pr_0 = e_4 % 32U;
        if(row_0 < rowsKv_0)
        {
            ok_0 = pr_0 < _S29;
        }
        else
        {
            ok_0 = false;
        }
        if(ok_0)
        {
            uint _S30 = row_0 / (&kernelContext_0)->p_0->queries_0;
            uint h_0 = _S26 + _S30;
            uint i_1 = row_0 % (&kernelContext_0)->p_0->queries_0;
            w_2 = *((&kernelContext_0)->q_0+((h_0 * (&kernelContext_0)->p_0->queries_0 + i_1) * _S29 + pr_0));
        }
        else
        {
            w_2 = 0U;
        }
        (*(&kernelContext_0)->qs_0)[e_4 / 32U * 33U + pr_0] = w_2;
        e_4 = e_4 + 128U;
    }
    uint kStart_0 = split_0 * (&kernelContext_0)->p_0->splitKeys_0;
    uint _S31 = min((&kernelContext_0)->p_0->keys_0, kStart_0 + (&kernelContext_0)->p_0->splitKeys_0);
    uint rLast_0 = min(r0_0 + 16U, rowsKv_0) - 1U;
    uint _S32 = (&kernelContext_0)->p_0->lengthGroup_1;
    uint _S33 = r0_0 / (&kernelContext_0)->p_0->queries_0;
    uint _S34 = _S26 + _S33;
    uint _S35 = rLast_0 / (&kernelContext_0)->p_0->queries_0;
    uint kEnd_0 = attnKeyEnd_0((&kernelContext_0)->lens_1, _S32, _S34, _S26 + _S35, _S31);
    if(((&kernelContext_0)->p_0->causal_0) != 0U)
    {
        uint _S36 = r0_0 / (&kernelContext_0)->p_0->queries_0;
        uint _S37 = rLast_0 / (&kernelContext_0)->p_0->queries_0;
        if(_S36 != _S37)
        {
            w_2 = (&kernelContext_0)->p_0->queries_0 - 1U;
        }
        else
        {
            uint _S38 = rLast_0 % (&kernelContext_0)->p_0->queries_0;
            w_2 = _S38;
        }
        w_2 = min(kEnd_0, w_2 + offset_0 + 1U);
    }
    else
    {
        w_2 = kEnd_0;
    }
    uint limit_0;
    if(((&kernelContext_0)->p_0->causal_0) != 0U)
    {
        limit_0 = qi_0 + offset_0 + 1U;
    }
    else
    {
        limit_0 = (&kernelContext_0)->p_0->keys_0;
    }
    if(((&kernelContext_0)->p_0->lengthGroup_1) != 0U)
    {
        uint _S39 = head_0 / (&kernelContext_0)->p_0->lengthGroup_1;
        limit_0 = min(limit_0, *((&kernelContext_0)->lens_1+_S39));
    }
    float _S40 = dg_negative_infinity_0();
    thread array<float, int(4)> accLo_0;
    thread array<float, int(4)> accHi_0;
    float hi_0;
    float s_1;
    accLo_0[0U] = 0.0;
    accHi_0[0U] = 0.0;
    accLo_0[1U] = 0.0;
    accHi_0[1U] = 0.0;
    accLo_0[2U] = 0.0;
    accHi_0[2U] = 0.0;
    accLo_0[3U] = 0.0;
    accHi_0[3U] = 0.0;
    uint b_2 = kStart_0;
    float m_2 = _S40;
    float l_1 = 0.0;
    for(;;)
    {
        if(b_2 < w_2)
        {
        }
        else
        {
            break;
        }
        uint p0_0;
        uint p0_1;
        uint at_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        e_4 = t_0;
        for(;;)
        {
            if(e_4 < 1024U)
            {
            }
            else
            {
                break;
            }
            uint j_0 = e_4 / 32U;
            uint pr_1 = e_4 % 32U;
            uint key_0 = b_2 + j_0;
            if(key_0 < w_2)
            {
                ok_0 = pr_1 < _S29;
            }
            else
            {
                ok_0 = false;
            }
            if(ok_0)
            {
                if(((&kernelContext_0)->p_0->pageSize_0) == 0U)
                {
                    at_0 = (kvHead_0 * (&kernelContext_0)->p_0->cacheKeys_0 + key_0) * _S29 + pr_1;
                }
                else
                {
                    uint _S41 = key_0 / (&kernelContext_0)->p_0->pageSize_0;
                    uint _S42 = (*((&kernelContext_0)->table_0+_S41) * p_1->kvHeads_0 + kvHead_0) * (&kernelContext_0)->p_0->pageSize_0;
                    uint _S43 = key_0 % (&kernelContext_0)->p_0->pageSize_0;
                    at_0 = (_S42 + _S43) * _S29 + pr_1;
                }
            }
            else
            {
                at_0 = 0U;
            }
            uint _S44 = j_0 * 33U + pr_1;
            if(ok_0)
            {
                p0_1 = *((&kernelContext_0)->k_1+at_0);
            }
            else
            {
                p0_1 = 0U;
            }
            (*(&kernelContext_0)->ks_0)[_S44] = p0_1;
            if(ok_0)
            {
                p0_0 = *((&kernelContext_0)->v_0+at_0);
            }
            else
            {
                p0_0 = 0U;
            }
            (*(&kernelContext_0)->vs_0)[_S44] = p0_0;
            e_4 = e_4 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    uint key_1 = b_2 + kk_0;
                    at_0 = 0U;
                    s_1 = 0.0;
                    for(;;)
                    {
                        if(at_0 < 32U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S45 = lr_0 * 33U;
                        uint _S46 = kk_0 * 33U;
                        uint pr_2 = at_0 + 1U;
                        uint pr_3 = at_0 + 2U;
                        uint pr_4 = at_0 + 3U;
                        uint pr_5 = at_0 + 4U;
                        uint pr_6 = at_0 + 5U;
                        uint pr_7 = at_0 + 6U;
                        uint pr_8 = at_0 + 7U;
                        float s_2 = fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_8]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_8]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_8]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_8]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_7]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_7]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_7]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_7]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_6]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_6]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_6]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_6]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_5]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_5]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_5]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_5]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_4]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_4]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_4]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_4]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_3]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_3]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_3]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_3]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + pr_2]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + pr_2]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + pr_2]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + pr_2]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S45 + at_0]), attnHi_0((*(&kernelContext_0)->ks_0)[_S46 + at_0]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S45 + at_0]), attnLo_0((*(&kernelContext_0)->ks_0)[_S46 + at_0]), s_1))))))))))))))));
                        at_0 = at_0 + 8U;
                        s_1 = s_2;
                    }
                    if(live_0)
                    {
                        ok_0 = key_1 < w_2;
                    }
                    else
                    {
                        ok_0 = false;
                    }
                    bool visible_0;
                    if(ok_0)
                    {
                        visible_0 = key_1 < limit_0;
                    }
                    else
                    {
                        visible_0 = false;
                    }
                    uint _S47 = lr_0 * 32U;
                    _S14 = _S47;
                    uint _S48 = _S47 + kk_0;
                    _S22 = _S48;
                    _S15 = _S48;
                    if(visible_0)
                    {
                        hi_0 = s_1 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        hi_0 = _S40;
                    }
                    (*(&kernelContext_0)->ss_0)[_S48] = hi_0;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_1 = kk_0 + 8U;
                    _S16 = j_1;
                    uint key_2 = b_2 + j_1;
                    p0_1 = 0U;
                    float s_3 = 0.0;
                    for(;;)
                    {
                        if(p0_1 < 32U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S49 = lr_0 * 33U;
                        uint _S50 = j_1 * 33U;
                        uint pr_9 = p0_1 + 1U;
                        uint pr_10 = p0_1 + 2U;
                        uint pr_11 = p0_1 + 3U;
                        uint pr_12 = p0_1 + 4U;
                        uint pr_13 = p0_1 + 5U;
                        uint pr_14 = p0_1 + 6U;
                        uint pr_15 = p0_1 + 7U;
                        float s_4 = fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_15]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_15]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_15]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_15]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_14]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_14]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_14]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_14]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_13]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_13]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_13]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_13]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_12]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_12]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_12]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_12]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_11]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_11]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_11]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_11]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_10]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_10]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_10]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_10]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + pr_9]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + pr_9]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + pr_9]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + pr_9]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S49 + p0_1]), attnHi_0((*(&kernelContext_0)->ks_0)[_S50 + p0_1]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S49 + p0_1]), attnLo_0((*(&kernelContext_0)->ks_0)[_S50 + p0_1]), s_3))))))))))))))));
                        p0_1 = p0_1 + 8U;
                        s_3 = s_4;
                    }
                    bool _S51;
                    if(live_0)
                    {
                        _S51 = key_2 < w_2;
                    }
                    else
                    {
                        _S51 = false;
                    }
                    bool visible_1;
                    if(_S51)
                    {
                        visible_1 = key_2 < limit_0;
                    }
                    else
                    {
                        visible_1 = false;
                    }
                    uint _S52 = _S14 + j_1;
                    _S23 = _S52;
                    _S17 = _S52;
                    float _S53;
                    if(visible_1)
                    {
                        _S53 = s_3 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S53 = _S40;
                    }
                    (*(&kernelContext_0)->ss_0)[_S52] = _S53;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_2 = kk_0 + 16U;
                    _S18 = j_2;
                    uint key_3 = b_2 + j_2;
                    p0_0 = 0U;
                    float s_5 = 0.0;
                    for(;;)
                    {
                        if(p0_0 < 32U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S54 = lr_0 * 33U;
                        uint _S55 = j_2 * 33U;
                        uint pr_16 = p0_0 + 1U;
                        uint pr_17 = p0_0 + 2U;
                        uint pr_18 = p0_0 + 3U;
                        uint pr_19 = p0_0 + 4U;
                        uint pr_20 = p0_0 + 5U;
                        uint pr_21 = p0_0 + 6U;
                        uint pr_22 = p0_0 + 7U;
                        float s_6 = fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_22]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_22]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_22]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_22]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_21]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_21]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_21]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_21]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_20]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_20]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_20]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_20]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_19]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_19]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_19]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_19]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_18]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_18]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_18]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_18]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_17]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_17]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_17]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_17]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + pr_16]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + pr_16]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + pr_16]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + pr_16]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S54 + p0_0]), attnHi_0((*(&kernelContext_0)->ks_0)[_S55 + p0_0]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S54 + p0_0]), attnLo_0((*(&kernelContext_0)->ks_0)[_S55 + p0_0]), s_5))))))))))))))));
                        p0_0 = p0_0 + 8U;
                        s_5 = s_6;
                    }
                    bool _S56;
                    if(live_0)
                    {
                        _S56 = key_3 < w_2;
                    }
                    else
                    {
                        _S56 = false;
                    }
                    bool visible_2;
                    if(_S56)
                    {
                        visible_2 = key_3 < limit_0;
                    }
                    else
                    {
                        visible_2 = false;
                    }
                    uint _S57 = _S14 + j_2;
                    _S24 = _S57;
                    _S19 = _S57;
                    float _S58;
                    if(visible_2)
                    {
                        _S58 = s_5 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S58 = _S40;
                    }
                    (*(&kernelContext_0)->ss_0)[_S57] = _S58;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_3 = kk_0 + 24U;
                    _S20 = j_3;
                    uint key_4 = b_2 + j_3;
                    uint p0_2 = 0U;
                    float s_7 = 0.0;
                    for(;;)
                    {
                        if(p0_2 < 32U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S59 = lr_0 * 33U;
                        uint _S60 = j_3 * 33U;
                        uint pr_23 = p0_2 + 1U;
                        uint pr_24 = p0_2 + 2U;
                        uint pr_25 = p0_2 + 3U;
                        uint pr_26 = p0_2 + 4U;
                        uint pr_27 = p0_2 + 5U;
                        uint pr_28 = p0_2 + 6U;
                        uint pr_29 = p0_2 + 7U;
                        float s_8 = fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_29]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_29]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_29]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_29]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_28]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_28]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_28]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_28]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_27]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_27]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_27]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_27]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_26]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_26]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_26]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_26]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_25]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_25]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_25]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_25]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_24]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_24]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_24]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_24]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + pr_23]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + pr_23]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + pr_23]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + pr_23]), fma(attnHi_0((*(&kernelContext_0)->qs_0)[_S59 + p0_2]), attnHi_0((*(&kernelContext_0)->ks_0)[_S60 + p0_2]), fma(attnLo_0((*(&kernelContext_0)->qs_0)[_S59 + p0_2]), attnLo_0((*(&kernelContext_0)->ks_0)[_S60 + p0_2]), s_7))))))))))))))));
                        p0_2 = p0_2 + 8U;
                        s_7 = s_8;
                    }
                    bool _S61;
                    if(live_0)
                    {
                        _S61 = key_4 < w_2;
                    }
                    else
                    {
                        _S61 = false;
                    }
                    bool visible_3;
                    if(_S61)
                    {
                        visible_3 = key_4 < limit_0;
                    }
                    else
                    {
                        visible_3 = false;
                    }
                    uint _S62 = _S14 + j_3;
                    _S25 = _S62;
                    _S21 = _S62;
                    float _S63;
                    if(visible_3)
                    {
                        _S63 = s_7 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S63 = _S40;
                    }
                    (*(&kernelContext_0)->ss_0)[_S62] = _S63;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint _S64 = _S14 + 1U;
        uint _S65 = _S14 + 2U;
        uint _S66 = _S14 + 3U;
        uint _S67 = _S14 + 4U;
        uint _S68 = _S14 + 5U;
        uint _S69 = _S14 + 6U;
        uint _S70 = _S14 + 7U;
        uint _S71 = _S14 + 8U;
        uint _S72 = _S14 + 9U;
        uint _S73 = _S14 + 10U;
        uint _S74 = _S14 + 11U;
        uint _S75 = _S14 + 12U;
        uint _S76 = _S14 + 13U;
        uint _S77 = _S14 + 14U;
        uint _S78 = _S14 + 15U;
        uint _S79 = _S14 + 16U;
        uint _S80 = _S14 + 17U;
        uint _S81 = _S14 + 18U;
        uint _S82 = _S14 + 19U;
        uint _S83 = _S14 + 20U;
        uint _S84 = _S14 + 21U;
        uint _S85 = _S14 + 22U;
        uint _S86 = _S14 + 23U;
        uint _S87 = _S14 + 24U;
        uint _S88 = _S14 + 25U;
        uint _S89 = _S14 + 26U;
        uint _S90 = _S14 + 27U;
        uint _S91 = _S14 + 28U;
        uint _S92 = _S14 + 29U;
        uint _S93 = _S14 + 30U;
        uint _S94 = _S14 + 31U;
        float _S95 = max(m_2, max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(_S40, (*(&kernelContext_0)->ss_0)[_S14]), (*(&kernelContext_0)->ss_0)[_S64]), (*(&kernelContext_0)->ss_0)[_S65]), (*(&kernelContext_0)->ss_0)[_S66]), (*(&kernelContext_0)->ss_0)[_S67]), (*(&kernelContext_0)->ss_0)[_S68]), (*(&kernelContext_0)->ss_0)[_S69]), (*(&kernelContext_0)->ss_0)[_S70]), (*(&kernelContext_0)->ss_0)[_S71]), (*(&kernelContext_0)->ss_0)[_S72]), (*(&kernelContext_0)->ss_0)[_S73]), (*(&kernelContext_0)->ss_0)[_S74]), (*(&kernelContext_0)->ss_0)[_S75]), (*(&kernelContext_0)->ss_0)[_S76]), (*(&kernelContext_0)->ss_0)[_S77]), (*(&kernelContext_0)->ss_0)[_S78]), (*(&kernelContext_0)->ss_0)[_S79]), (*(&kernelContext_0)->ss_0)[_S80]), (*(&kernelContext_0)->ss_0)[_S81]), (*(&kernelContext_0)->ss_0)[_S82]), (*(&kernelContext_0)->ss_0)[_S83]), (*(&kernelContext_0)->ss_0)[_S84]), (*(&kernelContext_0)->ss_0)[_S85]), (*(&kernelContext_0)->ss_0)[_S86]), (*(&kernelContext_0)->ss_0)[_S87]), (*(&kernelContext_0)->ss_0)[_S88]), (*(&kernelContext_0)->ss_0)[_S89]), (*(&kernelContext_0)->ss_0)[_S90]), (*(&kernelContext_0)->ss_0)[_S91]), (*(&kernelContext_0)->ss_0)[_S92]), (*(&kernelContext_0)->ss_0)[_S93]), (*(&kernelContext_0)->ss_0)[_S94]));
        float alpha_0;
        if(m_2 == _S40)
        {
            alpha_0 = 0.0;
        }
        else
        {
            alpha_0 = flashExp_0(m_2 - _S95);
        }
        float s_9 = (*(&kernelContext_0)->ss_0)[_S22];
        float _S96;
        if(((*(&kernelContext_0)->ss_0)[_S22]) == _S40)
        {
            _S96 = 0.0;
        }
        else
        {
            _S96 = flashExp_0(s_9 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S15] = _S96;
        float s_10 = (*(&kernelContext_0)->ss_0)[_S23];
        float _S97;
        if(((*(&kernelContext_0)->ss_0)[_S23]) == _S40)
        {
            _S97 = 0.0;
        }
        else
        {
            _S97 = flashExp_0(s_10 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S17] = _S97;
        float s_11 = (*(&kernelContext_0)->ss_0)[_S24];
        float _S98;
        if(((*(&kernelContext_0)->ss_0)[_S24]) == _S40)
        {
            _S98 = 0.0;
        }
        else
        {
            _S98 = flashExp_0(s_11 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S19] = _S98;
        float s_12 = (*(&kernelContext_0)->ss_0)[_S25];
        float _S99;
        if(((*(&kernelContext_0)->ss_0)[_S25]) == _S40)
        {
            _S99 = 0.0;
        }
        else
        {
            _S99 = flashExp_0(s_12 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S21] = _S99;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        float _S100 = l_1 * alpha_0;
        float _S101 = accLo_0[0U] * alpha_0;
        accLo_0[0U] = _S101;
        float _S102 = accHi_0[0U] * alpha_0;
        accHi_0[0U] = _S102;
        float _S103 = accLo_0[1U] * alpha_0;
        accLo_0[1U] = _S103;
        float _S104 = accHi_0[1U] * alpha_0;
        accHi_0[1U] = _S104;
        float _S105 = accLo_0[2U] * alpha_0;
        accLo_0[2U] = _S105;
        float _S106 = accHi_0[2U] * alpha_0;
        accHi_0[2U] = _S106;
        float _S107 = accLo_0[3U] * alpha_0;
        accLo_0[3U] = _S107;
        float _S108 = accHi_0[3U] * alpha_0;
        accHi_0[3U] = _S108;
        float pj_0 = (*(&kernelContext_0)->ps_0)[_S14];
        float _S109 = _S100 + (*(&kernelContext_0)->ps_0)[_S14];
        uint vw_0 = (*(&kernelContext_0)->vs_0)[kk_0];
        float _S110 = fma((*(&kernelContext_0)->ps_0)[_S14], attnLo_0((*(&kernelContext_0)->vs_0)[kk_0]), _S101);
        accLo_0[0U] = _S110;
        float _S111 = fma(pj_0, attnHi_0(vw_0), _S102);
        accHi_0[0U] = _S111;
        uint vw_1 = (*(&kernelContext_0)->vs_0)[_S16];
        float _S112 = fma(pj_0, attnLo_0((*(&kernelContext_0)->vs_0)[_S16]), _S103);
        accLo_0[1U] = _S112;
        float _S113 = fma(pj_0, attnHi_0(vw_1), _S104);
        accHi_0[1U] = _S113;
        uint vw_2 = (*(&kernelContext_0)->vs_0)[_S18];
        float _S114 = fma(pj_0, attnLo_0((*(&kernelContext_0)->vs_0)[_S18]), _S105);
        accLo_0[2U] = _S114;
        float _S115 = fma(pj_0, attnHi_0(vw_2), _S106);
        accHi_0[2U] = _S115;
        uint vw_3 = (*(&kernelContext_0)->vs_0)[_S20];
        float _S116 = fma(pj_0, attnLo_0((*(&kernelContext_0)->vs_0)[_S20]), _S107);
        accLo_0[3U] = _S116;
        float _S117 = fma(pj_0, attnHi_0(vw_3), _S108);
        accHi_0[3U] = _S117;
        float pj_1 = (*(&kernelContext_0)->ps_0)[_S64];
        float _S118 = _S109 + (*(&kernelContext_0)->ps_0)[_S64];
        uint _S119 = 33U + kk_0;
        uint vw_4 = (*(&kernelContext_0)->vs_0)[_S119];
        float _S120 = fma((*(&kernelContext_0)->ps_0)[_S64], attnLo_0((*(&kernelContext_0)->vs_0)[_S119]), _S110);
        accLo_0[0U] = _S120;
        float _S121 = fma(pj_1, attnHi_0(vw_4), _S111);
        accHi_0[0U] = _S121;
        uint vw_5 = (*(&kernelContext_0)->vs_0)[_S119 + 8U];
        float _S122 = fma(pj_1, attnLo_0((*(&kernelContext_0)->vs_0)[_S119 + 8U]), _S112);
        accLo_0[1U] = _S122;
        float _S123 = fma(pj_1, attnHi_0(vw_5), _S113);
        accHi_0[1U] = _S123;
        uint vw_6 = (*(&kernelContext_0)->vs_0)[_S119 + 16U];
        float _S124 = fma(pj_1, attnLo_0((*(&kernelContext_0)->vs_0)[_S119 + 16U]), _S114);
        accLo_0[2U] = _S124;
        float _S125 = fma(pj_1, attnHi_0(vw_6), _S115);
        accHi_0[2U] = _S125;
        uint vw_7 = (*(&kernelContext_0)->vs_0)[_S119 + 24U];
        float _S126 = fma(pj_1, attnLo_0((*(&kernelContext_0)->vs_0)[_S119 + 24U]), _S116);
        accLo_0[3U] = _S126;
        float _S127 = fma(pj_1, attnHi_0(vw_7), _S117);
        accHi_0[3U] = _S127;
        float pj_2 = (*(&kernelContext_0)->ps_0)[_S65];
        float _S128 = _S118 + (*(&kernelContext_0)->ps_0)[_S65];
        uint _S129 = 66U + kk_0;
        uint vw_8 = (*(&kernelContext_0)->vs_0)[_S129];
        float _S130 = fma((*(&kernelContext_0)->ps_0)[_S65], attnLo_0((*(&kernelContext_0)->vs_0)[_S129]), _S120);
        accLo_0[0U] = _S130;
        float _S131 = fma(pj_2, attnHi_0(vw_8), _S121);
        accHi_0[0U] = _S131;
        uint vw_9 = (*(&kernelContext_0)->vs_0)[_S129 + 8U];
        float _S132 = fma(pj_2, attnLo_0((*(&kernelContext_0)->vs_0)[_S129 + 8U]), _S122);
        accLo_0[1U] = _S132;
        float _S133 = fma(pj_2, attnHi_0(vw_9), _S123);
        accHi_0[1U] = _S133;
        uint vw_10 = (*(&kernelContext_0)->vs_0)[_S129 + 16U];
        float _S134 = fma(pj_2, attnLo_0((*(&kernelContext_0)->vs_0)[_S129 + 16U]), _S124);
        accLo_0[2U] = _S134;
        float _S135 = fma(pj_2, attnHi_0(vw_10), _S125);
        accHi_0[2U] = _S135;
        uint vw_11 = (*(&kernelContext_0)->vs_0)[_S129 + 24U];
        float _S136 = fma(pj_2, attnLo_0((*(&kernelContext_0)->vs_0)[_S129 + 24U]), _S126);
        accLo_0[3U] = _S136;
        float _S137 = fma(pj_2, attnHi_0(vw_11), _S127);
        accHi_0[3U] = _S137;
        float pj_3 = (*(&kernelContext_0)->ps_0)[_S66];
        float _S138 = _S128 + (*(&kernelContext_0)->ps_0)[_S66];
        uint _S139 = 99U + kk_0;
        uint vw_12 = (*(&kernelContext_0)->vs_0)[_S139];
        float _S140 = fma((*(&kernelContext_0)->ps_0)[_S66], attnLo_0((*(&kernelContext_0)->vs_0)[_S139]), _S130);
        accLo_0[0U] = _S140;
        float _S141 = fma(pj_3, attnHi_0(vw_12), _S131);
        accHi_0[0U] = _S141;
        uint vw_13 = (*(&kernelContext_0)->vs_0)[_S139 + 8U];
        float _S142 = fma(pj_3, attnLo_0((*(&kernelContext_0)->vs_0)[_S139 + 8U]), _S132);
        accLo_0[1U] = _S142;
        float _S143 = fma(pj_3, attnHi_0(vw_13), _S133);
        accHi_0[1U] = _S143;
        uint vw_14 = (*(&kernelContext_0)->vs_0)[_S139 + 16U];
        float _S144 = fma(pj_3, attnLo_0((*(&kernelContext_0)->vs_0)[_S139 + 16U]), _S134);
        accLo_0[2U] = _S144;
        float _S145 = fma(pj_3, attnHi_0(vw_14), _S135);
        accHi_0[2U] = _S145;
        uint vw_15 = (*(&kernelContext_0)->vs_0)[_S139 + 24U];
        float _S146 = fma(pj_3, attnLo_0((*(&kernelContext_0)->vs_0)[_S139 + 24U]), _S136);
        accLo_0[3U] = _S146;
        float _S147 = fma(pj_3, attnHi_0(vw_15), _S137);
        accHi_0[3U] = _S147;
        float pj_4 = (*(&kernelContext_0)->ps_0)[_S67];
        float _S148 = _S138 + (*(&kernelContext_0)->ps_0)[_S67];
        uint _S149 = 132U + kk_0;
        uint vw_16 = (*(&kernelContext_0)->vs_0)[_S149];
        float _S150 = fma((*(&kernelContext_0)->ps_0)[_S67], attnLo_0((*(&kernelContext_0)->vs_0)[_S149]), _S140);
        accLo_0[0U] = _S150;
        float _S151 = fma(pj_4, attnHi_0(vw_16), _S141);
        accHi_0[0U] = _S151;
        uint vw_17 = (*(&kernelContext_0)->vs_0)[_S149 + 8U];
        float _S152 = fma(pj_4, attnLo_0((*(&kernelContext_0)->vs_0)[_S149 + 8U]), _S142);
        accLo_0[1U] = _S152;
        float _S153 = fma(pj_4, attnHi_0(vw_17), _S143);
        accHi_0[1U] = _S153;
        uint vw_18 = (*(&kernelContext_0)->vs_0)[_S149 + 16U];
        float _S154 = fma(pj_4, attnLo_0((*(&kernelContext_0)->vs_0)[_S149 + 16U]), _S144);
        accLo_0[2U] = _S154;
        float _S155 = fma(pj_4, attnHi_0(vw_18), _S145);
        accHi_0[2U] = _S155;
        uint vw_19 = (*(&kernelContext_0)->vs_0)[_S149 + 24U];
        float _S156 = fma(pj_4, attnLo_0((*(&kernelContext_0)->vs_0)[_S149 + 24U]), _S146);
        accLo_0[3U] = _S156;
        float _S157 = fma(pj_4, attnHi_0(vw_19), _S147);
        accHi_0[3U] = _S157;
        float pj_5 = (*(&kernelContext_0)->ps_0)[_S68];
        float _S158 = _S148 + (*(&kernelContext_0)->ps_0)[_S68];
        uint _S159 = 165U + kk_0;
        uint vw_20 = (*(&kernelContext_0)->vs_0)[_S159];
        float _S160 = fma((*(&kernelContext_0)->ps_0)[_S68], attnLo_0((*(&kernelContext_0)->vs_0)[_S159]), _S150);
        accLo_0[0U] = _S160;
        float _S161 = fma(pj_5, attnHi_0(vw_20), _S151);
        accHi_0[0U] = _S161;
        uint vw_21 = (*(&kernelContext_0)->vs_0)[_S159 + 8U];
        float _S162 = fma(pj_5, attnLo_0((*(&kernelContext_0)->vs_0)[_S159 + 8U]), _S152);
        accLo_0[1U] = _S162;
        float _S163 = fma(pj_5, attnHi_0(vw_21), _S153);
        accHi_0[1U] = _S163;
        uint vw_22 = (*(&kernelContext_0)->vs_0)[_S159 + 16U];
        float _S164 = fma(pj_5, attnLo_0((*(&kernelContext_0)->vs_0)[_S159 + 16U]), _S154);
        accLo_0[2U] = _S164;
        float _S165 = fma(pj_5, attnHi_0(vw_22), _S155);
        accHi_0[2U] = _S165;
        uint vw_23 = (*(&kernelContext_0)->vs_0)[_S159 + 24U];
        float _S166 = fma(pj_5, attnLo_0((*(&kernelContext_0)->vs_0)[_S159 + 24U]), _S156);
        accLo_0[3U] = _S166;
        float _S167 = fma(pj_5, attnHi_0(vw_23), _S157);
        accHi_0[3U] = _S167;
        float pj_6 = (*(&kernelContext_0)->ps_0)[_S69];
        float _S168 = _S158 + (*(&kernelContext_0)->ps_0)[_S69];
        uint _S169 = 198U + kk_0;
        uint vw_24 = (*(&kernelContext_0)->vs_0)[_S169];
        float _S170 = fma((*(&kernelContext_0)->ps_0)[_S69], attnLo_0((*(&kernelContext_0)->vs_0)[_S169]), _S160);
        accLo_0[0U] = _S170;
        float _S171 = fma(pj_6, attnHi_0(vw_24), _S161);
        accHi_0[0U] = _S171;
        uint vw_25 = (*(&kernelContext_0)->vs_0)[_S169 + 8U];
        float _S172 = fma(pj_6, attnLo_0((*(&kernelContext_0)->vs_0)[_S169 + 8U]), _S162);
        accLo_0[1U] = _S172;
        float _S173 = fma(pj_6, attnHi_0(vw_25), _S163);
        accHi_0[1U] = _S173;
        uint vw_26 = (*(&kernelContext_0)->vs_0)[_S169 + 16U];
        float _S174 = fma(pj_6, attnLo_0((*(&kernelContext_0)->vs_0)[_S169 + 16U]), _S164);
        accLo_0[2U] = _S174;
        float _S175 = fma(pj_6, attnHi_0(vw_26), _S165);
        accHi_0[2U] = _S175;
        uint vw_27 = (*(&kernelContext_0)->vs_0)[_S169 + 24U];
        float _S176 = fma(pj_6, attnLo_0((*(&kernelContext_0)->vs_0)[_S169 + 24U]), _S166);
        accLo_0[3U] = _S176;
        float _S177 = fma(pj_6, attnHi_0(vw_27), _S167);
        accHi_0[3U] = _S177;
        float pj_7 = (*(&kernelContext_0)->ps_0)[_S70];
        float _S178 = _S168 + (*(&kernelContext_0)->ps_0)[_S70];
        uint _S179 = 231U + kk_0;
        uint vw_28 = (*(&kernelContext_0)->vs_0)[_S179];
        float _S180 = fma((*(&kernelContext_0)->ps_0)[_S70], attnLo_0((*(&kernelContext_0)->vs_0)[_S179]), _S170);
        accLo_0[0U] = _S180;
        float _S181 = fma(pj_7, attnHi_0(vw_28), _S171);
        accHi_0[0U] = _S181;
        uint vw_29 = (*(&kernelContext_0)->vs_0)[_S179 + 8U];
        float _S182 = fma(pj_7, attnLo_0((*(&kernelContext_0)->vs_0)[_S179 + 8U]), _S172);
        accLo_0[1U] = _S182;
        float _S183 = fma(pj_7, attnHi_0(vw_29), _S173);
        accHi_0[1U] = _S183;
        uint vw_30 = (*(&kernelContext_0)->vs_0)[_S179 + 16U];
        float _S184 = fma(pj_7, attnLo_0((*(&kernelContext_0)->vs_0)[_S179 + 16U]), _S174);
        accLo_0[2U] = _S184;
        float _S185 = fma(pj_7, attnHi_0(vw_30), _S175);
        accHi_0[2U] = _S185;
        uint vw_31 = (*(&kernelContext_0)->vs_0)[_S179 + 24U];
        float _S186 = fma(pj_7, attnLo_0((*(&kernelContext_0)->vs_0)[_S179 + 24U]), _S176);
        accLo_0[3U] = _S186;
        float _S187 = fma(pj_7, attnHi_0(vw_31), _S177);
        accHi_0[3U] = _S187;
        float pj_8 = (*(&kernelContext_0)->ps_0)[_S71];
        float _S188 = _S178 + (*(&kernelContext_0)->ps_0)[_S71];
        uint _S189 = 264U + kk_0;
        uint vw_32 = (*(&kernelContext_0)->vs_0)[_S189];
        float _S190 = fma((*(&kernelContext_0)->ps_0)[_S71], attnLo_0((*(&kernelContext_0)->vs_0)[_S189]), _S180);
        accLo_0[0U] = _S190;
        float _S191 = fma(pj_8, attnHi_0(vw_32), _S181);
        accHi_0[0U] = _S191;
        uint vw_33 = (*(&kernelContext_0)->vs_0)[_S189 + 8U];
        float _S192 = fma(pj_8, attnLo_0((*(&kernelContext_0)->vs_0)[_S189 + 8U]), _S182);
        accLo_0[1U] = _S192;
        float _S193 = fma(pj_8, attnHi_0(vw_33), _S183);
        accHi_0[1U] = _S193;
        uint vw_34 = (*(&kernelContext_0)->vs_0)[_S189 + 16U];
        float _S194 = fma(pj_8, attnLo_0((*(&kernelContext_0)->vs_0)[_S189 + 16U]), _S184);
        accLo_0[2U] = _S194;
        float _S195 = fma(pj_8, attnHi_0(vw_34), _S185);
        accHi_0[2U] = _S195;
        uint vw_35 = (*(&kernelContext_0)->vs_0)[_S189 + 24U];
        float _S196 = fma(pj_8, attnLo_0((*(&kernelContext_0)->vs_0)[_S189 + 24U]), _S186);
        accLo_0[3U] = _S196;
        float _S197 = fma(pj_8, attnHi_0(vw_35), _S187);
        accHi_0[3U] = _S197;
        float pj_9 = (*(&kernelContext_0)->ps_0)[_S72];
        float _S198 = _S188 + (*(&kernelContext_0)->ps_0)[_S72];
        uint _S199 = 297U + kk_0;
        uint vw_36 = (*(&kernelContext_0)->vs_0)[_S199];
        float _S200 = fma((*(&kernelContext_0)->ps_0)[_S72], attnLo_0((*(&kernelContext_0)->vs_0)[_S199]), _S190);
        accLo_0[0U] = _S200;
        float _S201 = fma(pj_9, attnHi_0(vw_36), _S191);
        accHi_0[0U] = _S201;
        uint vw_37 = (*(&kernelContext_0)->vs_0)[_S199 + 8U];
        float _S202 = fma(pj_9, attnLo_0((*(&kernelContext_0)->vs_0)[_S199 + 8U]), _S192);
        accLo_0[1U] = _S202;
        float _S203 = fma(pj_9, attnHi_0(vw_37), _S193);
        accHi_0[1U] = _S203;
        uint vw_38 = (*(&kernelContext_0)->vs_0)[_S199 + 16U];
        float _S204 = fma(pj_9, attnLo_0((*(&kernelContext_0)->vs_0)[_S199 + 16U]), _S194);
        accLo_0[2U] = _S204;
        float _S205 = fma(pj_9, attnHi_0(vw_38), _S195);
        accHi_0[2U] = _S205;
        uint vw_39 = (*(&kernelContext_0)->vs_0)[_S199 + 24U];
        float _S206 = fma(pj_9, attnLo_0((*(&kernelContext_0)->vs_0)[_S199 + 24U]), _S196);
        accLo_0[3U] = _S206;
        float _S207 = fma(pj_9, attnHi_0(vw_39), _S197);
        accHi_0[3U] = _S207;
        float pj_10 = (*(&kernelContext_0)->ps_0)[_S73];
        float _S208 = _S198 + (*(&kernelContext_0)->ps_0)[_S73];
        uint _S209 = 330U + kk_0;
        uint vw_40 = (*(&kernelContext_0)->vs_0)[_S209];
        float _S210 = fma((*(&kernelContext_0)->ps_0)[_S73], attnLo_0((*(&kernelContext_0)->vs_0)[_S209]), _S200);
        accLo_0[0U] = _S210;
        float _S211 = fma(pj_10, attnHi_0(vw_40), _S201);
        accHi_0[0U] = _S211;
        uint vw_41 = (*(&kernelContext_0)->vs_0)[_S209 + 8U];
        float _S212 = fma(pj_10, attnLo_0((*(&kernelContext_0)->vs_0)[_S209 + 8U]), _S202);
        accLo_0[1U] = _S212;
        float _S213 = fma(pj_10, attnHi_0(vw_41), _S203);
        accHi_0[1U] = _S213;
        uint vw_42 = (*(&kernelContext_0)->vs_0)[_S209 + 16U];
        float _S214 = fma(pj_10, attnLo_0((*(&kernelContext_0)->vs_0)[_S209 + 16U]), _S204);
        accLo_0[2U] = _S214;
        float _S215 = fma(pj_10, attnHi_0(vw_42), _S205);
        accHi_0[2U] = _S215;
        uint vw_43 = (*(&kernelContext_0)->vs_0)[_S209 + 24U];
        float _S216 = fma(pj_10, attnLo_0((*(&kernelContext_0)->vs_0)[_S209 + 24U]), _S206);
        accLo_0[3U] = _S216;
        float _S217 = fma(pj_10, attnHi_0(vw_43), _S207);
        accHi_0[3U] = _S217;
        float pj_11 = (*(&kernelContext_0)->ps_0)[_S74];
        float _S218 = _S208 + (*(&kernelContext_0)->ps_0)[_S74];
        uint _S219 = 363U + kk_0;
        uint vw_44 = (*(&kernelContext_0)->vs_0)[_S219];
        float _S220 = fma((*(&kernelContext_0)->ps_0)[_S74], attnLo_0((*(&kernelContext_0)->vs_0)[_S219]), _S210);
        accLo_0[0U] = _S220;
        float _S221 = fma(pj_11, attnHi_0(vw_44), _S211);
        accHi_0[0U] = _S221;
        uint vw_45 = (*(&kernelContext_0)->vs_0)[_S219 + 8U];
        float _S222 = fma(pj_11, attnLo_0((*(&kernelContext_0)->vs_0)[_S219 + 8U]), _S212);
        accLo_0[1U] = _S222;
        float _S223 = fma(pj_11, attnHi_0(vw_45), _S213);
        accHi_0[1U] = _S223;
        uint vw_46 = (*(&kernelContext_0)->vs_0)[_S219 + 16U];
        float _S224 = fma(pj_11, attnLo_0((*(&kernelContext_0)->vs_0)[_S219 + 16U]), _S214);
        accLo_0[2U] = _S224;
        float _S225 = fma(pj_11, attnHi_0(vw_46), _S215);
        accHi_0[2U] = _S225;
        uint vw_47 = (*(&kernelContext_0)->vs_0)[_S219 + 24U];
        float _S226 = fma(pj_11, attnLo_0((*(&kernelContext_0)->vs_0)[_S219 + 24U]), _S216);
        accLo_0[3U] = _S226;
        float _S227 = fma(pj_11, attnHi_0(vw_47), _S217);
        accHi_0[3U] = _S227;
        float pj_12 = (*(&kernelContext_0)->ps_0)[_S75];
        float _S228 = _S218 + (*(&kernelContext_0)->ps_0)[_S75];
        uint _S229 = 396U + kk_0;
        uint vw_48 = (*(&kernelContext_0)->vs_0)[_S229];
        float _S230 = fma((*(&kernelContext_0)->ps_0)[_S75], attnLo_0((*(&kernelContext_0)->vs_0)[_S229]), _S220);
        accLo_0[0U] = _S230;
        float _S231 = fma(pj_12, attnHi_0(vw_48), _S221);
        accHi_0[0U] = _S231;
        uint vw_49 = (*(&kernelContext_0)->vs_0)[_S229 + 8U];
        float _S232 = fma(pj_12, attnLo_0((*(&kernelContext_0)->vs_0)[_S229 + 8U]), _S222);
        accLo_0[1U] = _S232;
        float _S233 = fma(pj_12, attnHi_0(vw_49), _S223);
        accHi_0[1U] = _S233;
        uint vw_50 = (*(&kernelContext_0)->vs_0)[_S229 + 16U];
        float _S234 = fma(pj_12, attnLo_0((*(&kernelContext_0)->vs_0)[_S229 + 16U]), _S224);
        accLo_0[2U] = _S234;
        float _S235 = fma(pj_12, attnHi_0(vw_50), _S225);
        accHi_0[2U] = _S235;
        uint vw_51 = (*(&kernelContext_0)->vs_0)[_S229 + 24U];
        float _S236 = fma(pj_12, attnLo_0((*(&kernelContext_0)->vs_0)[_S229 + 24U]), _S226);
        accLo_0[3U] = _S236;
        float _S237 = fma(pj_12, attnHi_0(vw_51), _S227);
        accHi_0[3U] = _S237;
        float pj_13 = (*(&kernelContext_0)->ps_0)[_S76];
        float _S238 = _S228 + (*(&kernelContext_0)->ps_0)[_S76];
        uint _S239 = 429U + kk_0;
        uint vw_52 = (*(&kernelContext_0)->vs_0)[_S239];
        float _S240 = fma((*(&kernelContext_0)->ps_0)[_S76], attnLo_0((*(&kernelContext_0)->vs_0)[_S239]), _S230);
        accLo_0[0U] = _S240;
        float _S241 = fma(pj_13, attnHi_0(vw_52), _S231);
        accHi_0[0U] = _S241;
        uint vw_53 = (*(&kernelContext_0)->vs_0)[_S239 + 8U];
        float _S242 = fma(pj_13, attnLo_0((*(&kernelContext_0)->vs_0)[_S239 + 8U]), _S232);
        accLo_0[1U] = _S242;
        float _S243 = fma(pj_13, attnHi_0(vw_53), _S233);
        accHi_0[1U] = _S243;
        uint vw_54 = (*(&kernelContext_0)->vs_0)[_S239 + 16U];
        float _S244 = fma(pj_13, attnLo_0((*(&kernelContext_0)->vs_0)[_S239 + 16U]), _S234);
        accLo_0[2U] = _S244;
        float _S245 = fma(pj_13, attnHi_0(vw_54), _S235);
        accHi_0[2U] = _S245;
        uint vw_55 = (*(&kernelContext_0)->vs_0)[_S239 + 24U];
        float _S246 = fma(pj_13, attnLo_0((*(&kernelContext_0)->vs_0)[_S239 + 24U]), _S236);
        accLo_0[3U] = _S246;
        float _S247 = fma(pj_13, attnHi_0(vw_55), _S237);
        accHi_0[3U] = _S247;
        float pj_14 = (*(&kernelContext_0)->ps_0)[_S77];
        float _S248 = _S238 + (*(&kernelContext_0)->ps_0)[_S77];
        uint _S249 = 462U + kk_0;
        uint vw_56 = (*(&kernelContext_0)->vs_0)[_S249];
        float _S250 = fma((*(&kernelContext_0)->ps_0)[_S77], attnLo_0((*(&kernelContext_0)->vs_0)[_S249]), _S240);
        accLo_0[0U] = _S250;
        float _S251 = fma(pj_14, attnHi_0(vw_56), _S241);
        accHi_0[0U] = _S251;
        uint vw_57 = (*(&kernelContext_0)->vs_0)[_S249 + 8U];
        float _S252 = fma(pj_14, attnLo_0((*(&kernelContext_0)->vs_0)[_S249 + 8U]), _S242);
        accLo_0[1U] = _S252;
        float _S253 = fma(pj_14, attnHi_0(vw_57), _S243);
        accHi_0[1U] = _S253;
        uint vw_58 = (*(&kernelContext_0)->vs_0)[_S249 + 16U];
        float _S254 = fma(pj_14, attnLo_0((*(&kernelContext_0)->vs_0)[_S249 + 16U]), _S244);
        accLo_0[2U] = _S254;
        float _S255 = fma(pj_14, attnHi_0(vw_58), _S245);
        accHi_0[2U] = _S255;
        uint vw_59 = (*(&kernelContext_0)->vs_0)[_S249 + 24U];
        float _S256 = fma(pj_14, attnLo_0((*(&kernelContext_0)->vs_0)[_S249 + 24U]), _S246);
        accLo_0[3U] = _S256;
        float _S257 = fma(pj_14, attnHi_0(vw_59), _S247);
        accHi_0[3U] = _S257;
        float pj_15 = (*(&kernelContext_0)->ps_0)[_S78];
        float _S258 = _S248 + (*(&kernelContext_0)->ps_0)[_S78];
        uint _S259 = 495U + kk_0;
        uint vw_60 = (*(&kernelContext_0)->vs_0)[_S259];
        float _S260 = fma((*(&kernelContext_0)->ps_0)[_S78], attnLo_0((*(&kernelContext_0)->vs_0)[_S259]), _S250);
        accLo_0[0U] = _S260;
        float _S261 = fma(pj_15, attnHi_0(vw_60), _S251);
        accHi_0[0U] = _S261;
        uint vw_61 = (*(&kernelContext_0)->vs_0)[_S259 + 8U];
        float _S262 = fma(pj_15, attnLo_0((*(&kernelContext_0)->vs_0)[_S259 + 8U]), _S252);
        accLo_0[1U] = _S262;
        float _S263 = fma(pj_15, attnHi_0(vw_61), _S253);
        accHi_0[1U] = _S263;
        uint vw_62 = (*(&kernelContext_0)->vs_0)[_S259 + 16U];
        float _S264 = fma(pj_15, attnLo_0((*(&kernelContext_0)->vs_0)[_S259 + 16U]), _S254);
        accLo_0[2U] = _S264;
        float _S265 = fma(pj_15, attnHi_0(vw_62), _S255);
        accHi_0[2U] = _S265;
        uint vw_63 = (*(&kernelContext_0)->vs_0)[_S259 + 24U];
        float _S266 = fma(pj_15, attnLo_0((*(&kernelContext_0)->vs_0)[_S259 + 24U]), _S256);
        accLo_0[3U] = _S266;
        float _S267 = fma(pj_15, attnHi_0(vw_63), _S257);
        accHi_0[3U] = _S267;
        float pj_16 = (*(&kernelContext_0)->ps_0)[_S79];
        float _S268 = _S258 + (*(&kernelContext_0)->ps_0)[_S79];
        uint _S269 = 528U + kk_0;
        uint vw_64 = (*(&kernelContext_0)->vs_0)[_S269];
        float _S270 = fma((*(&kernelContext_0)->ps_0)[_S79], attnLo_0((*(&kernelContext_0)->vs_0)[_S269]), _S260);
        accLo_0[0U] = _S270;
        float _S271 = fma(pj_16, attnHi_0(vw_64), _S261);
        accHi_0[0U] = _S271;
        uint vw_65 = (*(&kernelContext_0)->vs_0)[_S269 + 8U];
        float _S272 = fma(pj_16, attnLo_0((*(&kernelContext_0)->vs_0)[_S269 + 8U]), _S262);
        accLo_0[1U] = _S272;
        float _S273 = fma(pj_16, attnHi_0(vw_65), _S263);
        accHi_0[1U] = _S273;
        uint vw_66 = (*(&kernelContext_0)->vs_0)[_S269 + 16U];
        float _S274 = fma(pj_16, attnLo_0((*(&kernelContext_0)->vs_0)[_S269 + 16U]), _S264);
        accLo_0[2U] = _S274;
        float _S275 = fma(pj_16, attnHi_0(vw_66), _S265);
        accHi_0[2U] = _S275;
        uint vw_67 = (*(&kernelContext_0)->vs_0)[_S269 + 24U];
        float _S276 = fma(pj_16, attnLo_0((*(&kernelContext_0)->vs_0)[_S269 + 24U]), _S266);
        accLo_0[3U] = _S276;
        float _S277 = fma(pj_16, attnHi_0(vw_67), _S267);
        accHi_0[3U] = _S277;
        float pj_17 = (*(&kernelContext_0)->ps_0)[_S80];
        float _S278 = _S268 + (*(&kernelContext_0)->ps_0)[_S80];
        uint _S279 = 561U + kk_0;
        uint vw_68 = (*(&kernelContext_0)->vs_0)[_S279];
        float _S280 = fma((*(&kernelContext_0)->ps_0)[_S80], attnLo_0((*(&kernelContext_0)->vs_0)[_S279]), _S270);
        accLo_0[0U] = _S280;
        float _S281 = fma(pj_17, attnHi_0(vw_68), _S271);
        accHi_0[0U] = _S281;
        uint vw_69 = (*(&kernelContext_0)->vs_0)[_S279 + 8U];
        float _S282 = fma(pj_17, attnLo_0((*(&kernelContext_0)->vs_0)[_S279 + 8U]), _S272);
        accLo_0[1U] = _S282;
        float _S283 = fma(pj_17, attnHi_0(vw_69), _S273);
        accHi_0[1U] = _S283;
        uint vw_70 = (*(&kernelContext_0)->vs_0)[_S279 + 16U];
        float _S284 = fma(pj_17, attnLo_0((*(&kernelContext_0)->vs_0)[_S279 + 16U]), _S274);
        accLo_0[2U] = _S284;
        float _S285 = fma(pj_17, attnHi_0(vw_70), _S275);
        accHi_0[2U] = _S285;
        uint vw_71 = (*(&kernelContext_0)->vs_0)[_S279 + 24U];
        float _S286 = fma(pj_17, attnLo_0((*(&kernelContext_0)->vs_0)[_S279 + 24U]), _S276);
        accLo_0[3U] = _S286;
        float _S287 = fma(pj_17, attnHi_0(vw_71), _S277);
        accHi_0[3U] = _S287;
        float pj_18 = (*(&kernelContext_0)->ps_0)[_S81];
        float _S288 = _S278 + (*(&kernelContext_0)->ps_0)[_S81];
        uint _S289 = 594U + kk_0;
        uint vw_72 = (*(&kernelContext_0)->vs_0)[_S289];
        float _S290 = fma((*(&kernelContext_0)->ps_0)[_S81], attnLo_0((*(&kernelContext_0)->vs_0)[_S289]), _S280);
        accLo_0[0U] = _S290;
        float _S291 = fma(pj_18, attnHi_0(vw_72), _S281);
        accHi_0[0U] = _S291;
        uint vw_73 = (*(&kernelContext_0)->vs_0)[_S289 + 8U];
        float _S292 = fma(pj_18, attnLo_0((*(&kernelContext_0)->vs_0)[_S289 + 8U]), _S282);
        accLo_0[1U] = _S292;
        float _S293 = fma(pj_18, attnHi_0(vw_73), _S283);
        accHi_0[1U] = _S293;
        uint vw_74 = (*(&kernelContext_0)->vs_0)[_S289 + 16U];
        float _S294 = fma(pj_18, attnLo_0((*(&kernelContext_0)->vs_0)[_S289 + 16U]), _S284);
        accLo_0[2U] = _S294;
        float _S295 = fma(pj_18, attnHi_0(vw_74), _S285);
        accHi_0[2U] = _S295;
        uint vw_75 = (*(&kernelContext_0)->vs_0)[_S289 + 24U];
        float _S296 = fma(pj_18, attnLo_0((*(&kernelContext_0)->vs_0)[_S289 + 24U]), _S286);
        accLo_0[3U] = _S296;
        float _S297 = fma(pj_18, attnHi_0(vw_75), _S287);
        accHi_0[3U] = _S297;
        float pj_19 = (*(&kernelContext_0)->ps_0)[_S82];
        float _S298 = _S288 + (*(&kernelContext_0)->ps_0)[_S82];
        uint _S299 = 627U + kk_0;
        uint vw_76 = (*(&kernelContext_0)->vs_0)[_S299];
        float _S300 = fma((*(&kernelContext_0)->ps_0)[_S82], attnLo_0((*(&kernelContext_0)->vs_0)[_S299]), _S290);
        accLo_0[0U] = _S300;
        float _S301 = fma(pj_19, attnHi_0(vw_76), _S291);
        accHi_0[0U] = _S301;
        uint vw_77 = (*(&kernelContext_0)->vs_0)[_S299 + 8U];
        float _S302 = fma(pj_19, attnLo_0((*(&kernelContext_0)->vs_0)[_S299 + 8U]), _S292);
        accLo_0[1U] = _S302;
        float _S303 = fma(pj_19, attnHi_0(vw_77), _S293);
        accHi_0[1U] = _S303;
        uint vw_78 = (*(&kernelContext_0)->vs_0)[_S299 + 16U];
        float _S304 = fma(pj_19, attnLo_0((*(&kernelContext_0)->vs_0)[_S299 + 16U]), _S294);
        accLo_0[2U] = _S304;
        float _S305 = fma(pj_19, attnHi_0(vw_78), _S295);
        accHi_0[2U] = _S305;
        uint vw_79 = (*(&kernelContext_0)->vs_0)[_S299 + 24U];
        float _S306 = fma(pj_19, attnLo_0((*(&kernelContext_0)->vs_0)[_S299 + 24U]), _S296);
        accLo_0[3U] = _S306;
        float _S307 = fma(pj_19, attnHi_0(vw_79), _S297);
        accHi_0[3U] = _S307;
        float pj_20 = (*(&kernelContext_0)->ps_0)[_S83];
        float _S308 = _S298 + (*(&kernelContext_0)->ps_0)[_S83];
        uint _S309 = 660U + kk_0;
        uint vw_80 = (*(&kernelContext_0)->vs_0)[_S309];
        float _S310 = fma((*(&kernelContext_0)->ps_0)[_S83], attnLo_0((*(&kernelContext_0)->vs_0)[_S309]), _S300);
        accLo_0[0U] = _S310;
        float _S311 = fma(pj_20, attnHi_0(vw_80), _S301);
        accHi_0[0U] = _S311;
        uint vw_81 = (*(&kernelContext_0)->vs_0)[_S309 + 8U];
        float _S312 = fma(pj_20, attnLo_0((*(&kernelContext_0)->vs_0)[_S309 + 8U]), _S302);
        accLo_0[1U] = _S312;
        float _S313 = fma(pj_20, attnHi_0(vw_81), _S303);
        accHi_0[1U] = _S313;
        uint vw_82 = (*(&kernelContext_0)->vs_0)[_S309 + 16U];
        float _S314 = fma(pj_20, attnLo_0((*(&kernelContext_0)->vs_0)[_S309 + 16U]), _S304);
        accLo_0[2U] = _S314;
        float _S315 = fma(pj_20, attnHi_0(vw_82), _S305);
        accHi_0[2U] = _S315;
        uint vw_83 = (*(&kernelContext_0)->vs_0)[_S309 + 24U];
        float _S316 = fma(pj_20, attnLo_0((*(&kernelContext_0)->vs_0)[_S309 + 24U]), _S306);
        accLo_0[3U] = _S316;
        float _S317 = fma(pj_20, attnHi_0(vw_83), _S307);
        accHi_0[3U] = _S317;
        float pj_21 = (*(&kernelContext_0)->ps_0)[_S84];
        float _S318 = _S308 + (*(&kernelContext_0)->ps_0)[_S84];
        uint _S319 = 693U + kk_0;
        uint vw_84 = (*(&kernelContext_0)->vs_0)[_S319];
        float _S320 = fma((*(&kernelContext_0)->ps_0)[_S84], attnLo_0((*(&kernelContext_0)->vs_0)[_S319]), _S310);
        accLo_0[0U] = _S320;
        float _S321 = fma(pj_21, attnHi_0(vw_84), _S311);
        accHi_0[0U] = _S321;
        uint vw_85 = (*(&kernelContext_0)->vs_0)[_S319 + 8U];
        float _S322 = fma(pj_21, attnLo_0((*(&kernelContext_0)->vs_0)[_S319 + 8U]), _S312);
        accLo_0[1U] = _S322;
        float _S323 = fma(pj_21, attnHi_0(vw_85), _S313);
        accHi_0[1U] = _S323;
        uint vw_86 = (*(&kernelContext_0)->vs_0)[_S319 + 16U];
        float _S324 = fma(pj_21, attnLo_0((*(&kernelContext_0)->vs_0)[_S319 + 16U]), _S314);
        accLo_0[2U] = _S324;
        float _S325 = fma(pj_21, attnHi_0(vw_86), _S315);
        accHi_0[2U] = _S325;
        uint vw_87 = (*(&kernelContext_0)->vs_0)[_S319 + 24U];
        float _S326 = fma(pj_21, attnLo_0((*(&kernelContext_0)->vs_0)[_S319 + 24U]), _S316);
        accLo_0[3U] = _S326;
        float _S327 = fma(pj_21, attnHi_0(vw_87), _S317);
        accHi_0[3U] = _S327;
        float pj_22 = (*(&kernelContext_0)->ps_0)[_S85];
        float _S328 = _S318 + (*(&kernelContext_0)->ps_0)[_S85];
        uint _S329 = 726U + kk_0;
        uint vw_88 = (*(&kernelContext_0)->vs_0)[_S329];
        float _S330 = fma((*(&kernelContext_0)->ps_0)[_S85], attnLo_0((*(&kernelContext_0)->vs_0)[_S329]), _S320);
        accLo_0[0U] = _S330;
        float _S331 = fma(pj_22, attnHi_0(vw_88), _S321);
        accHi_0[0U] = _S331;
        uint vw_89 = (*(&kernelContext_0)->vs_0)[_S329 + 8U];
        float _S332 = fma(pj_22, attnLo_0((*(&kernelContext_0)->vs_0)[_S329 + 8U]), _S322);
        accLo_0[1U] = _S332;
        float _S333 = fma(pj_22, attnHi_0(vw_89), _S323);
        accHi_0[1U] = _S333;
        uint vw_90 = (*(&kernelContext_0)->vs_0)[_S329 + 16U];
        float _S334 = fma(pj_22, attnLo_0((*(&kernelContext_0)->vs_0)[_S329 + 16U]), _S324);
        accLo_0[2U] = _S334;
        float _S335 = fma(pj_22, attnHi_0(vw_90), _S325);
        accHi_0[2U] = _S335;
        uint vw_91 = (*(&kernelContext_0)->vs_0)[_S329 + 24U];
        float _S336 = fma(pj_22, attnLo_0((*(&kernelContext_0)->vs_0)[_S329 + 24U]), _S326);
        accLo_0[3U] = _S336;
        float _S337 = fma(pj_22, attnHi_0(vw_91), _S327);
        accHi_0[3U] = _S337;
        float pj_23 = (*(&kernelContext_0)->ps_0)[_S86];
        float _S338 = _S328 + (*(&kernelContext_0)->ps_0)[_S86];
        uint _S339 = 759U + kk_0;
        uint vw_92 = (*(&kernelContext_0)->vs_0)[_S339];
        float _S340 = fma((*(&kernelContext_0)->ps_0)[_S86], attnLo_0((*(&kernelContext_0)->vs_0)[_S339]), _S330);
        accLo_0[0U] = _S340;
        float _S341 = fma(pj_23, attnHi_0(vw_92), _S331);
        accHi_0[0U] = _S341;
        uint vw_93 = (*(&kernelContext_0)->vs_0)[_S339 + 8U];
        float _S342 = fma(pj_23, attnLo_0((*(&kernelContext_0)->vs_0)[_S339 + 8U]), _S332);
        accLo_0[1U] = _S342;
        float _S343 = fma(pj_23, attnHi_0(vw_93), _S333);
        accHi_0[1U] = _S343;
        uint vw_94 = (*(&kernelContext_0)->vs_0)[_S339 + 16U];
        float _S344 = fma(pj_23, attnLo_0((*(&kernelContext_0)->vs_0)[_S339 + 16U]), _S334);
        accLo_0[2U] = _S344;
        float _S345 = fma(pj_23, attnHi_0(vw_94), _S335);
        accHi_0[2U] = _S345;
        uint vw_95 = (*(&kernelContext_0)->vs_0)[_S339 + 24U];
        float _S346 = fma(pj_23, attnLo_0((*(&kernelContext_0)->vs_0)[_S339 + 24U]), _S336);
        accLo_0[3U] = _S346;
        float _S347 = fma(pj_23, attnHi_0(vw_95), _S337);
        accHi_0[3U] = _S347;
        float pj_24 = (*(&kernelContext_0)->ps_0)[_S87];
        float _S348 = _S338 + (*(&kernelContext_0)->ps_0)[_S87];
        uint _S349 = 792U + kk_0;
        uint vw_96 = (*(&kernelContext_0)->vs_0)[_S349];
        float _S350 = fma((*(&kernelContext_0)->ps_0)[_S87], attnLo_0((*(&kernelContext_0)->vs_0)[_S349]), _S340);
        accLo_0[0U] = _S350;
        float _S351 = fma(pj_24, attnHi_0(vw_96), _S341);
        accHi_0[0U] = _S351;
        uint vw_97 = (*(&kernelContext_0)->vs_0)[_S349 + 8U];
        float _S352 = fma(pj_24, attnLo_0((*(&kernelContext_0)->vs_0)[_S349 + 8U]), _S342);
        accLo_0[1U] = _S352;
        float _S353 = fma(pj_24, attnHi_0(vw_97), _S343);
        accHi_0[1U] = _S353;
        uint vw_98 = (*(&kernelContext_0)->vs_0)[_S349 + 16U];
        float _S354 = fma(pj_24, attnLo_0((*(&kernelContext_0)->vs_0)[_S349 + 16U]), _S344);
        accLo_0[2U] = _S354;
        float _S355 = fma(pj_24, attnHi_0(vw_98), _S345);
        accHi_0[2U] = _S355;
        uint vw_99 = (*(&kernelContext_0)->vs_0)[_S349 + 24U];
        float _S356 = fma(pj_24, attnLo_0((*(&kernelContext_0)->vs_0)[_S349 + 24U]), _S346);
        accLo_0[3U] = _S356;
        float _S357 = fma(pj_24, attnHi_0(vw_99), _S347);
        accHi_0[3U] = _S357;
        float pj_25 = (*(&kernelContext_0)->ps_0)[_S88];
        float _S358 = _S348 + (*(&kernelContext_0)->ps_0)[_S88];
        uint _S359 = 825U + kk_0;
        uint vw_100 = (*(&kernelContext_0)->vs_0)[_S359];
        float _S360 = fma((*(&kernelContext_0)->ps_0)[_S88], attnLo_0((*(&kernelContext_0)->vs_0)[_S359]), _S350);
        accLo_0[0U] = _S360;
        float _S361 = fma(pj_25, attnHi_0(vw_100), _S351);
        accHi_0[0U] = _S361;
        uint vw_101 = (*(&kernelContext_0)->vs_0)[_S359 + 8U];
        float _S362 = fma(pj_25, attnLo_0((*(&kernelContext_0)->vs_0)[_S359 + 8U]), _S352);
        accLo_0[1U] = _S362;
        float _S363 = fma(pj_25, attnHi_0(vw_101), _S353);
        accHi_0[1U] = _S363;
        uint vw_102 = (*(&kernelContext_0)->vs_0)[_S359 + 16U];
        float _S364 = fma(pj_25, attnLo_0((*(&kernelContext_0)->vs_0)[_S359 + 16U]), _S354);
        accLo_0[2U] = _S364;
        float _S365 = fma(pj_25, attnHi_0(vw_102), _S355);
        accHi_0[2U] = _S365;
        uint vw_103 = (*(&kernelContext_0)->vs_0)[_S359 + 24U];
        float _S366 = fma(pj_25, attnLo_0((*(&kernelContext_0)->vs_0)[_S359 + 24U]), _S356);
        accLo_0[3U] = _S366;
        float _S367 = fma(pj_25, attnHi_0(vw_103), _S357);
        accHi_0[3U] = _S367;
        float pj_26 = (*(&kernelContext_0)->ps_0)[_S89];
        float _S368 = _S358 + (*(&kernelContext_0)->ps_0)[_S89];
        uint _S369 = 858U + kk_0;
        uint vw_104 = (*(&kernelContext_0)->vs_0)[_S369];
        float _S370 = fma((*(&kernelContext_0)->ps_0)[_S89], attnLo_0((*(&kernelContext_0)->vs_0)[_S369]), _S360);
        accLo_0[0U] = _S370;
        float _S371 = fma(pj_26, attnHi_0(vw_104), _S361);
        accHi_0[0U] = _S371;
        uint vw_105 = (*(&kernelContext_0)->vs_0)[_S369 + 8U];
        float _S372 = fma(pj_26, attnLo_0((*(&kernelContext_0)->vs_0)[_S369 + 8U]), _S362);
        accLo_0[1U] = _S372;
        float _S373 = fma(pj_26, attnHi_0(vw_105), _S363);
        accHi_0[1U] = _S373;
        uint vw_106 = (*(&kernelContext_0)->vs_0)[_S369 + 16U];
        float _S374 = fma(pj_26, attnLo_0((*(&kernelContext_0)->vs_0)[_S369 + 16U]), _S364);
        accLo_0[2U] = _S374;
        float _S375 = fma(pj_26, attnHi_0(vw_106), _S365);
        accHi_0[2U] = _S375;
        uint vw_107 = (*(&kernelContext_0)->vs_0)[_S369 + 24U];
        float _S376 = fma(pj_26, attnLo_0((*(&kernelContext_0)->vs_0)[_S369 + 24U]), _S366);
        accLo_0[3U] = _S376;
        float _S377 = fma(pj_26, attnHi_0(vw_107), _S367);
        accHi_0[3U] = _S377;
        float pj_27 = (*(&kernelContext_0)->ps_0)[_S90];
        float _S378 = _S368 + (*(&kernelContext_0)->ps_0)[_S90];
        uint _S379 = 891U + kk_0;
        uint vw_108 = (*(&kernelContext_0)->vs_0)[_S379];
        float _S380 = fma((*(&kernelContext_0)->ps_0)[_S90], attnLo_0((*(&kernelContext_0)->vs_0)[_S379]), _S370);
        accLo_0[0U] = _S380;
        float _S381 = fma(pj_27, attnHi_0(vw_108), _S371);
        accHi_0[0U] = _S381;
        uint vw_109 = (*(&kernelContext_0)->vs_0)[_S379 + 8U];
        float _S382 = fma(pj_27, attnLo_0((*(&kernelContext_0)->vs_0)[_S379 + 8U]), _S372);
        accLo_0[1U] = _S382;
        float _S383 = fma(pj_27, attnHi_0(vw_109), _S373);
        accHi_0[1U] = _S383;
        uint vw_110 = (*(&kernelContext_0)->vs_0)[_S379 + 16U];
        float _S384 = fma(pj_27, attnLo_0((*(&kernelContext_0)->vs_0)[_S379 + 16U]), _S374);
        accLo_0[2U] = _S384;
        float _S385 = fma(pj_27, attnHi_0(vw_110), _S375);
        accHi_0[2U] = _S385;
        uint vw_111 = (*(&kernelContext_0)->vs_0)[_S379 + 24U];
        float _S386 = fma(pj_27, attnLo_0((*(&kernelContext_0)->vs_0)[_S379 + 24U]), _S376);
        accLo_0[3U] = _S386;
        float _S387 = fma(pj_27, attnHi_0(vw_111), _S377);
        accHi_0[3U] = _S387;
        float pj_28 = (*(&kernelContext_0)->ps_0)[_S91];
        float _S388 = _S378 + (*(&kernelContext_0)->ps_0)[_S91];
        uint _S389 = 924U + kk_0;
        uint vw_112 = (*(&kernelContext_0)->vs_0)[_S389];
        float _S390 = fma((*(&kernelContext_0)->ps_0)[_S91], attnLo_0((*(&kernelContext_0)->vs_0)[_S389]), _S380);
        accLo_0[0U] = _S390;
        float _S391 = fma(pj_28, attnHi_0(vw_112), _S381);
        accHi_0[0U] = _S391;
        uint vw_113 = (*(&kernelContext_0)->vs_0)[_S389 + 8U];
        float _S392 = fma(pj_28, attnLo_0((*(&kernelContext_0)->vs_0)[_S389 + 8U]), _S382);
        accLo_0[1U] = _S392;
        float _S393 = fma(pj_28, attnHi_0(vw_113), _S383);
        accHi_0[1U] = _S393;
        uint vw_114 = (*(&kernelContext_0)->vs_0)[_S389 + 16U];
        float _S394 = fma(pj_28, attnLo_0((*(&kernelContext_0)->vs_0)[_S389 + 16U]), _S384);
        accLo_0[2U] = _S394;
        float _S395 = fma(pj_28, attnHi_0(vw_114), _S385);
        accHi_0[2U] = _S395;
        uint vw_115 = (*(&kernelContext_0)->vs_0)[_S389 + 24U];
        float _S396 = fma(pj_28, attnLo_0((*(&kernelContext_0)->vs_0)[_S389 + 24U]), _S386);
        accLo_0[3U] = _S396;
        float _S397 = fma(pj_28, attnHi_0(vw_115), _S387);
        accHi_0[3U] = _S397;
        float pj_29 = (*(&kernelContext_0)->ps_0)[_S92];
        float _S398 = _S388 + (*(&kernelContext_0)->ps_0)[_S92];
        uint _S399 = 957U + kk_0;
        uint vw_116 = (*(&kernelContext_0)->vs_0)[_S399];
        float _S400 = fma((*(&kernelContext_0)->ps_0)[_S92], attnLo_0((*(&kernelContext_0)->vs_0)[_S399]), _S390);
        accLo_0[0U] = _S400;
        float _S401 = fma(pj_29, attnHi_0(vw_116), _S391);
        accHi_0[0U] = _S401;
        uint vw_117 = (*(&kernelContext_0)->vs_0)[_S399 + 8U];
        float _S402 = fma(pj_29, attnLo_0((*(&kernelContext_0)->vs_0)[_S399 + 8U]), _S392);
        accLo_0[1U] = _S402;
        float _S403 = fma(pj_29, attnHi_0(vw_117), _S393);
        accHi_0[1U] = _S403;
        uint vw_118 = (*(&kernelContext_0)->vs_0)[_S399 + 16U];
        float _S404 = fma(pj_29, attnLo_0((*(&kernelContext_0)->vs_0)[_S399 + 16U]), _S394);
        accLo_0[2U] = _S404;
        float _S405 = fma(pj_29, attnHi_0(vw_118), _S395);
        accHi_0[2U] = _S405;
        uint vw_119 = (*(&kernelContext_0)->vs_0)[_S399 + 24U];
        float _S406 = fma(pj_29, attnLo_0((*(&kernelContext_0)->vs_0)[_S399 + 24U]), _S396);
        accLo_0[3U] = _S406;
        float _S407 = fma(pj_29, attnHi_0(vw_119), _S397);
        accHi_0[3U] = _S407;
        float pj_30 = (*(&kernelContext_0)->ps_0)[_S93];
        float _S408 = _S398 + (*(&kernelContext_0)->ps_0)[_S93];
        uint _S409 = 990U + kk_0;
        uint vw_120 = (*(&kernelContext_0)->vs_0)[_S409];
        float _S410 = fma((*(&kernelContext_0)->ps_0)[_S93], attnLo_0((*(&kernelContext_0)->vs_0)[_S409]), _S400);
        accLo_0[0U] = _S410;
        float _S411 = fma(pj_30, attnHi_0(vw_120), _S401);
        accHi_0[0U] = _S411;
        uint vw_121 = (*(&kernelContext_0)->vs_0)[_S409 + 8U];
        float _S412 = fma(pj_30, attnLo_0((*(&kernelContext_0)->vs_0)[_S409 + 8U]), _S402);
        accLo_0[1U] = _S412;
        float _S413 = fma(pj_30, attnHi_0(vw_121), _S403);
        accHi_0[1U] = _S413;
        uint vw_122 = (*(&kernelContext_0)->vs_0)[_S409 + 16U];
        float _S414 = fma(pj_30, attnLo_0((*(&kernelContext_0)->vs_0)[_S409 + 16U]), _S404);
        accLo_0[2U] = _S414;
        float _S415 = fma(pj_30, attnHi_0(vw_122), _S405);
        accHi_0[2U] = _S415;
        uint vw_123 = (*(&kernelContext_0)->vs_0)[_S409 + 24U];
        float _S416 = fma(pj_30, attnLo_0((*(&kernelContext_0)->vs_0)[_S409 + 24U]), _S406);
        accLo_0[3U] = _S416;
        float _S417 = fma(pj_30, attnHi_0(vw_123), _S407);
        accHi_0[3U] = _S417;
        float pj_31 = (*(&kernelContext_0)->ps_0)[_S94];
        float l_2 = _S408 + (*(&kernelContext_0)->ps_0)[_S94];
        uint _S418 = 1023U + kk_0;
        uint vw_124 = (*(&kernelContext_0)->vs_0)[_S418];
        accLo_0[0U] = fma((*(&kernelContext_0)->ps_0)[_S94], attnLo_0((*(&kernelContext_0)->vs_0)[_S418]), _S410);
        accHi_0[0U] = fma(pj_31, attnHi_0(vw_124), _S411);
        uint vw_125 = (*(&kernelContext_0)->vs_0)[_S418 + 8U];
        accLo_0[1U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->vs_0)[_S418 + 8U]), _S412);
        accHi_0[1U] = fma(pj_31, attnHi_0(vw_125), _S413);
        uint vw_126 = (*(&kernelContext_0)->vs_0)[_S418 + 16U];
        accLo_0[2U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->vs_0)[_S418 + 16U]), _S414);
        accHi_0[2U] = fma(pj_31, attnHi_0(vw_126), _S415);
        uint vw_127 = (*(&kernelContext_0)->vs_0)[_S418 + 24U];
        accLo_0[3U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->vs_0)[_S418 + 24U]), _S416);
        accHi_0[3U] = fma(pj_31, attnHi_0(vw_127), _S417);
        b_2 = b_2 + 32U;
        m_2 = _S95;
        l_1 = l_2;
    }
    if(!live_0)
    {
        return;
    }
    uint row_1 = head_0 * (&kernelContext_0)->p_0->queries_0 + qi_0;
    if(((&kernelContext_0)->p_0->splits_1) > 1U)
    {
        uint rows_1 = p_1->heads_0 * (&kernelContext_0)->p_0->queries_0;
        uint pr_30 = split_0 * rows_1 + row_1;
        uint _S419 = attnAccBase_0((&kernelContext_0)->p_0->splits_1, rows_1) + pr_30 * (&kernelContext_0)->p_0->headDim_0;
        if(kk_0 == 0U)
        {
            uint _S420 = 2U * pr_30;
            *((&kernelContext_0)->partials_0+_S420) = m_2;
            *((&kernelContext_0)->partials_0+(_S420 + 1U)) = l_1;
        }
        if(kk_0 < _S29)
        {
            uint _S421 = _S419 + 2U * kk_0;
            float device* _S422 = (&kernelContext_0)->partials_0+_S421;
            bool _S423 = l_1 == 0.0;
            if(_S423)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[0U];
            }
            *_S422 = m_2;
            float device* _S424 = (&kernelContext_0)->partials_0+(_S421 + 1U);
            if(_S423)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[0U];
            }
            *_S424 = m_2;
        }
        uint pair_0 = kk_0 + 8U;
        if(pair_0 < _S29)
        {
            uint _S425 = _S419 + 2U * pair_0;
            float device* _S426 = (&kernelContext_0)->partials_0+_S425;
            bool _S427 = l_1 == 0.0;
            if(_S427)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[1U];
            }
            *_S426 = m_2;
            float device* _S428 = (&kernelContext_0)->partials_0+(_S425 + 1U);
            if(_S427)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[1U];
            }
            *_S428 = m_2;
        }
        uint pair_1 = kk_0 + 16U;
        if(pair_1 < _S29)
        {
            uint _S429 = _S419 + 2U * pair_1;
            float device* _S430 = (&kernelContext_0)->partials_0+_S429;
            bool _S431 = l_1 == 0.0;
            if(_S431)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[2U];
            }
            *_S430 = m_2;
            float device* _S432 = (&kernelContext_0)->partials_0+(_S429 + 1U);
            if(_S431)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[2U];
            }
            *_S432 = m_2;
        }
        uint pair_2 = kk_0 + 24U;
        if(pair_2 < _S29)
        {
            uint _S433 = _S419 + 2U * pair_2;
            float device* _S434 = (&kernelContext_0)->partials_0+_S433;
            bool _S435 = l_1 == 0.0;
            if(_S435)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[3U];
            }
            *_S434 = m_2;
            float device* _S436 = (&kernelContext_0)->partials_0+(_S433 + 1U);
            if(_S435)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[3U];
            }
            *_S436 = m_2;
        }
        return;
    }
    if(((&kernelContext_0)->p_0->writeLse_0) != 0U)
    {
        ok_0 = kk_0 == 0U;
    }
    else
    {
        ok_0 = false;
    }
    if(ok_0)
    {
        float device* _S437 = (&kernelContext_0)->lse_0+row_1;
        if(l_1 == 0.0)
        {
            m_2 = _S40;
        }
        else
        {
            m_2 = m_2 + attentionLog_0(l_1);
        }
        *_S437 = m_2;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(kk_0 >= _S29)
                {
                    break;
                }
                bool _S438 = l_1 == 0.0;
                if(_S438)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[0U], l_1);
                }
                if(_S438)
                {
                    hi_0 = 0.0;
                }
                else
                {
                    hi_0 = attentionNormalize_0(accHi_0[0U], l_1);
                }
                uint _S439 = 2U * kk_0;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S439)) = s_1;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S439 + 1U)) = hi_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_3 = kk_0 + 8U;
                if(pair_3 >= _S29)
                {
                    break;
                }
                bool _S440 = l_1 == 0.0;
                if(_S440)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[1U], l_1);
                }
                if(_S440)
                {
                    hi_0 = 0.0;
                }
                else
                {
                    hi_0 = attentionNormalize_0(accHi_0[1U], l_1);
                }
                uint _S441 = 2U * pair_3;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S441)) = s_1;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S441 + 1U)) = hi_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_4 = kk_0 + 16U;
                if(pair_4 >= _S29)
                {
                    break;
                }
                bool _S442 = l_1 == 0.0;
                if(_S442)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[2U], l_1);
                }
                if(_S442)
                {
                    hi_0 = 0.0;
                }
                else
                {
                    hi_0 = attentionNormalize_0(accHi_0[2U], l_1);
                }
                uint _S443 = 2U * pair_4;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S443)) = s_1;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S443 + 1U)) = hi_0;
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_5 = kk_0 + 24U;
                if(pair_5 >= _S29)
                {
                    break;
                }
                bool _S444 = l_1 == 0.0;
                if(_S444)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[3U], l_1);
                }
                if(_S444)
                {
                    hi_0 = 0.0;
                }
                else
                {
                    hi_0 = attentionNormalize_0(accHi_0[3U], l_1);
                }
                uint _S445 = 2U * pair_5;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S445)) = s_1;
                *((&kernelContext_0)->o_0+(row_1 * (&kernelContext_0)->p_0->headDim_0 + _S445 + 1U)) = hi_0;
                break;
            }
            break;
        }
        break;
    }
    return;
}

