#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_QFORMAT_0 [[function_constant(1)]];
constant uint QFORMAT_0 = is_function_constant_defined(fc_QFORMAT_0) ? fc_QFORMAT_0 : 0U;
constant uint fc_QTPC_0 [[function_constant(4)]];
constant uint QTPC_0 = is_function_constant_defined(fc_QTPC_0) ? fc_QTPC_0 : 16U;
struct GemmProblem_0
{
    uint m_0;
    uint n_0;
    uint k_0;
    uint lda_0;
    uint ldb_0;
    uint ldc_0;
    uint baseA_0;
    uint baseB_0;
    uint baseC_0;
    uint baseBias_0;
};

struct GemmParams_0
{
    uint m_1;
    uint n_1;
    uint k_1;
    uint lda_1;
    uint ldb_1;
    uint ldc_1;
    float alpha_0;
    float beta_0;
    uint transB_0;
    uint strideA_0;
    uint strideB_0;
    uint strideC_0;
    uint transA_0;
    uint bias_0;
    uint act_0;
    uint gated_0;
    uint residual_0;
    uint qparams_0;
    uint qhigh_0;
};

struct KernelContext_0
{
    GemmParams_0 constant* p_0;
    uint device* b_0;
    uint device* a_0;
    half device* c_0;
    half device* epBias_0;
    half device* epGate_0;
    half device* epResidual_0;
    array<array<float, int(256)>, int(8)> threadgroup* red_0;
};

GemmProblem_0 gemmBatchProblem_0(uint z_0, KernelContext_0 thread* kernelContext_0)
{
    thread GemmProblem_0 q_0;
    (&q_0)->m_0 = kernelContext_0->p_0->m_1;
    (&q_0)->n_0 = kernelContext_0->p_0->n_1;
    (&q_0)->k_0 = kernelContext_0->p_0->k_1;
    (&q_0)->lda_0 = kernelContext_0->p_0->lda_1;
    (&q_0)->ldb_0 = kernelContext_0->p_0->ldb_1;
    (&q_0)->ldc_0 = kernelContext_0->p_0->ldc_1;
    (&q_0)->baseA_0 = z_0 * kernelContext_0->p_0->strideA_0;
    (&q_0)->baseB_0 = z_0 * kernelContext_0->p_0->strideB_0;
    (&q_0)->baseC_0 = z_0 * kernelContext_0->p_0->strideC_0;
    (&q_0)->baseBias_0 = 0U;
    return q_0;
}

constant uint fc_QROWS_0 [[function_constant(3)]];
constant uint QROWS_0 = is_function_constant_defined(fc_QROWS_0) ? fc_QROWS_0 : 16U;
constant uint fc_QBLOCK_0 [[function_constant(2)]];
constant uint QBLOCK_0 = is_function_constant_defined(fc_QBLOCK_0) ? fc_QBLOCK_0 : 32U;
uint qWord_0(uint w_0, KernelContext_0 thread* kernelContext_1)
{
    return *(kernelContext_1->b_0+w_0);
}

float qF16ToF32_0(uint h_0)
{
    return (as_type<half>((ushort)((h_0 & 65535U))));
}

float2 kScale6Pair_0(uint qparams_1, uint r_0, uint col_0, uint cols_0, KernelContext_0 thread* kernelContext_2)
{
    uint base_0 = qparams_1 + (r_0 * (cols_0 / 256U) + col_0 / 256U) * 5U;
    uint _S1 = qWord_0(base_0, kernelContext_2);
    float d_0 = qF16ToF32_0(_S1);
    uint j_0 = col_0 % 256U / 16U;
    uint _S2 = qWord_0(base_0 + 1U + j_0 / 4U, kernelContext_2);
    uint w_1 = _S2 >> (8U * (j_0 % 4U));
    int s0_0 = int(w_1 & 255U);
    int s1_0 = int((w_1 >> 8U) & 255U);
    int s0_1;
    if(s0_0 >= int(128))
    {
        s0_1 = s0_0 - int(256);
    }
    else
    {
        s0_1 = s0_0;
    }
    int s1_1;
    if(s1_0 >= int(128))
    {
        s1_1 = s1_0 - int(256);
    }
    else
    {
        s1_1 = s1_0;
    }
    return float2(d_0 * float(s0_1), d_0 * float(s1_1));
}

uint qByte_0(uint at_0, KernelContext_0 thread* kernelContext_3)
{
    uint _S3 = qWord_0(at_0 >> 2U, kernelContext_3);
    return (_S3 >> (8U * (at_0 & 3U))) & 255U;
}

float2 kScale_0(uint format_0, uint qparams_2, uint r_1, uint col_1, uint cols_1, KernelContext_0 thread* kernelContext_4)
{
    uint sb_0 = r_1 * (cols_1 / 256U) + col_1 / 256U;
    bool _S4 = format_0 == 5U;
    uint sc_0;
    if(_S4)
    {
        sc_0 = 5U;
    }
    else
    {
        sc_0 = 4U;
    }
    uint base_1 = qparams_2 + sb_0 * sc_0;
    uint _S5 = qWord_0(base_1, kernelContext_4);
    float d_1 = qF16ToF32_0(_S5);
    uint at_1 = 4U * (base_1 + 1U);
    if(_S4)
    {
        uint _S6 = qByte_0(at_1 + col_1 % 256U / 16U, kernelContext_4);
        int sc_1 = int(_S6);
        int sc_2;
        if(sc_1 >= int(128))
        {
            sc_2 = sc_1 - int(256);
        }
        else
        {
            sc_2 = sc_1;
        }
        return float2(d_1 * float(sc_2), 0.0);
    }
    uint j_1 = col_1 % 256U / 32U;
    uint _S7 = at_1 + j_1;
    uint _S8 = qByte_0(_S7, kernelContext_4);
    uint _S9 = qByte_0(_S7 + 4U, kernelContext_4);
    uint _S10 = qByte_0(at_1 + (j_1 ^ 4U), kernelContext_4);
    bool low_0 = j_1 < 4U;
    if(low_0)
    {
        sc_0 = _S8 & 63U;
    }
    else
    {
        sc_0 = (_S9 & 15U) | ((_S10 >> 6U) << 4U);
    }
    uint mn_0;
    if(low_0)
    {
        mn_0 = _S9 & 63U;
    }
    else
    {
        mn_0 = (_S9 >> 4U) | ((_S8 >> 6U) << 4U);
    }
    return float2(d_1 * float(sc_0), qF16ToF32_0(_S5 >> 16U) * float(mn_0));
}

uint qParamHalf_0(uint format_1, uint b_1, uint t_0)
{
    uint _S11;
    if(format_1 == 2U)
    {
        _S11 = 2U * b_1 + t_0;
    }
    else
    {
        _S11 = b_1;
    }
    return _S11;
}

uint wordB_0(uint w_2, KernelContext_0 thread* kernelContext_5)
{
    return *(kernelContext_5->b_0+w_2);
}

float blockParameter_0(uint r_2, uint bl_0, uint t_1, KernelContext_0 thread* kernelContext_6)
{
    uint h_1 = qParamHalf_0(QFORMAT_0, r_2 * (kernelContext_6->p_0->k_1 / QBLOCK_0) + bl_0, t_1);
    uint _S12 = wordB_0(kernelContext_6->p_0->qparams_0 + (h_1 >> 1U), kernelContext_6);
    return qF16ToF32_0(_S12 >> (16U * (h_1 & 1U)));
}

float2 unitScale_0(uint r_3, uint u_0, KernelContext_0 thread* kernelContext_7)
{
    uint _S13;
    if(QFORMAT_0 == 5U)
    {
        uint _S14 = kernelContext_7->p_0->qparams_0;
        if(QFORMAT_0 >= 3U)
        {
            _S13 = 32U;
        }
        else
        {
            _S13 = QBLOCK_0;
        }
        float2 _S15 = kScale6Pair_0(_S14, r_3, u_0 * _S13, kernelContext_7->p_0->k_1, kernelContext_7);
        return _S15;
    }
    if(QFORMAT_0 >= 3U)
    {
        uint _S16 = kernelContext_7->p_0->qparams_0;
        if(QFORMAT_0 >= 3U)
        {
            _S13 = 32U;
        }
        else
        {
            _S13 = QBLOCK_0;
        }
        float2 _S17 = kScale_0(QFORMAT_0, _S16, r_3, u_0 * _S13, kernelContext_7->p_0->k_1, kernelContext_7);
        return _S17;
    }
    float _S18 = blockParameter_0(r_3, u_0, 0U, kernelContext_7);
    float _S19;
    if(QFORMAT_0 == 2U)
    {
        float _S20 = blockParameter_0(r_3, u_0, 1U, kernelContext_7);
        _S19 = _S20;
    }
    else
    {
        _S19 = 0.0;
    }
    return float2(_S18, _S19);
}

uint kHigh8_0(uint format_2, uint qhigh_1, uint e_0, KernelContext_0 thread* kernelContext_8)
{
    if(format_2 == 4U)
    {
        uint _S21 = qWord_0(qhigh_1 + (e_0 >> 5U), kernelContext_8);
        return _S21 >> (e_0 & 31U);
    }
    uint _S22 = qWord_0(qhigh_1 + (e_0 >> 4U), kernelContext_8);
    return _S22 >> (2U * (e_0 & 15U));
}

int kCode_0(uint format_3, uint u_1, uint h_2)
{
    if(format_3 == 3U)
    {
        return int(u_1);
    }
    if(format_3 == 4U)
    {
        return int(u_1 | ((h_2 & 1U) << 4U));
    }
    return int(u_1 | ((h_2 & 3U) << 4U)) - int(32);
}

int qCode_0(uint format_4, uint word_0, uint col_2)
{
    int _S23;
    if(format_4 == 0U)
    {
        uint b_2 = (word_0 >> (8U * (col_2 & 3U))) & 255U;
        int _S24 = int(b_2);
        if(b_2 >= 128U)
        {
            _S23 = int(256);
        }
        else
        {
            _S23 = int(0);
        }
        return _S24 - _S23;
    }
    int u_2 = int((word_0 >> (4U * (col_2 & 7U))) & 15U);
    if(format_4 == 1U)
    {
        _S23 = u_2 - int(8);
    }
    else
    {
        _S23 = u_2;
    }
    return _S23;
}

void load8Codes_0(uint r_4, uint c0_0, array<float, int(8)> thread* q_1, KernelContext_0 thread* kernelContext_9)
{
    if(QFORMAT_0 >= 3U)
    {
        uint _S25 = wordB_0((r_4 * kernelContext_9->p_0->k_1 + c0_0) >> 3U, kernelContext_9);
        uint _S26;
        if(QFORMAT_0 == 3U)
        {
            _S26 = 0U;
        }
        else
        {
            uint _S27 = kHigh8_0(QFORMAT_0, kernelContext_9->p_0->qhigh_0, r_4 * kernelContext_9->p_0->k_1 + c0_0, kernelContext_9);
            _S26 = _S27;
        }
        uint _S28;
        if(QFORMAT_0 == 4U)
        {
            _S28 = 1U;
        }
        else
        {
            _S28 = 2U;
        }
        (*q_1)[0U] = float(kCode_0(QFORMAT_0, (_S25 >> 0U) & 15U, _S26 >> 0U));
        (*q_1)[1U] = float(kCode_0(QFORMAT_0, (_S25 >> 4U) & 15U, _S26 >> _S28));
        (*q_1)[2U] = float(kCode_0(QFORMAT_0, (_S25 >> 8U) & 15U, _S26 >> (_S28 * 2U)));
        (*q_1)[3U] = float(kCode_0(QFORMAT_0, (_S25 >> 12U) & 15U, _S26 >> (_S28 * 3U)));
        (*q_1)[4U] = float(kCode_0(QFORMAT_0, (_S25 >> 16U) & 15U, _S26 >> (_S28 * 4U)));
        (*q_1)[5U] = float(kCode_0(QFORMAT_0, (_S25 >> 20U) & 15U, _S26 >> (_S28 * 5U)));
        (*q_1)[6U] = float(kCode_0(QFORMAT_0, (_S25 >> 24U) & 15U, _S26 >> (_S28 * 6U)));
        (*q_1)[7U] = float(kCode_0(QFORMAT_0, (_S25 >> 28U) & 15U, _S26 >> (_S28 * 7U)));
    }
    else
    {
        if(QFORMAT_0 == 0U)
        {
            uint w_3 = (r_4 * kernelContext_9->p_0->k_1 + c0_0) >> 2U;
            uint _S29 = wordB_0(w_3, kernelContext_9);
            uint _S30 = wordB_0(w_3 + 1U, kernelContext_9);
            (*q_1)[0U] = float(qCode_0(QFORMAT_0, _S29, 0U));
            (*q_1)[4U] = float(qCode_0(QFORMAT_0, _S30, 0U));
            (*q_1)[1U] = float(qCode_0(QFORMAT_0, _S29, 1U));
            (*q_1)[5U] = float(qCode_0(QFORMAT_0, _S30, 1U));
            (*q_1)[2U] = float(qCode_0(QFORMAT_0, _S29, 2U));
            (*q_1)[6U] = float(qCode_0(QFORMAT_0, _S30, 2U));
            (*q_1)[3U] = float(qCode_0(QFORMAT_0, _S29, 3U));
            (*q_1)[7U] = float(qCode_0(QFORMAT_0, _S30, 3U));
        }
        else
        {
            uint _S31 = wordB_0((r_4 * kernelContext_9->p_0->k_1 + c0_0) >> 3U, kernelContext_9);
            (*q_1)[0U] = float(qCode_0(QFORMAT_0, _S31, 0U));
            (*q_1)[1U] = float(qCode_0(QFORMAT_0, _S31, 1U));
            (*q_1)[2U] = float(qCode_0(QFORMAT_0, _S31, 2U));
            (*q_1)[3U] = float(qCode_0(QFORMAT_0, _S31, 3U));
            (*q_1)[4U] = float(qCode_0(QFORMAT_0, _S31, 4U));
            (*q_1)[5U] = float(qCode_0(QFORMAT_0, _S31, 5U));
            (*q_1)[6U] = float(qCode_0(QFORMAT_0, _S31, 6U));
            (*q_1)[7U] = float(qCode_0(QFORMAT_0, _S31, 7U));
        }
    }
    return;
}

float aLo_0(uint w_4)
{
    return (as_type<half>((ushort)((w_4 & 65535U))));
}

float aHi_0(uint w_5)
{
    return (as_type<half>((ushort)((w_5 >> 16U))));
}

float elemA_0(uint e_1, KernelContext_0 thread* kernelContext_10)
{
    uint w_6 = *(kernelContext_10->a_0+(e_1 >> 1U));
    float _S32;
    if((e_1 & 1U) != 0U)
    {
        _S32 = aHi_0(w_6);
    }
    else
    {
        _S32 = aLo_0(w_6);
    }
    return _S32;
}

void load8A_0(uint e_2, array<float, int(8)> thread* v_0, KernelContext_0 thread* kernelContext_11)
{
    if((e_2 & 1U) == 0U)
    {
        uint _S33 = e_2 >> 1U;
        uint device* _S34 = kernelContext_11->a_0+_S33;
        uint w_7 = *_S34;
        (*v_0)[0U] = aLo_0(*_S34);
        (*v_0)[1U] = aHi_0(w_7);
        uint device* _S35 = kernelContext_11->a_0+(_S33 + 1U);
        uint w_8 = *_S35;
        (*v_0)[2U] = aLo_0(*_S35);
        (*v_0)[3U] = aHi_0(w_8);
        uint device* _S36 = kernelContext_11->a_0+(_S33 + 2U);
        uint w_9 = *_S36;
        (*v_0)[4U] = aLo_0(*_S36);
        (*v_0)[5U] = aHi_0(w_9);
        uint device* _S37 = kernelContext_11->a_0+(_S33 + 3U);
        uint w_10 = *_S37;
        (*v_0)[6U] = aLo_0(*_S37);
        (*v_0)[7U] = aHi_0(w_10);
    }
    else
    {
        float _S38 = elemA_0(e_2, kernelContext_11);
        (*v_0)[0U] = _S38;
        float _S39 = elemA_0(e_2 + 1U, kernelContext_11);
        (*v_0)[1U] = _S39;
        float _S40 = elemA_0(e_2 + 2U, kernelContext_11);
        (*v_0)[2U] = _S40;
        float _S41 = elemA_0(e_2 + 3U, kernelContext_11);
        (*v_0)[3U] = _S41;
        float _S42 = elemA_0(e_2 + 4U, kernelContext_11);
        (*v_0)[4U] = _S42;
        float _S43 = elemA_0(e_2 + 5U, kernelContext_11);
        (*v_0)[5U] = _S43;
        float _S44 = elemA_0(e_2 + 6U, kernelContext_11);
        (*v_0)[6U] = _S44;
        float _S45 = elemA_0(e_2 + 7U, kernelContext_11);
        (*v_0)[7U] = _S45;
    }
    return;
}

float blockTerm_0(float s_0, float sumA_0, float d_2, float m_2)
{
    float t_2 = d_2 * s_0;
    float t_3;
    if(QFORMAT_0 == 2U)
    {
        t_3 = t_2 + m_2 * sumA_0;
    }
    else
    {
        bool _S46;
        if(QFORMAT_0 == 3U)
        {
            _S46 = true;
        }
        else
        {
            _S46 = QFORMAT_0 == 4U;
        }
        if(_S46)
        {
            t_3 = t_2 - m_2 * sumA_0;
        }
        else
        {
            t_3 = t_2;
        }
    }
    return t_3;
}

float addUnitTerms_0(float acc_0, float t0_0, float t1_0)
{
    if(QFORMAT_0 == 5U)
    {
        return acc_0 + t0_0 + t1_0;
    }
    return acc_0 + t0_0;
}

bool dg_is_nan_0(float x_0)
{
    uint _S47 = (as_type<uint>((x_0)));
    bool _S48;
    if((_S47 & 2139095040U) == 2139095040U)
    {
        _S48 = (_S47 & 8388607U) != 0U;
    }
    else
    {
        _S48 = false;
    }
    return _S48;
}

float dg_max_0(float a_1, float b_3)
{
    if(dg_is_nan_0(a_1))
    {
        return a_1;
    }
    if(dg_is_nan_0(b_3))
    {
        return b_3;
    }
    bool _S49;
    if(a_1 == 0.0)
    {
        _S49 = b_3 == 0.0;
    }
    else
    {
        _S49 = false;
    }
    if(_S49)
    {
        return (as_type<float>(((as_type<uint>((a_1))) & (as_type<uint>((b_3))))));
    }
    float _S50;
    if(a_1 > b_3)
    {
        _S50 = a_1;
    }
    else
    {
        _S50 = b_3;
    }
    return _S50;
}

float gemmEpilogue_0(float r_5, uint i_0, uint j_2, uint idx_0, uint biasBase_0, KernelContext_0 thread* kernelContext_12)
{
    float _S51;
    if((kernelContext_12->p_0->bias_0) == 1U)
    {
        _S51 = r_5 + float(*(kernelContext_12->epBias_0+(biasBase_0 + j_2)));
    }
    else
    {
        if((kernelContext_12->p_0->bias_0) == 2U)
        {
            _S51 = r_5 + float(*(kernelContext_12->epBias_0+(biasBase_0 + i_0)));
        }
        else
        {
            _S51 = r_5;
        }
    }
    if((kernelContext_12->p_0->act_0) == 1U)
    {
        _S51 = dg_max_0(_S51, 0.0);
    }
    else
    {
        if((kernelContext_12->p_0->act_0) == 2U)
        {
            _S51 = 0.5 * _S51 * (1.0 + (1.0 - 2.0 / (exp(2.0 * (0.79788458347320557 * (_S51 + 0.04471499845385551 * _S51 * _S51 * _S51))) + 1.0)));
        }
        else
        {
            if((kernelContext_12->p_0->act_0) == 3U)
            {
                _S51 = _S51 / (1.0 + exp(- _S51));
            }
        }
    }
    if((kernelContext_12->p_0->gated_0) != 0U)
    {
        _S51 = _S51 * float(*(kernelContext_12->epGate_0+idx_0));
    }
    if((kernelContext_12->p_0->residual_0) != 0U)
    {
        _S51 = _S51 + float(*(kernelContext_12->epResidual_0+idx_0));
    }
    return _S51;
}

void gemmStore_0(const GemmProblem_0 thread* q_2, uint i_1, uint j_3, float acc_1, KernelContext_0 thread* kernelContext_13)
{
    uint idx_1 = q_2->baseC_0 + i_1 * q_2->ldc_0 + j_3;
    float r_6;
    if((kernelContext_13->p_0->beta_0) == 0.0)
    {
        r_6 = kernelContext_13->p_0->alpha_0 * acc_1;
    }
    else
    {
        r_6 = kernelContext_13->p_0->alpha_0 * acc_1 + kernelContext_13->p_0->beta_0 * float(*(kernelContext_13->c_0+idx_1));
    }
    half device* _S52 = kernelContext_13->c_0+idx_1;
    float _S53 = gemmEpilogue_0(r_6, i_1, j_3, idx_1, q_2->baseBias_0, kernelContext_13);
    *_S52 = half(_S53);
    return;
}

[[kernel]] void gemm_q_skinny_c8_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], uint device* b_4 [[buffer(1)]], uint device* a_2 [[buffer(0)]], half device* c_1 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_14;
    (&kernelContext_14)->p_0 = p_1;
    (&kernelContext_14)->b_0 = b_4;
    (&kernelContext_14)->a_0 = a_2;
    (&kernelContext_14)->c_0 = c_1;
    (&kernelContext_14)->epBias_0 = epBias_1;
    (&kernelContext_14)->epGate_0 = epGate_1;
    (&kernelContext_14)->epResidual_0 = epResidual_1;
    threadgroup array<array<float, int(256)>, int(8)> red_1;
    (&kernelContext_14)->red_0 = &red_1;
    uint lid_0 = local_0.x;
    GemmProblem_0 _S54 = gemmBatchProblem_0(group_0.z, &kernelContext_14);
    uint rowBase_0 = group_0.y * QROWS_0;
    uint _S55 = min((&kernelContext_14)->p_0->m_1 - rowBase_0, QROWS_0);
    uint _S56 = lid_0 % QTPC_0;
    uint _S57 = group_0.x;
    uint _S58 = 256U / QTPC_0;
    uint _S59 = _S57 * (_S58 * 8U);
    uint _S60 = lid_0 / QTPC_0;
    uint col0_0 = _S59 + _S60 * 8U;
    thread array<array<float, int(8)>, int(16)> acc_2;
    acc_2[0U][0U] = 0.0;
    acc_2[0U][1U] = 0.0;
    acc_2[0U][2U] = 0.0;
    acc_2[0U][3U] = 0.0;
    acc_2[0U][4U] = 0.0;
    acc_2[0U][5U] = 0.0;
    acc_2[0U][6U] = 0.0;
    acc_2[0U][7U] = 0.0;
    acc_2[1U][0U] = 0.0;
    acc_2[1U][1U] = 0.0;
    acc_2[1U][2U] = 0.0;
    acc_2[1U][3U] = 0.0;
    acc_2[1U][4U] = 0.0;
    acc_2[1U][5U] = 0.0;
    acc_2[1U][6U] = 0.0;
    acc_2[1U][7U] = 0.0;
    acc_2[2U][0U] = 0.0;
    acc_2[2U][1U] = 0.0;
    acc_2[2U][2U] = 0.0;
    acc_2[2U][3U] = 0.0;
    acc_2[2U][4U] = 0.0;
    acc_2[2U][5U] = 0.0;
    acc_2[2U][6U] = 0.0;
    acc_2[2U][7U] = 0.0;
    acc_2[3U][0U] = 0.0;
    acc_2[3U][1U] = 0.0;
    acc_2[3U][2U] = 0.0;
    acc_2[3U][3U] = 0.0;
    acc_2[3U][4U] = 0.0;
    acc_2[3U][5U] = 0.0;
    acc_2[3U][6U] = 0.0;
    acc_2[3U][7U] = 0.0;
    acc_2[4U][0U] = 0.0;
    acc_2[4U][1U] = 0.0;
    acc_2[4U][2U] = 0.0;
    acc_2[4U][3U] = 0.0;
    acc_2[4U][4U] = 0.0;
    acc_2[4U][5U] = 0.0;
    acc_2[4U][6U] = 0.0;
    acc_2[4U][7U] = 0.0;
    acc_2[5U][0U] = 0.0;
    acc_2[5U][1U] = 0.0;
    acc_2[5U][2U] = 0.0;
    acc_2[5U][3U] = 0.0;
    acc_2[5U][4U] = 0.0;
    acc_2[5U][5U] = 0.0;
    acc_2[5U][6U] = 0.0;
    acc_2[5U][7U] = 0.0;
    acc_2[6U][0U] = 0.0;
    acc_2[6U][1U] = 0.0;
    acc_2[6U][2U] = 0.0;
    acc_2[6U][3U] = 0.0;
    acc_2[6U][4U] = 0.0;
    acc_2[6U][5U] = 0.0;
    acc_2[6U][6U] = 0.0;
    acc_2[6U][7U] = 0.0;
    acc_2[7U][0U] = 0.0;
    acc_2[7U][1U] = 0.0;
    acc_2[7U][2U] = 0.0;
    acc_2[7U][3U] = 0.0;
    acc_2[7U][4U] = 0.0;
    acc_2[7U][5U] = 0.0;
    acc_2[7U][6U] = 0.0;
    acc_2[7U][7U] = 0.0;
    acc_2[8U][0U] = 0.0;
    acc_2[8U][1U] = 0.0;
    acc_2[8U][2U] = 0.0;
    acc_2[8U][3U] = 0.0;
    acc_2[8U][4U] = 0.0;
    acc_2[8U][5U] = 0.0;
    acc_2[8U][6U] = 0.0;
    acc_2[8U][7U] = 0.0;
    acc_2[9U][0U] = 0.0;
    acc_2[9U][1U] = 0.0;
    acc_2[9U][2U] = 0.0;
    acc_2[9U][3U] = 0.0;
    acc_2[9U][4U] = 0.0;
    acc_2[9U][5U] = 0.0;
    acc_2[9U][6U] = 0.0;
    acc_2[9U][7U] = 0.0;
    acc_2[10U][0U] = 0.0;
    acc_2[10U][1U] = 0.0;
    acc_2[10U][2U] = 0.0;
    acc_2[10U][3U] = 0.0;
    acc_2[10U][4U] = 0.0;
    acc_2[10U][5U] = 0.0;
    acc_2[10U][6U] = 0.0;
    acc_2[10U][7U] = 0.0;
    acc_2[11U][0U] = 0.0;
    acc_2[11U][1U] = 0.0;
    acc_2[11U][2U] = 0.0;
    acc_2[11U][3U] = 0.0;
    acc_2[11U][4U] = 0.0;
    acc_2[11U][5U] = 0.0;
    acc_2[11U][6U] = 0.0;
    acc_2[11U][7U] = 0.0;
    acc_2[12U][0U] = 0.0;
    acc_2[12U][1U] = 0.0;
    acc_2[12U][2U] = 0.0;
    acc_2[12U][3U] = 0.0;
    acc_2[12U][4U] = 0.0;
    acc_2[12U][5U] = 0.0;
    acc_2[12U][6U] = 0.0;
    acc_2[12U][7U] = 0.0;
    acc_2[13U][0U] = 0.0;
    acc_2[13U][1U] = 0.0;
    acc_2[13U][2U] = 0.0;
    acc_2[13U][3U] = 0.0;
    acc_2[13U][4U] = 0.0;
    acc_2[13U][5U] = 0.0;
    acc_2[13U][6U] = 0.0;
    acc_2[13U][7U] = 0.0;
    acc_2[14U][0U] = 0.0;
    acc_2[14U][1U] = 0.0;
    acc_2[14U][2U] = 0.0;
    acc_2[14U][3U] = 0.0;
    acc_2[14U][4U] = 0.0;
    acc_2[14U][5U] = 0.0;
    acc_2[14U][6U] = 0.0;
    acc_2[14U][7U] = 0.0;
    acc_2[15U][0U] = 0.0;
    acc_2[15U][1U] = 0.0;
    acc_2[15U][2U] = 0.0;
    acc_2[15U][3U] = 0.0;
    acc_2[15U][4U] = 0.0;
    acc_2[15U][5U] = 0.0;
    acc_2[15U][6U] = 0.0;
    acc_2[15U][7U] = 0.0;
    uint i_2;
    uint w_11;
    if(col0_0 < ((&kernelContext_14)->p_0->n_1))
    {
        uint _S61 = (&kernelContext_14)->p_0->k_1;
        bool _S62 = QFORMAT_0 >= 3U;
        if(_S62)
        {
            i_2 = 32U;
        }
        else
        {
            i_2 = QBLOCK_0;
        }
        uint _S63 = _S61 / i_2;
        thread array<uint, int(8)> rows_0;
        rows_0[0U] = min(col0_0, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[1U] = min(col0_0 + 1U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[2U] = min(col0_0 + 2U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[3U] = min(col0_0 + 3U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[4U] = min(col0_0 + 4U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[5U] = min(col0_0 + 5U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[6U] = min(col0_0 + 6U, (&kernelContext_14)->p_0->n_1 - 1U);
        rows_0[7U] = min(col0_0 + 7U, (&kernelContext_14)->p_0->n_1 - 1U);
        i_2 = 0U;
        for(;;)
        {
            uint b0_0 = i_2 + QTPC_0;
            if(i_2 < _S63)
            {
            }
            else
            {
                break;
            }
            uint bl_1 = i_2 + _S56;
            bool _S64 = bl_1 < _S63;
            uint _S65 = min(bl_1, _S63 - 1U);
            thread array<float2, int(8)> sc_3;
            int _S66;
            int _S67;
            int _S68;
            int _S69;
            int _S70;
            int _S71;
            int _S72;
            int _S73;
            int _S74;
            int _S75;
            int _S76;
            int _S77;
            int _S78;
            int _S79;
            int _S80;
            int _S81;
            int _S82;
            int _S83;
            int _S84;
            int _S85;
            int _S86;
            int _S87;
            int _S88;
            int _S89;
            int _S90;
            int _S91;
            int _S92;
            int _S93;
            int _S94;
            int _S95;
            int _S96;
            int _S97;
            float2 _S98 = unitScale_0(rows_0[0U], _S65, &kernelContext_14);
            sc_3[0U] = _S98;
            float2 _S99 = unitScale_0(rows_0[1U], _S65, &kernelContext_14);
            sc_3[1U] = _S99;
            float2 _S100 = unitScale_0(rows_0[2U], _S65, &kernelContext_14);
            sc_3[2U] = _S100;
            float2 _S101 = unitScale_0(rows_0[3U], _S65, &kernelContext_14);
            sc_3[3U] = _S101;
            float2 _S102 = unitScale_0(rows_0[4U], _S65, &kernelContext_14);
            sc_3[4U] = _S102;
            float2 _S103 = unitScale_0(rows_0[5U], _S65, &kernelContext_14);
            sc_3[5U] = _S103;
            float2 _S104 = unitScale_0(rows_0[6U], _S65, &kernelContext_14);
            sc_3[6U] = _S104;
            float2 _S105 = unitScale_0(rows_0[7U], _S65, &kernelContext_14);
            sc_3[7U] = _S105;
            thread array<float, int(16)> sumA_1;
            sumA_1[0U] = 0.0;
            thread array<array<float, int(8)>, int(16)> s_1;
            s_1[0U][0U] = 0.0;
            thread array<array<float, int(8)>, int(16)> s2_0;
            s2_0[0U][0U] = 0.0;
            s_1[0U][1U] = 0.0;
            s2_0[0U][1U] = 0.0;
            s_1[0U][2U] = 0.0;
            s2_0[0U][2U] = 0.0;
            s_1[0U][3U] = 0.0;
            s2_0[0U][3U] = 0.0;
            s_1[0U][4U] = 0.0;
            s2_0[0U][4U] = 0.0;
            s_1[0U][5U] = 0.0;
            s2_0[0U][5U] = 0.0;
            s_1[0U][6U] = 0.0;
            s2_0[0U][6U] = 0.0;
            s_1[0U][7U] = 0.0;
            s2_0[0U][7U] = 0.0;
            sumA_1[1U] = 0.0;
            s_1[1U][0U] = 0.0;
            s2_0[1U][0U] = 0.0;
            s_1[1U][1U] = 0.0;
            s2_0[1U][1U] = 0.0;
            s_1[1U][2U] = 0.0;
            s2_0[1U][2U] = 0.0;
            s_1[1U][3U] = 0.0;
            s2_0[1U][3U] = 0.0;
            s_1[1U][4U] = 0.0;
            s2_0[1U][4U] = 0.0;
            s_1[1U][5U] = 0.0;
            s2_0[1U][5U] = 0.0;
            s_1[1U][6U] = 0.0;
            s2_0[1U][6U] = 0.0;
            s_1[1U][7U] = 0.0;
            s2_0[1U][7U] = 0.0;
            sumA_1[2U] = 0.0;
            s_1[2U][0U] = 0.0;
            s2_0[2U][0U] = 0.0;
            s_1[2U][1U] = 0.0;
            s2_0[2U][1U] = 0.0;
            s_1[2U][2U] = 0.0;
            s2_0[2U][2U] = 0.0;
            s_1[2U][3U] = 0.0;
            s2_0[2U][3U] = 0.0;
            s_1[2U][4U] = 0.0;
            s2_0[2U][4U] = 0.0;
            s_1[2U][5U] = 0.0;
            s2_0[2U][5U] = 0.0;
            s_1[2U][6U] = 0.0;
            s2_0[2U][6U] = 0.0;
            s_1[2U][7U] = 0.0;
            s2_0[2U][7U] = 0.0;
            sumA_1[3U] = 0.0;
            s_1[3U][0U] = 0.0;
            s2_0[3U][0U] = 0.0;
            s_1[3U][1U] = 0.0;
            s2_0[3U][1U] = 0.0;
            s_1[3U][2U] = 0.0;
            s2_0[3U][2U] = 0.0;
            s_1[3U][3U] = 0.0;
            s2_0[3U][3U] = 0.0;
            s_1[3U][4U] = 0.0;
            s2_0[3U][4U] = 0.0;
            s_1[3U][5U] = 0.0;
            s2_0[3U][5U] = 0.0;
            s_1[3U][6U] = 0.0;
            s2_0[3U][6U] = 0.0;
            s_1[3U][7U] = 0.0;
            s2_0[3U][7U] = 0.0;
            sumA_1[4U] = 0.0;
            s_1[4U][0U] = 0.0;
            s2_0[4U][0U] = 0.0;
            s_1[4U][1U] = 0.0;
            s2_0[4U][1U] = 0.0;
            s_1[4U][2U] = 0.0;
            s2_0[4U][2U] = 0.0;
            s_1[4U][3U] = 0.0;
            s2_0[4U][3U] = 0.0;
            s_1[4U][4U] = 0.0;
            s2_0[4U][4U] = 0.0;
            s_1[4U][5U] = 0.0;
            s2_0[4U][5U] = 0.0;
            s_1[4U][6U] = 0.0;
            s2_0[4U][6U] = 0.0;
            s_1[4U][7U] = 0.0;
            s2_0[4U][7U] = 0.0;
            sumA_1[5U] = 0.0;
            s_1[5U][0U] = 0.0;
            s2_0[5U][0U] = 0.0;
            s_1[5U][1U] = 0.0;
            s2_0[5U][1U] = 0.0;
            s_1[5U][2U] = 0.0;
            s2_0[5U][2U] = 0.0;
            s_1[5U][3U] = 0.0;
            s2_0[5U][3U] = 0.0;
            s_1[5U][4U] = 0.0;
            s2_0[5U][4U] = 0.0;
            s_1[5U][5U] = 0.0;
            s2_0[5U][5U] = 0.0;
            s_1[5U][6U] = 0.0;
            s2_0[5U][6U] = 0.0;
            s_1[5U][7U] = 0.0;
            s2_0[5U][7U] = 0.0;
            sumA_1[6U] = 0.0;
            s_1[6U][0U] = 0.0;
            s2_0[6U][0U] = 0.0;
            s_1[6U][1U] = 0.0;
            s2_0[6U][1U] = 0.0;
            s_1[6U][2U] = 0.0;
            s2_0[6U][2U] = 0.0;
            s_1[6U][3U] = 0.0;
            s2_0[6U][3U] = 0.0;
            s_1[6U][4U] = 0.0;
            s2_0[6U][4U] = 0.0;
            s_1[6U][5U] = 0.0;
            s2_0[6U][5U] = 0.0;
            s_1[6U][6U] = 0.0;
            s2_0[6U][6U] = 0.0;
            s_1[6U][7U] = 0.0;
            s2_0[6U][7U] = 0.0;
            sumA_1[7U] = 0.0;
            s_1[7U][0U] = 0.0;
            s2_0[7U][0U] = 0.0;
            s_1[7U][1U] = 0.0;
            s2_0[7U][1U] = 0.0;
            s_1[7U][2U] = 0.0;
            s2_0[7U][2U] = 0.0;
            s_1[7U][3U] = 0.0;
            s2_0[7U][3U] = 0.0;
            s_1[7U][4U] = 0.0;
            s2_0[7U][4U] = 0.0;
            s_1[7U][5U] = 0.0;
            s2_0[7U][5U] = 0.0;
            s_1[7U][6U] = 0.0;
            s2_0[7U][6U] = 0.0;
            s_1[7U][7U] = 0.0;
            s2_0[7U][7U] = 0.0;
            sumA_1[8U] = 0.0;
            s_1[8U][0U] = 0.0;
            s2_0[8U][0U] = 0.0;
            s_1[8U][1U] = 0.0;
            s2_0[8U][1U] = 0.0;
            s_1[8U][2U] = 0.0;
            s2_0[8U][2U] = 0.0;
            s_1[8U][3U] = 0.0;
            s2_0[8U][3U] = 0.0;
            s_1[8U][4U] = 0.0;
            s2_0[8U][4U] = 0.0;
            s_1[8U][5U] = 0.0;
            s2_0[8U][5U] = 0.0;
            s_1[8U][6U] = 0.0;
            s2_0[8U][6U] = 0.0;
            s_1[8U][7U] = 0.0;
            s2_0[8U][7U] = 0.0;
            sumA_1[9U] = 0.0;
            s_1[9U][0U] = 0.0;
            s2_0[9U][0U] = 0.0;
            s_1[9U][1U] = 0.0;
            s2_0[9U][1U] = 0.0;
            s_1[9U][2U] = 0.0;
            s2_0[9U][2U] = 0.0;
            s_1[9U][3U] = 0.0;
            s2_0[9U][3U] = 0.0;
            s_1[9U][4U] = 0.0;
            s2_0[9U][4U] = 0.0;
            s_1[9U][5U] = 0.0;
            s2_0[9U][5U] = 0.0;
            s_1[9U][6U] = 0.0;
            s2_0[9U][6U] = 0.0;
            s_1[9U][7U] = 0.0;
            s2_0[9U][7U] = 0.0;
            sumA_1[10U] = 0.0;
            s_1[10U][0U] = 0.0;
            s2_0[10U][0U] = 0.0;
            s_1[10U][1U] = 0.0;
            s2_0[10U][1U] = 0.0;
            s_1[10U][2U] = 0.0;
            s2_0[10U][2U] = 0.0;
            s_1[10U][3U] = 0.0;
            s2_0[10U][3U] = 0.0;
            s_1[10U][4U] = 0.0;
            s2_0[10U][4U] = 0.0;
            s_1[10U][5U] = 0.0;
            s2_0[10U][5U] = 0.0;
            s_1[10U][6U] = 0.0;
            s2_0[10U][6U] = 0.0;
            s_1[10U][7U] = 0.0;
            s2_0[10U][7U] = 0.0;
            sumA_1[11U] = 0.0;
            s_1[11U][0U] = 0.0;
            s2_0[11U][0U] = 0.0;
            s_1[11U][1U] = 0.0;
            s2_0[11U][1U] = 0.0;
            s_1[11U][2U] = 0.0;
            s2_0[11U][2U] = 0.0;
            s_1[11U][3U] = 0.0;
            s2_0[11U][3U] = 0.0;
            s_1[11U][4U] = 0.0;
            s2_0[11U][4U] = 0.0;
            s_1[11U][5U] = 0.0;
            s2_0[11U][5U] = 0.0;
            s_1[11U][6U] = 0.0;
            s2_0[11U][6U] = 0.0;
            s_1[11U][7U] = 0.0;
            s2_0[11U][7U] = 0.0;
            sumA_1[12U] = 0.0;
            s_1[12U][0U] = 0.0;
            s2_0[12U][0U] = 0.0;
            s_1[12U][1U] = 0.0;
            s2_0[12U][1U] = 0.0;
            s_1[12U][2U] = 0.0;
            s2_0[12U][2U] = 0.0;
            s_1[12U][3U] = 0.0;
            s2_0[12U][3U] = 0.0;
            s_1[12U][4U] = 0.0;
            s2_0[12U][4U] = 0.0;
            s_1[12U][5U] = 0.0;
            s2_0[12U][5U] = 0.0;
            s_1[12U][6U] = 0.0;
            s2_0[12U][6U] = 0.0;
            s_1[12U][7U] = 0.0;
            s2_0[12U][7U] = 0.0;
            sumA_1[13U] = 0.0;
            s_1[13U][0U] = 0.0;
            s2_0[13U][0U] = 0.0;
            s_1[13U][1U] = 0.0;
            s2_0[13U][1U] = 0.0;
            s_1[13U][2U] = 0.0;
            s2_0[13U][2U] = 0.0;
            s_1[13U][3U] = 0.0;
            s2_0[13U][3U] = 0.0;
            s_1[13U][4U] = 0.0;
            s2_0[13U][4U] = 0.0;
            s_1[13U][5U] = 0.0;
            s2_0[13U][5U] = 0.0;
            s_1[13U][6U] = 0.0;
            s2_0[13U][6U] = 0.0;
            s_1[13U][7U] = 0.0;
            s2_0[13U][7U] = 0.0;
            sumA_1[14U] = 0.0;
            s_1[14U][0U] = 0.0;
            s2_0[14U][0U] = 0.0;
            s_1[14U][1U] = 0.0;
            s2_0[14U][1U] = 0.0;
            s_1[14U][2U] = 0.0;
            s2_0[14U][2U] = 0.0;
            s_1[14U][3U] = 0.0;
            s2_0[14U][3U] = 0.0;
            s_1[14U][4U] = 0.0;
            s2_0[14U][4U] = 0.0;
            s_1[14U][5U] = 0.0;
            s2_0[14U][5U] = 0.0;
            s_1[14U][6U] = 0.0;
            s2_0[14U][6U] = 0.0;
            s_1[14U][7U] = 0.0;
            s2_0[14U][7U] = 0.0;
            sumA_1[15U] = 0.0;
            s_1[15U][0U] = 0.0;
            s2_0[15U][0U] = 0.0;
            s_1[15U][1U] = 0.0;
            s2_0[15U][1U] = 0.0;
            s_1[15U][2U] = 0.0;
            s2_0[15U][2U] = 0.0;
            s_1[15U][3U] = 0.0;
            s2_0[15U][3U] = 0.0;
            s_1[15U][4U] = 0.0;
            s2_0[15U][4U] = 0.0;
            s_1[15U][5U] = 0.0;
            s2_0[15U][5U] = 0.0;
            s_1[15U][6U] = 0.0;
            s2_0[15U][6U] = 0.0;
            s_1[15U][7U] = 0.0;
            s2_0[15U][7U] = 0.0;
            w_11 = 0U;
            for(;;)
            {
                uint _S106;
                if(_S62)
                {
                    _S106 = 32U;
                }
                else
                {
                    _S106 = QBLOCK_0;
                }
                if(w_11 < _S106)
                {
                }
                else
                {
                    break;
                }
                uint _S107;
                if(_S62)
                {
                    _S107 = 32U;
                }
                else
                {
                    _S107 = QBLOCK_0;
                }
                uint _S108 = _S65 * _S107 + w_11;
                bool _S109;
                if(QFORMAT_0 == 5U)
                {
                    _S109 = w_11 >= 16U;
                }
                else
                {
                    _S109 = false;
                }
                thread array<array<float, int(8)>, int(8)> q_3;
                load8Codes_0(rows_0[0U], _S108, &q_3[0U], &kernelContext_14);
                load8Codes_0(rows_0[1U], _S108, &q_3[1U], &kernelContext_14);
                load8Codes_0(rows_0[2U], _S108, &q_3[2U], &kernelContext_14);
                load8Codes_0(rows_0[3U], _S108, &q_3[3U], &kernelContext_14);
                load8Codes_0(rows_0[4U], _S108, &q_3[4U], &kernelContext_14);
                load8Codes_0(rows_0[5U], _S108, &q_3[5U], &kernelContext_14);
                load8Codes_0(rows_0[6U], _S108, &q_3[6U], &kernelContext_14);
                load8Codes_0(rows_0[7U], _S108, &q_3[7U], &kernelContext_14);
                for(;;)
                {
                    bool _S110;
                    bool _S111;
                    bool _S112;
                    bool _S113;
                    bool _S114;
                    bool _S115;
                    bool _S116;
                    bool _S117;
                    bool _S118;
                    bool _S119;
                    bool _S120;
                    bool _S121;
                    bool _S122;
                    bool _S123;
                    bool _S124;
                    bool _S125;
                    uint _S126;
                    for(;;)
                    {
                        for(;;)
                        {
                            if(0U >= _S55)
                            {
                                _S97 = int(2);
                                _S126 = 0U;
                                break;
                            }
                            thread array<float, int(8)> av_0;
                            load8A_0(_S54.baseA_0 + rowBase_0 * (&kernelContext_14)->p_0->lda_1 + _S108, &av_0, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[0U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[0U], q_3[0U][0U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[0U], q_3[0U][0U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[0U], q_3[1U][0U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[0U], q_3[1U][0U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[0U], q_3[2U][0U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[0U], q_3[2U][0U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[0U], q_3[3U][0U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[0U], q_3[3U][0U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[0U], q_3[4U][0U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[0U], q_3[4U][0U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[0U], q_3[5U][0U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[0U], q_3[5U][0U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[0U], q_3[6U][0U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[0U], q_3[6U][0U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[0U], q_3[7U][0U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[0U], q_3[7U][0U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[1U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[1U], q_3[0U][1U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[1U], q_3[0U][1U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[1U], q_3[1U][1U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[1U], q_3[1U][1U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[1U], q_3[2U][1U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[1U], q_3[2U][1U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[1U], q_3[3U][1U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[1U], q_3[3U][1U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[1U], q_3[4U][1U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[1U], q_3[4U][1U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[1U], q_3[5U][1U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[1U], q_3[5U][1U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[1U], q_3[6U][1U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[1U], q_3[6U][1U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[1U], q_3[7U][1U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[1U], q_3[7U][1U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[2U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[2U], q_3[0U][2U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[2U], q_3[0U][2U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[2U], q_3[1U][2U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[2U], q_3[1U][2U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[2U], q_3[2U][2U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[2U], q_3[2U][2U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[2U], q_3[3U][2U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[2U], q_3[3U][2U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[2U], q_3[4U][2U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[2U], q_3[4U][2U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[2U], q_3[5U][2U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[2U], q_3[5U][2U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[2U], q_3[6U][2U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[2U], q_3[6U][2U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[2U], q_3[7U][2U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[2U], q_3[7U][2U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[3U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[3U], q_3[0U][3U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[3U], q_3[0U][3U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[3U], q_3[1U][3U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[3U], q_3[1U][3U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[3U], q_3[2U][3U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[3U], q_3[2U][3U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[3U], q_3[3U][3U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[3U], q_3[3U][3U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[3U], q_3[4U][3U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[3U], q_3[4U][3U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[3U], q_3[5U][3U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[3U], q_3[5U][3U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[3U], q_3[6U][3U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[3U], q_3[6U][3U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[3U], q_3[7U][3U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[3U], q_3[7U][3U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[4U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[4U], q_3[0U][4U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[4U], q_3[0U][4U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[4U], q_3[1U][4U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[4U], q_3[1U][4U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[4U], q_3[2U][4U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[4U], q_3[2U][4U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[4U], q_3[3U][4U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[4U], q_3[3U][4U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[4U], q_3[4U][4U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[4U], q_3[4U][4U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[4U], q_3[5U][4U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[4U], q_3[5U][4U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[4U], q_3[6U][4U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[4U], q_3[6U][4U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[4U], q_3[7U][4U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[4U], q_3[7U][4U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[5U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[5U], q_3[0U][5U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[5U], q_3[0U][5U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[5U], q_3[1U][5U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[5U], q_3[1U][5U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[5U], q_3[2U][5U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[5U], q_3[2U][5U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[5U], q_3[3U][5U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[5U], q_3[3U][5U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[5U], q_3[4U][5U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[5U], q_3[4U][5U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[5U], q_3[5U][5U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[5U], q_3[5U][5U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[5U], q_3[6U][5U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[5U], q_3[6U][5U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[5U], q_3[7U][5U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[5U], q_3[7U][5U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[6U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[6U], q_3[0U][6U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[6U], q_3[0U][6U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[6U], q_3[1U][6U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[6U], q_3[1U][6U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[6U], q_3[2U][6U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[6U], q_3[2U][6U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[6U], q_3[3U][6U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[6U], q_3[3U][6U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[6U], q_3[4U][6U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[6U], q_3[4U][6U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[6U], q_3[5U][6U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[6U], q_3[5U][6U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[6U], q_3[6U][6U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[6U], q_3[6U][6U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[6U], q_3[7U][6U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[6U], q_3[7U][6U], s_1[0U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[0U] = sumA_1[0U] + av_0[7U];
                            }
                            if(_S109)
                            {
                                s2_0[0U][0U] = fma(av_0[7U], q_3[0U][7U], s2_0[0U][0U]);
                            }
                            else
                            {
                                s_1[0U][0U] = fma(av_0[7U], q_3[0U][7U], s_1[0U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][1U] = fma(av_0[7U], q_3[1U][7U], s2_0[0U][1U]);
                            }
                            else
                            {
                                s_1[0U][1U] = fma(av_0[7U], q_3[1U][7U], s_1[0U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][2U] = fma(av_0[7U], q_3[2U][7U], s2_0[0U][2U]);
                            }
                            else
                            {
                                s_1[0U][2U] = fma(av_0[7U], q_3[2U][7U], s_1[0U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][3U] = fma(av_0[7U], q_3[3U][7U], s2_0[0U][3U]);
                            }
                            else
                            {
                                s_1[0U][3U] = fma(av_0[7U], q_3[3U][7U], s_1[0U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][4U] = fma(av_0[7U], q_3[4U][7U], s2_0[0U][4U]);
                            }
                            else
                            {
                                s_1[0U][4U] = fma(av_0[7U], q_3[4U][7U], s_1[0U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][5U] = fma(av_0[7U], q_3[5U][7U], s2_0[0U][5U]);
                            }
                            else
                            {
                                s_1[0U][5U] = fma(av_0[7U], q_3[5U][7U], s_1[0U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][6U] = fma(av_0[7U], q_3[6U][7U], s2_0[0U][6U]);
                            }
                            else
                            {
                                s_1[0U][6U] = fma(av_0[7U], q_3[6U][7U], s_1[0U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[0U][7U] = fma(av_0[7U], q_3[7U][7U], s2_0[0U][7U]);
                            }
                            else
                            {
                                s_1[0U][7U] = fma(av_0[7U], q_3[7U][7U], s_1[0U][7U]);
                            }
                            _S97 = int(4);
                            _S126 = _S54.baseA_0;
                            break;
                        }
                        if(_S97 != int(4))
                        {
                            _S96 = _S97;
                            break;
                        }
                        _S96 = int(3);
                        break;
                    }
                    if(_S96 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(1U >= _S55)
                            {
                                _S95 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_1;
                            load8A_0(_S126 + (rowBase_0 + 1U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_1, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[0U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[0U], q_3[0U][0U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[0U], q_3[0U][0U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[0U], q_3[1U][0U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[0U], q_3[1U][0U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[0U], q_3[2U][0U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[0U], q_3[2U][0U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[0U], q_3[3U][0U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[0U], q_3[3U][0U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[0U], q_3[4U][0U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[0U], q_3[4U][0U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[0U], q_3[5U][0U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[0U], q_3[5U][0U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[0U], q_3[6U][0U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[0U], q_3[6U][0U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[0U], q_3[7U][0U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[0U], q_3[7U][0U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[1U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[1U], q_3[0U][1U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[1U], q_3[0U][1U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[1U], q_3[1U][1U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[1U], q_3[1U][1U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[1U], q_3[2U][1U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[1U], q_3[2U][1U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[1U], q_3[3U][1U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[1U], q_3[3U][1U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[1U], q_3[4U][1U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[1U], q_3[4U][1U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[1U], q_3[5U][1U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[1U], q_3[5U][1U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[1U], q_3[6U][1U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[1U], q_3[6U][1U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[1U], q_3[7U][1U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[1U], q_3[7U][1U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[2U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[2U], q_3[0U][2U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[2U], q_3[0U][2U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[2U], q_3[1U][2U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[2U], q_3[1U][2U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[2U], q_3[2U][2U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[2U], q_3[2U][2U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[2U], q_3[3U][2U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[2U], q_3[3U][2U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[2U], q_3[4U][2U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[2U], q_3[4U][2U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[2U], q_3[5U][2U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[2U], q_3[5U][2U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[2U], q_3[6U][2U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[2U], q_3[6U][2U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[2U], q_3[7U][2U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[2U], q_3[7U][2U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[3U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[3U], q_3[0U][3U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[3U], q_3[0U][3U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[3U], q_3[1U][3U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[3U], q_3[1U][3U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[3U], q_3[2U][3U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[3U], q_3[2U][3U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[3U], q_3[3U][3U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[3U], q_3[3U][3U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[3U], q_3[4U][3U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[3U], q_3[4U][3U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[3U], q_3[5U][3U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[3U], q_3[5U][3U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[3U], q_3[6U][3U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[3U], q_3[6U][3U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[3U], q_3[7U][3U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[3U], q_3[7U][3U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[4U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[4U], q_3[0U][4U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[4U], q_3[0U][4U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[4U], q_3[1U][4U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[4U], q_3[1U][4U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[4U], q_3[2U][4U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[4U], q_3[2U][4U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[4U], q_3[3U][4U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[4U], q_3[3U][4U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[4U], q_3[4U][4U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[4U], q_3[4U][4U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[4U], q_3[5U][4U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[4U], q_3[5U][4U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[4U], q_3[6U][4U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[4U], q_3[6U][4U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[4U], q_3[7U][4U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[4U], q_3[7U][4U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[5U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[5U], q_3[0U][5U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[5U], q_3[0U][5U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[5U], q_3[1U][5U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[5U], q_3[1U][5U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[5U], q_3[2U][5U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[5U], q_3[2U][5U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[5U], q_3[3U][5U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[5U], q_3[3U][5U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[5U], q_3[4U][5U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[5U], q_3[4U][5U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[5U], q_3[5U][5U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[5U], q_3[5U][5U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[5U], q_3[6U][5U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[5U], q_3[6U][5U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[5U], q_3[7U][5U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[5U], q_3[7U][5U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[6U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[6U], q_3[0U][6U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[6U], q_3[0U][6U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[6U], q_3[1U][6U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[6U], q_3[1U][6U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[6U], q_3[2U][6U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[6U], q_3[2U][6U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[6U], q_3[3U][6U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[6U], q_3[3U][6U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[6U], q_3[4U][6U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[6U], q_3[4U][6U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[6U], q_3[5U][6U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[6U], q_3[5U][6U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[6U], q_3[6U][6U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[6U], q_3[6U][6U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[6U], q_3[7U][6U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[6U], q_3[7U][6U], s_1[1U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[1U] = sumA_1[1U] + av_1[7U];
                            }
                            if(_S109)
                            {
                                s2_0[1U][0U] = fma(av_1[7U], q_3[0U][7U], s2_0[1U][0U]);
                            }
                            else
                            {
                                s_1[1U][0U] = fma(av_1[7U], q_3[0U][7U], s_1[1U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][1U] = fma(av_1[7U], q_3[1U][7U], s2_0[1U][1U]);
                            }
                            else
                            {
                                s_1[1U][1U] = fma(av_1[7U], q_3[1U][7U], s_1[1U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][2U] = fma(av_1[7U], q_3[2U][7U], s2_0[1U][2U]);
                            }
                            else
                            {
                                s_1[1U][2U] = fma(av_1[7U], q_3[2U][7U], s_1[1U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][3U] = fma(av_1[7U], q_3[3U][7U], s2_0[1U][3U]);
                            }
                            else
                            {
                                s_1[1U][3U] = fma(av_1[7U], q_3[3U][7U], s_1[1U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][4U] = fma(av_1[7U], q_3[4U][7U], s2_0[1U][4U]);
                            }
                            else
                            {
                                s_1[1U][4U] = fma(av_1[7U], q_3[4U][7U], s_1[1U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][5U] = fma(av_1[7U], q_3[5U][7U], s2_0[1U][5U]);
                            }
                            else
                            {
                                s_1[1U][5U] = fma(av_1[7U], q_3[5U][7U], s_1[1U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][6U] = fma(av_1[7U], q_3[6U][7U], s2_0[1U][6U]);
                            }
                            else
                            {
                                s_1[1U][6U] = fma(av_1[7U], q_3[6U][7U], s_1[1U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[1U][7U] = fma(av_1[7U], q_3[7U][7U], s2_0[1U][7U]);
                            }
                            else
                            {
                                s_1[1U][7U] = fma(av_1[7U], q_3[7U][7U], s_1[1U][7U]);
                            }
                            _S95 = int(4);
                            break;
                        }
                        if(_S95 != int(4))
                        {
                            _S94 = _S95;
                            break;
                        }
                        _S94 = int(3);
                        break;
                    }
                    if(_S94 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(2U >= _S55)
                            {
                                _S93 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_2;
                            load8A_0(_S126 + (rowBase_0 + 2U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_2, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[0U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[0U], q_3[0U][0U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[0U], q_3[0U][0U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[0U], q_3[1U][0U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[0U], q_3[1U][0U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[0U], q_3[2U][0U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[0U], q_3[2U][0U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[0U], q_3[3U][0U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[0U], q_3[3U][0U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[0U], q_3[4U][0U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[0U], q_3[4U][0U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[0U], q_3[5U][0U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[0U], q_3[5U][0U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[0U], q_3[6U][0U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[0U], q_3[6U][0U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[0U], q_3[7U][0U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[0U], q_3[7U][0U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[1U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[1U], q_3[0U][1U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[1U], q_3[0U][1U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[1U], q_3[1U][1U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[1U], q_3[1U][1U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[1U], q_3[2U][1U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[1U], q_3[2U][1U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[1U], q_3[3U][1U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[1U], q_3[3U][1U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[1U], q_3[4U][1U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[1U], q_3[4U][1U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[1U], q_3[5U][1U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[1U], q_3[5U][1U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[1U], q_3[6U][1U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[1U], q_3[6U][1U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[1U], q_3[7U][1U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[1U], q_3[7U][1U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[2U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[2U], q_3[0U][2U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[2U], q_3[0U][2U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[2U], q_3[1U][2U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[2U], q_3[1U][2U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[2U], q_3[2U][2U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[2U], q_3[2U][2U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[2U], q_3[3U][2U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[2U], q_3[3U][2U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[2U], q_3[4U][2U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[2U], q_3[4U][2U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[2U], q_3[5U][2U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[2U], q_3[5U][2U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[2U], q_3[6U][2U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[2U], q_3[6U][2U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[2U], q_3[7U][2U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[2U], q_3[7U][2U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[3U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[3U], q_3[0U][3U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[3U], q_3[0U][3U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[3U], q_3[1U][3U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[3U], q_3[1U][3U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[3U], q_3[2U][3U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[3U], q_3[2U][3U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[3U], q_3[3U][3U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[3U], q_3[3U][3U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[3U], q_3[4U][3U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[3U], q_3[4U][3U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[3U], q_3[5U][3U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[3U], q_3[5U][3U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[3U], q_3[6U][3U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[3U], q_3[6U][3U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[3U], q_3[7U][3U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[3U], q_3[7U][3U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[4U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[4U], q_3[0U][4U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[4U], q_3[0U][4U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[4U], q_3[1U][4U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[4U], q_3[1U][4U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[4U], q_3[2U][4U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[4U], q_3[2U][4U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[4U], q_3[3U][4U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[4U], q_3[3U][4U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[4U], q_3[4U][4U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[4U], q_3[4U][4U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[4U], q_3[5U][4U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[4U], q_3[5U][4U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[4U], q_3[6U][4U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[4U], q_3[6U][4U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[4U], q_3[7U][4U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[4U], q_3[7U][4U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[5U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[5U], q_3[0U][5U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[5U], q_3[0U][5U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[5U], q_3[1U][5U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[5U], q_3[1U][5U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[5U], q_3[2U][5U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[5U], q_3[2U][5U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[5U], q_3[3U][5U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[5U], q_3[3U][5U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[5U], q_3[4U][5U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[5U], q_3[4U][5U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[5U], q_3[5U][5U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[5U], q_3[5U][5U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[5U], q_3[6U][5U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[5U], q_3[6U][5U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[5U], q_3[7U][5U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[5U], q_3[7U][5U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[6U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[6U], q_3[0U][6U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[6U], q_3[0U][6U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[6U], q_3[1U][6U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[6U], q_3[1U][6U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[6U], q_3[2U][6U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[6U], q_3[2U][6U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[6U], q_3[3U][6U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[6U], q_3[3U][6U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[6U], q_3[4U][6U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[6U], q_3[4U][6U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[6U], q_3[5U][6U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[6U], q_3[5U][6U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[6U], q_3[6U][6U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[6U], q_3[6U][6U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[6U], q_3[7U][6U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[6U], q_3[7U][6U], s_1[2U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[2U] = sumA_1[2U] + av_2[7U];
                            }
                            if(_S109)
                            {
                                s2_0[2U][0U] = fma(av_2[7U], q_3[0U][7U], s2_0[2U][0U]);
                            }
                            else
                            {
                                s_1[2U][0U] = fma(av_2[7U], q_3[0U][7U], s_1[2U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][1U] = fma(av_2[7U], q_3[1U][7U], s2_0[2U][1U]);
                            }
                            else
                            {
                                s_1[2U][1U] = fma(av_2[7U], q_3[1U][7U], s_1[2U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][2U] = fma(av_2[7U], q_3[2U][7U], s2_0[2U][2U]);
                            }
                            else
                            {
                                s_1[2U][2U] = fma(av_2[7U], q_3[2U][7U], s_1[2U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][3U] = fma(av_2[7U], q_3[3U][7U], s2_0[2U][3U]);
                            }
                            else
                            {
                                s_1[2U][3U] = fma(av_2[7U], q_3[3U][7U], s_1[2U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][4U] = fma(av_2[7U], q_3[4U][7U], s2_0[2U][4U]);
                            }
                            else
                            {
                                s_1[2U][4U] = fma(av_2[7U], q_3[4U][7U], s_1[2U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][5U] = fma(av_2[7U], q_3[5U][7U], s2_0[2U][5U]);
                            }
                            else
                            {
                                s_1[2U][5U] = fma(av_2[7U], q_3[5U][7U], s_1[2U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][6U] = fma(av_2[7U], q_3[6U][7U], s2_0[2U][6U]);
                            }
                            else
                            {
                                s_1[2U][6U] = fma(av_2[7U], q_3[6U][7U], s_1[2U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[2U][7U] = fma(av_2[7U], q_3[7U][7U], s2_0[2U][7U]);
                            }
                            else
                            {
                                s_1[2U][7U] = fma(av_2[7U], q_3[7U][7U], s_1[2U][7U]);
                            }
                            _S93 = int(4);
                            break;
                        }
                        if(_S93 != int(4))
                        {
                            _S92 = _S93;
                            break;
                        }
                        _S92 = int(3);
                        break;
                    }
                    if(_S92 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(3U >= _S55)
                            {
                                _S91 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_3;
                            load8A_0(_S126 + (rowBase_0 + 3U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_3, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[0U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[0U], q_3[0U][0U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[0U], q_3[0U][0U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[0U], q_3[1U][0U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[0U], q_3[1U][0U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[0U], q_3[2U][0U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[0U], q_3[2U][0U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[0U], q_3[3U][0U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[0U], q_3[3U][0U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[0U], q_3[4U][0U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[0U], q_3[4U][0U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[0U], q_3[5U][0U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[0U], q_3[5U][0U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[0U], q_3[6U][0U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[0U], q_3[6U][0U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[0U], q_3[7U][0U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[0U], q_3[7U][0U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[1U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[1U], q_3[0U][1U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[1U], q_3[0U][1U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[1U], q_3[1U][1U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[1U], q_3[1U][1U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[1U], q_3[2U][1U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[1U], q_3[2U][1U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[1U], q_3[3U][1U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[1U], q_3[3U][1U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[1U], q_3[4U][1U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[1U], q_3[4U][1U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[1U], q_3[5U][1U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[1U], q_3[5U][1U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[1U], q_3[6U][1U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[1U], q_3[6U][1U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[1U], q_3[7U][1U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[1U], q_3[7U][1U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[2U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[2U], q_3[0U][2U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[2U], q_3[0U][2U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[2U], q_3[1U][2U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[2U], q_3[1U][2U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[2U], q_3[2U][2U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[2U], q_3[2U][2U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[2U], q_3[3U][2U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[2U], q_3[3U][2U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[2U], q_3[4U][2U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[2U], q_3[4U][2U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[2U], q_3[5U][2U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[2U], q_3[5U][2U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[2U], q_3[6U][2U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[2U], q_3[6U][2U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[2U], q_3[7U][2U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[2U], q_3[7U][2U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[3U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[3U], q_3[0U][3U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[3U], q_3[0U][3U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[3U], q_3[1U][3U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[3U], q_3[1U][3U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[3U], q_3[2U][3U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[3U], q_3[2U][3U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[3U], q_3[3U][3U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[3U], q_3[3U][3U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[3U], q_3[4U][3U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[3U], q_3[4U][3U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[3U], q_3[5U][3U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[3U], q_3[5U][3U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[3U], q_3[6U][3U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[3U], q_3[6U][3U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[3U], q_3[7U][3U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[3U], q_3[7U][3U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[4U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[4U], q_3[0U][4U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[4U], q_3[0U][4U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[4U], q_3[1U][4U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[4U], q_3[1U][4U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[4U], q_3[2U][4U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[4U], q_3[2U][4U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[4U], q_3[3U][4U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[4U], q_3[3U][4U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[4U], q_3[4U][4U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[4U], q_3[4U][4U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[4U], q_3[5U][4U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[4U], q_3[5U][4U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[4U], q_3[6U][4U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[4U], q_3[6U][4U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[4U], q_3[7U][4U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[4U], q_3[7U][4U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[5U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[5U], q_3[0U][5U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[5U], q_3[0U][5U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[5U], q_3[1U][5U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[5U], q_3[1U][5U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[5U], q_3[2U][5U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[5U], q_3[2U][5U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[5U], q_3[3U][5U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[5U], q_3[3U][5U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[5U], q_3[4U][5U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[5U], q_3[4U][5U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[5U], q_3[5U][5U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[5U], q_3[5U][5U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[5U], q_3[6U][5U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[5U], q_3[6U][5U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[5U], q_3[7U][5U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[5U], q_3[7U][5U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[6U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[6U], q_3[0U][6U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[6U], q_3[0U][6U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[6U], q_3[1U][6U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[6U], q_3[1U][6U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[6U], q_3[2U][6U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[6U], q_3[2U][6U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[6U], q_3[3U][6U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[6U], q_3[3U][6U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[6U], q_3[4U][6U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[6U], q_3[4U][6U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[6U], q_3[5U][6U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[6U], q_3[5U][6U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[6U], q_3[6U][6U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[6U], q_3[6U][6U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[6U], q_3[7U][6U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[6U], q_3[7U][6U], s_1[3U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[3U] = sumA_1[3U] + av_3[7U];
                            }
                            if(_S109)
                            {
                                s2_0[3U][0U] = fma(av_3[7U], q_3[0U][7U], s2_0[3U][0U]);
                            }
                            else
                            {
                                s_1[3U][0U] = fma(av_3[7U], q_3[0U][7U], s_1[3U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][1U] = fma(av_3[7U], q_3[1U][7U], s2_0[3U][1U]);
                            }
                            else
                            {
                                s_1[3U][1U] = fma(av_3[7U], q_3[1U][7U], s_1[3U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][2U] = fma(av_3[7U], q_3[2U][7U], s2_0[3U][2U]);
                            }
                            else
                            {
                                s_1[3U][2U] = fma(av_3[7U], q_3[2U][7U], s_1[3U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][3U] = fma(av_3[7U], q_3[3U][7U], s2_0[3U][3U]);
                            }
                            else
                            {
                                s_1[3U][3U] = fma(av_3[7U], q_3[3U][7U], s_1[3U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][4U] = fma(av_3[7U], q_3[4U][7U], s2_0[3U][4U]);
                            }
                            else
                            {
                                s_1[3U][4U] = fma(av_3[7U], q_3[4U][7U], s_1[3U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][5U] = fma(av_3[7U], q_3[5U][7U], s2_0[3U][5U]);
                            }
                            else
                            {
                                s_1[3U][5U] = fma(av_3[7U], q_3[5U][7U], s_1[3U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][6U] = fma(av_3[7U], q_3[6U][7U], s2_0[3U][6U]);
                            }
                            else
                            {
                                s_1[3U][6U] = fma(av_3[7U], q_3[6U][7U], s_1[3U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[3U][7U] = fma(av_3[7U], q_3[7U][7U], s2_0[3U][7U]);
                            }
                            else
                            {
                                s_1[3U][7U] = fma(av_3[7U], q_3[7U][7U], s_1[3U][7U]);
                            }
                            _S91 = int(4);
                            break;
                        }
                        if(_S91 != int(4))
                        {
                            _S90 = _S91;
                            break;
                        }
                        _S90 = int(3);
                        break;
                    }
                    if(_S90 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(4U >= _S55)
                            {
                                _S89 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_4;
                            load8A_0(_S126 + (rowBase_0 + 4U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_4, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[0U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[0U], q_3[0U][0U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[0U], q_3[0U][0U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[0U], q_3[1U][0U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[0U], q_3[1U][0U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[0U], q_3[2U][0U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[0U], q_3[2U][0U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[0U], q_3[3U][0U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[0U], q_3[3U][0U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[0U], q_3[4U][0U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[0U], q_3[4U][0U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[0U], q_3[5U][0U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[0U], q_3[5U][0U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[0U], q_3[6U][0U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[0U], q_3[6U][0U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[0U], q_3[7U][0U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[0U], q_3[7U][0U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[1U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[1U], q_3[0U][1U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[1U], q_3[0U][1U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[1U], q_3[1U][1U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[1U], q_3[1U][1U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[1U], q_3[2U][1U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[1U], q_3[2U][1U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[1U], q_3[3U][1U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[1U], q_3[3U][1U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[1U], q_3[4U][1U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[1U], q_3[4U][1U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[1U], q_3[5U][1U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[1U], q_3[5U][1U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[1U], q_3[6U][1U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[1U], q_3[6U][1U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[1U], q_3[7U][1U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[1U], q_3[7U][1U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[2U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[2U], q_3[0U][2U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[2U], q_3[0U][2U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[2U], q_3[1U][2U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[2U], q_3[1U][2U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[2U], q_3[2U][2U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[2U], q_3[2U][2U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[2U], q_3[3U][2U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[2U], q_3[3U][2U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[2U], q_3[4U][2U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[2U], q_3[4U][2U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[2U], q_3[5U][2U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[2U], q_3[5U][2U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[2U], q_3[6U][2U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[2U], q_3[6U][2U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[2U], q_3[7U][2U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[2U], q_3[7U][2U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[3U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[3U], q_3[0U][3U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[3U], q_3[0U][3U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[3U], q_3[1U][3U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[3U], q_3[1U][3U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[3U], q_3[2U][3U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[3U], q_3[2U][3U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[3U], q_3[3U][3U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[3U], q_3[3U][3U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[3U], q_3[4U][3U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[3U], q_3[4U][3U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[3U], q_3[5U][3U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[3U], q_3[5U][3U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[3U], q_3[6U][3U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[3U], q_3[6U][3U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[3U], q_3[7U][3U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[3U], q_3[7U][3U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[4U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[4U], q_3[0U][4U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[4U], q_3[0U][4U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[4U], q_3[1U][4U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[4U], q_3[1U][4U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[4U], q_3[2U][4U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[4U], q_3[2U][4U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[4U], q_3[3U][4U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[4U], q_3[3U][4U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[4U], q_3[4U][4U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[4U], q_3[4U][4U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[4U], q_3[5U][4U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[4U], q_3[5U][4U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[4U], q_3[6U][4U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[4U], q_3[6U][4U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[4U], q_3[7U][4U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[4U], q_3[7U][4U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[5U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[5U], q_3[0U][5U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[5U], q_3[0U][5U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[5U], q_3[1U][5U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[5U], q_3[1U][5U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[5U], q_3[2U][5U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[5U], q_3[2U][5U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[5U], q_3[3U][5U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[5U], q_3[3U][5U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[5U], q_3[4U][5U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[5U], q_3[4U][5U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[5U], q_3[5U][5U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[5U], q_3[5U][5U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[5U], q_3[6U][5U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[5U], q_3[6U][5U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[5U], q_3[7U][5U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[5U], q_3[7U][5U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[6U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[6U], q_3[0U][6U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[6U], q_3[0U][6U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[6U], q_3[1U][6U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[6U], q_3[1U][6U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[6U], q_3[2U][6U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[6U], q_3[2U][6U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[6U], q_3[3U][6U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[6U], q_3[3U][6U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[6U], q_3[4U][6U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[6U], q_3[4U][6U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[6U], q_3[5U][6U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[6U], q_3[5U][6U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[6U], q_3[6U][6U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[6U], q_3[6U][6U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[6U], q_3[7U][6U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[6U], q_3[7U][6U], s_1[4U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[4U] = sumA_1[4U] + av_4[7U];
                            }
                            if(_S109)
                            {
                                s2_0[4U][0U] = fma(av_4[7U], q_3[0U][7U], s2_0[4U][0U]);
                            }
                            else
                            {
                                s_1[4U][0U] = fma(av_4[7U], q_3[0U][7U], s_1[4U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][1U] = fma(av_4[7U], q_3[1U][7U], s2_0[4U][1U]);
                            }
                            else
                            {
                                s_1[4U][1U] = fma(av_4[7U], q_3[1U][7U], s_1[4U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][2U] = fma(av_4[7U], q_3[2U][7U], s2_0[4U][2U]);
                            }
                            else
                            {
                                s_1[4U][2U] = fma(av_4[7U], q_3[2U][7U], s_1[4U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][3U] = fma(av_4[7U], q_3[3U][7U], s2_0[4U][3U]);
                            }
                            else
                            {
                                s_1[4U][3U] = fma(av_4[7U], q_3[3U][7U], s_1[4U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][4U] = fma(av_4[7U], q_3[4U][7U], s2_0[4U][4U]);
                            }
                            else
                            {
                                s_1[4U][4U] = fma(av_4[7U], q_3[4U][7U], s_1[4U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][5U] = fma(av_4[7U], q_3[5U][7U], s2_0[4U][5U]);
                            }
                            else
                            {
                                s_1[4U][5U] = fma(av_4[7U], q_3[5U][7U], s_1[4U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][6U] = fma(av_4[7U], q_3[6U][7U], s2_0[4U][6U]);
                            }
                            else
                            {
                                s_1[4U][6U] = fma(av_4[7U], q_3[6U][7U], s_1[4U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[4U][7U] = fma(av_4[7U], q_3[7U][7U], s2_0[4U][7U]);
                            }
                            else
                            {
                                s_1[4U][7U] = fma(av_4[7U], q_3[7U][7U], s_1[4U][7U]);
                            }
                            _S89 = int(4);
                            break;
                        }
                        if(_S89 != int(4))
                        {
                            _S88 = _S89;
                            break;
                        }
                        _S88 = int(3);
                        break;
                    }
                    if(_S88 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(5U >= _S55)
                            {
                                _S87 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_5;
                            load8A_0(_S126 + (rowBase_0 + 5U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_5, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[0U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[0U], q_3[0U][0U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[0U], q_3[0U][0U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[0U], q_3[1U][0U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[0U], q_3[1U][0U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[0U], q_3[2U][0U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[0U], q_3[2U][0U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[0U], q_3[3U][0U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[0U], q_3[3U][0U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[0U], q_3[4U][0U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[0U], q_3[4U][0U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[0U], q_3[5U][0U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[0U], q_3[5U][0U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[0U], q_3[6U][0U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[0U], q_3[6U][0U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[0U], q_3[7U][0U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[0U], q_3[7U][0U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[1U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[1U], q_3[0U][1U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[1U], q_3[0U][1U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[1U], q_3[1U][1U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[1U], q_3[1U][1U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[1U], q_3[2U][1U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[1U], q_3[2U][1U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[1U], q_3[3U][1U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[1U], q_3[3U][1U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[1U], q_3[4U][1U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[1U], q_3[4U][1U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[1U], q_3[5U][1U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[1U], q_3[5U][1U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[1U], q_3[6U][1U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[1U], q_3[6U][1U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[1U], q_3[7U][1U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[1U], q_3[7U][1U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[2U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[2U], q_3[0U][2U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[2U], q_3[0U][2U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[2U], q_3[1U][2U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[2U], q_3[1U][2U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[2U], q_3[2U][2U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[2U], q_3[2U][2U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[2U], q_3[3U][2U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[2U], q_3[3U][2U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[2U], q_3[4U][2U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[2U], q_3[4U][2U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[2U], q_3[5U][2U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[2U], q_3[5U][2U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[2U], q_3[6U][2U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[2U], q_3[6U][2U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[2U], q_3[7U][2U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[2U], q_3[7U][2U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[3U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[3U], q_3[0U][3U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[3U], q_3[0U][3U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[3U], q_3[1U][3U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[3U], q_3[1U][3U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[3U], q_3[2U][3U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[3U], q_3[2U][3U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[3U], q_3[3U][3U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[3U], q_3[3U][3U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[3U], q_3[4U][3U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[3U], q_3[4U][3U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[3U], q_3[5U][3U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[3U], q_3[5U][3U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[3U], q_3[6U][3U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[3U], q_3[6U][3U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[3U], q_3[7U][3U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[3U], q_3[7U][3U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[4U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[4U], q_3[0U][4U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[4U], q_3[0U][4U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[4U], q_3[1U][4U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[4U], q_3[1U][4U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[4U], q_3[2U][4U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[4U], q_3[2U][4U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[4U], q_3[3U][4U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[4U], q_3[3U][4U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[4U], q_3[4U][4U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[4U], q_3[4U][4U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[4U], q_3[5U][4U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[4U], q_3[5U][4U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[4U], q_3[6U][4U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[4U], q_3[6U][4U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[4U], q_3[7U][4U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[4U], q_3[7U][4U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[5U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[5U], q_3[0U][5U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[5U], q_3[0U][5U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[5U], q_3[1U][5U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[5U], q_3[1U][5U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[5U], q_3[2U][5U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[5U], q_3[2U][5U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[5U], q_3[3U][5U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[5U], q_3[3U][5U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[5U], q_3[4U][5U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[5U], q_3[4U][5U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[5U], q_3[5U][5U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[5U], q_3[5U][5U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[5U], q_3[6U][5U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[5U], q_3[6U][5U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[5U], q_3[7U][5U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[5U], q_3[7U][5U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[6U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[6U], q_3[0U][6U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[6U], q_3[0U][6U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[6U], q_3[1U][6U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[6U], q_3[1U][6U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[6U], q_3[2U][6U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[6U], q_3[2U][6U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[6U], q_3[3U][6U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[6U], q_3[3U][6U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[6U], q_3[4U][6U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[6U], q_3[4U][6U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[6U], q_3[5U][6U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[6U], q_3[5U][6U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[6U], q_3[6U][6U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[6U], q_3[6U][6U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[6U], q_3[7U][6U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[6U], q_3[7U][6U], s_1[5U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[5U] = sumA_1[5U] + av_5[7U];
                            }
                            if(_S109)
                            {
                                s2_0[5U][0U] = fma(av_5[7U], q_3[0U][7U], s2_0[5U][0U]);
                            }
                            else
                            {
                                s_1[5U][0U] = fma(av_5[7U], q_3[0U][7U], s_1[5U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][1U] = fma(av_5[7U], q_3[1U][7U], s2_0[5U][1U]);
                            }
                            else
                            {
                                s_1[5U][1U] = fma(av_5[7U], q_3[1U][7U], s_1[5U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][2U] = fma(av_5[7U], q_3[2U][7U], s2_0[5U][2U]);
                            }
                            else
                            {
                                s_1[5U][2U] = fma(av_5[7U], q_3[2U][7U], s_1[5U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][3U] = fma(av_5[7U], q_3[3U][7U], s2_0[5U][3U]);
                            }
                            else
                            {
                                s_1[5U][3U] = fma(av_5[7U], q_3[3U][7U], s_1[5U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][4U] = fma(av_5[7U], q_3[4U][7U], s2_0[5U][4U]);
                            }
                            else
                            {
                                s_1[5U][4U] = fma(av_5[7U], q_3[4U][7U], s_1[5U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][5U] = fma(av_5[7U], q_3[5U][7U], s2_0[5U][5U]);
                            }
                            else
                            {
                                s_1[5U][5U] = fma(av_5[7U], q_3[5U][7U], s_1[5U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][6U] = fma(av_5[7U], q_3[6U][7U], s2_0[5U][6U]);
                            }
                            else
                            {
                                s_1[5U][6U] = fma(av_5[7U], q_3[6U][7U], s_1[5U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[5U][7U] = fma(av_5[7U], q_3[7U][7U], s2_0[5U][7U]);
                            }
                            else
                            {
                                s_1[5U][7U] = fma(av_5[7U], q_3[7U][7U], s_1[5U][7U]);
                            }
                            _S87 = int(4);
                            break;
                        }
                        if(_S87 != int(4))
                        {
                            _S86 = _S87;
                            break;
                        }
                        _S86 = int(3);
                        break;
                    }
                    if(_S86 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(6U >= _S55)
                            {
                                _S85 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_6;
                            load8A_0(_S126 + (rowBase_0 + 6U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_6, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[0U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[0U], q_3[0U][0U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[0U], q_3[0U][0U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[0U], q_3[1U][0U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[0U], q_3[1U][0U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[0U], q_3[2U][0U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[0U], q_3[2U][0U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[0U], q_3[3U][0U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[0U], q_3[3U][0U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[0U], q_3[4U][0U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[0U], q_3[4U][0U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[0U], q_3[5U][0U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[0U], q_3[5U][0U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[0U], q_3[6U][0U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[0U], q_3[6U][0U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[0U], q_3[7U][0U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[0U], q_3[7U][0U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[1U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[1U], q_3[0U][1U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[1U], q_3[0U][1U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[1U], q_3[1U][1U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[1U], q_3[1U][1U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[1U], q_3[2U][1U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[1U], q_3[2U][1U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[1U], q_3[3U][1U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[1U], q_3[3U][1U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[1U], q_3[4U][1U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[1U], q_3[4U][1U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[1U], q_3[5U][1U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[1U], q_3[5U][1U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[1U], q_3[6U][1U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[1U], q_3[6U][1U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[1U], q_3[7U][1U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[1U], q_3[7U][1U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[2U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[2U], q_3[0U][2U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[2U], q_3[0U][2U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[2U], q_3[1U][2U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[2U], q_3[1U][2U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[2U], q_3[2U][2U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[2U], q_3[2U][2U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[2U], q_3[3U][2U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[2U], q_3[3U][2U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[2U], q_3[4U][2U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[2U], q_3[4U][2U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[2U], q_3[5U][2U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[2U], q_3[5U][2U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[2U], q_3[6U][2U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[2U], q_3[6U][2U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[2U], q_3[7U][2U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[2U], q_3[7U][2U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[3U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[3U], q_3[0U][3U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[3U], q_3[0U][3U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[3U], q_3[1U][3U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[3U], q_3[1U][3U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[3U], q_3[2U][3U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[3U], q_3[2U][3U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[3U], q_3[3U][3U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[3U], q_3[3U][3U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[3U], q_3[4U][3U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[3U], q_3[4U][3U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[3U], q_3[5U][3U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[3U], q_3[5U][3U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[3U], q_3[6U][3U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[3U], q_3[6U][3U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[3U], q_3[7U][3U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[3U], q_3[7U][3U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[4U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[4U], q_3[0U][4U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[4U], q_3[0U][4U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[4U], q_3[1U][4U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[4U], q_3[1U][4U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[4U], q_3[2U][4U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[4U], q_3[2U][4U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[4U], q_3[3U][4U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[4U], q_3[3U][4U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[4U], q_3[4U][4U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[4U], q_3[4U][4U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[4U], q_3[5U][4U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[4U], q_3[5U][4U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[4U], q_3[6U][4U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[4U], q_3[6U][4U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[4U], q_3[7U][4U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[4U], q_3[7U][4U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[5U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[5U], q_3[0U][5U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[5U], q_3[0U][5U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[5U], q_3[1U][5U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[5U], q_3[1U][5U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[5U], q_3[2U][5U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[5U], q_3[2U][5U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[5U], q_3[3U][5U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[5U], q_3[3U][5U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[5U], q_3[4U][5U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[5U], q_3[4U][5U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[5U], q_3[5U][5U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[5U], q_3[5U][5U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[5U], q_3[6U][5U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[5U], q_3[6U][5U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[5U], q_3[7U][5U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[5U], q_3[7U][5U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[6U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[6U], q_3[0U][6U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[6U], q_3[0U][6U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[6U], q_3[1U][6U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[6U], q_3[1U][6U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[6U], q_3[2U][6U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[6U], q_3[2U][6U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[6U], q_3[3U][6U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[6U], q_3[3U][6U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[6U], q_3[4U][6U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[6U], q_3[4U][6U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[6U], q_3[5U][6U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[6U], q_3[5U][6U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[6U], q_3[6U][6U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[6U], q_3[6U][6U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[6U], q_3[7U][6U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[6U], q_3[7U][6U], s_1[6U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[6U] = sumA_1[6U] + av_6[7U];
                            }
                            if(_S109)
                            {
                                s2_0[6U][0U] = fma(av_6[7U], q_3[0U][7U], s2_0[6U][0U]);
                            }
                            else
                            {
                                s_1[6U][0U] = fma(av_6[7U], q_3[0U][7U], s_1[6U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][1U] = fma(av_6[7U], q_3[1U][7U], s2_0[6U][1U]);
                            }
                            else
                            {
                                s_1[6U][1U] = fma(av_6[7U], q_3[1U][7U], s_1[6U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][2U] = fma(av_6[7U], q_3[2U][7U], s2_0[6U][2U]);
                            }
                            else
                            {
                                s_1[6U][2U] = fma(av_6[7U], q_3[2U][7U], s_1[6U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][3U] = fma(av_6[7U], q_3[3U][7U], s2_0[6U][3U]);
                            }
                            else
                            {
                                s_1[6U][3U] = fma(av_6[7U], q_3[3U][7U], s_1[6U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][4U] = fma(av_6[7U], q_3[4U][7U], s2_0[6U][4U]);
                            }
                            else
                            {
                                s_1[6U][4U] = fma(av_6[7U], q_3[4U][7U], s_1[6U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][5U] = fma(av_6[7U], q_3[5U][7U], s2_0[6U][5U]);
                            }
                            else
                            {
                                s_1[6U][5U] = fma(av_6[7U], q_3[5U][7U], s_1[6U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][6U] = fma(av_6[7U], q_3[6U][7U], s2_0[6U][6U]);
                            }
                            else
                            {
                                s_1[6U][6U] = fma(av_6[7U], q_3[6U][7U], s_1[6U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[6U][7U] = fma(av_6[7U], q_3[7U][7U], s2_0[6U][7U]);
                            }
                            else
                            {
                                s_1[6U][7U] = fma(av_6[7U], q_3[7U][7U], s_1[6U][7U]);
                            }
                            _S85 = int(4);
                            break;
                        }
                        if(_S85 != int(4))
                        {
                            _S84 = _S85;
                            break;
                        }
                        _S84 = int(3);
                        break;
                    }
                    if(_S84 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(7U >= _S55)
                            {
                                _S83 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_7;
                            load8A_0(_S126 + (rowBase_0 + 7U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_7, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[0U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[0U], q_3[0U][0U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[0U], q_3[0U][0U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[0U], q_3[1U][0U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[0U], q_3[1U][0U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[0U], q_3[2U][0U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[0U], q_3[2U][0U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[0U], q_3[3U][0U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[0U], q_3[3U][0U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[0U], q_3[4U][0U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[0U], q_3[4U][0U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[0U], q_3[5U][0U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[0U], q_3[5U][0U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[0U], q_3[6U][0U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[0U], q_3[6U][0U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[0U], q_3[7U][0U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[0U], q_3[7U][0U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[1U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[1U], q_3[0U][1U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[1U], q_3[0U][1U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[1U], q_3[1U][1U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[1U], q_3[1U][1U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[1U], q_3[2U][1U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[1U], q_3[2U][1U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[1U], q_3[3U][1U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[1U], q_3[3U][1U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[1U], q_3[4U][1U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[1U], q_3[4U][1U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[1U], q_3[5U][1U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[1U], q_3[5U][1U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[1U], q_3[6U][1U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[1U], q_3[6U][1U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[1U], q_3[7U][1U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[1U], q_3[7U][1U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[2U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[2U], q_3[0U][2U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[2U], q_3[0U][2U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[2U], q_3[1U][2U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[2U], q_3[1U][2U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[2U], q_3[2U][2U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[2U], q_3[2U][2U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[2U], q_3[3U][2U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[2U], q_3[3U][2U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[2U], q_3[4U][2U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[2U], q_3[4U][2U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[2U], q_3[5U][2U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[2U], q_3[5U][2U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[2U], q_3[6U][2U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[2U], q_3[6U][2U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[2U], q_3[7U][2U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[2U], q_3[7U][2U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[3U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[3U], q_3[0U][3U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[3U], q_3[0U][3U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[3U], q_3[1U][3U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[3U], q_3[1U][3U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[3U], q_3[2U][3U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[3U], q_3[2U][3U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[3U], q_3[3U][3U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[3U], q_3[3U][3U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[3U], q_3[4U][3U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[3U], q_3[4U][3U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[3U], q_3[5U][3U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[3U], q_3[5U][3U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[3U], q_3[6U][3U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[3U], q_3[6U][3U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[3U], q_3[7U][3U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[3U], q_3[7U][3U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[4U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[4U], q_3[0U][4U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[4U], q_3[0U][4U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[4U], q_3[1U][4U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[4U], q_3[1U][4U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[4U], q_3[2U][4U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[4U], q_3[2U][4U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[4U], q_3[3U][4U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[4U], q_3[3U][4U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[4U], q_3[4U][4U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[4U], q_3[4U][4U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[4U], q_3[5U][4U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[4U], q_3[5U][4U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[4U], q_3[6U][4U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[4U], q_3[6U][4U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[4U], q_3[7U][4U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[4U], q_3[7U][4U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[5U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[5U], q_3[0U][5U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[5U], q_3[0U][5U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[5U], q_3[1U][5U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[5U], q_3[1U][5U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[5U], q_3[2U][5U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[5U], q_3[2U][5U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[5U], q_3[3U][5U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[5U], q_3[3U][5U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[5U], q_3[4U][5U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[5U], q_3[4U][5U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[5U], q_3[5U][5U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[5U], q_3[5U][5U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[5U], q_3[6U][5U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[5U], q_3[6U][5U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[5U], q_3[7U][5U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[5U], q_3[7U][5U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[6U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[6U], q_3[0U][6U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[6U], q_3[0U][6U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[6U], q_3[1U][6U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[6U], q_3[1U][6U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[6U], q_3[2U][6U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[6U], q_3[2U][6U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[6U], q_3[3U][6U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[6U], q_3[3U][6U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[6U], q_3[4U][6U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[6U], q_3[4U][6U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[6U], q_3[5U][6U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[6U], q_3[5U][6U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[6U], q_3[6U][6U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[6U], q_3[6U][6U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[6U], q_3[7U][6U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[6U], q_3[7U][6U], s_1[7U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[7U] = sumA_1[7U] + av_7[7U];
                            }
                            if(_S109)
                            {
                                s2_0[7U][0U] = fma(av_7[7U], q_3[0U][7U], s2_0[7U][0U]);
                            }
                            else
                            {
                                s_1[7U][0U] = fma(av_7[7U], q_3[0U][7U], s_1[7U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][1U] = fma(av_7[7U], q_3[1U][7U], s2_0[7U][1U]);
                            }
                            else
                            {
                                s_1[7U][1U] = fma(av_7[7U], q_3[1U][7U], s_1[7U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][2U] = fma(av_7[7U], q_3[2U][7U], s2_0[7U][2U]);
                            }
                            else
                            {
                                s_1[7U][2U] = fma(av_7[7U], q_3[2U][7U], s_1[7U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][3U] = fma(av_7[7U], q_3[3U][7U], s2_0[7U][3U]);
                            }
                            else
                            {
                                s_1[7U][3U] = fma(av_7[7U], q_3[3U][7U], s_1[7U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][4U] = fma(av_7[7U], q_3[4U][7U], s2_0[7U][4U]);
                            }
                            else
                            {
                                s_1[7U][4U] = fma(av_7[7U], q_3[4U][7U], s_1[7U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][5U] = fma(av_7[7U], q_3[5U][7U], s2_0[7U][5U]);
                            }
                            else
                            {
                                s_1[7U][5U] = fma(av_7[7U], q_3[5U][7U], s_1[7U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][6U] = fma(av_7[7U], q_3[6U][7U], s2_0[7U][6U]);
                            }
                            else
                            {
                                s_1[7U][6U] = fma(av_7[7U], q_3[6U][7U], s_1[7U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[7U][7U] = fma(av_7[7U], q_3[7U][7U], s2_0[7U][7U]);
                            }
                            else
                            {
                                s_1[7U][7U] = fma(av_7[7U], q_3[7U][7U], s_1[7U][7U]);
                            }
                            _S83 = int(4);
                            break;
                        }
                        if(_S83 != int(4))
                        {
                            _S82 = _S83;
                            break;
                        }
                        _S82 = int(3);
                        break;
                    }
                    if(_S82 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(8U >= _S55)
                            {
                                _S81 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_8;
                            load8A_0(_S126 + (rowBase_0 + 8U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_8, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[0U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[0U], q_3[0U][0U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[0U], q_3[0U][0U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[0U], q_3[1U][0U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[0U], q_3[1U][0U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[0U], q_3[2U][0U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[0U], q_3[2U][0U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[0U], q_3[3U][0U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[0U], q_3[3U][0U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[0U], q_3[4U][0U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[0U], q_3[4U][0U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[0U], q_3[5U][0U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[0U], q_3[5U][0U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[0U], q_3[6U][0U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[0U], q_3[6U][0U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[0U], q_3[7U][0U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[0U], q_3[7U][0U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[1U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[1U], q_3[0U][1U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[1U], q_3[0U][1U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[1U], q_3[1U][1U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[1U], q_3[1U][1U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[1U], q_3[2U][1U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[1U], q_3[2U][1U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[1U], q_3[3U][1U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[1U], q_3[3U][1U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[1U], q_3[4U][1U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[1U], q_3[4U][1U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[1U], q_3[5U][1U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[1U], q_3[5U][1U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[1U], q_3[6U][1U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[1U], q_3[6U][1U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[1U], q_3[7U][1U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[1U], q_3[7U][1U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[2U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[2U], q_3[0U][2U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[2U], q_3[0U][2U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[2U], q_3[1U][2U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[2U], q_3[1U][2U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[2U], q_3[2U][2U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[2U], q_3[2U][2U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[2U], q_3[3U][2U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[2U], q_3[3U][2U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[2U], q_3[4U][2U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[2U], q_3[4U][2U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[2U], q_3[5U][2U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[2U], q_3[5U][2U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[2U], q_3[6U][2U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[2U], q_3[6U][2U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[2U], q_3[7U][2U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[2U], q_3[7U][2U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[3U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[3U], q_3[0U][3U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[3U], q_3[0U][3U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[3U], q_3[1U][3U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[3U], q_3[1U][3U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[3U], q_3[2U][3U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[3U], q_3[2U][3U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[3U], q_3[3U][3U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[3U], q_3[3U][3U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[3U], q_3[4U][3U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[3U], q_3[4U][3U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[3U], q_3[5U][3U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[3U], q_3[5U][3U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[3U], q_3[6U][3U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[3U], q_3[6U][3U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[3U], q_3[7U][3U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[3U], q_3[7U][3U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[4U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[4U], q_3[0U][4U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[4U], q_3[0U][4U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[4U], q_3[1U][4U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[4U], q_3[1U][4U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[4U], q_3[2U][4U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[4U], q_3[2U][4U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[4U], q_3[3U][4U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[4U], q_3[3U][4U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[4U], q_3[4U][4U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[4U], q_3[4U][4U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[4U], q_3[5U][4U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[4U], q_3[5U][4U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[4U], q_3[6U][4U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[4U], q_3[6U][4U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[4U], q_3[7U][4U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[4U], q_3[7U][4U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[5U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[5U], q_3[0U][5U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[5U], q_3[0U][5U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[5U], q_3[1U][5U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[5U], q_3[1U][5U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[5U], q_3[2U][5U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[5U], q_3[2U][5U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[5U], q_3[3U][5U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[5U], q_3[3U][5U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[5U], q_3[4U][5U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[5U], q_3[4U][5U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[5U], q_3[5U][5U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[5U], q_3[5U][5U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[5U], q_3[6U][5U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[5U], q_3[6U][5U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[5U], q_3[7U][5U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[5U], q_3[7U][5U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[6U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[6U], q_3[0U][6U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[6U], q_3[0U][6U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[6U], q_3[1U][6U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[6U], q_3[1U][6U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[6U], q_3[2U][6U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[6U], q_3[2U][6U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[6U], q_3[3U][6U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[6U], q_3[3U][6U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[6U], q_3[4U][6U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[6U], q_3[4U][6U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[6U], q_3[5U][6U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[6U], q_3[5U][6U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[6U], q_3[6U][6U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[6U], q_3[6U][6U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[6U], q_3[7U][6U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[6U], q_3[7U][6U], s_1[8U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[8U] = sumA_1[8U] + av_8[7U];
                            }
                            if(_S109)
                            {
                                s2_0[8U][0U] = fma(av_8[7U], q_3[0U][7U], s2_0[8U][0U]);
                            }
                            else
                            {
                                s_1[8U][0U] = fma(av_8[7U], q_3[0U][7U], s_1[8U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][1U] = fma(av_8[7U], q_3[1U][7U], s2_0[8U][1U]);
                            }
                            else
                            {
                                s_1[8U][1U] = fma(av_8[7U], q_3[1U][7U], s_1[8U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][2U] = fma(av_8[7U], q_3[2U][7U], s2_0[8U][2U]);
                            }
                            else
                            {
                                s_1[8U][2U] = fma(av_8[7U], q_3[2U][7U], s_1[8U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][3U] = fma(av_8[7U], q_3[3U][7U], s2_0[8U][3U]);
                            }
                            else
                            {
                                s_1[8U][3U] = fma(av_8[7U], q_3[3U][7U], s_1[8U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][4U] = fma(av_8[7U], q_3[4U][7U], s2_0[8U][4U]);
                            }
                            else
                            {
                                s_1[8U][4U] = fma(av_8[7U], q_3[4U][7U], s_1[8U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][5U] = fma(av_8[7U], q_3[5U][7U], s2_0[8U][5U]);
                            }
                            else
                            {
                                s_1[8U][5U] = fma(av_8[7U], q_3[5U][7U], s_1[8U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][6U] = fma(av_8[7U], q_3[6U][7U], s2_0[8U][6U]);
                            }
                            else
                            {
                                s_1[8U][6U] = fma(av_8[7U], q_3[6U][7U], s_1[8U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[8U][7U] = fma(av_8[7U], q_3[7U][7U], s2_0[8U][7U]);
                            }
                            else
                            {
                                s_1[8U][7U] = fma(av_8[7U], q_3[7U][7U], s_1[8U][7U]);
                            }
                            _S81 = int(4);
                            break;
                        }
                        if(_S81 != int(4))
                        {
                            _S80 = _S81;
                            break;
                        }
                        _S80 = int(3);
                        break;
                    }
                    if(_S80 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(9U >= _S55)
                            {
                                _S79 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_9;
                            load8A_0(_S126 + (rowBase_0 + 9U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_9, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[0U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[0U], q_3[0U][0U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[0U], q_3[0U][0U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[0U], q_3[1U][0U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[0U], q_3[1U][0U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[0U], q_3[2U][0U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[0U], q_3[2U][0U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[0U], q_3[3U][0U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[0U], q_3[3U][0U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[0U], q_3[4U][0U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[0U], q_3[4U][0U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[0U], q_3[5U][0U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[0U], q_3[5U][0U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[0U], q_3[6U][0U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[0U], q_3[6U][0U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[0U], q_3[7U][0U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[0U], q_3[7U][0U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[1U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[1U], q_3[0U][1U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[1U], q_3[0U][1U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[1U], q_3[1U][1U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[1U], q_3[1U][1U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[1U], q_3[2U][1U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[1U], q_3[2U][1U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[1U], q_3[3U][1U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[1U], q_3[3U][1U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[1U], q_3[4U][1U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[1U], q_3[4U][1U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[1U], q_3[5U][1U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[1U], q_3[5U][1U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[1U], q_3[6U][1U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[1U], q_3[6U][1U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[1U], q_3[7U][1U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[1U], q_3[7U][1U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[2U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[2U], q_3[0U][2U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[2U], q_3[0U][2U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[2U], q_3[1U][2U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[2U], q_3[1U][2U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[2U], q_3[2U][2U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[2U], q_3[2U][2U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[2U], q_3[3U][2U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[2U], q_3[3U][2U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[2U], q_3[4U][2U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[2U], q_3[4U][2U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[2U], q_3[5U][2U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[2U], q_3[5U][2U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[2U], q_3[6U][2U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[2U], q_3[6U][2U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[2U], q_3[7U][2U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[2U], q_3[7U][2U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[3U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[3U], q_3[0U][3U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[3U], q_3[0U][3U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[3U], q_3[1U][3U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[3U], q_3[1U][3U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[3U], q_3[2U][3U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[3U], q_3[2U][3U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[3U], q_3[3U][3U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[3U], q_3[3U][3U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[3U], q_3[4U][3U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[3U], q_3[4U][3U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[3U], q_3[5U][3U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[3U], q_3[5U][3U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[3U], q_3[6U][3U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[3U], q_3[6U][3U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[3U], q_3[7U][3U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[3U], q_3[7U][3U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[4U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[4U], q_3[0U][4U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[4U], q_3[0U][4U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[4U], q_3[1U][4U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[4U], q_3[1U][4U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[4U], q_3[2U][4U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[4U], q_3[2U][4U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[4U], q_3[3U][4U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[4U], q_3[3U][4U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[4U], q_3[4U][4U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[4U], q_3[4U][4U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[4U], q_3[5U][4U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[4U], q_3[5U][4U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[4U], q_3[6U][4U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[4U], q_3[6U][4U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[4U], q_3[7U][4U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[4U], q_3[7U][4U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[5U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[5U], q_3[0U][5U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[5U], q_3[0U][5U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[5U], q_3[1U][5U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[5U], q_3[1U][5U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[5U], q_3[2U][5U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[5U], q_3[2U][5U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[5U], q_3[3U][5U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[5U], q_3[3U][5U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[5U], q_3[4U][5U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[5U], q_3[4U][5U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[5U], q_3[5U][5U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[5U], q_3[5U][5U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[5U], q_3[6U][5U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[5U], q_3[6U][5U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[5U], q_3[7U][5U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[5U], q_3[7U][5U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[6U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[6U], q_3[0U][6U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[6U], q_3[0U][6U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[6U], q_3[1U][6U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[6U], q_3[1U][6U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[6U], q_3[2U][6U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[6U], q_3[2U][6U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[6U], q_3[3U][6U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[6U], q_3[3U][6U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[6U], q_3[4U][6U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[6U], q_3[4U][6U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[6U], q_3[5U][6U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[6U], q_3[5U][6U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[6U], q_3[6U][6U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[6U], q_3[6U][6U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[6U], q_3[7U][6U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[6U], q_3[7U][6U], s_1[9U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[9U] = sumA_1[9U] + av_9[7U];
                            }
                            if(_S109)
                            {
                                s2_0[9U][0U] = fma(av_9[7U], q_3[0U][7U], s2_0[9U][0U]);
                            }
                            else
                            {
                                s_1[9U][0U] = fma(av_9[7U], q_3[0U][7U], s_1[9U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][1U] = fma(av_9[7U], q_3[1U][7U], s2_0[9U][1U]);
                            }
                            else
                            {
                                s_1[9U][1U] = fma(av_9[7U], q_3[1U][7U], s_1[9U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][2U] = fma(av_9[7U], q_3[2U][7U], s2_0[9U][2U]);
                            }
                            else
                            {
                                s_1[9U][2U] = fma(av_9[7U], q_3[2U][7U], s_1[9U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][3U] = fma(av_9[7U], q_3[3U][7U], s2_0[9U][3U]);
                            }
                            else
                            {
                                s_1[9U][3U] = fma(av_9[7U], q_3[3U][7U], s_1[9U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][4U] = fma(av_9[7U], q_3[4U][7U], s2_0[9U][4U]);
                            }
                            else
                            {
                                s_1[9U][4U] = fma(av_9[7U], q_3[4U][7U], s_1[9U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][5U] = fma(av_9[7U], q_3[5U][7U], s2_0[9U][5U]);
                            }
                            else
                            {
                                s_1[9U][5U] = fma(av_9[7U], q_3[5U][7U], s_1[9U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][6U] = fma(av_9[7U], q_3[6U][7U], s2_0[9U][6U]);
                            }
                            else
                            {
                                s_1[9U][6U] = fma(av_9[7U], q_3[6U][7U], s_1[9U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[9U][7U] = fma(av_9[7U], q_3[7U][7U], s2_0[9U][7U]);
                            }
                            else
                            {
                                s_1[9U][7U] = fma(av_9[7U], q_3[7U][7U], s_1[9U][7U]);
                            }
                            _S79 = int(4);
                            break;
                        }
                        if(_S79 != int(4))
                        {
                            _S78 = _S79;
                            break;
                        }
                        _S78 = int(3);
                        break;
                    }
                    if(_S78 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(10U >= _S55)
                            {
                                _S77 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_10;
                            load8A_0(_S126 + (rowBase_0 + 10U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_10, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[0U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[0U], q_3[0U][0U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[0U], q_3[0U][0U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[0U], q_3[1U][0U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[0U], q_3[1U][0U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[0U], q_3[2U][0U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[0U], q_3[2U][0U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[0U], q_3[3U][0U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[0U], q_3[3U][0U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[0U], q_3[4U][0U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[0U], q_3[4U][0U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[0U], q_3[5U][0U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[0U], q_3[5U][0U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[0U], q_3[6U][0U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[0U], q_3[6U][0U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[0U], q_3[7U][0U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[0U], q_3[7U][0U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[1U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[1U], q_3[0U][1U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[1U], q_3[0U][1U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[1U], q_3[1U][1U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[1U], q_3[1U][1U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[1U], q_3[2U][1U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[1U], q_3[2U][1U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[1U], q_3[3U][1U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[1U], q_3[3U][1U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[1U], q_3[4U][1U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[1U], q_3[4U][1U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[1U], q_3[5U][1U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[1U], q_3[5U][1U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[1U], q_3[6U][1U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[1U], q_3[6U][1U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[1U], q_3[7U][1U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[1U], q_3[7U][1U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[2U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[2U], q_3[0U][2U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[2U], q_3[0U][2U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[2U], q_3[1U][2U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[2U], q_3[1U][2U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[2U], q_3[2U][2U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[2U], q_3[2U][2U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[2U], q_3[3U][2U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[2U], q_3[3U][2U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[2U], q_3[4U][2U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[2U], q_3[4U][2U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[2U], q_3[5U][2U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[2U], q_3[5U][2U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[2U], q_3[6U][2U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[2U], q_3[6U][2U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[2U], q_3[7U][2U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[2U], q_3[7U][2U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[3U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[3U], q_3[0U][3U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[3U], q_3[0U][3U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[3U], q_3[1U][3U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[3U], q_3[1U][3U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[3U], q_3[2U][3U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[3U], q_3[2U][3U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[3U], q_3[3U][3U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[3U], q_3[3U][3U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[3U], q_3[4U][3U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[3U], q_3[4U][3U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[3U], q_3[5U][3U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[3U], q_3[5U][3U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[3U], q_3[6U][3U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[3U], q_3[6U][3U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[3U], q_3[7U][3U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[3U], q_3[7U][3U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[4U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[4U], q_3[0U][4U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[4U], q_3[0U][4U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[4U], q_3[1U][4U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[4U], q_3[1U][4U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[4U], q_3[2U][4U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[4U], q_3[2U][4U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[4U], q_3[3U][4U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[4U], q_3[3U][4U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[4U], q_3[4U][4U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[4U], q_3[4U][4U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[4U], q_3[5U][4U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[4U], q_3[5U][4U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[4U], q_3[6U][4U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[4U], q_3[6U][4U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[4U], q_3[7U][4U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[4U], q_3[7U][4U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[5U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[5U], q_3[0U][5U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[5U], q_3[0U][5U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[5U], q_3[1U][5U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[5U], q_3[1U][5U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[5U], q_3[2U][5U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[5U], q_3[2U][5U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[5U], q_3[3U][5U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[5U], q_3[3U][5U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[5U], q_3[4U][5U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[5U], q_3[4U][5U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[5U], q_3[5U][5U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[5U], q_3[5U][5U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[5U], q_3[6U][5U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[5U], q_3[6U][5U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[5U], q_3[7U][5U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[5U], q_3[7U][5U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[6U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[6U], q_3[0U][6U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[6U], q_3[0U][6U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[6U], q_3[1U][6U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[6U], q_3[1U][6U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[6U], q_3[2U][6U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[6U], q_3[2U][6U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[6U], q_3[3U][6U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[6U], q_3[3U][6U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[6U], q_3[4U][6U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[6U], q_3[4U][6U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[6U], q_3[5U][6U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[6U], q_3[5U][6U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[6U], q_3[6U][6U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[6U], q_3[6U][6U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[6U], q_3[7U][6U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[6U], q_3[7U][6U], s_1[10U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[10U] = sumA_1[10U] + av_10[7U];
                            }
                            if(_S109)
                            {
                                s2_0[10U][0U] = fma(av_10[7U], q_3[0U][7U], s2_0[10U][0U]);
                            }
                            else
                            {
                                s_1[10U][0U] = fma(av_10[7U], q_3[0U][7U], s_1[10U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][1U] = fma(av_10[7U], q_3[1U][7U], s2_0[10U][1U]);
                            }
                            else
                            {
                                s_1[10U][1U] = fma(av_10[7U], q_3[1U][7U], s_1[10U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][2U] = fma(av_10[7U], q_3[2U][7U], s2_0[10U][2U]);
                            }
                            else
                            {
                                s_1[10U][2U] = fma(av_10[7U], q_3[2U][7U], s_1[10U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][3U] = fma(av_10[7U], q_3[3U][7U], s2_0[10U][3U]);
                            }
                            else
                            {
                                s_1[10U][3U] = fma(av_10[7U], q_3[3U][7U], s_1[10U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][4U] = fma(av_10[7U], q_3[4U][7U], s2_0[10U][4U]);
                            }
                            else
                            {
                                s_1[10U][4U] = fma(av_10[7U], q_3[4U][7U], s_1[10U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][5U] = fma(av_10[7U], q_3[5U][7U], s2_0[10U][5U]);
                            }
                            else
                            {
                                s_1[10U][5U] = fma(av_10[7U], q_3[5U][7U], s_1[10U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][6U] = fma(av_10[7U], q_3[6U][7U], s2_0[10U][6U]);
                            }
                            else
                            {
                                s_1[10U][6U] = fma(av_10[7U], q_3[6U][7U], s_1[10U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[10U][7U] = fma(av_10[7U], q_3[7U][7U], s2_0[10U][7U]);
                            }
                            else
                            {
                                s_1[10U][7U] = fma(av_10[7U], q_3[7U][7U], s_1[10U][7U]);
                            }
                            _S77 = int(4);
                            break;
                        }
                        if(_S77 != int(4))
                        {
                            _S76 = _S77;
                            break;
                        }
                        _S76 = int(3);
                        break;
                    }
                    if(_S76 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(11U >= _S55)
                            {
                                _S75 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_11;
                            load8A_0(_S126 + (rowBase_0 + 11U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_11, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[0U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[0U], q_3[0U][0U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[0U], q_3[0U][0U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[0U], q_3[1U][0U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[0U], q_3[1U][0U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[0U], q_3[2U][0U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[0U], q_3[2U][0U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[0U], q_3[3U][0U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[0U], q_3[3U][0U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[0U], q_3[4U][0U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[0U], q_3[4U][0U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[0U], q_3[5U][0U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[0U], q_3[5U][0U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[0U], q_3[6U][0U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[0U], q_3[6U][0U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[0U], q_3[7U][0U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[0U], q_3[7U][0U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[1U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[1U], q_3[0U][1U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[1U], q_3[0U][1U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[1U], q_3[1U][1U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[1U], q_3[1U][1U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[1U], q_3[2U][1U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[1U], q_3[2U][1U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[1U], q_3[3U][1U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[1U], q_3[3U][1U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[1U], q_3[4U][1U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[1U], q_3[4U][1U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[1U], q_3[5U][1U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[1U], q_3[5U][1U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[1U], q_3[6U][1U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[1U], q_3[6U][1U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[1U], q_3[7U][1U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[1U], q_3[7U][1U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[2U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[2U], q_3[0U][2U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[2U], q_3[0U][2U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[2U], q_3[1U][2U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[2U], q_3[1U][2U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[2U], q_3[2U][2U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[2U], q_3[2U][2U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[2U], q_3[3U][2U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[2U], q_3[3U][2U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[2U], q_3[4U][2U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[2U], q_3[4U][2U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[2U], q_3[5U][2U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[2U], q_3[5U][2U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[2U], q_3[6U][2U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[2U], q_3[6U][2U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[2U], q_3[7U][2U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[2U], q_3[7U][2U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[3U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[3U], q_3[0U][3U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[3U], q_3[0U][3U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[3U], q_3[1U][3U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[3U], q_3[1U][3U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[3U], q_3[2U][3U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[3U], q_3[2U][3U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[3U], q_3[3U][3U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[3U], q_3[3U][3U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[3U], q_3[4U][3U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[3U], q_3[4U][3U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[3U], q_3[5U][3U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[3U], q_3[5U][3U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[3U], q_3[6U][3U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[3U], q_3[6U][3U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[3U], q_3[7U][3U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[3U], q_3[7U][3U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[4U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[4U], q_3[0U][4U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[4U], q_3[0U][4U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[4U], q_3[1U][4U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[4U], q_3[1U][4U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[4U], q_3[2U][4U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[4U], q_3[2U][4U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[4U], q_3[3U][4U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[4U], q_3[3U][4U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[4U], q_3[4U][4U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[4U], q_3[4U][4U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[4U], q_3[5U][4U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[4U], q_3[5U][4U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[4U], q_3[6U][4U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[4U], q_3[6U][4U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[4U], q_3[7U][4U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[4U], q_3[7U][4U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[5U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[5U], q_3[0U][5U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[5U], q_3[0U][5U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[5U], q_3[1U][5U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[5U], q_3[1U][5U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[5U], q_3[2U][5U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[5U], q_3[2U][5U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[5U], q_3[3U][5U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[5U], q_3[3U][5U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[5U], q_3[4U][5U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[5U], q_3[4U][5U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[5U], q_3[5U][5U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[5U], q_3[5U][5U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[5U], q_3[6U][5U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[5U], q_3[6U][5U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[5U], q_3[7U][5U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[5U], q_3[7U][5U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[6U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[6U], q_3[0U][6U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[6U], q_3[0U][6U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[6U], q_3[1U][6U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[6U], q_3[1U][6U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[6U], q_3[2U][6U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[6U], q_3[2U][6U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[6U], q_3[3U][6U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[6U], q_3[3U][6U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[6U], q_3[4U][6U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[6U], q_3[4U][6U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[6U], q_3[5U][6U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[6U], q_3[5U][6U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[6U], q_3[6U][6U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[6U], q_3[6U][6U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[6U], q_3[7U][6U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[6U], q_3[7U][6U], s_1[11U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[11U] = sumA_1[11U] + av_11[7U];
                            }
                            if(_S109)
                            {
                                s2_0[11U][0U] = fma(av_11[7U], q_3[0U][7U], s2_0[11U][0U]);
                            }
                            else
                            {
                                s_1[11U][0U] = fma(av_11[7U], q_3[0U][7U], s_1[11U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][1U] = fma(av_11[7U], q_3[1U][7U], s2_0[11U][1U]);
                            }
                            else
                            {
                                s_1[11U][1U] = fma(av_11[7U], q_3[1U][7U], s_1[11U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][2U] = fma(av_11[7U], q_3[2U][7U], s2_0[11U][2U]);
                            }
                            else
                            {
                                s_1[11U][2U] = fma(av_11[7U], q_3[2U][7U], s_1[11U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][3U] = fma(av_11[7U], q_3[3U][7U], s2_0[11U][3U]);
                            }
                            else
                            {
                                s_1[11U][3U] = fma(av_11[7U], q_3[3U][7U], s_1[11U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][4U] = fma(av_11[7U], q_3[4U][7U], s2_0[11U][4U]);
                            }
                            else
                            {
                                s_1[11U][4U] = fma(av_11[7U], q_3[4U][7U], s_1[11U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][5U] = fma(av_11[7U], q_3[5U][7U], s2_0[11U][5U]);
                            }
                            else
                            {
                                s_1[11U][5U] = fma(av_11[7U], q_3[5U][7U], s_1[11U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][6U] = fma(av_11[7U], q_3[6U][7U], s2_0[11U][6U]);
                            }
                            else
                            {
                                s_1[11U][6U] = fma(av_11[7U], q_3[6U][7U], s_1[11U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[11U][7U] = fma(av_11[7U], q_3[7U][7U], s2_0[11U][7U]);
                            }
                            else
                            {
                                s_1[11U][7U] = fma(av_11[7U], q_3[7U][7U], s_1[11U][7U]);
                            }
                            _S75 = int(4);
                            break;
                        }
                        if(_S75 != int(4))
                        {
                            _S74 = _S75;
                            break;
                        }
                        _S74 = int(3);
                        break;
                    }
                    if(_S74 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(12U >= _S55)
                            {
                                _S73 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_12;
                            load8A_0(_S126 + (rowBase_0 + 12U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_12, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[0U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[0U], q_3[0U][0U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[0U], q_3[0U][0U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[0U], q_3[1U][0U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[0U], q_3[1U][0U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[0U], q_3[2U][0U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[0U], q_3[2U][0U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[0U], q_3[3U][0U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[0U], q_3[3U][0U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[0U], q_3[4U][0U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[0U], q_3[4U][0U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[0U], q_3[5U][0U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[0U], q_3[5U][0U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[0U], q_3[6U][0U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[0U], q_3[6U][0U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[0U], q_3[7U][0U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[0U], q_3[7U][0U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[1U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[1U], q_3[0U][1U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[1U], q_3[0U][1U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[1U], q_3[1U][1U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[1U], q_3[1U][1U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[1U], q_3[2U][1U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[1U], q_3[2U][1U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[1U], q_3[3U][1U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[1U], q_3[3U][1U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[1U], q_3[4U][1U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[1U], q_3[4U][1U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[1U], q_3[5U][1U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[1U], q_3[5U][1U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[1U], q_3[6U][1U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[1U], q_3[6U][1U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[1U], q_3[7U][1U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[1U], q_3[7U][1U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[2U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[2U], q_3[0U][2U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[2U], q_3[0U][2U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[2U], q_3[1U][2U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[2U], q_3[1U][2U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[2U], q_3[2U][2U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[2U], q_3[2U][2U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[2U], q_3[3U][2U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[2U], q_3[3U][2U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[2U], q_3[4U][2U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[2U], q_3[4U][2U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[2U], q_3[5U][2U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[2U], q_3[5U][2U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[2U], q_3[6U][2U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[2U], q_3[6U][2U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[2U], q_3[7U][2U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[2U], q_3[7U][2U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[3U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[3U], q_3[0U][3U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[3U], q_3[0U][3U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[3U], q_3[1U][3U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[3U], q_3[1U][3U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[3U], q_3[2U][3U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[3U], q_3[2U][3U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[3U], q_3[3U][3U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[3U], q_3[3U][3U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[3U], q_3[4U][3U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[3U], q_3[4U][3U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[3U], q_3[5U][3U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[3U], q_3[5U][3U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[3U], q_3[6U][3U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[3U], q_3[6U][3U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[3U], q_3[7U][3U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[3U], q_3[7U][3U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[4U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[4U], q_3[0U][4U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[4U], q_3[0U][4U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[4U], q_3[1U][4U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[4U], q_3[1U][4U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[4U], q_3[2U][4U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[4U], q_3[2U][4U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[4U], q_3[3U][4U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[4U], q_3[3U][4U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[4U], q_3[4U][4U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[4U], q_3[4U][4U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[4U], q_3[5U][4U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[4U], q_3[5U][4U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[4U], q_3[6U][4U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[4U], q_3[6U][4U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[4U], q_3[7U][4U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[4U], q_3[7U][4U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[5U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[5U], q_3[0U][5U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[5U], q_3[0U][5U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[5U], q_3[1U][5U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[5U], q_3[1U][5U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[5U], q_3[2U][5U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[5U], q_3[2U][5U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[5U], q_3[3U][5U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[5U], q_3[3U][5U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[5U], q_3[4U][5U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[5U], q_3[4U][5U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[5U], q_3[5U][5U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[5U], q_3[5U][5U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[5U], q_3[6U][5U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[5U], q_3[6U][5U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[5U], q_3[7U][5U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[5U], q_3[7U][5U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[6U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[6U], q_3[0U][6U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[6U], q_3[0U][6U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[6U], q_3[1U][6U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[6U], q_3[1U][6U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[6U], q_3[2U][6U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[6U], q_3[2U][6U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[6U], q_3[3U][6U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[6U], q_3[3U][6U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[6U], q_3[4U][6U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[6U], q_3[4U][6U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[6U], q_3[5U][6U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[6U], q_3[5U][6U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[6U], q_3[6U][6U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[6U], q_3[6U][6U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[6U], q_3[7U][6U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[6U], q_3[7U][6U], s_1[12U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[12U] = sumA_1[12U] + av_12[7U];
                            }
                            if(_S109)
                            {
                                s2_0[12U][0U] = fma(av_12[7U], q_3[0U][7U], s2_0[12U][0U]);
                            }
                            else
                            {
                                s_1[12U][0U] = fma(av_12[7U], q_3[0U][7U], s_1[12U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][1U] = fma(av_12[7U], q_3[1U][7U], s2_0[12U][1U]);
                            }
                            else
                            {
                                s_1[12U][1U] = fma(av_12[7U], q_3[1U][7U], s_1[12U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][2U] = fma(av_12[7U], q_3[2U][7U], s2_0[12U][2U]);
                            }
                            else
                            {
                                s_1[12U][2U] = fma(av_12[7U], q_3[2U][7U], s_1[12U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][3U] = fma(av_12[7U], q_3[3U][7U], s2_0[12U][3U]);
                            }
                            else
                            {
                                s_1[12U][3U] = fma(av_12[7U], q_3[3U][7U], s_1[12U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][4U] = fma(av_12[7U], q_3[4U][7U], s2_0[12U][4U]);
                            }
                            else
                            {
                                s_1[12U][4U] = fma(av_12[7U], q_3[4U][7U], s_1[12U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][5U] = fma(av_12[7U], q_3[5U][7U], s2_0[12U][5U]);
                            }
                            else
                            {
                                s_1[12U][5U] = fma(av_12[7U], q_3[5U][7U], s_1[12U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][6U] = fma(av_12[7U], q_3[6U][7U], s2_0[12U][6U]);
                            }
                            else
                            {
                                s_1[12U][6U] = fma(av_12[7U], q_3[6U][7U], s_1[12U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[12U][7U] = fma(av_12[7U], q_3[7U][7U], s2_0[12U][7U]);
                            }
                            else
                            {
                                s_1[12U][7U] = fma(av_12[7U], q_3[7U][7U], s_1[12U][7U]);
                            }
                            _S73 = int(4);
                            break;
                        }
                        if(_S73 != int(4))
                        {
                            _S72 = _S73;
                            break;
                        }
                        _S72 = int(3);
                        break;
                    }
                    if(_S72 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(13U >= _S55)
                            {
                                _S71 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_13;
                            load8A_0(_S126 + (rowBase_0 + 13U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_13, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[0U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[0U], q_3[0U][0U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[0U], q_3[0U][0U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[0U], q_3[1U][0U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[0U], q_3[1U][0U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[0U], q_3[2U][0U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[0U], q_3[2U][0U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[0U], q_3[3U][0U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[0U], q_3[3U][0U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[0U], q_3[4U][0U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[0U], q_3[4U][0U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[0U], q_3[5U][0U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[0U], q_3[5U][0U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[0U], q_3[6U][0U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[0U], q_3[6U][0U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[0U], q_3[7U][0U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[0U], q_3[7U][0U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[1U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[1U], q_3[0U][1U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[1U], q_3[0U][1U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[1U], q_3[1U][1U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[1U], q_3[1U][1U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[1U], q_3[2U][1U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[1U], q_3[2U][1U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[1U], q_3[3U][1U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[1U], q_3[3U][1U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[1U], q_3[4U][1U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[1U], q_3[4U][1U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[1U], q_3[5U][1U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[1U], q_3[5U][1U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[1U], q_3[6U][1U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[1U], q_3[6U][1U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[1U], q_3[7U][1U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[1U], q_3[7U][1U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[2U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[2U], q_3[0U][2U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[2U], q_3[0U][2U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[2U], q_3[1U][2U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[2U], q_3[1U][2U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[2U], q_3[2U][2U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[2U], q_3[2U][2U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[2U], q_3[3U][2U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[2U], q_3[3U][2U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[2U], q_3[4U][2U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[2U], q_3[4U][2U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[2U], q_3[5U][2U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[2U], q_3[5U][2U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[2U], q_3[6U][2U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[2U], q_3[6U][2U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[2U], q_3[7U][2U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[2U], q_3[7U][2U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[3U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[3U], q_3[0U][3U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[3U], q_3[0U][3U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[3U], q_3[1U][3U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[3U], q_3[1U][3U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[3U], q_3[2U][3U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[3U], q_3[2U][3U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[3U], q_3[3U][3U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[3U], q_3[3U][3U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[3U], q_3[4U][3U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[3U], q_3[4U][3U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[3U], q_3[5U][3U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[3U], q_3[5U][3U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[3U], q_3[6U][3U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[3U], q_3[6U][3U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[3U], q_3[7U][3U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[3U], q_3[7U][3U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[4U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[4U], q_3[0U][4U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[4U], q_3[0U][4U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[4U], q_3[1U][4U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[4U], q_3[1U][4U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[4U], q_3[2U][4U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[4U], q_3[2U][4U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[4U], q_3[3U][4U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[4U], q_3[3U][4U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[4U], q_3[4U][4U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[4U], q_3[4U][4U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[4U], q_3[5U][4U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[4U], q_3[5U][4U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[4U], q_3[6U][4U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[4U], q_3[6U][4U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[4U], q_3[7U][4U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[4U], q_3[7U][4U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[5U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[5U], q_3[0U][5U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[5U], q_3[0U][5U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[5U], q_3[1U][5U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[5U], q_3[1U][5U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[5U], q_3[2U][5U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[5U], q_3[2U][5U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[5U], q_3[3U][5U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[5U], q_3[3U][5U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[5U], q_3[4U][5U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[5U], q_3[4U][5U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[5U], q_3[5U][5U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[5U], q_3[5U][5U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[5U], q_3[6U][5U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[5U], q_3[6U][5U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[5U], q_3[7U][5U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[5U], q_3[7U][5U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[6U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[6U], q_3[0U][6U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[6U], q_3[0U][6U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[6U], q_3[1U][6U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[6U], q_3[1U][6U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[6U], q_3[2U][6U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[6U], q_3[2U][6U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[6U], q_3[3U][6U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[6U], q_3[3U][6U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[6U], q_3[4U][6U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[6U], q_3[4U][6U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[6U], q_3[5U][6U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[6U], q_3[5U][6U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[6U], q_3[6U][6U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[6U], q_3[6U][6U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[6U], q_3[7U][6U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[6U], q_3[7U][6U], s_1[13U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[13U] = sumA_1[13U] + av_13[7U];
                            }
                            if(_S109)
                            {
                                s2_0[13U][0U] = fma(av_13[7U], q_3[0U][7U], s2_0[13U][0U]);
                            }
                            else
                            {
                                s_1[13U][0U] = fma(av_13[7U], q_3[0U][7U], s_1[13U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][1U] = fma(av_13[7U], q_3[1U][7U], s2_0[13U][1U]);
                            }
                            else
                            {
                                s_1[13U][1U] = fma(av_13[7U], q_3[1U][7U], s_1[13U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][2U] = fma(av_13[7U], q_3[2U][7U], s2_0[13U][2U]);
                            }
                            else
                            {
                                s_1[13U][2U] = fma(av_13[7U], q_3[2U][7U], s_1[13U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][3U] = fma(av_13[7U], q_3[3U][7U], s2_0[13U][3U]);
                            }
                            else
                            {
                                s_1[13U][3U] = fma(av_13[7U], q_3[3U][7U], s_1[13U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][4U] = fma(av_13[7U], q_3[4U][7U], s2_0[13U][4U]);
                            }
                            else
                            {
                                s_1[13U][4U] = fma(av_13[7U], q_3[4U][7U], s_1[13U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][5U] = fma(av_13[7U], q_3[5U][7U], s2_0[13U][5U]);
                            }
                            else
                            {
                                s_1[13U][5U] = fma(av_13[7U], q_3[5U][7U], s_1[13U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][6U] = fma(av_13[7U], q_3[6U][7U], s2_0[13U][6U]);
                            }
                            else
                            {
                                s_1[13U][6U] = fma(av_13[7U], q_3[6U][7U], s_1[13U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[13U][7U] = fma(av_13[7U], q_3[7U][7U], s2_0[13U][7U]);
                            }
                            else
                            {
                                s_1[13U][7U] = fma(av_13[7U], q_3[7U][7U], s_1[13U][7U]);
                            }
                            _S71 = int(4);
                            break;
                        }
                        if(_S71 != int(4))
                        {
                            _S70 = _S71;
                            break;
                        }
                        _S70 = int(3);
                        break;
                    }
                    if(_S70 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(14U >= _S55)
                            {
                                _S69 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_14;
                            load8A_0(_S126 + (rowBase_0 + 14U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_14, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[0U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[0U], q_3[0U][0U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[0U], q_3[0U][0U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[0U], q_3[1U][0U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[0U], q_3[1U][0U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[0U], q_3[2U][0U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[0U], q_3[2U][0U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[0U], q_3[3U][0U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[0U], q_3[3U][0U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[0U], q_3[4U][0U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[0U], q_3[4U][0U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[0U], q_3[5U][0U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[0U], q_3[5U][0U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[0U], q_3[6U][0U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[0U], q_3[6U][0U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[0U], q_3[7U][0U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[0U], q_3[7U][0U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[1U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[1U], q_3[0U][1U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[1U], q_3[0U][1U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[1U], q_3[1U][1U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[1U], q_3[1U][1U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[1U], q_3[2U][1U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[1U], q_3[2U][1U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[1U], q_3[3U][1U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[1U], q_3[3U][1U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[1U], q_3[4U][1U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[1U], q_3[4U][1U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[1U], q_3[5U][1U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[1U], q_3[5U][1U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[1U], q_3[6U][1U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[1U], q_3[6U][1U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[1U], q_3[7U][1U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[1U], q_3[7U][1U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[2U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[2U], q_3[0U][2U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[2U], q_3[0U][2U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[2U], q_3[1U][2U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[2U], q_3[1U][2U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[2U], q_3[2U][2U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[2U], q_3[2U][2U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[2U], q_3[3U][2U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[2U], q_3[3U][2U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[2U], q_3[4U][2U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[2U], q_3[4U][2U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[2U], q_3[5U][2U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[2U], q_3[5U][2U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[2U], q_3[6U][2U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[2U], q_3[6U][2U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[2U], q_3[7U][2U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[2U], q_3[7U][2U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[3U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[3U], q_3[0U][3U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[3U], q_3[0U][3U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[3U], q_3[1U][3U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[3U], q_3[1U][3U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[3U], q_3[2U][3U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[3U], q_3[2U][3U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[3U], q_3[3U][3U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[3U], q_3[3U][3U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[3U], q_3[4U][3U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[3U], q_3[4U][3U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[3U], q_3[5U][3U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[3U], q_3[5U][3U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[3U], q_3[6U][3U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[3U], q_3[6U][3U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[3U], q_3[7U][3U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[3U], q_3[7U][3U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[4U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[4U], q_3[0U][4U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[4U], q_3[0U][4U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[4U], q_3[1U][4U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[4U], q_3[1U][4U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[4U], q_3[2U][4U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[4U], q_3[2U][4U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[4U], q_3[3U][4U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[4U], q_3[3U][4U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[4U], q_3[4U][4U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[4U], q_3[4U][4U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[4U], q_3[5U][4U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[4U], q_3[5U][4U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[4U], q_3[6U][4U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[4U], q_3[6U][4U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[4U], q_3[7U][4U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[4U], q_3[7U][4U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[5U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[5U], q_3[0U][5U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[5U], q_3[0U][5U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[5U], q_3[1U][5U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[5U], q_3[1U][5U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[5U], q_3[2U][5U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[5U], q_3[2U][5U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[5U], q_3[3U][5U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[5U], q_3[3U][5U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[5U], q_3[4U][5U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[5U], q_3[4U][5U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[5U], q_3[5U][5U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[5U], q_3[5U][5U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[5U], q_3[6U][5U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[5U], q_3[6U][5U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[5U], q_3[7U][5U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[5U], q_3[7U][5U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[6U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[6U], q_3[0U][6U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[6U], q_3[0U][6U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[6U], q_3[1U][6U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[6U], q_3[1U][6U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[6U], q_3[2U][6U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[6U], q_3[2U][6U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[6U], q_3[3U][6U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[6U], q_3[3U][6U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[6U], q_3[4U][6U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[6U], q_3[4U][6U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[6U], q_3[5U][6U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[6U], q_3[5U][6U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[6U], q_3[6U][6U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[6U], q_3[6U][6U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[6U], q_3[7U][6U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[6U], q_3[7U][6U], s_1[14U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[14U] = sumA_1[14U] + av_14[7U];
                            }
                            if(_S109)
                            {
                                s2_0[14U][0U] = fma(av_14[7U], q_3[0U][7U], s2_0[14U][0U]);
                            }
                            else
                            {
                                s_1[14U][0U] = fma(av_14[7U], q_3[0U][7U], s_1[14U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][1U] = fma(av_14[7U], q_3[1U][7U], s2_0[14U][1U]);
                            }
                            else
                            {
                                s_1[14U][1U] = fma(av_14[7U], q_3[1U][7U], s_1[14U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][2U] = fma(av_14[7U], q_3[2U][7U], s2_0[14U][2U]);
                            }
                            else
                            {
                                s_1[14U][2U] = fma(av_14[7U], q_3[2U][7U], s_1[14U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][3U] = fma(av_14[7U], q_3[3U][7U], s2_0[14U][3U]);
                            }
                            else
                            {
                                s_1[14U][3U] = fma(av_14[7U], q_3[3U][7U], s_1[14U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][4U] = fma(av_14[7U], q_3[4U][7U], s2_0[14U][4U]);
                            }
                            else
                            {
                                s_1[14U][4U] = fma(av_14[7U], q_3[4U][7U], s_1[14U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][5U] = fma(av_14[7U], q_3[5U][7U], s2_0[14U][5U]);
                            }
                            else
                            {
                                s_1[14U][5U] = fma(av_14[7U], q_3[5U][7U], s_1[14U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][6U] = fma(av_14[7U], q_3[6U][7U], s2_0[14U][6U]);
                            }
                            else
                            {
                                s_1[14U][6U] = fma(av_14[7U], q_3[6U][7U], s_1[14U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[14U][7U] = fma(av_14[7U], q_3[7U][7U], s2_0[14U][7U]);
                            }
                            else
                            {
                                s_1[14U][7U] = fma(av_14[7U], q_3[7U][7U], s_1[14U][7U]);
                            }
                            _S69 = int(4);
                            break;
                        }
                        if(_S69 != int(4))
                        {
                            _S68 = _S69;
                            break;
                        }
                        _S68 = int(3);
                        break;
                    }
                    if(_S68 != int(3))
                    {
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            if(15U >= _S55)
                            {
                                _S67 = int(2);
                                break;
                            }
                            thread array<float, int(8)> av_15;
                            load8A_0(_S126 + (rowBase_0 + 15U) * (&kernelContext_14)->p_0->lda_1 + _S108, &av_15, &kernelContext_14);
                            if(QFORMAT_0 == 2U)
                            {
                                _S125 = true;
                            }
                            else
                            {
                                _S125 = QFORMAT_0 == 3U;
                            }
                            if(_S125)
                            {
                                _S124 = true;
                            }
                            else
                            {
                                _S124 = QFORMAT_0 == 4U;
                            }
                            if(_S124)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[0U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[0U], q_3[0U][0U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[0U], q_3[0U][0U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[0U], q_3[1U][0U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[0U], q_3[1U][0U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[0U], q_3[2U][0U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[0U], q_3[2U][0U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[0U], q_3[3U][0U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[0U], q_3[3U][0U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[0U], q_3[4U][0U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[0U], q_3[4U][0U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[0U], q_3[5U][0U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[0U], q_3[5U][0U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[0U], q_3[6U][0U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[0U], q_3[6U][0U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[0U], q_3[7U][0U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[0U], q_3[7U][0U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S123 = true;
                            }
                            else
                            {
                                _S123 = QFORMAT_0 == 3U;
                            }
                            if(_S123)
                            {
                                _S122 = true;
                            }
                            else
                            {
                                _S122 = QFORMAT_0 == 4U;
                            }
                            if(_S122)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[1U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[1U], q_3[0U][1U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[1U], q_3[0U][1U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[1U], q_3[1U][1U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[1U], q_3[1U][1U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[1U], q_3[2U][1U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[1U], q_3[2U][1U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[1U], q_3[3U][1U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[1U], q_3[3U][1U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[1U], q_3[4U][1U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[1U], q_3[4U][1U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[1U], q_3[5U][1U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[1U], q_3[5U][1U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[1U], q_3[6U][1U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[1U], q_3[6U][1U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[1U], q_3[7U][1U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[1U], q_3[7U][1U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S121 = true;
                            }
                            else
                            {
                                _S121 = QFORMAT_0 == 3U;
                            }
                            if(_S121)
                            {
                                _S120 = true;
                            }
                            else
                            {
                                _S120 = QFORMAT_0 == 4U;
                            }
                            if(_S120)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[2U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[2U], q_3[0U][2U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[2U], q_3[0U][2U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[2U], q_3[1U][2U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[2U], q_3[1U][2U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[2U], q_3[2U][2U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[2U], q_3[2U][2U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[2U], q_3[3U][2U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[2U], q_3[3U][2U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[2U], q_3[4U][2U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[2U], q_3[4U][2U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[2U], q_3[5U][2U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[2U], q_3[5U][2U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[2U], q_3[6U][2U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[2U], q_3[6U][2U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[2U], q_3[7U][2U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[2U], q_3[7U][2U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S119 = true;
                            }
                            else
                            {
                                _S119 = QFORMAT_0 == 3U;
                            }
                            if(_S119)
                            {
                                _S118 = true;
                            }
                            else
                            {
                                _S118 = QFORMAT_0 == 4U;
                            }
                            if(_S118)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[3U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[3U], q_3[0U][3U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[3U], q_3[0U][3U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[3U], q_3[1U][3U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[3U], q_3[1U][3U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[3U], q_3[2U][3U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[3U], q_3[2U][3U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[3U], q_3[3U][3U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[3U], q_3[3U][3U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[3U], q_3[4U][3U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[3U], q_3[4U][3U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[3U], q_3[5U][3U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[3U], q_3[5U][3U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[3U], q_3[6U][3U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[3U], q_3[6U][3U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[3U], q_3[7U][3U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[3U], q_3[7U][3U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S117 = true;
                            }
                            else
                            {
                                _S117 = QFORMAT_0 == 3U;
                            }
                            if(_S117)
                            {
                                _S116 = true;
                            }
                            else
                            {
                                _S116 = QFORMAT_0 == 4U;
                            }
                            if(_S116)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[4U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[4U], q_3[0U][4U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[4U], q_3[0U][4U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[4U], q_3[1U][4U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[4U], q_3[1U][4U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[4U], q_3[2U][4U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[4U], q_3[2U][4U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[4U], q_3[3U][4U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[4U], q_3[3U][4U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[4U], q_3[4U][4U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[4U], q_3[4U][4U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[4U], q_3[5U][4U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[4U], q_3[5U][4U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[4U], q_3[6U][4U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[4U], q_3[6U][4U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[4U], q_3[7U][4U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[4U], q_3[7U][4U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S115 = true;
                            }
                            else
                            {
                                _S115 = QFORMAT_0 == 3U;
                            }
                            if(_S115)
                            {
                                _S114 = true;
                            }
                            else
                            {
                                _S114 = QFORMAT_0 == 4U;
                            }
                            if(_S114)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[5U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[5U], q_3[0U][5U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[5U], q_3[0U][5U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[5U], q_3[1U][5U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[5U], q_3[1U][5U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[5U], q_3[2U][5U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[5U], q_3[2U][5U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[5U], q_3[3U][5U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[5U], q_3[3U][5U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[5U], q_3[4U][5U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[5U], q_3[4U][5U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[5U], q_3[5U][5U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[5U], q_3[5U][5U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[5U], q_3[6U][5U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[5U], q_3[6U][5U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[5U], q_3[7U][5U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[5U], q_3[7U][5U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S113 = true;
                            }
                            else
                            {
                                _S113 = QFORMAT_0 == 3U;
                            }
                            if(_S113)
                            {
                                _S112 = true;
                            }
                            else
                            {
                                _S112 = QFORMAT_0 == 4U;
                            }
                            if(_S112)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[6U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[6U], q_3[0U][6U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[6U], q_3[0U][6U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[6U], q_3[1U][6U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[6U], q_3[1U][6U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[6U], q_3[2U][6U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[6U], q_3[2U][6U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[6U], q_3[3U][6U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[6U], q_3[3U][6U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[6U], q_3[4U][6U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[6U], q_3[4U][6U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[6U], q_3[5U][6U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[6U], q_3[5U][6U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[6U], q_3[6U][6U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[6U], q_3[6U][6U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[6U], q_3[7U][6U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[6U], q_3[7U][6U], s_1[15U][7U]);
                            }
                            if(QFORMAT_0 == 2U)
                            {
                                _S111 = true;
                            }
                            else
                            {
                                _S111 = QFORMAT_0 == 3U;
                            }
                            if(_S111)
                            {
                                _S110 = true;
                            }
                            else
                            {
                                _S110 = QFORMAT_0 == 4U;
                            }
                            if(_S110)
                            {
                                sumA_1[15U] = sumA_1[15U] + av_15[7U];
                            }
                            if(_S109)
                            {
                                s2_0[15U][0U] = fma(av_15[7U], q_3[0U][7U], s2_0[15U][0U]);
                            }
                            else
                            {
                                s_1[15U][0U] = fma(av_15[7U], q_3[0U][7U], s_1[15U][0U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][1U] = fma(av_15[7U], q_3[1U][7U], s2_0[15U][1U]);
                            }
                            else
                            {
                                s_1[15U][1U] = fma(av_15[7U], q_3[1U][7U], s_1[15U][1U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][2U] = fma(av_15[7U], q_3[2U][7U], s2_0[15U][2U]);
                            }
                            else
                            {
                                s_1[15U][2U] = fma(av_15[7U], q_3[2U][7U], s_1[15U][2U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][3U] = fma(av_15[7U], q_3[3U][7U], s2_0[15U][3U]);
                            }
                            else
                            {
                                s_1[15U][3U] = fma(av_15[7U], q_3[3U][7U], s_1[15U][3U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][4U] = fma(av_15[7U], q_3[4U][7U], s2_0[15U][4U]);
                            }
                            else
                            {
                                s_1[15U][4U] = fma(av_15[7U], q_3[4U][7U], s_1[15U][4U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][5U] = fma(av_15[7U], q_3[5U][7U], s2_0[15U][5U]);
                            }
                            else
                            {
                                s_1[15U][5U] = fma(av_15[7U], q_3[5U][7U], s_1[15U][5U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][6U] = fma(av_15[7U], q_3[6U][7U], s2_0[15U][6U]);
                            }
                            else
                            {
                                s_1[15U][6U] = fma(av_15[7U], q_3[6U][7U], s_1[15U][6U]);
                            }
                            if(_S109)
                            {
                                s2_0[15U][7U] = fma(av_15[7U], q_3[7U][7U], s2_0[15U][7U]);
                            }
                            else
                            {
                                s_1[15U][7U] = fma(av_15[7U], q_3[7U][7U], s_1[15U][7U]);
                            }
                            _S67 = int(4);
                            break;
                        }
                        if(_S67 != int(4))
                        {
                            _S66 = _S67;
                            break;
                        }
                        _S66 = int(3);
                        break;
                    }
                    if(_S66 != int(3))
                    {
                        break;
                    }
                    break;
                }
                w_11 = w_11 + 8U;
            }
            for(;;)
            {
                float t1_1;
                float t0_1;
                float t1_2;
                float t0_2;
                float t1_3;
                float t0_3;
                float t1_4;
                float t0_4;
                float t1_5;
                float t0_5;
                float t1_6;
                float t0_6;
                float t1_7;
                float t0_7;
                float t1_8;
                float t0_8;
                for(;;)
                {
                    for(;;)
                    {
                        if(0U >= _S55)
                        {
                            _S97 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[0U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[0U][0U], sumA_1[0U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[0U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S127 = int((_S56 + 16U) & 31U);
                            float o0_0 = (simd_shuffle((t0_8), ushort((_S127))));
                            float o1_0 = (simd_shuffle((t1_8), ushort((_S127))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][0U] = addUnitTerms_0(acc_2[0U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][0U] = addUnitTerms_0(acc_2[0U][0U], o0_0, o1_0);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][0U] = addUnitTerms_0(acc_2[0U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[0U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[0U][1U], sumA_1[0U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[0U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S128 = int((_S56 + 16U) & 31U);
                            float o0_1 = (simd_shuffle((t0_7), ushort((_S128))));
                            float o1_1 = (simd_shuffle((t1_7), ushort((_S128))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][1U] = addUnitTerms_0(acc_2[0U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][1U] = addUnitTerms_0(acc_2[0U][1U], o0_1, o1_1);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][1U] = addUnitTerms_0(acc_2[0U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[0U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[0U][2U], sumA_1[0U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[0U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S129 = int((_S56 + 16U) & 31U);
                            float o0_2 = (simd_shuffle((t0_6), ushort((_S129))));
                            float o1_2 = (simd_shuffle((t1_6), ushort((_S129))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][2U] = addUnitTerms_0(acc_2[0U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][2U] = addUnitTerms_0(acc_2[0U][2U], o0_2, o1_2);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][2U] = addUnitTerms_0(acc_2[0U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[0U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[0U][3U], sumA_1[0U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[0U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S130 = int((_S56 + 16U) & 31U);
                            float o0_3 = (simd_shuffle((t0_5), ushort((_S130))));
                            float o1_3 = (simd_shuffle((t1_5), ushort((_S130))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][3U] = addUnitTerms_0(acc_2[0U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][3U] = addUnitTerms_0(acc_2[0U][3U], o0_3, o1_3);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][3U] = addUnitTerms_0(acc_2[0U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[0U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[0U][4U], sumA_1[0U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[0U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S131 = int((_S56 + 16U) & 31U);
                            float o0_4 = (simd_shuffle((t0_4), ushort((_S131))));
                            float o1_4 = (simd_shuffle((t1_4), ushort((_S131))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][4U] = addUnitTerms_0(acc_2[0U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][4U] = addUnitTerms_0(acc_2[0U][4U], o0_4, o1_4);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][4U] = addUnitTerms_0(acc_2[0U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[0U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[0U][5U], sumA_1[0U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[0U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S132 = int((_S56 + 16U) & 31U);
                            float o0_5 = (simd_shuffle((t0_3), ushort((_S132))));
                            float o1_5 = (simd_shuffle((t1_3), ushort((_S132))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][5U] = addUnitTerms_0(acc_2[0U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][5U] = addUnitTerms_0(acc_2[0U][5U], o0_5, o1_5);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][5U] = addUnitTerms_0(acc_2[0U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[0U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[0U][6U], sumA_1[0U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[0U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S133 = int((_S56 + 16U) & 31U);
                            float o0_6 = (simd_shuffle((t0_2), ushort((_S133))));
                            float o1_6 = (simd_shuffle((t1_2), ushort((_S133))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][6U] = addUnitTerms_0(acc_2[0U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][6U] = addUnitTerms_0(acc_2[0U][6U], o0_6, o1_6);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][6U] = addUnitTerms_0(acc_2[0U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[0U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[0U][7U], sumA_1[0U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[0U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S134 = int((_S56 + 16U) & 31U);
                            float o0_7 = (simd_shuffle((t0_1), ushort((_S134))));
                            float o1_7 = (simd_shuffle((t1_1), ushort((_S134))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[0U][7U] = addUnitTerms_0(acc_2[0U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[0U][7U] = addUnitTerms_0(acc_2[0U][7U], o0_7, o1_7);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[0U][7U] = addUnitTerms_0(acc_2[0U][7U], t0_1, t1_1);
                            }
                        }
                        _S97 = int(3);
                        break;
                    }
                    if(_S97 != int(3))
                    {
                        _S96 = _S97;
                        break;
                    }
                    _S96 = int(2);
                    break;
                }
                if(_S96 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(1U >= _S55)
                        {
                            _S95 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[1U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[1U][0U], sumA_1[1U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[1U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S135 = int((_S56 + 16U) & 31U);
                            float o0_8 = (simd_shuffle((t0_8), ushort((_S135))));
                            float o1_8 = (simd_shuffle((t1_8), ushort((_S135))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][0U] = addUnitTerms_0(acc_2[1U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][0U] = addUnitTerms_0(acc_2[1U][0U], o0_8, o1_8);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][0U] = addUnitTerms_0(acc_2[1U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[1U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[1U][1U], sumA_1[1U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[1U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S136 = int((_S56 + 16U) & 31U);
                            float o0_9 = (simd_shuffle((t0_7), ushort((_S136))));
                            float o1_9 = (simd_shuffle((t1_7), ushort((_S136))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][1U] = addUnitTerms_0(acc_2[1U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][1U] = addUnitTerms_0(acc_2[1U][1U], o0_9, o1_9);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][1U] = addUnitTerms_0(acc_2[1U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[1U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[1U][2U], sumA_1[1U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[1U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S137 = int((_S56 + 16U) & 31U);
                            float o0_10 = (simd_shuffle((t0_6), ushort((_S137))));
                            float o1_10 = (simd_shuffle((t1_6), ushort((_S137))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][2U] = addUnitTerms_0(acc_2[1U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][2U] = addUnitTerms_0(acc_2[1U][2U], o0_10, o1_10);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][2U] = addUnitTerms_0(acc_2[1U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[1U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[1U][3U], sumA_1[1U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[1U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S138 = int((_S56 + 16U) & 31U);
                            float o0_11 = (simd_shuffle((t0_5), ushort((_S138))));
                            float o1_11 = (simd_shuffle((t1_5), ushort((_S138))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][3U] = addUnitTerms_0(acc_2[1U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][3U] = addUnitTerms_0(acc_2[1U][3U], o0_11, o1_11);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][3U] = addUnitTerms_0(acc_2[1U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[1U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[1U][4U], sumA_1[1U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[1U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S139 = int((_S56 + 16U) & 31U);
                            float o0_12 = (simd_shuffle((t0_4), ushort((_S139))));
                            float o1_12 = (simd_shuffle((t1_4), ushort((_S139))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][4U] = addUnitTerms_0(acc_2[1U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][4U] = addUnitTerms_0(acc_2[1U][4U], o0_12, o1_12);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][4U] = addUnitTerms_0(acc_2[1U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[1U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[1U][5U], sumA_1[1U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[1U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S140 = int((_S56 + 16U) & 31U);
                            float o0_13 = (simd_shuffle((t0_3), ushort((_S140))));
                            float o1_13 = (simd_shuffle((t1_3), ushort((_S140))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][5U] = addUnitTerms_0(acc_2[1U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][5U] = addUnitTerms_0(acc_2[1U][5U], o0_13, o1_13);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][5U] = addUnitTerms_0(acc_2[1U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[1U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[1U][6U], sumA_1[1U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[1U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S141 = int((_S56 + 16U) & 31U);
                            float o0_14 = (simd_shuffle((t0_2), ushort((_S141))));
                            float o1_14 = (simd_shuffle((t1_2), ushort((_S141))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][6U] = addUnitTerms_0(acc_2[1U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][6U] = addUnitTerms_0(acc_2[1U][6U], o0_14, o1_14);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][6U] = addUnitTerms_0(acc_2[1U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[1U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[1U][7U], sumA_1[1U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[1U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S142 = int((_S56 + 16U) & 31U);
                            float o0_15 = (simd_shuffle((t0_1), ushort((_S142))));
                            float o1_15 = (simd_shuffle((t1_1), ushort((_S142))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[1U][7U] = addUnitTerms_0(acc_2[1U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[1U][7U] = addUnitTerms_0(acc_2[1U][7U], o0_15, o1_15);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[1U][7U] = addUnitTerms_0(acc_2[1U][7U], t0_1, t1_1);
                            }
                        }
                        _S95 = int(3);
                        break;
                    }
                    if(_S95 != int(3))
                    {
                        _S94 = _S95;
                        break;
                    }
                    _S94 = int(2);
                    break;
                }
                if(_S94 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(2U >= _S55)
                        {
                            _S93 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[2U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[2U][0U], sumA_1[2U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[2U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S143 = int((_S56 + 16U) & 31U);
                            float o0_16 = (simd_shuffle((t0_8), ushort((_S143))));
                            float o1_16 = (simd_shuffle((t1_8), ushort((_S143))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][0U] = addUnitTerms_0(acc_2[2U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][0U] = addUnitTerms_0(acc_2[2U][0U], o0_16, o1_16);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][0U] = addUnitTerms_0(acc_2[2U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[2U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[2U][1U], sumA_1[2U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[2U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S144 = int((_S56 + 16U) & 31U);
                            float o0_17 = (simd_shuffle((t0_7), ushort((_S144))));
                            float o1_17 = (simd_shuffle((t1_7), ushort((_S144))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][1U] = addUnitTerms_0(acc_2[2U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][1U] = addUnitTerms_0(acc_2[2U][1U], o0_17, o1_17);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][1U] = addUnitTerms_0(acc_2[2U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[2U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[2U][2U], sumA_1[2U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[2U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S145 = int((_S56 + 16U) & 31U);
                            float o0_18 = (simd_shuffle((t0_6), ushort((_S145))));
                            float o1_18 = (simd_shuffle((t1_6), ushort((_S145))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][2U] = addUnitTerms_0(acc_2[2U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][2U] = addUnitTerms_0(acc_2[2U][2U], o0_18, o1_18);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][2U] = addUnitTerms_0(acc_2[2U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[2U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[2U][3U], sumA_1[2U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[2U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S146 = int((_S56 + 16U) & 31U);
                            float o0_19 = (simd_shuffle((t0_5), ushort((_S146))));
                            float o1_19 = (simd_shuffle((t1_5), ushort((_S146))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][3U] = addUnitTerms_0(acc_2[2U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][3U] = addUnitTerms_0(acc_2[2U][3U], o0_19, o1_19);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][3U] = addUnitTerms_0(acc_2[2U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[2U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[2U][4U], sumA_1[2U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[2U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S147 = int((_S56 + 16U) & 31U);
                            float o0_20 = (simd_shuffle((t0_4), ushort((_S147))));
                            float o1_20 = (simd_shuffle((t1_4), ushort((_S147))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][4U] = addUnitTerms_0(acc_2[2U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][4U] = addUnitTerms_0(acc_2[2U][4U], o0_20, o1_20);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][4U] = addUnitTerms_0(acc_2[2U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[2U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[2U][5U], sumA_1[2U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[2U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S148 = int((_S56 + 16U) & 31U);
                            float o0_21 = (simd_shuffle((t0_3), ushort((_S148))));
                            float o1_21 = (simd_shuffle((t1_3), ushort((_S148))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][5U] = addUnitTerms_0(acc_2[2U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][5U] = addUnitTerms_0(acc_2[2U][5U], o0_21, o1_21);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][5U] = addUnitTerms_0(acc_2[2U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[2U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[2U][6U], sumA_1[2U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[2U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S149 = int((_S56 + 16U) & 31U);
                            float o0_22 = (simd_shuffle((t0_2), ushort((_S149))));
                            float o1_22 = (simd_shuffle((t1_2), ushort((_S149))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][6U] = addUnitTerms_0(acc_2[2U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][6U] = addUnitTerms_0(acc_2[2U][6U], o0_22, o1_22);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][6U] = addUnitTerms_0(acc_2[2U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[2U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[2U][7U], sumA_1[2U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[2U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S150 = int((_S56 + 16U) & 31U);
                            float o0_23 = (simd_shuffle((t0_1), ushort((_S150))));
                            float o1_23 = (simd_shuffle((t1_1), ushort((_S150))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[2U][7U] = addUnitTerms_0(acc_2[2U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[2U][7U] = addUnitTerms_0(acc_2[2U][7U], o0_23, o1_23);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[2U][7U] = addUnitTerms_0(acc_2[2U][7U], t0_1, t1_1);
                            }
                        }
                        _S93 = int(3);
                        break;
                    }
                    if(_S93 != int(3))
                    {
                        _S92 = _S93;
                        break;
                    }
                    _S92 = int(2);
                    break;
                }
                if(_S92 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(3U >= _S55)
                        {
                            _S91 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[3U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[3U][0U], sumA_1[3U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[3U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S151 = int((_S56 + 16U) & 31U);
                            float o0_24 = (simd_shuffle((t0_8), ushort((_S151))));
                            float o1_24 = (simd_shuffle((t1_8), ushort((_S151))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][0U] = addUnitTerms_0(acc_2[3U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][0U] = addUnitTerms_0(acc_2[3U][0U], o0_24, o1_24);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][0U] = addUnitTerms_0(acc_2[3U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[3U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[3U][1U], sumA_1[3U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[3U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S152 = int((_S56 + 16U) & 31U);
                            float o0_25 = (simd_shuffle((t0_7), ushort((_S152))));
                            float o1_25 = (simd_shuffle((t1_7), ushort((_S152))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][1U] = addUnitTerms_0(acc_2[3U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][1U] = addUnitTerms_0(acc_2[3U][1U], o0_25, o1_25);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][1U] = addUnitTerms_0(acc_2[3U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[3U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[3U][2U], sumA_1[3U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[3U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S153 = int((_S56 + 16U) & 31U);
                            float o0_26 = (simd_shuffle((t0_6), ushort((_S153))));
                            float o1_26 = (simd_shuffle((t1_6), ushort((_S153))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][2U] = addUnitTerms_0(acc_2[3U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][2U] = addUnitTerms_0(acc_2[3U][2U], o0_26, o1_26);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][2U] = addUnitTerms_0(acc_2[3U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[3U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[3U][3U], sumA_1[3U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[3U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S154 = int((_S56 + 16U) & 31U);
                            float o0_27 = (simd_shuffle((t0_5), ushort((_S154))));
                            float o1_27 = (simd_shuffle((t1_5), ushort((_S154))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][3U] = addUnitTerms_0(acc_2[3U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][3U] = addUnitTerms_0(acc_2[3U][3U], o0_27, o1_27);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][3U] = addUnitTerms_0(acc_2[3U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[3U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[3U][4U], sumA_1[3U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[3U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S155 = int((_S56 + 16U) & 31U);
                            float o0_28 = (simd_shuffle((t0_4), ushort((_S155))));
                            float o1_28 = (simd_shuffle((t1_4), ushort((_S155))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][4U] = addUnitTerms_0(acc_2[3U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][4U] = addUnitTerms_0(acc_2[3U][4U], o0_28, o1_28);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][4U] = addUnitTerms_0(acc_2[3U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[3U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[3U][5U], sumA_1[3U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[3U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S156 = int((_S56 + 16U) & 31U);
                            float o0_29 = (simd_shuffle((t0_3), ushort((_S156))));
                            float o1_29 = (simd_shuffle((t1_3), ushort((_S156))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][5U] = addUnitTerms_0(acc_2[3U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][5U] = addUnitTerms_0(acc_2[3U][5U], o0_29, o1_29);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][5U] = addUnitTerms_0(acc_2[3U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[3U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[3U][6U], sumA_1[3U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[3U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S157 = int((_S56 + 16U) & 31U);
                            float o0_30 = (simd_shuffle((t0_2), ushort((_S157))));
                            float o1_30 = (simd_shuffle((t1_2), ushort((_S157))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][6U] = addUnitTerms_0(acc_2[3U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][6U] = addUnitTerms_0(acc_2[3U][6U], o0_30, o1_30);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][6U] = addUnitTerms_0(acc_2[3U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[3U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[3U][7U], sumA_1[3U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[3U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S158 = int((_S56 + 16U) & 31U);
                            float o0_31 = (simd_shuffle((t0_1), ushort((_S158))));
                            float o1_31 = (simd_shuffle((t1_1), ushort((_S158))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[3U][7U] = addUnitTerms_0(acc_2[3U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[3U][7U] = addUnitTerms_0(acc_2[3U][7U], o0_31, o1_31);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[3U][7U] = addUnitTerms_0(acc_2[3U][7U], t0_1, t1_1);
                            }
                        }
                        _S91 = int(3);
                        break;
                    }
                    if(_S91 != int(3))
                    {
                        _S90 = _S91;
                        break;
                    }
                    _S90 = int(2);
                    break;
                }
                if(_S90 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(4U >= _S55)
                        {
                            _S89 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[4U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[4U][0U], sumA_1[4U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[4U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S159 = int((_S56 + 16U) & 31U);
                            float o0_32 = (simd_shuffle((t0_8), ushort((_S159))));
                            float o1_32 = (simd_shuffle((t1_8), ushort((_S159))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][0U] = addUnitTerms_0(acc_2[4U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][0U] = addUnitTerms_0(acc_2[4U][0U], o0_32, o1_32);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][0U] = addUnitTerms_0(acc_2[4U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[4U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[4U][1U], sumA_1[4U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[4U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S160 = int((_S56 + 16U) & 31U);
                            float o0_33 = (simd_shuffle((t0_7), ushort((_S160))));
                            float o1_33 = (simd_shuffle((t1_7), ushort((_S160))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][1U] = addUnitTerms_0(acc_2[4U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][1U] = addUnitTerms_0(acc_2[4U][1U], o0_33, o1_33);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][1U] = addUnitTerms_0(acc_2[4U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[4U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[4U][2U], sumA_1[4U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[4U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S161 = int((_S56 + 16U) & 31U);
                            float o0_34 = (simd_shuffle((t0_6), ushort((_S161))));
                            float o1_34 = (simd_shuffle((t1_6), ushort((_S161))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][2U] = addUnitTerms_0(acc_2[4U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][2U] = addUnitTerms_0(acc_2[4U][2U], o0_34, o1_34);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][2U] = addUnitTerms_0(acc_2[4U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[4U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[4U][3U], sumA_1[4U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[4U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S162 = int((_S56 + 16U) & 31U);
                            float o0_35 = (simd_shuffle((t0_5), ushort((_S162))));
                            float o1_35 = (simd_shuffle((t1_5), ushort((_S162))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][3U] = addUnitTerms_0(acc_2[4U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][3U] = addUnitTerms_0(acc_2[4U][3U], o0_35, o1_35);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][3U] = addUnitTerms_0(acc_2[4U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[4U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[4U][4U], sumA_1[4U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[4U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S163 = int((_S56 + 16U) & 31U);
                            float o0_36 = (simd_shuffle((t0_4), ushort((_S163))));
                            float o1_36 = (simd_shuffle((t1_4), ushort((_S163))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][4U] = addUnitTerms_0(acc_2[4U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][4U] = addUnitTerms_0(acc_2[4U][4U], o0_36, o1_36);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][4U] = addUnitTerms_0(acc_2[4U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[4U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[4U][5U], sumA_1[4U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[4U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S164 = int((_S56 + 16U) & 31U);
                            float o0_37 = (simd_shuffle((t0_3), ushort((_S164))));
                            float o1_37 = (simd_shuffle((t1_3), ushort((_S164))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][5U] = addUnitTerms_0(acc_2[4U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][5U] = addUnitTerms_0(acc_2[4U][5U], o0_37, o1_37);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][5U] = addUnitTerms_0(acc_2[4U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[4U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[4U][6U], sumA_1[4U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[4U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S165 = int((_S56 + 16U) & 31U);
                            float o0_38 = (simd_shuffle((t0_2), ushort((_S165))));
                            float o1_38 = (simd_shuffle((t1_2), ushort((_S165))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][6U] = addUnitTerms_0(acc_2[4U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][6U] = addUnitTerms_0(acc_2[4U][6U], o0_38, o1_38);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][6U] = addUnitTerms_0(acc_2[4U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[4U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[4U][7U], sumA_1[4U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[4U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S166 = int((_S56 + 16U) & 31U);
                            float o0_39 = (simd_shuffle((t0_1), ushort((_S166))));
                            float o1_39 = (simd_shuffle((t1_1), ushort((_S166))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[4U][7U] = addUnitTerms_0(acc_2[4U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[4U][7U] = addUnitTerms_0(acc_2[4U][7U], o0_39, o1_39);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[4U][7U] = addUnitTerms_0(acc_2[4U][7U], t0_1, t1_1);
                            }
                        }
                        _S89 = int(3);
                        break;
                    }
                    if(_S89 != int(3))
                    {
                        _S88 = _S89;
                        break;
                    }
                    _S88 = int(2);
                    break;
                }
                if(_S88 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(5U >= _S55)
                        {
                            _S87 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[5U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[5U][0U], sumA_1[5U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[5U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S167 = int((_S56 + 16U) & 31U);
                            float o0_40 = (simd_shuffle((t0_8), ushort((_S167))));
                            float o1_40 = (simd_shuffle((t1_8), ushort((_S167))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][0U] = addUnitTerms_0(acc_2[5U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][0U] = addUnitTerms_0(acc_2[5U][0U], o0_40, o1_40);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][0U] = addUnitTerms_0(acc_2[5U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[5U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[5U][1U], sumA_1[5U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[5U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S168 = int((_S56 + 16U) & 31U);
                            float o0_41 = (simd_shuffle((t0_7), ushort((_S168))));
                            float o1_41 = (simd_shuffle((t1_7), ushort((_S168))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][1U] = addUnitTerms_0(acc_2[5U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][1U] = addUnitTerms_0(acc_2[5U][1U], o0_41, o1_41);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][1U] = addUnitTerms_0(acc_2[5U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[5U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[5U][2U], sumA_1[5U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[5U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S169 = int((_S56 + 16U) & 31U);
                            float o0_42 = (simd_shuffle((t0_6), ushort((_S169))));
                            float o1_42 = (simd_shuffle((t1_6), ushort((_S169))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][2U] = addUnitTerms_0(acc_2[5U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][2U] = addUnitTerms_0(acc_2[5U][2U], o0_42, o1_42);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][2U] = addUnitTerms_0(acc_2[5U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[5U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[5U][3U], sumA_1[5U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[5U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S170 = int((_S56 + 16U) & 31U);
                            float o0_43 = (simd_shuffle((t0_5), ushort((_S170))));
                            float o1_43 = (simd_shuffle((t1_5), ushort((_S170))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][3U] = addUnitTerms_0(acc_2[5U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][3U] = addUnitTerms_0(acc_2[5U][3U], o0_43, o1_43);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][3U] = addUnitTerms_0(acc_2[5U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[5U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[5U][4U], sumA_1[5U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[5U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S171 = int((_S56 + 16U) & 31U);
                            float o0_44 = (simd_shuffle((t0_4), ushort((_S171))));
                            float o1_44 = (simd_shuffle((t1_4), ushort((_S171))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][4U] = addUnitTerms_0(acc_2[5U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][4U] = addUnitTerms_0(acc_2[5U][4U], o0_44, o1_44);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][4U] = addUnitTerms_0(acc_2[5U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[5U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[5U][5U], sumA_1[5U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[5U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S172 = int((_S56 + 16U) & 31U);
                            float o0_45 = (simd_shuffle((t0_3), ushort((_S172))));
                            float o1_45 = (simd_shuffle((t1_3), ushort((_S172))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][5U] = addUnitTerms_0(acc_2[5U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][5U] = addUnitTerms_0(acc_2[5U][5U], o0_45, o1_45);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][5U] = addUnitTerms_0(acc_2[5U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[5U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[5U][6U], sumA_1[5U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[5U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S173 = int((_S56 + 16U) & 31U);
                            float o0_46 = (simd_shuffle((t0_2), ushort((_S173))));
                            float o1_46 = (simd_shuffle((t1_2), ushort((_S173))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][6U] = addUnitTerms_0(acc_2[5U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][6U] = addUnitTerms_0(acc_2[5U][6U], o0_46, o1_46);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][6U] = addUnitTerms_0(acc_2[5U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[5U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[5U][7U], sumA_1[5U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[5U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S174 = int((_S56 + 16U) & 31U);
                            float o0_47 = (simd_shuffle((t0_1), ushort((_S174))));
                            float o1_47 = (simd_shuffle((t1_1), ushort((_S174))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[5U][7U] = addUnitTerms_0(acc_2[5U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[5U][7U] = addUnitTerms_0(acc_2[5U][7U], o0_47, o1_47);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[5U][7U] = addUnitTerms_0(acc_2[5U][7U], t0_1, t1_1);
                            }
                        }
                        _S87 = int(3);
                        break;
                    }
                    if(_S87 != int(3))
                    {
                        _S86 = _S87;
                        break;
                    }
                    _S86 = int(2);
                    break;
                }
                if(_S86 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(6U >= _S55)
                        {
                            _S85 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[6U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[6U][0U], sumA_1[6U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[6U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S175 = int((_S56 + 16U) & 31U);
                            float o0_48 = (simd_shuffle((t0_8), ushort((_S175))));
                            float o1_48 = (simd_shuffle((t1_8), ushort((_S175))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][0U] = addUnitTerms_0(acc_2[6U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][0U] = addUnitTerms_0(acc_2[6U][0U], o0_48, o1_48);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][0U] = addUnitTerms_0(acc_2[6U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[6U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[6U][1U], sumA_1[6U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[6U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S176 = int((_S56 + 16U) & 31U);
                            float o0_49 = (simd_shuffle((t0_7), ushort((_S176))));
                            float o1_49 = (simd_shuffle((t1_7), ushort((_S176))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][1U] = addUnitTerms_0(acc_2[6U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][1U] = addUnitTerms_0(acc_2[6U][1U], o0_49, o1_49);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][1U] = addUnitTerms_0(acc_2[6U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[6U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[6U][2U], sumA_1[6U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[6U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S177 = int((_S56 + 16U) & 31U);
                            float o0_50 = (simd_shuffle((t0_6), ushort((_S177))));
                            float o1_50 = (simd_shuffle((t1_6), ushort((_S177))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][2U] = addUnitTerms_0(acc_2[6U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][2U] = addUnitTerms_0(acc_2[6U][2U], o0_50, o1_50);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][2U] = addUnitTerms_0(acc_2[6U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[6U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[6U][3U], sumA_1[6U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[6U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S178 = int((_S56 + 16U) & 31U);
                            float o0_51 = (simd_shuffle((t0_5), ushort((_S178))));
                            float o1_51 = (simd_shuffle((t1_5), ushort((_S178))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][3U] = addUnitTerms_0(acc_2[6U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][3U] = addUnitTerms_0(acc_2[6U][3U], o0_51, o1_51);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][3U] = addUnitTerms_0(acc_2[6U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[6U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[6U][4U], sumA_1[6U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[6U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S179 = int((_S56 + 16U) & 31U);
                            float o0_52 = (simd_shuffle((t0_4), ushort((_S179))));
                            float o1_52 = (simd_shuffle((t1_4), ushort((_S179))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][4U] = addUnitTerms_0(acc_2[6U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][4U] = addUnitTerms_0(acc_2[6U][4U], o0_52, o1_52);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][4U] = addUnitTerms_0(acc_2[6U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[6U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[6U][5U], sumA_1[6U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[6U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S180 = int((_S56 + 16U) & 31U);
                            float o0_53 = (simd_shuffle((t0_3), ushort((_S180))));
                            float o1_53 = (simd_shuffle((t1_3), ushort((_S180))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][5U] = addUnitTerms_0(acc_2[6U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][5U] = addUnitTerms_0(acc_2[6U][5U], o0_53, o1_53);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][5U] = addUnitTerms_0(acc_2[6U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[6U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[6U][6U], sumA_1[6U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[6U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S181 = int((_S56 + 16U) & 31U);
                            float o0_54 = (simd_shuffle((t0_2), ushort((_S181))));
                            float o1_54 = (simd_shuffle((t1_2), ushort((_S181))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][6U] = addUnitTerms_0(acc_2[6U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][6U] = addUnitTerms_0(acc_2[6U][6U], o0_54, o1_54);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][6U] = addUnitTerms_0(acc_2[6U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[6U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[6U][7U], sumA_1[6U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[6U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S182 = int((_S56 + 16U) & 31U);
                            float o0_55 = (simd_shuffle((t0_1), ushort((_S182))));
                            float o1_55 = (simd_shuffle((t1_1), ushort((_S182))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[6U][7U] = addUnitTerms_0(acc_2[6U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[6U][7U] = addUnitTerms_0(acc_2[6U][7U], o0_55, o1_55);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[6U][7U] = addUnitTerms_0(acc_2[6U][7U], t0_1, t1_1);
                            }
                        }
                        _S85 = int(3);
                        break;
                    }
                    if(_S85 != int(3))
                    {
                        _S84 = _S85;
                        break;
                    }
                    _S84 = int(2);
                    break;
                }
                if(_S84 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(7U >= _S55)
                        {
                            _S83 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[7U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[7U][0U], sumA_1[7U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[7U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S183 = int((_S56 + 16U) & 31U);
                            float o0_56 = (simd_shuffle((t0_8), ushort((_S183))));
                            float o1_56 = (simd_shuffle((t1_8), ushort((_S183))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][0U] = addUnitTerms_0(acc_2[7U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][0U] = addUnitTerms_0(acc_2[7U][0U], o0_56, o1_56);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][0U] = addUnitTerms_0(acc_2[7U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[7U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[7U][1U], sumA_1[7U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[7U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S184 = int((_S56 + 16U) & 31U);
                            float o0_57 = (simd_shuffle((t0_7), ushort((_S184))));
                            float o1_57 = (simd_shuffle((t1_7), ushort((_S184))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][1U] = addUnitTerms_0(acc_2[7U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][1U] = addUnitTerms_0(acc_2[7U][1U], o0_57, o1_57);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][1U] = addUnitTerms_0(acc_2[7U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[7U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[7U][2U], sumA_1[7U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[7U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S185 = int((_S56 + 16U) & 31U);
                            float o0_58 = (simd_shuffle((t0_6), ushort((_S185))));
                            float o1_58 = (simd_shuffle((t1_6), ushort((_S185))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][2U] = addUnitTerms_0(acc_2[7U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][2U] = addUnitTerms_0(acc_2[7U][2U], o0_58, o1_58);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][2U] = addUnitTerms_0(acc_2[7U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[7U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[7U][3U], sumA_1[7U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[7U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S186 = int((_S56 + 16U) & 31U);
                            float o0_59 = (simd_shuffle((t0_5), ushort((_S186))));
                            float o1_59 = (simd_shuffle((t1_5), ushort((_S186))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][3U] = addUnitTerms_0(acc_2[7U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][3U] = addUnitTerms_0(acc_2[7U][3U], o0_59, o1_59);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][3U] = addUnitTerms_0(acc_2[7U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[7U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[7U][4U], sumA_1[7U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[7U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S187 = int((_S56 + 16U) & 31U);
                            float o0_60 = (simd_shuffle((t0_4), ushort((_S187))));
                            float o1_60 = (simd_shuffle((t1_4), ushort((_S187))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][4U] = addUnitTerms_0(acc_2[7U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][4U] = addUnitTerms_0(acc_2[7U][4U], o0_60, o1_60);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][4U] = addUnitTerms_0(acc_2[7U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[7U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[7U][5U], sumA_1[7U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[7U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S188 = int((_S56 + 16U) & 31U);
                            float o0_61 = (simd_shuffle((t0_3), ushort((_S188))));
                            float o1_61 = (simd_shuffle((t1_3), ushort((_S188))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][5U] = addUnitTerms_0(acc_2[7U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][5U] = addUnitTerms_0(acc_2[7U][5U], o0_61, o1_61);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][5U] = addUnitTerms_0(acc_2[7U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[7U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[7U][6U], sumA_1[7U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[7U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S189 = int((_S56 + 16U) & 31U);
                            float o0_62 = (simd_shuffle((t0_2), ushort((_S189))));
                            float o1_62 = (simd_shuffle((t1_2), ushort((_S189))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][6U] = addUnitTerms_0(acc_2[7U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][6U] = addUnitTerms_0(acc_2[7U][6U], o0_62, o1_62);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][6U] = addUnitTerms_0(acc_2[7U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[7U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[7U][7U], sumA_1[7U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[7U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S190 = int((_S56 + 16U) & 31U);
                            float o0_63 = (simd_shuffle((t0_1), ushort((_S190))));
                            float o1_63 = (simd_shuffle((t1_1), ushort((_S190))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[7U][7U] = addUnitTerms_0(acc_2[7U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[7U][7U] = addUnitTerms_0(acc_2[7U][7U], o0_63, o1_63);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[7U][7U] = addUnitTerms_0(acc_2[7U][7U], t0_1, t1_1);
                            }
                        }
                        _S83 = int(3);
                        break;
                    }
                    if(_S83 != int(3))
                    {
                        _S82 = _S83;
                        break;
                    }
                    _S82 = int(2);
                    break;
                }
                if(_S82 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(8U >= _S55)
                        {
                            _S81 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[8U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[8U][0U], sumA_1[8U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[8U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S191 = int((_S56 + 16U) & 31U);
                            float o0_64 = (simd_shuffle((t0_8), ushort((_S191))));
                            float o1_64 = (simd_shuffle((t1_8), ushort((_S191))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][0U] = addUnitTerms_0(acc_2[8U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][0U] = addUnitTerms_0(acc_2[8U][0U], o0_64, o1_64);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][0U] = addUnitTerms_0(acc_2[8U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[8U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[8U][1U], sumA_1[8U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[8U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S192 = int((_S56 + 16U) & 31U);
                            float o0_65 = (simd_shuffle((t0_7), ushort((_S192))));
                            float o1_65 = (simd_shuffle((t1_7), ushort((_S192))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][1U] = addUnitTerms_0(acc_2[8U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][1U] = addUnitTerms_0(acc_2[8U][1U], o0_65, o1_65);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][1U] = addUnitTerms_0(acc_2[8U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[8U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[8U][2U], sumA_1[8U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[8U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S193 = int((_S56 + 16U) & 31U);
                            float o0_66 = (simd_shuffle((t0_6), ushort((_S193))));
                            float o1_66 = (simd_shuffle((t1_6), ushort((_S193))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][2U] = addUnitTerms_0(acc_2[8U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][2U] = addUnitTerms_0(acc_2[8U][2U], o0_66, o1_66);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][2U] = addUnitTerms_0(acc_2[8U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[8U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[8U][3U], sumA_1[8U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[8U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S194 = int((_S56 + 16U) & 31U);
                            float o0_67 = (simd_shuffle((t0_5), ushort((_S194))));
                            float o1_67 = (simd_shuffle((t1_5), ushort((_S194))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][3U] = addUnitTerms_0(acc_2[8U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][3U] = addUnitTerms_0(acc_2[8U][3U], o0_67, o1_67);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][3U] = addUnitTerms_0(acc_2[8U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[8U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[8U][4U], sumA_1[8U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[8U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S195 = int((_S56 + 16U) & 31U);
                            float o0_68 = (simd_shuffle((t0_4), ushort((_S195))));
                            float o1_68 = (simd_shuffle((t1_4), ushort((_S195))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][4U] = addUnitTerms_0(acc_2[8U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][4U] = addUnitTerms_0(acc_2[8U][4U], o0_68, o1_68);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][4U] = addUnitTerms_0(acc_2[8U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[8U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[8U][5U], sumA_1[8U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[8U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S196 = int((_S56 + 16U) & 31U);
                            float o0_69 = (simd_shuffle((t0_3), ushort((_S196))));
                            float o1_69 = (simd_shuffle((t1_3), ushort((_S196))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][5U] = addUnitTerms_0(acc_2[8U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][5U] = addUnitTerms_0(acc_2[8U][5U], o0_69, o1_69);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][5U] = addUnitTerms_0(acc_2[8U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[8U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[8U][6U], sumA_1[8U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[8U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S197 = int((_S56 + 16U) & 31U);
                            float o0_70 = (simd_shuffle((t0_2), ushort((_S197))));
                            float o1_70 = (simd_shuffle((t1_2), ushort((_S197))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][6U] = addUnitTerms_0(acc_2[8U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][6U] = addUnitTerms_0(acc_2[8U][6U], o0_70, o1_70);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][6U] = addUnitTerms_0(acc_2[8U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[8U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[8U][7U], sumA_1[8U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[8U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S198 = int((_S56 + 16U) & 31U);
                            float o0_71 = (simd_shuffle((t0_1), ushort((_S198))));
                            float o1_71 = (simd_shuffle((t1_1), ushort((_S198))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[8U][7U] = addUnitTerms_0(acc_2[8U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[8U][7U] = addUnitTerms_0(acc_2[8U][7U], o0_71, o1_71);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[8U][7U] = addUnitTerms_0(acc_2[8U][7U], t0_1, t1_1);
                            }
                        }
                        _S81 = int(3);
                        break;
                    }
                    if(_S81 != int(3))
                    {
                        _S80 = _S81;
                        break;
                    }
                    _S80 = int(2);
                    break;
                }
                if(_S80 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(9U >= _S55)
                        {
                            _S79 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[9U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[9U][0U], sumA_1[9U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[9U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S199 = int((_S56 + 16U) & 31U);
                            float o0_72 = (simd_shuffle((t0_8), ushort((_S199))));
                            float o1_72 = (simd_shuffle((t1_8), ushort((_S199))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][0U] = addUnitTerms_0(acc_2[9U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][0U] = addUnitTerms_0(acc_2[9U][0U], o0_72, o1_72);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][0U] = addUnitTerms_0(acc_2[9U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[9U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[9U][1U], sumA_1[9U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[9U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S200 = int((_S56 + 16U) & 31U);
                            float o0_73 = (simd_shuffle((t0_7), ushort((_S200))));
                            float o1_73 = (simd_shuffle((t1_7), ushort((_S200))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][1U] = addUnitTerms_0(acc_2[9U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][1U] = addUnitTerms_0(acc_2[9U][1U], o0_73, o1_73);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][1U] = addUnitTerms_0(acc_2[9U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[9U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[9U][2U], sumA_1[9U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[9U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S201 = int((_S56 + 16U) & 31U);
                            float o0_74 = (simd_shuffle((t0_6), ushort((_S201))));
                            float o1_74 = (simd_shuffle((t1_6), ushort((_S201))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][2U] = addUnitTerms_0(acc_2[9U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][2U] = addUnitTerms_0(acc_2[9U][2U], o0_74, o1_74);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][2U] = addUnitTerms_0(acc_2[9U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[9U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[9U][3U], sumA_1[9U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[9U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S202 = int((_S56 + 16U) & 31U);
                            float o0_75 = (simd_shuffle((t0_5), ushort((_S202))));
                            float o1_75 = (simd_shuffle((t1_5), ushort((_S202))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][3U] = addUnitTerms_0(acc_2[9U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][3U] = addUnitTerms_0(acc_2[9U][3U], o0_75, o1_75);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][3U] = addUnitTerms_0(acc_2[9U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[9U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[9U][4U], sumA_1[9U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[9U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S203 = int((_S56 + 16U) & 31U);
                            float o0_76 = (simd_shuffle((t0_4), ushort((_S203))));
                            float o1_76 = (simd_shuffle((t1_4), ushort((_S203))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][4U] = addUnitTerms_0(acc_2[9U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][4U] = addUnitTerms_0(acc_2[9U][4U], o0_76, o1_76);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][4U] = addUnitTerms_0(acc_2[9U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[9U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[9U][5U], sumA_1[9U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[9U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S204 = int((_S56 + 16U) & 31U);
                            float o0_77 = (simd_shuffle((t0_3), ushort((_S204))));
                            float o1_77 = (simd_shuffle((t1_3), ushort((_S204))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][5U] = addUnitTerms_0(acc_2[9U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][5U] = addUnitTerms_0(acc_2[9U][5U], o0_77, o1_77);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][5U] = addUnitTerms_0(acc_2[9U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[9U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[9U][6U], sumA_1[9U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[9U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S205 = int((_S56 + 16U) & 31U);
                            float o0_78 = (simd_shuffle((t0_2), ushort((_S205))));
                            float o1_78 = (simd_shuffle((t1_2), ushort((_S205))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][6U] = addUnitTerms_0(acc_2[9U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][6U] = addUnitTerms_0(acc_2[9U][6U], o0_78, o1_78);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][6U] = addUnitTerms_0(acc_2[9U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[9U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[9U][7U], sumA_1[9U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[9U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S206 = int((_S56 + 16U) & 31U);
                            float o0_79 = (simd_shuffle((t0_1), ushort((_S206))));
                            float o1_79 = (simd_shuffle((t1_1), ushort((_S206))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[9U][7U] = addUnitTerms_0(acc_2[9U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[9U][7U] = addUnitTerms_0(acc_2[9U][7U], o0_79, o1_79);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[9U][7U] = addUnitTerms_0(acc_2[9U][7U], t0_1, t1_1);
                            }
                        }
                        _S79 = int(3);
                        break;
                    }
                    if(_S79 != int(3))
                    {
                        _S78 = _S79;
                        break;
                    }
                    _S78 = int(2);
                    break;
                }
                if(_S78 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(10U >= _S55)
                        {
                            _S77 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[10U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[10U][0U], sumA_1[10U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[10U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S207 = int((_S56 + 16U) & 31U);
                            float o0_80 = (simd_shuffle((t0_8), ushort((_S207))));
                            float o1_80 = (simd_shuffle((t1_8), ushort((_S207))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][0U] = addUnitTerms_0(acc_2[10U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][0U] = addUnitTerms_0(acc_2[10U][0U], o0_80, o1_80);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][0U] = addUnitTerms_0(acc_2[10U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[10U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[10U][1U], sumA_1[10U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[10U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S208 = int((_S56 + 16U) & 31U);
                            float o0_81 = (simd_shuffle((t0_7), ushort((_S208))));
                            float o1_81 = (simd_shuffle((t1_7), ushort((_S208))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][1U] = addUnitTerms_0(acc_2[10U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][1U] = addUnitTerms_0(acc_2[10U][1U], o0_81, o1_81);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][1U] = addUnitTerms_0(acc_2[10U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[10U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[10U][2U], sumA_1[10U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[10U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S209 = int((_S56 + 16U) & 31U);
                            float o0_82 = (simd_shuffle((t0_6), ushort((_S209))));
                            float o1_82 = (simd_shuffle((t1_6), ushort((_S209))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][2U] = addUnitTerms_0(acc_2[10U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][2U] = addUnitTerms_0(acc_2[10U][2U], o0_82, o1_82);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][2U] = addUnitTerms_0(acc_2[10U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[10U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[10U][3U], sumA_1[10U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[10U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S210 = int((_S56 + 16U) & 31U);
                            float o0_83 = (simd_shuffle((t0_5), ushort((_S210))));
                            float o1_83 = (simd_shuffle((t1_5), ushort((_S210))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][3U] = addUnitTerms_0(acc_2[10U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][3U] = addUnitTerms_0(acc_2[10U][3U], o0_83, o1_83);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][3U] = addUnitTerms_0(acc_2[10U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[10U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[10U][4U], sumA_1[10U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[10U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S211 = int((_S56 + 16U) & 31U);
                            float o0_84 = (simd_shuffle((t0_4), ushort((_S211))));
                            float o1_84 = (simd_shuffle((t1_4), ushort((_S211))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][4U] = addUnitTerms_0(acc_2[10U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][4U] = addUnitTerms_0(acc_2[10U][4U], o0_84, o1_84);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][4U] = addUnitTerms_0(acc_2[10U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[10U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[10U][5U], sumA_1[10U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[10U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S212 = int((_S56 + 16U) & 31U);
                            float o0_85 = (simd_shuffle((t0_3), ushort((_S212))));
                            float o1_85 = (simd_shuffle((t1_3), ushort((_S212))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][5U] = addUnitTerms_0(acc_2[10U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][5U] = addUnitTerms_0(acc_2[10U][5U], o0_85, o1_85);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][5U] = addUnitTerms_0(acc_2[10U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[10U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[10U][6U], sumA_1[10U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[10U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S213 = int((_S56 + 16U) & 31U);
                            float o0_86 = (simd_shuffle((t0_2), ushort((_S213))));
                            float o1_86 = (simd_shuffle((t1_2), ushort((_S213))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][6U] = addUnitTerms_0(acc_2[10U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][6U] = addUnitTerms_0(acc_2[10U][6U], o0_86, o1_86);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][6U] = addUnitTerms_0(acc_2[10U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[10U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[10U][7U], sumA_1[10U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[10U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S214 = int((_S56 + 16U) & 31U);
                            float o0_87 = (simd_shuffle((t0_1), ushort((_S214))));
                            float o1_87 = (simd_shuffle((t1_1), ushort((_S214))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[10U][7U] = addUnitTerms_0(acc_2[10U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[10U][7U] = addUnitTerms_0(acc_2[10U][7U], o0_87, o1_87);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[10U][7U] = addUnitTerms_0(acc_2[10U][7U], t0_1, t1_1);
                            }
                        }
                        _S77 = int(3);
                        break;
                    }
                    if(_S77 != int(3))
                    {
                        _S76 = _S77;
                        break;
                    }
                    _S76 = int(2);
                    break;
                }
                if(_S76 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(11U >= _S55)
                        {
                            _S75 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[11U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[11U][0U], sumA_1[11U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[11U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S215 = int((_S56 + 16U) & 31U);
                            float o0_88 = (simd_shuffle((t0_8), ushort((_S215))));
                            float o1_88 = (simd_shuffle((t1_8), ushort((_S215))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][0U] = addUnitTerms_0(acc_2[11U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][0U] = addUnitTerms_0(acc_2[11U][0U], o0_88, o1_88);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][0U] = addUnitTerms_0(acc_2[11U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[11U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[11U][1U], sumA_1[11U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[11U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S216 = int((_S56 + 16U) & 31U);
                            float o0_89 = (simd_shuffle((t0_7), ushort((_S216))));
                            float o1_89 = (simd_shuffle((t1_7), ushort((_S216))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][1U] = addUnitTerms_0(acc_2[11U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][1U] = addUnitTerms_0(acc_2[11U][1U], o0_89, o1_89);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][1U] = addUnitTerms_0(acc_2[11U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[11U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[11U][2U], sumA_1[11U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[11U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S217 = int((_S56 + 16U) & 31U);
                            float o0_90 = (simd_shuffle((t0_6), ushort((_S217))));
                            float o1_90 = (simd_shuffle((t1_6), ushort((_S217))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][2U] = addUnitTerms_0(acc_2[11U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][2U] = addUnitTerms_0(acc_2[11U][2U], o0_90, o1_90);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][2U] = addUnitTerms_0(acc_2[11U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[11U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[11U][3U], sumA_1[11U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[11U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S218 = int((_S56 + 16U) & 31U);
                            float o0_91 = (simd_shuffle((t0_5), ushort((_S218))));
                            float o1_91 = (simd_shuffle((t1_5), ushort((_S218))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][3U] = addUnitTerms_0(acc_2[11U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][3U] = addUnitTerms_0(acc_2[11U][3U], o0_91, o1_91);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][3U] = addUnitTerms_0(acc_2[11U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[11U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[11U][4U], sumA_1[11U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[11U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S219 = int((_S56 + 16U) & 31U);
                            float o0_92 = (simd_shuffle((t0_4), ushort((_S219))));
                            float o1_92 = (simd_shuffle((t1_4), ushort((_S219))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][4U] = addUnitTerms_0(acc_2[11U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][4U] = addUnitTerms_0(acc_2[11U][4U], o0_92, o1_92);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][4U] = addUnitTerms_0(acc_2[11U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[11U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[11U][5U], sumA_1[11U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[11U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S220 = int((_S56 + 16U) & 31U);
                            float o0_93 = (simd_shuffle((t0_3), ushort((_S220))));
                            float o1_93 = (simd_shuffle((t1_3), ushort((_S220))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][5U] = addUnitTerms_0(acc_2[11U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][5U] = addUnitTerms_0(acc_2[11U][5U], o0_93, o1_93);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][5U] = addUnitTerms_0(acc_2[11U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[11U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[11U][6U], sumA_1[11U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[11U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S221 = int((_S56 + 16U) & 31U);
                            float o0_94 = (simd_shuffle((t0_2), ushort((_S221))));
                            float o1_94 = (simd_shuffle((t1_2), ushort((_S221))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][6U] = addUnitTerms_0(acc_2[11U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][6U] = addUnitTerms_0(acc_2[11U][6U], o0_94, o1_94);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][6U] = addUnitTerms_0(acc_2[11U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[11U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[11U][7U], sumA_1[11U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[11U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S222 = int((_S56 + 16U) & 31U);
                            float o0_95 = (simd_shuffle((t0_1), ushort((_S222))));
                            float o1_95 = (simd_shuffle((t1_1), ushort((_S222))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[11U][7U] = addUnitTerms_0(acc_2[11U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[11U][7U] = addUnitTerms_0(acc_2[11U][7U], o0_95, o1_95);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[11U][7U] = addUnitTerms_0(acc_2[11U][7U], t0_1, t1_1);
                            }
                        }
                        _S75 = int(3);
                        break;
                    }
                    if(_S75 != int(3))
                    {
                        _S74 = _S75;
                        break;
                    }
                    _S74 = int(2);
                    break;
                }
                if(_S74 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(12U >= _S55)
                        {
                            _S73 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[12U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[12U][0U], sumA_1[12U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[12U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S223 = int((_S56 + 16U) & 31U);
                            float o0_96 = (simd_shuffle((t0_8), ushort((_S223))));
                            float o1_96 = (simd_shuffle((t1_8), ushort((_S223))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][0U] = addUnitTerms_0(acc_2[12U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][0U] = addUnitTerms_0(acc_2[12U][0U], o0_96, o1_96);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][0U] = addUnitTerms_0(acc_2[12U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[12U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[12U][1U], sumA_1[12U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[12U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S224 = int((_S56 + 16U) & 31U);
                            float o0_97 = (simd_shuffle((t0_7), ushort((_S224))));
                            float o1_97 = (simd_shuffle((t1_7), ushort((_S224))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][1U] = addUnitTerms_0(acc_2[12U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][1U] = addUnitTerms_0(acc_2[12U][1U], o0_97, o1_97);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][1U] = addUnitTerms_0(acc_2[12U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[12U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[12U][2U], sumA_1[12U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[12U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S225 = int((_S56 + 16U) & 31U);
                            float o0_98 = (simd_shuffle((t0_6), ushort((_S225))));
                            float o1_98 = (simd_shuffle((t1_6), ushort((_S225))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][2U] = addUnitTerms_0(acc_2[12U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][2U] = addUnitTerms_0(acc_2[12U][2U], o0_98, o1_98);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][2U] = addUnitTerms_0(acc_2[12U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[12U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[12U][3U], sumA_1[12U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[12U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S226 = int((_S56 + 16U) & 31U);
                            float o0_99 = (simd_shuffle((t0_5), ushort((_S226))));
                            float o1_99 = (simd_shuffle((t1_5), ushort((_S226))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][3U] = addUnitTerms_0(acc_2[12U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][3U] = addUnitTerms_0(acc_2[12U][3U], o0_99, o1_99);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][3U] = addUnitTerms_0(acc_2[12U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[12U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[12U][4U], sumA_1[12U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[12U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S227 = int((_S56 + 16U) & 31U);
                            float o0_100 = (simd_shuffle((t0_4), ushort((_S227))));
                            float o1_100 = (simd_shuffle((t1_4), ushort((_S227))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][4U] = addUnitTerms_0(acc_2[12U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][4U] = addUnitTerms_0(acc_2[12U][4U], o0_100, o1_100);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][4U] = addUnitTerms_0(acc_2[12U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[12U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[12U][5U], sumA_1[12U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[12U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S228 = int((_S56 + 16U) & 31U);
                            float o0_101 = (simd_shuffle((t0_3), ushort((_S228))));
                            float o1_101 = (simd_shuffle((t1_3), ushort((_S228))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][5U] = addUnitTerms_0(acc_2[12U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][5U] = addUnitTerms_0(acc_2[12U][5U], o0_101, o1_101);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][5U] = addUnitTerms_0(acc_2[12U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[12U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[12U][6U], sumA_1[12U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[12U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S229 = int((_S56 + 16U) & 31U);
                            float o0_102 = (simd_shuffle((t0_2), ushort((_S229))));
                            float o1_102 = (simd_shuffle((t1_2), ushort((_S229))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][6U] = addUnitTerms_0(acc_2[12U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][6U] = addUnitTerms_0(acc_2[12U][6U], o0_102, o1_102);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][6U] = addUnitTerms_0(acc_2[12U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[12U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[12U][7U], sumA_1[12U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[12U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S230 = int((_S56 + 16U) & 31U);
                            float o0_103 = (simd_shuffle((t0_1), ushort((_S230))));
                            float o1_103 = (simd_shuffle((t1_1), ushort((_S230))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[12U][7U] = addUnitTerms_0(acc_2[12U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[12U][7U] = addUnitTerms_0(acc_2[12U][7U], o0_103, o1_103);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[12U][7U] = addUnitTerms_0(acc_2[12U][7U], t0_1, t1_1);
                            }
                        }
                        _S73 = int(3);
                        break;
                    }
                    if(_S73 != int(3))
                    {
                        _S72 = _S73;
                        break;
                    }
                    _S72 = int(2);
                    break;
                }
                if(_S72 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(13U >= _S55)
                        {
                            _S71 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[13U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[13U][0U], sumA_1[13U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[13U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S231 = int((_S56 + 16U) & 31U);
                            float o0_104 = (simd_shuffle((t0_8), ushort((_S231))));
                            float o1_104 = (simd_shuffle((t1_8), ushort((_S231))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][0U] = addUnitTerms_0(acc_2[13U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][0U] = addUnitTerms_0(acc_2[13U][0U], o0_104, o1_104);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][0U] = addUnitTerms_0(acc_2[13U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[13U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[13U][1U], sumA_1[13U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[13U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S232 = int((_S56 + 16U) & 31U);
                            float o0_105 = (simd_shuffle((t0_7), ushort((_S232))));
                            float o1_105 = (simd_shuffle((t1_7), ushort((_S232))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][1U] = addUnitTerms_0(acc_2[13U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][1U] = addUnitTerms_0(acc_2[13U][1U], o0_105, o1_105);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][1U] = addUnitTerms_0(acc_2[13U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[13U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[13U][2U], sumA_1[13U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[13U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S233 = int((_S56 + 16U) & 31U);
                            float o0_106 = (simd_shuffle((t0_6), ushort((_S233))));
                            float o1_106 = (simd_shuffle((t1_6), ushort((_S233))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][2U] = addUnitTerms_0(acc_2[13U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][2U] = addUnitTerms_0(acc_2[13U][2U], o0_106, o1_106);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][2U] = addUnitTerms_0(acc_2[13U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[13U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[13U][3U], sumA_1[13U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[13U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S234 = int((_S56 + 16U) & 31U);
                            float o0_107 = (simd_shuffle((t0_5), ushort((_S234))));
                            float o1_107 = (simd_shuffle((t1_5), ushort((_S234))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][3U] = addUnitTerms_0(acc_2[13U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][3U] = addUnitTerms_0(acc_2[13U][3U], o0_107, o1_107);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][3U] = addUnitTerms_0(acc_2[13U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[13U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[13U][4U], sumA_1[13U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[13U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S235 = int((_S56 + 16U) & 31U);
                            float o0_108 = (simd_shuffle((t0_4), ushort((_S235))));
                            float o1_108 = (simd_shuffle((t1_4), ushort((_S235))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][4U] = addUnitTerms_0(acc_2[13U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][4U] = addUnitTerms_0(acc_2[13U][4U], o0_108, o1_108);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][4U] = addUnitTerms_0(acc_2[13U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[13U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[13U][5U], sumA_1[13U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[13U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S236 = int((_S56 + 16U) & 31U);
                            float o0_109 = (simd_shuffle((t0_3), ushort((_S236))));
                            float o1_109 = (simd_shuffle((t1_3), ushort((_S236))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][5U] = addUnitTerms_0(acc_2[13U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][5U] = addUnitTerms_0(acc_2[13U][5U], o0_109, o1_109);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][5U] = addUnitTerms_0(acc_2[13U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[13U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[13U][6U], sumA_1[13U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[13U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S237 = int((_S56 + 16U) & 31U);
                            float o0_110 = (simd_shuffle((t0_2), ushort((_S237))));
                            float o1_110 = (simd_shuffle((t1_2), ushort((_S237))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][6U] = addUnitTerms_0(acc_2[13U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][6U] = addUnitTerms_0(acc_2[13U][6U], o0_110, o1_110);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][6U] = addUnitTerms_0(acc_2[13U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[13U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[13U][7U], sumA_1[13U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[13U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S238 = int((_S56 + 16U) & 31U);
                            float o0_111 = (simd_shuffle((t0_1), ushort((_S238))));
                            float o1_111 = (simd_shuffle((t1_1), ushort((_S238))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[13U][7U] = addUnitTerms_0(acc_2[13U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[13U][7U] = addUnitTerms_0(acc_2[13U][7U], o0_111, o1_111);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[13U][7U] = addUnitTerms_0(acc_2[13U][7U], t0_1, t1_1);
                            }
                        }
                        _S71 = int(3);
                        break;
                    }
                    if(_S71 != int(3))
                    {
                        _S70 = _S71;
                        break;
                    }
                    _S70 = int(2);
                    break;
                }
                if(_S70 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(14U >= _S55)
                        {
                            _S69 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[14U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[14U][0U], sumA_1[14U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[14U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S239 = int((_S56 + 16U) & 31U);
                            float o0_112 = (simd_shuffle((t0_8), ushort((_S239))));
                            float o1_112 = (simd_shuffle((t1_8), ushort((_S239))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][0U] = addUnitTerms_0(acc_2[14U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][0U] = addUnitTerms_0(acc_2[14U][0U], o0_112, o1_112);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][0U] = addUnitTerms_0(acc_2[14U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[14U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[14U][1U], sumA_1[14U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[14U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S240 = int((_S56 + 16U) & 31U);
                            float o0_113 = (simd_shuffle((t0_7), ushort((_S240))));
                            float o1_113 = (simd_shuffle((t1_7), ushort((_S240))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][1U] = addUnitTerms_0(acc_2[14U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][1U] = addUnitTerms_0(acc_2[14U][1U], o0_113, o1_113);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][1U] = addUnitTerms_0(acc_2[14U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[14U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[14U][2U], sumA_1[14U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[14U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S241 = int((_S56 + 16U) & 31U);
                            float o0_114 = (simd_shuffle((t0_6), ushort((_S241))));
                            float o1_114 = (simd_shuffle((t1_6), ushort((_S241))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][2U] = addUnitTerms_0(acc_2[14U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][2U] = addUnitTerms_0(acc_2[14U][2U], o0_114, o1_114);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][2U] = addUnitTerms_0(acc_2[14U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[14U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[14U][3U], sumA_1[14U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[14U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S242 = int((_S56 + 16U) & 31U);
                            float o0_115 = (simd_shuffle((t0_5), ushort((_S242))));
                            float o1_115 = (simd_shuffle((t1_5), ushort((_S242))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][3U] = addUnitTerms_0(acc_2[14U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][3U] = addUnitTerms_0(acc_2[14U][3U], o0_115, o1_115);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][3U] = addUnitTerms_0(acc_2[14U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[14U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[14U][4U], sumA_1[14U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[14U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S243 = int((_S56 + 16U) & 31U);
                            float o0_116 = (simd_shuffle((t0_4), ushort((_S243))));
                            float o1_116 = (simd_shuffle((t1_4), ushort((_S243))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][4U] = addUnitTerms_0(acc_2[14U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][4U] = addUnitTerms_0(acc_2[14U][4U], o0_116, o1_116);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][4U] = addUnitTerms_0(acc_2[14U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[14U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[14U][5U], sumA_1[14U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[14U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S244 = int((_S56 + 16U) & 31U);
                            float o0_117 = (simd_shuffle((t0_3), ushort((_S244))));
                            float o1_117 = (simd_shuffle((t1_3), ushort((_S244))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][5U] = addUnitTerms_0(acc_2[14U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][5U] = addUnitTerms_0(acc_2[14U][5U], o0_117, o1_117);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][5U] = addUnitTerms_0(acc_2[14U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[14U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[14U][6U], sumA_1[14U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[14U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S245 = int((_S56 + 16U) & 31U);
                            float o0_118 = (simd_shuffle((t0_2), ushort((_S245))));
                            float o1_118 = (simd_shuffle((t1_2), ushort((_S245))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][6U] = addUnitTerms_0(acc_2[14U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][6U] = addUnitTerms_0(acc_2[14U][6U], o0_118, o1_118);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][6U] = addUnitTerms_0(acc_2[14U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[14U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[14U][7U], sumA_1[14U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[14U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S246 = int((_S56 + 16U) & 31U);
                            float o0_119 = (simd_shuffle((t0_1), ushort((_S246))));
                            float o1_119 = (simd_shuffle((t1_1), ushort((_S246))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[14U][7U] = addUnitTerms_0(acc_2[14U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[14U][7U] = addUnitTerms_0(acc_2[14U][7U], o0_119, o1_119);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[14U][7U] = addUnitTerms_0(acc_2[14U][7U], t0_1, t1_1);
                            }
                        }
                        _S69 = int(3);
                        break;
                    }
                    if(_S69 != int(3))
                    {
                        _S68 = _S69;
                        break;
                    }
                    _S68 = int(2);
                    break;
                }
                if(_S68 != int(2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        if(15U >= _S55)
                        {
                            _S67 = int(1);
                            break;
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_8 = blockTerm_0(s_1[15U][0U], 0.0, sc_3[0U].x, 0.0);
                        }
                        else
                        {
                            t0_8 = blockTerm_0(s_1[15U][0U], sumA_1[15U], sc_3[0U].x, sc_3[0U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_8 = blockTerm_0(s2_0[15U][0U], 0.0, sc_3[0U].y, 0.0);
                        }
                        else
                        {
                            t1_8 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S247 = int((_S56 + 16U) & 31U);
                            float o0_120 = (simd_shuffle((t0_8), ushort((_S247))));
                            float o1_120 = (simd_shuffle((t1_8), ushort((_S247))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][0U] = addUnitTerms_0(acc_2[15U][0U], t0_8, t1_8);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][0U] = addUnitTerms_0(acc_2[15U][0U], o0_120, o1_120);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][0U] = addUnitTerms_0(acc_2[15U][0U], t0_8, t1_8);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_7 = blockTerm_0(s_1[15U][1U], 0.0, sc_3[1U].x, 0.0);
                        }
                        else
                        {
                            t0_7 = blockTerm_0(s_1[15U][1U], sumA_1[15U], sc_3[1U].x, sc_3[1U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_7 = blockTerm_0(s2_0[15U][1U], 0.0, sc_3[1U].y, 0.0);
                        }
                        else
                        {
                            t1_7 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S248 = int((_S56 + 16U) & 31U);
                            float o0_121 = (simd_shuffle((t0_7), ushort((_S248))));
                            float o1_121 = (simd_shuffle((t1_7), ushort((_S248))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][1U] = addUnitTerms_0(acc_2[15U][1U], t0_7, t1_7);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][1U] = addUnitTerms_0(acc_2[15U][1U], o0_121, o1_121);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][1U] = addUnitTerms_0(acc_2[15U][1U], t0_7, t1_7);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_6 = blockTerm_0(s_1[15U][2U], 0.0, sc_3[2U].x, 0.0);
                        }
                        else
                        {
                            t0_6 = blockTerm_0(s_1[15U][2U], sumA_1[15U], sc_3[2U].x, sc_3[2U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_6 = blockTerm_0(s2_0[15U][2U], 0.0, sc_3[2U].y, 0.0);
                        }
                        else
                        {
                            t1_6 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S249 = int((_S56 + 16U) & 31U);
                            float o0_122 = (simd_shuffle((t0_6), ushort((_S249))));
                            float o1_122 = (simd_shuffle((t1_6), ushort((_S249))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][2U] = addUnitTerms_0(acc_2[15U][2U], t0_6, t1_6);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][2U] = addUnitTerms_0(acc_2[15U][2U], o0_122, o1_122);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][2U] = addUnitTerms_0(acc_2[15U][2U], t0_6, t1_6);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_5 = blockTerm_0(s_1[15U][3U], 0.0, sc_3[3U].x, 0.0);
                        }
                        else
                        {
                            t0_5 = blockTerm_0(s_1[15U][3U], sumA_1[15U], sc_3[3U].x, sc_3[3U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_5 = blockTerm_0(s2_0[15U][3U], 0.0, sc_3[3U].y, 0.0);
                        }
                        else
                        {
                            t1_5 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S250 = int((_S56 + 16U) & 31U);
                            float o0_123 = (simd_shuffle((t0_5), ushort((_S250))));
                            float o1_123 = (simd_shuffle((t1_5), ushort((_S250))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][3U] = addUnitTerms_0(acc_2[15U][3U], t0_5, t1_5);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][3U] = addUnitTerms_0(acc_2[15U][3U], o0_123, o1_123);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][3U] = addUnitTerms_0(acc_2[15U][3U], t0_5, t1_5);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_4 = blockTerm_0(s_1[15U][4U], 0.0, sc_3[4U].x, 0.0);
                        }
                        else
                        {
                            t0_4 = blockTerm_0(s_1[15U][4U], sumA_1[15U], sc_3[4U].x, sc_3[4U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_4 = blockTerm_0(s2_0[15U][4U], 0.0, sc_3[4U].y, 0.0);
                        }
                        else
                        {
                            t1_4 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S251 = int((_S56 + 16U) & 31U);
                            float o0_124 = (simd_shuffle((t0_4), ushort((_S251))));
                            float o1_124 = (simd_shuffle((t1_4), ushort((_S251))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][4U] = addUnitTerms_0(acc_2[15U][4U], t0_4, t1_4);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][4U] = addUnitTerms_0(acc_2[15U][4U], o0_124, o1_124);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][4U] = addUnitTerms_0(acc_2[15U][4U], t0_4, t1_4);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_3 = blockTerm_0(s_1[15U][5U], 0.0, sc_3[5U].x, 0.0);
                        }
                        else
                        {
                            t0_3 = blockTerm_0(s_1[15U][5U], sumA_1[15U], sc_3[5U].x, sc_3[5U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_3 = blockTerm_0(s2_0[15U][5U], 0.0, sc_3[5U].y, 0.0);
                        }
                        else
                        {
                            t1_3 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S252 = int((_S56 + 16U) & 31U);
                            float o0_125 = (simd_shuffle((t0_3), ushort((_S252))));
                            float o1_125 = (simd_shuffle((t1_3), ushort((_S252))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][5U] = addUnitTerms_0(acc_2[15U][5U], t0_3, t1_3);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][5U] = addUnitTerms_0(acc_2[15U][5U], o0_125, o1_125);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][5U] = addUnitTerms_0(acc_2[15U][5U], t0_3, t1_3);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_2 = blockTerm_0(s_1[15U][6U], 0.0, sc_3[6U].x, 0.0);
                        }
                        else
                        {
                            t0_2 = blockTerm_0(s_1[15U][6U], sumA_1[15U], sc_3[6U].x, sc_3[6U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_2 = blockTerm_0(s2_0[15U][6U], 0.0, sc_3[6U].y, 0.0);
                        }
                        else
                        {
                            t1_2 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S253 = int((_S56 + 16U) & 31U);
                            float o0_126 = (simd_shuffle((t0_2), ushort((_S253))));
                            float o1_126 = (simd_shuffle((t1_2), ushort((_S253))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][6U] = addUnitTerms_0(acc_2[15U][6U], t0_2, t1_2);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][6U] = addUnitTerms_0(acc_2[15U][6U], o0_126, o1_126);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][6U] = addUnitTerms_0(acc_2[15U][6U], t0_2, t1_2);
                            }
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t0_1 = blockTerm_0(s_1[15U][7U], 0.0, sc_3[7U].x, 0.0);
                        }
                        else
                        {
                            t0_1 = blockTerm_0(s_1[15U][7U], sumA_1[15U], sc_3[7U].x, sc_3[7U].y);
                        }
                        if(QFORMAT_0 == 5U)
                        {
                            t1_1 = blockTerm_0(s2_0[15U][7U], 0.0, sc_3[7U].y, 0.0);
                        }
                        else
                        {
                            t1_1 = 0.0;
                        }
                        if(QTPC_0 == 32U)
                        {
                            int _S254 = int((_S56 + 16U) & 31U);
                            float o0_127 = (simd_shuffle((t0_1), ushort((_S254))));
                            float o1_127 = (simd_shuffle((t1_1), ushort((_S254))));
                            if(_S56 < 16U)
                            {
                                if(_S64)
                                {
                                    acc_2[15U][7U] = addUnitTerms_0(acc_2[15U][7U], t0_1, t1_1);
                                }
                                if((bl_1 + 16U) < _S63)
                                {
                                    acc_2[15U][7U] = addUnitTerms_0(acc_2[15U][7U], o0_127, o1_127);
                                }
                            }
                        }
                        else
                        {
                            if(_S64)
                            {
                                acc_2[15U][7U] = addUnitTerms_0(acc_2[15U][7U], t0_1, t1_1);
                            }
                        }
                        _S67 = int(3);
                        break;
                    }
                    if(_S67 != int(3))
                    {
                        _S66 = _S67;
                        break;
                    }
                    _S66 = int(2);
                    break;
                }
                if(_S66 != int(2))
                {
                    break;
                }
                break;
            }
            i_2 = b0_0;
        }
    }
    i_2 = 0U;
    for(;;)
    {
        if(i_2 < _S55)
        {
        }
        else
        {
            break;
        }
        (*(&kernelContext_14)->red_0)[0U][lid_0] = acc_2[i_2][0U];
        (*(&kernelContext_14)->red_0)[1U][lid_0] = acc_2[i_2][1U];
        (*(&kernelContext_14)->red_0)[2U][lid_0] = acc_2[i_2][2U];
        (*(&kernelContext_14)->red_0)[3U][lid_0] = acc_2[i_2][3U];
        (*(&kernelContext_14)->red_0)[4U][lid_0] = acc_2[i_2][4U];
        (*(&kernelContext_14)->red_0)[5U][lid_0] = acc_2[i_2][5U];
        (*(&kernelContext_14)->red_0)[6U][lid_0] = acc_2[i_2][6U];
        (*(&kernelContext_14)->red_0)[7U][lid_0] = acc_2[i_2][7U];
        w_11 = 8U;
        for(;;)
        {
            if(w_11 > 0U)
            {
            }
            else
            {
                break;
            }
            threadgroup_barrier(mem_flags::mem_threadgroup);
            if(_S56 < w_11)
            {
                uint _S255 = lid_0 + w_11;
                (*(&kernelContext_14)->red_0)[0U][lid_0] = (*(&kernelContext_14)->red_0)[0U][lid_0] + (*(&kernelContext_14)->red_0)[0U][_S255];
                (*(&kernelContext_14)->red_0)[1U][lid_0] = (*(&kernelContext_14)->red_0)[1U][lid_0] + (*(&kernelContext_14)->red_0)[1U][_S255];
                (*(&kernelContext_14)->red_0)[2U][lid_0] = (*(&kernelContext_14)->red_0)[2U][lid_0] + (*(&kernelContext_14)->red_0)[2U][_S255];
                (*(&kernelContext_14)->red_0)[3U][lid_0] = (*(&kernelContext_14)->red_0)[3U][lid_0] + (*(&kernelContext_14)->red_0)[3U][_S255];
                (*(&kernelContext_14)->red_0)[4U][lid_0] = (*(&kernelContext_14)->red_0)[4U][lid_0] + (*(&kernelContext_14)->red_0)[4U][_S255];
                (*(&kernelContext_14)->red_0)[5U][lid_0] = (*(&kernelContext_14)->red_0)[5U][lid_0] + (*(&kernelContext_14)->red_0)[5U][_S255];
                (*(&kernelContext_14)->red_0)[6U][lid_0] = (*(&kernelContext_14)->red_0)[6U][lid_0] + (*(&kernelContext_14)->red_0)[6U][_S255];
                (*(&kernelContext_14)->red_0)[7U][lid_0] = (*(&kernelContext_14)->red_0)[7U][lid_0] + (*(&kernelContext_14)->red_0)[7U][_S255];
            }
            w_11 = w_11 / 2U;
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(_S56 == 0U)
        {
            if(col0_0 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S256 = rowBase_0 + i_2;
                float _S257 = (*(&kernelContext_14)->red_0)[0U][lid_0];
                thread GemmProblem_0 _S258 = _S54;
                gemmStore_0(&_S258, _S256, col0_0, _S257, &kernelContext_14);
            }
            uint _S259 = col0_0 + 1U;
            if(_S259 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S260 = rowBase_0 + i_2;
                float _S261 = (*(&kernelContext_14)->red_0)[1U][lid_0];
                thread GemmProblem_0 _S262 = _S54;
                gemmStore_0(&_S262, _S260, _S259, _S261, &kernelContext_14);
            }
            uint _S263 = col0_0 + 2U;
            if(_S263 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S264 = rowBase_0 + i_2;
                float _S265 = (*(&kernelContext_14)->red_0)[2U][lid_0];
                thread GemmProblem_0 _S266 = _S54;
                gemmStore_0(&_S266, _S264, _S263, _S265, &kernelContext_14);
            }
            uint _S267 = col0_0 + 3U;
            if(_S267 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S268 = rowBase_0 + i_2;
                float _S269 = (*(&kernelContext_14)->red_0)[3U][lid_0];
                thread GemmProblem_0 _S270 = _S54;
                gemmStore_0(&_S270, _S268, _S267, _S269, &kernelContext_14);
            }
            uint _S271 = col0_0 + 4U;
            if(_S271 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S272 = rowBase_0 + i_2;
                float _S273 = (*(&kernelContext_14)->red_0)[4U][lid_0];
                thread GemmProblem_0 _S274 = _S54;
                gemmStore_0(&_S274, _S272, _S271, _S273, &kernelContext_14);
            }
            uint _S275 = col0_0 + 5U;
            if(_S275 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S276 = rowBase_0 + i_2;
                float _S277 = (*(&kernelContext_14)->red_0)[5U][lid_0];
                thread GemmProblem_0 _S278 = _S54;
                gemmStore_0(&_S278, _S276, _S275, _S277, &kernelContext_14);
            }
            uint _S279 = col0_0 + 6U;
            if(_S279 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S280 = rowBase_0 + i_2;
                float _S281 = (*(&kernelContext_14)->red_0)[6U][lid_0];
                thread GemmProblem_0 _S282 = _S54;
                gemmStore_0(&_S282, _S280, _S279, _S281, &kernelContext_14);
            }
            uint _S283 = col0_0 + 7U;
            if(_S283 < ((&kernelContext_14)->p_0->n_1))
            {
                uint _S284 = rowBase_0 + i_2;
                float _S285 = (*(&kernelContext_14)->red_0)[7U][lid_0];
                thread GemmProblem_0 _S286 = _S54;
                gemmStore_0(&_S286, _S284, _S283, _S285, &kernelContext_14);
            }
        }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        i_2 = i_2 + 1U;
    }
    return;
}

