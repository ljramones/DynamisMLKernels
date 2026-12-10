#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
struct DecodePParams_0
{
    uint heads_0;
    uint kvHeads_0;
    uint queries_0;
    uint keys_0;
    float scale_0;
    uint pageSize_0;
    uint window_0;
    uint rowFirst_0;
    uint nsg_0;
};

uint decodePKeys_0(const DecodePParams_0 constant* p_0, uint row_0)
{
    return p_0->keys_0 - p_0->queries_0 + 1U + row_0;
}

uint decodePSubStreams_0(uint n_0)
{
    uint nsg_1 = 1U;
    for(;;)
    {
        bool _S1;
        if((64U * nsg_1 * 32U) < n_0)
        {
            _S1 = nsg_1 < 4U;
        }
        else
        {
            _S1 = false;
        }
        if(_S1)
        {
        }
        else
        {
            break;
        }
        nsg_1 = nsg_1 * 2U;
    }
    return nsg_1;
}

uint decodePAccBase_0(const DecodePParams_0 constant* p_1)
{
    return 2U * p_1->queries_0 * p_1->heads_0 * 128U;
}

uint decodePSlot_0(const DecodePParams_0 constant* p_2, uint row_1, uint head_0, uint t_0)
{
    return (row_1 * p_2->heads_0 + head_0) * 128U + t_0;
}

float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S2;
    if(a_0 == 0.0)
    {
        _S2 = b_0 == 0.0;
    }
    else
    {
        _S2 = false;
    }
    if(_S2)
    {
        _S2 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S2 = false;
    }
    if(_S2)
    {
        return b_0;
    }
    float _S3;
    if(a_0 >= b_0)
    {
        _S3 = a_0;
    }
    else
    {
        _S3 = b_0;
    }
    return _S3;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S4;
    if(a_1 == 0.0)
    {
        _S4 = b_1 == 0.0;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        _S4 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        return b_1;
    }
    float _S5;
    if(a_1 <= b_1)
    {
        _S5 = a_1;
    }
    else
    {
        _S5 = b_1;
    }
    return _S5;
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

float decodePExp_0(float x_1)
{
    float _S6;
    if(x_1 < -70.0)
    {
        _S6 = 0.0;
    }
    else
    {
        _S6 = reproducibleExp_0(x_1);
    }
    return _S6;
}

float decodePTree32_0(const array<float, int(32)> thread* v_0)
{
    thread array<float, int(32)> _S7 = *v_0;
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

uint qF32ToF16_0(float f_0)
{
    uint x_2 = (as_type<uint>((f_0)));
    uint sign_0 = (x_2 >> 16U) & 32768U;
    uint e_0 = (x_2 >> 23U) & 255U;
    uint mant_0 = x_2 & 8388607U;
    uint h_0;
    if(e_0 == 255U)
    {
        uint _S36 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S36 | h_0;
    }
    int exp_0 = int(e_0) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S37;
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
            _S37 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S37 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S37 = false;
            }
        }
        if(_S37)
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
        _S37 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S37 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S37 = false;
        }
    }
    if(_S37)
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

struct KernelContext_0
{
    DecodePParams_0 constant* p_3;
    float device* partials_0;
    uint device* o_0;
    array<float, int(32)> threadgroup* groupM_0;
    array<float, int(32)> threadgroup* groupS_0;
    array<float, int(32)> threadgroup* groupW_0;
};

[[kernel]] void attn_decode3p_merge_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], DecodePParams_0 constant* p_4 [[buffer(2)]], float device* partials_1 [[buffer(0)]], uint device* o_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_3 = p_4;
    (&kernelContext_0)->partials_0 = partials_1;
    (&kernelContext_0)->o_0 = o_1;
    threadgroup array<float, int(32)> groupM_1;
    (&kernelContext_0)->groupM_0 = &groupM_1;
    threadgroup array<float, int(32)> groupS_1;
    (&kernelContext_0)->groupS_0 = &groupS_1;
    threadgroup array<float, int(32)> groupW_1;
    (&kernelContext_0)->groupW_0 = &groupW_1;
    uint g_0 = local_0.x;
    uint row_2 = group_0.x;
    uint head_1 = group_0.y;
    uint _S38 = decodePKeys_0(p_4, row_2);
    uint nsg_2 = decodePSubStreams_0(_S38);
    uint _S39 = decodePAccBase_0(p_4);
    uint _S40 = decodePSlot_0(p_4, row_2, head_1, g_0 * nsg_2);
    thread array<float, int(4)> s_0;
    thread array<float, int(4)> m_0;
    bool _S41 = 0U < nsg_2;
    float _S42;
    if(_S41)
    {
        _S42 = *((&kernelContext_0)->partials_0+2U * _S40);
    }
    else
    {
        _S42 = 0.0;
    }
    m_0[0U] = _S42;
    if(_S41)
    {
        _S42 = *((&kernelContext_0)->partials_0+(2U * _S40 + 1U));
    }
    else
    {
        _S42 = 0.0;
    }
    s_0[0U] = _S42;
    bool _S43 = 1U < nsg_2;
    if(_S43)
    {
        _S42 = *((&kernelContext_0)->partials_0+2U * (_S40 + 1U));
    }
    else
    {
        _S42 = 0.0;
    }
    m_0[1U] = _S42;
    if(_S43)
    {
        _S42 = *((&kernelContext_0)->partials_0+(2U * (_S40 + 1U) + 1U));
    }
    else
    {
        _S42 = 0.0;
    }
    s_0[1U] = _S42;
    bool _S44 = 2U < nsg_2;
    if(_S44)
    {
        _S42 = *((&kernelContext_0)->partials_0+2U * (_S40 + 2U));
    }
    else
    {
        _S42 = 0.0;
    }
    m_0[2U] = _S42;
    if(_S44)
    {
        _S42 = *((&kernelContext_0)->partials_0+(2U * (_S40 + 2U) + 1U));
    }
    else
    {
        _S42 = 0.0;
    }
    s_0[2U] = _S42;
    bool _S45 = 3U < nsg_2;
    if(_S45)
    {
        _S42 = *((&kernelContext_0)->partials_0+2U * (_S40 + 3U));
    }
    else
    {
        _S42 = 0.0;
    }
    m_0[3U] = _S42;
    if(_S45)
    {
        _S42 = *((&kernelContext_0)->partials_0+(2U * (_S40 + 3U) + 1U));
    }
    else
    {
        _S42 = 0.0;
    }
    s_0[3U] = _S42;
    uint s0_0;
    uint r_1 = nsg_2 / 2U;
    for(;;)
    {
        if(r_1 > 0U)
        {
        }
        else
        {
            break;
        }
        s0_0 = 0U;
        for(;;)
        {
            if(s0_0 < r_1)
            {
            }
            else
            {
                break;
            }
            uint z_0 = s0_0 + r_1;
            float _S46 = max(m_0[s0_0], m_0[z_0]);
            float e0_0 = decodePExp_0(m_0[s0_0] - _S46);
            float e1_0 = decodePExp_0(m_0[z_0] - _S46);
            s_0[s0_0] = s_0[s0_0] * e0_0 + s_0[z_0] * e1_0;
            uint d_0 = 0U;
            for(;;)
            {
                if(d_0 < 256U)
                {
                }
                else
                {
                    break;
                }
                uint oa_0 = _S39 + (_S40 + s0_0) * 256U + d_0;
                *((&kernelContext_0)->partials_0+oa_0) = *((&kernelContext_0)->partials_0+oa_0) * e0_0 + *((&kernelContext_0)->partials_0+(_S39 + (_S40 + z_0) * 256U + d_0)) * e1_0;
                d_0 = d_0 + 1U;
            }
            m_0[s0_0] = _S46;
            s0_0 = s0_0 + 1U;
        }
        r_1 = r_1 / 2U;
    }
    (*(&kernelContext_0)->groupM_0)[g_0] = m_0[int(0)];
    (*(&kernelContext_0)->groupS_0)[g_0] = s_0[int(0)];
    threadgroup_barrier(mem_flags::mem_device | mem_flags::mem_threadgroup | mem_flags::mem_texture | mem_flags::mem_threadgroup_imageblock);
    float _S47 = (*(&kernelContext_0)->groupM_0)[int(0)];
    float w_0 = decodePExp_0((*(&kernelContext_0)->groupM_0)[g_0] - max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(_S47, (*(&kernelContext_0)->groupM_0)[1U]), (*(&kernelContext_0)->groupM_0)[2U]), (*(&kernelContext_0)->groupM_0)[3U]), (*(&kernelContext_0)->groupM_0)[4U]), (*(&kernelContext_0)->groupM_0)[5U]), (*(&kernelContext_0)->groupM_0)[6U]), (*(&kernelContext_0)->groupM_0)[7U]), (*(&kernelContext_0)->groupM_0)[8U]), (*(&kernelContext_0)->groupM_0)[9U]), (*(&kernelContext_0)->groupM_0)[10U]), (*(&kernelContext_0)->groupM_0)[11U]), (*(&kernelContext_0)->groupM_0)[12U]), (*(&kernelContext_0)->groupM_0)[13U]), (*(&kernelContext_0)->groupM_0)[14U]), (*(&kernelContext_0)->groupM_0)[15U]), (*(&kernelContext_0)->groupM_0)[16U]), (*(&kernelContext_0)->groupM_0)[17U]), (*(&kernelContext_0)->groupM_0)[18U]), (*(&kernelContext_0)->groupM_0)[19U]), (*(&kernelContext_0)->groupM_0)[20U]), (*(&kernelContext_0)->groupM_0)[21U]), (*(&kernelContext_0)->groupM_0)[22U]), (*(&kernelContext_0)->groupM_0)[23U]), (*(&kernelContext_0)->groupM_0)[24U]), (*(&kernelContext_0)->groupM_0)[25U]), (*(&kernelContext_0)->groupM_0)[26U]), (*(&kernelContext_0)->groupM_0)[27U]), (*(&kernelContext_0)->groupM_0)[28U]), (*(&kernelContext_0)->groupM_0)[29U]), (*(&kernelContext_0)->groupM_0)[30U]), (*(&kernelContext_0)->groupM_0)[31U]));
    (*(&kernelContext_0)->groupW_0)[g_0] = w_0;
    (*(&kernelContext_0)->groupS_0)[g_0] = (*(&kernelContext_0)->groupS_0)[g_0] * w_0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    thread array<float, int(32)> terms_0;
    terms_0[0U] = (*(&kernelContext_0)->groupS_0)[0U];
    terms_0[1U] = (*(&kernelContext_0)->groupS_0)[1U];
    terms_0[2U] = (*(&kernelContext_0)->groupS_0)[2U];
    terms_0[3U] = (*(&kernelContext_0)->groupS_0)[3U];
    terms_0[4U] = (*(&kernelContext_0)->groupS_0)[4U];
    terms_0[5U] = (*(&kernelContext_0)->groupS_0)[5U];
    terms_0[6U] = (*(&kernelContext_0)->groupS_0)[6U];
    terms_0[7U] = (*(&kernelContext_0)->groupS_0)[7U];
    terms_0[8U] = (*(&kernelContext_0)->groupS_0)[8U];
    terms_0[9U] = (*(&kernelContext_0)->groupS_0)[9U];
    terms_0[10U] = (*(&kernelContext_0)->groupS_0)[10U];
    terms_0[11U] = (*(&kernelContext_0)->groupS_0)[11U];
    terms_0[12U] = (*(&kernelContext_0)->groupS_0)[12U];
    terms_0[13U] = (*(&kernelContext_0)->groupS_0)[13U];
    terms_0[14U] = (*(&kernelContext_0)->groupS_0)[14U];
    terms_0[15U] = (*(&kernelContext_0)->groupS_0)[15U];
    terms_0[16U] = (*(&kernelContext_0)->groupS_0)[16U];
    terms_0[17U] = (*(&kernelContext_0)->groupS_0)[17U];
    terms_0[18U] = (*(&kernelContext_0)->groupS_0)[18U];
    terms_0[19U] = (*(&kernelContext_0)->groupS_0)[19U];
    terms_0[20U] = (*(&kernelContext_0)->groupS_0)[20U];
    terms_0[21U] = (*(&kernelContext_0)->groupS_0)[21U];
    terms_0[22U] = (*(&kernelContext_0)->groupS_0)[22U];
    terms_0[23U] = (*(&kernelContext_0)->groupS_0)[23U];
    terms_0[24U] = (*(&kernelContext_0)->groupS_0)[24U];
    terms_0[25U] = (*(&kernelContext_0)->groupS_0)[25U];
    terms_0[26U] = (*(&kernelContext_0)->groupS_0)[26U];
    terms_0[27U] = (*(&kernelContext_0)->groupS_0)[27U];
    terms_0[28U] = (*(&kernelContext_0)->groupS_0)[28U];
    terms_0[29U] = (*(&kernelContext_0)->groupS_0)[29U];
    terms_0[30U] = (*(&kernelContext_0)->groupS_0)[30U];
    terms_0[31U] = (*(&kernelContext_0)->groupS_0)[31U];
    thread array<float, int(32)> _S48 = terms_0;
    float _S49 = decodePTree32_0(&_S48);
    if(_S49 == 0.0)
    {
        _S42 = 0.0;
    }
    else
    {
        _S42 = 1.0 / _S49;
    }
    s0_0 = g_0;
    for(;;)
    {
        if(s0_0 < 128U)
        {
        }
        else
        {
            break;
        }
        thread array<float, int(2)> out_0;
        uint _S50 = 2U * s0_0;
        uint _S51 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 0U);
        uint _S52 = _S39 + _S51 * 256U;
        terms_0[0U] = *((&kernelContext_0)->partials_0+(_S52 + _S50)) * (*(&kernelContext_0)->groupW_0)[0U];
        uint _S53 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, nsg_2);
        uint _S54 = _S39 + _S53 * 256U;
        terms_0[1U] = *((&kernelContext_0)->partials_0+(_S54 + _S50)) * (*(&kernelContext_0)->groupW_0)[1U];
        uint _S55 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 2U * nsg_2);
        uint _S56 = _S39 + _S55 * 256U;
        terms_0[2U] = *((&kernelContext_0)->partials_0+(_S56 + _S50)) * (*(&kernelContext_0)->groupW_0)[2U];
        uint _S57 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 3U * nsg_2);
        uint _S58 = _S39 + _S57 * 256U;
        terms_0[3U] = *((&kernelContext_0)->partials_0+(_S58 + _S50)) * (*(&kernelContext_0)->groupW_0)[3U];
        uint _S59 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 4U * nsg_2);
        uint _S60 = _S39 + _S59 * 256U;
        terms_0[4U] = *((&kernelContext_0)->partials_0+(_S60 + _S50)) * (*(&kernelContext_0)->groupW_0)[4U];
        uint _S61 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 5U * nsg_2);
        uint _S62 = _S39 + _S61 * 256U;
        terms_0[5U] = *((&kernelContext_0)->partials_0+(_S62 + _S50)) * (*(&kernelContext_0)->groupW_0)[5U];
        uint _S63 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 6U * nsg_2);
        uint _S64 = _S39 + _S63 * 256U;
        terms_0[6U] = *((&kernelContext_0)->partials_0+(_S64 + _S50)) * (*(&kernelContext_0)->groupW_0)[6U];
        uint _S65 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 7U * nsg_2);
        uint _S66 = _S39 + _S65 * 256U;
        terms_0[7U] = *((&kernelContext_0)->partials_0+(_S66 + _S50)) * (*(&kernelContext_0)->groupW_0)[7U];
        uint _S67 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 8U * nsg_2);
        uint _S68 = _S39 + _S67 * 256U;
        terms_0[8U] = *((&kernelContext_0)->partials_0+(_S68 + _S50)) * (*(&kernelContext_0)->groupW_0)[8U];
        uint _S69 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 9U * nsg_2);
        uint _S70 = _S39 + _S69 * 256U;
        terms_0[9U] = *((&kernelContext_0)->partials_0+(_S70 + _S50)) * (*(&kernelContext_0)->groupW_0)[9U];
        uint _S71 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 10U * nsg_2);
        uint _S72 = _S39 + _S71 * 256U;
        terms_0[10U] = *((&kernelContext_0)->partials_0+(_S72 + _S50)) * (*(&kernelContext_0)->groupW_0)[10U];
        uint _S73 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 11U * nsg_2);
        uint _S74 = _S39 + _S73 * 256U;
        terms_0[11U] = *((&kernelContext_0)->partials_0+(_S74 + _S50)) * (*(&kernelContext_0)->groupW_0)[11U];
        uint _S75 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 12U * nsg_2);
        uint _S76 = _S39 + _S75 * 256U;
        terms_0[12U] = *((&kernelContext_0)->partials_0+(_S76 + _S50)) * (*(&kernelContext_0)->groupW_0)[12U];
        uint _S77 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 13U * nsg_2);
        uint _S78 = _S39 + _S77 * 256U;
        terms_0[13U] = *((&kernelContext_0)->partials_0+(_S78 + _S50)) * (*(&kernelContext_0)->groupW_0)[13U];
        uint _S79 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 14U * nsg_2);
        uint _S80 = _S39 + _S79 * 256U;
        terms_0[14U] = *((&kernelContext_0)->partials_0+(_S80 + _S50)) * (*(&kernelContext_0)->groupW_0)[14U];
        uint _S81 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 15U * nsg_2);
        uint _S82 = _S39 + _S81 * 256U;
        terms_0[15U] = *((&kernelContext_0)->partials_0+(_S82 + _S50)) * (*(&kernelContext_0)->groupW_0)[15U];
        uint _S83 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 16U * nsg_2);
        uint _S84 = _S39 + _S83 * 256U;
        terms_0[16U] = *((&kernelContext_0)->partials_0+(_S84 + _S50)) * (*(&kernelContext_0)->groupW_0)[16U];
        uint _S85 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 17U * nsg_2);
        uint _S86 = _S39 + _S85 * 256U;
        terms_0[17U] = *((&kernelContext_0)->partials_0+(_S86 + _S50)) * (*(&kernelContext_0)->groupW_0)[17U];
        uint _S87 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 18U * nsg_2);
        uint _S88 = _S39 + _S87 * 256U;
        terms_0[18U] = *((&kernelContext_0)->partials_0+(_S88 + _S50)) * (*(&kernelContext_0)->groupW_0)[18U];
        uint _S89 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 19U * nsg_2);
        uint _S90 = _S39 + _S89 * 256U;
        terms_0[19U] = *((&kernelContext_0)->partials_0+(_S90 + _S50)) * (*(&kernelContext_0)->groupW_0)[19U];
        uint _S91 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 20U * nsg_2);
        uint _S92 = _S39 + _S91 * 256U;
        terms_0[20U] = *((&kernelContext_0)->partials_0+(_S92 + _S50)) * (*(&kernelContext_0)->groupW_0)[20U];
        uint _S93 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 21U * nsg_2);
        uint _S94 = _S39 + _S93 * 256U;
        terms_0[21U] = *((&kernelContext_0)->partials_0+(_S94 + _S50)) * (*(&kernelContext_0)->groupW_0)[21U];
        uint _S95 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 22U * nsg_2);
        uint _S96 = _S39 + _S95 * 256U;
        terms_0[22U] = *((&kernelContext_0)->partials_0+(_S96 + _S50)) * (*(&kernelContext_0)->groupW_0)[22U];
        uint _S97 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 23U * nsg_2);
        uint _S98 = _S39 + _S97 * 256U;
        terms_0[23U] = *((&kernelContext_0)->partials_0+(_S98 + _S50)) * (*(&kernelContext_0)->groupW_0)[23U];
        uint _S99 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 24U * nsg_2);
        uint _S100 = _S39 + _S99 * 256U;
        terms_0[24U] = *((&kernelContext_0)->partials_0+(_S100 + _S50)) * (*(&kernelContext_0)->groupW_0)[24U];
        uint _S101 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 25U * nsg_2);
        uint _S102 = _S39 + _S101 * 256U;
        terms_0[25U] = *((&kernelContext_0)->partials_0+(_S102 + _S50)) * (*(&kernelContext_0)->groupW_0)[25U];
        uint _S103 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 26U * nsg_2);
        uint _S104 = _S39 + _S103 * 256U;
        terms_0[26U] = *((&kernelContext_0)->partials_0+(_S104 + _S50)) * (*(&kernelContext_0)->groupW_0)[26U];
        uint _S105 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 27U * nsg_2);
        uint _S106 = _S39 + _S105 * 256U;
        terms_0[27U] = *((&kernelContext_0)->partials_0+(_S106 + _S50)) * (*(&kernelContext_0)->groupW_0)[27U];
        uint _S107 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 28U * nsg_2);
        uint _S108 = _S39 + _S107 * 256U;
        terms_0[28U] = *((&kernelContext_0)->partials_0+(_S108 + _S50)) * (*(&kernelContext_0)->groupW_0)[28U];
        uint _S109 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 29U * nsg_2);
        uint _S110 = _S39 + _S109 * 256U;
        terms_0[29U] = *((&kernelContext_0)->partials_0+(_S110 + _S50)) * (*(&kernelContext_0)->groupW_0)[29U];
        uint _S111 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 30U * nsg_2);
        uint _S112 = _S39 + _S111 * 256U;
        terms_0[30U] = *((&kernelContext_0)->partials_0+(_S112 + _S50)) * (*(&kernelContext_0)->groupW_0)[30U];
        uint _S113 = decodePSlot_0((&kernelContext_0)->p_3, row_2, head_1, 31U * nsg_2);
        uint _S114 = _S39 + _S113 * 256U;
        terms_0[31U] = *((&kernelContext_0)->partials_0+(_S114 + _S50)) * (*(&kernelContext_0)->groupW_0)[31U];
        thread array<float, int(32)> _S115 = terms_0;
        float _S116 = decodePTree32_0(&_S115);
        out_0[0U] = _S116 * _S42;
        uint _S117 = _S50 + 1U;
        terms_0[0U] = *((&kernelContext_0)->partials_0+(_S52 + _S117)) * (*(&kernelContext_0)->groupW_0)[0U];
        terms_0[1U] = *((&kernelContext_0)->partials_0+(_S54 + _S117)) * (*(&kernelContext_0)->groupW_0)[1U];
        terms_0[2U] = *((&kernelContext_0)->partials_0+(_S56 + _S117)) * (*(&kernelContext_0)->groupW_0)[2U];
        terms_0[3U] = *((&kernelContext_0)->partials_0+(_S58 + _S117)) * (*(&kernelContext_0)->groupW_0)[3U];
        terms_0[4U] = *((&kernelContext_0)->partials_0+(_S60 + _S117)) * (*(&kernelContext_0)->groupW_0)[4U];
        terms_0[5U] = *((&kernelContext_0)->partials_0+(_S62 + _S117)) * (*(&kernelContext_0)->groupW_0)[5U];
        terms_0[6U] = *((&kernelContext_0)->partials_0+(_S64 + _S117)) * (*(&kernelContext_0)->groupW_0)[6U];
        terms_0[7U] = *((&kernelContext_0)->partials_0+(_S66 + _S117)) * (*(&kernelContext_0)->groupW_0)[7U];
        terms_0[8U] = *((&kernelContext_0)->partials_0+(_S68 + _S117)) * (*(&kernelContext_0)->groupW_0)[8U];
        terms_0[9U] = *((&kernelContext_0)->partials_0+(_S70 + _S117)) * (*(&kernelContext_0)->groupW_0)[9U];
        terms_0[10U] = *((&kernelContext_0)->partials_0+(_S72 + _S117)) * (*(&kernelContext_0)->groupW_0)[10U];
        terms_0[11U] = *((&kernelContext_0)->partials_0+(_S74 + _S117)) * (*(&kernelContext_0)->groupW_0)[11U];
        terms_0[12U] = *((&kernelContext_0)->partials_0+(_S76 + _S117)) * (*(&kernelContext_0)->groupW_0)[12U];
        terms_0[13U] = *((&kernelContext_0)->partials_0+(_S78 + _S117)) * (*(&kernelContext_0)->groupW_0)[13U];
        terms_0[14U] = *((&kernelContext_0)->partials_0+(_S80 + _S117)) * (*(&kernelContext_0)->groupW_0)[14U];
        terms_0[15U] = *((&kernelContext_0)->partials_0+(_S82 + _S117)) * (*(&kernelContext_0)->groupW_0)[15U];
        terms_0[16U] = *((&kernelContext_0)->partials_0+(_S84 + _S117)) * (*(&kernelContext_0)->groupW_0)[16U];
        terms_0[17U] = *((&kernelContext_0)->partials_0+(_S86 + _S117)) * (*(&kernelContext_0)->groupW_0)[17U];
        terms_0[18U] = *((&kernelContext_0)->partials_0+(_S88 + _S117)) * (*(&kernelContext_0)->groupW_0)[18U];
        terms_0[19U] = *((&kernelContext_0)->partials_0+(_S90 + _S117)) * (*(&kernelContext_0)->groupW_0)[19U];
        terms_0[20U] = *((&kernelContext_0)->partials_0+(_S92 + _S117)) * (*(&kernelContext_0)->groupW_0)[20U];
        terms_0[21U] = *((&kernelContext_0)->partials_0+(_S94 + _S117)) * (*(&kernelContext_0)->groupW_0)[21U];
        terms_0[22U] = *((&kernelContext_0)->partials_0+(_S96 + _S117)) * (*(&kernelContext_0)->groupW_0)[22U];
        terms_0[23U] = *((&kernelContext_0)->partials_0+(_S98 + _S117)) * (*(&kernelContext_0)->groupW_0)[23U];
        terms_0[24U] = *((&kernelContext_0)->partials_0+(_S100 + _S117)) * (*(&kernelContext_0)->groupW_0)[24U];
        terms_0[25U] = *((&kernelContext_0)->partials_0+(_S102 + _S117)) * (*(&kernelContext_0)->groupW_0)[25U];
        terms_0[26U] = *((&kernelContext_0)->partials_0+(_S104 + _S117)) * (*(&kernelContext_0)->groupW_0)[26U];
        terms_0[27U] = *((&kernelContext_0)->partials_0+(_S106 + _S117)) * (*(&kernelContext_0)->groupW_0)[27U];
        terms_0[28U] = *((&kernelContext_0)->partials_0+(_S108 + _S117)) * (*(&kernelContext_0)->groupW_0)[28U];
        terms_0[29U] = *((&kernelContext_0)->partials_0+(_S110 + _S117)) * (*(&kernelContext_0)->groupW_0)[29U];
        terms_0[30U] = *((&kernelContext_0)->partials_0+(_S112 + _S117)) * (*(&kernelContext_0)->groupW_0)[30U];
        terms_0[31U] = *((&kernelContext_0)->partials_0+(_S114 + _S117)) * (*(&kernelContext_0)->groupW_0)[31U];
        thread array<float, int(32)> _S118 = terms_0;
        float _S119 = decodePTree32_0(&_S118);
        out_0[1U] = _S119 * _S42;
        *((&kernelContext_0)->o_0+((head_1 * (&kernelContext_0)->p_3->queries_0 + row_2) * 128U + s0_0)) = attnPack_0(out_0[int(0)], out_0[int(1)]);
        s0_0 = s0_0 + 32U;
    }
    return;
}

