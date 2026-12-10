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
    array<array<float4, int(16)>, int(2)> threadgroup* upper_0;
};

[[kernel]] void attn_decode3p_128(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], DecodePParams_0 constant* p_5 [[buffer(5)]], half4 device* q_1 [[buffer(0)]], uint device* table_1 [[buffer(4)]], half4 device* k_2 [[buffer(1)]], half4 device* v_2 [[buffer(2)]], float device* partials_1 [[buffer(3)]])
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
    threadgroup array<array<float4, int(16)>, int(2)> upper_1;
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
    thread array<float4, int(2)> qb_0;
    qb_0[0U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 32U + _S43)));
    qb_0[1U] = float4(*((&kernelContext_0)->q_0+((head_1 * (&kernelContext_0)->p_4->queries_0 + row_2) * 32U + 16U + _S43)));
    float _S45 = (as_type<float>((4278190079U)));
    thread array<float4, int(2)> O_0;
    float4 _S46 = float4(0.0, 0.0, 0.0, 0.0);
    O_0[0U] = _S46;
    O_0[1U] = _S46;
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
        uint _S53 = (_S51 + _S52) * 32U;
        uint _S54 = _S41 - 1U - base_0;
        uint _S55 = _S53 + min(h_0, _S54) * 32U;
        float4 _S56 = float4(*((&kernelContext_0)->k_1+(_S55 + _S43)));
        float4 _S57 = float4(*((&kernelContext_0)->k_1+(_S55 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[0U][lane_0] = fma(_S57.w, qb_0[1U].w, fma(_S57.z, qb_0[1U].z, fma(_S57.y, qb_0[1U].y, fma(_S57.x, qb_0[1U].x, fma(_S56.w, qb_0[0U].w, fma(_S56.z, qb_0[0U].z, fma(_S56.y, qb_0[0U].y, fma(_S56.x, qb_0[0U].x, 0.0))))))));
        uint _S58 = 2U + h_0;
        uint _S59 = _S53 + min(_S58, _S54) * 32U;
        float4 _S60 = float4(*((&kernelContext_0)->k_1+(_S59 + _S43)));
        float4 _S61 = float4(*((&kernelContext_0)->k_1+(_S59 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[1U][lane_0] = fma(_S61.w, qb_0[1U].w, fma(_S61.z, qb_0[1U].z, fma(_S61.y, qb_0[1U].y, fma(_S61.x, qb_0[1U].x, fma(_S60.w, qb_0[0U].w, fma(_S60.z, qb_0[0U].z, fma(_S60.y, qb_0[0U].y, fma(_S60.x, qb_0[0U].x, 0.0))))))));
        uint _S62 = 4U + h_0;
        uint _S63 = _S53 + min(_S62, _S54) * 32U;
        float4 _S64 = float4(*((&kernelContext_0)->k_1+(_S63 + _S43)));
        float4 _S65 = float4(*((&kernelContext_0)->k_1+(_S63 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[2U][lane_0] = fma(_S65.w, qb_0[1U].w, fma(_S65.z, qb_0[1U].z, fma(_S65.y, qb_0[1U].y, fma(_S65.x, qb_0[1U].x, fma(_S64.w, qb_0[0U].w, fma(_S64.z, qb_0[0U].z, fma(_S64.y, qb_0[0U].y, fma(_S64.x, qb_0[0U].x, 0.0))))))));
        uint _S66 = 6U + h_0;
        uint _S67 = _S53 + min(_S66, _S54) * 32U;
        float4 _S68 = float4(*((&kernelContext_0)->k_1+(_S67 + _S43)));
        float4 _S69 = float4(*((&kernelContext_0)->k_1+(_S67 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[3U][lane_0] = fma(_S69.w, qb_0[1U].w, fma(_S69.z, qb_0[1U].z, fma(_S69.y, qb_0[1U].y, fma(_S69.x, qb_0[1U].x, fma(_S68.w, qb_0[0U].w, fma(_S68.z, qb_0[0U].z, fma(_S68.y, qb_0[0U].y, fma(_S68.x, qb_0[0U].x, 0.0))))))));
        uint _S70 = 8U + h_0;
        uint _S71 = _S53 + min(_S70, _S54) * 32U;
        float4 _S72 = float4(*((&kernelContext_0)->k_1+(_S71 + _S43)));
        float4 _S73 = float4(*((&kernelContext_0)->k_1+(_S71 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[4U][lane_0] = fma(_S73.w, qb_0[1U].w, fma(_S73.z, qb_0[1U].z, fma(_S73.y, qb_0[1U].y, fma(_S73.x, qb_0[1U].x, fma(_S72.w, qb_0[0U].w, fma(_S72.z, qb_0[0U].z, fma(_S72.y, qb_0[0U].y, fma(_S72.x, qb_0[0U].x, 0.0))))))));
        uint _S74 = 10U + h_0;
        uint _S75 = _S53 + min(_S74, _S54) * 32U;
        float4 _S76 = float4(*((&kernelContext_0)->k_1+(_S75 + _S43)));
        float4 _S77 = float4(*((&kernelContext_0)->k_1+(_S75 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[5U][lane_0] = fma(_S77.w, qb_0[1U].w, fma(_S77.z, qb_0[1U].z, fma(_S77.y, qb_0[1U].y, fma(_S77.x, qb_0[1U].x, fma(_S76.w, qb_0[0U].w, fma(_S76.z, qb_0[0U].z, fma(_S76.y, qb_0[0U].y, fma(_S76.x, qb_0[0U].x, 0.0))))))));
        uint _S78 = 12U + h_0;
        uint _S79 = _S53 + min(_S78, _S54) * 32U;
        float4 _S80 = float4(*((&kernelContext_0)->k_1+(_S79 + _S43)));
        float4 _S81 = float4(*((&kernelContext_0)->k_1+(_S79 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[6U][lane_0] = fma(_S81.w, qb_0[1U].w, fma(_S81.z, qb_0[1U].z, fma(_S81.y, qb_0[1U].y, fma(_S81.x, qb_0[1U].x, fma(_S80.w, qb_0[0U].w, fma(_S80.z, qb_0[0U].z, fma(_S80.y, qb_0[0U].y, fma(_S80.x, qb_0[0U].x, 0.0))))))));
        uint _S82 = 14U + h_0;
        uint _S83 = _S53 + min(_S82, _S54) * 32U;
        float4 _S84 = float4(*((&kernelContext_0)->k_1+(_S83 + _S43)));
        float4 _S85 = float4(*((&kernelContext_0)->k_1+(_S83 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[7U][lane_0] = fma(_S85.w, qb_0[1U].w, fma(_S85.z, qb_0[1U].z, fma(_S85.y, qb_0[1U].y, fma(_S85.x, qb_0[1U].x, fma(_S84.w, qb_0[0U].w, fma(_S84.z, qb_0[0U].z, fma(_S84.y, qb_0[0U].y, fma(_S84.x, qb_0[0U].x, 0.0))))))));
        uint _S86 = 16U + h_0;
        uint _S87 = _S53 + min(_S86, _S54) * 32U;
        float4 _S88 = float4(*((&kernelContext_0)->k_1+(_S87 + _S43)));
        float4 _S89 = float4(*((&kernelContext_0)->k_1+(_S87 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[8U][lane_0] = fma(_S89.w, qb_0[1U].w, fma(_S89.z, qb_0[1U].z, fma(_S89.y, qb_0[1U].y, fma(_S89.x, qb_0[1U].x, fma(_S88.w, qb_0[0U].w, fma(_S88.z, qb_0[0U].z, fma(_S88.y, qb_0[0U].y, fma(_S88.x, qb_0[0U].x, 0.0))))))));
        uint _S90 = 18U + h_0;
        uint _S91 = _S53 + min(_S90, _S54) * 32U;
        float4 _S92 = float4(*((&kernelContext_0)->k_1+(_S91 + _S43)));
        float4 _S93 = float4(*((&kernelContext_0)->k_1+(_S91 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[9U][lane_0] = fma(_S93.w, qb_0[1U].w, fma(_S93.z, qb_0[1U].z, fma(_S93.y, qb_0[1U].y, fma(_S93.x, qb_0[1U].x, fma(_S92.w, qb_0[0U].w, fma(_S92.z, qb_0[0U].z, fma(_S92.y, qb_0[0U].y, fma(_S92.x, qb_0[0U].x, 0.0))))))));
        uint _S94 = 20U + h_0;
        uint _S95 = _S53 + min(_S94, _S54) * 32U;
        float4 _S96 = float4(*((&kernelContext_0)->k_1+(_S95 + _S43)));
        float4 _S97 = float4(*((&kernelContext_0)->k_1+(_S95 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[10U][lane_0] = fma(_S97.w, qb_0[1U].w, fma(_S97.z, qb_0[1U].z, fma(_S97.y, qb_0[1U].y, fma(_S97.x, qb_0[1U].x, fma(_S96.w, qb_0[0U].w, fma(_S96.z, qb_0[0U].z, fma(_S96.y, qb_0[0U].y, fma(_S96.x, qb_0[0U].x, 0.0))))))));
        uint _S98 = 22U + h_0;
        uint _S99 = _S53 + min(_S98, _S54) * 32U;
        float4 _S100 = float4(*((&kernelContext_0)->k_1+(_S99 + _S43)));
        float4 _S101 = float4(*((&kernelContext_0)->k_1+(_S99 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[11U][lane_0] = fma(_S101.w, qb_0[1U].w, fma(_S101.z, qb_0[1U].z, fma(_S101.y, qb_0[1U].y, fma(_S101.x, qb_0[1U].x, fma(_S100.w, qb_0[0U].w, fma(_S100.z, qb_0[0U].z, fma(_S100.y, qb_0[0U].y, fma(_S100.x, qb_0[0U].x, 0.0))))))));
        uint _S102 = 24U + h_0;
        uint _S103 = _S53 + min(_S102, _S54) * 32U;
        float4 _S104 = float4(*((&kernelContext_0)->k_1+(_S103 + _S43)));
        float4 _S105 = float4(*((&kernelContext_0)->k_1+(_S103 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[12U][lane_0] = fma(_S105.w, qb_0[1U].w, fma(_S105.z, qb_0[1U].z, fma(_S105.y, qb_0[1U].y, fma(_S105.x, qb_0[1U].x, fma(_S104.w, qb_0[0U].w, fma(_S104.z, qb_0[0U].z, fma(_S104.y, qb_0[0U].y, fma(_S104.x, qb_0[0U].x, 0.0))))))));
        uint _S106 = 26U + h_0;
        uint _S107 = _S53 + min(_S106, _S54) * 32U;
        float4 _S108 = float4(*((&kernelContext_0)->k_1+(_S107 + _S43)));
        float4 _S109 = float4(*((&kernelContext_0)->k_1+(_S107 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[13U][lane_0] = fma(_S109.w, qb_0[1U].w, fma(_S109.z, qb_0[1U].z, fma(_S109.y, qb_0[1U].y, fma(_S109.x, qb_0[1U].x, fma(_S108.w, qb_0[0U].w, fma(_S108.z, qb_0[0U].z, fma(_S108.y, qb_0[0U].y, fma(_S108.x, qb_0[0U].x, 0.0))))))));
        uint _S110 = 28U + h_0;
        uint _S111 = _S53 + min(_S110, _S54) * 32U;
        float4 _S112 = float4(*((&kernelContext_0)->k_1+(_S111 + _S43)));
        float4 _S113 = float4(*((&kernelContext_0)->k_1+(_S111 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[14U][lane_0] = fma(_S113.w, qb_0[1U].w, fma(_S113.z, qb_0[1U].z, fma(_S113.y, qb_0[1U].y, fma(_S113.x, qb_0[1U].x, fma(_S112.w, qb_0[0U].w, fma(_S112.z, qb_0[0U].z, fma(_S112.y, qb_0[0U].y, fma(_S112.x, qb_0[0U].x, 0.0))))))));
        uint _S114 = 30U + h_0;
        uint _S115 = _S53 + min(_S114, _S54) * 32U;
        float4 _S116 = float4(*((&kernelContext_0)->k_1+(_S115 + _S43)));
        float4 _S117 = float4(*((&kernelContext_0)->k_1+(_S115 + 16U + _S43)));
        (*(&kernelContext_0)->chains_0)[15U][lane_0] = fma(_S117.w, qb_0[1U].w, fma(_S117.z, qb_0[1U].z, fma(_S117.y, qb_0[1U].y, fma(_S117.x, qb_0[1U].x, fma(_S116.w, qb_0[0U].w, fma(_S116.z, qb_0[0U].z, fma(_S116.y, qb_0[0U].y, fma(_S116.x, qb_0[0U].x, 0.0))))))));
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(16)> tree_0;
        uint _S118 = 16U * (lane_0 % 2U);
        float _S119 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118];
        tree_0[0U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118];
        float _S120 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 1U];
        tree_0[1U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 1U];
        float _S121 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 2U];
        tree_0[2U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 2U];
        float _S122 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 3U];
        tree_0[3U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 3U];
        float _S123 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 4U];
        tree_0[4U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 4U];
        float _S124 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 5U];
        tree_0[5U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 5U];
        float _S125 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 6U];
        tree_0[6U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 6U];
        float _S126 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 7U];
        tree_0[7U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 7U];
        float _S127 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 8U];
        tree_0[8U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 8U];
        float _S128 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 9U];
        tree_0[9U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 9U];
        float _S129 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 10U];
        tree_0[10U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 10U];
        float _S130 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 11U];
        tree_0[11U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 11U];
        float _S131 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 12U];
        tree_0[12U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 12U];
        float _S132 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 13U];
        tree_0[13U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 13U];
        float _S133 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 14U];
        tree_0[14U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 14U];
        float _S134 = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 15U];
        tree_0[15U] = (*(&kernelContext_0)->chains_0)[lane_0 / 2U][_S118 + 15U];
        float _S135 = _S119 + _S127;
        float _S136 = _S120 + _S128;
        float _S137 = _S121 + _S129;
        float _S138 = _S122 + _S130;
        float _S139 = _S123 + _S131;
        tree_0[4U] = _S139;
        float _S140 = _S124 + _S132;
        tree_0[5U] = _S140;
        float _S141 = _S125 + _S133;
        tree_0[6U] = _S141;
        float _S142 = _S126 + _S134;
        tree_0[7U] = _S142;
        float _S143 = _S135 + _S139;
        float _S144 = _S136 + _S140;
        float _S145 = _S137 + _S141;
        tree_0[2U] = _S145;
        float _S146 = _S138 + _S142;
        tree_0[3U] = _S146;
        tree_0[0U] = _S143 + _S145;
        tree_0[1U] = _S144 + _S146;
        float sj_0 = tree_0[int(0)] + tree_0[int(1)];
        uint kj_0 = base_0 + lane_0;
        bool _S147;
        if(kj_0 >= _S48)
        {
            _S147 = kj_0 < _S49;
        }
        else
        {
            _S147 = false;
        }
        float s_0;
        if(_S147)
        {
            s_0 = fma(sj_0, (&kernelContext_0)->p_4->scale_0, 0.0);
        }
        else
        {
            s_0 = _S44;
        }
        (*(&kernelContext_0)->exchange_0)[lane_0] = s_0;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        float _S148 = max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(M_0, (*(&kernelContext_0)->exchange_0)[0U]), (*(&kernelContext_0)->exchange_0)[1U]), (*(&kernelContext_0)->exchange_0)[2U]), (*(&kernelContext_0)->exchange_0)[3U]), (*(&kernelContext_0)->exchange_0)[4U]), (*(&kernelContext_0)->exchange_0)[5U]), (*(&kernelContext_0)->exchange_0)[6U]), (*(&kernelContext_0)->exchange_0)[7U]), (*(&kernelContext_0)->exchange_0)[8U]), (*(&kernelContext_0)->exchange_0)[9U]), (*(&kernelContext_0)->exchange_0)[10U]), (*(&kernelContext_0)->exchange_0)[11U]), (*(&kernelContext_0)->exchange_0)[12U]), (*(&kernelContext_0)->exchange_0)[13U]), (*(&kernelContext_0)->exchange_0)[14U]), (*(&kernelContext_0)->exchange_0)[15U]), (*(&kernelContext_0)->exchange_0)[16U]), (*(&kernelContext_0)->exchange_0)[17U]), (*(&kernelContext_0)->exchange_0)[18U]), (*(&kernelContext_0)->exchange_0)[19U]), (*(&kernelContext_0)->exchange_0)[20U]), (*(&kernelContext_0)->exchange_0)[21U]), (*(&kernelContext_0)->exchange_0)[22U]), (*(&kernelContext_0)->exchange_0)[23U]), (*(&kernelContext_0)->exchange_0)[24U]), (*(&kernelContext_0)->exchange_0)[25U]), (*(&kernelContext_0)->exchange_0)[26U]), (*(&kernelContext_0)->exchange_0)[27U]), (*(&kernelContext_0)->exchange_0)[28U]), (*(&kernelContext_0)->exchange_0)[29U]), (*(&kernelContext_0)->exchange_0)[30U]), (*(&kernelContext_0)->exchange_0)[31U]);
        float ms_0 = decodePExp_0(M_0 - _S148);
        float pj_0 = decodePExp_0(s_0 - _S148);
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
        float _S149 = S_0 * ms_0;
        thread array<float, int(32)> _S150 = sum_0;
        float _S151 = decodePTree32_0(&_S150);
        float _S152 = _S149 + _S151;
        float4 _S153 = float4(ms_0) ;
        O_0[0U] = O_0[0U] * _S153;
        O_0[1U] = O_0[1U] * _S153;
        thread array<float4, int(2)> acc_0;
        acc_0[0U] = _S46;
        acc_0[1U] = _S46;
        float _S154 = (*(&kernelContext_0)->exchange_0)[h_0];
        if((base_0 + h_0) < _S41)
        {
            uint _S155 = _S53 + h_0 * 32U;
            float4 _S156 = float4(_S154, _S154, _S154, _S154);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S155 + _S43))), _S156, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S155 + 16U + _S43))), _S156, acc_0[1U]);
        }
        float _S157 = (*(&kernelContext_0)->exchange_0)[_S58];
        if((base_0 + 2U + h_0) < _S41)
        {
            uint _S158 = _S53 + _S58 * 32U;
            float4 _S159 = float4(_S157, _S157, _S157, _S157);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S158 + _S43))), _S159, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S158 + 16U + _S43))), _S159, acc_0[1U]);
        }
        float _S160 = (*(&kernelContext_0)->exchange_0)[_S62];
        if((base_0 + 4U + h_0) < _S41)
        {
            uint _S161 = _S53 + _S62 * 32U;
            float4 _S162 = float4(_S160, _S160, _S160, _S160);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S161 + _S43))), _S162, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S161 + 16U + _S43))), _S162, acc_0[1U]);
        }
        float _S163 = (*(&kernelContext_0)->exchange_0)[_S66];
        if((base_0 + 6U + h_0) < _S41)
        {
            uint _S164 = _S53 + _S66 * 32U;
            float4 _S165 = float4(_S163, _S163, _S163, _S163);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S164 + _S43))), _S165, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S164 + 16U + _S43))), _S165, acc_0[1U]);
        }
        float _S166 = (*(&kernelContext_0)->exchange_0)[_S70];
        if((base_0 + 8U + h_0) < _S41)
        {
            uint _S167 = _S53 + _S70 * 32U;
            float4 _S168 = float4(_S166, _S166, _S166, _S166);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S167 + _S43))), _S168, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S167 + 16U + _S43))), _S168, acc_0[1U]);
        }
        float _S169 = (*(&kernelContext_0)->exchange_0)[_S74];
        if((base_0 + 10U + h_0) < _S41)
        {
            uint _S170 = _S53 + _S74 * 32U;
            float4 _S171 = float4(_S169, _S169, _S169, _S169);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S170 + _S43))), _S171, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S170 + 16U + _S43))), _S171, acc_0[1U]);
        }
        float _S172 = (*(&kernelContext_0)->exchange_0)[_S78];
        if((base_0 + 12U + h_0) < _S41)
        {
            uint _S173 = _S53 + _S78 * 32U;
            float4 _S174 = float4(_S172, _S172, _S172, _S172);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S173 + _S43))), _S174, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S173 + 16U + _S43))), _S174, acc_0[1U]);
        }
        float _S175 = (*(&kernelContext_0)->exchange_0)[_S82];
        if((base_0 + 14U + h_0) < _S41)
        {
            uint _S176 = _S53 + _S82 * 32U;
            float4 _S177 = float4(_S175, _S175, _S175, _S175);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S176 + _S43))), _S177, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S176 + 16U + _S43))), _S177, acc_0[1U]);
        }
        float _S178 = (*(&kernelContext_0)->exchange_0)[_S86];
        if((base_0 + 16U + h_0) < _S41)
        {
            uint _S179 = _S53 + _S86 * 32U;
            float4 _S180 = float4(_S178, _S178, _S178, _S178);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S179 + _S43))), _S180, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S179 + 16U + _S43))), _S180, acc_0[1U]);
        }
        float _S181 = (*(&kernelContext_0)->exchange_0)[_S90];
        if((base_0 + 18U + h_0) < _S41)
        {
            uint _S182 = _S53 + _S90 * 32U;
            float4 _S183 = float4(_S181, _S181, _S181, _S181);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S182 + _S43))), _S183, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S182 + 16U + _S43))), _S183, acc_0[1U]);
        }
        float _S184 = (*(&kernelContext_0)->exchange_0)[_S94];
        if((base_0 + 20U + h_0) < _S41)
        {
            uint _S185 = _S53 + _S94 * 32U;
            float4 _S186 = float4(_S184, _S184, _S184, _S184);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S185 + _S43))), _S186, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S185 + 16U + _S43))), _S186, acc_0[1U]);
        }
        float _S187 = (*(&kernelContext_0)->exchange_0)[_S98];
        if((base_0 + 22U + h_0) < _S41)
        {
            uint _S188 = _S53 + _S98 * 32U;
            float4 _S189 = float4(_S187, _S187, _S187, _S187);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S188 + _S43))), _S189, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S188 + 16U + _S43))), _S189, acc_0[1U]);
        }
        float _S190 = (*(&kernelContext_0)->exchange_0)[_S102];
        if((base_0 + 24U + h_0) < _S41)
        {
            uint _S191 = _S53 + _S102 * 32U;
            float4 _S192 = float4(_S190, _S190, _S190, _S190);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S191 + _S43))), _S192, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S191 + 16U + _S43))), _S192, acc_0[1U]);
        }
        float _S193 = (*(&kernelContext_0)->exchange_0)[_S106];
        if((base_0 + 26U + h_0) < _S41)
        {
            uint _S194 = _S53 + _S106 * 32U;
            float4 _S195 = float4(_S193, _S193, _S193, _S193);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S194 + _S43))), _S195, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S194 + 16U + _S43))), _S195, acc_0[1U]);
        }
        float _S196 = (*(&kernelContext_0)->exchange_0)[_S110];
        if((base_0 + 28U + h_0) < _S41)
        {
            uint _S197 = _S53 + _S110 * 32U;
            float4 _S198 = float4(_S196, _S196, _S196, _S196);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S197 + _S43))), _S198, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S197 + 16U + _S43))), _S198, acc_0[1U]);
        }
        float _S199 = (*(&kernelContext_0)->exchange_0)[_S114];
        if((base_0 + 30U + h_0) < _S41)
        {
            uint _S200 = _S53 + _S114 * 32U;
            float4 _S201 = float4(_S199, _S199, _S199, _S199);
            acc_0[0U] = fma(float4(*((&kernelContext_0)->v_1+(_S200 + _S43))), _S201, acc_0[0U]);
            acc_0[1U] = fma(float4(*((&kernelContext_0)->v_1+(_S200 + 16U + _S43))), _S201, acc_0[1U]);
        }
        if(h_0 == 1U)
        {
            (*(&kernelContext_0)->upper_0)[0U][_S43] = acc_0[0U];
            (*(&kernelContext_0)->upper_0)[1U][_S43] = acc_0[1U];
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(h_0 == 0U)
        {
            O_0[0U] = O_0[0U] + (acc_0[0U] + (*(&kernelContext_0)->upper_0)[0U][_S43]);
            O_0[1U] = O_0[1U] + (acc_0[1U] + (*(&kernelContext_0)->upper_0)[1U][_S43]);
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        M_0 = _S148;
        S_0 = _S152;
        c_1 = c_1 + _S40;
    }
    uint _S202 = decodePSlot_0((&kernelContext_0)->p_4, row_2, head_1, t_1);
    if(lane_0 == 0U)
    {
        uint _S203 = 2U * _S202;
        *((&kernelContext_0)->partials_0+_S203) = M_0;
        *((&kernelContext_0)->partials_0+(_S203 + 1U)) = S_0;
    }
    if(h_0 == 0U)
    {
        uint _S204 = decodePAccBase_0((&kernelContext_0)->p_4);
        uint _S205 = _S204 + _S202 * 128U;
        uint _S206 = _S205 + 4U * _S43;
        *((&kernelContext_0)->partials_0+_S206) = O_0[0U].x;
        *((&kernelContext_0)->partials_0+(_S206 + 1U)) = O_0[0U].y;
        *((&kernelContext_0)->partials_0+(_S206 + 2U)) = O_0[0U].z;
        *((&kernelContext_0)->partials_0+(_S206 + 3U)) = O_0[0U].w;
        uint _S207 = _S205 + 4U * (16U + _S43);
        *((&kernelContext_0)->partials_0+_S207) = O_0[1U].x;
        *((&kernelContext_0)->partials_0+(_S207 + 1U)) = O_0[1U].y;
        *((&kernelContext_0)->partials_0+(_S207 + 2U)) = O_0[1U].z;
        *((&kernelContext_0)->partials_0+(_S207 + 3U)) = O_0[1U].w;
    }
    return;
}

