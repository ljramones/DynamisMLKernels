#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(8)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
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
};

struct KernelContext_0
{
    GemmParams_0 constant* p_0;
    uint device* a_0;
    uint device* b_0;
    half device* c_0;
    half device* epBias_0;
    half device* epGate_0;
    half device* epResidual_0;
    array<array<float, int(64)>, int(16)> threadgroup* tileA_0;
    array<array<float, int(64)>, int(16)> threadgroup* tileB_0;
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

float bf16At_0(uint w_0, uint e_0)
{
    uint _S1;
    if((e_0 & 1U) != 0U)
    {
        _S1 = w_0 & 4294901760U;
    }
    else
    {
        _S1 = w_0 << 16U;
    }
    return (as_type<float>((_S1)));
}

float loadA_0(uint e_1, KernelContext_0 thread* kernelContext_1)
{
    return bf16At_0(*(kernelContext_1->a_0+(e_1 >> 1U)), e_1);
}

float loadB_0(uint e_2, KernelContext_0 thread* kernelContext_2)
{
    return bf16At_0(*(kernelContext_2->b_0+(e_2 >> 1U)), e_2);
}

bool dg_is_nan_0(float x_0)
{
    uint _S2 = (as_type<uint>((x_0)));
    bool _S3;
    if((_S2 & 2139095040U) == 2139095040U)
    {
        _S3 = (_S2 & 8388607U) != 0U;
    }
    else
    {
        _S3 = false;
    }
    return _S3;
}

float dg_max_0(float a_1, float b_1)
{
    if(dg_is_nan_0(a_1))
    {
        return a_1;
    }
    if(dg_is_nan_0(b_1))
    {
        return b_1;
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
        return (as_type<float>(((as_type<uint>((a_1))) & (as_type<uint>((b_1))))));
    }
    float _S5;
    if(a_1 > b_1)
    {
        _S5 = a_1;
    }
    else
    {
        _S5 = b_1;
    }
    return _S5;
}

float jabs_0(float x_1)
{
    return (as_type<float>(((as_type<uint>((x_1))) & 2147483647U)));
}

float jmin_0(float a_2, float b_2)
{
    if(a_2 != a_2)
    {
        return a_2;
    }
    bool _S6;
    if(a_2 == 0.0)
    {
        _S6 = b_2 == 0.0;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        _S6 = (as_type<uint>((b_2))) == 2147483648U;
    }
    else
    {
        _S6 = false;
    }
    if(_S6)
    {
        return b_2;
    }
    float _S7;
    if(a_2 <= b_2)
    {
        _S7 = a_2;
    }
    else
    {
        _S7 = b_2;
    }
    return _S7;
}

float jmax_0(float a_3, float b_3)
{
    if(a_3 != a_3)
    {
        return a_3;
    }
    bool _S8;
    if(a_3 == 0.0)
    {
        _S8 = b_3 == 0.0;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        _S8 = (as_type<uint>((a_3))) == 2147483648U;
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        return b_3;
    }
    float _S9;
    if(a_3 >= b_3)
    {
        _S9 = a_3;
    }
    else
    {
        _S9 = b_3;
    }
    return _S9;
}

float reproducibleExp_0(float x_2)
{
    float c_1 = jmin_0(jmax_0(x_2, -104.0), 89.0);
    float kf_0 = c_1 * 1.4426950216293335 + 1.2582912e+07 - 1.2582912e+07;
    float r_0 = fma(kf_0, 0.00021219444170129, fma(kf_0, -0.693359375, c_1));
    int k_2 = int(kf_0);
    int k1_0 = k_2 >> 1U;
    return (fma(fma(fma(fma(fma(fma(0.0001984127011383, r_0, 0.00138888892251998), r_0, 0.00833333376795053), r_0, 0.0416666679084301), r_0, 0.1666666716337204), r_0, 0.5), r_0 * r_0, r_0) + 1.0) * (as_type<float>((uint((k1_0 + int(127)) << 23U)))) * (as_type<float>((uint((k_2 - k1_0 + int(127)) << 23U))));
}

float reproducibleExpm1_0(float x_3)
{
    if((jabs_0(x_3)) < 0.5)
    {
        return fma(fma(fma(fma(fma(fma(fma(fma(fma(2.75573199814971304e-07, x_3, 2.75573188446287531e-06), x_3, 0.00002480158764229), x_3, 0.0001984127011383), x_3, 0.00138888892251998), x_3, 0.00833333376795053), x_3, 0.0416666679084301), x_3, 0.1666666716337204), x_3, 0.5), x_3 * x_3, x_3);
    }
    return reproducibleExp_0(x_3) - 1.0;
}

float jcopySign_0(float magnitude_0, float sign_0)
{
    return (as_type<float>((((as_type<uint>((magnitude_0))) & 2147483647U) | ((as_type<uint>((sign_0))) & 2147483648U))));
}

float reproducibleTanh_0(float x_4)
{
    float e_3 = reproducibleExpm1_0(2.0 * jmin_0(jabs_0(x_4), 9.10000038146972656));
    return jcopySign_0(e_3 / (e_3 + 2.0), x_4);
}

float reproducibleSigmoid_0(float x_5)
{
    return 1.0 / (1.0 + reproducibleExp_0(- x_5));
}

float gemmEpilogue_0(float r_1, uint i_0, uint j_0, uint idx_0, uint biasBase_0, KernelContext_0 thread* kernelContext_3)
{
    float _S10;
    if((kernelContext_3->p_0->bias_0) == 1U)
    {
        _S10 = r_1 + float(*(kernelContext_3->epBias_0+(biasBase_0 + j_0)));
    }
    else
    {
        if((kernelContext_3->p_0->bias_0) == 2U)
        {
            _S10 = r_1 + float(*(kernelContext_3->epBias_0+(biasBase_0 + i_0)));
        }
        else
        {
            _S10 = r_1;
        }
    }
    if((kernelContext_3->p_0->act_0) == 1U)
    {
        _S10 = dg_max_0(_S10, 0.0);
    }
    else
    {
        if((kernelContext_3->p_0->act_0) == 2U)
        {
            float u_0 = 0.79788458347320557 * (_S10 + 0.04471499845385551 * _S10 * _S10 * _S10);
            float t_0;
            if(REPRODUCIBLE_MATH_0 != 0U)
            {
                t_0 = reproducibleTanh_0(u_0);
            }
            else
            {
                t_0 = 1.0 - 2.0 / (exp(2.0 * u_0) + 1.0);
            }
            _S10 = 0.5 * _S10 * (1.0 + t_0);
        }
        else
        {
            if((kernelContext_3->p_0->act_0) == 3U)
            {
                if(REPRODUCIBLE_MATH_0 != 0U)
                {
                    _S10 = _S10 * reproducibleSigmoid_0(_S10);
                }
                else
                {
                    _S10 = _S10 / (1.0 + exp(- _S10));
                }
            }
        }
    }
    if((kernelContext_3->p_0->gated_0) != 0U)
    {
        _S10 = _S10 * float(*(kernelContext_3->epGate_0+idx_0));
    }
    if((kernelContext_3->p_0->residual_0) != 0U)
    {
        _S10 = _S10 + float(*(kernelContext_3->epResidual_0+idx_0));
    }
    return _S10;
}

void gemmStore_0(const GemmProblem_0 thread* q_1, uint i_1, uint j_1, float acc_0, KernelContext_0 thread* kernelContext_4)
{
    uint idx_1 = q_1->baseC_0 + i_1 * q_1->ldc_0 + j_1;
    float r_2;
    if((kernelContext_4->p_0->beta_0) == 0.0)
    {
        r_2 = kernelContext_4->p_0->alpha_0 * acc_0;
    }
    else
    {
        r_2 = kernelContext_4->p_0->alpha_0 * acc_0 + kernelContext_4->p_0->beta_0 * float(*(kernelContext_4->c_0+idx_1));
    }
    half device* _S11 = kernelContext_4->c_0+idx_1;
    float _S12 = gemmEpilogue_0(r_2, i_1, j_1, idx_1, q_1->baseBias_0, kernelContext_4);
    *_S11 = half(_S12);
    return;
}

void gemmTile_0(const GemmProblem_0 thread* pr_0, uint2 tile_0, uint3 local_0, KernelContext_0 thread* kernelContext_5)
{
    uint _S13;
    uint _S14;
    uint _S15;
    uint _S16;
    uint _S17;
    uint _S18;
    uint _S19;
    uint _S20;
    uint _S21;
    uint _S22;
    uint tx_0 = local_0.x;
    uint ty_0 = local_0.y;
    uint _S23 = ty_0 * 16U + tx_0;
    uint _S24 = tile_0.y * 64U;
    uint _S25 = tile_0.x * 64U;
    uint _S26 = pr_0->baseA_0;
    uint _S27 = pr_0->baseB_0;
    thread array<array<float, int(4)>, int(4)> acc_1;
    acc_1[0U][0U] = 0.0;
    acc_1[0U][1U] = 0.0;
    acc_1[0U][2U] = 0.0;
    acc_1[0U][3U] = 0.0;
    acc_1[1U][0U] = 0.0;
    acc_1[1U][1U] = 0.0;
    acc_1[1U][2U] = 0.0;
    acc_1[1U][3U] = 0.0;
    acc_1[2U][0U] = 0.0;
    acc_1[2U][1U] = 0.0;
    acc_1[2U][2U] = 0.0;
    acc_1[2U][3U] = 0.0;
    acc_1[3U][0U] = 0.0;
    acc_1[3U][1U] = 0.0;
    acc_1[3U][2U] = 0.0;
    acc_1[3U][3U] = 0.0;
    uint k0_0 = 0U;
    for(;;)
    {
        uint _S28 = pr_0->k_0;
        if(k0_0 < (pr_0->k_0))
        {
        }
        else
        {
            break;
        }
        uint _S29 = _S23 * 4U;
        uint ar_0 = _S29 / 16U;
        uint ak_0 = _S29 % 16U;
        uint gr_0 = _S24 + ar_0;
        uint gk_0 = k0_0 + ak_0;
        uint ai_0;
        if((kernelContext_5->p_0->transA_0) != 0U)
        {
            ai_0 = gk_0 * pr_0->lda_0 + gr_0;
        }
        else
        {
            ai_0 = gr_0 * pr_0->lda_0 + gk_0;
        }
        uint _S30 = pr_0->m_0;
        bool _S31;
        if(gr_0 < (pr_0->m_0))
        {
            _S31 = gk_0 < _S28;
        }
        else
        {
            _S31 = false;
        }
        float _S32;
        if(_S31)
        {
            float _S33 = loadA_0(_S26 + ai_0, kernelContext_5);
            _S32 = _S33;
        }
        else
        {
            _S32 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_0][ar_0] = _S32;
        uint br_0 = _S29 / 64U;
        uint bc_0 = _S29 % 64U;
        uint hk_0 = k0_0 + br_0;
        uint gc_0 = _S25 + bc_0;
        uint bi_0;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_0 = gc_0 * pr_0->ldb_0 + hk_0;
        }
        else
        {
            bi_0 = hk_0 * pr_0->ldb_0 + gc_0;
        }
        bool _S34;
        if(hk_0 < _S28)
        {
            _S34 = gc_0 < (pr_0->n_0);
        }
        else
        {
            _S34 = false;
        }
        float _S35;
        if(_S34)
        {
            float _S36 = loadB_0(_S27 + bi_0, kernelContext_5);
            _S35 = _S36;
        }
        else
        {
            _S35 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_0][bc_0] = _S35;
        uint e_4 = _S29 + 1U;
        uint ar_1 = e_4 / 16U;
        uint ak_1 = e_4 % 16U;
        uint gr_1 = _S24 + ar_1;
        uint gk_1 = k0_0 + ak_1;
        uint ai_1;
        if((kernelContext_5->p_0->transA_0) != 0U)
        {
            ai_1 = gk_1 * pr_0->lda_0 + gr_1;
        }
        else
        {
            ai_1 = gr_1 * pr_0->lda_0 + gk_1;
        }
        bool _S37;
        if(gr_1 < _S30)
        {
            _S37 = gk_1 < _S28;
        }
        else
        {
            _S37 = false;
        }
        float _S38;
        if(_S37)
        {
            float _S39 = loadA_0(_S26 + ai_1, kernelContext_5);
            _S38 = _S39;
        }
        else
        {
            _S38 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_1][ar_1] = _S38;
        uint br_1 = e_4 / 64U;
        uint bc_1 = e_4 % 64U;
        uint hk_1 = k0_0 + br_1;
        uint gc_1 = _S25 + bc_1;
        uint bi_1;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_1 = gc_1 * pr_0->ldb_0 + hk_1;
        }
        else
        {
            bi_1 = hk_1 * pr_0->ldb_0 + gc_1;
        }
        bool _S40;
        if(hk_1 < _S28)
        {
            _S40 = gc_1 < (pr_0->n_0);
        }
        else
        {
            _S40 = false;
        }
        float _S41;
        if(_S40)
        {
            float _S42 = loadB_0(_S27 + bi_1, kernelContext_5);
            _S41 = _S42;
        }
        else
        {
            _S41 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_1][bc_1] = _S41;
        uint e_5 = _S29 + 2U;
        uint ar_2 = e_5 / 16U;
        uint ak_2 = e_5 % 16U;
        uint gr_2 = _S24 + ar_2;
        uint gk_2 = k0_0 + ak_2;
        uint ai_2;
        if((kernelContext_5->p_0->transA_0) != 0U)
        {
            ai_2 = gk_2 * pr_0->lda_0 + gr_2;
        }
        else
        {
            ai_2 = gr_2 * pr_0->lda_0 + gk_2;
        }
        bool _S43;
        if(gr_2 < _S30)
        {
            _S43 = gk_2 < _S28;
        }
        else
        {
            _S43 = false;
        }
        float _S44;
        if(_S43)
        {
            float _S45 = loadA_0(_S26 + ai_2, kernelContext_5);
            _S44 = _S45;
        }
        else
        {
            _S44 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_2][ar_2] = _S44;
        uint br_2 = e_5 / 64U;
        uint bc_2 = e_5 % 64U;
        uint hk_2 = k0_0 + br_2;
        uint gc_2 = _S25 + bc_2;
        uint bi_2;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_2 = gc_2 * pr_0->ldb_0 + hk_2;
        }
        else
        {
            bi_2 = hk_2 * pr_0->ldb_0 + gc_2;
        }
        bool _S46;
        if(hk_2 < _S28)
        {
            _S46 = gc_2 < (pr_0->n_0);
        }
        else
        {
            _S46 = false;
        }
        float _S47;
        if(_S46)
        {
            float _S48 = loadB_0(_S27 + bi_2, kernelContext_5);
            _S47 = _S48;
        }
        else
        {
            _S47 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_2][bc_2] = _S47;
        uint e_6 = _S29 + 3U;
        uint ar_3 = e_6 / 16U;
        uint ak_3 = e_6 % 16U;
        uint gr_3 = _S24 + ar_3;
        uint gk_3 = k0_0 + ak_3;
        uint ai_3;
        if((kernelContext_5->p_0->transA_0) != 0U)
        {
            ai_3 = gk_3 * pr_0->lda_0 + gr_3;
        }
        else
        {
            ai_3 = gr_3 * pr_0->lda_0 + gk_3;
        }
        bool _S49;
        if(gr_3 < _S30)
        {
            _S49 = gk_3 < _S28;
        }
        else
        {
            _S49 = false;
        }
        float _S50;
        if(_S49)
        {
            float _S51 = loadA_0(_S26 + ai_3, kernelContext_5);
            _S50 = _S51;
        }
        else
        {
            _S50 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_3][ar_3] = _S50;
        uint br_3 = e_6 / 64U;
        uint bc_3 = e_6 % 64U;
        uint hk_3 = k0_0 + br_3;
        uint gc_3 = _S25 + bc_3;
        uint bi_3;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_3 = gc_3 * pr_0->ldb_0 + hk_3;
        }
        else
        {
            bi_3 = hk_3 * pr_0->ldb_0 + gc_3;
        }
        bool _S52;
        if(hk_3 < _S28)
        {
            _S52 = gc_3 < (pr_0->n_0);
        }
        else
        {
            _S52 = false;
        }
        float _S53;
        if(_S52)
        {
            float _S54 = loadB_0(_S27 + bi_3, kernelContext_5);
            _S53 = _S54;
        }
        else
        {
            _S53 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_3][bc_3] = _S53;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(4)> av_0;
        float _S55 = (*kernelContext_5->tileA_0)[0U][ty_0];
        av_0[0U] = (*kernelContext_5->tileA_0)[0U][ty_0];
        uint _S56 = ty_0 + 16U;
        float _S57 = (*kernelContext_5->tileA_0)[0U][_S56];
        av_0[1U] = (*kernelContext_5->tileA_0)[0U][_S56];
        uint _S58 = ty_0 + 32U;
        float _S59 = (*kernelContext_5->tileA_0)[0U][_S58];
        av_0[2U] = (*kernelContext_5->tileA_0)[0U][_S58];
        uint _S60 = ty_0 + 48U;
        float _S61 = (*kernelContext_5->tileA_0)[0U][_S60];
        av_0[3U] = (*kernelContext_5->tileA_0)[0U][_S60];
        thread array<float, int(4)> bv_0;
        float _S62 = (*kernelContext_5->tileB_0)[0U][tx_0];
        bv_0[0U] = (*kernelContext_5->tileB_0)[0U][tx_0];
        uint _S63 = tx_0 + 16U;
        float _S64 = (*kernelContext_5->tileB_0)[0U][_S63];
        bv_0[1U] = (*kernelContext_5->tileB_0)[0U][_S63];
        uint _S65 = tx_0 + 32U;
        float _S66 = (*kernelContext_5->tileB_0)[0U][_S65];
        bv_0[2U] = (*kernelContext_5->tileB_0)[0U][_S65];
        uint _S67 = tx_0 + 48U;
        float _S68 = (*kernelContext_5->tileB_0)[0U][_S67];
        bv_0[3U] = (*kernelContext_5->tileB_0)[0U][_S67];
        acc_1[0U][0U] = fma(_S55, _S62, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S55, _S64, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S55, _S66, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S55, _S68, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S57, _S62, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S57, _S64, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S57, _S66, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S57, _S68, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S59, _S62, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S59, _S64, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S59, _S66, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S59, _S68, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S61, _S62, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S61, _S64, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S61, _S66, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S61, _S68, acc_1[3U][3U]);
        thread array<float, int(4)> av_1;
        float _S69 = (*kernelContext_5->tileA_0)[1U][ty_0];
        av_1[0U] = (*kernelContext_5->tileA_0)[1U][ty_0];
        float _S70 = (*kernelContext_5->tileA_0)[1U][_S56];
        av_1[1U] = (*kernelContext_5->tileA_0)[1U][_S56];
        float _S71 = (*kernelContext_5->tileA_0)[1U][_S58];
        av_1[2U] = (*kernelContext_5->tileA_0)[1U][_S58];
        float _S72 = (*kernelContext_5->tileA_0)[1U][_S60];
        av_1[3U] = (*kernelContext_5->tileA_0)[1U][_S60];
        thread array<float, int(4)> bv_1;
        float _S73 = (*kernelContext_5->tileB_0)[1U][tx_0];
        bv_1[0U] = (*kernelContext_5->tileB_0)[1U][tx_0];
        float _S74 = (*kernelContext_5->tileB_0)[1U][_S63];
        bv_1[1U] = (*kernelContext_5->tileB_0)[1U][_S63];
        float _S75 = (*kernelContext_5->tileB_0)[1U][_S65];
        bv_1[2U] = (*kernelContext_5->tileB_0)[1U][_S65];
        float _S76 = (*kernelContext_5->tileB_0)[1U][_S67];
        bv_1[3U] = (*kernelContext_5->tileB_0)[1U][_S67];
        acc_1[0U][0U] = fma(_S69, _S73, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S69, _S74, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S69, _S75, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S69, _S76, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S70, _S73, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S70, _S74, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S70, _S75, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S70, _S76, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S71, _S73, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S71, _S74, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S71, _S75, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S71, _S76, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S72, _S73, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S72, _S74, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S72, _S75, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S72, _S76, acc_1[3U][3U]);
        thread array<float, int(4)> av_2;
        float _S77 = (*kernelContext_5->tileA_0)[2U][ty_0];
        av_2[0U] = (*kernelContext_5->tileA_0)[2U][ty_0];
        float _S78 = (*kernelContext_5->tileA_0)[2U][_S56];
        av_2[1U] = (*kernelContext_5->tileA_0)[2U][_S56];
        float _S79 = (*kernelContext_5->tileA_0)[2U][_S58];
        av_2[2U] = (*kernelContext_5->tileA_0)[2U][_S58];
        float _S80 = (*kernelContext_5->tileA_0)[2U][_S60];
        av_2[3U] = (*kernelContext_5->tileA_0)[2U][_S60];
        thread array<float, int(4)> bv_2;
        float _S81 = (*kernelContext_5->tileB_0)[2U][tx_0];
        bv_2[0U] = (*kernelContext_5->tileB_0)[2U][tx_0];
        float _S82 = (*kernelContext_5->tileB_0)[2U][_S63];
        bv_2[1U] = (*kernelContext_5->tileB_0)[2U][_S63];
        float _S83 = (*kernelContext_5->tileB_0)[2U][_S65];
        bv_2[2U] = (*kernelContext_5->tileB_0)[2U][_S65];
        float _S84 = (*kernelContext_5->tileB_0)[2U][_S67];
        bv_2[3U] = (*kernelContext_5->tileB_0)[2U][_S67];
        acc_1[0U][0U] = fma(_S77, _S81, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S77, _S82, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S77, _S83, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S77, _S84, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S78, _S81, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S78, _S82, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S78, _S83, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S78, _S84, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S79, _S81, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S79, _S82, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S79, _S83, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S79, _S84, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S80, _S81, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S80, _S82, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S80, _S83, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S80, _S84, acc_1[3U][3U]);
        thread array<float, int(4)> av_3;
        float _S85 = (*kernelContext_5->tileA_0)[3U][ty_0];
        av_3[0U] = (*kernelContext_5->tileA_0)[3U][ty_0];
        float _S86 = (*kernelContext_5->tileA_0)[3U][_S56];
        av_3[1U] = (*kernelContext_5->tileA_0)[3U][_S56];
        float _S87 = (*kernelContext_5->tileA_0)[3U][_S58];
        av_3[2U] = (*kernelContext_5->tileA_0)[3U][_S58];
        float _S88 = (*kernelContext_5->tileA_0)[3U][_S60];
        av_3[3U] = (*kernelContext_5->tileA_0)[3U][_S60];
        thread array<float, int(4)> bv_3;
        float _S89 = (*kernelContext_5->tileB_0)[3U][tx_0];
        bv_3[0U] = (*kernelContext_5->tileB_0)[3U][tx_0];
        float _S90 = (*kernelContext_5->tileB_0)[3U][_S63];
        bv_3[1U] = (*kernelContext_5->tileB_0)[3U][_S63];
        float _S91 = (*kernelContext_5->tileB_0)[3U][_S65];
        bv_3[2U] = (*kernelContext_5->tileB_0)[3U][_S65];
        float _S92 = (*kernelContext_5->tileB_0)[3U][_S67];
        bv_3[3U] = (*kernelContext_5->tileB_0)[3U][_S67];
        acc_1[0U][0U] = fma(_S85, _S89, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S85, _S90, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S85, _S91, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S85, _S92, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S86, _S89, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S86, _S90, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S86, _S91, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S86, _S92, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S87, _S89, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S87, _S90, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S87, _S91, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S87, _S92, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S88, _S89, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S88, _S90, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S88, _S91, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S88, _S92, acc_1[3U][3U]);
        thread array<float, int(4)> av_4;
        float _S93 = (*kernelContext_5->tileA_0)[4U][ty_0];
        av_4[0U] = (*kernelContext_5->tileA_0)[4U][ty_0];
        float _S94 = (*kernelContext_5->tileA_0)[4U][_S56];
        av_4[1U] = (*kernelContext_5->tileA_0)[4U][_S56];
        float _S95 = (*kernelContext_5->tileA_0)[4U][_S58];
        av_4[2U] = (*kernelContext_5->tileA_0)[4U][_S58];
        float _S96 = (*kernelContext_5->tileA_0)[4U][_S60];
        av_4[3U] = (*kernelContext_5->tileA_0)[4U][_S60];
        thread array<float, int(4)> bv_4;
        float _S97 = (*kernelContext_5->tileB_0)[4U][tx_0];
        bv_4[0U] = (*kernelContext_5->tileB_0)[4U][tx_0];
        float _S98 = (*kernelContext_5->tileB_0)[4U][_S63];
        bv_4[1U] = (*kernelContext_5->tileB_0)[4U][_S63];
        float _S99 = (*kernelContext_5->tileB_0)[4U][_S65];
        bv_4[2U] = (*kernelContext_5->tileB_0)[4U][_S65];
        float _S100 = (*kernelContext_5->tileB_0)[4U][_S67];
        bv_4[3U] = (*kernelContext_5->tileB_0)[4U][_S67];
        acc_1[0U][0U] = fma(_S93, _S97, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S93, _S98, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S93, _S99, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S93, _S100, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S94, _S97, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S94, _S98, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S94, _S99, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S94, _S100, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S95, _S97, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S95, _S98, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S95, _S99, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S95, _S100, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S96, _S97, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S96, _S98, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S96, _S99, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S96, _S100, acc_1[3U][3U]);
        thread array<float, int(4)> av_5;
        float _S101 = (*kernelContext_5->tileA_0)[5U][ty_0];
        av_5[0U] = (*kernelContext_5->tileA_0)[5U][ty_0];
        float _S102 = (*kernelContext_5->tileA_0)[5U][_S56];
        av_5[1U] = (*kernelContext_5->tileA_0)[5U][_S56];
        float _S103 = (*kernelContext_5->tileA_0)[5U][_S58];
        av_5[2U] = (*kernelContext_5->tileA_0)[5U][_S58];
        float _S104 = (*kernelContext_5->tileA_0)[5U][_S60];
        av_5[3U] = (*kernelContext_5->tileA_0)[5U][_S60];
        thread array<float, int(4)> bv_5;
        float _S105 = (*kernelContext_5->tileB_0)[5U][tx_0];
        bv_5[0U] = (*kernelContext_5->tileB_0)[5U][tx_0];
        float _S106 = (*kernelContext_5->tileB_0)[5U][_S63];
        bv_5[1U] = (*kernelContext_5->tileB_0)[5U][_S63];
        float _S107 = (*kernelContext_5->tileB_0)[5U][_S65];
        bv_5[2U] = (*kernelContext_5->tileB_0)[5U][_S65];
        float _S108 = (*kernelContext_5->tileB_0)[5U][_S67];
        bv_5[3U] = (*kernelContext_5->tileB_0)[5U][_S67];
        acc_1[0U][0U] = fma(_S101, _S105, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S101, _S106, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S101, _S107, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S101, _S108, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S102, _S105, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S102, _S106, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S102, _S107, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S102, _S108, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S103, _S105, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S103, _S106, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S103, _S107, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S103, _S108, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S104, _S105, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S104, _S106, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S104, _S107, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S104, _S108, acc_1[3U][3U]);
        thread array<float, int(4)> av_6;
        float _S109 = (*kernelContext_5->tileA_0)[6U][ty_0];
        av_6[0U] = (*kernelContext_5->tileA_0)[6U][ty_0];
        float _S110 = (*kernelContext_5->tileA_0)[6U][_S56];
        av_6[1U] = (*kernelContext_5->tileA_0)[6U][_S56];
        float _S111 = (*kernelContext_5->tileA_0)[6U][_S58];
        av_6[2U] = (*kernelContext_5->tileA_0)[6U][_S58];
        float _S112 = (*kernelContext_5->tileA_0)[6U][_S60];
        av_6[3U] = (*kernelContext_5->tileA_0)[6U][_S60];
        thread array<float, int(4)> bv_6;
        float _S113 = (*kernelContext_5->tileB_0)[6U][tx_0];
        bv_6[0U] = (*kernelContext_5->tileB_0)[6U][tx_0];
        float _S114 = (*kernelContext_5->tileB_0)[6U][_S63];
        bv_6[1U] = (*kernelContext_5->tileB_0)[6U][_S63];
        float _S115 = (*kernelContext_5->tileB_0)[6U][_S65];
        bv_6[2U] = (*kernelContext_5->tileB_0)[6U][_S65];
        float _S116 = (*kernelContext_5->tileB_0)[6U][_S67];
        bv_6[3U] = (*kernelContext_5->tileB_0)[6U][_S67];
        acc_1[0U][0U] = fma(_S109, _S113, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S109, _S114, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S109, _S115, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S109, _S116, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S110, _S113, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S110, _S114, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S110, _S115, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S110, _S116, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S111, _S113, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S111, _S114, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S111, _S115, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S111, _S116, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S112, _S113, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S112, _S114, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S112, _S115, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S112, _S116, acc_1[3U][3U]);
        thread array<float, int(4)> av_7;
        float _S117 = (*kernelContext_5->tileA_0)[7U][ty_0];
        av_7[0U] = (*kernelContext_5->tileA_0)[7U][ty_0];
        float _S118 = (*kernelContext_5->tileA_0)[7U][_S56];
        av_7[1U] = (*kernelContext_5->tileA_0)[7U][_S56];
        float _S119 = (*kernelContext_5->tileA_0)[7U][_S58];
        av_7[2U] = (*kernelContext_5->tileA_0)[7U][_S58];
        float _S120 = (*kernelContext_5->tileA_0)[7U][_S60];
        av_7[3U] = (*kernelContext_5->tileA_0)[7U][_S60];
        thread array<float, int(4)> bv_7;
        float _S121 = (*kernelContext_5->tileB_0)[7U][tx_0];
        bv_7[0U] = (*kernelContext_5->tileB_0)[7U][tx_0];
        float _S122 = (*kernelContext_5->tileB_0)[7U][_S63];
        bv_7[1U] = (*kernelContext_5->tileB_0)[7U][_S63];
        float _S123 = (*kernelContext_5->tileB_0)[7U][_S65];
        bv_7[2U] = (*kernelContext_5->tileB_0)[7U][_S65];
        float _S124 = (*kernelContext_5->tileB_0)[7U][_S67];
        bv_7[3U] = (*kernelContext_5->tileB_0)[7U][_S67];
        acc_1[0U][0U] = fma(_S117, _S121, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S117, _S122, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S117, _S123, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S117, _S124, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S118, _S121, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S118, _S122, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S118, _S123, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S118, _S124, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S119, _S121, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S119, _S122, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S119, _S123, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S119, _S124, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S120, _S121, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S120, _S122, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S120, _S123, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S120, _S124, acc_1[3U][3U]);
        thread array<float, int(4)> av_8;
        float _S125 = (*kernelContext_5->tileA_0)[8U][ty_0];
        av_8[0U] = (*kernelContext_5->tileA_0)[8U][ty_0];
        float _S126 = (*kernelContext_5->tileA_0)[8U][_S56];
        av_8[1U] = (*kernelContext_5->tileA_0)[8U][_S56];
        float _S127 = (*kernelContext_5->tileA_0)[8U][_S58];
        av_8[2U] = (*kernelContext_5->tileA_0)[8U][_S58];
        float _S128 = (*kernelContext_5->tileA_0)[8U][_S60];
        av_8[3U] = (*kernelContext_5->tileA_0)[8U][_S60];
        thread array<float, int(4)> bv_8;
        float _S129 = (*kernelContext_5->tileB_0)[8U][tx_0];
        bv_8[0U] = (*kernelContext_5->tileB_0)[8U][tx_0];
        float _S130 = (*kernelContext_5->tileB_0)[8U][_S63];
        bv_8[1U] = (*kernelContext_5->tileB_0)[8U][_S63];
        float _S131 = (*kernelContext_5->tileB_0)[8U][_S65];
        bv_8[2U] = (*kernelContext_5->tileB_0)[8U][_S65];
        float _S132 = (*kernelContext_5->tileB_0)[8U][_S67];
        bv_8[3U] = (*kernelContext_5->tileB_0)[8U][_S67];
        acc_1[0U][0U] = fma(_S125, _S129, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S125, _S130, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S125, _S131, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S125, _S132, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S126, _S129, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S126, _S130, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S126, _S131, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S126, _S132, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S127, _S129, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S127, _S130, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S127, _S131, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S127, _S132, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S128, _S129, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S128, _S130, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S128, _S131, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S128, _S132, acc_1[3U][3U]);
        thread array<float, int(4)> av_9;
        float _S133 = (*kernelContext_5->tileA_0)[9U][ty_0];
        av_9[0U] = (*kernelContext_5->tileA_0)[9U][ty_0];
        float _S134 = (*kernelContext_5->tileA_0)[9U][_S56];
        av_9[1U] = (*kernelContext_5->tileA_0)[9U][_S56];
        float _S135 = (*kernelContext_5->tileA_0)[9U][_S58];
        av_9[2U] = (*kernelContext_5->tileA_0)[9U][_S58];
        float _S136 = (*kernelContext_5->tileA_0)[9U][_S60];
        av_9[3U] = (*kernelContext_5->tileA_0)[9U][_S60];
        thread array<float, int(4)> bv_9;
        float _S137 = (*kernelContext_5->tileB_0)[9U][tx_0];
        bv_9[0U] = (*kernelContext_5->tileB_0)[9U][tx_0];
        float _S138 = (*kernelContext_5->tileB_0)[9U][_S63];
        bv_9[1U] = (*kernelContext_5->tileB_0)[9U][_S63];
        float _S139 = (*kernelContext_5->tileB_0)[9U][_S65];
        bv_9[2U] = (*kernelContext_5->tileB_0)[9U][_S65];
        float _S140 = (*kernelContext_5->tileB_0)[9U][_S67];
        bv_9[3U] = (*kernelContext_5->tileB_0)[9U][_S67];
        acc_1[0U][0U] = fma(_S133, _S137, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S133, _S138, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S133, _S139, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S133, _S140, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S134, _S137, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S134, _S138, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S134, _S139, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S134, _S140, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S135, _S137, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S135, _S138, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S135, _S139, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S135, _S140, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S136, _S137, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S136, _S138, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S136, _S139, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S136, _S140, acc_1[3U][3U]);
        thread array<float, int(4)> av_10;
        float _S141 = (*kernelContext_5->tileA_0)[10U][ty_0];
        av_10[0U] = (*kernelContext_5->tileA_0)[10U][ty_0];
        float _S142 = (*kernelContext_5->tileA_0)[10U][_S56];
        av_10[1U] = (*kernelContext_5->tileA_0)[10U][_S56];
        float _S143 = (*kernelContext_5->tileA_0)[10U][_S58];
        av_10[2U] = (*kernelContext_5->tileA_0)[10U][_S58];
        float _S144 = (*kernelContext_5->tileA_0)[10U][_S60];
        av_10[3U] = (*kernelContext_5->tileA_0)[10U][_S60];
        thread array<float, int(4)> bv_10;
        float _S145 = (*kernelContext_5->tileB_0)[10U][tx_0];
        bv_10[0U] = (*kernelContext_5->tileB_0)[10U][tx_0];
        float _S146 = (*kernelContext_5->tileB_0)[10U][_S63];
        bv_10[1U] = (*kernelContext_5->tileB_0)[10U][_S63];
        float _S147 = (*kernelContext_5->tileB_0)[10U][_S65];
        bv_10[2U] = (*kernelContext_5->tileB_0)[10U][_S65];
        float _S148 = (*kernelContext_5->tileB_0)[10U][_S67];
        bv_10[3U] = (*kernelContext_5->tileB_0)[10U][_S67];
        acc_1[0U][0U] = fma(_S141, _S145, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S141, _S146, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S141, _S147, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S141, _S148, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S142, _S145, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S142, _S146, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S142, _S147, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S142, _S148, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S143, _S145, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S143, _S146, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S143, _S147, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S143, _S148, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S144, _S145, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S144, _S146, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S144, _S147, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S144, _S148, acc_1[3U][3U]);
        thread array<float, int(4)> av_11;
        float _S149 = (*kernelContext_5->tileA_0)[11U][ty_0];
        av_11[0U] = (*kernelContext_5->tileA_0)[11U][ty_0];
        float _S150 = (*kernelContext_5->tileA_0)[11U][_S56];
        av_11[1U] = (*kernelContext_5->tileA_0)[11U][_S56];
        float _S151 = (*kernelContext_5->tileA_0)[11U][_S58];
        av_11[2U] = (*kernelContext_5->tileA_0)[11U][_S58];
        float _S152 = (*kernelContext_5->tileA_0)[11U][_S60];
        av_11[3U] = (*kernelContext_5->tileA_0)[11U][_S60];
        thread array<float, int(4)> bv_11;
        float _S153 = (*kernelContext_5->tileB_0)[11U][tx_0];
        bv_11[0U] = (*kernelContext_5->tileB_0)[11U][tx_0];
        float _S154 = (*kernelContext_5->tileB_0)[11U][_S63];
        bv_11[1U] = (*kernelContext_5->tileB_0)[11U][_S63];
        float _S155 = (*kernelContext_5->tileB_0)[11U][_S65];
        bv_11[2U] = (*kernelContext_5->tileB_0)[11U][_S65];
        float _S156 = (*kernelContext_5->tileB_0)[11U][_S67];
        bv_11[3U] = (*kernelContext_5->tileB_0)[11U][_S67];
        acc_1[0U][0U] = fma(_S149, _S153, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S149, _S154, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S149, _S155, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S149, _S156, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S150, _S153, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S150, _S154, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S150, _S155, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S150, _S156, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S151, _S153, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S151, _S154, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S151, _S155, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S151, _S156, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S152, _S153, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S152, _S154, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S152, _S155, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S152, _S156, acc_1[3U][3U]);
        thread array<float, int(4)> av_12;
        float _S157 = (*kernelContext_5->tileA_0)[12U][ty_0];
        av_12[0U] = (*kernelContext_5->tileA_0)[12U][ty_0];
        float _S158 = (*kernelContext_5->tileA_0)[12U][_S56];
        av_12[1U] = (*kernelContext_5->tileA_0)[12U][_S56];
        float _S159 = (*kernelContext_5->tileA_0)[12U][_S58];
        av_12[2U] = (*kernelContext_5->tileA_0)[12U][_S58];
        float _S160 = (*kernelContext_5->tileA_0)[12U][_S60];
        av_12[3U] = (*kernelContext_5->tileA_0)[12U][_S60];
        thread array<float, int(4)> bv_12;
        float _S161 = (*kernelContext_5->tileB_0)[12U][tx_0];
        bv_12[0U] = (*kernelContext_5->tileB_0)[12U][tx_0];
        float _S162 = (*kernelContext_5->tileB_0)[12U][_S63];
        bv_12[1U] = (*kernelContext_5->tileB_0)[12U][_S63];
        float _S163 = (*kernelContext_5->tileB_0)[12U][_S65];
        bv_12[2U] = (*kernelContext_5->tileB_0)[12U][_S65];
        float _S164 = (*kernelContext_5->tileB_0)[12U][_S67];
        bv_12[3U] = (*kernelContext_5->tileB_0)[12U][_S67];
        acc_1[0U][0U] = fma(_S157, _S161, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S157, _S162, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S157, _S163, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S157, _S164, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S158, _S161, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S158, _S162, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S158, _S163, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S158, _S164, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S159, _S161, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S159, _S162, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S159, _S163, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S159, _S164, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S160, _S161, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S160, _S162, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S160, _S163, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S160, _S164, acc_1[3U][3U]);
        thread array<float, int(4)> av_13;
        float _S165 = (*kernelContext_5->tileA_0)[13U][ty_0];
        av_13[0U] = (*kernelContext_5->tileA_0)[13U][ty_0];
        float _S166 = (*kernelContext_5->tileA_0)[13U][_S56];
        av_13[1U] = (*kernelContext_5->tileA_0)[13U][_S56];
        float _S167 = (*kernelContext_5->tileA_0)[13U][_S58];
        av_13[2U] = (*kernelContext_5->tileA_0)[13U][_S58];
        float _S168 = (*kernelContext_5->tileA_0)[13U][_S60];
        av_13[3U] = (*kernelContext_5->tileA_0)[13U][_S60];
        thread array<float, int(4)> bv_13;
        float _S169 = (*kernelContext_5->tileB_0)[13U][tx_0];
        bv_13[0U] = (*kernelContext_5->tileB_0)[13U][tx_0];
        float _S170 = (*kernelContext_5->tileB_0)[13U][_S63];
        bv_13[1U] = (*kernelContext_5->tileB_0)[13U][_S63];
        float _S171 = (*kernelContext_5->tileB_0)[13U][_S65];
        bv_13[2U] = (*kernelContext_5->tileB_0)[13U][_S65];
        float _S172 = (*kernelContext_5->tileB_0)[13U][_S67];
        bv_13[3U] = (*kernelContext_5->tileB_0)[13U][_S67];
        acc_1[0U][0U] = fma(_S165, _S169, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S165, _S170, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S165, _S171, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S165, _S172, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S166, _S169, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S166, _S170, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S166, _S171, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S166, _S172, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S167, _S169, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S167, _S170, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S167, _S171, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S167, _S172, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S168, _S169, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S168, _S170, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S168, _S171, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S168, _S172, acc_1[3U][3U]);
        thread array<float, int(4)> av_14;
        float _S173 = (*kernelContext_5->tileA_0)[14U][ty_0];
        av_14[0U] = (*kernelContext_5->tileA_0)[14U][ty_0];
        float _S174 = (*kernelContext_5->tileA_0)[14U][_S56];
        av_14[1U] = (*kernelContext_5->tileA_0)[14U][_S56];
        float _S175 = (*kernelContext_5->tileA_0)[14U][_S58];
        av_14[2U] = (*kernelContext_5->tileA_0)[14U][_S58];
        float _S176 = (*kernelContext_5->tileA_0)[14U][_S60];
        av_14[3U] = (*kernelContext_5->tileA_0)[14U][_S60];
        thread array<float, int(4)> bv_14;
        float _S177 = (*kernelContext_5->tileB_0)[14U][tx_0];
        bv_14[0U] = (*kernelContext_5->tileB_0)[14U][tx_0];
        float _S178 = (*kernelContext_5->tileB_0)[14U][_S63];
        bv_14[1U] = (*kernelContext_5->tileB_0)[14U][_S63];
        float _S179 = (*kernelContext_5->tileB_0)[14U][_S65];
        bv_14[2U] = (*kernelContext_5->tileB_0)[14U][_S65];
        float _S180 = (*kernelContext_5->tileB_0)[14U][_S67];
        bv_14[3U] = (*kernelContext_5->tileB_0)[14U][_S67];
        acc_1[0U][0U] = fma(_S173, _S177, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S173, _S178, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S173, _S179, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S173, _S180, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S174, _S177, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S174, _S178, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S174, _S179, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S174, _S180, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S175, _S177, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S175, _S178, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S175, _S179, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S175, _S180, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S176, _S177, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S176, _S178, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S176, _S179, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S176, _S180, acc_1[3U][3U]);
        thread array<float, int(4)> av_15;
        float _S181 = (*kernelContext_5->tileA_0)[15U][ty_0];
        av_15[0U] = (*kernelContext_5->tileA_0)[15U][ty_0];
        float _S182 = (*kernelContext_5->tileA_0)[15U][_S56];
        av_15[1U] = (*kernelContext_5->tileA_0)[15U][_S56];
        float _S183 = (*kernelContext_5->tileA_0)[15U][_S58];
        av_15[2U] = (*kernelContext_5->tileA_0)[15U][_S58];
        float _S184 = (*kernelContext_5->tileA_0)[15U][_S60];
        av_15[3U] = (*kernelContext_5->tileA_0)[15U][_S60];
        thread array<float, int(4)> bv_15;
        float _S185 = (*kernelContext_5->tileB_0)[15U][tx_0];
        bv_15[0U] = (*kernelContext_5->tileB_0)[15U][tx_0];
        float _S186 = (*kernelContext_5->tileB_0)[15U][_S63];
        bv_15[1U] = (*kernelContext_5->tileB_0)[15U][_S63];
        float _S187 = (*kernelContext_5->tileB_0)[15U][_S65];
        bv_15[2U] = (*kernelContext_5->tileB_0)[15U][_S65];
        float _S188 = (*kernelContext_5->tileB_0)[15U][_S67];
        bv_15[3U] = (*kernelContext_5->tileB_0)[15U][_S67];
        acc_1[0U][0U] = fma(_S181, _S185, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S181, _S186, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S181, _S187, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S181, _S188, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S182, _S185, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S182, _S186, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S182, _S187, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S182, _S188, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S183, _S185, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S183, _S186, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S183, _S187, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S183, _S188, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S184, _S185, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S184, _S186, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S184, _S187, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S184, _S188, acc_1[3U][3U]);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        k0_0 = k0_0 + 16U;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint _S189 = _S24 + ty_0;
                _S13 = _S189;
                _S14 = pr_0->m_0;
                if(_S189 >= (pr_0->m_0))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S190 = _S25 + tx_0;
                            _S15 = _S190;
                            _S16 = pr_0->n_0;
                            if(_S190 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S189, _S190, acc_1[0U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_0 = _S15 + 16U;
                            if(col_0 >= _S16)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S189, col_0, acc_1[0U][1U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_1 = _S15 + 32U;
                            if(col_1 >= _S16)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S189, col_1, acc_1[0U][2U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_2 = _S15 + 48U;
                            if(col_2 >= _S16)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S189, col_2, acc_1[0U][3U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    break;
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint r_3 = _S13 + 16U;
                if(r_3 >= _S14)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S191 = _S25 + tx_0;
                            _S17 = _S191;
                            _S18 = pr_0->n_0;
                            if(_S191 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, _S191, acc_1[1U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_3 = _S17 + 16U;
                            if(col_3 >= _S18)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_3, acc_1[1U][1U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_4 = _S17 + 32U;
                            if(col_4 >= _S18)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_4, acc_1[1U][2U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_5 = _S17 + 48U;
                            if(col_5 >= _S18)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_5, acc_1[1U][3U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    break;
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint r_4 = _S13 + 32U;
                if(r_4 >= _S14)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S192 = _S25 + tx_0;
                            _S19 = _S192;
                            _S20 = pr_0->n_0;
                            if(_S192 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, _S192, acc_1[2U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_6 = _S19 + 16U;
                            if(col_6 >= _S20)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_6, acc_1[2U][1U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_7 = _S19 + 32U;
                            if(col_7 >= _S20)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_7, acc_1[2U][2U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_8 = _S19 + 48U;
                            if(col_8 >= _S20)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_8, acc_1[2U][3U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    break;
                }
                break;
            }
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint r_5 = _S13 + 48U;
                if(r_5 >= _S14)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S193 = _S25 + tx_0;
                            _S21 = _S193;
                            _S22 = pr_0->n_0;
                            if(_S193 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, _S193, acc_1[3U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_9 = _S21 + 16U;
                            if(col_9 >= _S22)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_9, acc_1[3U][1U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_10 = _S21 + 32U;
                            if(col_10 >= _S22)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_10, acc_1[3U][2U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_11 = _S21 + 48U;
                            if(col_11 >= _S22)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_11, acc_1[3U][3U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    break;
                }
                break;
            }
            break;
        }
        break;
    }
    return;
}

[[kernel]] void gemm_bf16_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_1 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], uint device* a_4 [[buffer(0)]], uint device* b_4 [[buffer(1)]], half device* c_2 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_6;
    (&kernelContext_6)->p_0 = p_1;
    (&kernelContext_6)->a_0 = a_4;
    (&kernelContext_6)->b_0 = b_4;
    (&kernelContext_6)->c_0 = c_2;
    (&kernelContext_6)->epBias_0 = epBias_1;
    (&kernelContext_6)->epGate_0 = epGate_1;
    (&kernelContext_6)->epResidual_0 = epResidual_1;
    threadgroup array<array<float, int(64)>, int(16)> tileA_1;
    (&kernelContext_6)->tileA_0 = &tileA_1;
    threadgroup array<array<float, int(64)>, int(16)> tileB_1;
    (&kernelContext_6)->tileB_0 = &tileB_1;
    GemmProblem_0 _S194 = gemmBatchProblem_0(group_0.z, &kernelContext_6);
    uint2 _S195 = group_0.xy;
    thread GemmProblem_0 _S196 = _S194;
    gemmTile_0(&_S196, _S195, local_1, &kernelContext_6);
    return;
}

