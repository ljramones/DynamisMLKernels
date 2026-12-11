#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
bool dg_is_nan_0(float x_0)
{
    uint _S1 = (as_type<uint>((x_0)));
    bool _S2;
    if((_S1 & 2139095040U) == 2139095040U)
    {
        _S2 = (_S1 & 8388607U) != 0U;
    }
    else
    {
        _S2 = false;
    }
    return _S2;
}

float dg_negative_infinity_0()
{
    return (as_type<float>((4286578688U)));
}

float sanitize_0(float l_0)
{
    float _S3;
    if(dg_is_nan_0(l_0))
    {
        _S3 = dg_negative_infinity_0();
    }
    else
    {
        if(l_0 == 0.0)
        {
            _S3 = 0.0;
        }
        else
        {
            _S3 = l_0;
        }
    }
    return _S3;
}

bool before_0(float va_0, uint ia_0, float vb_0, uint ib_0)
{
    bool _S4;
    if(va_0 > vb_0)
    {
        _S4 = true;
    }
    else
    {
        if(va_0 == vb_0)
        {
            _S4 = ia_0 < ib_0;
        }
        else
        {
            _S4 = false;
        }
    }
    return _S4;
}

uint fmix_0(uint h_0)
{
    uint _S5 = (h_0 ^ (h_0 >> 16U)) * 2246822507U;
    uint _S6 = (_S5 ^ (_S5 >> 13U)) * 3266489909U;
    return _S6 ^ (_S6 >> 16U);
}

float logReduced_0(float f_0, int e_0)
{
    float s_0 = f_0 / (2.0 + f_0);
    float z_0 = s_0 * s_0;
    float ef_0 = float(e_0);
    return fma(ef_0, 0.693359375, fma(ef_0, -0.00021219444170129, 2.0 * fma(s_0, z_0 * fma(fma(fma(0.1111111119389534, z_0, 0.1428571492433548), z_0, 0.20000000298023224), z_0, 0.3333333432674408), s_0)));
}

float reproducibleLog_0(float x_1)
{
    bool _S7;
    if(!(x_1 > 0.0))
    {
        _S7 = true;
    }
    else
    {
        _S7 = x_1 == (as_type<float>((2139095040U)));
    }
    float m_0;
    if(_S7)
    {
        if(x_1 == 0.0)
        {
            m_0 = (as_type<float>((4286578688U)));
        }
        else
        {
            if(x_1 == (as_type<float>((2139095040U))))
            {
                m_0 = x_1;
            }
            else
            {
                m_0 = (as_type<float>((2143289344U)));
            }
        }
        return m_0;
    }
    int sub_0;
    if(x_1 < (as_type<float>((8388608U))))
    {
        float _S8 = x_1 * 8.388608e+06;
        sub_0 = int(23);
        m_0 = _S8;
    }
    else
    {
        sub_0 = int(0);
        m_0 = x_1;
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

float gumbel_0(uint seedLo_0, uint seedHi_0, uint position_0, uint token_0)
{
    return - reproducibleLog_0(- reproducibleLog_0(float((((fmix_0(seedLo_0 ^ (fmix_0(seedHi_0 ^ (fmix_0((position_0 * 2654435769U) ^ (fmix_0(token_0 + 1663821227U)))))))) >> 9U) << 1U) | 1U) * (as_type<float>((864026624U)))));
}

float drawKey_0(float l_1, uint4 d0_0, uint token_1)
{
    return l_1 * (as_type<float>((d0_0.w))) + gumbel_0(d0_0.x, d0_0.y, d0_0.z, token_1);
}

struct SampleParams_0
{
    uint rows_0;
    uint vocab_0;
    uint ldl_0;
    uint chunks_0;
    uint restricted_0;
    uint lists_0;
    uint stride_0;
    uint head_0;
    uint perGroup_0;
};

struct KernelContext_0
{
    uint4 device* draws_0;
    SampleParams_0 constant* p_0;
    float device* logits_0;
    uint4 device* info_0;
    uint2 device* best_0;
    array<float, int(1024)> threadgroup* sv_0;
    array<uint, int(1024)> threadgroup* si_0;
};

[[kernel]] void sample_gumbel(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], uint4 device* draws_1 [[buffer(1)]], SampleParams_0 constant* p_1 [[buffer(4)]], float device* logits_1 [[buffer(0)]], uint4 device* info_1 [[buffer(3)]], uint2 device* best_1 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->draws_0 = draws_1;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->logits_0 = logits_1;
    (&kernelContext_0)->info_0 = info_1;
    (&kernelContext_0)->best_0 = best_1;
    threadgroup array<float, int(1024)> sv_1;
    (&kernelContext_0)->sv_0 = &sv_1;
    threadgroup array<uint, int(1024)> si_1;
    (&kernelContext_0)->si_0 = &si_1;
    uint c_0 = group_0.x;
    uint row_0 = group_0.y;
    uint t_0 = local_0.x;
    uint _S9 = 2U * row_0;
    uint4 d0_1 = *(draws_1+_S9);
    uint4 d1_0 = *(draws_1+(_S9 + 1U));
    uint j_0 = c_0 * 1024U + t_0;
    bool valid_0 = j_0 < (p_1->vocab_0);
    float v_0;
    if(valid_0)
    {
        v_0 = sanitize_0(*((&kernelContext_0)->logits_0+(row_0 * (&kernelContext_0)->p_0->ldl_0 + j_0)));
    }
    else
    {
        v_0 = dg_negative_infinity_0();
    }
    uint idx_0;
    if(valid_0)
    {
        idx_0 = j_0;
    }
    else
    {
        idx_0 = 4294967295U;
    }
    bool _S10;
    if(((&kernelContext_0)->p_0->restricted_0) == 0U)
    {
        (*(&kernelContext_0)->sv_0)[t_0] = v_0;
        (*(&kernelContext_0)->si_0)[t_0] = idx_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 512U)
        {
            uint _S11 = t_0 + 512U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S11], (*(&kernelContext_0)->si_0)[_S11], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S12 = t_0 + 512U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S12];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S12];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 256U)
        {
            uint _S13 = t_0 + 256U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S13], (*(&kernelContext_0)->si_0)[_S13], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S14 = t_0 + 256U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S14];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S14];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 128U)
        {
            uint _S15 = t_0 + 128U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S15], (*(&kernelContext_0)->si_0)[_S15], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S16 = t_0 + 128U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S16];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S16];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 64U)
        {
            uint _S17 = t_0 + 64U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S17], (*(&kernelContext_0)->si_0)[_S17], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S18 = t_0 + 64U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S18];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S18];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 32U)
        {
            uint _S19 = t_0 + 32U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S19], (*(&kernelContext_0)->si_0)[_S19], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S20 = t_0 + 32U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S20];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S20];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 16U)
        {
            uint _S21 = t_0 + 16U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S21], (*(&kernelContext_0)->si_0)[_S21], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S22 = t_0 + 16U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S22];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S22];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 8U)
        {
            uint _S23 = t_0 + 8U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S23], (*(&kernelContext_0)->si_0)[_S23], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S24 = t_0 + 8U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S24];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S24];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 4U)
        {
            uint _S25 = t_0 + 4U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S25], (*(&kernelContext_0)->si_0)[_S25], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S26 = t_0 + 4U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S26];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S26];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 2U)
        {
            uint _S27 = t_0 + 2U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S27], (*(&kernelContext_0)->si_0)[_S27], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S28 = t_0 + 2U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S28];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S28];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 < 1U)
        {
            uint _S29 = t_0 + 1U;
            _S10 = before_0((*(&kernelContext_0)->sv_0)[_S29], (*(&kernelContext_0)->si_0)[_S29], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
        }
        else
        {
            _S10 = false;
        }
        if(_S10)
        {
            uint _S30 = t_0 + 1U;
            (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S30];
            (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S30];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(t_0 == 0U)
        {
            *((&kernelContext_0)->info_0+(row_0 * (&kernelContext_0)->p_0->chunks_0 + c_0)) = uint4((as_type<uint>(((*(&kernelContext_0)->sv_0)[int(0)]))), (*(&kernelContext_0)->si_0)[int(0)], 0U, 0U);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
    }
    if((d1_0.x) != 1U)
    {
        return;
    }
    if(valid_0)
    {
        v_0 = drawKey_0(v_0, d0_1, j_0);
    }
    else
    {
        v_0 = dg_negative_infinity_0();
    }
    (*(&kernelContext_0)->sv_0)[t_0] = v_0;
    (*(&kernelContext_0)->si_0)[t_0] = idx_0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 512U)
    {
        uint _S31 = t_0 + 512U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S31], (*(&kernelContext_0)->si_0)[_S31], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S32 = t_0 + 512U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S32];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S32];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 256U)
    {
        uint _S33 = t_0 + 256U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S33], (*(&kernelContext_0)->si_0)[_S33], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S34 = t_0 + 256U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S34];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S34];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 128U)
    {
        uint _S35 = t_0 + 128U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S35], (*(&kernelContext_0)->si_0)[_S35], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S36 = t_0 + 128U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S36];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S36];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 64U)
    {
        uint _S37 = t_0 + 64U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S37], (*(&kernelContext_0)->si_0)[_S37], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S38 = t_0 + 64U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S38];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S38];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 32U)
    {
        uint _S39 = t_0 + 32U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S39], (*(&kernelContext_0)->si_0)[_S39], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S40 = t_0 + 32U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S40];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S40];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 16U)
    {
        uint _S41 = t_0 + 16U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S41], (*(&kernelContext_0)->si_0)[_S41], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S42 = t_0 + 16U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S42];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S42];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 8U)
    {
        uint _S43 = t_0 + 8U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S43], (*(&kernelContext_0)->si_0)[_S43], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S44 = t_0 + 8U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S44];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S44];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 4U)
    {
        uint _S45 = t_0 + 4U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S45], (*(&kernelContext_0)->si_0)[_S45], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S46 = t_0 + 4U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S46];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S46];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 2U)
    {
        uint _S47 = t_0 + 2U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S47], (*(&kernelContext_0)->si_0)[_S47], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S48 = t_0 + 2U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S48];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S48];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 < 1U)
    {
        uint _S49 = t_0 + 1U;
        _S10 = before_0((*(&kernelContext_0)->sv_0)[_S49], (*(&kernelContext_0)->si_0)[_S49], (*(&kernelContext_0)->sv_0)[t_0], (*(&kernelContext_0)->si_0)[t_0]);
    }
    else
    {
        _S10 = false;
    }
    if(_S10)
    {
        uint _S50 = t_0 + 1U;
        (*(&kernelContext_0)->sv_0)[t_0] = (*(&kernelContext_0)->sv_0)[_S50];
        (*(&kernelContext_0)->si_0)[t_0] = (*(&kernelContext_0)->si_0)[_S50];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 == 0U)
    {
        *((&kernelContext_0)->best_0+(row_0 * (&kernelContext_0)->p_0->chunks_0 + c_0)) = uint2((as_type<uint>(((*(&kernelContext_0)->sv_0)[int(0)]))), (*(&kernelContext_0)->si_0)[int(0)]);
    }
    return;
}

