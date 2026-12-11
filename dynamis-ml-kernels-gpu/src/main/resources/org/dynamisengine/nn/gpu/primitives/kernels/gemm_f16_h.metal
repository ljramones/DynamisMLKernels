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
    half device* a_0;
    half device* b_0;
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

float loadA_0(uint e_0, KernelContext_0 thread* kernelContext_1)
{
    return float(*(kernelContext_1->a_0+e_0));
}

float loadB_0(uint e_1, KernelContext_0 thread* kernelContext_2)
{
    return float(*(kernelContext_2->b_0+e_1));
}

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
    bool _S3;
    if(a_1 == 0.0)
    {
        _S3 = b_1 == 0.0;
    }
    else
    {
        _S3 = false;
    }
    if(_S3)
    {
        return (as_type<float>(((as_type<uint>((a_1))) & (as_type<uint>((b_1))))));
    }
    float _S4;
    if(a_1 > b_1)
    {
        _S4 = a_1;
    }
    else
    {
        _S4 = b_1;
    }
    return _S4;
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
    bool _S5;
    if(a_2 == 0.0)
    {
        _S5 = b_2 == 0.0;
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        _S5 = (as_type<uint>((b_2))) == 2147483648U;
    }
    else
    {
        _S5 = false;
    }
    if(_S5)
    {
        return b_2;
    }
    float _S6;
    if(a_2 <= b_2)
    {
        _S6 = a_2;
    }
    else
    {
        _S6 = b_2;
    }
    return _S6;
}

float jmax_0(float a_3, float b_3)
{
    if(a_3 != a_3)
    {
        return a_3;
    }
    bool _S7;
    if(a_3 == 0.0)
    {
        _S7 = b_3 == 0.0;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        _S7 = (as_type<uint>((a_3))) == 2147483648U;
    }
    else
    {
        _S7 = false;
    }
    if(_S7)
    {
        return b_3;
    }
    float _S8;
    if(a_3 >= b_3)
    {
        _S8 = a_3;
    }
    else
    {
        _S8 = b_3;
    }
    return _S8;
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
    float e_2 = reproducibleExpm1_0(2.0 * jmin_0(jabs_0(x_4), 9.10000038146972656));
    return jcopySign_0(e_2 / (e_2 + 2.0), x_4);
}

float reproducibleSigmoid_0(float x_5)
{
    return 1.0 / (1.0 + reproducibleExp_0(- x_5));
}

float gemmEpilogue_0(float r_1, uint i_0, uint j_0, uint idx_0, uint biasBase_0, KernelContext_0 thread* kernelContext_3)
{
    float _S9;
    if((kernelContext_3->p_0->bias_0) == 1U)
    {
        _S9 = r_1 + float(*(kernelContext_3->epBias_0+(biasBase_0 + j_0)));
    }
    else
    {
        if((kernelContext_3->p_0->bias_0) == 2U)
        {
            _S9 = r_1 + float(*(kernelContext_3->epBias_0+(biasBase_0 + i_0)));
        }
        else
        {
            _S9 = r_1;
        }
    }
    if((kernelContext_3->p_0->act_0) == 1U)
    {
        _S9 = dg_max_0(_S9, 0.0);
    }
    else
    {
        if((kernelContext_3->p_0->act_0) == 2U)
        {
            float u_0 = 0.79788458347320557 * (_S9 + 0.04471499845385551 * _S9 * _S9 * _S9);
            float t_0;
            if(REPRODUCIBLE_MATH_0 != 0U)
            {
                t_0 = reproducibleTanh_0(u_0);
            }
            else
            {
                t_0 = 1.0 - 2.0 / (exp(2.0 * u_0) + 1.0);
            }
            _S9 = 0.5 * _S9 * (1.0 + t_0);
        }
        else
        {
            if((kernelContext_3->p_0->act_0) == 3U)
            {
                if(REPRODUCIBLE_MATH_0 != 0U)
                {
                    _S9 = _S9 * reproducibleSigmoid_0(_S9);
                }
                else
                {
                    _S9 = _S9 / (1.0 + exp(- _S9));
                }
            }
        }
    }
    if((kernelContext_3->p_0->gated_0) != 0U)
    {
        _S9 = _S9 * float(*(kernelContext_3->epGate_0+idx_0));
    }
    if((kernelContext_3->p_0->residual_0) != 0U)
    {
        _S9 = _S9 + float(*(kernelContext_3->epResidual_0+idx_0));
    }
    return _S9;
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
    half device* _S10 = kernelContext_4->c_0+idx_1;
    float _S11 = gemmEpilogue_0(r_2, i_1, j_1, idx_1, q_1->baseBias_0, kernelContext_4);
    *_S10 = half(_S11);
    return;
}

void gemmTile_0(const GemmProblem_0 thread* pr_0, uint2 tile_0, uint3 local_0, KernelContext_0 thread* kernelContext_5)
{
    uint _S12;
    uint _S13;
    uint _S14;
    uint _S15;
    uint _S16;
    uint _S17;
    uint _S18;
    uint _S19;
    uint _S20;
    uint _S21;
    uint tx_0 = local_0.x;
    uint ty_0 = local_0.y;
    uint _S22 = ty_0 * 16U + tx_0;
    uint _S23 = tile_0.y * 64U;
    uint _S24 = tile_0.x * 64U;
    uint _S25 = pr_0->baseA_0;
    uint _S26 = pr_0->baseB_0;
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
        uint _S27 = pr_0->k_0;
        if(k0_0 < (pr_0->k_0))
        {
        }
        else
        {
            break;
        }
        uint _S28 = _S22 * 4U;
        uint ar_0 = _S28 / 16U;
        uint ak_0 = _S28 % 16U;
        uint gr_0 = _S23 + ar_0;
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
        uint _S29 = pr_0->m_0;
        bool _S30;
        if(gr_0 < (pr_0->m_0))
        {
            _S30 = gk_0 < _S27;
        }
        else
        {
            _S30 = false;
        }
        float _S31;
        if(_S30)
        {
            float _S32 = loadA_0(_S25 + ai_0, kernelContext_5);
            _S31 = _S32;
        }
        else
        {
            _S31 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_0][ar_0] = _S31;
        uint br_0 = _S28 / 64U;
        uint bc_0 = _S28 % 64U;
        uint hk_0 = k0_0 + br_0;
        uint gc_0 = _S24 + bc_0;
        uint bi_0;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_0 = gc_0 * pr_0->ldb_0 + hk_0;
        }
        else
        {
            bi_0 = hk_0 * pr_0->ldb_0 + gc_0;
        }
        bool _S33;
        if(hk_0 < _S27)
        {
            _S33 = gc_0 < (pr_0->n_0);
        }
        else
        {
            _S33 = false;
        }
        float _S34;
        if(_S33)
        {
            float _S35 = loadB_0(_S26 + bi_0, kernelContext_5);
            _S34 = _S35;
        }
        else
        {
            _S34 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_0][bc_0] = _S34;
        uint e_3 = _S28 + 1U;
        uint ar_1 = e_3 / 16U;
        uint ak_1 = e_3 % 16U;
        uint gr_1 = _S23 + ar_1;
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
        bool _S36;
        if(gr_1 < _S29)
        {
            _S36 = gk_1 < _S27;
        }
        else
        {
            _S36 = false;
        }
        float _S37;
        if(_S36)
        {
            float _S38 = loadA_0(_S25 + ai_1, kernelContext_5);
            _S37 = _S38;
        }
        else
        {
            _S37 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_1][ar_1] = _S37;
        uint br_1 = e_3 / 64U;
        uint bc_1 = e_3 % 64U;
        uint hk_1 = k0_0 + br_1;
        uint gc_1 = _S24 + bc_1;
        uint bi_1;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_1 = gc_1 * pr_0->ldb_0 + hk_1;
        }
        else
        {
            bi_1 = hk_1 * pr_0->ldb_0 + gc_1;
        }
        bool _S39;
        if(hk_1 < _S27)
        {
            _S39 = gc_1 < (pr_0->n_0);
        }
        else
        {
            _S39 = false;
        }
        float _S40;
        if(_S39)
        {
            float _S41 = loadB_0(_S26 + bi_1, kernelContext_5);
            _S40 = _S41;
        }
        else
        {
            _S40 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_1][bc_1] = _S40;
        uint e_4 = _S28 + 2U;
        uint ar_2 = e_4 / 16U;
        uint ak_2 = e_4 % 16U;
        uint gr_2 = _S23 + ar_2;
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
        bool _S42;
        if(gr_2 < _S29)
        {
            _S42 = gk_2 < _S27;
        }
        else
        {
            _S42 = false;
        }
        float _S43;
        if(_S42)
        {
            float _S44 = loadA_0(_S25 + ai_2, kernelContext_5);
            _S43 = _S44;
        }
        else
        {
            _S43 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_2][ar_2] = _S43;
        uint br_2 = e_4 / 64U;
        uint bc_2 = e_4 % 64U;
        uint hk_2 = k0_0 + br_2;
        uint gc_2 = _S24 + bc_2;
        uint bi_2;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_2 = gc_2 * pr_0->ldb_0 + hk_2;
        }
        else
        {
            bi_2 = hk_2 * pr_0->ldb_0 + gc_2;
        }
        bool _S45;
        if(hk_2 < _S27)
        {
            _S45 = gc_2 < (pr_0->n_0);
        }
        else
        {
            _S45 = false;
        }
        float _S46;
        if(_S45)
        {
            float _S47 = loadB_0(_S26 + bi_2, kernelContext_5);
            _S46 = _S47;
        }
        else
        {
            _S46 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_2][bc_2] = _S46;
        uint e_5 = _S28 + 3U;
        uint ar_3 = e_5 / 16U;
        uint ak_3 = e_5 % 16U;
        uint gr_3 = _S23 + ar_3;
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
        bool _S48;
        if(gr_3 < _S29)
        {
            _S48 = gk_3 < _S27;
        }
        else
        {
            _S48 = false;
        }
        float _S49;
        if(_S48)
        {
            float _S50 = loadA_0(_S25 + ai_3, kernelContext_5);
            _S49 = _S50;
        }
        else
        {
            _S49 = 0.0;
        }
        (*kernelContext_5->tileA_0)[ak_3][ar_3] = _S49;
        uint br_3 = e_5 / 64U;
        uint bc_3 = e_5 % 64U;
        uint hk_3 = k0_0 + br_3;
        uint gc_3 = _S24 + bc_3;
        uint bi_3;
        if((kernelContext_5->p_0->transB_0) != 0U)
        {
            bi_3 = gc_3 * pr_0->ldb_0 + hk_3;
        }
        else
        {
            bi_3 = hk_3 * pr_0->ldb_0 + gc_3;
        }
        bool _S51;
        if(hk_3 < _S27)
        {
            _S51 = gc_3 < (pr_0->n_0);
        }
        else
        {
            _S51 = false;
        }
        float _S52;
        if(_S51)
        {
            float _S53 = loadB_0(_S26 + bi_3, kernelContext_5);
            _S52 = _S53;
        }
        else
        {
            _S52 = 0.0;
        }
        (*kernelContext_5->tileB_0)[br_3][bc_3] = _S52;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(4)> av_0;
        float _S54 = (*kernelContext_5->tileA_0)[0U][ty_0];
        av_0[0U] = (*kernelContext_5->tileA_0)[0U][ty_0];
        uint _S55 = ty_0 + 16U;
        float _S56 = (*kernelContext_5->tileA_0)[0U][_S55];
        av_0[1U] = (*kernelContext_5->tileA_0)[0U][_S55];
        uint _S57 = ty_0 + 32U;
        float _S58 = (*kernelContext_5->tileA_0)[0U][_S57];
        av_0[2U] = (*kernelContext_5->tileA_0)[0U][_S57];
        uint _S59 = ty_0 + 48U;
        float _S60 = (*kernelContext_5->tileA_0)[0U][_S59];
        av_0[3U] = (*kernelContext_5->tileA_0)[0U][_S59];
        thread array<float, int(4)> bv_0;
        float _S61 = (*kernelContext_5->tileB_0)[0U][tx_0];
        bv_0[0U] = (*kernelContext_5->tileB_0)[0U][tx_0];
        uint _S62 = tx_0 + 16U;
        float _S63 = (*kernelContext_5->tileB_0)[0U][_S62];
        bv_0[1U] = (*kernelContext_5->tileB_0)[0U][_S62];
        uint _S64 = tx_0 + 32U;
        float _S65 = (*kernelContext_5->tileB_0)[0U][_S64];
        bv_0[2U] = (*kernelContext_5->tileB_0)[0U][_S64];
        uint _S66 = tx_0 + 48U;
        float _S67 = (*kernelContext_5->tileB_0)[0U][_S66];
        bv_0[3U] = (*kernelContext_5->tileB_0)[0U][_S66];
        acc_1[0U][0U] = fma(_S54, _S61, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S54, _S63, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S54, _S65, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S54, _S67, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S56, _S61, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S56, _S63, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S56, _S65, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S56, _S67, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S58, _S61, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S58, _S63, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S58, _S65, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S58, _S67, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S60, _S61, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S60, _S63, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S60, _S65, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S60, _S67, acc_1[3U][3U]);
        thread array<float, int(4)> av_1;
        float _S68 = (*kernelContext_5->tileA_0)[1U][ty_0];
        av_1[0U] = (*kernelContext_5->tileA_0)[1U][ty_0];
        float _S69 = (*kernelContext_5->tileA_0)[1U][_S55];
        av_1[1U] = (*kernelContext_5->tileA_0)[1U][_S55];
        float _S70 = (*kernelContext_5->tileA_0)[1U][_S57];
        av_1[2U] = (*kernelContext_5->tileA_0)[1U][_S57];
        float _S71 = (*kernelContext_5->tileA_0)[1U][_S59];
        av_1[3U] = (*kernelContext_5->tileA_0)[1U][_S59];
        thread array<float, int(4)> bv_1;
        float _S72 = (*kernelContext_5->tileB_0)[1U][tx_0];
        bv_1[0U] = (*kernelContext_5->tileB_0)[1U][tx_0];
        float _S73 = (*kernelContext_5->tileB_0)[1U][_S62];
        bv_1[1U] = (*kernelContext_5->tileB_0)[1U][_S62];
        float _S74 = (*kernelContext_5->tileB_0)[1U][_S64];
        bv_1[2U] = (*kernelContext_5->tileB_0)[1U][_S64];
        float _S75 = (*kernelContext_5->tileB_0)[1U][_S66];
        bv_1[3U] = (*kernelContext_5->tileB_0)[1U][_S66];
        acc_1[0U][0U] = fma(_S68, _S72, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S68, _S73, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S68, _S74, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S68, _S75, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S69, _S72, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S69, _S73, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S69, _S74, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S69, _S75, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S70, _S72, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S70, _S73, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S70, _S74, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S70, _S75, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S71, _S72, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S71, _S73, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S71, _S74, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S71, _S75, acc_1[3U][3U]);
        thread array<float, int(4)> av_2;
        float _S76 = (*kernelContext_5->tileA_0)[2U][ty_0];
        av_2[0U] = (*kernelContext_5->tileA_0)[2U][ty_0];
        float _S77 = (*kernelContext_5->tileA_0)[2U][_S55];
        av_2[1U] = (*kernelContext_5->tileA_0)[2U][_S55];
        float _S78 = (*kernelContext_5->tileA_0)[2U][_S57];
        av_2[2U] = (*kernelContext_5->tileA_0)[2U][_S57];
        float _S79 = (*kernelContext_5->tileA_0)[2U][_S59];
        av_2[3U] = (*kernelContext_5->tileA_0)[2U][_S59];
        thread array<float, int(4)> bv_2;
        float _S80 = (*kernelContext_5->tileB_0)[2U][tx_0];
        bv_2[0U] = (*kernelContext_5->tileB_0)[2U][tx_0];
        float _S81 = (*kernelContext_5->tileB_0)[2U][_S62];
        bv_2[1U] = (*kernelContext_5->tileB_0)[2U][_S62];
        float _S82 = (*kernelContext_5->tileB_0)[2U][_S64];
        bv_2[2U] = (*kernelContext_5->tileB_0)[2U][_S64];
        float _S83 = (*kernelContext_5->tileB_0)[2U][_S66];
        bv_2[3U] = (*kernelContext_5->tileB_0)[2U][_S66];
        acc_1[0U][0U] = fma(_S76, _S80, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S76, _S81, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S76, _S82, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S76, _S83, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S77, _S80, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S77, _S81, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S77, _S82, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S77, _S83, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S78, _S80, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S78, _S81, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S78, _S82, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S78, _S83, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S79, _S80, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S79, _S81, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S79, _S82, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S79, _S83, acc_1[3U][3U]);
        thread array<float, int(4)> av_3;
        float _S84 = (*kernelContext_5->tileA_0)[3U][ty_0];
        av_3[0U] = (*kernelContext_5->tileA_0)[3U][ty_0];
        float _S85 = (*kernelContext_5->tileA_0)[3U][_S55];
        av_3[1U] = (*kernelContext_5->tileA_0)[3U][_S55];
        float _S86 = (*kernelContext_5->tileA_0)[3U][_S57];
        av_3[2U] = (*kernelContext_5->tileA_0)[3U][_S57];
        float _S87 = (*kernelContext_5->tileA_0)[3U][_S59];
        av_3[3U] = (*kernelContext_5->tileA_0)[3U][_S59];
        thread array<float, int(4)> bv_3;
        float _S88 = (*kernelContext_5->tileB_0)[3U][tx_0];
        bv_3[0U] = (*kernelContext_5->tileB_0)[3U][tx_0];
        float _S89 = (*kernelContext_5->tileB_0)[3U][_S62];
        bv_3[1U] = (*kernelContext_5->tileB_0)[3U][_S62];
        float _S90 = (*kernelContext_5->tileB_0)[3U][_S64];
        bv_3[2U] = (*kernelContext_5->tileB_0)[3U][_S64];
        float _S91 = (*kernelContext_5->tileB_0)[3U][_S66];
        bv_3[3U] = (*kernelContext_5->tileB_0)[3U][_S66];
        acc_1[0U][0U] = fma(_S84, _S88, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S84, _S89, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S84, _S90, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S84, _S91, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S85, _S88, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S85, _S89, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S85, _S90, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S85, _S91, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S86, _S88, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S86, _S89, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S86, _S90, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S86, _S91, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S87, _S88, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S87, _S89, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S87, _S90, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S87, _S91, acc_1[3U][3U]);
        thread array<float, int(4)> av_4;
        float _S92 = (*kernelContext_5->tileA_0)[4U][ty_0];
        av_4[0U] = (*kernelContext_5->tileA_0)[4U][ty_0];
        float _S93 = (*kernelContext_5->tileA_0)[4U][_S55];
        av_4[1U] = (*kernelContext_5->tileA_0)[4U][_S55];
        float _S94 = (*kernelContext_5->tileA_0)[4U][_S57];
        av_4[2U] = (*kernelContext_5->tileA_0)[4U][_S57];
        float _S95 = (*kernelContext_5->tileA_0)[4U][_S59];
        av_4[3U] = (*kernelContext_5->tileA_0)[4U][_S59];
        thread array<float, int(4)> bv_4;
        float _S96 = (*kernelContext_5->tileB_0)[4U][tx_0];
        bv_4[0U] = (*kernelContext_5->tileB_0)[4U][tx_0];
        float _S97 = (*kernelContext_5->tileB_0)[4U][_S62];
        bv_4[1U] = (*kernelContext_5->tileB_0)[4U][_S62];
        float _S98 = (*kernelContext_5->tileB_0)[4U][_S64];
        bv_4[2U] = (*kernelContext_5->tileB_0)[4U][_S64];
        float _S99 = (*kernelContext_5->tileB_0)[4U][_S66];
        bv_4[3U] = (*kernelContext_5->tileB_0)[4U][_S66];
        acc_1[0U][0U] = fma(_S92, _S96, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S92, _S97, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S92, _S98, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S92, _S99, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S93, _S96, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S93, _S97, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S93, _S98, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S93, _S99, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S94, _S96, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S94, _S97, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S94, _S98, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S94, _S99, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S95, _S96, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S95, _S97, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S95, _S98, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S95, _S99, acc_1[3U][3U]);
        thread array<float, int(4)> av_5;
        float _S100 = (*kernelContext_5->tileA_0)[5U][ty_0];
        av_5[0U] = (*kernelContext_5->tileA_0)[5U][ty_0];
        float _S101 = (*kernelContext_5->tileA_0)[5U][_S55];
        av_5[1U] = (*kernelContext_5->tileA_0)[5U][_S55];
        float _S102 = (*kernelContext_5->tileA_0)[5U][_S57];
        av_5[2U] = (*kernelContext_5->tileA_0)[5U][_S57];
        float _S103 = (*kernelContext_5->tileA_0)[5U][_S59];
        av_5[3U] = (*kernelContext_5->tileA_0)[5U][_S59];
        thread array<float, int(4)> bv_5;
        float _S104 = (*kernelContext_5->tileB_0)[5U][tx_0];
        bv_5[0U] = (*kernelContext_5->tileB_0)[5U][tx_0];
        float _S105 = (*kernelContext_5->tileB_0)[5U][_S62];
        bv_5[1U] = (*kernelContext_5->tileB_0)[5U][_S62];
        float _S106 = (*kernelContext_5->tileB_0)[5U][_S64];
        bv_5[2U] = (*kernelContext_5->tileB_0)[5U][_S64];
        float _S107 = (*kernelContext_5->tileB_0)[5U][_S66];
        bv_5[3U] = (*kernelContext_5->tileB_0)[5U][_S66];
        acc_1[0U][0U] = fma(_S100, _S104, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S100, _S105, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S100, _S106, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S100, _S107, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S101, _S104, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S101, _S105, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S101, _S106, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S101, _S107, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S102, _S104, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S102, _S105, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S102, _S106, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S102, _S107, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S103, _S104, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S103, _S105, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S103, _S106, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S103, _S107, acc_1[3U][3U]);
        thread array<float, int(4)> av_6;
        float _S108 = (*kernelContext_5->tileA_0)[6U][ty_0];
        av_6[0U] = (*kernelContext_5->tileA_0)[6U][ty_0];
        float _S109 = (*kernelContext_5->tileA_0)[6U][_S55];
        av_6[1U] = (*kernelContext_5->tileA_0)[6U][_S55];
        float _S110 = (*kernelContext_5->tileA_0)[6U][_S57];
        av_6[2U] = (*kernelContext_5->tileA_0)[6U][_S57];
        float _S111 = (*kernelContext_5->tileA_0)[6U][_S59];
        av_6[3U] = (*kernelContext_5->tileA_0)[6U][_S59];
        thread array<float, int(4)> bv_6;
        float _S112 = (*kernelContext_5->tileB_0)[6U][tx_0];
        bv_6[0U] = (*kernelContext_5->tileB_0)[6U][tx_0];
        float _S113 = (*kernelContext_5->tileB_0)[6U][_S62];
        bv_6[1U] = (*kernelContext_5->tileB_0)[6U][_S62];
        float _S114 = (*kernelContext_5->tileB_0)[6U][_S64];
        bv_6[2U] = (*kernelContext_5->tileB_0)[6U][_S64];
        float _S115 = (*kernelContext_5->tileB_0)[6U][_S66];
        bv_6[3U] = (*kernelContext_5->tileB_0)[6U][_S66];
        acc_1[0U][0U] = fma(_S108, _S112, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S108, _S113, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S108, _S114, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S108, _S115, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S109, _S112, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S109, _S113, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S109, _S114, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S109, _S115, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S110, _S112, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S110, _S113, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S110, _S114, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S110, _S115, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S111, _S112, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S111, _S113, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S111, _S114, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S111, _S115, acc_1[3U][3U]);
        thread array<float, int(4)> av_7;
        float _S116 = (*kernelContext_5->tileA_0)[7U][ty_0];
        av_7[0U] = (*kernelContext_5->tileA_0)[7U][ty_0];
        float _S117 = (*kernelContext_5->tileA_0)[7U][_S55];
        av_7[1U] = (*kernelContext_5->tileA_0)[7U][_S55];
        float _S118 = (*kernelContext_5->tileA_0)[7U][_S57];
        av_7[2U] = (*kernelContext_5->tileA_0)[7U][_S57];
        float _S119 = (*kernelContext_5->tileA_0)[7U][_S59];
        av_7[3U] = (*kernelContext_5->tileA_0)[7U][_S59];
        thread array<float, int(4)> bv_7;
        float _S120 = (*kernelContext_5->tileB_0)[7U][tx_0];
        bv_7[0U] = (*kernelContext_5->tileB_0)[7U][tx_0];
        float _S121 = (*kernelContext_5->tileB_0)[7U][_S62];
        bv_7[1U] = (*kernelContext_5->tileB_0)[7U][_S62];
        float _S122 = (*kernelContext_5->tileB_0)[7U][_S64];
        bv_7[2U] = (*kernelContext_5->tileB_0)[7U][_S64];
        float _S123 = (*kernelContext_5->tileB_0)[7U][_S66];
        bv_7[3U] = (*kernelContext_5->tileB_0)[7U][_S66];
        acc_1[0U][0U] = fma(_S116, _S120, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S116, _S121, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S116, _S122, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S116, _S123, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S117, _S120, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S117, _S121, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S117, _S122, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S117, _S123, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S118, _S120, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S118, _S121, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S118, _S122, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S118, _S123, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S119, _S120, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S119, _S121, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S119, _S122, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S119, _S123, acc_1[3U][3U]);
        thread array<float, int(4)> av_8;
        float _S124 = (*kernelContext_5->tileA_0)[8U][ty_0];
        av_8[0U] = (*kernelContext_5->tileA_0)[8U][ty_0];
        float _S125 = (*kernelContext_5->tileA_0)[8U][_S55];
        av_8[1U] = (*kernelContext_5->tileA_0)[8U][_S55];
        float _S126 = (*kernelContext_5->tileA_0)[8U][_S57];
        av_8[2U] = (*kernelContext_5->tileA_0)[8U][_S57];
        float _S127 = (*kernelContext_5->tileA_0)[8U][_S59];
        av_8[3U] = (*kernelContext_5->tileA_0)[8U][_S59];
        thread array<float, int(4)> bv_8;
        float _S128 = (*kernelContext_5->tileB_0)[8U][tx_0];
        bv_8[0U] = (*kernelContext_5->tileB_0)[8U][tx_0];
        float _S129 = (*kernelContext_5->tileB_0)[8U][_S62];
        bv_8[1U] = (*kernelContext_5->tileB_0)[8U][_S62];
        float _S130 = (*kernelContext_5->tileB_0)[8U][_S64];
        bv_8[2U] = (*kernelContext_5->tileB_0)[8U][_S64];
        float _S131 = (*kernelContext_5->tileB_0)[8U][_S66];
        bv_8[3U] = (*kernelContext_5->tileB_0)[8U][_S66];
        acc_1[0U][0U] = fma(_S124, _S128, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S124, _S129, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S124, _S130, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S124, _S131, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S125, _S128, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S125, _S129, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S125, _S130, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S125, _S131, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S126, _S128, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S126, _S129, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S126, _S130, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S126, _S131, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S127, _S128, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S127, _S129, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S127, _S130, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S127, _S131, acc_1[3U][3U]);
        thread array<float, int(4)> av_9;
        float _S132 = (*kernelContext_5->tileA_0)[9U][ty_0];
        av_9[0U] = (*kernelContext_5->tileA_0)[9U][ty_0];
        float _S133 = (*kernelContext_5->tileA_0)[9U][_S55];
        av_9[1U] = (*kernelContext_5->tileA_0)[9U][_S55];
        float _S134 = (*kernelContext_5->tileA_0)[9U][_S57];
        av_9[2U] = (*kernelContext_5->tileA_0)[9U][_S57];
        float _S135 = (*kernelContext_5->tileA_0)[9U][_S59];
        av_9[3U] = (*kernelContext_5->tileA_0)[9U][_S59];
        thread array<float, int(4)> bv_9;
        float _S136 = (*kernelContext_5->tileB_0)[9U][tx_0];
        bv_9[0U] = (*kernelContext_5->tileB_0)[9U][tx_0];
        float _S137 = (*kernelContext_5->tileB_0)[9U][_S62];
        bv_9[1U] = (*kernelContext_5->tileB_0)[9U][_S62];
        float _S138 = (*kernelContext_5->tileB_0)[9U][_S64];
        bv_9[2U] = (*kernelContext_5->tileB_0)[9U][_S64];
        float _S139 = (*kernelContext_5->tileB_0)[9U][_S66];
        bv_9[3U] = (*kernelContext_5->tileB_0)[9U][_S66];
        acc_1[0U][0U] = fma(_S132, _S136, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S132, _S137, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S132, _S138, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S132, _S139, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S133, _S136, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S133, _S137, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S133, _S138, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S133, _S139, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S134, _S136, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S134, _S137, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S134, _S138, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S134, _S139, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S135, _S136, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S135, _S137, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S135, _S138, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S135, _S139, acc_1[3U][3U]);
        thread array<float, int(4)> av_10;
        float _S140 = (*kernelContext_5->tileA_0)[10U][ty_0];
        av_10[0U] = (*kernelContext_5->tileA_0)[10U][ty_0];
        float _S141 = (*kernelContext_5->tileA_0)[10U][_S55];
        av_10[1U] = (*kernelContext_5->tileA_0)[10U][_S55];
        float _S142 = (*kernelContext_5->tileA_0)[10U][_S57];
        av_10[2U] = (*kernelContext_5->tileA_0)[10U][_S57];
        float _S143 = (*kernelContext_5->tileA_0)[10U][_S59];
        av_10[3U] = (*kernelContext_5->tileA_0)[10U][_S59];
        thread array<float, int(4)> bv_10;
        float _S144 = (*kernelContext_5->tileB_0)[10U][tx_0];
        bv_10[0U] = (*kernelContext_5->tileB_0)[10U][tx_0];
        float _S145 = (*kernelContext_5->tileB_0)[10U][_S62];
        bv_10[1U] = (*kernelContext_5->tileB_0)[10U][_S62];
        float _S146 = (*kernelContext_5->tileB_0)[10U][_S64];
        bv_10[2U] = (*kernelContext_5->tileB_0)[10U][_S64];
        float _S147 = (*kernelContext_5->tileB_0)[10U][_S66];
        bv_10[3U] = (*kernelContext_5->tileB_0)[10U][_S66];
        acc_1[0U][0U] = fma(_S140, _S144, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S140, _S145, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S140, _S146, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S140, _S147, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S141, _S144, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S141, _S145, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S141, _S146, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S141, _S147, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S142, _S144, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S142, _S145, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S142, _S146, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S142, _S147, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S143, _S144, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S143, _S145, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S143, _S146, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S143, _S147, acc_1[3U][3U]);
        thread array<float, int(4)> av_11;
        float _S148 = (*kernelContext_5->tileA_0)[11U][ty_0];
        av_11[0U] = (*kernelContext_5->tileA_0)[11U][ty_0];
        float _S149 = (*kernelContext_5->tileA_0)[11U][_S55];
        av_11[1U] = (*kernelContext_5->tileA_0)[11U][_S55];
        float _S150 = (*kernelContext_5->tileA_0)[11U][_S57];
        av_11[2U] = (*kernelContext_5->tileA_0)[11U][_S57];
        float _S151 = (*kernelContext_5->tileA_0)[11U][_S59];
        av_11[3U] = (*kernelContext_5->tileA_0)[11U][_S59];
        thread array<float, int(4)> bv_11;
        float _S152 = (*kernelContext_5->tileB_0)[11U][tx_0];
        bv_11[0U] = (*kernelContext_5->tileB_0)[11U][tx_0];
        float _S153 = (*kernelContext_5->tileB_0)[11U][_S62];
        bv_11[1U] = (*kernelContext_5->tileB_0)[11U][_S62];
        float _S154 = (*kernelContext_5->tileB_0)[11U][_S64];
        bv_11[2U] = (*kernelContext_5->tileB_0)[11U][_S64];
        float _S155 = (*kernelContext_5->tileB_0)[11U][_S66];
        bv_11[3U] = (*kernelContext_5->tileB_0)[11U][_S66];
        acc_1[0U][0U] = fma(_S148, _S152, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S148, _S153, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S148, _S154, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S148, _S155, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S149, _S152, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S149, _S153, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S149, _S154, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S149, _S155, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S150, _S152, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S150, _S153, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S150, _S154, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S150, _S155, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S151, _S152, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S151, _S153, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S151, _S154, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S151, _S155, acc_1[3U][3U]);
        thread array<float, int(4)> av_12;
        float _S156 = (*kernelContext_5->tileA_0)[12U][ty_0];
        av_12[0U] = (*kernelContext_5->tileA_0)[12U][ty_0];
        float _S157 = (*kernelContext_5->tileA_0)[12U][_S55];
        av_12[1U] = (*kernelContext_5->tileA_0)[12U][_S55];
        float _S158 = (*kernelContext_5->tileA_0)[12U][_S57];
        av_12[2U] = (*kernelContext_5->tileA_0)[12U][_S57];
        float _S159 = (*kernelContext_5->tileA_0)[12U][_S59];
        av_12[3U] = (*kernelContext_5->tileA_0)[12U][_S59];
        thread array<float, int(4)> bv_12;
        float _S160 = (*kernelContext_5->tileB_0)[12U][tx_0];
        bv_12[0U] = (*kernelContext_5->tileB_0)[12U][tx_0];
        float _S161 = (*kernelContext_5->tileB_0)[12U][_S62];
        bv_12[1U] = (*kernelContext_5->tileB_0)[12U][_S62];
        float _S162 = (*kernelContext_5->tileB_0)[12U][_S64];
        bv_12[2U] = (*kernelContext_5->tileB_0)[12U][_S64];
        float _S163 = (*kernelContext_5->tileB_0)[12U][_S66];
        bv_12[3U] = (*kernelContext_5->tileB_0)[12U][_S66];
        acc_1[0U][0U] = fma(_S156, _S160, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S156, _S161, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S156, _S162, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S156, _S163, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S157, _S160, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S157, _S161, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S157, _S162, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S157, _S163, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S158, _S160, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S158, _S161, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S158, _S162, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S158, _S163, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S159, _S160, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S159, _S161, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S159, _S162, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S159, _S163, acc_1[3U][3U]);
        thread array<float, int(4)> av_13;
        float _S164 = (*kernelContext_5->tileA_0)[13U][ty_0];
        av_13[0U] = (*kernelContext_5->tileA_0)[13U][ty_0];
        float _S165 = (*kernelContext_5->tileA_0)[13U][_S55];
        av_13[1U] = (*kernelContext_5->tileA_0)[13U][_S55];
        float _S166 = (*kernelContext_5->tileA_0)[13U][_S57];
        av_13[2U] = (*kernelContext_5->tileA_0)[13U][_S57];
        float _S167 = (*kernelContext_5->tileA_0)[13U][_S59];
        av_13[3U] = (*kernelContext_5->tileA_0)[13U][_S59];
        thread array<float, int(4)> bv_13;
        float _S168 = (*kernelContext_5->tileB_0)[13U][tx_0];
        bv_13[0U] = (*kernelContext_5->tileB_0)[13U][tx_0];
        float _S169 = (*kernelContext_5->tileB_0)[13U][_S62];
        bv_13[1U] = (*kernelContext_5->tileB_0)[13U][_S62];
        float _S170 = (*kernelContext_5->tileB_0)[13U][_S64];
        bv_13[2U] = (*kernelContext_5->tileB_0)[13U][_S64];
        float _S171 = (*kernelContext_5->tileB_0)[13U][_S66];
        bv_13[3U] = (*kernelContext_5->tileB_0)[13U][_S66];
        acc_1[0U][0U] = fma(_S164, _S168, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S164, _S169, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S164, _S170, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S164, _S171, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S165, _S168, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S165, _S169, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S165, _S170, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S165, _S171, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S166, _S168, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S166, _S169, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S166, _S170, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S166, _S171, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S167, _S168, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S167, _S169, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S167, _S170, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S167, _S171, acc_1[3U][3U]);
        thread array<float, int(4)> av_14;
        float _S172 = (*kernelContext_5->tileA_0)[14U][ty_0];
        av_14[0U] = (*kernelContext_5->tileA_0)[14U][ty_0];
        float _S173 = (*kernelContext_5->tileA_0)[14U][_S55];
        av_14[1U] = (*kernelContext_5->tileA_0)[14U][_S55];
        float _S174 = (*kernelContext_5->tileA_0)[14U][_S57];
        av_14[2U] = (*kernelContext_5->tileA_0)[14U][_S57];
        float _S175 = (*kernelContext_5->tileA_0)[14U][_S59];
        av_14[3U] = (*kernelContext_5->tileA_0)[14U][_S59];
        thread array<float, int(4)> bv_14;
        float _S176 = (*kernelContext_5->tileB_0)[14U][tx_0];
        bv_14[0U] = (*kernelContext_5->tileB_0)[14U][tx_0];
        float _S177 = (*kernelContext_5->tileB_0)[14U][_S62];
        bv_14[1U] = (*kernelContext_5->tileB_0)[14U][_S62];
        float _S178 = (*kernelContext_5->tileB_0)[14U][_S64];
        bv_14[2U] = (*kernelContext_5->tileB_0)[14U][_S64];
        float _S179 = (*kernelContext_5->tileB_0)[14U][_S66];
        bv_14[3U] = (*kernelContext_5->tileB_0)[14U][_S66];
        acc_1[0U][0U] = fma(_S172, _S176, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S172, _S177, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S172, _S178, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S172, _S179, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S173, _S176, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S173, _S177, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S173, _S178, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S173, _S179, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S174, _S176, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S174, _S177, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S174, _S178, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S174, _S179, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S175, _S176, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S175, _S177, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S175, _S178, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S175, _S179, acc_1[3U][3U]);
        thread array<float, int(4)> av_15;
        float _S180 = (*kernelContext_5->tileA_0)[15U][ty_0];
        av_15[0U] = (*kernelContext_5->tileA_0)[15U][ty_0];
        float _S181 = (*kernelContext_5->tileA_0)[15U][_S55];
        av_15[1U] = (*kernelContext_5->tileA_0)[15U][_S55];
        float _S182 = (*kernelContext_5->tileA_0)[15U][_S57];
        av_15[2U] = (*kernelContext_5->tileA_0)[15U][_S57];
        float _S183 = (*kernelContext_5->tileA_0)[15U][_S59];
        av_15[3U] = (*kernelContext_5->tileA_0)[15U][_S59];
        thread array<float, int(4)> bv_15;
        float _S184 = (*kernelContext_5->tileB_0)[15U][tx_0];
        bv_15[0U] = (*kernelContext_5->tileB_0)[15U][tx_0];
        float _S185 = (*kernelContext_5->tileB_0)[15U][_S62];
        bv_15[1U] = (*kernelContext_5->tileB_0)[15U][_S62];
        float _S186 = (*kernelContext_5->tileB_0)[15U][_S64];
        bv_15[2U] = (*kernelContext_5->tileB_0)[15U][_S64];
        float _S187 = (*kernelContext_5->tileB_0)[15U][_S66];
        bv_15[3U] = (*kernelContext_5->tileB_0)[15U][_S66];
        acc_1[0U][0U] = fma(_S180, _S184, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S180, _S185, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S180, _S186, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S180, _S187, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S181, _S184, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S181, _S185, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S181, _S186, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S181, _S187, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S182, _S184, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S182, _S185, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S182, _S186, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S182, _S187, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S183, _S184, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S183, _S185, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S183, _S186, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S183, _S187, acc_1[3U][3U]);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        k0_0 = k0_0 + 16U;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint _S188 = _S23 + ty_0;
                _S12 = _S188;
                _S13 = pr_0->m_0;
                if(_S188 >= (pr_0->m_0))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S189 = _S24 + tx_0;
                            _S14 = _S189;
                            _S15 = pr_0->n_0;
                            if(_S189 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S188, _S189, acc_1[0U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_0 = _S14 + 16U;
                            if(col_0 >= _S15)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S188, col_0, acc_1[0U][1U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_1 = _S14 + 32U;
                            if(col_1 >= _S15)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S188, col_1, acc_1[0U][2U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_2 = _S14 + 48U;
                            if(col_2 >= _S15)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S188, col_2, acc_1[0U][3U], kernelContext_5);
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
                uint r_3 = _S12 + 16U;
                if(r_3 >= _S13)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S190 = _S24 + tx_0;
                            _S16 = _S190;
                            _S17 = pr_0->n_0;
                            if(_S190 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, _S190, acc_1[1U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_3 = _S16 + 16U;
                            if(col_3 >= _S17)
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
                            uint col_4 = _S16 + 32U;
                            if(col_4 >= _S17)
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
                            uint col_5 = _S16 + 48U;
                            if(col_5 >= _S17)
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
                uint r_4 = _S12 + 32U;
                if(r_4 >= _S13)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S191 = _S24 + tx_0;
                            _S18 = _S191;
                            _S19 = pr_0->n_0;
                            if(_S191 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, _S191, acc_1[2U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_6 = _S18 + 16U;
                            if(col_6 >= _S19)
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
                            uint col_7 = _S18 + 32U;
                            if(col_7 >= _S19)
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
                            uint col_8 = _S18 + 48U;
                            if(col_8 >= _S19)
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
                uint r_5 = _S12 + 48U;
                if(r_5 >= _S13)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S192 = _S24 + tx_0;
                            _S20 = _S192;
                            _S21 = pr_0->n_0;
                            if(_S192 >= (pr_0->n_0))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, _S192, acc_1[3U][0U], kernelContext_5);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_9 = _S20 + 16U;
                            if(col_9 >= _S21)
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
                            uint col_10 = _S20 + 32U;
                            if(col_10 >= _S21)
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
                            uint col_11 = _S20 + 48U;
                            if(col_11 >= _S21)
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

[[kernel]] void gemm_f16_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_1 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], half device* a_4 [[buffer(0)]], half device* b_4 [[buffer(1)]], half device* c_2 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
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
    GemmProblem_0 _S193 = gemmBatchProblem_0(group_0.z, &kernelContext_6);
    uint2 _S194 = group_0.xy;
    thread GemmProblem_0 _S195 = _S193;
    gemmTile_0(&_S195, _S194, local_1, &kernelContext_6);
    return;
}

