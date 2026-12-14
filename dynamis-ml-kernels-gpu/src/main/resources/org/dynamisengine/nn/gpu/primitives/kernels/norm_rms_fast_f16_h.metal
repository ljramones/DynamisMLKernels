#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
uint dg_linear_group_0(uint3 group_0, uint gridX_0)
{
    return group_0.y * gridX_0 + group_0.x;
}

struct NormRmsParams_0
{
    uint rows_0;
    uint n_0;
    uint ldx_0;
    uint ldy_0;
    float eps_0;
    uint gridX_1;
    float invN_0;
};

struct KernelContext_0
{
    NormRmsParams_0 constant* p_0;
    half device* x_0;
    float device* w_0;
    half device* y_0;
    array<float, int(256)> threadgroup* red_0;
    uint _S1;
};

float treeSum_0(uint t_0, float partial_0, KernelContext_0 thread* kernelContext_0)
{
    (*kernelContext_0->red_0)[t_0] = partial_0;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float _S2 = (*kernelContext_0->red_0)[kernelContext_0->_S1] + (*kernelContext_0->red_0)[kernelContext_0->_S1 + 128U] + ((*kernelContext_0->red_0)[kernelContext_0->_S1 + 64U] + (*kernelContext_0->red_0)[kernelContext_0->_S1 + 192U]) + ((*kernelContext_0->red_0)[kernelContext_0->_S1 + 32U] + (*kernelContext_0->red_0)[kernelContext_0->_S1 + 160U] + ((*kernelContext_0->red_0)[kernelContext_0->_S1 + 96U] + (*kernelContext_0->red_0)[kernelContext_0->_S1 + 224U]));
    float _S3 = (simd_shuffle_xor((_S2), ushort((16U))));
    float _S4 = _S2 + _S3;
    float _S5 = (simd_shuffle_xor((_S4), ushort((8U))));
    float _S6 = _S4 + _S5;
    float _S7 = (simd_shuffle_xor((_S6), ushort((4U))));
    float _S8 = _S6 + _S7;
    float _S9 = (simd_shuffle_xor((_S8), ushort((2U))));
    float _S10 = _S8 + _S9;
    float _S11 = (simd_shuffle_xor((_S10), ushort((1U))));
    float _S12 = (simd_shuffle((_S10 + _S11), ushort((int(0)))));
    return _S12;
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(5)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float fixedRsqrt_0(float x_1)
{
    float _S13;
    if(!(x_1 > 0.0))
    {
        if(x_1 == 0.0)
        {
            _S13 = (as_type<float>((2139095040U)));
        }
        else
        {
            _S13 = (as_type<float>((2143289344U)));
        }
        return _S13;
    }
    if(x_1 == (as_type<float>((2139095040U))))
    {
        return 0.0;
    }
    float scale_0;
    if(x_1 < (as_type<float>((8388608U))))
    {
        _S13 = x_1 * 1.6777216e+07;
        scale_0 = 4096.0;
    }
    else
    {
        _S13 = x_1;
        scale_0 = 1.0;
    }
    float _S14 = (as_type<float>((1597463174U - ((as_type<uint>((_S13))) >> 1U))));
    float _S15 = 0.5 * _S13;
    float _S16 = - _S15;
    float _S17 = _S14 * fma(_S16, _S14 * _S14, 1.5);
    float _S18 = _S17 * fma(_S16, _S17 * _S17, 1.5);
    return _S18 * fma(_S16, _S18 * _S18, 1.5) * scale_0;
}

[[kernel]] void norm_rms_fast_f16_h(uint3 group_1 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], uint _builtinWaveLaneIndex_0 [[thread_index_in_simdgroup]], NormRmsParams_0 constant* p_1 [[buffer(3)]], half device* x_2 [[buffer(0)]], float device* w_1 [[buffer(1)]], half device* y_1 [[buffer(2)]])
{
    thread KernelContext_0 kernelContext_1;
    (&kernelContext_1)->p_0 = p_1;
    (&kernelContext_1)->x_0 = x_2;
    (&kernelContext_1)->w_0 = w_1;
    (&kernelContext_1)->y_0 = y_1;
    threadgroup array<float, int(256)> red_1;
    (&kernelContext_1)->red_0 = &red_1;
    (&kernelContext_1)->_S1 = _builtinWaveLaneIndex_0;
    uint r_0 = dg_linear_group_0(group_1, p_1->gridX_1);
    if(r_0 >= (p_1->rows_0))
    {
        return;
    }
    uint t_1 = local_0.x;
    uint n_1 = (&kernelContext_1)->p_0->n_0;
    uint _S19 = r_0 * (&kernelContext_1)->p_0->ldx_0;
    uint _S20 = r_0 * (&kernelContext_1)->p_0->ldy_0;
    thread array<half, int(16)> v_0;
    thread array<float, int(16)> wv_0;
    v_0[0U] = 0.0;
    bool _S21 = t_1 < n_1;
    if(_S21)
    {
        v_0[0U] = *((&kernelContext_1)->x_0+(_S19 + t_1));
    }
    uint j_0 = t_1 + 256U;
    v_0[1U] = 0.0;
    bool _S22 = j_0 < n_1;
    if(_S22)
    {
        v_0[1U] = *((&kernelContext_1)->x_0+(_S19 + j_0));
    }
    uint j_1 = t_1 + 512U;
    v_0[2U] = 0.0;
    bool _S23 = j_1 < n_1;
    if(_S23)
    {
        v_0[2U] = *((&kernelContext_1)->x_0+(_S19 + j_1));
    }
    uint j_2 = t_1 + 768U;
    v_0[3U] = 0.0;
    bool _S24 = j_2 < n_1;
    if(_S24)
    {
        v_0[3U] = *((&kernelContext_1)->x_0+(_S19 + j_2));
    }
    uint j_3 = t_1 + 1024U;
    v_0[4U] = 0.0;
    bool _S25 = j_3 < n_1;
    if(_S25)
    {
        v_0[4U] = *((&kernelContext_1)->x_0+(_S19 + j_3));
    }
    uint j_4 = t_1 + 1280U;
    v_0[5U] = 0.0;
    bool _S26 = j_4 < n_1;
    if(_S26)
    {
        v_0[5U] = *((&kernelContext_1)->x_0+(_S19 + j_4));
    }
    uint j_5 = t_1 + 1536U;
    v_0[6U] = 0.0;
    bool _S27 = j_5 < n_1;
    if(_S27)
    {
        v_0[6U] = *((&kernelContext_1)->x_0+(_S19 + j_5));
    }
    uint j_6 = t_1 + 1792U;
    v_0[7U] = 0.0;
    bool _S28 = j_6 < n_1;
    if(_S28)
    {
        v_0[7U] = *((&kernelContext_1)->x_0+(_S19 + j_6));
    }
    uint j_7 = t_1 + 2048U;
    v_0[8U] = 0.0;
    bool _S29 = j_7 < n_1;
    if(_S29)
    {
        v_0[8U] = *((&kernelContext_1)->x_0+(_S19 + j_7));
    }
    uint j_8 = t_1 + 2304U;
    v_0[9U] = 0.0;
    bool _S30 = j_8 < n_1;
    if(_S30)
    {
        v_0[9U] = *((&kernelContext_1)->x_0+(_S19 + j_8));
    }
    uint j_9 = t_1 + 2560U;
    v_0[10U] = 0.0;
    bool _S31 = j_9 < n_1;
    if(_S31)
    {
        v_0[10U] = *((&kernelContext_1)->x_0+(_S19 + j_9));
    }
    uint j_10 = t_1 + 2816U;
    v_0[11U] = 0.0;
    bool _S32 = j_10 < n_1;
    if(_S32)
    {
        v_0[11U] = *((&kernelContext_1)->x_0+(_S19 + j_10));
    }
    uint j_11 = t_1 + 3072U;
    v_0[12U] = 0.0;
    bool _S33 = j_11 < n_1;
    if(_S33)
    {
        v_0[12U] = *((&kernelContext_1)->x_0+(_S19 + j_11));
    }
    uint j_12 = t_1 + 3328U;
    v_0[13U] = 0.0;
    bool _S34 = j_12 < n_1;
    if(_S34)
    {
        v_0[13U] = *((&kernelContext_1)->x_0+(_S19 + j_12));
    }
    uint j_13 = t_1 + 3584U;
    v_0[14U] = 0.0;
    bool _S35 = j_13 < n_1;
    if(_S35)
    {
        v_0[14U] = *((&kernelContext_1)->x_0+(_S19 + j_13));
    }
    uint j_14 = t_1 + 3840U;
    v_0[15U] = 0.0;
    bool _S36 = j_14 < n_1;
    if(_S36)
    {
        v_0[15U] = *((&kernelContext_1)->x_0+(_S19 + j_14));
    }
    wv_0[0U] = 0.0;
    if(_S21)
    {
        wv_0[0U] = *((&kernelContext_1)->w_0+t_1);
    }
    wv_0[1U] = 0.0;
    if(_S22)
    {
        wv_0[1U] = *((&kernelContext_1)->w_0+j_0);
    }
    wv_0[2U] = 0.0;
    if(_S23)
    {
        wv_0[2U] = *((&kernelContext_1)->w_0+j_1);
    }
    wv_0[3U] = 0.0;
    if(_S24)
    {
        wv_0[3U] = *((&kernelContext_1)->w_0+j_2);
    }
    wv_0[4U] = 0.0;
    if(_S25)
    {
        wv_0[4U] = *((&kernelContext_1)->w_0+j_3);
    }
    wv_0[5U] = 0.0;
    if(_S26)
    {
        wv_0[5U] = *((&kernelContext_1)->w_0+j_4);
    }
    wv_0[6U] = 0.0;
    if(_S27)
    {
        wv_0[6U] = *((&kernelContext_1)->w_0+j_5);
    }
    wv_0[7U] = 0.0;
    if(_S28)
    {
        wv_0[7U] = *((&kernelContext_1)->w_0+j_6);
    }
    wv_0[8U] = 0.0;
    if(_S29)
    {
        wv_0[8U] = *((&kernelContext_1)->w_0+j_7);
    }
    wv_0[9U] = 0.0;
    if(_S30)
    {
        wv_0[9U] = *((&kernelContext_1)->w_0+j_8);
    }
    wv_0[10U] = 0.0;
    if(_S31)
    {
        wv_0[10U] = *((&kernelContext_1)->w_0+j_9);
    }
    wv_0[11U] = 0.0;
    if(_S32)
    {
        wv_0[11U] = *((&kernelContext_1)->w_0+j_10);
    }
    wv_0[12U] = 0.0;
    if(_S33)
    {
        wv_0[12U] = *((&kernelContext_1)->w_0+j_11);
    }
    wv_0[13U] = 0.0;
    if(_S34)
    {
        wv_0[13U] = *((&kernelContext_1)->w_0+j_12);
    }
    wv_0[14U] = 0.0;
    if(_S35)
    {
        wv_0[14U] = *((&kernelContext_1)->w_0+j_13);
    }
    wv_0[15U] = 0.0;
    if(_S36)
    {
        wv_0[15U] = *((&kernelContext_1)->w_0+j_14);
    }
    float partial_1;
    if(_S21)
    {
        float f_0 = float(v_0[0U]);
        partial_1 = f_0 * f_0;
    }
    else
    {
        partial_1 = 0.0;
    }
    if(_S22)
    {
        float f_1 = float(v_0[1U]);
        partial_1 = partial_1 + f_1 * f_1;
    }
    if(_S23)
    {
        float f_2 = float(v_0[2U]);
        partial_1 = partial_1 + f_2 * f_2;
    }
    if(_S24)
    {
        float f_3 = float(v_0[3U]);
        partial_1 = partial_1 + f_3 * f_3;
    }
    if(_S25)
    {
        float f_4 = float(v_0[4U]);
        partial_1 = partial_1 + f_4 * f_4;
    }
    if(_S26)
    {
        float f_5 = float(v_0[5U]);
        partial_1 = partial_1 + f_5 * f_5;
    }
    if(_S27)
    {
        float f_6 = float(v_0[6U]);
        partial_1 = partial_1 + f_6 * f_6;
    }
    if(_S28)
    {
        float f_7 = float(v_0[7U]);
        partial_1 = partial_1 + f_7 * f_7;
    }
    if(_S29)
    {
        float f_8 = float(v_0[8U]);
        partial_1 = partial_1 + f_8 * f_8;
    }
    if(_S30)
    {
        float f_9 = float(v_0[9U]);
        partial_1 = partial_1 + f_9 * f_9;
    }
    if(_S31)
    {
        float f_10 = float(v_0[10U]);
        partial_1 = partial_1 + f_10 * f_10;
    }
    if(_S32)
    {
        float f_11 = float(v_0[11U]);
        partial_1 = partial_1 + f_11 * f_11;
    }
    if(_S33)
    {
        float f_12 = float(v_0[12U]);
        partial_1 = partial_1 + f_12 * f_12;
    }
    if(_S34)
    {
        float f_13 = float(v_0[13U]);
        partial_1 = partial_1 + f_13 * f_13;
    }
    if(_S35)
    {
        float f_14 = float(v_0[14U]);
        partial_1 = partial_1 + f_14 * f_14;
    }
    if(_S36)
    {
        float f_15 = float(v_0[15U]);
        partial_1 = partial_1 + f_15 * f_15;
    }
    float _S37 = treeSum_0(t_1, partial_1, &kernelContext_1);
    bool _S38 = REPRODUCIBLE_MATH_0 != 0U;
    float mean_0;
    if(_S38)
    {
        mean_0 = _S37 * (&kernelContext_1)->p_0->invN_0;
    }
    else
    {
        mean_0 = _S37 / float(n_1);
    }
    if(_S38)
    {
        partial_1 = fixedRsqrt_0(mean_0 + (&kernelContext_1)->p_0->eps_0);
    }
    else
    {
        partial_1 = rsqrt(mean_0 + (&kernelContext_1)->p_0->eps_0);
    }
    if(_S21)
    {
        *((&kernelContext_1)->y_0+(_S20 + t_1)) = half(float(v_0[0U]) * partial_1 * wv_0[0U]);
    }
    if(_S22)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_0)) = half(float(v_0[1U]) * partial_1 * wv_0[1U]);
    }
    if(_S23)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_1)) = half(float(v_0[2U]) * partial_1 * wv_0[2U]);
    }
    if(_S24)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_2)) = half(float(v_0[3U]) * partial_1 * wv_0[3U]);
    }
    if(_S25)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_3)) = half(float(v_0[4U]) * partial_1 * wv_0[4U]);
    }
    if(_S26)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_4)) = half(float(v_0[5U]) * partial_1 * wv_0[5U]);
    }
    if(_S27)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_5)) = half(float(v_0[6U]) * partial_1 * wv_0[6U]);
    }
    if(_S28)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_6)) = half(float(v_0[7U]) * partial_1 * wv_0[7U]);
    }
    if(_S29)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_7)) = half(float(v_0[8U]) * partial_1 * wv_0[8U]);
    }
    if(_S30)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_8)) = half(float(v_0[9U]) * partial_1 * wv_0[9U]);
    }
    if(_S31)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_9)) = half(float(v_0[10U]) * partial_1 * wv_0[10U]);
    }
    if(_S32)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_10)) = half(float(v_0[11U]) * partial_1 * wv_0[11U]);
    }
    if(_S33)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_11)) = half(float(v_0[12U]) * partial_1 * wv_0[12U]);
    }
    if(_S34)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_12)) = half(float(v_0[13U]) * partial_1 * wv_0[13U]);
    }
    if(_S35)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_13)) = half(float(v_0[14U]) * partial_1 * wv_0[14U]);
    }
    if(_S36)
    {
        *((&kernelContext_1)->y_0+(_S20 + j_14)) = half(float(v_0[15U]) * partial_1 * wv_0[15U]);
    }
    return;
}

