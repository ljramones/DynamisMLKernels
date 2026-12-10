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
    array<array<float, int(64)>, int(4)> threadgroup* sO_0;
};

[[kernel]] void attn_decode3_64_4(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_3 [[buffer(5)]], uint2 device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], uint2 device* k_2 [[buffer(1)]], uint2 device* v_1 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    threadgroup array<array<float, int(64)>, int(4)> sO_1;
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
    thread array<float4, int(1)> qb_0;
    qb_0[0U] = h4_0(*((&kernelContext_0)->q_0+((head_0 * (&kernelContext_0)->p_2->queries_0 + row_1) * 16U + _S26)));
    float _S28 = (as_type<float>((4278190079U)));
    thread array<float4, int(1)> O_0;
    float4 _S29 = float4(0.0, 0.0, 0.0, 0.0);
    O_0[0U] = _S29;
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
        uint _S36 = (_S34 + _S35) * 16U;
        uint _S37 = _S24 - 1U - base_0;
        float4 kb_0 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(h_0, _S37) * 16U + _S26)));
        float a_2 = fma(kb_0.w, qb_0[0U].w, fma(kb_0.z, qb_0[0U].z, fma(kb_0.y, qb_0[0U].y, fma(kb_0.x, qb_0[0U].x, 0.0))));
        int _S38 = int((lane_1 + 8U) & 31U);
        float _S39 = (simd_shuffle((a_2), ushort((_S38))));
        float a_3 = a_2 + _S39;
        int _S40 = int((lane_1 + 4U) & 31U);
        float _S41 = (simd_shuffle((a_3), ushort((_S40))));
        float a_4 = a_3 + _S41;
        int _S42 = int((lane_1 + 2U) & 31U);
        float _S43 = (simd_shuffle((a_4), ushort((_S42))));
        float a_5 = a_4 + _S43;
        int _S44 = int((lane_1 + 1U) & 31U);
        float _S45 = (simd_shuffle((a_5), ushort((_S44))));
        float a_6 = a_5 + _S45;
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
        uint _S46 = 2U + h_0;
        float4 kb_1 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S46, _S37) * 16U + _S26)));
        float a_7 = fma(kb_1.w, qb_0[0U].w, fma(kb_1.z, qb_0[0U].z, fma(kb_1.y, qb_0[0U].y, fma(kb_1.x, qb_0[0U].x, 0.0))));
        float _S47 = (simd_shuffle((a_7), ushort((_S38))));
        float a_8 = a_7 + _S47;
        float _S48 = (simd_shuffle((a_8), ushort((_S40))));
        float a_9 = a_8 + _S48;
        float _S49 = (simd_shuffle((a_9), ushort((_S42))));
        float a_10 = a_9 + _S49;
        float _S50 = (simd_shuffle((a_10), ushort((_S44))));
        float a_11 = a_10 + _S50;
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
        uint _S51 = 4U + h_0;
        float4 kb_2 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S51, _S37) * 16U + _S26)));
        float a_12 = fma(kb_2.w, qb_0[0U].w, fma(kb_2.z, qb_0[0U].z, fma(kb_2.y, qb_0[0U].y, fma(kb_2.x, qb_0[0U].x, 0.0))));
        float _S52 = (simd_shuffle((a_12), ushort((_S38))));
        float a_13 = a_12 + _S52;
        float _S53 = (simd_shuffle((a_13), ushort((_S40))));
        float a_14 = a_13 + _S53;
        float _S54 = (simd_shuffle((a_14), ushort((_S42))));
        float a_15 = a_14 + _S54;
        float _S55 = (simd_shuffle((a_15), ushort((_S44))));
        float a_16 = a_15 + _S55;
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
        uint _S56 = 6U + h_0;
        float4 kb_3 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S56, _S37) * 16U + _S26)));
        float a_17 = fma(kb_3.w, qb_0[0U].w, fma(kb_3.z, qb_0[0U].z, fma(kb_3.y, qb_0[0U].y, fma(kb_3.x, qb_0[0U].x, 0.0))));
        float _S57 = (simd_shuffle((a_17), ushort((_S38))));
        float a_18 = a_17 + _S57;
        float _S58 = (simd_shuffle((a_18), ushort((_S40))));
        float a_19 = a_18 + _S58;
        float _S59 = (simd_shuffle((a_19), ushort((_S42))));
        float a_20 = a_19 + _S59;
        float _S60 = (simd_shuffle((a_20), ushort((_S44))));
        float a_21 = a_20 + _S60;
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
        uint _S61 = 8U + h_0;
        float4 kb_4 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S61, _S37) * 16U + _S26)));
        float a_22 = fma(kb_4.w, qb_0[0U].w, fma(kb_4.z, qb_0[0U].z, fma(kb_4.y, qb_0[0U].y, fma(kb_4.x, qb_0[0U].x, 0.0))));
        float _S62 = (simd_shuffle((a_22), ushort((_S38))));
        float a_23 = a_22 + _S62;
        float _S63 = (simd_shuffle((a_23), ushort((_S40))));
        float a_24 = a_23 + _S63;
        float _S64 = (simd_shuffle((a_24), ushort((_S42))));
        float a_25 = a_24 + _S64;
        float _S65 = (simd_shuffle((a_25), ushort((_S44))));
        float a_26 = a_25 + _S65;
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
        uint _S66 = 10U + h_0;
        float4 kb_5 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S66, _S37) * 16U + _S26)));
        float a_27 = fma(kb_5.w, qb_0[0U].w, fma(kb_5.z, qb_0[0U].z, fma(kb_5.y, qb_0[0U].y, fma(kb_5.x, qb_0[0U].x, 0.0))));
        float _S67 = (simd_shuffle((a_27), ushort((_S38))));
        float a_28 = a_27 + _S67;
        float _S68 = (simd_shuffle((a_28), ushort((_S40))));
        float a_29 = a_28 + _S68;
        float _S69 = (simd_shuffle((a_29), ushort((_S42))));
        float a_30 = a_29 + _S69;
        float _S70 = (simd_shuffle((a_30), ushort((_S44))));
        float a_31 = a_30 + _S70;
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
        uint _S71 = 12U + h_0;
        float4 kb_6 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S71, _S37) * 16U + _S26)));
        float a_32 = fma(kb_6.w, qb_0[0U].w, fma(kb_6.z, qb_0[0U].z, fma(kb_6.y, qb_0[0U].y, fma(kb_6.x, qb_0[0U].x, 0.0))));
        float _S72 = (simd_shuffle((a_32), ushort((_S38))));
        float a_33 = a_32 + _S72;
        float _S73 = (simd_shuffle((a_33), ushort((_S40))));
        float a_34 = a_33 + _S73;
        float _S74 = (simd_shuffle((a_34), ushort((_S42))));
        float a_35 = a_34 + _S74;
        float _S75 = (simd_shuffle((a_35), ushort((_S44))));
        float a_36 = a_35 + _S75;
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
        uint _S76 = 14U + h_0;
        float4 kb_7 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S76, _S37) * 16U + _S26)));
        float a_37 = fma(kb_7.w, qb_0[0U].w, fma(kb_7.z, qb_0[0U].z, fma(kb_7.y, qb_0[0U].y, fma(kb_7.x, qb_0[0U].x, 0.0))));
        float _S77 = (simd_shuffle((a_37), ushort((_S38))));
        float a_38 = a_37 + _S77;
        float _S78 = (simd_shuffle((a_38), ushort((_S40))));
        float a_39 = a_38 + _S78;
        float _S79 = (simd_shuffle((a_39), ushort((_S42))));
        float a_40 = a_39 + _S79;
        float _S80 = (simd_shuffle((a_40), ushort((_S44))));
        float a_41 = a_40 + _S80;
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
        uint _S81 = 16U + h_0;
        float4 kb_8 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S81, _S37) * 16U + _S26)));
        float a_42 = fma(kb_8.w, qb_0[0U].w, fma(kb_8.z, qb_0[0U].z, fma(kb_8.y, qb_0[0U].y, fma(kb_8.x, qb_0[0U].x, 0.0))));
        float _S82 = (simd_shuffle((a_42), ushort((_S38))));
        float a_43 = a_42 + _S82;
        float _S83 = (simd_shuffle((a_43), ushort((_S40))));
        float a_44 = a_43 + _S83;
        float _S84 = (simd_shuffle((a_44), ushort((_S42))));
        float a_45 = a_44 + _S84;
        float _S85 = (simd_shuffle((a_45), ushort((_S44))));
        float a_46 = a_45 + _S85;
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
        uint _S86 = 18U + h_0;
        float4 kb_9 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S86, _S37) * 16U + _S26)));
        float a_47 = fma(kb_9.w, qb_0[0U].w, fma(kb_9.z, qb_0[0U].z, fma(kb_9.y, qb_0[0U].y, fma(kb_9.x, qb_0[0U].x, 0.0))));
        float _S87 = (simd_shuffle((a_47), ushort((_S38))));
        float a_48 = a_47 + _S87;
        float _S88 = (simd_shuffle((a_48), ushort((_S40))));
        float a_49 = a_48 + _S88;
        float _S89 = (simd_shuffle((a_49), ushort((_S42))));
        float a_50 = a_49 + _S89;
        float _S90 = (simd_shuffle((a_50), ushort((_S44))));
        float a_51 = a_50 + _S90;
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
        uint _S91 = 20U + h_0;
        float4 kb_10 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S91, _S37) * 16U + _S26)));
        float a_52 = fma(kb_10.w, qb_0[0U].w, fma(kb_10.z, qb_0[0U].z, fma(kb_10.y, qb_0[0U].y, fma(kb_10.x, qb_0[0U].x, 0.0))));
        float _S92 = (simd_shuffle((a_52), ushort((_S38))));
        float a_53 = a_52 + _S92;
        float _S93 = (simd_shuffle((a_53), ushort((_S40))));
        float a_54 = a_53 + _S93;
        float _S94 = (simd_shuffle((a_54), ushort((_S42))));
        float a_55 = a_54 + _S94;
        float _S95 = (simd_shuffle((a_55), ushort((_S44))));
        float a_56 = a_55 + _S95;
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
        uint _S96 = 22U + h_0;
        float4 kb_11 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S96, _S37) * 16U + _S26)));
        float a_57 = fma(kb_11.w, qb_0[0U].w, fma(kb_11.z, qb_0[0U].z, fma(kb_11.y, qb_0[0U].y, fma(kb_11.x, qb_0[0U].x, 0.0))));
        float _S97 = (simd_shuffle((a_57), ushort((_S38))));
        float a_58 = a_57 + _S97;
        float _S98 = (simd_shuffle((a_58), ushort((_S40))));
        float a_59 = a_58 + _S98;
        float _S99 = (simd_shuffle((a_59), ushort((_S42))));
        float a_60 = a_59 + _S99;
        float _S100 = (simd_shuffle((a_60), ushort((_S44))));
        float a_61 = a_60 + _S100;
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
        uint _S101 = 24U + h_0;
        float4 kb_12 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S101, _S37) * 16U + _S26)));
        float a_62 = fma(kb_12.w, qb_0[0U].w, fma(kb_12.z, qb_0[0U].z, fma(kb_12.y, qb_0[0U].y, fma(kb_12.x, qb_0[0U].x, 0.0))));
        float _S102 = (simd_shuffle((a_62), ushort((_S38))));
        float a_63 = a_62 + _S102;
        float _S103 = (simd_shuffle((a_63), ushort((_S40))));
        float a_64 = a_63 + _S103;
        float _S104 = (simd_shuffle((a_64), ushort((_S42))));
        float a_65 = a_64 + _S104;
        float _S105 = (simd_shuffle((a_65), ushort((_S44))));
        float a_66 = a_65 + _S105;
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
        uint _S106 = 26U + h_0;
        float4 kb_13 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S106, _S37) * 16U + _S26)));
        float a_67 = fma(kb_13.w, qb_0[0U].w, fma(kb_13.z, qb_0[0U].z, fma(kb_13.y, qb_0[0U].y, fma(kb_13.x, qb_0[0U].x, 0.0))));
        float _S107 = (simd_shuffle((a_67), ushort((_S38))));
        float a_68 = a_67 + _S107;
        float _S108 = (simd_shuffle((a_68), ushort((_S40))));
        float a_69 = a_68 + _S108;
        float _S109 = (simd_shuffle((a_69), ushort((_S42))));
        float a_70 = a_69 + _S109;
        float _S110 = (simd_shuffle((a_70), ushort((_S44))));
        float a_71 = a_70 + _S110;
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
        uint _S111 = 28U + h_0;
        float4 kb_14 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S111, _S37) * 16U + _S26)));
        float a_72 = fma(kb_14.w, qb_0[0U].w, fma(kb_14.z, qb_0[0U].z, fma(kb_14.y, qb_0[0U].y, fma(kb_14.x, qb_0[0U].x, 0.0))));
        float _S112 = (simd_shuffle((a_72), ushort((_S38))));
        float a_73 = a_72 + _S112;
        float _S113 = (simd_shuffle((a_73), ushort((_S40))));
        float a_74 = a_73 + _S113;
        float _S114 = (simd_shuffle((a_74), ushort((_S42))));
        float a_75 = a_74 + _S114;
        float _S115 = (simd_shuffle((a_75), ushort((_S44))));
        float a_76 = a_75 + _S115;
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
        uint _S116 = 30U + h_0;
        float4 kb_15 = h4_0(*((&kernelContext_0)->k_1+(_S36 + min(_S116, _S37) * 16U + _S26)));
        float a_77 = fma(kb_15.w, qb_0[0U].w, fma(kb_15.z, qb_0[0U].z, fma(kb_15.y, qb_0[0U].y, fma(kb_15.x, qb_0[0U].x, 0.0))));
        float _S117 = (simd_shuffle((a_77), ushort((_S38))));
        float a_78 = a_77 + _S117;
        float _S118 = (simd_shuffle((a_78), ushort((_S40))));
        float a_79 = a_78 + _S118;
        float _S119 = (simd_shuffle((a_79), ushort((_S42))));
        float a_80 = a_79 + _S119;
        float _S120 = (simd_shuffle((a_80), ushort((_S44))));
        float a_81 = a_80 + _S120;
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
        float _S121 = S_0 * ms_0;
        float _S122 = bfly32_0(pj_0, lane_1);
        float _S123 = _S121 + _S122;
        O_0[0U] = O_0[0U] * float4(ms_0) ;
        thread array<float4, int(1)> acc_0;
        acc_0[0U] = _S29;
        uint key_0 = base_0 + h_0;
        float _S124 = (simd_shuffle((pj_0), ushort((int(h_0)))));
        if(key_0 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + h_0 * 16U + _S26))), float4(_S124, _S124, _S124, _S124), acc_0[0U]);
        }
        uint key_1 = base_0 + 2U + h_0;
        float _S125 = (simd_shuffle((pj_0), ushort((int(_S46)))));
        if(key_1 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S46 * 16U + _S26))), float4(_S125, _S125, _S125, _S125), acc_0[0U]);
        }
        uint key_2 = base_0 + 4U + h_0;
        float _S126 = (simd_shuffle((pj_0), ushort((int(_S51)))));
        if(key_2 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S51 * 16U + _S26))), float4(_S126, _S126, _S126, _S126), acc_0[0U]);
        }
        uint key_3 = base_0 + 6U + h_0;
        float _S127 = (simd_shuffle((pj_0), ushort((int(_S56)))));
        if(key_3 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S56 * 16U + _S26))), float4(_S127, _S127, _S127, _S127), acc_0[0U]);
        }
        uint key_4 = base_0 + 8U + h_0;
        float _S128 = (simd_shuffle((pj_0), ushort((int(_S61)))));
        if(key_4 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S61 * 16U + _S26))), float4(_S128, _S128, _S128, _S128), acc_0[0U]);
        }
        uint key_5 = base_0 + 10U + h_0;
        float _S129 = (simd_shuffle((pj_0), ushort((int(_S66)))));
        if(key_5 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S66 * 16U + _S26))), float4(_S129, _S129, _S129, _S129), acc_0[0U]);
        }
        uint key_6 = base_0 + 12U + h_0;
        float _S130 = (simd_shuffle((pj_0), ushort((int(_S71)))));
        if(key_6 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S71 * 16U + _S26))), float4(_S130, _S130, _S130, _S130), acc_0[0U]);
        }
        uint key_7 = base_0 + 14U + h_0;
        float _S131 = (simd_shuffle((pj_0), ushort((int(_S76)))));
        if(key_7 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S76 * 16U + _S26))), float4(_S131, _S131, _S131, _S131), acc_0[0U]);
        }
        uint key_8 = base_0 + 16U + h_0;
        float _S132 = (simd_shuffle((pj_0), ushort((int(_S81)))));
        if(key_8 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S81 * 16U + _S26))), float4(_S132, _S132, _S132, _S132), acc_0[0U]);
        }
        uint key_9 = base_0 + 18U + h_0;
        float _S133 = (simd_shuffle((pj_0), ushort((int(_S86)))));
        if(key_9 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S86 * 16U + _S26))), float4(_S133, _S133, _S133, _S133), acc_0[0U]);
        }
        uint key_10 = base_0 + 20U + h_0;
        float _S134 = (simd_shuffle((pj_0), ushort((int(_S91)))));
        if(key_10 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S91 * 16U + _S26))), float4(_S134, _S134, _S134, _S134), acc_0[0U]);
        }
        uint key_11 = base_0 + 22U + h_0;
        float _S135 = (simd_shuffle((pj_0), ushort((int(_S96)))));
        if(key_11 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S96 * 16U + _S26))), float4(_S135, _S135, _S135, _S135), acc_0[0U]);
        }
        uint key_12 = base_0 + 24U + h_0;
        float _S136 = (simd_shuffle((pj_0), ushort((int(_S101)))));
        if(key_12 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S101 * 16U + _S26))), float4(_S136, _S136, _S136, _S136), acc_0[0U]);
        }
        uint key_13 = base_0 + 26U + h_0;
        float _S137 = (simd_shuffle((pj_0), ushort((int(_S106)))));
        if(key_13 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S106 * 16U + _S26))), float4(_S137, _S137, _S137, _S137), acc_0[0U]);
        }
        uint key_14 = base_0 + 28U + h_0;
        float _S138 = (simd_shuffle((pj_0), ushort((int(_S111)))));
        if(key_14 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S111 * 16U + _S26))), float4(_S138, _S138, _S138, _S138), acc_0[0U]);
        }
        uint key_15 = base_0 + 30U + h_0;
        float _S139 = (simd_shuffle((pj_0), ushort((int(_S116)))));
        if(key_15 < _S24)
        {
            acc_0[0U] = fma(h4_0(*((&kernelContext_0)->v_0+(_S36 + _S116 * 16U + _S26))), float4(_S139, _S139, _S139, _S139), acc_0[0U]);
        }
        int _S140 = int((lane_1 + 16U) & 31U);
        float _S141 = (simd_shuffle((acc_0[0U].x), ushort((_S140))));
        float _S142 = (simd_shuffle((acc_0[0U].y), ushort((_S140))));
        float _S143 = (simd_shuffle((acc_0[0U].z), ushort((_S140))));
        float _S144 = (simd_shuffle((acc_0[0U].w), ushort((_S140))));
        O_0[0U] = O_0[0U] + (acc_0[0U] + float4(_S141, _S142, _S143, _S144));
        M_0 = m1_0;
        S_0 = _S123;
        c_1 = c_1 + 128U;
    }
    bool _S145 = lane_1 == 0U;
    if(_S145)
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
    }
    uint d_1;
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
        bool _S146 = sg_0 < r_1;
        if(_S146)
        {
            uint _S147 = sg_0 + r_1;
            float _S148 = max((*(&kernelContext_0)->sM_0)[sg_0], (*(&kernelContext_0)->sM_0)[_S147]);
            float e0_0 = decodeExp_0((*(&kernelContext_0)->sM_0)[sg_0] - _S148);
            float e1_0 = decodeExp_0((*(&kernelContext_0)->sM_0)[_S147] - _S148);
            float _S149 = (*(&kernelContext_0)->sS_0)[sg_0] * e0_0 + (*(&kernelContext_0)->sS_0)[_S147] * e1_0;
            d_1 = lane_1;
            for(;;)
            {
                if(d_1 < 64U)
                {
                }
                else
                {
                    break;
                }
                (*(&kernelContext_0)->sO_0)[sg_0][d_1] = (*(&kernelContext_0)->sO_0)[sg_0][d_1] * e0_0 + (*(&kernelContext_0)->sO_0)[_S147][d_1] * e1_0;
                d_1 = d_1 + 32U;
            }
            sj_1 = _S148;
            sj_0 = _S149;
        }
        else
        {
            sj_1 = 0.0;
            sj_0 = 0.0;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S146)
        {
            _S21 = _S145;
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
        uint _S150 = 2U * (&kernelContext_0)->p_2->queries_0 * p_3->heads_0 * 32U;
        if(_S145)
        {
            uint _S151 = 2U * pi_0;
            *((&kernelContext_0)->partials_0+_S151) = (*(&kernelContext_0)->sM_0)[int(0)];
            *((&kernelContext_0)->partials_0+(_S151 + 1U)) = (*(&kernelContext_0)->sS_0)[int(0)];
        }
        d_1 = lane_1;
        for(;;)
        {
            if(d_1 < 64U)
            {
            }
            else
            {
                break;
            }
            *((&kernelContext_0)->partials_0+(_S150 + pi_0 * 64U + d_1)) = (*(&kernelContext_0)->sO_0)[int(0)][d_1];
            d_1 = d_1 + 32U;
        }
    }
    return;
}

