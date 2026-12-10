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

uint decodePWindowStart_0(const DecodePParams_0 constant* p_1, uint n_0)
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

float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S4;
    if(a_0 == 0.0)
    {
        _S4 = b_0 == 0.0;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        _S4 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        return b_0;
    }
    float _S5;
    if(a_0 >= b_0)
    {
        _S5 = a_0;
    }
    else
    {
        _S5 = b_0;
    }
    return _S5;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
    }
    bool _S6;
    if(a_1 == 0.0)
    {
        _S6 = b_1 == 0.0;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        _S6 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        return b_1;
    }
    float _S7;
    if(a_1 <= b_1)
    {
        _S7 = a_1;
    }
    else
    {
        _S7 = b_1;
    }
    return _S7;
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
    float _S8;
    if(x_1 < -70.0)
    {
        _S8 = 0.0;
    }
    else
    {
        _S8 = reproducibleExp_0(x_1);
    }
    return _S8;
}

float decodePTree32_0(const array<float, int(32)> thread* v_0)
{
    thread array<float, int(32)> _S9 = *v_0;
    float _S10 = _S9[0U] + _S9[16U];
    float _S11 = _S9[1U] + _S9[17U];
    float _S12 = _S9[2U] + _S9[18U];
    float _S13 = _S9[3U] + _S9[19U];
    float _S14 = _S9[4U] + _S9[20U];
    float _S15 = _S9[5U] + _S9[21U];
    float _S16 = _S9[6U] + _S9[22U];
    float _S17 = _S9[7U] + _S9[23U];
    float _S18 = _S9[8U] + _S9[24U];
    _S9[8U] = _S18;
    float _S19 = _S9[9U] + _S9[25U];
    _S9[9U] = _S19;
    float _S20 = _S9[10U] + _S9[26U];
    _S9[10U] = _S20;
    float _S21 = _S9[11U] + _S9[27U];
    _S9[11U] = _S21;
    float _S22 = _S9[12U] + _S9[28U];
    _S9[12U] = _S22;
    float _S23 = _S9[13U] + _S9[29U];
    _S9[13U] = _S23;
    float _S24 = _S9[14U] + _S9[30U];
    _S9[14U] = _S24;
    float _S25 = _S9[15U] + _S9[31U];
    _S9[15U] = _S25;
    float _S26 = _S10 + _S18;
    float _S27 = _S11 + _S19;
    float _S28 = _S12 + _S20;
    float _S29 = _S13 + _S21;
    float _S30 = _S14 + _S22;
    _S9[4U] = _S30;
    float _S31 = _S15 + _S23;
    _S9[5U] = _S31;
    float _S32 = _S16 + _S24;
    _S9[6U] = _S32;
    float _S33 = _S17 + _S25;
    _S9[7U] = _S33;
    float _S34 = _S26 + _S30;
    float _S35 = _S27 + _S31;
    float _S36 = _S28 + _S32;
    _S9[2U] = _S36;
    float _S37 = _S29 + _S33;
    _S9[3U] = _S37;
    _S9[0U] = _S34 + _S36;
    _S9[1U] = _S35 + _S37;
    return _S9[int(0)] + _S9[int(1)];
}

uint decodePSlot_0(const DecodePParams_0 constant* p_2, uint row_1, uint head_0, uint t_0)
{
    return (row_1 * p_2->heads_0 + head_0) * 128U + t_0;
}

uint decodePAccBase_0(const DecodePParams_0 constant* p_3)
{
    return 2U * p_3->queries_0 * p_3->heads_0 * 128U;
}

struct KernelContext_0
{
    DecodePParams_0 constant* p_4;
    half4 device* q_0;
    uint device* table_0;
    half4 device* k_1;
    half4 device* v_1;
    float device* partials_0;
    array<array<float, int(32)>, int(16)> threadgroup* chains_0;
    array<float, int(32)> threadgroup* exchange_0;
    array<array<float4, int(16)>, int(4)> threadgroup* upper_0;
};

[[kernel]] void attn_decode3p_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], DecodePParams_0 constant* p_5 [[buffer(5)]], half4 device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], half4 device* k_2 [[buffer(1)]], half4 device* v_2 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_4 = p_5;
    (&kernelContext_0)->q_0 = q_1;
    (&kernelContext_0)->table_0 = table_1;
    (&kernelContext_0)->k_1 = k_2;
    (&kernelContext_0)->v_1 = v_2;
    (&kernelContext_0)->partials_0 = partials_1;
    threadgroup array<array<float, int(32)>, int(16)> chains_1;
    (&kernelContext_0)->chains_0 = &chains_1;
    threadgroup array<float, int(32)> exchange_1;
    (&kernelContext_0)->exchange_0 = &exchange_1;
    threadgroup array<array<float4, int(16)>, int(4)> upper_1;
    (&kernelContext_0)->upper_0 = &upper_1;
    uint lane_0 = local_0.x;
    uint t_1 = group_0.x;
    uint head_1 = group_0.y;
    uint row_2 = p_5->rowFirst_0 + group_0.z;
    uint _S38 = p_5->heads_0 / p_5->kvHeads_0;
    uint _S39 = head_1 / _S38;
    uint _S40 = 32U * (&kernelContext_0)->p_4->nsg_0;
    uint _S41 = decodePKeys_0((&kernelContext_0)->p_4, row_2);
    uint _S42 = decodePWindowStart_0((&kernelContext_0)->p_4, _S41);
    uint h_0 = lane_0 / 16U;
    uint _S43 = lane_0 % 16U;
    float _S44 = (as_type<float>((4286578688U)));
    thread array<float4, int(4)> qb_0;
    qb_0[0U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 64U + _S43)));
    qb_0[1U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 64U + 16U + _S43)));
    qb_0[2U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 64U + 32U + _S43)));
    qb_0[3U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 64U + 48U + _S43)));
    float _S45 = (as_type<float>((4278190079U)));
    thread array<float4, int(4)> O_0;
    float4 _S46 = float4(0.0, 0.0, 0.0, 0.0);
    O_0[0U] = _S46;
    O_0[1U] = _S46;
    O_0[2U] = _S46;
    O_0[3U] = _S46;
    uint _S47 = (_S41 + 32U - 1U) / 32U;
    uint c_1 = t_1;
    float M_0 = _S45;
    float S_0 = 0.0;
    for(;;)
    {
        if(c_1 < _S47)
        {
        }
        else
        {
            break;
        }
        uint base_0 = c_1 * 32U;
        uint _S48 = max(base_0, _S42);
        uint _S49 = min(base_0 + 32U, _S41);
        if(_S48 >= _S49)
        {
            c_1 = c_1 + _S40;
            continue;
        }
        uint _S50 = base_0 / (&kernelContext_0)->p_4->pageSize_0;
        uint _S51 = (*((&kernelContext_0)->table_0+_S50) * p_5->kvHeads_0 + _S39) * (&kernelContext_0)->p_4->pageSize_0;
        uint _S52 = base_0 % (&kernelContext_0)->p_4->pageSize_0;
        uint _S53 = (_S51 + _S52) * 64U;
        uint _S54 = _S41 - 1U - base_0;
        uint _S55 = _S53 + min(h_0, _S54) * 64U;
        float4 _S56 = float4(*((&kernelContext_0)->k_1+(_S55 + _S43)));
        float4 _S57 = float4(*((&kernelContext_0)->k_1+(_S55 + 16U + _S43)));
        float4 _S58 = float4(*((&kernelContext_0)->k_1+(_S55 + 32U + _S43)));
        float4 _S59 = float4(*((&kernelContext_0)->k_1+(_S55 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[0U][lane_0] = fma(_S59.w, qb_0[3U].w, fma(_S59.z, qb_0[3U].z, fma(_S59.y, qb_0[3U].y, fma(_S59.x, qb_0[3U].x, fma(_S58.w, qb_0[2U].w, fma(_S58.z, qb_0[2U].z, fma(_S58.y, qb_0[2U].y, fma(_S58.x, qb_0[2U].x, fma(_S57.w, qb_0[1U].w, fma(_S57.z, qb_0[1U].z, fma(_S57.y, qb_0[1U].y, fma(_S57.x, qb_0[1U].x, fma(_S56.w, qb_0[0U].w, fma(_S56.z, qb_0[0U].z, fma(_S56.y, qb_0[0U].y, fma(_S56.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S60 = 2U + h_0;
        uint _S61 = _S53 + min(_S60, _S54) * 64U;
        float4 _S62 = float4(*((&kernelContext_0)->k_1+(_S61 + _S43)));
        float4 _S63 = float4(*((&kernelContext_0)->k_1+(_S61 + 16U + _S43)));
        float4 _S64 = float4(*((&kernelContext_0)->k_1+(_S61 + 32U + _S43)));
        float4 _S65 = float4(*((&kernelContext_0)->k_1+(_S61 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[1U][lane_0] = fma(_S65.w, qb_0[3U].w, fma(_S65.z, qb_0[3U].z, fma(_S65.y, qb_0[3U].y, fma(_S65.x, qb_0[3U].x, fma(_S64.w, qb_0[2U].w, fma(_S64.z, qb_0[2U].z, fma(_S64.y, qb_0[2U].y, fma(_S64.x, qb_0[2U].x, fma(_S63.w, qb_0[1U].w, fma(_S63.z, qb_0[1U].z, fma(_S63.y, qb_0[1U].y, fma(_S63.x, qb_0[1U].x, fma(_S62.w, qb_0[0U].w, fma(_S62.z, qb_0[0U].z, fma(_S62.y, qb_0[0U].y, fma(_S62.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S66 = 4U + h_0;
        uint _S67 = _S53 + min(_S66, _S54) * 64U;
        float4 _S68 = float4(*((&kernelContext_0)->k_1+(_S67 + _S43)));
        float4 _S69 = float4(*((&kernelContext_0)->k_1+(_S67 + 16U + _S43)));
        float4 _S70 = float4(*((&kernelContext_0)->k_1+(_S67 + 32U + _S43)));
        float4 _S71 = float4(*((&kernelContext_0)->k_1+(_S67 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[2U][lane_0] = fma(_S71.w, qb_0[3U].w, fma(_S71.z, qb_0[3U].z, fma(_S71.y, qb_0[3U].y, fma(_S71.x, qb_0[3U].x, fma(_S70.w, qb_0[2U].w, fma(_S70.z, qb_0[2U].z, fma(_S70.y, qb_0[2U].y, fma(_S70.x, qb_0[2U].x, fma(_S69.w, qb_0[1U].w, fma(_S69.z, qb_0[1U].z, fma(_S69.y, qb_0[1U].y, fma(_S69.x, qb_0[1U].x, fma(_S68.w, qb_0[0U].w, fma(_S68.z, qb_0[0U].z, fma(_S68.y, qb_0[0U].y, fma(_S68.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S72 = 6U + h_0;
        uint _S73 = _S53 + min(_S72, _S54) * 64U;
        float4 _S74 = float4(*((&kernelContext_0)->k_1+(_S73 + _S43)));
        float4 _S75 = float4(*((&kernelContext_0)->k_1+(_S73 + 16U + _S43)));
        float4 _S76 = float4(*((&kernelContext_0)->k_1+(_S73 + 32U + _S43)));
        float4 _S77 = float4(*((&kernelContext_0)->k_1+(_S73 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[3U][lane_0] = fma(_S77.w, qb_0[3U].w, fma(_S77.z, qb_0[3U].z, fma(_S77.y, qb_0[3U].y, fma(_S77.x, qb_0[3U].x, fma(_S76.w, qb_0[2U].w, fma(_S76.z, qb_0[2U].z, fma(_S76.y, qb_0[2U].y, fma(_S76.x, qb_0[2U].x, fma(_S75.w, qb_0[1U].w, fma(_S75.z, qb_0[1U].z, fma(_S75.y, qb_0[1U].y, fma(_S75.x, qb_0[1U].x, fma(_S74.w, qb_0[0U].w, fma(_S74.z, qb_0[0U].z, fma(_S74.y, qb_0[0U].y, fma(_S74.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S78 = 8U + h_0;
        uint _S79 = _S53 + min(_S78, _S54) * 64U;
        float4 _S80 = float4(*((&kernelContext_0)->k_1+(_S79 + _S43)));
        float4 _S81 = float4(*((&kernelContext_0)->k_1+(_S79 + 16U + _S43)));
        float4 _S82 = float4(*((&kernelContext_0)->k_1+(_S79 + 32U + _S43)));
        float4 _S83 = float4(*((&kernelContext_0)->k_1+(_S79 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[4U][lane_0] = fma(_S83.w, qb_0[3U].w, fma(_S83.z, qb_0[3U].z, fma(_S83.y, qb_0[3U].y, fma(_S83.x, qb_0[3U].x, fma(_S82.w, qb_0[2U].w, fma(_S82.z, qb_0[2U].z, fma(_S82.y, qb_0[2U].y, fma(_S82.x, qb_0[2U].x, fma(_S81.w, qb_0[1U].w, fma(_S81.z, qb_0[1U].z, fma(_S81.y, qb_0[1U].y, fma(_S81.x, qb_0[1U].x, fma(_S80.w, qb_0[0U].w, fma(_S80.z, qb_0[0U].z, fma(_S80.y, qb_0[0U].y, fma(_S80.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S84 = 10U + h_0;
        uint _S85 = _S53 + min(_S84, _S54) * 64U;
        float4 _S86 = float4(*((&kernelContext_0)->k_1+(_S85 + _S43)));
        float4 _S87 = float4(*((&kernelContext_0)->k_1+(_S85 + 16U + _S43)));
        float4 _S88 = float4(*((&kernelContext_0)->k_1+(_S85 + 32U + _S43)));
        float4 _S89 = float4(*((&kernelContext_0)->k_1+(_S85 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[5U][lane_0] = fma(_S89.w, qb_0[3U].w, fma(_S89.z, qb_0[3U].z, fma(_S89.y, qb_0[3U].y, fma(_S89.x, qb_0[3U].x, fma(_S88.w, qb_0[2U].w, fma(_S88.z, qb_0[2U].z, fma(_S88.y, qb_0[2U].y, fma(_S88.x, qb_0[2U].x, fma(_S87.w, qb_0[1U].w, fma(_S87.z, qb_0[1U].z, fma(_S87.y, qb_0[1U].y, fma(_S87.x, qb_0[1U].x, fma(_S86.w, qb_0[0U].w, fma(_S86.z, qb_0[0U].z, fma(_S86.y, qb_0[0U].y, fma(_S86.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S90 = 12U + h_0;
        uint _S91 = _S53 + min(_S90, _S54) * 64U;
        float4 _S92 = float4(*((&kernelContext_0)->k_1+(_S91 + _S43)));
        float4 _S93 = float4(*((&kernelContext_0)->k_1+(_S91 + 16U + _S43)));
        float4 _S94 = float4(*((&kernelContext_0)->k_1+(_S91 + 32U + _S43)));
        float4 _S95 = float4(*((&kernelContext_0)->k_1+(_S91 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[6U][lane_0] = fma(_S95.w, qb_0[3U].w, fma(_S95.z, qb_0[3U].z, fma(_S95.y, qb_0[3U].y, fma(_S95.x, qb_0[3U].x, fma(_S94.w, qb_0[2U].w, fma(_S94.z, qb_0[2U].z, fma(_S94.y, qb_0[2U].y, fma(_S94.x, qb_0[2U].x, fma(_S93.w, qb_0[1U].w, fma(_S93.z, qb_0[1U].z, fma(_S93.y, qb_0[1U].y, fma(_S93.x, qb_0[1U].x, fma(_S92.w, qb_0[0U].w, fma(_S92.z, qb_0[0U].z, fma(_S92.y, qb_0[0U].y, fma(_S92.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S96 = 14U + h_0;
        uint _S97 = _S53 + min(_S96, _S54) * 64U;
        float4 _S98 = float4(*((&kernelContext_0)->k_1+(_S97 + _S43)));
        float4 _S99 = float4(*((&kernelContext_0)->k_1+(_S97 + 16U + _S43)));
        float4 _S100 = float4(*((&kernelContext_0)->k_1+(_S97 + 32U + _S43)));
        float4 _S101 = float4(*((&kernelContext_0)->k_1+(_S97 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[7U][lane_0] = fma(_S101.w, qb_0[3U].w, fma(_S101.z, qb_0[3U].z, fma(_S101.y, qb_0[3U].y, fma(_S101.x, qb_0[3U].x, fma(_S100.w, qb_0[2U].w, fma(_S100.z, qb_0[2U].z, fma(_S100.y, qb_0[2U].y, fma(_S100.x, qb_0[2U].x, fma(_S99.w, qb_0[1U].w, fma(_S99.z, qb_0[1U].z, fma(_S99.y, qb_0[1U].y, fma(_S99.x, qb_0[1U].x, fma(_S98.w, qb_0[0U].w, fma(_S98.z, qb_0[0U].z, fma(_S98.y, qb_0[0U].y, fma(_S98.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S102 = 16U + h_0;
        uint _S103 = _S53 + min(_S102, _S54) * 64U;
        float4 _S104 = float4(*((&kernelContext_0)->k_1+(_S103 + _S43)));
        float4 _S105 = float4(*((&kernelContext_0)->k_1+(_S103 + 16U + _S43)));
        float4 _S106 = float4(*((&kernelContext_0)->k_1+(_S103 + 32U + _S43)));
        float4 _S107 = float4(*((&kernelContext_0)->k_1+(_S103 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[8U][lane_0] = fma(_S107.w, qb_0[3U].w, fma(_S107.z, qb_0[3U].z, fma(_S107.y, qb_0[3U].y, fma(_S107.x, qb_0[3U].x, fma(_S106.w, qb_0[2U].w, fma(_S106.z, qb_0[2U].z, fma(_S106.y, qb_0[2U].y, fma(_S106.x, qb_0[2U].x, fma(_S105.w, qb_0[1U].w, fma(_S105.z, qb_0[1U].z, fma(_S105.y, qb_0[1U].y, fma(_S105.x, qb_0[1U].x, fma(_S104.w, qb_0[0U].w, fma(_S104.z, qb_0[0U].z, fma(_S104.y, qb_0[0U].y, fma(_S104.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S108 = 18U + h_0;
        uint _S109 = _S53 + min(_S108, _S54) * 64U;
        float4 _S110 = float4(*((&kernelContext_0)->k_1+(_S109 + _S43)));
        float4 _S111 = float4(*((&kernelContext_0)->k_1+(_S109 + 16U + _S43)));
        float4 _S112 = float4(*((&kernelContext_0)->k_1+(_S109 + 32U + _S43)));
        float4 _S113 = float4(*((&kernelContext_0)->k_1+(_S109 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[9U][lane_0] = fma(_S113.w, qb_0[3U].w, fma(_S113.z, qb_0[3U].z, fma(_S113.y, qb_0[3U].y, fma(_S113.x, qb_0[3U].x, fma(_S112.w, qb_0[2U].w, fma(_S112.z, qb_0[2U].z, fma(_S112.y, qb_0[2U].y, fma(_S112.x, qb_0[2U].x, fma(_S111.w, qb_0[1U].w, fma(_S111.z, qb_0[1U].z, fma(_S111.y, qb_0[1U].y, fma(_S111.x, qb_0[1U].x, fma(_S110.w, qb_0[0U].w, fma(_S110.z, qb_0[0U].z, fma(_S110.y, qb_0[0U].y, fma(_S110.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S114 = 20U + h_0;
        uint _S115 = _S53 + min(_S114, _S54) * 64U;
        float4 _S116 = float4(*((&kernelContext_0)->k_1+(_S115 + _S43)));
        float4 _S117 = float4(*((&kernelContext_0)->k_1+(_S115 + 16U + _S43)));
        float4 _S118 = float4(*((&kernelContext_0)->k_1+(_S115 + 32U + _S43)));
        float4 _S119 = float4(*((&kernelContext_0)->k_1+(_S115 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[10U][lane_0] = fma(_S119.w, qb_0[3U].w, fma(_S119.z, qb_0[3U].z, fma(_S119.y, qb_0[3U].y, fma(_S119.x, qb_0[3U].x, fma(_S118.w, qb_0[2U].w, fma(_S118.z, qb_0[2U].z, fma(_S118.y, qb_0[2U].y, fma(_S118.x, qb_0[2U].x, fma(_S117.w, qb_0[1U].w, fma(_S117.z, qb_0[1U].z, fma(_S117.y, qb_0[1U].y, fma(_S117.x, qb_0[1U].x, fma(_S116.w, qb_0[0U].w, fma(_S116.z, qb_0[0U].z, fma(_S116.y, qb_0[0U].y, fma(_S116.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S120 = 22U + h_0;
        uint _S121 = _S53 + min(_S120, _S54) * 64U;
        float4 _S122 = float4(*((&kernelContext_0)->k_1+(_S121 + _S43)));
        float4 _S123 = float4(*((&kernelContext_0)->k_1+(_S121 + 16U + _S43)));
        float4 _S124 = float4(*((&kernelContext_0)->k_1+(_S121 + 32U + _S43)));
        float4 _S125 = float4(*((&kernelContext_0)->k_1+(_S121 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[11U][lane_0] = fma(_S125.w, qb_0[3U].w, fma(_S125.z, qb_0[3U].z, fma(_S125.y, qb_0[3U].y, fma(_S125.x, qb_0[3U].x, fma(_S124.w, qb_0[2U].w, fma(_S124.z, qb_0[2U].z, fma(_S124.y, qb_0[2U].y, fma(_S124.x, qb_0[2U].x, fma(_S123.w, qb_0[1U].w, fma(_S123.z, qb_0[1U].z, fma(_S123.y, qb_0[1U].y, fma(_S123.x, qb_0[1U].x, fma(_S122.w, qb_0[0U].w, fma(_S122.z, qb_0[0U].z, fma(_S122.y, qb_0[0U].y, fma(_S122.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S126 = 24U + h_0;
        uint _S127 = _S53 + min(_S126, _S54) * 64U;
        float4 _S128 = float4(*((&kernelContext_0)->k_1+(_S127 + _S43)));
        float4 _S129 = float4(*((&kernelContext_0)->k_1+(_S127 + 16U + _S43)));
        float4 _S130 = float4(*((&kernelContext_0)->k_1+(_S127 + 32U + _S43)));
        float4 _S131 = float4(*((&kernelContext_0)->k_1+(_S127 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[12U][lane_0] = fma(_S131.w, qb_0[3U].w, fma(_S131.z, qb_0[3U].z, fma(_S131.y, qb_0[3U].y, fma(_S131.x, qb_0[3U].x, fma(_S130.w, qb_0[2U].w, fma(_S130.z, qb_0[2U].z, fma(_S130.y, qb_0[2U].y, fma(_S130.x, qb_0[2U].x, fma(_S129.w, qb_0[1U].w, fma(_S129.z, qb_0[1U].z, fma(_S129.y, qb_0[1U].y, fma(_S129.x, qb_0[1U].x, fma(_S128.w, qb_0[0U].w, fma(_S128.z, qb_0[0U].z, fma(_S128.y, qb_0[0U].y, fma(_S128.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S132 = 26U + h_0;
        uint _S133 = _S53 + min(_S132, _S54) * 64U;
        float4 _S134 = float4(*((&kernelContext_0)->k_1+(_S133 + _S43)));
        float4 _S135 = float4(*((&kernelContext_0)->k_1+(_S133 + 16U + _S43)));
        float4 _S136 = float4(*((&kernelContext_0)->k_1+(_S133 + 32U + _S43)));
        float4 _S137 = float4(*((&kernelContext_0)->k_1+(_S133 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[13U][lane_0] = fma(_S137.w, qb_0[3U].w, fma(_S137.z, qb_0[3U].z, fma(_S137.y, qb_0[3U].y, fma(_S137.x, qb_0[3U].x, fma(_S136.w, qb_0[2U].w, fma(_S136.z, qb_0[2U].z, fma(_S136.y, qb_0[2U].y, fma(_S136.x, qb_0[2U].x, fma(_S135.w, qb_0[1U].w, fma(_S135.z, qb_0[1U].z, fma(_S135.y, qb_0[1U].y, fma(_S135.x, qb_0[1U].x, fma(_S134.w, qb_0[0U].w, fma(_S134.z, qb_0[0U].z, fma(_S134.y, qb_0[0U].y, fma(_S134.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S138 = 28U + h_0;
        uint _S139 = _S53 + min(_S138, _S54) * 64U;
        float4 _S140 = float4(*((&kernelContext_0)->k_1+(_S139 + _S43)));
        float4 _S141 = float4(*((&kernelContext_0)->k_1+(_S139 + 16U + _S43)));
        float4 _S142 = float4(*((&kernelContext_0)->k_1+(_S139 + 32U + _S43)));
        float4 _S143 = float4(*((&kernelContext_0)->k_1+(_S139 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[14U][lane_0] = fma(_S143.w, qb_0[3U].w, fma(_S143.z, qb_0[3U].z, fma(_S143.y, qb_0[3U].y, fma(_S143.x, qb_0[3U].x, fma(_S142.w, qb_0[2U].w, fma(_S142.z, qb_0[2U].z, fma(_S142.y, qb_0[2U].y, fma(_S142.x, qb_0[2U].x, fma(_S141.w, qb_0[1U].w, fma(_S141.z, qb_0[1U].z, fma(_S141.y, qb_0[1U].y, fma(_S141.x, qb_0[1U].x, fma(_S140.w, qb_0[0U].w, fma(_S140.z, qb_0[0U].z, fma(_S140.y, qb_0[0U].y, fma(_S140.x, qb_0[0U].x, 0.0))))))))))))))));
        uint _S144 = 30U + h_0;
        uint _S145 = _S53 + min(_S144, _S54) * 64U;
        float4 _S146 = float4(*((&kernelContext_0)->k_1+(_S145 + _S43)));
        float4 _S147 = float4(*((&kernelContext_0)->k_1+(_S145 + 16U + _S43)));
        float4 _S148 = float4(*((&kernelContext_0)->k_1+(_S145 + 32U + _S43)));
        float4 _S149 = float4(*((&kernelContext_0)->k_1+(_S145 + 48U + _S43)));
        (*(&kernelContext_0)->chains_0)[15U][lane_0] = fma(_S149.w, qb_0[3U].w, fma(_S149.z, qb_0[3U].z, fma(_S149.y, qb_0[3U].y, fma(_S149.x, qb_0[3U].x, fma(_S148.w, qb_0[2U].w, fma(_S148.z, qb_0[2U].z, fma(_S148.y, qb_0[2U].y, fma(_S148.x, qb_0[2U].x, fma(_S147.w, qb_0[1U].w, fma(_S147.z, qb_0[1U].z, fma(_S147.y, qb_0[1U].y, fma(_S147.x, qb_0[1U].x, fma(_S146.w, qb_0[0U].w, fma(_S146.z, qb_0[0U].z, fma(_S146.y, qb_0[0U].y, fma(_S146.x, qb_0[0U].x, 0.0))))))))))))))));
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(16)> tree_0;
        uint _S150 = 16U * (lane_0 % 2U);
        float _S151 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150];
        tree_0[0U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150];
        float _S152 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 1U];
        tree_0[1U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 1U];
        float _S153 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 2U];
        tree_0[2U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 2U];
        float _S154 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 3U];
        tree_0[3U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 3U];
        float _S155 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 4U];
        tree_0[4U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 4U];
        float _S156 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 5U];
        tree_0[5U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 5U];
        float _S157 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 6U];
        tree_0[6U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 6U];
        float _S158 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 7U];
        tree_0[7U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 7U];
        float _S159 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 8U];
        tree_0[8U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 8U];
        float _S160 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 9U];
        tree_0[9U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 9U];
        float _S161 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 10U];
        tree_0[10U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 10U];
        float _S162 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 11U];
        tree_0[11U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 11U];
        float _S163 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 12U];
        tree_0[12U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 12U];
        float _S164 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 13U];
        tree_0[13U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 13U];
        float _S165 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 14U];
        tree_0[14U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 14U];
        float _S166 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 15U];
        tree_0[15U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S150 + 15U];
        float _S167 = _S151 + _S159;
        float _S168 = _S152 + _S160;
        float _S169 = _S153 + _S161;
        float _S170 = _S154 + _S162;
        float _S171 = _S155 + _S163;
        tree_0[4U] = _S171;
        float _S172 = _S156 + _S164;
        tree_0[5U] = _S172;
        float _S173 = _S157 + _S165;
        tree_0[6U] = _S173;
        float _S174 = _S158 + _S166;
        tree_0[7U] = _S174;
        float _S175 = _S167 + _S171;
        float _S176 = _S168 + _S172;
        float _S177 = _S169 + _S173;
        tree_0[2U] = _S177;
        float _S178 = _S170 + _S174;
        tree_0[3U] = _S178;
        tree_0[0U] = _S175 + _S177;
        tree_0[1U] = _S176 + _S178;
        float sj_0 = tree_0[int(0)] + tree_0[int(1)];
        uint kj_0 = base_0 + lane_0;
        bool _S179;
        if(kj_0 >= _S48)
        {
            _S179 = kj_0 < _S49;
        }
        else
        {
            _S179 = false;
        }
        float s_0;
        if(_S179)
        {
            s_0 = fma(sj_0, (&kernelContext_0)->p_4->scale_0, 0.0);
        }
        else
        {
            s_0 = _S44;
        }
        (*(&kernelContext_0)->exchange_0)[lane_0] = s_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        float _S180 = max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(M_0, (*(&kernelContext_0)->exchange_0)[0U]), (*(&kernelContext_0)->exchange_0)[1U]), (*(&kernelContext_0)->exchange_0)[2U]), (*(&kernelContext_0)->exchange_0)[3U]), (*(&kernelContext_0)->exchange_0)[4U]), (*(&kernelContext_0)->exchange_0)[5U]), (*(&kernelContext_0)->exchange_0)[6U]), (*(&kernelContext_0)->exchange_0)[7U]), (*(&kernelContext_0)->exchange_0)[8U]), (*(&kernelContext_0)->exchange_0)[9U]), (*(&kernelContext_0)->exchange_0)[10U]), (*(&kernelContext_0)->exchange_0)[11U]), (*(&kernelContext_0)->exchange_0)[12U]), (*(&kernelContext_0)->exchange_0)[13U]), (*(&kernelContext_0)->exchange_0)[14U]), (*(&kernelContext_0)->exchange_0)[15U]), (*(&kernelContext_0)->exchange_0)[16U]), (*(&kernelContext_0)->exchange_0)[17U]), (*(&kernelContext_0)->exchange_0)[18U]), (*(&kernelContext_0)->exchange_0)[19U]), (*(&kernelContext_0)->exchange_0)[20U]), (*(&kernelContext_0)->exchange_0)[21U]), (*(&kernelContext_0)->exchange_0)[22U]), (*(&kernelContext_0)->exchange_0)[23U]), (*(&kernelContext_0)->exchange_0)[24U]), (*(&kernelContext_0)->exchange_0)[25U]), (*(&kernelContext_0)->exchange_0)[26U]), (*(&kernelContext_0)->exchange_0)[27U]), (*(&kernelContext_0)->exchange_0)[28U]), (*(&kernelContext_0)->exchange_0)[29U]), (*(&kernelContext_0)->exchange_0)[30U]), (*(&kernelContext_0)->exchange_0)[31U]);
        float ms_0 = decodePExp_0(M_0 - _S180);
        float pj_0 = decodePExp_0(s_0 - _S180);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        (*(&kernelContext_0)->exchange_0)[lane_0] = pj_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(32)> sum_0;
        sum_0[0U] = (*(&kernelContext_0)->exchange_0)[0U];
        sum_0[1U] = (*(&kernelContext_0)->exchange_0)[1U];
        sum_0[2U] = (*(&kernelContext_0)->exchange_0)[2U];
        sum_0[3U] = (*(&kernelContext_0)->exchange_0)[3U];
        sum_0[4U] = (*(&kernelContext_0)->exchange_0)[4U];
        sum_0[5U] = (*(&kernelContext_0)->exchange_0)[5U];
        sum_0[6U] = (*(&kernelContext_0)->exchange_0)[6U];
        sum_0[7U] = (*(&kernelContext_0)->exchange_0)[7U];
        sum_0[8U] = (*(&kernelContext_0)->exchange_0)[8U];
        sum_0[9U] = (*(&kernelContext_0)->exchange_0)[9U];
        sum_0[10U] = (*(&kernelContext_0)->exchange_0)[10U];
        sum_0[11U] = (*(&kernelContext_0)->exchange_0)[11U];
        sum_0[12U] = (*(&kernelContext_0)->exchange_0)[12U];
        sum_0[13U] = (*(&kernelContext_0)->exchange_0)[13U];
        sum_0[14U] = (*(&kernelContext_0)->exchange_0)[14U];
        sum_0[15U] = (*(&kernelContext_0)->exchange_0)[15U];
        sum_0[16U] = (*(&kernelContext_0)->exchange_0)[16U];
        sum_0[17U] = (*(&kernelContext_0)->exchange_0)[17U];
        sum_0[18U] = (*(&kernelContext_0)->exchange_0)[18U];
        sum_0[19U] = (*(&kernelContext_0)->exchange_0)[19U];
        sum_0[20U] = (*(&kernelContext_0)->exchange_0)[20U];
        sum_0[21U] = (*(&kernelContext_0)->exchange_0)[21U];
        sum_0[22U] = (*(&kernelContext_0)->exchange_0)[22U];
        sum_0[23U] = (*(&kernelContext_0)->exchange_0)[23U];
        sum_0[24U] = (*(&kernelContext_0)->exchange_0)[24U];
        sum_0[25U] = (*(&kernelContext_0)->exchange_0)[25U];
        sum_0[26U] = (*(&kernelContext_0)->exchange_0)[26U];
        sum_0[27U] = (*(&kernelContext_0)->exchange_0)[27U];
        sum_0[28U] = (*(&kernelContext_0)->exchange_0)[28U];
        sum_0[29U] = (*(&kernelContext_0)->exchange_0)[29U];
        sum_0[30U] = (*(&kernelContext_0)->exchange_0)[30U];
        sum_0[31U] = (*(&kernelContext_0)->exchange_0)[31U];
        float _S181 = S_0 * ms_0;
        thread array<float, int(32)> _S182 = sum_0;
        float _S183 = decodePTree32_0(&_S182);
        float _S184 = _S181 + _S183;
        float4 _S185 = float4(ms_0) ;
        O_0[0U] = O_0[0U] * _S185;
        O_0[1U] = O_0[1U] * _S185;
        O_0[2U] = O_0[2U] * _S185;
        O_0[3U] = O_0[3U] * _S185;
        thread array<float4, int(4)> acc_0;
        acc_0[0U] = _S46;
        acc_0[1U] = _S46;
        acc_0[2U] = _S46;
        acc_0[3U] = _S46;
        float _S186 = (*(&kernelContext_0)->exchange_0)[h_0];
        if((base_0 + h_0) < _S41)
        {
            uint _S187 = _S53 + h_0 * 64U;
            float4 _S188 = float4(_S186, _S186, _S186, _S186);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S187 + _S43))), _S188, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S187 + 16U + _S43))), _S188, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S187 + 32U + _S43))), _S188, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S187 + 48U + _S43))), _S188, acc_0[3U]);
        }
        float _S189 = (*(&kernelContext_0)->exchange_0)[_S60];
        if((base_0 + 2U + h_0) < _S41)
        {
            uint _S190 = _S53 + _S60 * 64U;
            float4 _S191 = float4(_S189, _S189, _S189, _S189);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S190 + _S43))), _S191, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S190 + 16U + _S43))), _S191, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S190 + 32U + _S43))), _S191, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S190 + 48U + _S43))), _S191, acc_0[3U]);
        }
        float _S192 = (*(&kernelContext_0)->exchange_0)[_S66];
        if((base_0 + 4U + h_0) < _S41)
        {
            uint _S193 = _S53 + _S66 * 64U;
            float4 _S194 = float4(_S192, _S192, _S192, _S192);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S193 + _S43))), _S194, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S193 + 16U + _S43))), _S194, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S193 + 32U + _S43))), _S194, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S193 + 48U + _S43))), _S194, acc_0[3U]);
        }
        float _S195 = (*(&kernelContext_0)->exchange_0)[_S72];
        if((base_0 + 6U + h_0) < _S41)
        {
            uint _S196 = _S53 + _S72 * 64U;
            float4 _S197 = float4(_S195, _S195, _S195, _S195);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S196 + _S43))), _S197, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S196 + 16U + _S43))), _S197, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S196 + 32U + _S43))), _S197, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S196 + 48U + _S43))), _S197, acc_0[3U]);
        }
        float _S198 = (*(&kernelContext_0)->exchange_0)[_S78];
        if((base_0 + 8U + h_0) < _S41)
        {
            uint _S199 = _S53 + _S78 * 64U;
            float4 _S200 = float4(_S198, _S198, _S198, _S198);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S199 + _S43))), _S200, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S199 + 16U + _S43))), _S200, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S199 + 32U + _S43))), _S200, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S199 + 48U + _S43))), _S200, acc_0[3U]);
        }
        float _S201 = (*(&kernelContext_0)->exchange_0)[_S84];
        if((base_0 + 10U + h_0) < _S41)
        {
            uint _S202 = _S53 + _S84 * 64U;
            float4 _S203 = float4(_S201, _S201, _S201, _S201);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S202 + _S43))), _S203, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S202 + 16U + _S43))), _S203, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S202 + 32U + _S43))), _S203, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S202 + 48U + _S43))), _S203, acc_0[3U]);
        }
        float _S204 = (*(&kernelContext_0)->exchange_0)[_S90];
        if((base_0 + 12U + h_0) < _S41)
        {
            uint _S205 = _S53 + _S90 * 64U;
            float4 _S206 = float4(_S204, _S204, _S204, _S204);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S205 + _S43))), _S206, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S205 + 16U + _S43))), _S206, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S205 + 32U + _S43))), _S206, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S205 + 48U + _S43))), _S206, acc_0[3U]);
        }
        float _S207 = (*(&kernelContext_0)->exchange_0)[_S96];
        if((base_0 + 14U + h_0) < _S41)
        {
            uint _S208 = _S53 + _S96 * 64U;
            float4 _S209 = float4(_S207, _S207, _S207, _S207);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S208 + _S43))), _S209, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S208 + 16U + _S43))), _S209, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S208 + 32U + _S43))), _S209, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S208 + 48U + _S43))), _S209, acc_0[3U]);
        }
        float _S210 = (*(&kernelContext_0)->exchange_0)[_S102];
        if((base_0 + 16U + h_0) < _S41)
        {
            uint _S211 = _S53 + _S102 * 64U;
            float4 _S212 = float4(_S210, _S210, _S210, _S210);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S211 + _S43))), _S212, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S211 + 16U + _S43))), _S212, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S211 + 32U + _S43))), _S212, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S211 + 48U + _S43))), _S212, acc_0[3U]);
        }
        float _S213 = (*(&kernelContext_0)->exchange_0)[_S108];
        if((base_0 + 18U + h_0) < _S41)
        {
            uint _S214 = _S53 + _S108 * 64U;
            float4 _S215 = float4(_S213, _S213, _S213, _S213);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S214 + _S43))), _S215, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S214 + 16U + _S43))), _S215, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S214 + 32U + _S43))), _S215, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S214 + 48U + _S43))), _S215, acc_0[3U]);
        }
        float _S216 = (*(&kernelContext_0)->exchange_0)[_S114];
        if((base_0 + 20U + h_0) < _S41)
        {
            uint _S217 = _S53 + _S114 * 64U;
            float4 _S218 = float4(_S216, _S216, _S216, _S216);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S217 + _S43))), _S218, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S217 + 16U + _S43))), _S218, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S217 + 32U + _S43))), _S218, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S217 + 48U + _S43))), _S218, acc_0[3U]);
        }
        float _S219 = (*(&kernelContext_0)->exchange_0)[_S120];
        if((base_0 + 22U + h_0) < _S41)
        {
            uint _S220 = _S53 + _S120 * 64U;
            float4 _S221 = float4(_S219, _S219, _S219, _S219);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S220 + _S43))), _S221, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S220 + 16U + _S43))), _S221, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S220 + 32U + _S43))), _S221, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S220 + 48U + _S43))), _S221, acc_0[3U]);
        }
        float _S222 = (*(&kernelContext_0)->exchange_0)[_S126];
        if((base_0 + 24U + h_0) < _S41)
        {
            uint _S223 = _S53 + _S126 * 64U;
            float4 _S224 = float4(_S222, _S222, _S222, _S222);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S223 + _S43))), _S224, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S223 + 16U + _S43))), _S224, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S223 + 32U + _S43))), _S224, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S223 + 48U + _S43))), _S224, acc_0[3U]);
        }
        float _S225 = (*(&kernelContext_0)->exchange_0)[_S132];
        if((base_0 + 26U + h_0) < _S41)
        {
            uint _S226 = _S53 + _S132 * 64U;
            float4 _S227 = float4(_S225, _S225, _S225, _S225);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S226 + _S43))), _S227, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S226 + 16U + _S43))), _S227, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S226 + 32U + _S43))), _S227, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S226 + 48U + _S43))), _S227, acc_0[3U]);
        }
        float _S228 = (*(&kernelContext_0)->exchange_0)[_S138];
        if((base_0 + 28U + h_0) < _S41)
        {
            uint _S229 = _S53 + _S138 * 64U;
            float4 _S230 = float4(_S228, _S228, _S228, _S228);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S229 + _S43))), _S230, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S229 + 16U + _S43))), _S230, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S229 + 32U + _S43))), _S230, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S229 + 48U + _S43))), _S230, acc_0[3U]);
        }
        float _S231 = (*(&kernelContext_0)->exchange_0)[_S144];
        if((base_0 + 30U + h_0) < _S41)
        {
            uint _S232 = _S53 + _S144 * 64U;
            float4 _S233 = float4(_S231, _S231, _S231, _S231);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S232 + _S43))), _S233, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S232 + 16U + _S43))), _S233, acc_0[1U]);
            acc_0[2U] = fma(float4(*((&kernelContext_0)->v_1+(_S232 + 32U + _S43))), _S233, acc_0[2U]);
            acc_0[3U] = fma(float4(*((&kernelContext_0)->v_1+(_S232 + 48U + _S43))), _S233, acc_0[3U]);
        }
        if(h_0 == 1U)
        {
            (*(&kernelContext_0)->upper_0)[0U][_S43] = acc_0[0U];
            (*(&kernelContext_0)->upper_0)[1U][_S43] = acc_0[1U];
            (*(&kernelContext_0)->upper_0)[2U][_S43] = acc_0[2U];
            (*(&kernelContext_0)->upper_0)[3U][_S43] = acc_0[3U];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(h_0 == 0U)
        {
            O_0[0U] = O_0[0U] + (acc_0[0U] + (*(&kernelContext_0)->upper_0)[0U][_S43]);
            O_0[1U] = O_0[1U] + (acc_0[1U] + (*(&kernelContext_0)->upper_0)[1U][_S43]);
            O_0[2U] = O_0[2U] + (acc_0[2U] + (*(&kernelContext_0)->upper_0)[2U][_S43]);
            O_0[3U] = O_0[3U] + (acc_0[3U] + (*(&kernelContext_0)->upper_0)[3U][_S43]);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        M_0 = _S180;
        S_0 = _S184;
        c_1 = c_1 + _S40;
    }
    uint _S234 = decodePSlot_0((&kernelContext_0)->p_4, row_2, head_1, t_1);
    if(lane_0 == 0U)
    {
        uint _S235 = 2U * _S234;
        *((&kernelContext_0)->partials_0+_S235) = M_0;
        *((&kernelContext_0)->partials_0+(_S235 + 1U)) = S_0;
    }
    if(h_0 == 0U)
    {
        uint _S236 = decodePAccBase_0((&kernelContext_0)->p_4);
        uint _S237 = _S236 + _S234 * 256U;
        uint _S238 = _S237 + 4U * _S43;
        *((&kernelContext_0)->partials_0+_S238) = O_0[0U].x;
        *((&kernelContext_0)->partials_0+(_S238 + 1U)) = O_0[0U].y;
        *((&kernelContext_0)->partials_0+(_S238 + 2U)) = O_0[0U].z;
        *((&kernelContext_0)->partials_0+(_S238 + 3U)) = O_0[0U].w;
        uint _S239 = _S237 + 4U * (16U + _S43);
        *((&kernelContext_0)->partials_0+_S239) = O_0[1U].x;
        *((&kernelContext_0)->partials_0+(_S239 + 1U)) = O_0[1U].y;
        *((&kernelContext_0)->partials_0+(_S239 + 2U)) = O_0[1U].z;
        *((&kernelContext_0)->partials_0+(_S239 + 3U)) = O_0[1U].w;
        uint _S240 = _S237 + 4U * (32U + _S43);
        *((&kernelContext_0)->partials_0+_S240) = O_0[2U].x;
        *((&kernelContext_0)->partials_0+(_S240 + 1U)) = O_0[2U].y;
        *((&kernelContext_0)->partials_0+(_S240 + 2U)) = O_0[2U].z;
        *((&kernelContext_0)->partials_0+(_S240 + 3U)) = O_0[2U].w;
        uint _S241 = _S237 + 4U * (48U + _S43);
        *((&kernelContext_0)->partials_0+_S241) = O_0[3U].x;
        *((&kernelContext_0)->partials_0+(_S241 + 1U)) = O_0[3U].y;
        *((&kernelContext_0)->partials_0+(_S241 + 2U)) = O_0[3U].z;
        *((&kernelContext_0)->partials_0+(_S241 + 3U)) = O_0[3U].w;
    }
    return;
}

