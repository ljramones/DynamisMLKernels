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

uint decode2WindowStart_0(const Decode2Params_0 constant* p_1, uint n_0)
{
    uint _S1 = p_1->window_0;
    bool _S2;
    if((p_1->window_0) == 0U)
    {
        _S2 = true;
    }
    else
    {
        _S2 = n_0 <= _S1;
    }
    uint _S3;
    if(_S2)
    {
        _S3 = 0U;
    }
    else
    {
        _S3 = n_0 - _S1;
    }
    return _S3;
}

float attnLo_0(uint w_0)
{
    return (as_type<half>((ushort)((w_0 & 65535U))));
}

float attnHi_0(uint w_1)
{
    return (as_type<half>((ushort)((w_1 >> 16U))));
}

float4 h4_0(uint2 w_2)
{
    uint _S4 = w_2.x;
    uint _S5 = w_2.y;
    return float4(attnLo_0(_S4), attnHi_0(_S4), attnLo_0(_S5), attnHi_0(_S5));
}

constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S6;
    if(a_0 == 0.0)
    {
        _S6 = b_0 == 0.0;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        _S6 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        return b_0;
    }
    float _S7;
    if(a_0 >= b_0)
    {
        _S7 = a_0;
    }
    else
    {
        _S7 = b_0;
    }
    return _S7;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S8;
    if(a_1 == 0.0)
    {
        _S8 = b_1 == 0.0;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        _S8 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        return b_1;
    }
    float _S9;
    if(a_1 <= b_1)
    {
        _S9 = a_1;
    }
    else
    {
        _S9 = b_1;
    }
    return _S9;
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

float attentionExp_0(float x_1)
{
    float _S10;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S10 = reproducibleExp_0(x_1);
    }
    else
    {
        _S10 = exp(x_1);
    }
    return _S10;
}

float decodeExp_0(float x_2)
{
    float _S11;
    if(x_2 < -70.0)
    {
        _S11 = 0.0;
    }
    else
    {
        _S11 = attentionExp_0(x_2);
    }
    return _S11;
}

float bfly32_0(float x_3, uint lane_0)
{
    float _S12 = (simd_shuffle((x_3), ushort((int(lane_0 ^ 16U)))));
    float _S13 = x_3 + _S12;
    float _S14 = (simd_shuffle((_S13), ushort((int(lane_0 ^ 8U)))));
    float _S15 = _S13 + _S14;
    float _S16 = (simd_shuffle((_S15), ushort((int(lane_0 ^ 4U)))));
    float _S17 = _S15 + _S16;
    float _S18 = (simd_shuffle((_S17), ushort((int(lane_0 ^ 2U)))));
    float _S19 = _S17 + _S18;
    float _S20 = (simd_shuffle((_S19), ushort((int(lane_0 ^ 1U)))));
    return _S19 + _S20;
}

struct KernelContext_0
{
    Decode2Params_0 constant* p_2;
    uint2 device* q_0;
    uint device* table_0;
    uint2 device* k_1;
    uint2 device* v_0;
    float device* partials_0;
    array<float, int(4)> threadgroup* sM_0;
    array<float, int(4)> threadgroup* sS_0;
    array<array<float, int(256)>, int(4)> threadgroup* sO_0;
};

[[kernel]] void attn_decode3_256_4(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_3 [[buffer(5)]], uint2 device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint2 device* k_2 [[buffer(1)]], uint2 device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    bool _S21;
    float sj_0;
    float sj_1;
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_2 = p_3;
    (&kernelContext_0)->q_0 = q_1;
    (&kernelContext_0)->table_0 = table_1;
    (&kernelContext_0)->k_1 = k_2;
    (&kernelContext_0)->v_0 = v_1;
    (&kernelContext_0)->partials_0 = partials_1;
    threadgroup array<float, int(4)> sM_1;
    (&kernelContext_0)->sM_0 = &sM_1;
    threadgroup array<float, int(4)> sS_1;
    (&kernelContext_0)->sS_0 = &sS_1;
    threadgroup array<array<float, int(256)>, int(4)> sO_1;
    (&kernelContext_0)->sO_0 = &sO_1;
    uint tid_0 = local_0.x;
    uint lane_1 = tid_0 % 32U;
    uint sg_0 = tid_0 / 32U;
    uint iwg_0 = group_0.x;
    uint head_0 = group_0.y;
    uint row_1 = p_3->rowFirst_0 + group_0.z;
    uint _S22 = p_3->heads_0 / p_3->kvHeads_0;
    uint _S23 = head_0 / _S22;
    uint _S24 = decode2Keys_0((&kernelContext_0)->p_2, row_1);
    uint _S25 = decode2WindowStart_0((&kernelContext_0)->p_2, _S24);
    uint h_0 = lane_1 / 16U;
    uint _S26 = lane_1 % 16U;
    float _S27 = (as_type<float>((4286578688U)));
    thread array<float4, int(4)> qb_0;
    qb_0[0U] = h4_0(*((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_2->queries_0 + row_1) * 64U + _S26)));
    qb_0[1U] = h4_0(*((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_2->queries_0 + row_1) * 64U + 16U + _S26)));
    qb_0[2U] = h4_0(*((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_2->queries_0 + row_1) * 64U + 32U + _S26)));
    qb_0[3U] = h4_0(*((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_2->queries_0 + row_1) * 64U + 48U + _S26)));
    float _S28 = (as_type<float>((4278190079U)));
    thread array<float4, int(4)> O_0;
    float4 _S29 = float4(0.0, 0.0, 0.0, 0.0);
    O_0[0U] = _S29;
    O_0[1U] = _S29;
    O_0[2U] = _S29;
    O_0[3U] = _S29;
    uint _S30 = (_S24 + 32U - 1U) / 32U;
    uint c_1 = iwg_0 * 4U + sg_0;
    float M_0 = _S28;
    float S_0 = 0.0;
    for(;;)
    {
        if(c_1 < _S30)
        {
        }
        else
        {
            break;
        }
        uint base_0 = c_1 * 32U;
        uint _S31 = max(base_0, _S25);
        uint _S32 = min(base_0 + 32U, _S24);
        if(_S31 >= _S32)
        {
            c_1 = c_1 + 128U;
            continue;
        }
        uint _S33 = base_0 / (&kernelContext_0)->p_2->pageSize_0;
        uint _S34 = (*((&kernelContext_0)->table_0+_S33) * p_3->kvHeads_0 + _S23) * (&kernelContext_0)->p_2->pageSize_0;
        uint _S35 = base_0 % (&kernelContext_0)->p_2->pageSize_0;
        uint _S36 = (_S34 + _S35) * 64U;
        uint _S37 = _S24 - 1U - base_0;
        uint _S38 = _S36 + min(h_0, _S37) * 64U;
        float4 kb_0 = h4_0(*((&kernelContext_0)->k_1+(_S38 + _S26)));
        float4 kb_1 = h4_0(*((&kernelContext_0)->k_1+(_S38 + 16U + _S26)));
        float4 kb_2 = h4_0(*((&kernelContext_0)->k_1+(_S38 + 32U + _S26)));
        float4 kb_3 = h4_0(*((&kernelContext_0)->k_1+(_S38 + 48U + _S26)));
        float a_2 = fma(kb_3.w, qb_0[3U].w, fma(kb_3.z, qb_0[3U].z, fma(kb_3.y, qb_0[3U].y, fma(kb_3.x, qb_0[3U].x, fma(kb_2.w, qb_0[2U].w, fma(kb_2.z, qb_0[2U].z, fma(kb_2.y, qb_0[2U].y, fma(kb_2.x, qb_0[2U].x, fma(kb_1.w, qb_0[1U].w, fma(kb_1.z, qb_0[1U].z, fma(kb_1.y, qb_0[1U].y, fma(kb_1.x, qb_0[1U].x, fma(kb_0.w, qb_0[0U].w, fma(kb_0.z, qb_0[0U].z, fma(kb_0.y, qb_0[0U].y, fma(kb_0.x, qb_0[0U].x, 0.0))))))))))))))));
        int _S39 = int((lane_1 + 8U) & 31U);
        float _S40 = (simd_shuffle((a_2), ushort((_S39))));
        float a_3 = a_2 + _S40;
        int _S41 = int((lane_1 + 4U) & 31U);
        float _S42 = (simd_shuffle((a_3), ushort((_S41))));
        float a_4 = a_3 + _S42;
        int _S43 = int((lane_1 + 2U) & 31U);
        float _S44 = (simd_shuffle((a_4), ushort((_S43))));
        float a_5 = a_4 + _S44;
        int _S45 = int((lane_1 + 1U) & 31U);
        float _S46 = (simd_shuffle((a_5), ushort((_S45))));
        float a_6 = a_5 + _S46;
        float even_0 = (simd_shuffle((a_6), ushort((int(0)))));
        float odd_0 = (simd_shuffle((a_6), ushort((int(16)))));
        if(lane_1 == 0U)
        {
            sj_1 = even_0;
        }
        else
        {
            sj_1 = _S27;
        }
        if(lane_1 == 1U)
        {
            sj_0 = odd_0;
        }
        else
        {
            sj_0 = sj_1;
        }
        uint _S47 = 2U + h_0;
        uint _S48 = _S36 + min(_S47, _S37) * 64U;
        float4 kb_4 = h4_0(*((&kernelContext_0)->k_1+(_S48 + _S26)));
        float4 kb_5 = h4_0(*((&kernelContext_0)->k_1+(_S48 + 16U + _S26)));
        float4 kb_6 = h4_0(*((&kernelContext_0)->k_1+(_S48 + 32U + _S26)));
        float4 kb_7 = h4_0(*((&kernelContext_0)->k_1+(_S48 + 48U + _S26)));
        float a_7 = fma(kb_7.w, qb_0[3U].w, fma(kb_7.z, qb_0[3U].z, fma(kb_7.y, qb_0[3U].y, fma(kb_7.x, qb_0[3U].x, fma(kb_6.w, qb_0[2U].w, fma(kb_6.z, qb_0[2U].z, fma(kb_6.y, qb_0[2U].y, fma(kb_6.x, qb_0[2U].x, fma(kb_5.w, qb_0[1U].w, fma(kb_5.z, qb_0[1U].z, fma(kb_5.y, qb_0[1U].y, fma(kb_5.x, qb_0[1U].x, fma(kb_4.w, qb_0[0U].w, fma(kb_4.z, qb_0[0U].z, fma(kb_4.y, qb_0[0U].y, fma(kb_4.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S49 = (simd_shuffle((a_7), ushort((_S39))));
        float a_8 = a_7 + _S49;
        float _S50 = (simd_shuffle((a_8), ushort((_S41))));
        float a_9 = a_8 + _S50;
        float _S51 = (simd_shuffle((a_9), ushort((_S43))));
        float a_10 = a_9 + _S51;
        float _S52 = (simd_shuffle((a_10), ushort((_S45))));
        float a_11 = a_10 + _S52;
        float even_1 = (simd_shuffle((a_11), ushort((int(0)))));
        float odd_1 = (simd_shuffle((a_11), ushort((int(16)))));
        float sj_2;
        if(lane_1 == 2U)
        {
            sj_2 = even_1;
        }
        else
        {
            sj_2 = sj_0;
        }
        float sj_3;
        if(lane_1 == 3U)
        {
            sj_3 = odd_1;
        }
        else
        {
            sj_3 = sj_2;
        }
        uint _S53 = 4U + h_0;
        uint _S54 = _S36 + min(_S53, _S37) * 64U;
        float4 kb_8 = h4_0(*((&kernelContext_0)->k_1+(_S54 + _S26)));
        float4 kb_9 = h4_0(*((&kernelContext_0)->k_1+(_S54 + 16U + _S26)));
        float4 kb_10 = h4_0(*((&kernelContext_0)->k_1+(_S54 + 32U + _S26)));
        float4 kb_11 = h4_0(*((&kernelContext_0)->k_1+(_S54 + 48U + _S26)));
        float a_12 = fma(kb_11.w, qb_0[3U].w, fma(kb_11.z, qb_0[3U].z, fma(kb_11.y, qb_0[3U].y, fma(kb_11.x, qb_0[3U].x, fma(kb_10.w, qb_0[2U].w, fma(kb_10.z, qb_0[2U].z, fma(kb_10.y, qb_0[2U].y, fma(kb_10.x, qb_0[2U].x, fma(kb_9.w, qb_0[1U].w, fma(kb_9.z, qb_0[1U].z, fma(kb_9.y, qb_0[1U].y, fma(kb_9.x, qb_0[1U].x, fma(kb_8.w, qb_0[0U].w, fma(kb_8.z, qb_0[0U].z, fma(kb_8.y, qb_0[0U].y, fma(kb_8.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S55 = (simd_shuffle((a_12), ushort((_S39))));
        float a_13 = a_12 + _S55;
        float _S56 = (simd_shuffle((a_13), ushort((_S41))));
        float a_14 = a_13 + _S56;
        float _S57 = (simd_shuffle((a_14), ushort((_S43))));
        float a_15 = a_14 + _S57;
        float _S58 = (simd_shuffle((a_15), ushort((_S45))));
        float a_16 = a_15 + _S58;
        float even_2 = (simd_shuffle((a_16), ushort((int(0)))));
        float odd_2 = (simd_shuffle((a_16), ushort((int(16)))));
        float sj_4;
        if(lane_1 == 4U)
        {
            sj_4 = even_2;
        }
        else
        {
            sj_4 = sj_3;
        }
        float sj_5;
        if(lane_1 == 5U)
        {
            sj_5 = odd_2;
        }
        else
        {
            sj_5 = sj_4;
        }
        uint _S59 = 6U + h_0;
        uint _S60 = _S36 + min(_S59, _S37) * 64U;
        float4 kb_12 = h4_0(*((&kernelContext_0)->k_1+(_S60 + _S26)));
        float4 kb_13 = h4_0(*((&kernelContext_0)->k_1+(_S60 + 16U + _S26)));
        float4 kb_14 = h4_0(*((&kernelContext_0)->k_1+(_S60 + 32U + _S26)));
        float4 kb_15 = h4_0(*((&kernelContext_0)->k_1+(_S60 + 48U + _S26)));
        float a_17 = fma(kb_15.w, qb_0[3U].w, fma(kb_15.z, qb_0[3U].z, fma(kb_15.y, qb_0[3U].y, fma(kb_15.x, qb_0[3U].x, fma(kb_14.w, qb_0[2U].w, fma(kb_14.z, qb_0[2U].z, fma(kb_14.y, qb_0[2U].y, fma(kb_14.x, qb_0[2U].x, fma(kb_13.w, qb_0[1U].w, fma(kb_13.z, qb_0[1U].z, fma(kb_13.y, qb_0[1U].y, fma(kb_13.x, qb_0[1U].x, fma(kb_12.w, qb_0[0U].w, fma(kb_12.z, qb_0[0U].z, fma(kb_12.y, qb_0[0U].y, fma(kb_12.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S61 = (simd_shuffle((a_17), ushort((_S39))));
        float a_18 = a_17 + _S61;
        float _S62 = (simd_shuffle((a_18), ushort((_S41))));
        float a_19 = a_18 + _S62;
        float _S63 = (simd_shuffle((a_19), ushort((_S43))));
        float a_20 = a_19 + _S63;
        float _S64 = (simd_shuffle((a_20), ushort((_S45))));
        float a_21 = a_20 + _S64;
        float even_3 = (simd_shuffle((a_21), ushort((int(0)))));
        float odd_3 = (simd_shuffle((a_21), ushort((int(16)))));
        float sj_6;
        if(lane_1 == 6U)
        {
            sj_6 = even_3;
        }
        else
        {
            sj_6 = sj_5;
        }
        float sj_7;
        if(lane_1 == 7U)
        {
            sj_7 = odd_3;
        }
        else
        {
            sj_7 = sj_6;
        }
        uint _S65 = 8U + h_0;
        uint _S66 = _S36 + min(_S65, _S37) * 64U;
        float4 kb_16 = h4_0(*((&kernelContext_0)->k_1+(_S66 + _S26)));
        float4 kb_17 = h4_0(*((&kernelContext_0)->k_1+(_S66 + 16U + _S26)));
        float4 kb_18 = h4_0(*((&kernelContext_0)->k_1+(_S66 + 32U + _S26)));
        float4 kb_19 = h4_0(*((&kernelContext_0)->k_1+(_S66 + 48U + _S26)));
        float a_22 = fma(kb_19.w, qb_0[3U].w, fma(kb_19.z, qb_0[3U].z, fma(kb_19.y, qb_0[3U].y, fma(kb_19.x, qb_0[3U].x, fma(kb_18.w, qb_0[2U].w, fma(kb_18.z, qb_0[2U].z, fma(kb_18.y, qb_0[2U].y, fma(kb_18.x, qb_0[2U].x, fma(kb_17.w, qb_0[1U].w, fma(kb_17.z, qb_0[1U].z, fma(kb_17.y, qb_0[1U].y, fma(kb_17.x, qb_0[1U].x, fma(kb_16.w, qb_0[0U].w, fma(kb_16.z, qb_0[0U].z, fma(kb_16.y, qb_0[0U].y, fma(kb_16.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S67 = (simd_shuffle((a_22), ushort((_S39))));
        float a_23 = a_22 + _S67;
        float _S68 = (simd_shuffle((a_23), ushort((_S41))));
        float a_24 = a_23 + _S68;
        float _S69 = (simd_shuffle((a_24), ushort((_S43))));
        float a_25 = a_24 + _S69;
        float _S70 = (simd_shuffle((a_25), ushort((_S45))));
        float a_26 = a_25 + _S70;
        float even_4 = (simd_shuffle((a_26), ushort((int(0)))));
        float odd_4 = (simd_shuffle((a_26), ushort((int(16)))));
        float sj_8;
        if(lane_1 == 8U)
        {
            sj_8 = even_4;
        }
        else
        {
            sj_8 = sj_7;
        }
        float sj_9;
        if(lane_1 == 9U)
        {
            sj_9 = odd_4;
        }
        else
        {
            sj_9 = sj_8;
        }
        uint _S71 = 10U + h_0;
        uint _S72 = _S36 + min(_S71, _S37) * 64U;
        float4 kb_20 = h4_0(*((&kernelContext_0)->k_1+(_S72 + _S26)));
        float4 kb_21 = h4_0(*((&kernelContext_0)->k_1+(_S72 + 16U + _S26)));
        float4 kb_22 = h4_0(*((&kernelContext_0)->k_1+(_S72 + 32U + _S26)));
        float4 kb_23 = h4_0(*((&kernelContext_0)->k_1+(_S72 + 48U + _S26)));
        float a_27 = fma(kb_23.w, qb_0[3U].w, fma(kb_23.z, qb_0[3U].z, fma(kb_23.y, qb_0[3U].y, fma(kb_23.x, qb_0[3U].x, fma(kb_22.w, qb_0[2U].w, fma(kb_22.z, qb_0[2U].z, fma(kb_22.y, qb_0[2U].y, fma(kb_22.x, qb_0[2U].x, fma(kb_21.w, qb_0[1U].w, fma(kb_21.z, qb_0[1U].z, fma(kb_21.y, qb_0[1U].y, fma(kb_21.x, qb_0[1U].x, fma(kb_20.w, qb_0[0U].w, fma(kb_20.z, qb_0[0U].z, fma(kb_20.y, qb_0[0U].y, fma(kb_20.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S73 = (simd_shuffle((a_27), ushort((_S39))));
        float a_28 = a_27 + _S73;
        float _S74 = (simd_shuffle((a_28), ushort((_S41))));
        float a_29 = a_28 + _S74;
        float _S75 = (simd_shuffle((a_29), ushort((_S43))));
        float a_30 = a_29 + _S75;
        float _S76 = (simd_shuffle((a_30), ushort((_S45))));
        float a_31 = a_30 + _S76;
        float even_5 = (simd_shuffle((a_31), ushort((int(0)))));
        float odd_5 = (simd_shuffle((a_31), ushort((int(16)))));
        float sj_10;
        if(lane_1 == 10U)
        {
            sj_10 = even_5;
        }
        else
        {
            sj_10 = sj_9;
        }
        float sj_11;
        if(lane_1 == 11U)
        {
            sj_11 = odd_5;
        }
        else
        {
            sj_11 = sj_10;
        }
        uint _S77 = 12U + h_0;
        uint _S78 = _S36 + min(_S77, _S37) * 64U;
        float4 kb_24 = h4_0(*((&kernelContext_0)->k_1+(_S78 + _S26)));
        float4 kb_25 = h4_0(*((&kernelContext_0)->k_1+(_S78 + 16U + _S26)));
        float4 kb_26 = h4_0(*((&kernelContext_0)->k_1+(_S78 + 32U + _S26)));
        float4 kb_27 = h4_0(*((&kernelContext_0)->k_1+(_S78 + 48U + _S26)));
        float a_32 = fma(kb_27.w, qb_0[3U].w, fma(kb_27.z, qb_0[3U].z, fma(kb_27.y, qb_0[3U].y, fma(kb_27.x, qb_0[3U].x, fma(kb_26.w, qb_0[2U].w, fma(kb_26.z, qb_0[2U].z, fma(kb_26.y, qb_0[2U].y, fma(kb_26.x, qb_0[2U].x, fma(kb_25.w, qb_0[1U].w, fma(kb_25.z, qb_0[1U].z, fma(kb_25.y, qb_0[1U].y, fma(kb_25.x, qb_0[1U].x, fma(kb_24.w, qb_0[0U].w, fma(kb_24.z, qb_0[0U].z, fma(kb_24.y, qb_0[0U].y, fma(kb_24.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S79 = (simd_shuffle((a_32), ushort((_S39))));
        float a_33 = a_32 + _S79;
        float _S80 = (simd_shuffle((a_33), ushort((_S41))));
        float a_34 = a_33 + _S80;
        float _S81 = (simd_shuffle((a_34), ushort((_S43))));
        float a_35 = a_34 + _S81;
        float _S82 = (simd_shuffle((a_35), ushort((_S45))));
        float a_36 = a_35 + _S82;
        float even_6 = (simd_shuffle((a_36), ushort((int(0)))));
        float odd_6 = (simd_shuffle((a_36), ushort((int(16)))));
        float sj_12;
        if(lane_1 == 12U)
        {
            sj_12 = even_6;
        }
        else
        {
            sj_12 = sj_11;
        }
        float sj_13;
        if(lane_1 == 13U)
        {
            sj_13 = odd_6;
        }
        else
        {
            sj_13 = sj_12;
        }
        uint _S83 = 14U + h_0;
        uint _S84 = _S36 + min(_S83, _S37) * 64U;
        float4 kb_28 = h4_0(*((&kernelContext_0)->k_1+(_S84 + _S26)));
        float4 kb_29 = h4_0(*((&kernelContext_0)->k_1+(_S84 + 16U + _S26)));
        float4 kb_30 = h4_0(*((&kernelContext_0)->k_1+(_S84 + 32U + _S26)));
        float4 kb_31 = h4_0(*((&kernelContext_0)->k_1+(_S84 + 48U + _S26)));
        float a_37 = fma(kb_31.w, qb_0[3U].w, fma(kb_31.z, qb_0[3U].z, fma(kb_31.y, qb_0[3U].y, fma(kb_31.x, qb_0[3U].x, fma(kb_30.w, qb_0[2U].w, fma(kb_30.z, qb_0[2U].z, fma(kb_30.y, qb_0[2U].y, fma(kb_30.x, qb_0[2U].x, fma(kb_29.w, qb_0[1U].w, fma(kb_29.z, qb_0[1U].z, fma(kb_29.y, qb_0[1U].y, fma(kb_29.x, qb_0[1U].x, fma(kb_28.w, qb_0[0U].w, fma(kb_28.z, qb_0[0U].z, fma(kb_28.y, qb_0[0U].y, fma(kb_28.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S85 = (simd_shuffle((a_37), ushort((_S39))));
        float a_38 = a_37 + _S85;
        float _S86 = (simd_shuffle((a_38), ushort((_S41))));
        float a_39 = a_38 + _S86;
        float _S87 = (simd_shuffle((a_39), ushort((_S43))));
        float a_40 = a_39 + _S87;
        float _S88 = (simd_shuffle((a_40), ushort((_S45))));
        float a_41 = a_40 + _S88;
        float even_7 = (simd_shuffle((a_41), ushort((int(0)))));
        float odd_7 = (simd_shuffle((a_41), ushort((int(16)))));
        float sj_14;
        if(lane_1 == 14U)
        {
            sj_14 = even_7;
        }
        else
        {
            sj_14 = sj_13;
        }
        float sj_15;
        if(lane_1 == 15U)
        {
            sj_15 = odd_7;
        }
        else
        {
            sj_15 = sj_14;
        }
        uint _S89 = 16U + h_0;
        uint _S90 = _S36 + min(_S89, _S37) * 64U;
        float4 kb_32 = h4_0(*((&kernelContext_0)->k_1+(_S90 + _S26)));
        float4 kb_33 = h4_0(*((&kernelContext_0)->k_1+(_S90 + 16U + _S26)));
        float4 kb_34 = h4_0(*((&kernelContext_0)->k_1+(_S90 + 32U + _S26)));
        float4 kb_35 = h4_0(*((&kernelContext_0)->k_1+(_S90 + 48U + _S26)));
        float a_42 = fma(kb_35.w, qb_0[3U].w, fma(kb_35.z, qb_0[3U].z, fma(kb_35.y, qb_0[3U].y, fma(kb_35.x, qb_0[3U].x, fma(kb_34.w, qb_0[2U].w, fma(kb_34.z, qb_0[2U].z, fma(kb_34.y, qb_0[2U].y, fma(kb_34.x, qb_0[2U].x, fma(kb_33.w, qb_0[1U].w, fma(kb_33.z, qb_0[1U].z, fma(kb_33.y, qb_0[1U].y, fma(kb_33.x, qb_0[1U].x, fma(kb_32.w, qb_0[0U].w, fma(kb_32.z, qb_0[0U].z, fma(kb_32.y, qb_0[0U].y, fma(kb_32.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S91 = (simd_shuffle((a_42), ushort((_S39))));
        float a_43 = a_42 + _S91;
        float _S92 = (simd_shuffle((a_43), ushort((_S41))));
        float a_44 = a_43 + _S92;
        float _S93 = (simd_shuffle((a_44), ushort((_S43))));
        float a_45 = a_44 + _S93;
        float _S94 = (simd_shuffle((a_45), ushort((_S45))));
        float a_46 = a_45 + _S94;
        float even_8 = (simd_shuffle((a_46), ushort((int(0)))));
        float odd_8 = (simd_shuffle((a_46), ushort((int(16)))));
        float sj_16;
        if(lane_1 == 16U)
        {
            sj_16 = even_8;
        }
        else
        {
            sj_16 = sj_15;
        }
        float sj_17;
        if(lane_1 == 17U)
        {
            sj_17 = odd_8;
        }
        else
        {
            sj_17 = sj_16;
        }
        uint _S95 = 18U + h_0;
        uint _S96 = _S36 + min(_S95, _S37) * 64U;
        float4 kb_36 = h4_0(*((&kernelContext_0)->k_1+(_S96 + _S26)));
        float4 kb_37 = h4_0(*((&kernelContext_0)->k_1+(_S96 + 16U + _S26)));
        float4 kb_38 = h4_0(*((&kernelContext_0)->k_1+(_S96 + 32U + _S26)));
        float4 kb_39 = h4_0(*((&kernelContext_0)->k_1+(_S96 + 48U + _S26)));
        float a_47 = fma(kb_39.w, qb_0[3U].w, fma(kb_39.z, qb_0[3U].z, fma(kb_39.y, qb_0[3U].y, fma(kb_39.x, qb_0[3U].x, fma(kb_38.w, qb_0[2U].w, fma(kb_38.z, qb_0[2U].z, fma(kb_38.y, qb_0[2U].y, fma(kb_38.x, qb_0[2U].x, fma(kb_37.w, qb_0[1U].w, fma(kb_37.z, qb_0[1U].z, fma(kb_37.y, qb_0[1U].y, fma(kb_37.x, qb_0[1U].x, fma(kb_36.w, qb_0[0U].w, fma(kb_36.z, qb_0[0U].z, fma(kb_36.y, qb_0[0U].y, fma(kb_36.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S97 = (simd_shuffle((a_47), ushort((_S39))));
        float a_48 = a_47 + _S97;
        float _S98 = (simd_shuffle((a_48), ushort((_S41))));
        float a_49 = a_48 + _S98;
        float _S99 = (simd_shuffle((a_49), ushort((_S43))));
        float a_50 = a_49 + _S99;
        float _S100 = (simd_shuffle((a_50), ushort((_S45))));
        float a_51 = a_50 + _S100;
        float even_9 = (simd_shuffle((a_51), ushort((int(0)))));
        float odd_9 = (simd_shuffle((a_51), ushort((int(16)))));
        float sj_18;
        if(lane_1 == 18U)
        {
            sj_18 = even_9;
        }
        else
        {
            sj_18 = sj_17;
        }
        float sj_19;
        if(lane_1 == 19U)
        {
            sj_19 = odd_9;
        }
        else
        {
            sj_19 = sj_18;
        }
        uint _S101 = 20U + h_0;
        uint _S102 = _S36 + min(_S101, _S37) * 64U;
        float4 kb_40 = h4_0(*((&kernelContext_0)->k_1+(_S102 + _S26)));
        float4 kb_41 = h4_0(*((&kernelContext_0)->k_1+(_S102 + 16U + _S26)));
        float4 kb_42 = h4_0(*((&kernelContext_0)->k_1+(_S102 + 32U + _S26)));
        float4 kb_43 = h4_0(*((&kernelContext_0)->k_1+(_S102 + 48U + _S26)));
        float a_52 = fma(kb_43.w, qb_0[3U].w, fma(kb_43.z, qb_0[3U].z, fma(kb_43.y, qb_0[3U].y, fma(kb_43.x, qb_0[3U].x, fma(kb_42.w, qb_0[2U].w, fma(kb_42.z, qb_0[2U].z, fma(kb_42.y, qb_0[2U].y, fma(kb_42.x, qb_0[2U].x, fma(kb_41.w, qb_0[1U].w, fma(kb_41.z, qb_0[1U].z, fma(kb_41.y, qb_0[1U].y, fma(kb_41.x, qb_0[1U].x, fma(kb_40.w, qb_0[0U].w, fma(kb_40.z, qb_0[0U].z, fma(kb_40.y, qb_0[0U].y, fma(kb_40.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S103 = (simd_shuffle((a_52), ushort((_S39))));
        float a_53 = a_52 + _S103;
        float _S104 = (simd_shuffle((a_53), ushort((_S41))));
        float a_54 = a_53 + _S104;
        float _S105 = (simd_shuffle((a_54), ushort((_S43))));
        float a_55 = a_54 + _S105;
        float _S106 = (simd_shuffle((a_55), ushort((_S45))));
        float a_56 = a_55 + _S106;
        float even_10 = (simd_shuffle((a_56), ushort((int(0)))));
        float odd_10 = (simd_shuffle((a_56), ushort((int(16)))));
        float sj_20;
        if(lane_1 == 20U)
        {
            sj_20 = even_10;
        }
        else
        {
            sj_20 = sj_19;
        }
        float sj_21;
        if(lane_1 == 21U)
        {
            sj_21 = odd_10;
        }
        else
        {
            sj_21 = sj_20;
        }
        uint _S107 = 22U + h_0;
        uint _S108 = _S36 + min(_S107, _S37) * 64U;
        float4 kb_44 = h4_0(*((&kernelContext_0)->k_1+(_S108 + _S26)));
        float4 kb_45 = h4_0(*((&kernelContext_0)->k_1+(_S108 + 16U + _S26)));
        float4 kb_46 = h4_0(*((&kernelContext_0)->k_1+(_S108 + 32U + _S26)));
        float4 kb_47 = h4_0(*((&kernelContext_0)->k_1+(_S108 + 48U + _S26)));
        float a_57 = fma(kb_47.w, qb_0[3U].w, fma(kb_47.z, qb_0[3U].z, fma(kb_47.y, qb_0[3U].y, fma(kb_47.x, qb_0[3U].x, fma(kb_46.w, qb_0[2U].w, fma(kb_46.z, qb_0[2U].z, fma(kb_46.y, qb_0[2U].y, fma(kb_46.x, qb_0[2U].x, fma(kb_45.w, qb_0[1U].w, fma(kb_45.z, qb_0[1U].z, fma(kb_45.y, qb_0[1U].y, fma(kb_45.x, qb_0[1U].x, fma(kb_44.w, qb_0[0U].w, fma(kb_44.z, qb_0[0U].z, fma(kb_44.y, qb_0[0U].y, fma(kb_44.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S109 = (simd_shuffle((a_57), ushort((_S39))));
        float a_58 = a_57 + _S109;
        float _S110 = (simd_shuffle((a_58), ushort((_S41))));
        float a_59 = a_58 + _S110;
        float _S111 = (simd_shuffle((a_59), ushort((_S43))));
        float a_60 = a_59 + _S111;
        float _S112 = (simd_shuffle((a_60), ushort((_S45))));
        float a_61 = a_60 + _S112;
        float even_11 = (simd_shuffle((a_61), ushort((int(0)))));
        float odd_11 = (simd_shuffle((a_61), ushort((int(16)))));
        float sj_22;
        if(lane_1 == 22U)
        {
            sj_22 = even_11;
        }
        else
        {
            sj_22 = sj_21;
        }
        float sj_23;
        if(lane_1 == 23U)
        {
            sj_23 = odd_11;
        }
        else
        {
            sj_23 = sj_22;
        }
        uint _S113 = 24U + h_0;
        uint _S114 = _S36 + min(_S113, _S37) * 64U;
        float4 kb_48 = h4_0(*((&kernelContext_0)->k_1+(_S114 + _S26)));
        float4 kb_49 = h4_0(*((&kernelContext_0)->k_1+(_S114 + 16U + _S26)));
        float4 kb_50 = h4_0(*((&kernelContext_0)->k_1+(_S114 + 32U + _S26)));
        float4 kb_51 = h4_0(*((&kernelContext_0)->k_1+(_S114 + 48U + _S26)));
        float a_62 = fma(kb_51.w, qb_0[3U].w, fma(kb_51.z, qb_0[3U].z, fma(kb_51.y, qb_0[3U].y, fma(kb_51.x, qb_0[3U].x, fma(kb_50.w, qb_0[2U].w, fma(kb_50.z, qb_0[2U].z, fma(kb_50.y, qb_0[2U].y, fma(kb_50.x, qb_0[2U].x, fma(kb_49.w, qb_0[1U].w, fma(kb_49.z, qb_0[1U].z, fma(kb_49.y, qb_0[1U].y, fma(kb_49.x, qb_0[1U].x, fma(kb_48.w, qb_0[0U].w, fma(kb_48.z, qb_0[0U].z, fma(kb_48.y, qb_0[0U].y, fma(kb_48.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S115 = (simd_shuffle((a_62), ushort((_S39))));
        float a_63 = a_62 + _S115;
        float _S116 = (simd_shuffle((a_63), ushort((_S41))));
        float a_64 = a_63 + _S116;
        float _S117 = (simd_shuffle((a_64), ushort((_S43))));
        float a_65 = a_64 + _S117;
        float _S118 = (simd_shuffle((a_65), ushort((_S45))));
        float a_66 = a_65 + _S118;
        float even_12 = (simd_shuffle((a_66), ushort((int(0)))));
        float odd_12 = (simd_shuffle((a_66), ushort((int(16)))));
        float sj_24;
        if(lane_1 == 24U)
        {
            sj_24 = even_12;
        }
        else
        {
            sj_24 = sj_23;
        }
        float sj_25;
        if(lane_1 == 25U)
        {
            sj_25 = odd_12;
        }
        else
        {
            sj_25 = sj_24;
        }
        uint _S119 = 26U + h_0;
        uint _S120 = _S36 + min(_S119, _S37) * 64U;
        float4 kb_52 = h4_0(*((&kernelContext_0)->k_1+(_S120 + _S26)));
        float4 kb_53 = h4_0(*((&kernelContext_0)->k_1+(_S120 + 16U + _S26)));
        float4 kb_54 = h4_0(*((&kernelContext_0)->k_1+(_S120 + 32U + _S26)));
        float4 kb_55 = h4_0(*((&kernelContext_0)->k_1+(_S120 + 48U + _S26)));
        float a_67 = fma(kb_55.w, qb_0[3U].w, fma(kb_55.z, qb_0[3U].z, fma(kb_55.y, qb_0[3U].y, fma(kb_55.x, qb_0[3U].x, fma(kb_54.w, qb_0[2U].w, fma(kb_54.z, qb_0[2U].z, fma(kb_54.y, qb_0[2U].y, fma(kb_54.x, qb_0[2U].x, fma(kb_53.w, qb_0[1U].w, fma(kb_53.z, qb_0[1U].z, fma(kb_53.y, qb_0[1U].y, fma(kb_53.x, qb_0[1U].x, fma(kb_52.w, qb_0[0U].w, fma(kb_52.z, qb_0[0U].z, fma(kb_52.y, qb_0[0U].y, fma(kb_52.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S121 = (simd_shuffle((a_67), ushort((_S39))));
        float a_68 = a_67 + _S121;
        float _S122 = (simd_shuffle((a_68), ushort((_S41))));
        float a_69 = a_68 + _S122;
        float _S123 = (simd_shuffle((a_69), ushort((_S43))));
        float a_70 = a_69 + _S123;
        float _S124 = (simd_shuffle((a_70), ushort((_S45))));
        float a_71 = a_70 + _S124;
        float even_13 = (simd_shuffle((a_71), ushort((int(0)))));
        float odd_13 = (simd_shuffle((a_71), ushort((int(16)))));
        float sj_26;
        if(lane_1 == 26U)
        {
            sj_26 = even_13;
        }
        else
        {
            sj_26 = sj_25;
        }
        float sj_27;
        if(lane_1 == 27U)
        {
            sj_27 = odd_13;
        }
        else
        {
            sj_27 = sj_26;
        }
        uint _S125 = 28U + h_0;
        uint _S126 = _S36 + min(_S125, _S37) * 64U;
        float4 kb_56 = h4_0(*((&kernelContext_0)->k_1+(_S126 + _S26)));
        float4 kb_57 = h4_0(*((&kernelContext_0)->k_1+(_S126 + 16U + _S26)));
        float4 kb_58 = h4_0(*((&kernelContext_0)->k_1+(_S126 + 32U + _S26)));
        float4 kb_59 = h4_0(*((&kernelContext_0)->k_1+(_S126 + 48U + _S26)));
        float a_72 = fma(kb_59.w, qb_0[3U].w, fma(kb_59.z, qb_0[3U].z, fma(kb_59.y, qb_0[3U].y, fma(kb_59.x, qb_0[3U].x, fma(kb_58.w, qb_0[2U].w, fma(kb_58.z, qb_0[2U].z, fma(kb_58.y, qb_0[2U].y, fma(kb_58.x, qb_0[2U].x, fma(kb_57.w, qb_0[1U].w, fma(kb_57.z, qb_0[1U].z, fma(kb_57.y, qb_0[1U].y, fma(kb_57.x, qb_0[1U].x, fma(kb_56.w, qb_0[0U].w, fma(kb_56.z, qb_0[0U].z, fma(kb_56.y, qb_0[0U].y, fma(kb_56.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S127 = (simd_shuffle((a_72), ushort((_S39))));
        float a_73 = a_72 + _S127;
        float _S128 = (simd_shuffle((a_73), ushort((_S41))));
        float a_74 = a_73 + _S128;
        float _S129 = (simd_shuffle((a_74), ushort((_S43))));
        float a_75 = a_74 + _S129;
        float _S130 = (simd_shuffle((a_75), ushort((_S45))));
        float a_76 = a_75 + _S130;
        float even_14 = (simd_shuffle((a_76), ushort((int(0)))));
        float odd_14 = (simd_shuffle((a_76), ushort((int(16)))));
        float sj_28;
        if(lane_1 == 28U)
        {
            sj_28 = even_14;
        }
        else
        {
            sj_28 = sj_27;
        }
        float sj_29;
        if(lane_1 == 29U)
        {
            sj_29 = odd_14;
        }
        else
        {
            sj_29 = sj_28;
        }
        uint _S131 = 30U + h_0;
        uint _S132 = _S36 + min(_S131, _S37) * 64U;
        float4 kb_60 = h4_0(*((&kernelContext_0)->k_1+(_S132 + _S26)));
        float4 kb_61 = h4_0(*((&kernelContext_0)->k_1+(_S132 + 16U + _S26)));
        float4 kb_62 = h4_0(*((&kernelContext_0)->k_1+(_S132 + 32U + _S26)));
        float4 kb_63 = h4_0(*((&kernelContext_0)->k_1+(_S132 + 48U + _S26)));
        float a_77 = fma(kb_63.w, qb_0[3U].w, fma(kb_63.z, qb_0[3U].z, fma(kb_63.y, qb_0[3U].y, fma(kb_63.x, qb_0[3U].x, fma(kb_62.w, qb_0[2U].w, fma(kb_62.z, qb_0[2U].z, fma(kb_62.y, qb_0[2U].y, fma(kb_62.x, qb_0[2U].x, fma(kb_61.w, qb_0[1U].w, fma(kb_61.z, qb_0[1U].z, fma(kb_61.y, qb_0[1U].y, fma(kb_61.x, qb_0[1U].x, fma(kb_60.w, qb_0[0U].w, fma(kb_60.z, qb_0[0U].z, fma(kb_60.y, qb_0[0U].y, fma(kb_60.x, qb_0[0U].x, 0.0))))))))))))))));
        float _S133 = (simd_shuffle((a_77), ushort((_S39))));
        float a_78 = a_77 + _S133;
        float _S134 = (simd_shuffle((a_78), ushort((_S41))));
        float a_79 = a_78 + _S134;
        float _S135 = (simd_shuffle((a_79), ushort((_S43))));
        float a_80 = a_79 + _S135;
        float _S136 = (simd_shuffle((a_80), ushort((_S45))));
        float a_81 = a_80 + _S136;
        float even_15 = (simd_shuffle((a_81), ushort((int(0)))));
        float odd_15 = (simd_shuffle((a_81), ushort((int(16)))));
        float sj_30;
        if(lane_1 == 30U)
        {
            sj_30 = even_15;
        }
        else
        {
            sj_30 = sj_29;
        }
        float sj_31;
        if(lane_1 == 31U)
        {
            sj_31 = odd_15;
        }
        else
        {
            sj_31 = sj_30;
        }
        uint kj_0 = base_0 + lane_1;
        if(kj_0 >= _S31)
        {
            _S21 = kj_0 < _S32;
        }
        else
        {
            _S21 = false;
        }
        float s_0;
        if(_S21)
        {
            s_0 = fma(sj_31, (&kernelContext_0)->p_2->scale_0, 0.0);
        }
        else
        {
            s_0 = _S27;
        }
        float m1_0 = simd_max(max(M_0, s_0));
        float ms_0 = decodeExp_0(M_0 - m1_0);
        float pj_0 = decodeExp_0(s_0 - m1_0);
        float _S137 = S_0 * ms_0;
        float _S138 = bfly32_0(pj_0, lane_1);
        float _S139 = _S137 + _S138;
        float4 _S140 = float4(ms_0) ;
        O_0[0U] = O_0[0U] * _S140;
        O_0[1U] = O_0[1U] * _S140;
        O_0[2U] = O_0[2U] * _S140;
        O_0[3U] = O_0[3U] * _S140;
        thread array<float4, int(4)> acc_0;
        acc_0[0U] = _S29;
        acc_0[1U] = _S29;
        acc_0[2U] = _S29;
        acc_0[3U] = _S29;
        uint key_0 = base_0 + h_0;
        float _S141 = (simd_shuffle((pj_0), ushort((int(h_0)))));
        if(key_0 < _S24)
        {
            uint _S142 = _S36 + h_0 * 64U;
            float4 _S143 = float4(_S141, _S141, _S141, _S141);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S142 + _S26))), _S143, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S142 + 16U + _S26))), _S143, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S142 + 32U + _S26))), _S143, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S142 + 48U + _S26))), _S143, acc_0[3U]);
        }
        uint key_1 = base_0 + 2U + h_0;
        float _S144 = (simd_shuffle((pj_0), ushort((int(_S47)))));
        if(key_1 < _S24)
        {
            uint _S145 = _S36 + _S47 * 64U;
            float4 _S146 = float4(_S144, _S144, _S144, _S144);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S145 + _S26))), _S146, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S145 + 16U + _S26))), _S146, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S145 + 32U + _S26))), _S146, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S145 + 48U + _S26))), _S146, acc_0[3U]);
        }
        uint key_2 = base_0 + 4U + h_0;
        float _S147 = (simd_shuffle((pj_0), ushort((int(_S53)))));
        if(key_2 < _S24)
        {
            uint _S148 = _S36 + _S53 * 64U;
            float4 _S149 = float4(_S147, _S147, _S147, _S147);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S148 + _S26))), _S149, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S148 + 16U + _S26))), _S149, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S148 + 32U + _S26))), _S149, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S148 + 48U + _S26))), _S149, acc_0[3U]);
        }
        uint key_3 = base_0 + 6U + h_0;
        float _S150 = (simd_shuffle((pj_0), ushort((int(_S59)))));
        if(key_3 < _S24)
        {
            uint _S151 = _S36 + _S59 * 64U;
            float4 _S152 = float4(_S150, _S150, _S150, _S150);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S151 + _S26))), _S152, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S151 + 16U + _S26))), _S152, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S151 + 32U + _S26))), _S152, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S151 + 48U + _S26))), _S152, acc_0[3U]);
        }
        uint key_4 = base_0 + 8U + h_0;
        float _S153 = (simd_shuffle((pj_0), ushort((int(_S65)))));
        if(key_4 < _S24)
        {
            uint _S154 = _S36 + _S65 * 64U;
            float4 _S155 = float4(_S153, _S153, _S153, _S153);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S154 + _S26))), _S155, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S154 + 16U + _S26))), _S155, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S154 + 32U + _S26))), _S155, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S154 + 48U + _S26))), _S155, acc_0[3U]);
        }
        uint key_5 = base_0 + 10U + h_0;
        float _S156 = (simd_shuffle((pj_0), ushort((int(_S71)))));
        if(key_5 < _S24)
        {
            uint _S157 = _S36 + _S71 * 64U;
            float4 _S158 = float4(_S156, _S156, _S156, _S156);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S157 + _S26))), _S158, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S157 + 16U + _S26))), _S158, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S157 + 32U + _S26))), _S158, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S157 + 48U + _S26))), _S158, acc_0[3U]);
        }
        uint key_6 = base_0 + 12U + h_0;
        float _S159 = (simd_shuffle((pj_0), ushort((int(_S77)))));
        if(key_6 < _S24)
        {
            uint _S160 = _S36 + _S77 * 64U;
            float4 _S161 = float4(_S159, _S159, _S159, _S159);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S160 + _S26))), _S161, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S160 + 16U + _S26))), _S161, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S160 + 32U + _S26))), _S161, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S160 + 48U + _S26))), _S161, acc_0[3U]);
        }
        uint key_7 = base_0 + 14U + h_0;
        float _S162 = (simd_shuffle((pj_0), ushort((int(_S83)))));
        if(key_7 < _S24)
        {
            uint _S163 = _S36 + _S83 * 64U;
            float4 _S164 = float4(_S162, _S162, _S162, _S162);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S163 + _S26))), _S164, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S163 + 16U + _S26))), _S164, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S163 + 32U + _S26))), _S164, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S163 + 48U + _S26))), _S164, acc_0[3U]);
        }
        uint key_8 = base_0 + 16U + h_0;
        float _S165 = (simd_shuffle((pj_0), ushort((int(_S89)))));
        if(key_8 < _S24)
        {
            uint _S166 = _S36 + _S89 * 64U;
            float4 _S167 = float4(_S165, _S165, _S165, _S165);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S166 + _S26))), _S167, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S166 + 16U + _S26))), _S167, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S166 + 32U + _S26))), _S167, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S166 + 48U + _S26))), _S167, acc_0[3U]);
        }
        uint key_9 = base_0 + 18U + h_0;
        float _S168 = (simd_shuffle((pj_0), ushort((int(_S95)))));
        if(key_9 < _S24)
        {
            uint _S169 = _S36 + _S95 * 64U;
            float4 _S170 = float4(_S168, _S168, _S168, _S168);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S169 + _S26))), _S170, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S169 + 16U + _S26))), _S170, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S169 + 32U + _S26))), _S170, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S169 + 48U + _S26))), _S170, acc_0[3U]);
        }
        uint key_10 = base_0 + 20U + h_0;
        float _S171 = (simd_shuffle((pj_0), ushort((int(_S101)))));
        if(key_10 < _S24)
        {
            uint _S172 = _S36 + _S101 * 64U;
            float4 _S173 = float4(_S171, _S171, _S171, _S171);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S172 + _S26))), _S173, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S172 + 16U + _S26))), _S173, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S172 + 32U + _S26))), _S173, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S172 + 48U + _S26))), _S173, acc_0[3U]);
        }
        uint key_11 = base_0 + 22U + h_0;
        float _S174 = (simd_shuffle((pj_0), ushort((int(_S107)))));
        if(key_11 < _S24)
        {
            uint _S175 = _S36 + _S107 * 64U;
            float4 _S176 = float4(_S174, _S174, _S174, _S174);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S175 + _S26))), _S176, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S175 + 16U + _S26))), _S176, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S175 + 32U + _S26))), _S176, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S175 + 48U + _S26))), _S176, acc_0[3U]);
        }
        uint key_12 = base_0 + 24U + h_0;
        float _S177 = (simd_shuffle((pj_0), ushort((int(_S113)))));
        if(key_12 < _S24)
        {
            uint _S178 = _S36 + _S113 * 64U;
            float4 _S179 = float4(_S177, _S177, _S177, _S177);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S178 + _S26))), _S179, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S178 + 16U + _S26))), _S179, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S178 + 32U + _S26))), _S179, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S178 + 48U + _S26))), _S179, acc_0[3U]);
        }
        uint key_13 = base_0 + 26U + h_0;
        float _S180 = (simd_shuffle((pj_0), ushort((int(_S119)))));
        if(key_13 < _S24)
        {
            uint _S181 = _S36 + _S119 * 64U;
            float4 _S182 = float4(_S180, _S180, _S180, _S180);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S181 + _S26))), _S182, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S181 + 16U + _S26))), _S182, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S181 + 32U + _S26))), _S182, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S181 + 48U + _S26))), _S182, acc_0[3U]);
        }
        uint key_14 = base_0 + 28U + h_0;
        float _S183 = (simd_shuffle((pj_0), ushort((int(_S125)))));
        if(key_14 < _S24)
        {
            uint _S184 = _S36 + _S125 * 64U;
            float4 _S185 = float4(_S183, _S183, _S183, _S183);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S184 + _S26))), _S185, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S184 + 16U + _S26))), _S185, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S184 + 32U + _S26))), _S185, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S184 + 48U + _S26))), _S185, acc_0[3U]);
        }
        uint key_15 = base_0 + 30U + h_0;
        float _S186 = (simd_shuffle((pj_0), ushort((int(_S131)))));
        if(key_15 < _S24)
        {
            uint _S187 = _S36 + _S131 * 64U;
            float4 _S188 = float4(_S186, _S186, _S186, _S186);
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S187 + _S26))), _S188, acc_0[0U]);
            acc_0[1U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S187 + 16U + _S26))), _S188, acc_0[1U]);
            acc_0[2U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S187 + 32U + _S26))), _S188, acc_0[2U]);
            acc_0[3U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S187 + 48U + _S26))), _S188, acc_0[3U]);
        }
        int _S189 = int((lane_1 + 16U) & 31U);
        float _S190 = (simd_shuffle((acc_0[0U].x), ushort((_S189))));
        float _S191 = (simd_shuffle((acc_0[0U].y), ushort((_S189))));
        float _S192 = (simd_shuffle((acc_0[0U].z), ushort((_S189))));
        float _S193 = (simd_shuffle((acc_0[0U].w), ushort((_S189))));
        O_0[0U] = O_0[0U] + (acc_0[0U] + float4(_S190, _S191, _S192, _S193));
        float _S194 = (simd_shuffle((acc_0[1U].x), ushort((_S189))));
        float _S195 = (simd_shuffle((acc_0[1U].y), ushort((_S189))));
        float _S196 = (simd_shuffle((acc_0[1U].z), ushort((_S189))));
        float _S197 = (simd_shuffle((acc_0[1U].w), ushort((_S189))));
        O_0[1U] = O_0[1U] + (acc_0[1U] + float4(_S194, _S195, _S196, _S197));
        float _S198 = (simd_shuffle((acc_0[2U].x), ushort((_S189))));
        float _S199 = (simd_shuffle((acc_0[2U].y), ushort((_S189))));
        float _S200 = (simd_shuffle((acc_0[2U].z), ushort((_S189))));
        float _S201 = (simd_shuffle((acc_0[2U].w), ushort((_S189))));
        O_0[2U] = O_0[2U] + (acc_0[2U] + float4(_S198, _S199, _S200, _S201));
        float _S202 = (simd_shuffle((acc_0[3U].x), ushort((_S189))));
        float _S203 = (simd_shuffle((acc_0[3U].y), ushort((_S189))));
        float _S204 = (simd_shuffle((acc_0[3U].z), ushort((_S189))));
        float _S205 = (simd_shuffle((acc_0[3U].w), ushort((_S189))));
        O_0[3U] = O_0[3U] + (acc_0[3U] + float4(_S202, _S203, _S204, _S205));
        M_0 = m1_0;
        S_0 = _S139;
        c_1 = c_1 + 128U;
    }
    bool _S206 = lane_1 == 0U;
    if(_S206)
    {
        (*(&kernelContext_0)->sM_0)[sg_0] = M_0;
        (*(&kernelContext_0)->sS_0)[sg_0] = S_0;
    }
    if(h_0 == 0U)
    {
        uint d_0 = 4U * _S26;
        (*(&kernelContext_0)->sO_0)[sg_0][d_0] = O_0[0U].x;
        (*(&kernelContext_0)->sO_0)[sg_0][d_0 + 1U] = O_0[0U].y;
        (*(&kernelContext_0)->sO_0)[sg_0][d_0 + 2U] = O_0[0U].z;
        (*(&kernelContext_0)->sO_0)[sg_0][d_0 + 3U] = O_0[0U].w;
        uint d_1 = 4U * (16U + _S26);
        (*(&kernelContext_0)->sO_0)[sg_0][d_1] = O_0[1U].x;
        (*(&kernelContext_0)->sO_0)[sg_0][d_1 + 1U] = O_0[1U].y;
        (*(&kernelContext_0)->sO_0)[sg_0][d_1 + 2U] = O_0[1U].z;
        (*(&kernelContext_0)->sO_0)[sg_0][d_1 + 3U] = O_0[1U].w;
        uint d_2 = 4U * (32U + _S26);
        (*(&kernelContext_0)->sO_0)[sg_0][d_2] = O_0[2U].x;
        (*(&kernelContext_0)->sO_0)[sg_0][d_2 + 1U] = O_0[2U].y;
        (*(&kernelContext_0)->sO_0)[sg_0][d_2 + 2U] = O_0[2U].z;
        (*(&kernelContext_0)->sO_0)[sg_0][d_2 + 3U] = O_0[2U].w;
        uint d_3 = 4U * (48U + _S26);
        (*(&kernelContext_0)->sO_0)[sg_0][d_3] = O_0[3U].x;
        (*(&kernelContext_0)->sO_0)[sg_0][d_3 + 1U] = O_0[3U].y;
        (*(&kernelContext_0)->sO_0)[sg_0][d_3 + 2U] = O_0[3U].z;
        (*(&kernelContext_0)->sO_0)[sg_0][d_3 + 3U] = O_0[3U].w;
    }
    uint d_4;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint r_1 = 2U;
    for(;;)
    {
        if(r_1 > 0U)
        {
        }
        else
        {
            break;
        }
        bool _S207 = sg_0 < r_1;
        if(_S207)
        {
            uint _S208 = sg_0 + r_1;
            float _S209 = max((*(&kernelContext_0)->sM_0)[sg_0], (*(&kernelContext_0)->sM_0)[_S208]);
            float e0_0 = decodeExp_0((*(&kernelContext_0)->sM_0)[sg_0] - _S209);
            float e1_0 = decodeExp_0((*(&kernelContext_0)->sM_0)[_S208] - _S209);
            float _S210 = (*(&kernelContext_0)->sS_0)[sg_0] * e0_0 + (*(&kernelContext_0)->sS_0)[_S208] * e1_0;
            d_4 = lane_1;
            for(;;)
            {
                if(d_4 < 256U)
                {
                }
                else
                {
                    break;
                }
                (*(&kernelContext_0)->sO_0)[sg_0][d_4] = (*(&kernelContext_0)->sO_0)[sg_0][d_4] * e0_0 + (*(&kernelContext_0)->sO_0)[_S208][d_4] * e1_0;
                d_4 = d_4 + 32U;
            }
            sj_1 = _S209;
            sj_0 = _S210;
        }
        else
        {
            sj_1 = 0.0;
            sj_0 = 0.0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S207)
        {
            _S21 = _S206;
        }
        else
        {
            _S21 = false;
        }
        if(_S21)
        {
            (*(&kernelContext_0)->sM_0)[sg_0] = sj_1;
            (*(&kernelContext_0)->sS_0)[sg_0] = sj_0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        r_1 = r_1 / 2U;
    }
    if(sg_0 == 0U)
    {
        uint pi_0 = (row_1 * p_3->heads_0 + head_0) * 32U + iwg_0;
        uint _S211 = 2U * (&kernelContext_0)->p_2->queries_0 * p_3->heads_0 * 32U;
        if(_S206)
        {
            uint _S212 = 2U * pi_0;
            *((&kernelContext_0)->partials_0+_S212) = (*(&kernelContext_0)->sM_0)[int(0)];
            *((&kernelContext_0)->partials_0+(_S212 + 1U)) = (*(&kernelContext_0)->sS_0)[int(0)];
        }
        d_4 = lane_1;
        for(;;)
        {
            if(d_4 < 256U)
            {
            }
            else
            {
                break;
            }
            *((&kernelContext_0)->partials_0+(_S211 + pi_0 * 256U + d_4)) = (*(&kernelContext_0)->sO_0)[int(0)][d_4];
            d_4 = d_4 + 32U;
        }
    }
    return;
}

