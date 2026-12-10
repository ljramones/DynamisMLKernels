#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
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

uint firstbithigh_0(uint value_0)
{
    uint _S1;
    if(int(value_0) < int(0))
    {
        _S1 = ~value_0;
    }
    else
    {
        _S1 = value_0;
    }
    if(_S1 == 0U)
    {
        return 4294967295U;
    }
    uint _S2 = clz(_S1);
    return 31U - _S2;
}

uint decode2PartSize_0(const Decode2Params_0 constant* p_1, uint n_0)
{
    uint k_0 = firstbithigh_0(n_0);
    uint _S3 = p_1->partShift_0;
    uint _S4;
    if(k_0 >= (5U + p_1->partShift_0))
    {
        _S4 = 1U << (k_0 - _S3);
    }
    else
    {
        _S4 = 32U;
    }
    return _S4;
}

uint decode2Partial_0(const Decode2Params_0 constant* p_2, uint row_1, uint head_0, uint part_0)
{
    return (row_1 * p_2->heads_0 + head_0) * p_2->partStride_0 + part_0;
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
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
    int k_1 = int(kf_0);
    int k1_0 = k_1 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_1 - k1_0 + int(127)) << 23U))));
}

float attentionExp_0(float x_1)
{
    float _S9;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S9 = reproducibleExp_0(x_1);
    }
    else
    {
        _S9 = exp(x_1);
    }
    return _S9;
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_3;
    float device* partials_0;
    uint device* o_0;
    array<uint, int(128)> threadgroup* mergeKind_0;
    array<float, int(128)> threadgroup* mergeA_0;
    array<float, int(128)> threadgroup* mergeB_0;
    float threadgroup* finalL_0;
    uint threadgroup* mergeCount_0;
};

void mergeMl_0(float thread* ma_0, float thread* la_0, float mb_0, float lb_0, uint index_0, KernelContext_0 thread* kernelContext_0)
{
    float negInf_0 = (as_type<float>((4286578688U)));
    if((*ma_0) == negInf_0)
    {
        (*kernelContext_0->mergeKind_0)[index_0] = 2U;
        *ma_0 = mb_0;
        *la_0 = lb_0;
        return;
    }
    if(mb_0 == negInf_0)
    {
        (*kernelContext_0->mergeKind_0)[index_0] = 1U;
        return;
    }
    float _S10 = max(*ma_0, mb_0);
    float ea_0 = attentionExp_0(*ma_0 - _S10);
    float eb_0 = attentionExp_0(mb_0 - _S10);
    (*kernelContext_0->mergeKind_0)[index_0] = 0U;
    (*kernelContext_0->mergeA_0)[index_0] = ea_0;
    (*kernelContext_0->mergeB_0)[index_0] = eb_0;
    *la_0 = *la_0 * ea_0 + lb_0 * eb_0;
    *ma_0 = _S10;
    return;
}

uint decode2AccBase_0(const Decode2Params_0 constant* p_4)
{
    return 2U * p_4->queries_0 * p_4->heads_0 * p_4->partStride_0;
}

float2 mergeAcc_0(float2 a_2, float2 b_2, uint index_1, KernelContext_0 thread* kernelContext_1)
{
    uint kind_0 = (*kernelContext_1->mergeKind_0)[index_1];
    if(((*kernelContext_1->mergeKind_0)[index_1]) == 2U)
    {
        return b_2;
    }
    if(kind_0 == 1U)
    {
        return a_2;
    }
    return float2(a_2.x * (*kernelContext_1->mergeA_0)[index_1] + b_2.x * (*kernelContext_1->mergeB_0)[index_1], a_2.y * (*kernelContext_1->mergeA_0)[index_1] + b_2.y * (*kernelContext_1->mergeB_0)[index_1]);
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
        uint _S11 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S11 | h_0;
    }
    int exp_0 = int(e_0) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S12;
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
            _S12 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S12 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S12 = false;
            }
        }
        if(_S12)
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
        _S12 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S12 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S12 = false;
        }
    }
    if(_S12)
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

[[kernel]] void attn_decode2_combine_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_5 [[buffer(2)]], float device* partials_1 [[buffer(0)]], uint device* o_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_2;
    (&kernelContext_2)->p_3 = p_5;
    (&kernelContext_2)->partials_0 = partials_1;
    (&kernelContext_2)->o_0 = o_1;
    threadgroup array<uint, int(128)> mergeKind_1;
    (&kernelContext_2)->mergeKind_0 = &mergeKind_1;
    threadgroup array<float, int(128)> mergeA_1;
    (&kernelContext_2)->mergeA_0 = &mergeA_1;
    threadgroup array<float, int(128)> mergeB_1;
    (&kernelContext_2)->mergeB_0 = &mergeB_1;
    threadgroup float finalL_1;
    (&kernelContext_2)->finalL_0 = &finalL_1;
    threadgroup uint mergeCount_1;
    (&kernelContext_2)->mergeCount_0 = &mergeCount_1;
    uint t_0 = local_0.x;
    uint row_2 = group_0.x;
    uint head_1 = group_0.y;
    uint _S13 = decode2Keys_0(p_5, row_2);
    uint _S14 = decode2PartSize_0(p_5, _S13);
    uint _S15 = (_S13 + _S14 - 1U) / _S14;
    uint j_0;
    uint top_0;
    uint merges_0;
    bool _S16;
    if(t_0 == 0U)
    {
        thread array<float, int(8)> sm_0;
        thread array<float, int(8)> sl_0;
        thread array<uint, int(8)> sc_0;
        j_0 = 0U;
        top_0 = 0U;
        merges_0 = 0U;
        for(;;)
        {
            if(j_0 < _S15)
            {
            }
            else
            {
                break;
            }
            uint _S17 = decode2Partial_0((&kernelContext_2)->p_3, row_2, head_1, j_0);
            uint _S18 = 2U * _S17;
            sm_0[top_0] = *((&kernelContext_2)->partials_0+_S18);
            sl_0[top_0] = *((&kernelContext_2)->partials_0+(_S18 + 1U));
            sc_0[top_0] = 1U;
            top_0 = top_0 + 1U;
            for(;;)
            {
                if(top_0 >= 2U)
                {
                    _S16 = (sc_0[top_0 - 1U]) == sc_0[top_0 - 2U];
                }
                else
                {
                    _S16 = false;
                }
                if(_S16)
                {
                }
                else
                {
                    break;
                }
                uint _S19 = top_0 - 2U;
                uint _S20 = top_0 - 1U;
                uint _S21 = merges_0 + 1U;
                mergeMl_0(&sm_0[_S19], &sl_0[_S19], sm_0[_S20], sl_0[_S20], merges_0, &kernelContext_2);
                sc_0[_S19] = sc_0[_S19] * 2U;
                top_0 = _S20;
                merges_0 = _S21;
            }
            j_0 = j_0 + 1U;
        }
        for(;;)
        {
            if(top_0 >= 2U)
            {
            }
            else
            {
                break;
            }
            uint _S22 = top_0 - 2U;
            uint _S23 = top_0 - 1U;
            uint _S24 = merges_0 + 1U;
            mergeMl_0(&sm_0[_S22], &sl_0[_S22], sm_0[_S23], sl_0[_S23], merges_0, &kernelContext_2);
            sc_0[_S22] = sc_0[_S22] + sc_0[_S23];
            top_0 = _S23;
            merges_0 = _S24;
        }
        *(&kernelContext_2)->finalL_0 = sl_0[int(0)];
        *(&kernelContext_2)->mergeCount_0 = merges_0;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(t_0 >= 128U)
    {
        return;
    }
    uint _S25 = decode2AccBase_0((&kernelContext_2)->p_3);
    thread array<float2, int(8)> sa_0;
    thread array<uint, int(8)> sc_1;
    j_0 = 0U;
    top_0 = 0U;
    merges_0 = 0U;
    for(;;)
    {
        if(j_0 < _S15)
        {
        }
        else
        {
            break;
        }
        uint _S26 = decode2Partial_0((&kernelContext_2)->p_3, row_2, head_1, j_0);
        uint base_0 = _S25 + _S26 * 256U + 2U * t_0;
        sa_0[top_0] = float2(*((&kernelContext_2)->partials_0+base_0), *((&kernelContext_2)->partials_0+(base_0 + 1U)));
        sc_1[top_0] = 1U;
        top_0 = top_0 + 1U;
        for(;;)
        {
            if(top_0 >= 2U)
            {
                _S16 = (sc_1[top_0 - 1U]) == sc_1[top_0 - 2U];
            }
            else
            {
                _S16 = false;
            }
            if(_S16)
            {
            }
            else
            {
                break;
            }
            uint _S27 = top_0 - 2U;
            uint _S28 = top_0 - 1U;
            uint _S29 = merges_0 + 1U;
            float2 _S30 = mergeAcc_0(sa_0[_S27], sa_0[_S28], merges_0, &kernelContext_2);
            sa_0[_S27] = _S30;
            sc_1[_S27] = sc_1[_S27] * 2U;
            top_0 = _S28;
            merges_0 = _S29;
        }
        j_0 = j_0 + 1U;
    }
    for(;;)
    {
        if(top_0 >= 2U)
        {
        }
        else
        {
            break;
        }
        uint _S31 = top_0 - 2U;
        uint _S32 = top_0 - 1U;
        uint _S33 = merges_0 + 1U;
        float2 _S34 = mergeAcc_0(sa_0[_S31], sa_0[_S32], merges_0, &kernelContext_2);
        sa_0[_S31] = _S34;
        sc_1[_S31] = sc_1[_S31] + sc_1[_S32];
        top_0 = _S32;
        merges_0 = _S33;
    }
    float threadgroup* _S35 = (&kernelContext_2)->finalL_0;
    *((&kernelContext_2)->o_0+((head_1 * (&kernelContext_2)->p_3->queries_0 + row_2) * 128U + t_0)) = attnPack_0(sa_0[int(0)].x / *_S35, sa_0[int(0)].y / *_S35);
    return;
}

