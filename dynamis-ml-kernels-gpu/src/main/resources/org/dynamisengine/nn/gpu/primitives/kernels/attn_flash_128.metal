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

uint qF32ToF16_0(float f_1)
{
    uint x_4 = (as_type<uint>((f_1)));
    uint sign_0 = (x_4 >> 16U) & 32768U;
    uint e_4 = (x_4 >> 23U) & 255U;
    uint mant_0 = x_4 & 8388607U;
    uint h_0;
    if(e_4 == 255U)
    {
        uint _S14 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S14 | h_0;
    }
    int exp_0 = int(e_4) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S15;
    if(exp_0 <= int(0))
    {
        if(exp_0 < int(-10))
        {
            return sign_0;
        }
        uint mant_1 = mant_0 | 8388608U;
        uint shift_0 = uint(int(14) - exp_0);
        uint h_1 = mant_1 >> shift_0;
        uint rem_0 = mant_1 & ((1U << shift_0) - 1U);
        uint halfway_0 = 1U << (shift_0 - 1U);
        if(rem_0 > halfway_0)
        {
            _S15 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S15 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S15 = false;
            }
        }
        if(_S15)
        {
            h_0 = h_1 + 1U;
        }
        else
        {
            h_0 = h_1;
        }
        return sign_0 | h_0;
    }
    uint h_2 = (uint(exp_0) << 10U) | (mant_0 >> 13U);
    uint rem_1 = mant_0 & 8191U;
    if(rem_1 > 4096U)
    {
        _S15 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S15 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S15 = false;
        }
    }
    if(_S15)
    {
        h_0 = h_2 + 1U;
    }
    else
    {
        h_0 = h_2;
    }
    return sign_0 | h_0;
}

uint attnPack_0(float lo_0, float hi_0)
{
    return (qF32ToF16_0(lo_0)) | ((qF32ToF16_0(hi_0)) << 16U);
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
    uint device* o_0;
    array<uint, int(2080)> threadgroup* kvTile_0;
    array<float, int(512)> threadgroup* ss_0;
    array<float, int(512)> threadgroup* ps_0;
};

[[kernel]] void attn_flash_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], AttnParams_0 constant* p_1 [[buffer(8)]], uint device* q_1 [[buffer(0)]], uint device* lens_2 [[buffer(7)]], uint device* table_1 [[buffer(5)]], uint device* k_2 [[buffer(1)]], uint device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(4)]], float device* lse_1 [[buffer(6)]], uint device* o_1 [[buffer(3)]])
{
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
    uint _S26;
    uint _S27;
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
    threadgroup array<uint, int(2080)> kvTile_1;
    (&kernelContext_0)->kvTile_0 = &kvTile_1;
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
    uint _S28 = kvHead_0 * hpk_0;
    uint qi_0;
    if(live_0)
    {
        uint _S29 = r_1 / (&kernelContext_0)->p_0->queries_0;
        qi_0 = _S29;
    }
    else
    {
        qi_0 = 0U;
    }
    uint head_0 = _S28 + qi_0;
    if(live_0)
    {
        uint _S30 = r_1 % (&kernelContext_0)->p_0->queries_0;
        qi_0 = _S30;
    }
    else
    {
        qi_0 = 0U;
    }
    bool _S31;
    uint kEnd_0;
    uint _S32 = (&kernelContext_0)->p_0->headDim_0 / 2U;
    uint offset_0 = (&kernelContext_0)->p_0->keys_0 - (&kernelContext_0)->p_0->queries_0;
    thread array<uint, int(64)> query_0;
    uint pr_0 = 0U;
    for(;;)
    {
        if(pr_0 < 64U)
        {
        }
        else
        {
            break;
        }
        if(live_0)
        {
            _S31 = pr_0 < _S32;
        }
        else
        {
            _S31 = false;
        }
        if(_S31)
        {
            kEnd_0 = *((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_0->queries_0 + qi_0) * _S32 + pr_0));
        }
        else
        {
            kEnd_0 = 0U;
        }
        query_0[pr_0] = kEnd_0;
        pr_0 = pr_0 + 1U;
    }
    uint kStart_0 = split_0 * (&kernelContext_0)->p_0->splitKeys_0;
    uint _S33 = min((&kernelContext_0)->p_0->keys_0, kStart_0 + (&kernelContext_0)->p_0->splitKeys_0);
    uint rLast_0 = min(r0_0 + 16U, rowsKv_0) - 1U;
    uint _S34 = (&kernelContext_0)->p_0->lengthGroup_1;
    uint _S35 = r0_0 / (&kernelContext_0)->p_0->queries_0;
    uint _S36 = _S28 + _S35;
    uint _S37 = rLast_0 / (&kernelContext_0)->p_0->queries_0;
    uint kEnd_1 = attnKeyEnd_0((&kernelContext_0)->lens_1, _S34, _S36, _S28 + _S37, _S33);
    if(((&kernelContext_0)->p_0->causal_0) != 0U)
    {
        uint _S38 = r0_0 / (&kernelContext_0)->p_0->queries_0;
        uint _S39 = rLast_0 / (&kernelContext_0)->p_0->queries_0;
        if(_S38 != _S39)
        {
            kEnd_0 = (&kernelContext_0)->p_0->queries_0 - 1U;
        }
        else
        {
            uint _S40 = rLast_0 % (&kernelContext_0)->p_0->queries_0;
            kEnd_0 = _S40;
        }
        kEnd_0 = min(kEnd_1, kEnd_0 + offset_0 + 1U);
    }
    else
    {
        kEnd_0 = kEnd_1;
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
        uint _S41 = head_0 / (&kernelContext_0)->p_0->lengthGroup_1;
        limit_0 = min(limit_0, *((&kernelContext_0)->lens_1+_S41));
    }
    float _S42 = dg_negative_infinity_0();
    thread array<float, int(8)> accLo_0;
    thread array<float, int(8)> accHi_0;
    float hi_1;
    float s_1;
    accLo_0[0U] = 0.0;
    accHi_0[0U] = 0.0;
    accLo_0[1U] = 0.0;
    accHi_0[1U] = 0.0;
    accLo_0[2U] = 0.0;
    accHi_0[2U] = 0.0;
    accLo_0[3U] = 0.0;
    accHi_0[3U] = 0.0;
    accLo_0[4U] = 0.0;
    accHi_0[4U] = 0.0;
    accLo_0[5U] = 0.0;
    accHi_0[5U] = 0.0;
    accLo_0[6U] = 0.0;
    accHi_0[6U] = 0.0;
    accLo_0[7U] = 0.0;
    accHi_0[7U] = 0.0;
    uint b_2 = kStart_0;
    float m_2 = _S42;
    float l_1 = 0.0;
    for(;;)
    {
        if(b_2 < kEnd_0)
        {
        }
        else
        {
            break;
        }
        bool ok_0;
        uint at_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint e_5 = t_0;
        for(;;)
        {
            if(e_5 < 2048U)
            {
            }
            else
            {
                break;
            }
            uint j_0 = e_5 / 64U;
            uint pr_1 = e_5 % 64U;
            uint key_0 = b_2 + j_0;
            if(key_0 < kEnd_0)
            {
                ok_0 = pr_1 < _S32;
            }
            else
            {
                ok_0 = false;
            }
            if(ok_0)
            {
                if(((&kernelContext_0)->p_0->pageSize_0) == 0U)
                {
                    pr_0 = (kvHead_0 * (&kernelContext_0)->p_0->cacheKeys_0 + key_0) * _S32 + pr_1;
                }
                else
                {
                    uint _S43 = key_0 / (&kernelContext_0)->p_0->pageSize_0;
                    uint _S44 = (*((&kernelContext_0)->table_0+_S43) * p_1->kvHeads_0 + kvHead_0) * (&kernelContext_0)->p_0->pageSize_0;
                    uint _S45 = key_0 % (&kernelContext_0)->p_0->pageSize_0;
                    pr_0 = (_S44 + _S45) * _S32 + pr_1;
                }
                at_0 = pr_0;
            }
            else
            {
                at_0 = 0U;
            }
            if(ok_0)
            {
                pr_0 = *((&kernelContext_0)->k_1+at_0);
            }
            else
            {
                pr_0 = 0U;
            }
            (*(&kernelContext_0)->kvTile_0)[j_0 * 65U + pr_1] = pr_0;
            e_5 = e_5 + 128U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        for(;;)
        {
            for(;;)
            {
                for(;;)
                {
                    uint key_1 = b_2 + kk_0;
                    uint p0_0 = 0U;
                    s_1 = 0.0;
                    for(;;)
                    {
                        if(p0_0 < 64U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S46 = kk_0 * 65U;
                        uint pr_2 = p0_0 + 1U;
                        uint pr_3 = p0_0 + 2U;
                        uint pr_4 = p0_0 + 3U;
                        uint pr_5 = p0_0 + 4U;
                        uint pr_6 = p0_0 + 5U;
                        uint pr_7 = p0_0 + 6U;
                        uint pr_8 = p0_0 + 7U;
                        float s_2 = fma(attnHi_0(query_0[pr_8]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_8]), fma(attnLo_0(query_0[pr_8]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_8]), fma(attnHi_0(query_0[pr_7]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_7]), fma(attnLo_0(query_0[pr_7]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_7]), fma(attnHi_0(query_0[pr_6]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_6]), fma(attnLo_0(query_0[pr_6]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_6]), fma(attnHi_0(query_0[pr_5]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_5]), fma(attnLo_0(query_0[pr_5]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_5]), fma(attnHi_0(query_0[pr_4]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_4]), fma(attnLo_0(query_0[pr_4]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_4]), fma(attnHi_0(query_0[pr_3]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_3]), fma(attnLo_0(query_0[pr_3]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_3]), fma(attnHi_0(query_0[pr_2]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_2]), fma(attnLo_0(query_0[pr_2]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + pr_2]), fma(attnHi_0(query_0[p0_0]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S46 + p0_0]), fma(attnLo_0(query_0[p0_0]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S46 + p0_0]), s_1))))))))))))))));
                        p0_0 = p0_0 + 8U;
                        s_1 = s_2;
                    }
                    if(live_0)
                    {
                        _S31 = key_1 < kEnd_0;
                    }
                    else
                    {
                        _S31 = false;
                    }
                    bool visible_0;
                    if(_S31)
                    {
                        visible_0 = key_1 < limit_0;
                    }
                    else
                    {
                        visible_0 = false;
                    }
                    uint _S47 = lr_0 * 32U;
                    _S16 = _S47;
                    uint _S48 = _S47 + kk_0;
                    _S24 = _S48;
                    _S17 = _S48;
                    if(visible_0)
                    {
                        hi_1 = s_1 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        hi_1 = _S42;
                    }
                    (*(&kernelContext_0)->ss_0)[_S48] = hi_1;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_1 = kk_0 + 8U;
                    _S18 = j_1;
                    uint key_2 = b_2 + j_1;
                    uint p0_1 = 0U;
                    float s_3 = 0.0;
                    for(;;)
                    {
                        if(p0_1 < 64U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S49 = j_1 * 65U;
                        uint pr_9 = p0_1 + 1U;
                        uint pr_10 = p0_1 + 2U;
                        uint pr_11 = p0_1 + 3U;
                        uint pr_12 = p0_1 + 4U;
                        uint pr_13 = p0_1 + 5U;
                        uint pr_14 = p0_1 + 6U;
                        uint pr_15 = p0_1 + 7U;
                        float s_4 = fma(attnHi_0(query_0[pr_15]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_15]), fma(attnLo_0(query_0[pr_15]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_15]), fma(attnHi_0(query_0[pr_14]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_14]), fma(attnLo_0(query_0[pr_14]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_14]), fma(attnHi_0(query_0[pr_13]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_13]), fma(attnLo_0(query_0[pr_13]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_13]), fma(attnHi_0(query_0[pr_12]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_12]), fma(attnLo_0(query_0[pr_12]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_12]), fma(attnHi_0(query_0[pr_11]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_11]), fma(attnLo_0(query_0[pr_11]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_11]), fma(attnHi_0(query_0[pr_10]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_10]), fma(attnLo_0(query_0[pr_10]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_10]), fma(attnHi_0(query_0[pr_9]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_9]), fma(attnLo_0(query_0[pr_9]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + pr_9]), fma(attnHi_0(query_0[p0_1]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S49 + p0_1]), fma(attnLo_0(query_0[p0_1]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S49 + p0_1]), s_3))))))))))))))));
                        p0_1 = p0_1 + 8U;
                        s_3 = s_4;
                    }
                    bool _S50;
                    if(live_0)
                    {
                        _S50 = key_2 < kEnd_0;
                    }
                    else
                    {
                        _S50 = false;
                    }
                    bool visible_1;
                    if(_S50)
                    {
                        visible_1 = key_2 < limit_0;
                    }
                    else
                    {
                        visible_1 = false;
                    }
                    uint _S51 = _S16 + j_1;
                    _S25 = _S51;
                    _S19 = _S51;
                    float _S52;
                    if(visible_1)
                    {
                        _S52 = s_3 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S52 = _S42;
                    }
                    (*(&kernelContext_0)->ss_0)[_S51] = _S52;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_2 = kk_0 + 16U;
                    _S20 = j_2;
                    uint key_3 = b_2 + j_2;
                    uint p0_2 = 0U;
                    float s_5 = 0.0;
                    for(;;)
                    {
                        if(p0_2 < 64U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S53 = j_2 * 65U;
                        uint pr_16 = p0_2 + 1U;
                        uint pr_17 = p0_2 + 2U;
                        uint pr_18 = p0_2 + 3U;
                        uint pr_19 = p0_2 + 4U;
                        uint pr_20 = p0_2 + 5U;
                        uint pr_21 = p0_2 + 6U;
                        uint pr_22 = p0_2 + 7U;
                        float s_6 = fma(attnHi_0(query_0[pr_22]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_22]), fma(attnLo_0(query_0[pr_22]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_22]), fma(attnHi_0(query_0[pr_21]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_21]), fma(attnLo_0(query_0[pr_21]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_21]), fma(attnHi_0(query_0[pr_20]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_20]), fma(attnLo_0(query_0[pr_20]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_20]), fma(attnHi_0(query_0[pr_19]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_19]), fma(attnLo_0(query_0[pr_19]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_19]), fma(attnHi_0(query_0[pr_18]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_18]), fma(attnLo_0(query_0[pr_18]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_18]), fma(attnHi_0(query_0[pr_17]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_17]), fma(attnLo_0(query_0[pr_17]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_17]), fma(attnHi_0(query_0[pr_16]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_16]), fma(attnLo_0(query_0[pr_16]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + pr_16]), fma(attnHi_0(query_0[p0_2]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S53 + p0_2]), fma(attnLo_0(query_0[p0_2]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S53 + p0_2]), s_5))))))))))))))));
                        p0_2 = p0_2 + 8U;
                        s_5 = s_6;
                    }
                    bool _S54;
                    if(live_0)
                    {
                        _S54 = key_3 < kEnd_0;
                    }
                    else
                    {
                        _S54 = false;
                    }
                    bool visible_2;
                    if(_S54)
                    {
                        visible_2 = key_3 < limit_0;
                    }
                    else
                    {
                        visible_2 = false;
                    }
                    uint _S55 = _S16 + j_2;
                    _S26 = _S55;
                    _S21 = _S55;
                    float _S56;
                    if(visible_2)
                    {
                        _S56 = s_5 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S56 = _S42;
                    }
                    (*(&kernelContext_0)->ss_0)[_S55] = _S56;
                    break;
                }
                break;
            }
            for(;;)
            {
                for(;;)
                {
                    uint j_3 = kk_0 + 24U;
                    _S22 = j_3;
                    uint key_4 = b_2 + j_3;
                    uint p0_3 = 0U;
                    float s_7 = 0.0;
                    for(;;)
                    {
                        if(p0_3 < 64U)
                        {
                        }
                        else
                        {
                            break;
                        }
                        uint _S57 = j_3 * 65U;
                        uint pr_23 = p0_3 + 1U;
                        uint pr_24 = p0_3 + 2U;
                        uint pr_25 = p0_3 + 3U;
                        uint pr_26 = p0_3 + 4U;
                        uint pr_27 = p0_3 + 5U;
                        uint pr_28 = p0_3 + 6U;
                        uint pr_29 = p0_3 + 7U;
                        float s_8 = fma(attnHi_0(query_0[pr_29]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_29]), fma(attnLo_0(query_0[pr_29]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_29]), fma(attnHi_0(query_0[pr_28]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_28]), fma(attnLo_0(query_0[pr_28]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_28]), fma(attnHi_0(query_0[pr_27]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_27]), fma(attnLo_0(query_0[pr_27]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_27]), fma(attnHi_0(query_0[pr_26]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_26]), fma(attnLo_0(query_0[pr_26]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_26]), fma(attnHi_0(query_0[pr_25]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_25]), fma(attnLo_0(query_0[pr_25]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_25]), fma(attnHi_0(query_0[pr_24]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_24]), fma(attnLo_0(query_0[pr_24]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_24]), fma(attnHi_0(query_0[pr_23]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_23]), fma(attnLo_0(query_0[pr_23]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + pr_23]), fma(attnHi_0(query_0[p0_3]), attnHi_0((*(&kernelContext_0)->kvTile_0)[_S57 + p0_3]), fma(attnLo_0(query_0[p0_3]), attnLo_0((*(&kernelContext_0)->kvTile_0)[_S57 + p0_3]), s_7))))))))))))))));
                        p0_3 = p0_3 + 8U;
                        s_7 = s_8;
                    }
                    bool _S58;
                    if(live_0)
                    {
                        _S58 = key_4 < kEnd_0;
                    }
                    else
                    {
                        _S58 = false;
                    }
                    bool visible_3;
                    if(_S58)
                    {
                        visible_3 = key_4 < limit_0;
                    }
                    else
                    {
                        visible_3 = false;
                    }
                    uint _S59 = _S16 + j_3;
                    _S27 = _S59;
                    _S23 = _S59;
                    float _S60;
                    if(visible_3)
                    {
                        _S60 = s_7 * (&kernelContext_0)->p_0->scale_0;
                    }
                    else
                    {
                        _S60 = _S42;
                    }
                    (*(&kernelContext_0)->ss_0)[_S59] = _S60;
                    break;
                }
                break;
            }
            break;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        uint e_6 = t_0;
        for(;;)
        {
            if(e_6 < 2048U)
            {
            }
            else
            {
                break;
            }
            uint j_4 = e_6 / 64U;
            uint pr_30 = e_6 % 64U;
            uint key_5 = b_2 + j_4;
            if(key_5 < kEnd_0)
            {
                ok_0 = pr_30 < _S32;
            }
            else
            {
                ok_0 = false;
            }
            if(ok_0)
            {
                if(((&kernelContext_0)->p_0->pageSize_0) == 0U)
                {
                    pr_0 = (kvHead_0 * (&kernelContext_0)->p_0->cacheKeys_0 + key_5) * _S32 + pr_30;
                }
                else
                {
                    uint _S61 = key_5 / (&kernelContext_0)->p_0->pageSize_0;
                    uint _S62 = (*((&kernelContext_0)->table_0+_S61) * p_1->kvHeads_0 + kvHead_0) * (&kernelContext_0)->p_0->pageSize_0;
                    uint _S63 = key_5 % (&kernelContext_0)->p_0->pageSize_0;
                    pr_0 = (_S62 + _S63) * _S32 + pr_30;
                }
                at_0 = pr_0;
            }
            else
            {
                at_0 = 0U;
            }
            if(ok_0)
            {
                pr_0 = *((&kernelContext_0)->v_0+at_0);
            }
            else
            {
                pr_0 = 0U;
            }
            (*(&kernelContext_0)->kvTile_0)[j_4 * 65U + pr_30] = pr_0;
            e_6 = e_6 + 128U;
        }
        uint _S64 = _S16 + 1U;
        uint _S65 = _S16 + 2U;
        uint _S66 = _S16 + 3U;
        uint _S67 = _S16 + 4U;
        uint _S68 = _S16 + 5U;
        uint _S69 = _S16 + 6U;
        uint _S70 = _S16 + 7U;
        uint _S71 = _S16 + 8U;
        uint _S72 = _S16 + 9U;
        uint _S73 = _S16 + 10U;
        uint _S74 = _S16 + 11U;
        uint _S75 = _S16 + 12U;
        uint _S76 = _S16 + 13U;
        uint _S77 = _S16 + 14U;
        uint _S78 = _S16 + 15U;
        uint _S79 = _S16 + 16U;
        uint _S80 = _S16 + 17U;
        uint _S81 = _S16 + 18U;
        uint _S82 = _S16 + 19U;
        uint _S83 = _S16 + 20U;
        uint _S84 = _S16 + 21U;
        uint _S85 = _S16 + 22U;
        uint _S86 = _S16 + 23U;
        uint _S87 = _S16 + 24U;
        uint _S88 = _S16 + 25U;
        uint _S89 = _S16 + 26U;
        uint _S90 = _S16 + 27U;
        uint _S91 = _S16 + 28U;
        uint _S92 = _S16 + 29U;
        uint _S93 = _S16 + 30U;
        uint _S94 = _S16 + 31U;
        float _S95 = max(m_2, max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(_S42, (*(&kernelContext_0)->ss_0)[_S16]), (*(&kernelContext_0)->ss_0)[_S64]), (*(&kernelContext_0)->ss_0)[_S65]), (*(&kernelContext_0)->ss_0)[_S66]), (*(&kernelContext_0)->ss_0)[_S67]), (*(&kernelContext_0)->ss_0)[_S68]), (*(&kernelContext_0)->ss_0)[_S69]), (*(&kernelContext_0)->ss_0)[_S70]), (*(&kernelContext_0)->ss_0)[_S71]), (*(&kernelContext_0)->ss_0)[_S72]), (*(&kernelContext_0)->ss_0)[_S73]), (*(&kernelContext_0)->ss_0)[_S74]), (*(&kernelContext_0)->ss_0)[_S75]), (*(&kernelContext_0)->ss_0)[_S76]), (*(&kernelContext_0)->ss_0)[_S77]), (*(&kernelContext_0)->ss_0)[_S78]), (*(&kernelContext_0)->ss_0)[_S79]), (*(&kernelContext_0)->ss_0)[_S80]), (*(&kernelContext_0)->ss_0)[_S81]), (*(&kernelContext_0)->ss_0)[_S82]), (*(&kernelContext_0)->ss_0)[_S83]), (*(&kernelContext_0)->ss_0)[_S84]), (*(&kernelContext_0)->ss_0)[_S85]), (*(&kernelContext_0)->ss_0)[_S86]), (*(&kernelContext_0)->ss_0)[_S87]), (*(&kernelContext_0)->ss_0)[_S88]), (*(&kernelContext_0)->ss_0)[_S89]), (*(&kernelContext_0)->ss_0)[_S90]), (*(&kernelContext_0)->ss_0)[_S91]), (*(&kernelContext_0)->ss_0)[_S92]), (*(&kernelContext_0)->ss_0)[_S93]), (*(&kernelContext_0)->ss_0)[_S94]));
        float alpha_0;
        if(m_2 == _S42)
        {
            alpha_0 = 0.0;
        }
        else
        {
            alpha_0 = flashExp_0(m_2 - _S95);
        }
        float s_9 = (*(&kernelContext_0)->ss_0)[_S24];
        float _S96;
        if(((*(&kernelContext_0)->ss_0)[_S24]) == _S42)
        {
            _S96 = 0.0;
        }
        else
        {
            _S96 = flashExp_0(s_9 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S17] = _S96;
        float s_10 = (*(&kernelContext_0)->ss_0)[_S25];
        float _S97;
        if(((*(&kernelContext_0)->ss_0)[_S25]) == _S42)
        {
            _S97 = 0.0;
        }
        else
        {
            _S97 = flashExp_0(s_10 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S19] = _S97;
        float s_11 = (*(&kernelContext_0)->ss_0)[_S26];
        float _S98;
        if(((*(&kernelContext_0)->ss_0)[_S26]) == _S42)
        {
            _S98 = 0.0;
        }
        else
        {
            _S98 = flashExp_0(s_11 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S21] = _S98;
        float s_12 = (*(&kernelContext_0)->ss_0)[_S27];
        float _S99;
        if(((*(&kernelContext_0)->ss_0)[_S27]) == _S42)
        {
            _S99 = 0.0;
        }
        else
        {
            _S99 = flashExp_0(s_12 - _S95);
        }
        (*(&kernelContext_0)->ps_0)[_S23] = _S99;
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
        float _S109 = accLo_0[4U] * alpha_0;
        accLo_0[4U] = _S109;
        float _S110 = accHi_0[4U] * alpha_0;
        accHi_0[4U] = _S110;
        float _S111 = accLo_0[5U] * alpha_0;
        accLo_0[5U] = _S111;
        float _S112 = accHi_0[5U] * alpha_0;
        accHi_0[5U] = _S112;
        float _S113 = accLo_0[6U] * alpha_0;
        accLo_0[6U] = _S113;
        float _S114 = accHi_0[6U] * alpha_0;
        accHi_0[6U] = _S114;
        float _S115 = accLo_0[7U] * alpha_0;
        accLo_0[7U] = _S115;
        float _S116 = accHi_0[7U] * alpha_0;
        accHi_0[7U] = _S116;
        float pj_0 = (*(&kernelContext_0)->ps_0)[_S16];
        float _S117 = _S100 + (*(&kernelContext_0)->ps_0)[_S16];
        uint vw_0 = (*(&kernelContext_0)->kvTile_0)[kk_0];
        float _S118 = fma((*(&kernelContext_0)->ps_0)[_S16], attnLo_0((*(&kernelContext_0)->kvTile_0)[kk_0]), _S101);
        accLo_0[0U] = _S118;
        float _S119 = fma(pj_0, attnHi_0(vw_0), _S102);
        accHi_0[0U] = _S119;
        uint vw_1 = (*(&kernelContext_0)->kvTile_0)[_S18];
        float _S120 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S18]), _S103);
        accLo_0[1U] = _S120;
        float _S121 = fma(pj_0, attnHi_0(vw_1), _S104);
        accHi_0[1U] = _S121;
        uint vw_2 = (*(&kernelContext_0)->kvTile_0)[_S20];
        float _S122 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S20]), _S105);
        accLo_0[2U] = _S122;
        float _S123 = fma(pj_0, attnHi_0(vw_2), _S106);
        accHi_0[2U] = _S123;
        uint vw_3 = (*(&kernelContext_0)->kvTile_0)[_S22];
        float _S124 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S22]), _S107);
        accLo_0[3U] = _S124;
        float _S125 = fma(pj_0, attnHi_0(vw_3), _S108);
        accHi_0[3U] = _S125;
        uint vw_4 = (*(&kernelContext_0)->kvTile_0)[kk_0 + 32U];
        float _S126 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[kk_0 + 32U]), _S109);
        accLo_0[4U] = _S126;
        float _S127 = fma(pj_0, attnHi_0(vw_4), _S110);
        accHi_0[4U] = _S127;
        uint vw_5 = (*(&kernelContext_0)->kvTile_0)[kk_0 + 40U];
        float _S128 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[kk_0 + 40U]), _S111);
        accLo_0[5U] = _S128;
        float _S129 = fma(pj_0, attnHi_0(vw_5), _S112);
        accHi_0[5U] = _S129;
        uint vw_6 = (*(&kernelContext_0)->kvTile_0)[kk_0 + 48U];
        float _S130 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[kk_0 + 48U]), _S113);
        accLo_0[6U] = _S130;
        float _S131 = fma(pj_0, attnHi_0(vw_6), _S114);
        accHi_0[6U] = _S131;
        uint vw_7 = (*(&kernelContext_0)->kvTile_0)[kk_0 + 56U];
        float _S132 = fma(pj_0, attnLo_0((*(&kernelContext_0)->kvTile_0)[kk_0 + 56U]), _S115);
        accLo_0[7U] = _S132;
        float _S133 = fma(pj_0, attnHi_0(vw_7), _S116);
        accHi_0[7U] = _S133;
        float pj_1 = (*(&kernelContext_0)->ps_0)[_S64];
        float _S134 = _S117 + (*(&kernelContext_0)->ps_0)[_S64];
        uint _S135 = 65U + kk_0;
        uint vw_8 = (*(&kernelContext_0)->kvTile_0)[_S135];
        float _S136 = fma((*(&kernelContext_0)->ps_0)[_S64], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135]), _S118);
        accLo_0[0U] = _S136;
        float _S137 = fma(pj_1, attnHi_0(vw_8), _S119);
        accHi_0[0U] = _S137;
        uint vw_9 = (*(&kernelContext_0)->kvTile_0)[_S135 + 8U];
        float _S138 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 8U]), _S120);
        accLo_0[1U] = _S138;
        float _S139 = fma(pj_1, attnHi_0(vw_9), _S121);
        accHi_0[1U] = _S139;
        uint vw_10 = (*(&kernelContext_0)->kvTile_0)[_S135 + 16U];
        float _S140 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 16U]), _S122);
        accLo_0[2U] = _S140;
        float _S141 = fma(pj_1, attnHi_0(vw_10), _S123);
        accHi_0[2U] = _S141;
        uint vw_11 = (*(&kernelContext_0)->kvTile_0)[_S135 + 24U];
        float _S142 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 24U]), _S124);
        accLo_0[3U] = _S142;
        float _S143 = fma(pj_1, attnHi_0(vw_11), _S125);
        accHi_0[3U] = _S143;
        uint vw_12 = (*(&kernelContext_0)->kvTile_0)[_S135 + 32U];
        float _S144 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 32U]), _S126);
        accLo_0[4U] = _S144;
        float _S145 = fma(pj_1, attnHi_0(vw_12), _S127);
        accHi_0[4U] = _S145;
        uint vw_13 = (*(&kernelContext_0)->kvTile_0)[_S135 + 40U];
        float _S146 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 40U]), _S128);
        accLo_0[5U] = _S146;
        float _S147 = fma(pj_1, attnHi_0(vw_13), _S129);
        accHi_0[5U] = _S147;
        uint vw_14 = (*(&kernelContext_0)->kvTile_0)[_S135 + 48U];
        float _S148 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 48U]), _S130);
        accLo_0[6U] = _S148;
        float _S149 = fma(pj_1, attnHi_0(vw_14), _S131);
        accHi_0[6U] = _S149;
        uint vw_15 = (*(&kernelContext_0)->kvTile_0)[_S135 + 56U];
        float _S150 = fma(pj_1, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S135 + 56U]), _S132);
        accLo_0[7U] = _S150;
        float _S151 = fma(pj_1, attnHi_0(vw_15), _S133);
        accHi_0[7U] = _S151;
        float pj_2 = (*(&kernelContext_0)->ps_0)[_S65];
        float _S152 = _S134 + (*(&kernelContext_0)->ps_0)[_S65];
        uint _S153 = 130U + kk_0;
        uint vw_16 = (*(&kernelContext_0)->kvTile_0)[_S153];
        float _S154 = fma((*(&kernelContext_0)->ps_0)[_S65], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153]), _S136);
        accLo_0[0U] = _S154;
        float _S155 = fma(pj_2, attnHi_0(vw_16), _S137);
        accHi_0[0U] = _S155;
        uint vw_17 = (*(&kernelContext_0)->kvTile_0)[_S153 + 8U];
        float _S156 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 8U]), _S138);
        accLo_0[1U] = _S156;
        float _S157 = fma(pj_2, attnHi_0(vw_17), _S139);
        accHi_0[1U] = _S157;
        uint vw_18 = (*(&kernelContext_0)->kvTile_0)[_S153 + 16U];
        float _S158 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 16U]), _S140);
        accLo_0[2U] = _S158;
        float _S159 = fma(pj_2, attnHi_0(vw_18), _S141);
        accHi_0[2U] = _S159;
        uint vw_19 = (*(&kernelContext_0)->kvTile_0)[_S153 + 24U];
        float _S160 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 24U]), _S142);
        accLo_0[3U] = _S160;
        float _S161 = fma(pj_2, attnHi_0(vw_19), _S143);
        accHi_0[3U] = _S161;
        uint vw_20 = (*(&kernelContext_0)->kvTile_0)[_S153 + 32U];
        float _S162 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 32U]), _S144);
        accLo_0[4U] = _S162;
        float _S163 = fma(pj_2, attnHi_0(vw_20), _S145);
        accHi_0[4U] = _S163;
        uint vw_21 = (*(&kernelContext_0)->kvTile_0)[_S153 + 40U];
        float _S164 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 40U]), _S146);
        accLo_0[5U] = _S164;
        float _S165 = fma(pj_2, attnHi_0(vw_21), _S147);
        accHi_0[5U] = _S165;
        uint vw_22 = (*(&kernelContext_0)->kvTile_0)[_S153 + 48U];
        float _S166 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 48U]), _S148);
        accLo_0[6U] = _S166;
        float _S167 = fma(pj_2, attnHi_0(vw_22), _S149);
        accHi_0[6U] = _S167;
        uint vw_23 = (*(&kernelContext_0)->kvTile_0)[_S153 + 56U];
        float _S168 = fma(pj_2, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S153 + 56U]), _S150);
        accLo_0[7U] = _S168;
        float _S169 = fma(pj_2, attnHi_0(vw_23), _S151);
        accHi_0[7U] = _S169;
        float pj_3 = (*(&kernelContext_0)->ps_0)[_S66];
        float _S170 = _S152 + (*(&kernelContext_0)->ps_0)[_S66];
        uint _S171 = 195U + kk_0;
        uint vw_24 = (*(&kernelContext_0)->kvTile_0)[_S171];
        float _S172 = fma((*(&kernelContext_0)->ps_0)[_S66], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171]), _S154);
        accLo_0[0U] = _S172;
        float _S173 = fma(pj_3, attnHi_0(vw_24), _S155);
        accHi_0[0U] = _S173;
        uint vw_25 = (*(&kernelContext_0)->kvTile_0)[_S171 + 8U];
        float _S174 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 8U]), _S156);
        accLo_0[1U] = _S174;
        float _S175 = fma(pj_3, attnHi_0(vw_25), _S157);
        accHi_0[1U] = _S175;
        uint vw_26 = (*(&kernelContext_0)->kvTile_0)[_S171 + 16U];
        float _S176 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 16U]), _S158);
        accLo_0[2U] = _S176;
        float _S177 = fma(pj_3, attnHi_0(vw_26), _S159);
        accHi_0[2U] = _S177;
        uint vw_27 = (*(&kernelContext_0)->kvTile_0)[_S171 + 24U];
        float _S178 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 24U]), _S160);
        accLo_0[3U] = _S178;
        float _S179 = fma(pj_3, attnHi_0(vw_27), _S161);
        accHi_0[3U] = _S179;
        uint vw_28 = (*(&kernelContext_0)->kvTile_0)[_S171 + 32U];
        float _S180 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 32U]), _S162);
        accLo_0[4U] = _S180;
        float _S181 = fma(pj_3, attnHi_0(vw_28), _S163);
        accHi_0[4U] = _S181;
        uint vw_29 = (*(&kernelContext_0)->kvTile_0)[_S171 + 40U];
        float _S182 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 40U]), _S164);
        accLo_0[5U] = _S182;
        float _S183 = fma(pj_3, attnHi_0(vw_29), _S165);
        accHi_0[5U] = _S183;
        uint vw_30 = (*(&kernelContext_0)->kvTile_0)[_S171 + 48U];
        float _S184 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 48U]), _S166);
        accLo_0[6U] = _S184;
        float _S185 = fma(pj_3, attnHi_0(vw_30), _S167);
        accHi_0[6U] = _S185;
        uint vw_31 = (*(&kernelContext_0)->kvTile_0)[_S171 + 56U];
        float _S186 = fma(pj_3, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S171 + 56U]), _S168);
        accLo_0[7U] = _S186;
        float _S187 = fma(pj_3, attnHi_0(vw_31), _S169);
        accHi_0[7U] = _S187;
        float pj_4 = (*(&kernelContext_0)->ps_0)[_S67];
        float _S188 = _S170 + (*(&kernelContext_0)->ps_0)[_S67];
        uint _S189 = 260U + kk_0;
        uint vw_32 = (*(&kernelContext_0)->kvTile_0)[_S189];
        float _S190 = fma((*(&kernelContext_0)->ps_0)[_S67], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189]), _S172);
        accLo_0[0U] = _S190;
        float _S191 = fma(pj_4, attnHi_0(vw_32), _S173);
        accHi_0[0U] = _S191;
        uint vw_33 = (*(&kernelContext_0)->kvTile_0)[_S189 + 8U];
        float _S192 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 8U]), _S174);
        accLo_0[1U] = _S192;
        float _S193 = fma(pj_4, attnHi_0(vw_33), _S175);
        accHi_0[1U] = _S193;
        uint vw_34 = (*(&kernelContext_0)->kvTile_0)[_S189 + 16U];
        float _S194 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 16U]), _S176);
        accLo_0[2U] = _S194;
        float _S195 = fma(pj_4, attnHi_0(vw_34), _S177);
        accHi_0[2U] = _S195;
        uint vw_35 = (*(&kernelContext_0)->kvTile_0)[_S189 + 24U];
        float _S196 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 24U]), _S178);
        accLo_0[3U] = _S196;
        float _S197 = fma(pj_4, attnHi_0(vw_35), _S179);
        accHi_0[3U] = _S197;
        uint vw_36 = (*(&kernelContext_0)->kvTile_0)[_S189 + 32U];
        float _S198 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 32U]), _S180);
        accLo_0[4U] = _S198;
        float _S199 = fma(pj_4, attnHi_0(vw_36), _S181);
        accHi_0[4U] = _S199;
        uint vw_37 = (*(&kernelContext_0)->kvTile_0)[_S189 + 40U];
        float _S200 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 40U]), _S182);
        accLo_0[5U] = _S200;
        float _S201 = fma(pj_4, attnHi_0(vw_37), _S183);
        accHi_0[5U] = _S201;
        uint vw_38 = (*(&kernelContext_0)->kvTile_0)[_S189 + 48U];
        float _S202 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 48U]), _S184);
        accLo_0[6U] = _S202;
        float _S203 = fma(pj_4, attnHi_0(vw_38), _S185);
        accHi_0[6U] = _S203;
        uint vw_39 = (*(&kernelContext_0)->kvTile_0)[_S189 + 56U];
        float _S204 = fma(pj_4, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S189 + 56U]), _S186);
        accLo_0[7U] = _S204;
        float _S205 = fma(pj_4, attnHi_0(vw_39), _S187);
        accHi_0[7U] = _S205;
        float pj_5 = (*(&kernelContext_0)->ps_0)[_S68];
        float _S206 = _S188 + (*(&kernelContext_0)->ps_0)[_S68];
        uint _S207 = 325U + kk_0;
        uint vw_40 = (*(&kernelContext_0)->kvTile_0)[_S207];
        float _S208 = fma((*(&kernelContext_0)->ps_0)[_S68], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207]), _S190);
        accLo_0[0U] = _S208;
        float _S209 = fma(pj_5, attnHi_0(vw_40), _S191);
        accHi_0[0U] = _S209;
        uint vw_41 = (*(&kernelContext_0)->kvTile_0)[_S207 + 8U];
        float _S210 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 8U]), _S192);
        accLo_0[1U] = _S210;
        float _S211 = fma(pj_5, attnHi_0(vw_41), _S193);
        accHi_0[1U] = _S211;
        uint vw_42 = (*(&kernelContext_0)->kvTile_0)[_S207 + 16U];
        float _S212 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 16U]), _S194);
        accLo_0[2U] = _S212;
        float _S213 = fma(pj_5, attnHi_0(vw_42), _S195);
        accHi_0[2U] = _S213;
        uint vw_43 = (*(&kernelContext_0)->kvTile_0)[_S207 + 24U];
        float _S214 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 24U]), _S196);
        accLo_0[3U] = _S214;
        float _S215 = fma(pj_5, attnHi_0(vw_43), _S197);
        accHi_0[3U] = _S215;
        uint vw_44 = (*(&kernelContext_0)->kvTile_0)[_S207 + 32U];
        float _S216 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 32U]), _S198);
        accLo_0[4U] = _S216;
        float _S217 = fma(pj_5, attnHi_0(vw_44), _S199);
        accHi_0[4U] = _S217;
        uint vw_45 = (*(&kernelContext_0)->kvTile_0)[_S207 + 40U];
        float _S218 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 40U]), _S200);
        accLo_0[5U] = _S218;
        float _S219 = fma(pj_5, attnHi_0(vw_45), _S201);
        accHi_0[5U] = _S219;
        uint vw_46 = (*(&kernelContext_0)->kvTile_0)[_S207 + 48U];
        float _S220 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 48U]), _S202);
        accLo_0[6U] = _S220;
        float _S221 = fma(pj_5, attnHi_0(vw_46), _S203);
        accHi_0[6U] = _S221;
        uint vw_47 = (*(&kernelContext_0)->kvTile_0)[_S207 + 56U];
        float _S222 = fma(pj_5, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S207 + 56U]), _S204);
        accLo_0[7U] = _S222;
        float _S223 = fma(pj_5, attnHi_0(vw_47), _S205);
        accHi_0[7U] = _S223;
        float pj_6 = (*(&kernelContext_0)->ps_0)[_S69];
        float _S224 = _S206 + (*(&kernelContext_0)->ps_0)[_S69];
        uint _S225 = 390U + kk_0;
        uint vw_48 = (*(&kernelContext_0)->kvTile_0)[_S225];
        float _S226 = fma((*(&kernelContext_0)->ps_0)[_S69], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225]), _S208);
        accLo_0[0U] = _S226;
        float _S227 = fma(pj_6, attnHi_0(vw_48), _S209);
        accHi_0[0U] = _S227;
        uint vw_49 = (*(&kernelContext_0)->kvTile_0)[_S225 + 8U];
        float _S228 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 8U]), _S210);
        accLo_0[1U] = _S228;
        float _S229 = fma(pj_6, attnHi_0(vw_49), _S211);
        accHi_0[1U] = _S229;
        uint vw_50 = (*(&kernelContext_0)->kvTile_0)[_S225 + 16U];
        float _S230 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 16U]), _S212);
        accLo_0[2U] = _S230;
        float _S231 = fma(pj_6, attnHi_0(vw_50), _S213);
        accHi_0[2U] = _S231;
        uint vw_51 = (*(&kernelContext_0)->kvTile_0)[_S225 + 24U];
        float _S232 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 24U]), _S214);
        accLo_0[3U] = _S232;
        float _S233 = fma(pj_6, attnHi_0(vw_51), _S215);
        accHi_0[3U] = _S233;
        uint vw_52 = (*(&kernelContext_0)->kvTile_0)[_S225 + 32U];
        float _S234 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 32U]), _S216);
        accLo_0[4U] = _S234;
        float _S235 = fma(pj_6, attnHi_0(vw_52), _S217);
        accHi_0[4U] = _S235;
        uint vw_53 = (*(&kernelContext_0)->kvTile_0)[_S225 + 40U];
        float _S236 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 40U]), _S218);
        accLo_0[5U] = _S236;
        float _S237 = fma(pj_6, attnHi_0(vw_53), _S219);
        accHi_0[5U] = _S237;
        uint vw_54 = (*(&kernelContext_0)->kvTile_0)[_S225 + 48U];
        float _S238 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 48U]), _S220);
        accLo_0[6U] = _S238;
        float _S239 = fma(pj_6, attnHi_0(vw_54), _S221);
        accHi_0[6U] = _S239;
        uint vw_55 = (*(&kernelContext_0)->kvTile_0)[_S225 + 56U];
        float _S240 = fma(pj_6, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S225 + 56U]), _S222);
        accLo_0[7U] = _S240;
        float _S241 = fma(pj_6, attnHi_0(vw_55), _S223);
        accHi_0[7U] = _S241;
        float pj_7 = (*(&kernelContext_0)->ps_0)[_S70];
        float _S242 = _S224 + (*(&kernelContext_0)->ps_0)[_S70];
        uint _S243 = 455U + kk_0;
        uint vw_56 = (*(&kernelContext_0)->kvTile_0)[_S243];
        float _S244 = fma((*(&kernelContext_0)->ps_0)[_S70], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243]), _S226);
        accLo_0[0U] = _S244;
        float _S245 = fma(pj_7, attnHi_0(vw_56), _S227);
        accHi_0[0U] = _S245;
        uint vw_57 = (*(&kernelContext_0)->kvTile_0)[_S243 + 8U];
        float _S246 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 8U]), _S228);
        accLo_0[1U] = _S246;
        float _S247 = fma(pj_7, attnHi_0(vw_57), _S229);
        accHi_0[1U] = _S247;
        uint vw_58 = (*(&kernelContext_0)->kvTile_0)[_S243 + 16U];
        float _S248 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 16U]), _S230);
        accLo_0[2U] = _S248;
        float _S249 = fma(pj_7, attnHi_0(vw_58), _S231);
        accHi_0[2U] = _S249;
        uint vw_59 = (*(&kernelContext_0)->kvTile_0)[_S243 + 24U];
        float _S250 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 24U]), _S232);
        accLo_0[3U] = _S250;
        float _S251 = fma(pj_7, attnHi_0(vw_59), _S233);
        accHi_0[3U] = _S251;
        uint vw_60 = (*(&kernelContext_0)->kvTile_0)[_S243 + 32U];
        float _S252 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 32U]), _S234);
        accLo_0[4U] = _S252;
        float _S253 = fma(pj_7, attnHi_0(vw_60), _S235);
        accHi_0[4U] = _S253;
        uint vw_61 = (*(&kernelContext_0)->kvTile_0)[_S243 + 40U];
        float _S254 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 40U]), _S236);
        accLo_0[5U] = _S254;
        float _S255 = fma(pj_7, attnHi_0(vw_61), _S237);
        accHi_0[5U] = _S255;
        uint vw_62 = (*(&kernelContext_0)->kvTile_0)[_S243 + 48U];
        float _S256 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 48U]), _S238);
        accLo_0[6U] = _S256;
        float _S257 = fma(pj_7, attnHi_0(vw_62), _S239);
        accHi_0[6U] = _S257;
        uint vw_63 = (*(&kernelContext_0)->kvTile_0)[_S243 + 56U];
        float _S258 = fma(pj_7, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S243 + 56U]), _S240);
        accLo_0[7U] = _S258;
        float _S259 = fma(pj_7, attnHi_0(vw_63), _S241);
        accHi_0[7U] = _S259;
        float pj_8 = (*(&kernelContext_0)->ps_0)[_S71];
        float _S260 = _S242 + (*(&kernelContext_0)->ps_0)[_S71];
        uint _S261 = 520U + kk_0;
        uint vw_64 = (*(&kernelContext_0)->kvTile_0)[_S261];
        float _S262 = fma((*(&kernelContext_0)->ps_0)[_S71], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261]), _S244);
        accLo_0[0U] = _S262;
        float _S263 = fma(pj_8, attnHi_0(vw_64), _S245);
        accHi_0[0U] = _S263;
        uint vw_65 = (*(&kernelContext_0)->kvTile_0)[_S261 + 8U];
        float _S264 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 8U]), _S246);
        accLo_0[1U] = _S264;
        float _S265 = fma(pj_8, attnHi_0(vw_65), _S247);
        accHi_0[1U] = _S265;
        uint vw_66 = (*(&kernelContext_0)->kvTile_0)[_S261 + 16U];
        float _S266 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 16U]), _S248);
        accLo_0[2U] = _S266;
        float _S267 = fma(pj_8, attnHi_0(vw_66), _S249);
        accHi_0[2U] = _S267;
        uint vw_67 = (*(&kernelContext_0)->kvTile_0)[_S261 + 24U];
        float _S268 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 24U]), _S250);
        accLo_0[3U] = _S268;
        float _S269 = fma(pj_8, attnHi_0(vw_67), _S251);
        accHi_0[3U] = _S269;
        uint vw_68 = (*(&kernelContext_0)->kvTile_0)[_S261 + 32U];
        float _S270 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 32U]), _S252);
        accLo_0[4U] = _S270;
        float _S271 = fma(pj_8, attnHi_0(vw_68), _S253);
        accHi_0[4U] = _S271;
        uint vw_69 = (*(&kernelContext_0)->kvTile_0)[_S261 + 40U];
        float _S272 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 40U]), _S254);
        accLo_0[5U] = _S272;
        float _S273 = fma(pj_8, attnHi_0(vw_69), _S255);
        accHi_0[5U] = _S273;
        uint vw_70 = (*(&kernelContext_0)->kvTile_0)[_S261 + 48U];
        float _S274 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 48U]), _S256);
        accLo_0[6U] = _S274;
        float _S275 = fma(pj_8, attnHi_0(vw_70), _S257);
        accHi_0[6U] = _S275;
        uint vw_71 = (*(&kernelContext_0)->kvTile_0)[_S261 + 56U];
        float _S276 = fma(pj_8, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S261 + 56U]), _S258);
        accLo_0[7U] = _S276;
        float _S277 = fma(pj_8, attnHi_0(vw_71), _S259);
        accHi_0[7U] = _S277;
        float pj_9 = (*(&kernelContext_0)->ps_0)[_S72];
        float _S278 = _S260 + (*(&kernelContext_0)->ps_0)[_S72];
        uint _S279 = 585U + kk_0;
        uint vw_72 = (*(&kernelContext_0)->kvTile_0)[_S279];
        float _S280 = fma((*(&kernelContext_0)->ps_0)[_S72], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279]), _S262);
        accLo_0[0U] = _S280;
        float _S281 = fma(pj_9, attnHi_0(vw_72), _S263);
        accHi_0[0U] = _S281;
        uint vw_73 = (*(&kernelContext_0)->kvTile_0)[_S279 + 8U];
        float _S282 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 8U]), _S264);
        accLo_0[1U] = _S282;
        float _S283 = fma(pj_9, attnHi_0(vw_73), _S265);
        accHi_0[1U] = _S283;
        uint vw_74 = (*(&kernelContext_0)->kvTile_0)[_S279 + 16U];
        float _S284 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 16U]), _S266);
        accLo_0[2U] = _S284;
        float _S285 = fma(pj_9, attnHi_0(vw_74), _S267);
        accHi_0[2U] = _S285;
        uint vw_75 = (*(&kernelContext_0)->kvTile_0)[_S279 + 24U];
        float _S286 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 24U]), _S268);
        accLo_0[3U] = _S286;
        float _S287 = fma(pj_9, attnHi_0(vw_75), _S269);
        accHi_0[3U] = _S287;
        uint vw_76 = (*(&kernelContext_0)->kvTile_0)[_S279 + 32U];
        float _S288 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 32U]), _S270);
        accLo_0[4U] = _S288;
        float _S289 = fma(pj_9, attnHi_0(vw_76), _S271);
        accHi_0[4U] = _S289;
        uint vw_77 = (*(&kernelContext_0)->kvTile_0)[_S279 + 40U];
        float _S290 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 40U]), _S272);
        accLo_0[5U] = _S290;
        float _S291 = fma(pj_9, attnHi_0(vw_77), _S273);
        accHi_0[5U] = _S291;
        uint vw_78 = (*(&kernelContext_0)->kvTile_0)[_S279 + 48U];
        float _S292 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 48U]), _S274);
        accLo_0[6U] = _S292;
        float _S293 = fma(pj_9, attnHi_0(vw_78), _S275);
        accHi_0[6U] = _S293;
        uint vw_79 = (*(&kernelContext_0)->kvTile_0)[_S279 + 56U];
        float _S294 = fma(pj_9, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S279 + 56U]), _S276);
        accLo_0[7U] = _S294;
        float _S295 = fma(pj_9, attnHi_0(vw_79), _S277);
        accHi_0[7U] = _S295;
        float pj_10 = (*(&kernelContext_0)->ps_0)[_S73];
        float _S296 = _S278 + (*(&kernelContext_0)->ps_0)[_S73];
        uint _S297 = 650U + kk_0;
        uint vw_80 = (*(&kernelContext_0)->kvTile_0)[_S297];
        float _S298 = fma((*(&kernelContext_0)->ps_0)[_S73], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297]), _S280);
        accLo_0[0U] = _S298;
        float _S299 = fma(pj_10, attnHi_0(vw_80), _S281);
        accHi_0[0U] = _S299;
        uint vw_81 = (*(&kernelContext_0)->kvTile_0)[_S297 + 8U];
        float _S300 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 8U]), _S282);
        accLo_0[1U] = _S300;
        float _S301 = fma(pj_10, attnHi_0(vw_81), _S283);
        accHi_0[1U] = _S301;
        uint vw_82 = (*(&kernelContext_0)->kvTile_0)[_S297 + 16U];
        float _S302 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 16U]), _S284);
        accLo_0[2U] = _S302;
        float _S303 = fma(pj_10, attnHi_0(vw_82), _S285);
        accHi_0[2U] = _S303;
        uint vw_83 = (*(&kernelContext_0)->kvTile_0)[_S297 + 24U];
        float _S304 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 24U]), _S286);
        accLo_0[3U] = _S304;
        float _S305 = fma(pj_10, attnHi_0(vw_83), _S287);
        accHi_0[3U] = _S305;
        uint vw_84 = (*(&kernelContext_0)->kvTile_0)[_S297 + 32U];
        float _S306 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 32U]), _S288);
        accLo_0[4U] = _S306;
        float _S307 = fma(pj_10, attnHi_0(vw_84), _S289);
        accHi_0[4U] = _S307;
        uint vw_85 = (*(&kernelContext_0)->kvTile_0)[_S297 + 40U];
        float _S308 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 40U]), _S290);
        accLo_0[5U] = _S308;
        float _S309 = fma(pj_10, attnHi_0(vw_85), _S291);
        accHi_0[5U] = _S309;
        uint vw_86 = (*(&kernelContext_0)->kvTile_0)[_S297 + 48U];
        float _S310 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 48U]), _S292);
        accLo_0[6U] = _S310;
        float _S311 = fma(pj_10, attnHi_0(vw_86), _S293);
        accHi_0[6U] = _S311;
        uint vw_87 = (*(&kernelContext_0)->kvTile_0)[_S297 + 56U];
        float _S312 = fma(pj_10, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S297 + 56U]), _S294);
        accLo_0[7U] = _S312;
        float _S313 = fma(pj_10, attnHi_0(vw_87), _S295);
        accHi_0[7U] = _S313;
        float pj_11 = (*(&kernelContext_0)->ps_0)[_S74];
        float _S314 = _S296 + (*(&kernelContext_0)->ps_0)[_S74];
        uint _S315 = 715U + kk_0;
        uint vw_88 = (*(&kernelContext_0)->kvTile_0)[_S315];
        float _S316 = fma((*(&kernelContext_0)->ps_0)[_S74], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315]), _S298);
        accLo_0[0U] = _S316;
        float _S317 = fma(pj_11, attnHi_0(vw_88), _S299);
        accHi_0[0U] = _S317;
        uint vw_89 = (*(&kernelContext_0)->kvTile_0)[_S315 + 8U];
        float _S318 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 8U]), _S300);
        accLo_0[1U] = _S318;
        float _S319 = fma(pj_11, attnHi_0(vw_89), _S301);
        accHi_0[1U] = _S319;
        uint vw_90 = (*(&kernelContext_0)->kvTile_0)[_S315 + 16U];
        float _S320 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 16U]), _S302);
        accLo_0[2U] = _S320;
        float _S321 = fma(pj_11, attnHi_0(vw_90), _S303);
        accHi_0[2U] = _S321;
        uint vw_91 = (*(&kernelContext_0)->kvTile_0)[_S315 + 24U];
        float _S322 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 24U]), _S304);
        accLo_0[3U] = _S322;
        float _S323 = fma(pj_11, attnHi_0(vw_91), _S305);
        accHi_0[3U] = _S323;
        uint vw_92 = (*(&kernelContext_0)->kvTile_0)[_S315 + 32U];
        float _S324 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 32U]), _S306);
        accLo_0[4U] = _S324;
        float _S325 = fma(pj_11, attnHi_0(vw_92), _S307);
        accHi_0[4U] = _S325;
        uint vw_93 = (*(&kernelContext_0)->kvTile_0)[_S315 + 40U];
        float _S326 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 40U]), _S308);
        accLo_0[5U] = _S326;
        float _S327 = fma(pj_11, attnHi_0(vw_93), _S309);
        accHi_0[5U] = _S327;
        uint vw_94 = (*(&kernelContext_0)->kvTile_0)[_S315 + 48U];
        float _S328 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 48U]), _S310);
        accLo_0[6U] = _S328;
        float _S329 = fma(pj_11, attnHi_0(vw_94), _S311);
        accHi_0[6U] = _S329;
        uint vw_95 = (*(&kernelContext_0)->kvTile_0)[_S315 + 56U];
        float _S330 = fma(pj_11, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S315 + 56U]), _S312);
        accLo_0[7U] = _S330;
        float _S331 = fma(pj_11, attnHi_0(vw_95), _S313);
        accHi_0[7U] = _S331;
        float pj_12 = (*(&kernelContext_0)->ps_0)[_S75];
        float _S332 = _S314 + (*(&kernelContext_0)->ps_0)[_S75];
        uint _S333 = 780U + kk_0;
        uint vw_96 = (*(&kernelContext_0)->kvTile_0)[_S333];
        float _S334 = fma((*(&kernelContext_0)->ps_0)[_S75], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333]), _S316);
        accLo_0[0U] = _S334;
        float _S335 = fma(pj_12, attnHi_0(vw_96), _S317);
        accHi_0[0U] = _S335;
        uint vw_97 = (*(&kernelContext_0)->kvTile_0)[_S333 + 8U];
        float _S336 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 8U]), _S318);
        accLo_0[1U] = _S336;
        float _S337 = fma(pj_12, attnHi_0(vw_97), _S319);
        accHi_0[1U] = _S337;
        uint vw_98 = (*(&kernelContext_0)->kvTile_0)[_S333 + 16U];
        float _S338 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 16U]), _S320);
        accLo_0[2U] = _S338;
        float _S339 = fma(pj_12, attnHi_0(vw_98), _S321);
        accHi_0[2U] = _S339;
        uint vw_99 = (*(&kernelContext_0)->kvTile_0)[_S333 + 24U];
        float _S340 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 24U]), _S322);
        accLo_0[3U] = _S340;
        float _S341 = fma(pj_12, attnHi_0(vw_99), _S323);
        accHi_0[3U] = _S341;
        uint vw_100 = (*(&kernelContext_0)->kvTile_0)[_S333 + 32U];
        float _S342 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 32U]), _S324);
        accLo_0[4U] = _S342;
        float _S343 = fma(pj_12, attnHi_0(vw_100), _S325);
        accHi_0[4U] = _S343;
        uint vw_101 = (*(&kernelContext_0)->kvTile_0)[_S333 + 40U];
        float _S344 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 40U]), _S326);
        accLo_0[5U] = _S344;
        float _S345 = fma(pj_12, attnHi_0(vw_101), _S327);
        accHi_0[5U] = _S345;
        uint vw_102 = (*(&kernelContext_0)->kvTile_0)[_S333 + 48U];
        float _S346 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 48U]), _S328);
        accLo_0[6U] = _S346;
        float _S347 = fma(pj_12, attnHi_0(vw_102), _S329);
        accHi_0[6U] = _S347;
        uint vw_103 = (*(&kernelContext_0)->kvTile_0)[_S333 + 56U];
        float _S348 = fma(pj_12, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S333 + 56U]), _S330);
        accLo_0[7U] = _S348;
        float _S349 = fma(pj_12, attnHi_0(vw_103), _S331);
        accHi_0[7U] = _S349;
        float pj_13 = (*(&kernelContext_0)->ps_0)[_S76];
        float _S350 = _S332 + (*(&kernelContext_0)->ps_0)[_S76];
        uint _S351 = 845U + kk_0;
        uint vw_104 = (*(&kernelContext_0)->kvTile_0)[_S351];
        float _S352 = fma((*(&kernelContext_0)->ps_0)[_S76], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351]), _S334);
        accLo_0[0U] = _S352;
        float _S353 = fma(pj_13, attnHi_0(vw_104), _S335);
        accHi_0[0U] = _S353;
        uint vw_105 = (*(&kernelContext_0)->kvTile_0)[_S351 + 8U];
        float _S354 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 8U]), _S336);
        accLo_0[1U] = _S354;
        float _S355 = fma(pj_13, attnHi_0(vw_105), _S337);
        accHi_0[1U] = _S355;
        uint vw_106 = (*(&kernelContext_0)->kvTile_0)[_S351 + 16U];
        float _S356 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 16U]), _S338);
        accLo_0[2U] = _S356;
        float _S357 = fma(pj_13, attnHi_0(vw_106), _S339);
        accHi_0[2U] = _S357;
        uint vw_107 = (*(&kernelContext_0)->kvTile_0)[_S351 + 24U];
        float _S358 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 24U]), _S340);
        accLo_0[3U] = _S358;
        float _S359 = fma(pj_13, attnHi_0(vw_107), _S341);
        accHi_0[3U] = _S359;
        uint vw_108 = (*(&kernelContext_0)->kvTile_0)[_S351 + 32U];
        float _S360 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 32U]), _S342);
        accLo_0[4U] = _S360;
        float _S361 = fma(pj_13, attnHi_0(vw_108), _S343);
        accHi_0[4U] = _S361;
        uint vw_109 = (*(&kernelContext_0)->kvTile_0)[_S351 + 40U];
        float _S362 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 40U]), _S344);
        accLo_0[5U] = _S362;
        float _S363 = fma(pj_13, attnHi_0(vw_109), _S345);
        accHi_0[5U] = _S363;
        uint vw_110 = (*(&kernelContext_0)->kvTile_0)[_S351 + 48U];
        float _S364 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 48U]), _S346);
        accLo_0[6U] = _S364;
        float _S365 = fma(pj_13, attnHi_0(vw_110), _S347);
        accHi_0[6U] = _S365;
        uint vw_111 = (*(&kernelContext_0)->kvTile_0)[_S351 + 56U];
        float _S366 = fma(pj_13, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S351 + 56U]), _S348);
        accLo_0[7U] = _S366;
        float _S367 = fma(pj_13, attnHi_0(vw_111), _S349);
        accHi_0[7U] = _S367;
        float pj_14 = (*(&kernelContext_0)->ps_0)[_S77];
        float _S368 = _S350 + (*(&kernelContext_0)->ps_0)[_S77];
        uint _S369 = 910U + kk_0;
        uint vw_112 = (*(&kernelContext_0)->kvTile_0)[_S369];
        float _S370 = fma((*(&kernelContext_0)->ps_0)[_S77], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369]), _S352);
        accLo_0[0U] = _S370;
        float _S371 = fma(pj_14, attnHi_0(vw_112), _S353);
        accHi_0[0U] = _S371;
        uint vw_113 = (*(&kernelContext_0)->kvTile_0)[_S369 + 8U];
        float _S372 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 8U]), _S354);
        accLo_0[1U] = _S372;
        float _S373 = fma(pj_14, attnHi_0(vw_113), _S355);
        accHi_0[1U] = _S373;
        uint vw_114 = (*(&kernelContext_0)->kvTile_0)[_S369 + 16U];
        float _S374 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 16U]), _S356);
        accLo_0[2U] = _S374;
        float _S375 = fma(pj_14, attnHi_0(vw_114), _S357);
        accHi_0[2U] = _S375;
        uint vw_115 = (*(&kernelContext_0)->kvTile_0)[_S369 + 24U];
        float _S376 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 24U]), _S358);
        accLo_0[3U] = _S376;
        float _S377 = fma(pj_14, attnHi_0(vw_115), _S359);
        accHi_0[3U] = _S377;
        uint vw_116 = (*(&kernelContext_0)->kvTile_0)[_S369 + 32U];
        float _S378 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 32U]), _S360);
        accLo_0[4U] = _S378;
        float _S379 = fma(pj_14, attnHi_0(vw_116), _S361);
        accHi_0[4U] = _S379;
        uint vw_117 = (*(&kernelContext_0)->kvTile_0)[_S369 + 40U];
        float _S380 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 40U]), _S362);
        accLo_0[5U] = _S380;
        float _S381 = fma(pj_14, attnHi_0(vw_117), _S363);
        accHi_0[5U] = _S381;
        uint vw_118 = (*(&kernelContext_0)->kvTile_0)[_S369 + 48U];
        float _S382 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 48U]), _S364);
        accLo_0[6U] = _S382;
        float _S383 = fma(pj_14, attnHi_0(vw_118), _S365);
        accHi_0[6U] = _S383;
        uint vw_119 = (*(&kernelContext_0)->kvTile_0)[_S369 + 56U];
        float _S384 = fma(pj_14, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S369 + 56U]), _S366);
        accLo_0[7U] = _S384;
        float _S385 = fma(pj_14, attnHi_0(vw_119), _S367);
        accHi_0[7U] = _S385;
        float pj_15 = (*(&kernelContext_0)->ps_0)[_S78];
        float _S386 = _S368 + (*(&kernelContext_0)->ps_0)[_S78];
        uint _S387 = 975U + kk_0;
        uint vw_120 = (*(&kernelContext_0)->kvTile_0)[_S387];
        float _S388 = fma((*(&kernelContext_0)->ps_0)[_S78], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387]), _S370);
        accLo_0[0U] = _S388;
        float _S389 = fma(pj_15, attnHi_0(vw_120), _S371);
        accHi_0[0U] = _S389;
        uint vw_121 = (*(&kernelContext_0)->kvTile_0)[_S387 + 8U];
        float _S390 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 8U]), _S372);
        accLo_0[1U] = _S390;
        float _S391 = fma(pj_15, attnHi_0(vw_121), _S373);
        accHi_0[1U] = _S391;
        uint vw_122 = (*(&kernelContext_0)->kvTile_0)[_S387 + 16U];
        float _S392 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 16U]), _S374);
        accLo_0[2U] = _S392;
        float _S393 = fma(pj_15, attnHi_0(vw_122), _S375);
        accHi_0[2U] = _S393;
        uint vw_123 = (*(&kernelContext_0)->kvTile_0)[_S387 + 24U];
        float _S394 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 24U]), _S376);
        accLo_0[3U] = _S394;
        float _S395 = fma(pj_15, attnHi_0(vw_123), _S377);
        accHi_0[3U] = _S395;
        uint vw_124 = (*(&kernelContext_0)->kvTile_0)[_S387 + 32U];
        float _S396 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 32U]), _S378);
        accLo_0[4U] = _S396;
        float _S397 = fma(pj_15, attnHi_0(vw_124), _S379);
        accHi_0[4U] = _S397;
        uint vw_125 = (*(&kernelContext_0)->kvTile_0)[_S387 + 40U];
        float _S398 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 40U]), _S380);
        accLo_0[5U] = _S398;
        float _S399 = fma(pj_15, attnHi_0(vw_125), _S381);
        accHi_0[5U] = _S399;
        uint vw_126 = (*(&kernelContext_0)->kvTile_0)[_S387 + 48U];
        float _S400 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 48U]), _S382);
        accLo_0[6U] = _S400;
        float _S401 = fma(pj_15, attnHi_0(vw_126), _S383);
        accHi_0[6U] = _S401;
        uint vw_127 = (*(&kernelContext_0)->kvTile_0)[_S387 + 56U];
        float _S402 = fma(pj_15, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S387 + 56U]), _S384);
        accLo_0[7U] = _S402;
        float _S403 = fma(pj_15, attnHi_0(vw_127), _S385);
        accHi_0[7U] = _S403;
        float pj_16 = (*(&kernelContext_0)->ps_0)[_S79];
        float _S404 = _S386 + (*(&kernelContext_0)->ps_0)[_S79];
        uint _S405 = 1040U + kk_0;
        uint vw_128 = (*(&kernelContext_0)->kvTile_0)[_S405];
        float _S406 = fma((*(&kernelContext_0)->ps_0)[_S79], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405]), _S388);
        accLo_0[0U] = _S406;
        float _S407 = fma(pj_16, attnHi_0(vw_128), _S389);
        accHi_0[0U] = _S407;
        uint vw_129 = (*(&kernelContext_0)->kvTile_0)[_S405 + 8U];
        float _S408 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 8U]), _S390);
        accLo_0[1U] = _S408;
        float _S409 = fma(pj_16, attnHi_0(vw_129), _S391);
        accHi_0[1U] = _S409;
        uint vw_130 = (*(&kernelContext_0)->kvTile_0)[_S405 + 16U];
        float _S410 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 16U]), _S392);
        accLo_0[2U] = _S410;
        float _S411 = fma(pj_16, attnHi_0(vw_130), _S393);
        accHi_0[2U] = _S411;
        uint vw_131 = (*(&kernelContext_0)->kvTile_0)[_S405 + 24U];
        float _S412 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 24U]), _S394);
        accLo_0[3U] = _S412;
        float _S413 = fma(pj_16, attnHi_0(vw_131), _S395);
        accHi_0[3U] = _S413;
        uint vw_132 = (*(&kernelContext_0)->kvTile_0)[_S405 + 32U];
        float _S414 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 32U]), _S396);
        accLo_0[4U] = _S414;
        float _S415 = fma(pj_16, attnHi_0(vw_132), _S397);
        accHi_0[4U] = _S415;
        uint vw_133 = (*(&kernelContext_0)->kvTile_0)[_S405 + 40U];
        float _S416 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 40U]), _S398);
        accLo_0[5U] = _S416;
        float _S417 = fma(pj_16, attnHi_0(vw_133), _S399);
        accHi_0[5U] = _S417;
        uint vw_134 = (*(&kernelContext_0)->kvTile_0)[_S405 + 48U];
        float _S418 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 48U]), _S400);
        accLo_0[6U] = _S418;
        float _S419 = fma(pj_16, attnHi_0(vw_134), _S401);
        accHi_0[6U] = _S419;
        uint vw_135 = (*(&kernelContext_0)->kvTile_0)[_S405 + 56U];
        float _S420 = fma(pj_16, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S405 + 56U]), _S402);
        accLo_0[7U] = _S420;
        float _S421 = fma(pj_16, attnHi_0(vw_135), _S403);
        accHi_0[7U] = _S421;
        float pj_17 = (*(&kernelContext_0)->ps_0)[_S80];
        float _S422 = _S404 + (*(&kernelContext_0)->ps_0)[_S80];
        uint _S423 = 1105U + kk_0;
        uint vw_136 = (*(&kernelContext_0)->kvTile_0)[_S423];
        float _S424 = fma((*(&kernelContext_0)->ps_0)[_S80], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423]), _S406);
        accLo_0[0U] = _S424;
        float _S425 = fma(pj_17, attnHi_0(vw_136), _S407);
        accHi_0[0U] = _S425;
        uint vw_137 = (*(&kernelContext_0)->kvTile_0)[_S423 + 8U];
        float _S426 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 8U]), _S408);
        accLo_0[1U] = _S426;
        float _S427 = fma(pj_17, attnHi_0(vw_137), _S409);
        accHi_0[1U] = _S427;
        uint vw_138 = (*(&kernelContext_0)->kvTile_0)[_S423 + 16U];
        float _S428 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 16U]), _S410);
        accLo_0[2U] = _S428;
        float _S429 = fma(pj_17, attnHi_0(vw_138), _S411);
        accHi_0[2U] = _S429;
        uint vw_139 = (*(&kernelContext_0)->kvTile_0)[_S423 + 24U];
        float _S430 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 24U]), _S412);
        accLo_0[3U] = _S430;
        float _S431 = fma(pj_17, attnHi_0(vw_139), _S413);
        accHi_0[3U] = _S431;
        uint vw_140 = (*(&kernelContext_0)->kvTile_0)[_S423 + 32U];
        float _S432 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 32U]), _S414);
        accLo_0[4U] = _S432;
        float _S433 = fma(pj_17, attnHi_0(vw_140), _S415);
        accHi_0[4U] = _S433;
        uint vw_141 = (*(&kernelContext_0)->kvTile_0)[_S423 + 40U];
        float _S434 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 40U]), _S416);
        accLo_0[5U] = _S434;
        float _S435 = fma(pj_17, attnHi_0(vw_141), _S417);
        accHi_0[5U] = _S435;
        uint vw_142 = (*(&kernelContext_0)->kvTile_0)[_S423 + 48U];
        float _S436 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 48U]), _S418);
        accLo_0[6U] = _S436;
        float _S437 = fma(pj_17, attnHi_0(vw_142), _S419);
        accHi_0[6U] = _S437;
        uint vw_143 = (*(&kernelContext_0)->kvTile_0)[_S423 + 56U];
        float _S438 = fma(pj_17, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S423 + 56U]), _S420);
        accLo_0[7U] = _S438;
        float _S439 = fma(pj_17, attnHi_0(vw_143), _S421);
        accHi_0[7U] = _S439;
        float pj_18 = (*(&kernelContext_0)->ps_0)[_S81];
        float _S440 = _S422 + (*(&kernelContext_0)->ps_0)[_S81];
        uint _S441 = 1170U + kk_0;
        uint vw_144 = (*(&kernelContext_0)->kvTile_0)[_S441];
        float _S442 = fma((*(&kernelContext_0)->ps_0)[_S81], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441]), _S424);
        accLo_0[0U] = _S442;
        float _S443 = fma(pj_18, attnHi_0(vw_144), _S425);
        accHi_0[0U] = _S443;
        uint vw_145 = (*(&kernelContext_0)->kvTile_0)[_S441 + 8U];
        float _S444 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 8U]), _S426);
        accLo_0[1U] = _S444;
        float _S445 = fma(pj_18, attnHi_0(vw_145), _S427);
        accHi_0[1U] = _S445;
        uint vw_146 = (*(&kernelContext_0)->kvTile_0)[_S441 + 16U];
        float _S446 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 16U]), _S428);
        accLo_0[2U] = _S446;
        float _S447 = fma(pj_18, attnHi_0(vw_146), _S429);
        accHi_0[2U] = _S447;
        uint vw_147 = (*(&kernelContext_0)->kvTile_0)[_S441 + 24U];
        float _S448 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 24U]), _S430);
        accLo_0[3U] = _S448;
        float _S449 = fma(pj_18, attnHi_0(vw_147), _S431);
        accHi_0[3U] = _S449;
        uint vw_148 = (*(&kernelContext_0)->kvTile_0)[_S441 + 32U];
        float _S450 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 32U]), _S432);
        accLo_0[4U] = _S450;
        float _S451 = fma(pj_18, attnHi_0(vw_148), _S433);
        accHi_0[4U] = _S451;
        uint vw_149 = (*(&kernelContext_0)->kvTile_0)[_S441 + 40U];
        float _S452 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 40U]), _S434);
        accLo_0[5U] = _S452;
        float _S453 = fma(pj_18, attnHi_0(vw_149), _S435);
        accHi_0[5U] = _S453;
        uint vw_150 = (*(&kernelContext_0)->kvTile_0)[_S441 + 48U];
        float _S454 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 48U]), _S436);
        accLo_0[6U] = _S454;
        float _S455 = fma(pj_18, attnHi_0(vw_150), _S437);
        accHi_0[6U] = _S455;
        uint vw_151 = (*(&kernelContext_0)->kvTile_0)[_S441 + 56U];
        float _S456 = fma(pj_18, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S441 + 56U]), _S438);
        accLo_0[7U] = _S456;
        float _S457 = fma(pj_18, attnHi_0(vw_151), _S439);
        accHi_0[7U] = _S457;
        float pj_19 = (*(&kernelContext_0)->ps_0)[_S82];
        float _S458 = _S440 + (*(&kernelContext_0)->ps_0)[_S82];
        uint _S459 = 1235U + kk_0;
        uint vw_152 = (*(&kernelContext_0)->kvTile_0)[_S459];
        float _S460 = fma((*(&kernelContext_0)->ps_0)[_S82], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459]), _S442);
        accLo_0[0U] = _S460;
        float _S461 = fma(pj_19, attnHi_0(vw_152), _S443);
        accHi_0[0U] = _S461;
        uint vw_153 = (*(&kernelContext_0)->kvTile_0)[_S459 + 8U];
        float _S462 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 8U]), _S444);
        accLo_0[1U] = _S462;
        float _S463 = fma(pj_19, attnHi_0(vw_153), _S445);
        accHi_0[1U] = _S463;
        uint vw_154 = (*(&kernelContext_0)->kvTile_0)[_S459 + 16U];
        float _S464 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 16U]), _S446);
        accLo_0[2U] = _S464;
        float _S465 = fma(pj_19, attnHi_0(vw_154), _S447);
        accHi_0[2U] = _S465;
        uint vw_155 = (*(&kernelContext_0)->kvTile_0)[_S459 + 24U];
        float _S466 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 24U]), _S448);
        accLo_0[3U] = _S466;
        float _S467 = fma(pj_19, attnHi_0(vw_155), _S449);
        accHi_0[3U] = _S467;
        uint vw_156 = (*(&kernelContext_0)->kvTile_0)[_S459 + 32U];
        float _S468 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 32U]), _S450);
        accLo_0[4U] = _S468;
        float _S469 = fma(pj_19, attnHi_0(vw_156), _S451);
        accHi_0[4U] = _S469;
        uint vw_157 = (*(&kernelContext_0)->kvTile_0)[_S459 + 40U];
        float _S470 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 40U]), _S452);
        accLo_0[5U] = _S470;
        float _S471 = fma(pj_19, attnHi_0(vw_157), _S453);
        accHi_0[5U] = _S471;
        uint vw_158 = (*(&kernelContext_0)->kvTile_0)[_S459 + 48U];
        float _S472 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 48U]), _S454);
        accLo_0[6U] = _S472;
        float _S473 = fma(pj_19, attnHi_0(vw_158), _S455);
        accHi_0[6U] = _S473;
        uint vw_159 = (*(&kernelContext_0)->kvTile_0)[_S459 + 56U];
        float _S474 = fma(pj_19, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S459 + 56U]), _S456);
        accLo_0[7U] = _S474;
        float _S475 = fma(pj_19, attnHi_0(vw_159), _S457);
        accHi_0[7U] = _S475;
        float pj_20 = (*(&kernelContext_0)->ps_0)[_S83];
        float _S476 = _S458 + (*(&kernelContext_0)->ps_0)[_S83];
        uint _S477 = 1300U + kk_0;
        uint vw_160 = (*(&kernelContext_0)->kvTile_0)[_S477];
        float _S478 = fma((*(&kernelContext_0)->ps_0)[_S83], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477]), _S460);
        accLo_0[0U] = _S478;
        float _S479 = fma(pj_20, attnHi_0(vw_160), _S461);
        accHi_0[0U] = _S479;
        uint vw_161 = (*(&kernelContext_0)->kvTile_0)[_S477 + 8U];
        float _S480 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 8U]), _S462);
        accLo_0[1U] = _S480;
        float _S481 = fma(pj_20, attnHi_0(vw_161), _S463);
        accHi_0[1U] = _S481;
        uint vw_162 = (*(&kernelContext_0)->kvTile_0)[_S477 + 16U];
        float _S482 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 16U]), _S464);
        accLo_0[2U] = _S482;
        float _S483 = fma(pj_20, attnHi_0(vw_162), _S465);
        accHi_0[2U] = _S483;
        uint vw_163 = (*(&kernelContext_0)->kvTile_0)[_S477 + 24U];
        float _S484 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 24U]), _S466);
        accLo_0[3U] = _S484;
        float _S485 = fma(pj_20, attnHi_0(vw_163), _S467);
        accHi_0[3U] = _S485;
        uint vw_164 = (*(&kernelContext_0)->kvTile_0)[_S477 + 32U];
        float _S486 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 32U]), _S468);
        accLo_0[4U] = _S486;
        float _S487 = fma(pj_20, attnHi_0(vw_164), _S469);
        accHi_0[4U] = _S487;
        uint vw_165 = (*(&kernelContext_0)->kvTile_0)[_S477 + 40U];
        float _S488 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 40U]), _S470);
        accLo_0[5U] = _S488;
        float _S489 = fma(pj_20, attnHi_0(vw_165), _S471);
        accHi_0[5U] = _S489;
        uint vw_166 = (*(&kernelContext_0)->kvTile_0)[_S477 + 48U];
        float _S490 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 48U]), _S472);
        accLo_0[6U] = _S490;
        float _S491 = fma(pj_20, attnHi_0(vw_166), _S473);
        accHi_0[6U] = _S491;
        uint vw_167 = (*(&kernelContext_0)->kvTile_0)[_S477 + 56U];
        float _S492 = fma(pj_20, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S477 + 56U]), _S474);
        accLo_0[7U] = _S492;
        float _S493 = fma(pj_20, attnHi_0(vw_167), _S475);
        accHi_0[7U] = _S493;
        float pj_21 = (*(&kernelContext_0)->ps_0)[_S84];
        float _S494 = _S476 + (*(&kernelContext_0)->ps_0)[_S84];
        uint _S495 = 1365U + kk_0;
        uint vw_168 = (*(&kernelContext_0)->kvTile_0)[_S495];
        float _S496 = fma((*(&kernelContext_0)->ps_0)[_S84], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495]), _S478);
        accLo_0[0U] = _S496;
        float _S497 = fma(pj_21, attnHi_0(vw_168), _S479);
        accHi_0[0U] = _S497;
        uint vw_169 = (*(&kernelContext_0)->kvTile_0)[_S495 + 8U];
        float _S498 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 8U]), _S480);
        accLo_0[1U] = _S498;
        float _S499 = fma(pj_21, attnHi_0(vw_169), _S481);
        accHi_0[1U] = _S499;
        uint vw_170 = (*(&kernelContext_0)->kvTile_0)[_S495 + 16U];
        float _S500 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 16U]), _S482);
        accLo_0[2U] = _S500;
        float _S501 = fma(pj_21, attnHi_0(vw_170), _S483);
        accHi_0[2U] = _S501;
        uint vw_171 = (*(&kernelContext_0)->kvTile_0)[_S495 + 24U];
        float _S502 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 24U]), _S484);
        accLo_0[3U] = _S502;
        float _S503 = fma(pj_21, attnHi_0(vw_171), _S485);
        accHi_0[3U] = _S503;
        uint vw_172 = (*(&kernelContext_0)->kvTile_0)[_S495 + 32U];
        float _S504 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 32U]), _S486);
        accLo_0[4U] = _S504;
        float _S505 = fma(pj_21, attnHi_0(vw_172), _S487);
        accHi_0[4U] = _S505;
        uint vw_173 = (*(&kernelContext_0)->kvTile_0)[_S495 + 40U];
        float _S506 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 40U]), _S488);
        accLo_0[5U] = _S506;
        float _S507 = fma(pj_21, attnHi_0(vw_173), _S489);
        accHi_0[5U] = _S507;
        uint vw_174 = (*(&kernelContext_0)->kvTile_0)[_S495 + 48U];
        float _S508 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 48U]), _S490);
        accLo_0[6U] = _S508;
        float _S509 = fma(pj_21, attnHi_0(vw_174), _S491);
        accHi_0[6U] = _S509;
        uint vw_175 = (*(&kernelContext_0)->kvTile_0)[_S495 + 56U];
        float _S510 = fma(pj_21, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S495 + 56U]), _S492);
        accLo_0[7U] = _S510;
        float _S511 = fma(pj_21, attnHi_0(vw_175), _S493);
        accHi_0[7U] = _S511;
        float pj_22 = (*(&kernelContext_0)->ps_0)[_S85];
        float _S512 = _S494 + (*(&kernelContext_0)->ps_0)[_S85];
        uint _S513 = 1430U + kk_0;
        uint vw_176 = (*(&kernelContext_0)->kvTile_0)[_S513];
        float _S514 = fma((*(&kernelContext_0)->ps_0)[_S85], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513]), _S496);
        accLo_0[0U] = _S514;
        float _S515 = fma(pj_22, attnHi_0(vw_176), _S497);
        accHi_0[0U] = _S515;
        uint vw_177 = (*(&kernelContext_0)->kvTile_0)[_S513 + 8U];
        float _S516 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 8U]), _S498);
        accLo_0[1U] = _S516;
        float _S517 = fma(pj_22, attnHi_0(vw_177), _S499);
        accHi_0[1U] = _S517;
        uint vw_178 = (*(&kernelContext_0)->kvTile_0)[_S513 + 16U];
        float _S518 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 16U]), _S500);
        accLo_0[2U] = _S518;
        float _S519 = fma(pj_22, attnHi_0(vw_178), _S501);
        accHi_0[2U] = _S519;
        uint vw_179 = (*(&kernelContext_0)->kvTile_0)[_S513 + 24U];
        float _S520 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 24U]), _S502);
        accLo_0[3U] = _S520;
        float _S521 = fma(pj_22, attnHi_0(vw_179), _S503);
        accHi_0[3U] = _S521;
        uint vw_180 = (*(&kernelContext_0)->kvTile_0)[_S513 + 32U];
        float _S522 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 32U]), _S504);
        accLo_0[4U] = _S522;
        float _S523 = fma(pj_22, attnHi_0(vw_180), _S505);
        accHi_0[4U] = _S523;
        uint vw_181 = (*(&kernelContext_0)->kvTile_0)[_S513 + 40U];
        float _S524 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 40U]), _S506);
        accLo_0[5U] = _S524;
        float _S525 = fma(pj_22, attnHi_0(vw_181), _S507);
        accHi_0[5U] = _S525;
        uint vw_182 = (*(&kernelContext_0)->kvTile_0)[_S513 + 48U];
        float _S526 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 48U]), _S508);
        accLo_0[6U] = _S526;
        float _S527 = fma(pj_22, attnHi_0(vw_182), _S509);
        accHi_0[6U] = _S527;
        uint vw_183 = (*(&kernelContext_0)->kvTile_0)[_S513 + 56U];
        float _S528 = fma(pj_22, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S513 + 56U]), _S510);
        accLo_0[7U] = _S528;
        float _S529 = fma(pj_22, attnHi_0(vw_183), _S511);
        accHi_0[7U] = _S529;
        float pj_23 = (*(&kernelContext_0)->ps_0)[_S86];
        float _S530 = _S512 + (*(&kernelContext_0)->ps_0)[_S86];
        uint _S531 = 1495U + kk_0;
        uint vw_184 = (*(&kernelContext_0)->kvTile_0)[_S531];
        float _S532 = fma((*(&kernelContext_0)->ps_0)[_S86], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531]), _S514);
        accLo_0[0U] = _S532;
        float _S533 = fma(pj_23, attnHi_0(vw_184), _S515);
        accHi_0[0U] = _S533;
        uint vw_185 = (*(&kernelContext_0)->kvTile_0)[_S531 + 8U];
        float _S534 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 8U]), _S516);
        accLo_0[1U] = _S534;
        float _S535 = fma(pj_23, attnHi_0(vw_185), _S517);
        accHi_0[1U] = _S535;
        uint vw_186 = (*(&kernelContext_0)->kvTile_0)[_S531 + 16U];
        float _S536 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 16U]), _S518);
        accLo_0[2U] = _S536;
        float _S537 = fma(pj_23, attnHi_0(vw_186), _S519);
        accHi_0[2U] = _S537;
        uint vw_187 = (*(&kernelContext_0)->kvTile_0)[_S531 + 24U];
        float _S538 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 24U]), _S520);
        accLo_0[3U] = _S538;
        float _S539 = fma(pj_23, attnHi_0(vw_187), _S521);
        accHi_0[3U] = _S539;
        uint vw_188 = (*(&kernelContext_0)->kvTile_0)[_S531 + 32U];
        float _S540 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 32U]), _S522);
        accLo_0[4U] = _S540;
        float _S541 = fma(pj_23, attnHi_0(vw_188), _S523);
        accHi_0[4U] = _S541;
        uint vw_189 = (*(&kernelContext_0)->kvTile_0)[_S531 + 40U];
        float _S542 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 40U]), _S524);
        accLo_0[5U] = _S542;
        float _S543 = fma(pj_23, attnHi_0(vw_189), _S525);
        accHi_0[5U] = _S543;
        uint vw_190 = (*(&kernelContext_0)->kvTile_0)[_S531 + 48U];
        float _S544 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 48U]), _S526);
        accLo_0[6U] = _S544;
        float _S545 = fma(pj_23, attnHi_0(vw_190), _S527);
        accHi_0[6U] = _S545;
        uint vw_191 = (*(&kernelContext_0)->kvTile_0)[_S531 + 56U];
        float _S546 = fma(pj_23, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S531 + 56U]), _S528);
        accLo_0[7U] = _S546;
        float _S547 = fma(pj_23, attnHi_0(vw_191), _S529);
        accHi_0[7U] = _S547;
        float pj_24 = (*(&kernelContext_0)->ps_0)[_S87];
        float _S548 = _S530 + (*(&kernelContext_0)->ps_0)[_S87];
        uint _S549 = 1560U + kk_0;
        uint vw_192 = (*(&kernelContext_0)->kvTile_0)[_S549];
        float _S550 = fma((*(&kernelContext_0)->ps_0)[_S87], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549]), _S532);
        accLo_0[0U] = _S550;
        float _S551 = fma(pj_24, attnHi_0(vw_192), _S533);
        accHi_0[0U] = _S551;
        uint vw_193 = (*(&kernelContext_0)->kvTile_0)[_S549 + 8U];
        float _S552 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 8U]), _S534);
        accLo_0[1U] = _S552;
        float _S553 = fma(pj_24, attnHi_0(vw_193), _S535);
        accHi_0[1U] = _S553;
        uint vw_194 = (*(&kernelContext_0)->kvTile_0)[_S549 + 16U];
        float _S554 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 16U]), _S536);
        accLo_0[2U] = _S554;
        float _S555 = fma(pj_24, attnHi_0(vw_194), _S537);
        accHi_0[2U] = _S555;
        uint vw_195 = (*(&kernelContext_0)->kvTile_0)[_S549 + 24U];
        float _S556 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 24U]), _S538);
        accLo_0[3U] = _S556;
        float _S557 = fma(pj_24, attnHi_0(vw_195), _S539);
        accHi_0[3U] = _S557;
        uint vw_196 = (*(&kernelContext_0)->kvTile_0)[_S549 + 32U];
        float _S558 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 32U]), _S540);
        accLo_0[4U] = _S558;
        float _S559 = fma(pj_24, attnHi_0(vw_196), _S541);
        accHi_0[4U] = _S559;
        uint vw_197 = (*(&kernelContext_0)->kvTile_0)[_S549 + 40U];
        float _S560 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 40U]), _S542);
        accLo_0[5U] = _S560;
        float _S561 = fma(pj_24, attnHi_0(vw_197), _S543);
        accHi_0[5U] = _S561;
        uint vw_198 = (*(&kernelContext_0)->kvTile_0)[_S549 + 48U];
        float _S562 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 48U]), _S544);
        accLo_0[6U] = _S562;
        float _S563 = fma(pj_24, attnHi_0(vw_198), _S545);
        accHi_0[6U] = _S563;
        uint vw_199 = (*(&kernelContext_0)->kvTile_0)[_S549 + 56U];
        float _S564 = fma(pj_24, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S549 + 56U]), _S546);
        accLo_0[7U] = _S564;
        float _S565 = fma(pj_24, attnHi_0(vw_199), _S547);
        accHi_0[7U] = _S565;
        float pj_25 = (*(&kernelContext_0)->ps_0)[_S88];
        float _S566 = _S548 + (*(&kernelContext_0)->ps_0)[_S88];
        uint _S567 = 1625U + kk_0;
        uint vw_200 = (*(&kernelContext_0)->kvTile_0)[_S567];
        float _S568 = fma((*(&kernelContext_0)->ps_0)[_S88], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567]), _S550);
        accLo_0[0U] = _S568;
        float _S569 = fma(pj_25, attnHi_0(vw_200), _S551);
        accHi_0[0U] = _S569;
        uint vw_201 = (*(&kernelContext_0)->kvTile_0)[_S567 + 8U];
        float _S570 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 8U]), _S552);
        accLo_0[1U] = _S570;
        float _S571 = fma(pj_25, attnHi_0(vw_201), _S553);
        accHi_0[1U] = _S571;
        uint vw_202 = (*(&kernelContext_0)->kvTile_0)[_S567 + 16U];
        float _S572 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 16U]), _S554);
        accLo_0[2U] = _S572;
        float _S573 = fma(pj_25, attnHi_0(vw_202), _S555);
        accHi_0[2U] = _S573;
        uint vw_203 = (*(&kernelContext_0)->kvTile_0)[_S567 + 24U];
        float _S574 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 24U]), _S556);
        accLo_0[3U] = _S574;
        float _S575 = fma(pj_25, attnHi_0(vw_203), _S557);
        accHi_0[3U] = _S575;
        uint vw_204 = (*(&kernelContext_0)->kvTile_0)[_S567 + 32U];
        float _S576 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 32U]), _S558);
        accLo_0[4U] = _S576;
        float _S577 = fma(pj_25, attnHi_0(vw_204), _S559);
        accHi_0[4U] = _S577;
        uint vw_205 = (*(&kernelContext_0)->kvTile_0)[_S567 + 40U];
        float _S578 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 40U]), _S560);
        accLo_0[5U] = _S578;
        float _S579 = fma(pj_25, attnHi_0(vw_205), _S561);
        accHi_0[5U] = _S579;
        uint vw_206 = (*(&kernelContext_0)->kvTile_0)[_S567 + 48U];
        float _S580 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 48U]), _S562);
        accLo_0[6U] = _S580;
        float _S581 = fma(pj_25, attnHi_0(vw_206), _S563);
        accHi_0[6U] = _S581;
        uint vw_207 = (*(&kernelContext_0)->kvTile_0)[_S567 + 56U];
        float _S582 = fma(pj_25, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S567 + 56U]), _S564);
        accLo_0[7U] = _S582;
        float _S583 = fma(pj_25, attnHi_0(vw_207), _S565);
        accHi_0[7U] = _S583;
        float pj_26 = (*(&kernelContext_0)->ps_0)[_S89];
        float _S584 = _S566 + (*(&kernelContext_0)->ps_0)[_S89];
        uint _S585 = 1690U + kk_0;
        uint vw_208 = (*(&kernelContext_0)->kvTile_0)[_S585];
        float _S586 = fma((*(&kernelContext_0)->ps_0)[_S89], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585]), _S568);
        accLo_0[0U] = _S586;
        float _S587 = fma(pj_26, attnHi_0(vw_208), _S569);
        accHi_0[0U] = _S587;
        uint vw_209 = (*(&kernelContext_0)->kvTile_0)[_S585 + 8U];
        float _S588 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 8U]), _S570);
        accLo_0[1U] = _S588;
        float _S589 = fma(pj_26, attnHi_0(vw_209), _S571);
        accHi_0[1U] = _S589;
        uint vw_210 = (*(&kernelContext_0)->kvTile_0)[_S585 + 16U];
        float _S590 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 16U]), _S572);
        accLo_0[2U] = _S590;
        float _S591 = fma(pj_26, attnHi_0(vw_210), _S573);
        accHi_0[2U] = _S591;
        uint vw_211 = (*(&kernelContext_0)->kvTile_0)[_S585 + 24U];
        float _S592 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 24U]), _S574);
        accLo_0[3U] = _S592;
        float _S593 = fma(pj_26, attnHi_0(vw_211), _S575);
        accHi_0[3U] = _S593;
        uint vw_212 = (*(&kernelContext_0)->kvTile_0)[_S585 + 32U];
        float _S594 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 32U]), _S576);
        accLo_0[4U] = _S594;
        float _S595 = fma(pj_26, attnHi_0(vw_212), _S577);
        accHi_0[4U] = _S595;
        uint vw_213 = (*(&kernelContext_0)->kvTile_0)[_S585 + 40U];
        float _S596 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 40U]), _S578);
        accLo_0[5U] = _S596;
        float _S597 = fma(pj_26, attnHi_0(vw_213), _S579);
        accHi_0[5U] = _S597;
        uint vw_214 = (*(&kernelContext_0)->kvTile_0)[_S585 + 48U];
        float _S598 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 48U]), _S580);
        accLo_0[6U] = _S598;
        float _S599 = fma(pj_26, attnHi_0(vw_214), _S581);
        accHi_0[6U] = _S599;
        uint vw_215 = (*(&kernelContext_0)->kvTile_0)[_S585 + 56U];
        float _S600 = fma(pj_26, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S585 + 56U]), _S582);
        accLo_0[7U] = _S600;
        float _S601 = fma(pj_26, attnHi_0(vw_215), _S583);
        accHi_0[7U] = _S601;
        float pj_27 = (*(&kernelContext_0)->ps_0)[_S90];
        float _S602 = _S584 + (*(&kernelContext_0)->ps_0)[_S90];
        uint _S603 = 1755U + kk_0;
        uint vw_216 = (*(&kernelContext_0)->kvTile_0)[_S603];
        float _S604 = fma((*(&kernelContext_0)->ps_0)[_S90], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603]), _S586);
        accLo_0[0U] = _S604;
        float _S605 = fma(pj_27, attnHi_0(vw_216), _S587);
        accHi_0[0U] = _S605;
        uint vw_217 = (*(&kernelContext_0)->kvTile_0)[_S603 + 8U];
        float _S606 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 8U]), _S588);
        accLo_0[1U] = _S606;
        float _S607 = fma(pj_27, attnHi_0(vw_217), _S589);
        accHi_0[1U] = _S607;
        uint vw_218 = (*(&kernelContext_0)->kvTile_0)[_S603 + 16U];
        float _S608 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 16U]), _S590);
        accLo_0[2U] = _S608;
        float _S609 = fma(pj_27, attnHi_0(vw_218), _S591);
        accHi_0[2U] = _S609;
        uint vw_219 = (*(&kernelContext_0)->kvTile_0)[_S603 + 24U];
        float _S610 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 24U]), _S592);
        accLo_0[3U] = _S610;
        float _S611 = fma(pj_27, attnHi_0(vw_219), _S593);
        accHi_0[3U] = _S611;
        uint vw_220 = (*(&kernelContext_0)->kvTile_0)[_S603 + 32U];
        float _S612 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 32U]), _S594);
        accLo_0[4U] = _S612;
        float _S613 = fma(pj_27, attnHi_0(vw_220), _S595);
        accHi_0[4U] = _S613;
        uint vw_221 = (*(&kernelContext_0)->kvTile_0)[_S603 + 40U];
        float _S614 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 40U]), _S596);
        accLo_0[5U] = _S614;
        float _S615 = fma(pj_27, attnHi_0(vw_221), _S597);
        accHi_0[5U] = _S615;
        uint vw_222 = (*(&kernelContext_0)->kvTile_0)[_S603 + 48U];
        float _S616 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 48U]), _S598);
        accLo_0[6U] = _S616;
        float _S617 = fma(pj_27, attnHi_0(vw_222), _S599);
        accHi_0[6U] = _S617;
        uint vw_223 = (*(&kernelContext_0)->kvTile_0)[_S603 + 56U];
        float _S618 = fma(pj_27, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S603 + 56U]), _S600);
        accLo_0[7U] = _S618;
        float _S619 = fma(pj_27, attnHi_0(vw_223), _S601);
        accHi_0[7U] = _S619;
        float pj_28 = (*(&kernelContext_0)->ps_0)[_S91];
        float _S620 = _S602 + (*(&kernelContext_0)->ps_0)[_S91];
        uint _S621 = 1820U + kk_0;
        uint vw_224 = (*(&kernelContext_0)->kvTile_0)[_S621];
        float _S622 = fma((*(&kernelContext_0)->ps_0)[_S91], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621]), _S604);
        accLo_0[0U] = _S622;
        float _S623 = fma(pj_28, attnHi_0(vw_224), _S605);
        accHi_0[0U] = _S623;
        uint vw_225 = (*(&kernelContext_0)->kvTile_0)[_S621 + 8U];
        float _S624 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 8U]), _S606);
        accLo_0[1U] = _S624;
        float _S625 = fma(pj_28, attnHi_0(vw_225), _S607);
        accHi_0[1U] = _S625;
        uint vw_226 = (*(&kernelContext_0)->kvTile_0)[_S621 + 16U];
        float _S626 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 16U]), _S608);
        accLo_0[2U] = _S626;
        float _S627 = fma(pj_28, attnHi_0(vw_226), _S609);
        accHi_0[2U] = _S627;
        uint vw_227 = (*(&kernelContext_0)->kvTile_0)[_S621 + 24U];
        float _S628 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 24U]), _S610);
        accLo_0[3U] = _S628;
        float _S629 = fma(pj_28, attnHi_0(vw_227), _S611);
        accHi_0[3U] = _S629;
        uint vw_228 = (*(&kernelContext_0)->kvTile_0)[_S621 + 32U];
        float _S630 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 32U]), _S612);
        accLo_0[4U] = _S630;
        float _S631 = fma(pj_28, attnHi_0(vw_228), _S613);
        accHi_0[4U] = _S631;
        uint vw_229 = (*(&kernelContext_0)->kvTile_0)[_S621 + 40U];
        float _S632 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 40U]), _S614);
        accLo_0[5U] = _S632;
        float _S633 = fma(pj_28, attnHi_0(vw_229), _S615);
        accHi_0[5U] = _S633;
        uint vw_230 = (*(&kernelContext_0)->kvTile_0)[_S621 + 48U];
        float _S634 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 48U]), _S616);
        accLo_0[6U] = _S634;
        float _S635 = fma(pj_28, attnHi_0(vw_230), _S617);
        accHi_0[6U] = _S635;
        uint vw_231 = (*(&kernelContext_0)->kvTile_0)[_S621 + 56U];
        float _S636 = fma(pj_28, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S621 + 56U]), _S618);
        accLo_0[7U] = _S636;
        float _S637 = fma(pj_28, attnHi_0(vw_231), _S619);
        accHi_0[7U] = _S637;
        float pj_29 = (*(&kernelContext_0)->ps_0)[_S92];
        float _S638 = _S620 + (*(&kernelContext_0)->ps_0)[_S92];
        uint _S639 = 1885U + kk_0;
        uint vw_232 = (*(&kernelContext_0)->kvTile_0)[_S639];
        float _S640 = fma((*(&kernelContext_0)->ps_0)[_S92], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639]), _S622);
        accLo_0[0U] = _S640;
        float _S641 = fma(pj_29, attnHi_0(vw_232), _S623);
        accHi_0[0U] = _S641;
        uint vw_233 = (*(&kernelContext_0)->kvTile_0)[_S639 + 8U];
        float _S642 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 8U]), _S624);
        accLo_0[1U] = _S642;
        float _S643 = fma(pj_29, attnHi_0(vw_233), _S625);
        accHi_0[1U] = _S643;
        uint vw_234 = (*(&kernelContext_0)->kvTile_0)[_S639 + 16U];
        float _S644 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 16U]), _S626);
        accLo_0[2U] = _S644;
        float _S645 = fma(pj_29, attnHi_0(vw_234), _S627);
        accHi_0[2U] = _S645;
        uint vw_235 = (*(&kernelContext_0)->kvTile_0)[_S639 + 24U];
        float _S646 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 24U]), _S628);
        accLo_0[3U] = _S646;
        float _S647 = fma(pj_29, attnHi_0(vw_235), _S629);
        accHi_0[3U] = _S647;
        uint vw_236 = (*(&kernelContext_0)->kvTile_0)[_S639 + 32U];
        float _S648 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 32U]), _S630);
        accLo_0[4U] = _S648;
        float _S649 = fma(pj_29, attnHi_0(vw_236), _S631);
        accHi_0[4U] = _S649;
        uint vw_237 = (*(&kernelContext_0)->kvTile_0)[_S639 + 40U];
        float _S650 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 40U]), _S632);
        accLo_0[5U] = _S650;
        float _S651 = fma(pj_29, attnHi_0(vw_237), _S633);
        accHi_0[5U] = _S651;
        uint vw_238 = (*(&kernelContext_0)->kvTile_0)[_S639 + 48U];
        float _S652 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 48U]), _S634);
        accLo_0[6U] = _S652;
        float _S653 = fma(pj_29, attnHi_0(vw_238), _S635);
        accHi_0[6U] = _S653;
        uint vw_239 = (*(&kernelContext_0)->kvTile_0)[_S639 + 56U];
        float _S654 = fma(pj_29, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S639 + 56U]), _S636);
        accLo_0[7U] = _S654;
        float _S655 = fma(pj_29, attnHi_0(vw_239), _S637);
        accHi_0[7U] = _S655;
        float pj_30 = (*(&kernelContext_0)->ps_0)[_S93];
        float _S656 = _S638 + (*(&kernelContext_0)->ps_0)[_S93];
        uint _S657 = 1950U + kk_0;
        uint vw_240 = (*(&kernelContext_0)->kvTile_0)[_S657];
        float _S658 = fma((*(&kernelContext_0)->ps_0)[_S93], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657]), _S640);
        accLo_0[0U] = _S658;
        float _S659 = fma(pj_30, attnHi_0(vw_240), _S641);
        accHi_0[0U] = _S659;
        uint vw_241 = (*(&kernelContext_0)->kvTile_0)[_S657 + 8U];
        float _S660 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 8U]), _S642);
        accLo_0[1U] = _S660;
        float _S661 = fma(pj_30, attnHi_0(vw_241), _S643);
        accHi_0[1U] = _S661;
        uint vw_242 = (*(&kernelContext_0)->kvTile_0)[_S657 + 16U];
        float _S662 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 16U]), _S644);
        accLo_0[2U] = _S662;
        float _S663 = fma(pj_30, attnHi_0(vw_242), _S645);
        accHi_0[2U] = _S663;
        uint vw_243 = (*(&kernelContext_0)->kvTile_0)[_S657 + 24U];
        float _S664 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 24U]), _S646);
        accLo_0[3U] = _S664;
        float _S665 = fma(pj_30, attnHi_0(vw_243), _S647);
        accHi_0[3U] = _S665;
        uint vw_244 = (*(&kernelContext_0)->kvTile_0)[_S657 + 32U];
        float _S666 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 32U]), _S648);
        accLo_0[4U] = _S666;
        float _S667 = fma(pj_30, attnHi_0(vw_244), _S649);
        accHi_0[4U] = _S667;
        uint vw_245 = (*(&kernelContext_0)->kvTile_0)[_S657 + 40U];
        float _S668 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 40U]), _S650);
        accLo_0[5U] = _S668;
        float _S669 = fma(pj_30, attnHi_0(vw_245), _S651);
        accHi_0[5U] = _S669;
        uint vw_246 = (*(&kernelContext_0)->kvTile_0)[_S657 + 48U];
        float _S670 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 48U]), _S652);
        accLo_0[6U] = _S670;
        float _S671 = fma(pj_30, attnHi_0(vw_246), _S653);
        accHi_0[6U] = _S671;
        uint vw_247 = (*(&kernelContext_0)->kvTile_0)[_S657 + 56U];
        float _S672 = fma(pj_30, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S657 + 56U]), _S654);
        accLo_0[7U] = _S672;
        float _S673 = fma(pj_30, attnHi_0(vw_247), _S655);
        accHi_0[7U] = _S673;
        float pj_31 = (*(&kernelContext_0)->ps_0)[_S94];
        float l_2 = _S656 + (*(&kernelContext_0)->ps_0)[_S94];
        uint _S674 = 2015U + kk_0;
        uint vw_248 = (*(&kernelContext_0)->kvTile_0)[_S674];
        accLo_0[0U] = fma((*(&kernelContext_0)->ps_0)[_S94], attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674]), _S658);
        accHi_0[0U] = fma(pj_31, attnHi_0(vw_248), _S659);
        uint vw_249 = (*(&kernelContext_0)->kvTile_0)[_S674 + 8U];
        accLo_0[1U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 8U]), _S660);
        accHi_0[1U] = fma(pj_31, attnHi_0(vw_249), _S661);
        uint vw_250 = (*(&kernelContext_0)->kvTile_0)[_S674 + 16U];
        accLo_0[2U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 16U]), _S662);
        accHi_0[2U] = fma(pj_31, attnHi_0(vw_250), _S663);
        uint vw_251 = (*(&kernelContext_0)->kvTile_0)[_S674 + 24U];
        accLo_0[3U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 24U]), _S664);
        accHi_0[3U] = fma(pj_31, attnHi_0(vw_251), _S665);
        uint vw_252 = (*(&kernelContext_0)->kvTile_0)[_S674 + 32U];
        accLo_0[4U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 32U]), _S666);
        accHi_0[4U] = fma(pj_31, attnHi_0(vw_252), _S667);
        uint vw_253 = (*(&kernelContext_0)->kvTile_0)[_S674 + 40U];
        accLo_0[5U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 40U]), _S668);
        accHi_0[5U] = fma(pj_31, attnHi_0(vw_253), _S669);
        uint vw_254 = (*(&kernelContext_0)->kvTile_0)[_S674 + 48U];
        accLo_0[6U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 48U]), _S670);
        accHi_0[6U] = fma(pj_31, attnHi_0(vw_254), _S671);
        uint vw_255 = (*(&kernelContext_0)->kvTile_0)[_S674 + 56U];
        accLo_0[7U] = fma(pj_31, attnLo_0((*(&kernelContext_0)->kvTile_0)[_S674 + 56U]), _S672);
        accHi_0[7U] = fma(pj_31, attnHi_0(vw_255), _S673);
        b_2 = b_2 + 32U;
        m_2 = _S95;
        l_1 = l_2;
    }
    if(!live_0)
    {
        return;
    }
    uint row_0 = head_0 * (&kernelContext_0)->p_0->queries_0 + qi_0;
    if(((&kernelContext_0)->p_0->splits_1) > 1U)
    {
        uint rows_1 = p_1->heads_0 * (&kernelContext_0)->p_0->queries_0;
        uint pr_31 = split_0 * rows_1 + row_0;
        uint _S675 = attnAccBase_0((&kernelContext_0)->p_0->splits_1, rows_1) + pr_31 * (&kernelContext_0)->p_0->headDim_0;
        if(kk_0 == 0U)
        {
            uint _S676 = 2U * pr_31;
            *((&kernelContext_0)->partials_0+_S676) = m_2;
            *((&kernelContext_0)->partials_0+(_S676 + 1U)) = l_1;
        }
        if(kk_0 < _S32)
        {
            uint _S677 = _S675 + 2U * kk_0;
            float device* _S678 = (&kernelContext_0)->partials_0+_S677;
            bool _S679 = l_1 == 0.0;
            if(_S679)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[0U];
            }
            *_S678 = m_2;
            float device* _S680 = (&kernelContext_0)->partials_0+(_S677 + 1U);
            if(_S679)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[0U];
            }
            *_S680 = m_2;
        }
        uint pair_0 = kk_0 + 8U;
        if(pair_0 < _S32)
        {
            uint _S681 = _S675 + 2U * pair_0;
            float device* _S682 = (&kernelContext_0)->partials_0+_S681;
            bool _S683 = l_1 == 0.0;
            if(_S683)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[1U];
            }
            *_S682 = m_2;
            float device* _S684 = (&kernelContext_0)->partials_0+(_S681 + 1U);
            if(_S683)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[1U];
            }
            *_S684 = m_2;
        }
        uint pair_1 = kk_0 + 16U;
        if(pair_1 < _S32)
        {
            uint _S685 = _S675 + 2U * pair_1;
            float device* _S686 = (&kernelContext_0)->partials_0+_S685;
            bool _S687 = l_1 == 0.0;
            if(_S687)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[2U];
            }
            *_S686 = m_2;
            float device* _S688 = (&kernelContext_0)->partials_0+(_S685 + 1U);
            if(_S687)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[2U];
            }
            *_S688 = m_2;
        }
        uint pair_2 = kk_0 + 24U;
        if(pair_2 < _S32)
        {
            uint _S689 = _S675 + 2U * pair_2;
            float device* _S690 = (&kernelContext_0)->partials_0+_S689;
            bool _S691 = l_1 == 0.0;
            if(_S691)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[3U];
            }
            *_S690 = m_2;
            float device* _S692 = (&kernelContext_0)->partials_0+(_S689 + 1U);
            if(_S691)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[3U];
            }
            *_S692 = m_2;
        }
        uint pair_3 = kk_0 + 32U;
        if(pair_3 < _S32)
        {
            uint _S693 = _S675 + 2U * pair_3;
            float device* _S694 = (&kernelContext_0)->partials_0+_S693;
            bool _S695 = l_1 == 0.0;
            if(_S695)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[4U];
            }
            *_S694 = m_2;
            float device* _S696 = (&kernelContext_0)->partials_0+(_S693 + 1U);
            if(_S695)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[4U];
            }
            *_S696 = m_2;
        }
        uint pair_4 = kk_0 + 40U;
        if(pair_4 < _S32)
        {
            uint _S697 = _S675 + 2U * pair_4;
            float device* _S698 = (&kernelContext_0)->partials_0+_S697;
            bool _S699 = l_1 == 0.0;
            if(_S699)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[5U];
            }
            *_S698 = m_2;
            float device* _S700 = (&kernelContext_0)->partials_0+(_S697 + 1U);
            if(_S699)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[5U];
            }
            *_S700 = m_2;
        }
        uint pair_5 = kk_0 + 48U;
        if(pair_5 < _S32)
        {
            uint _S701 = _S675 + 2U * pair_5;
            float device* _S702 = (&kernelContext_0)->partials_0+_S701;
            bool _S703 = l_1 == 0.0;
            if(_S703)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[6U];
            }
            *_S702 = m_2;
            float device* _S704 = (&kernelContext_0)->partials_0+(_S701 + 1U);
            if(_S703)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[6U];
            }
            *_S704 = m_2;
        }
        uint pair_6 = kk_0 + 56U;
        if(pair_6 < _S32)
        {
            uint _S705 = _S675 + 2U * pair_6;
            float device* _S706 = (&kernelContext_0)->partials_0+_S705;
            bool _S707 = l_1 == 0.0;
            if(_S707)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accLo_0[7U];
            }
            *_S706 = m_2;
            float device* _S708 = (&kernelContext_0)->partials_0+(_S705 + 1U);
            if(_S707)
            {
                m_2 = 0.0;
            }
            else
            {
                m_2 = accHi_0[7U];
            }
            *_S708 = m_2;
        }
        return;
    }
    if(((&kernelContext_0)->p_0->writeLse_0) != 0U)
    {
        _S31 = kk_0 == 0U;
    }
    else
    {
        _S31 = false;
    }
    if(_S31)
    {
        float device* _S709 = (&kernelContext_0)->lse_0+row_0;
        if(l_1 == 0.0)
        {
            m_2 = _S42;
        }
        else
        {
            m_2 = m_2 + attentionLog_0(l_1);
        }
        *_S709 = m_2;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                if(kk_0 >= _S32)
                {
                    break;
                }
                bool _S710 = l_1 == 0.0;
                if(_S710)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[0U], l_1);
                }
                if(_S710)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[0U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + kk_0)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_7 = kk_0 + 8U;
                if(pair_7 >= _S32)
                {
                    break;
                }
                bool _S711 = l_1 == 0.0;
                if(_S711)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[1U], l_1);
                }
                if(_S711)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[1U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_7)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_8 = kk_0 + 16U;
                if(pair_8 >= _S32)
                {
                    break;
                }
                bool _S712 = l_1 == 0.0;
                if(_S712)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[2U], l_1);
                }
                if(_S712)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[2U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_8)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_9 = kk_0 + 24U;
                if(pair_9 >= _S32)
                {
                    break;
                }
                bool _S713 = l_1 == 0.0;
                if(_S713)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[3U], l_1);
                }
                if(_S713)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[3U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_9)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_10 = kk_0 + 32U;
                if(pair_10 >= _S32)
                {
                    break;
                }
                bool _S714 = l_1 == 0.0;
                if(_S714)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[4U], l_1);
                }
                if(_S714)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[4U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_10)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_11 = kk_0 + 40U;
                if(pair_11 >= _S32)
                {
                    break;
                }
                bool _S715 = l_1 == 0.0;
                if(_S715)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[5U], l_1);
                }
                if(_S715)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[5U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_11)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_12 = kk_0 + 48U;
                if(pair_12 >= _S32)
                {
                    break;
                }
                bool _S716 = l_1 == 0.0;
                if(_S716)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[6U], l_1);
                }
                if(_S716)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[6U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_12)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint pair_13 = kk_0 + 56U;
                if(pair_13 >= _S32)
                {
                    break;
                }
                bool _S717 = l_1 == 0.0;
                if(_S717)
                {
                    s_1 = 0.0;
                }
                else
                {
                    s_1 = attentionNormalize_0(accLo_0[7U], l_1);
                }
                if(_S717)
                {
                    hi_1 = 0.0;
                }
                else
                {
                    hi_1 = attentionNormalize_0(accHi_0[7U], l_1);
                }
                *((&kernelContext_0)->o_0+(row_0 * _S32 + pair_13)) = attnPack_0(s_1, hi_1);
                break;
            }
            break;
        }
        break;
    }
    return;
}

