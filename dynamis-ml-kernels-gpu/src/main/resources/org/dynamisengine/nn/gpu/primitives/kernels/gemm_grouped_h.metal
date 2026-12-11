#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(8)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
bool fits_0(uint off_0, uint rows_0, uint rowLength_0, uint ld_0, uint length_0)
{
    bool _S1;
    if(rows_0 == 0U)
    {
        _S1 = true;
    }
    else
    {
        _S1 = rowLength_0 == 0U;
    }
    if(_S1)
    {
        return true;
    }
    if(ld_0 < rowLength_0)
    {
        _S1 = true;
    }
    else
    {
        _S1 = off_0 > length_0;
    }
    if(_S1)
    {
        _S1 = true;
    }
    else
    {
        _S1 = rowLength_0 > (length_0 - off_0);
    }
    if(_S1)
    {
        return false;
    }
    uint _S2 = rows_0 - 1U;
    uint _S3 = (length_0 - off_0 - rowLength_0) / ld_0;
    return _S2 <= _S3;
}

void dg_report_error_0(uint device* errors_0, uint code_0, uint index_0)
{
    uint _S4 = atomic_fetch_or_explicit(((atomic_uint device*)(errors_0+int(0))), code_0, memory_order_relaxed);
    uint _S5 = atomic_fetch_max_explicit(((atomic_uint device*)(errors_0+int(1))), ~index_0, memory_order_relaxed);
    uint _S6 = atomic_fetch_add_explicit(((atomic_uint device*)(errors_0+int(2))), 1U, memory_order_relaxed);
    return;
}

struct GemmParams_0
{
    uint m_0;
    uint n_0;
    uint k_0;
    uint lda_0;
    uint ldb_0;
    uint ldc_0;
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
    uint count_0;
    uint aLength_0;
    uint bLength_0;
    uint cLength_0;
    uint biasLength_0;
};

struct ProblemRecord_0
{
    uint m_1;
    uint n_1;
    uint k_1;
    uint lda_1;
    uint ldb_1;
    uint ldc_1;
    uint offsetA_0;
    uint offsetB_0;
    uint offsetC_0;
    uint offsetBias_0;
    uint reserved0_0;
    uint reserved1_0;
};

struct KernelContext_0
{
    GemmParams_0 constant* p_0;
    ProblemRecord_0 device* problems_0;
    uint device* errors_1;
    half device* a_0;
    half device* b_0;
    half device* c_0;
    half device* epBias_0;
    half device* epGate_0;
    half device* epResidual_0;
    array<array<float, int(64)>, int(16)> threadgroup* tileA_0;
    array<array<float, int(64)>, int(16)> threadgroup* tileB_0;
};

float loadA_0(uint e_0, KernelContext_0 thread* kernelContext_0)
{
    return float(*(kernelContext_0->a_0+e_0));
}

float loadB_0(uint e_1, KernelContext_0 thread* kernelContext_1)
{
    return float(*(kernelContext_1->b_0+e_1));
}

bool dg_is_nan_0(float x_0)
{
    uint _S7 = (as_type<uint>((x_0)));
    bool _S8;
    if((_S7 & 2139095040U) == 2139095040U)
    {
        _S8 = (_S7 & 8388607U) != 0U;
    }
    else
    {
        _S8 = false;
    }
    return _S8;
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
    bool _S9;
    if(a_1 == 0.0)
    {
        _S9 = b_1 == 0.0;
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        return (as_type<float>(((as_type<uint>((a_1))) & (as_type<uint>((b_1))))));
    }
    float _S10;
    if(a_1 > b_1)
    {
        _S10 = a_1;
    }
    else
    {
        _S10 = b_1;
    }
    return _S10;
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
    bool _S11;
    if(a_2 == 0.0)
    {
        _S11 = b_2 == 0.0;
    }
    else
    {
        _S11 = false;
    }
    if(_S11)
    {
        _S11 = (as_type<uint>((b_2))) == 2147483648U;
    }
    else
    {
        _S11 = false;
    }
    if(_S11)
    {
        return b_2;
    }
    float _S12;
    if(a_2 <= b_2)
    {
        _S12 = a_2;
    }
    else
    {
        _S12 = b_2;
    }
    return _S12;
}

float jmax_0(float a_3, float b_3)
{
    if(a_3 != a_3)
    {
        return a_3;
    }
    bool _S13;
    if(a_3 == 0.0)
    {
        _S13 = b_3 == 0.0;
    }
    else
    {
        _S13 = false;
    }
    if(_S13)
    {
        _S13 = (as_type<uint>((a_3))) == 2147483648U;
    }
    else
    {
        _S13 = false;
    }
    if(_S13)
    {
        return b_3;
    }
    float _S14;
    if(a_3 >= b_3)
    {
        _S14 = a_3;
    }
    else
    {
        _S14 = b_3;
    }
    return _S14;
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

float gemmEpilogue_0(float r_1, uint i_0, uint j_0, uint idx_0, uint biasBase_0, KernelContext_0 thread* kernelContext_2)
{
    float _S15;
    if((kernelContext_2->p_0->bias_0) == 1U)
    {
        _S15 = r_1 + float(*(kernelContext_2->epBias_0+(biasBase_0 + j_0)));
    }
    else
    {
        if((kernelContext_2->p_0->bias_0) == 2U)
        {
            _S15 = r_1 + float(*(kernelContext_2->epBias_0+(biasBase_0 + i_0)));
        }
        else
        {
            _S15 = r_1;
        }
    }
    if((kernelContext_2->p_0->act_0) == 1U)
    {
        _S15 = dg_max_0(_S15, 0.0);
    }
    else
    {
        if((kernelContext_2->p_0->act_0) == 2U)
        {
            float u_0 = 0.79788458347320557 * (_S15 + 0.04471499845385551 * _S15 * _S15 * _S15);
            float t_0;
            if(REPRODUCIBLE_MATH_0 != 0U)
            {
                t_0 = reproducibleTanh_0(u_0);
            }
            else
            {
                t_0 = 1.0 - 2.0 / (exp(2.0 * u_0) + 1.0);
            }
            _S15 = 0.5 * _S15 * (1.0 + t_0);
        }
        else
        {
            if((kernelContext_2->p_0->act_0) == 3U)
            {
                if(REPRODUCIBLE_MATH_0 != 0U)
                {
                    _S15 = _S15 * reproducibleSigmoid_0(_S15);
                }
                else
                {
                    _S15 = _S15 / (1.0 + exp(- _S15));
                }
            }
        }
    }
    if((kernelContext_2->p_0->gated_0) != 0U)
    {
        _S15 = _S15 * float(*(kernelContext_2->epGate_0+idx_0));
    }
    if((kernelContext_2->p_0->residual_0) != 0U)
    {
        _S15 = _S15 + float(*(kernelContext_2->epResidual_0+idx_0));
    }
    return _S15;
}

struct GemmProblem_0
{
    uint m_2;
    uint n_2;
    uint k_3;
    uint lda_2;
    uint ldb_2;
    uint ldc_2;
    uint baseA_0;
    uint baseB_0;
    uint baseC_0;
    uint baseBias_0;
};

void gemmStore_0(const GemmProblem_0 thread* q_0, uint i_1, uint j_1, float acc_0, KernelContext_0 thread* kernelContext_3)
{
    uint idx_1 = q_0->baseC_0 + i_1 * q_0->ldc_2 + j_1;
    float r_2;
    if((kernelContext_3->p_0->beta_0) == 0.0)
    {
        r_2 = kernelContext_3->p_0->alpha_0 * acc_0;
    }
    else
    {
        r_2 = kernelContext_3->p_0->alpha_0 * acc_0 + kernelContext_3->p_0->beta_0 * float(*(kernelContext_3->c_0+idx_1));
    }
    half device* _S16 = kernelContext_3->c_0+idx_1;
    float _S17 = gemmEpilogue_0(r_2, i_1, j_1, idx_1, q_0->baseBias_0, kernelContext_3);
    *_S16 = half(_S17);
    return;
}

void gemmTile_0(const GemmProblem_0 thread* pr_0, uint2 tile_0, uint3 local_0, KernelContext_0 thread* kernelContext_4)
{
    uint _S18;
    uint _S19;
    uint _S20;
    uint _S21;
    uint _S22;
    uint _S23;
    uint _S24;
    uint _S25;
    uint _S26;
    uint _S27;
    uint tx_0 = local_0.x;
    uint ty_0 = local_0.y;
    uint _S28 = ty_0 * 16U + tx_0;
    uint _S29 = tile_0.y * 64U;
    uint _S30 = tile_0.x * 64U;
    uint _S31 = pr_0->baseA_0;
    uint _S32 = pr_0->baseB_0;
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
        uint _S33 = pr_0->k_3;
        if(k0_0 < (pr_0->k_3))
        {
        }
        else
        {
            break;
        }
        uint _S34 = _S28 * 4U;
        uint ar_0 = _S34 / 16U;
        uint ak_0 = _S34 % 16U;
        uint gr_0 = _S29 + ar_0;
        uint gk_0 = k0_0 + ak_0;
        uint ai_0;
        if((kernelContext_4->p_0->transA_0) != 0U)
        {
            ai_0 = gk_0 * pr_0->lda_2 + gr_0;
        }
        else
        {
            ai_0 = gr_0 * pr_0->lda_2 + gk_0;
        }
        uint _S35 = pr_0->m_2;
        bool _S36;
        if(gr_0 < (pr_0->m_2))
        {
            _S36 = gk_0 < _S33;
        }
        else
        {
            _S36 = false;
        }
        float _S37;
        if(_S36)
        {
            float _S38 = loadA_0(_S31 + ai_0, kernelContext_4);
            _S37 = _S38;
        }
        else
        {
            _S37 = 0.0;
        }
        (*kernelContext_4->tileA_0)[ak_0][ar_0] = _S37;
        uint br_0 = _S34 / 64U;
        uint bc_0 = _S34 % 64U;
        uint hk_0 = k0_0 + br_0;
        uint gc_0 = _S30 + bc_0;
        uint bi_0;
        if((kernelContext_4->p_0->transB_0) != 0U)
        {
            bi_0 = gc_0 * pr_0->ldb_2 + hk_0;
        }
        else
        {
            bi_0 = hk_0 * pr_0->ldb_2 + gc_0;
        }
        bool _S39;
        if(hk_0 < _S33)
        {
            _S39 = gc_0 < (pr_0->n_2);
        }
        else
        {
            _S39 = false;
        }
        float _S40;
        if(_S39)
        {
            float _S41 = loadB_0(_S32 + bi_0, kernelContext_4);
            _S40 = _S41;
        }
        else
        {
            _S40 = 0.0;
        }
        (*kernelContext_4->tileB_0)[br_0][bc_0] = _S40;
        uint e_3 = _S34 + 1U;
        uint ar_1 = e_3 / 16U;
        uint ak_1 = e_3 % 16U;
        uint gr_1 = _S29 + ar_1;
        uint gk_1 = k0_0 + ak_1;
        uint ai_1;
        if((kernelContext_4->p_0->transA_0) != 0U)
        {
            ai_1 = gk_1 * pr_0->lda_2 + gr_1;
        }
        else
        {
            ai_1 = gr_1 * pr_0->lda_2 + gk_1;
        }
        bool _S42;
        if(gr_1 < _S35)
        {
            _S42 = gk_1 < _S33;
        }
        else
        {
            _S42 = false;
        }
        float _S43;
        if(_S42)
        {
            float _S44 = loadA_0(_S31 + ai_1, kernelContext_4);
            _S43 = _S44;
        }
        else
        {
            _S43 = 0.0;
        }
        (*kernelContext_4->tileA_0)[ak_1][ar_1] = _S43;
        uint br_1 = e_3 / 64U;
        uint bc_1 = e_3 % 64U;
        uint hk_1 = k0_0 + br_1;
        uint gc_1 = _S30 + bc_1;
        uint bi_1;
        if((kernelContext_4->p_0->transB_0) != 0U)
        {
            bi_1 = gc_1 * pr_0->ldb_2 + hk_1;
        }
        else
        {
            bi_1 = hk_1 * pr_0->ldb_2 + gc_1;
        }
        bool _S45;
        if(hk_1 < _S33)
        {
            _S45 = gc_1 < (pr_0->n_2);
        }
        else
        {
            _S45 = false;
        }
        float _S46;
        if(_S45)
        {
            float _S47 = loadB_0(_S32 + bi_1, kernelContext_4);
            _S46 = _S47;
        }
        else
        {
            _S46 = 0.0;
        }
        (*kernelContext_4->tileB_0)[br_1][bc_1] = _S46;
        uint e_4 = _S34 + 2U;
        uint ar_2 = e_4 / 16U;
        uint ak_2 = e_4 % 16U;
        uint gr_2 = _S29 + ar_2;
        uint gk_2 = k0_0 + ak_2;
        uint ai_2;
        if((kernelContext_4->p_0->transA_0) != 0U)
        {
            ai_2 = gk_2 * pr_0->lda_2 + gr_2;
        }
        else
        {
            ai_2 = gr_2 * pr_0->lda_2 + gk_2;
        }
        bool _S48;
        if(gr_2 < _S35)
        {
            _S48 = gk_2 < _S33;
        }
        else
        {
            _S48 = false;
        }
        float _S49;
        if(_S48)
        {
            float _S50 = loadA_0(_S31 + ai_2, kernelContext_4);
            _S49 = _S50;
        }
        else
        {
            _S49 = 0.0;
        }
        (*kernelContext_4->tileA_0)[ak_2][ar_2] = _S49;
        uint br_2 = e_4 / 64U;
        uint bc_2 = e_4 % 64U;
        uint hk_2 = k0_0 + br_2;
        uint gc_2 = _S30 + bc_2;
        uint bi_2;
        if((kernelContext_4->p_0->transB_0) != 0U)
        {
            bi_2 = gc_2 * pr_0->ldb_2 + hk_2;
        }
        else
        {
            bi_2 = hk_2 * pr_0->ldb_2 + gc_2;
        }
        bool _S51;
        if(hk_2 < _S33)
        {
            _S51 = gc_2 < (pr_0->n_2);
        }
        else
        {
            _S51 = false;
        }
        float _S52;
        if(_S51)
        {
            float _S53 = loadB_0(_S32 + bi_2, kernelContext_4);
            _S52 = _S53;
        }
        else
        {
            _S52 = 0.0;
        }
        (*kernelContext_4->tileB_0)[br_2][bc_2] = _S52;
        uint e_5 = _S34 + 3U;
        uint ar_3 = e_5 / 16U;
        uint ak_3 = e_5 % 16U;
        uint gr_3 = _S29 + ar_3;
        uint gk_3 = k0_0 + ak_3;
        uint ai_3;
        if((kernelContext_4->p_0->transA_0) != 0U)
        {
            ai_3 = gk_3 * pr_0->lda_2 + gr_3;
        }
        else
        {
            ai_3 = gr_3 * pr_0->lda_2 + gk_3;
        }
        bool _S54;
        if(gr_3 < _S35)
        {
            _S54 = gk_3 < _S33;
        }
        else
        {
            _S54 = false;
        }
        float _S55;
        if(_S54)
        {
            float _S56 = loadA_0(_S31 + ai_3, kernelContext_4);
            _S55 = _S56;
        }
        else
        {
            _S55 = 0.0;
        }
        (*kernelContext_4->tileA_0)[ak_3][ar_3] = _S55;
        uint br_3 = e_5 / 64U;
        uint bc_3 = e_5 % 64U;
        uint hk_3 = k0_0 + br_3;
        uint gc_3 = _S30 + bc_3;
        uint bi_3;
        if((kernelContext_4->p_0->transB_0) != 0U)
        {
            bi_3 = gc_3 * pr_0->ldb_2 + hk_3;
        }
        else
        {
            bi_3 = hk_3 * pr_0->ldb_2 + gc_3;
        }
        bool _S57;
        if(hk_3 < _S33)
        {
            _S57 = gc_3 < (pr_0->n_2);
        }
        else
        {
            _S57 = false;
        }
        float _S58;
        if(_S57)
        {
            float _S59 = loadB_0(_S32 + bi_3, kernelContext_4);
            _S58 = _S59;
        }
        else
        {
            _S58 = 0.0;
        }
        (*kernelContext_4->tileB_0)[br_3][bc_3] = _S58;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        thread array<float, int(4)> av_0;
        float _S60 = (*kernelContext_4->tileA_0)[0U][ty_0];
        av_0[0U] = (*kernelContext_4->tileA_0)[0U][ty_0];
        uint _S61 = ty_0 + 16U;
        float _S62 = (*kernelContext_4->tileA_0)[0U][_S61];
        av_0[1U] = (*kernelContext_4->tileA_0)[0U][_S61];
        uint _S63 = ty_0 + 32U;
        float _S64 = (*kernelContext_4->tileA_0)[0U][_S63];
        av_0[2U] = (*kernelContext_4->tileA_0)[0U][_S63];
        uint _S65 = ty_0 + 48U;
        float _S66 = (*kernelContext_4->tileA_0)[0U][_S65];
        av_0[3U] = (*kernelContext_4->tileA_0)[0U][_S65];
        thread array<float, int(4)> bv_0;
        float _S67 = (*kernelContext_4->tileB_0)[0U][tx_0];
        bv_0[0U] = (*kernelContext_4->tileB_0)[0U][tx_0];
        uint _S68 = tx_0 + 16U;
        float _S69 = (*kernelContext_4->tileB_0)[0U][_S68];
        bv_0[1U] = (*kernelContext_4->tileB_0)[0U][_S68];
        uint _S70 = tx_0 + 32U;
        float _S71 = (*kernelContext_4->tileB_0)[0U][_S70];
        bv_0[2U] = (*kernelContext_4->tileB_0)[0U][_S70];
        uint _S72 = tx_0 + 48U;
        float _S73 = (*kernelContext_4->tileB_0)[0U][_S72];
        bv_0[3U] = (*kernelContext_4->tileB_0)[0U][_S72];
        acc_1[0U][0U] = fma(_S60, _S67, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S60, _S69, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S60, _S71, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S60, _S73, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S62, _S67, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S62, _S69, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S62, _S71, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S62, _S73, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S64, _S67, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S64, _S69, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S64, _S71, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S64, _S73, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S66, _S67, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S66, _S69, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S66, _S71, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S66, _S73, acc_1[3U][3U]);
        thread array<float, int(4)> av_1;
        float _S74 = (*kernelContext_4->tileA_0)[1U][ty_0];
        av_1[0U] = (*kernelContext_4->tileA_0)[1U][ty_0];
        float _S75 = (*kernelContext_4->tileA_0)[1U][_S61];
        av_1[1U] = (*kernelContext_4->tileA_0)[1U][_S61];
        float _S76 = (*kernelContext_4->tileA_0)[1U][_S63];
        av_1[2U] = (*kernelContext_4->tileA_0)[1U][_S63];
        float _S77 = (*kernelContext_4->tileA_0)[1U][_S65];
        av_1[3U] = (*kernelContext_4->tileA_0)[1U][_S65];
        thread array<float, int(4)> bv_1;
        float _S78 = (*kernelContext_4->tileB_0)[1U][tx_0];
        bv_1[0U] = (*kernelContext_4->tileB_0)[1U][tx_0];
        float _S79 = (*kernelContext_4->tileB_0)[1U][_S68];
        bv_1[1U] = (*kernelContext_4->tileB_0)[1U][_S68];
        float _S80 = (*kernelContext_4->tileB_0)[1U][_S70];
        bv_1[2U] = (*kernelContext_4->tileB_0)[1U][_S70];
        float _S81 = (*kernelContext_4->tileB_0)[1U][_S72];
        bv_1[3U] = (*kernelContext_4->tileB_0)[1U][_S72];
        acc_1[0U][0U] = fma(_S74, _S78, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S74, _S79, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S74, _S80, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S74, _S81, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S75, _S78, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S75, _S79, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S75, _S80, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S75, _S81, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S76, _S78, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S76, _S79, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S76, _S80, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S76, _S81, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S77, _S78, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S77, _S79, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S77, _S80, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S77, _S81, acc_1[3U][3U]);
        thread array<float, int(4)> av_2;
        float _S82 = (*kernelContext_4->tileA_0)[2U][ty_0];
        av_2[0U] = (*kernelContext_4->tileA_0)[2U][ty_0];
        float _S83 = (*kernelContext_4->tileA_0)[2U][_S61];
        av_2[1U] = (*kernelContext_4->tileA_0)[2U][_S61];
        float _S84 = (*kernelContext_4->tileA_0)[2U][_S63];
        av_2[2U] = (*kernelContext_4->tileA_0)[2U][_S63];
        float _S85 = (*kernelContext_4->tileA_0)[2U][_S65];
        av_2[3U] = (*kernelContext_4->tileA_0)[2U][_S65];
        thread array<float, int(4)> bv_2;
        float _S86 = (*kernelContext_4->tileB_0)[2U][tx_0];
        bv_2[0U] = (*kernelContext_4->tileB_0)[2U][tx_0];
        float _S87 = (*kernelContext_4->tileB_0)[2U][_S68];
        bv_2[1U] = (*kernelContext_4->tileB_0)[2U][_S68];
        float _S88 = (*kernelContext_4->tileB_0)[2U][_S70];
        bv_2[2U] = (*kernelContext_4->tileB_0)[2U][_S70];
        float _S89 = (*kernelContext_4->tileB_0)[2U][_S72];
        bv_2[3U] = (*kernelContext_4->tileB_0)[2U][_S72];
        acc_1[0U][0U] = fma(_S82, _S86, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S82, _S87, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S82, _S88, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S82, _S89, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S83, _S86, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S83, _S87, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S83, _S88, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S83, _S89, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S84, _S86, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S84, _S87, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S84, _S88, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S84, _S89, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S85, _S86, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S85, _S87, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S85, _S88, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S85, _S89, acc_1[3U][3U]);
        thread array<float, int(4)> av_3;
        float _S90 = (*kernelContext_4->tileA_0)[3U][ty_0];
        av_3[0U] = (*kernelContext_4->tileA_0)[3U][ty_0];
        float _S91 = (*kernelContext_4->tileA_0)[3U][_S61];
        av_3[1U] = (*kernelContext_4->tileA_0)[3U][_S61];
        float _S92 = (*kernelContext_4->tileA_0)[3U][_S63];
        av_3[2U] = (*kernelContext_4->tileA_0)[3U][_S63];
        float _S93 = (*kernelContext_4->tileA_0)[3U][_S65];
        av_3[3U] = (*kernelContext_4->tileA_0)[3U][_S65];
        thread array<float, int(4)> bv_3;
        float _S94 = (*kernelContext_4->tileB_0)[3U][tx_0];
        bv_3[0U] = (*kernelContext_4->tileB_0)[3U][tx_0];
        float _S95 = (*kernelContext_4->tileB_0)[3U][_S68];
        bv_3[1U] = (*kernelContext_4->tileB_0)[3U][_S68];
        float _S96 = (*kernelContext_4->tileB_0)[3U][_S70];
        bv_3[2U] = (*kernelContext_4->tileB_0)[3U][_S70];
        float _S97 = (*kernelContext_4->tileB_0)[3U][_S72];
        bv_3[3U] = (*kernelContext_4->tileB_0)[3U][_S72];
        acc_1[0U][0U] = fma(_S90, _S94, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S90, _S95, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S90, _S96, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S90, _S97, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S91, _S94, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S91, _S95, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S91, _S96, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S91, _S97, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S92, _S94, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S92, _S95, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S92, _S96, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S92, _S97, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S93, _S94, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S93, _S95, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S93, _S96, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S93, _S97, acc_1[3U][3U]);
        thread array<float, int(4)> av_4;
        float _S98 = (*kernelContext_4->tileA_0)[4U][ty_0];
        av_4[0U] = (*kernelContext_4->tileA_0)[4U][ty_0];
        float _S99 = (*kernelContext_4->tileA_0)[4U][_S61];
        av_4[1U] = (*kernelContext_4->tileA_0)[4U][_S61];
        float _S100 = (*kernelContext_4->tileA_0)[4U][_S63];
        av_4[2U] = (*kernelContext_4->tileA_0)[4U][_S63];
        float _S101 = (*kernelContext_4->tileA_0)[4U][_S65];
        av_4[3U] = (*kernelContext_4->tileA_0)[4U][_S65];
        thread array<float, int(4)> bv_4;
        float _S102 = (*kernelContext_4->tileB_0)[4U][tx_0];
        bv_4[0U] = (*kernelContext_4->tileB_0)[4U][tx_0];
        float _S103 = (*kernelContext_4->tileB_0)[4U][_S68];
        bv_4[1U] = (*kernelContext_4->tileB_0)[4U][_S68];
        float _S104 = (*kernelContext_4->tileB_0)[4U][_S70];
        bv_4[2U] = (*kernelContext_4->tileB_0)[4U][_S70];
        float _S105 = (*kernelContext_4->tileB_0)[4U][_S72];
        bv_4[3U] = (*kernelContext_4->tileB_0)[4U][_S72];
        acc_1[0U][0U] = fma(_S98, _S102, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S98, _S103, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S98, _S104, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S98, _S105, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S99, _S102, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S99, _S103, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S99, _S104, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S99, _S105, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S100, _S102, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S100, _S103, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S100, _S104, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S100, _S105, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S101, _S102, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S101, _S103, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S101, _S104, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S101, _S105, acc_1[3U][3U]);
        thread array<float, int(4)> av_5;
        float _S106 = (*kernelContext_4->tileA_0)[5U][ty_0];
        av_5[0U] = (*kernelContext_4->tileA_0)[5U][ty_0];
        float _S107 = (*kernelContext_4->tileA_0)[5U][_S61];
        av_5[1U] = (*kernelContext_4->tileA_0)[5U][_S61];
        float _S108 = (*kernelContext_4->tileA_0)[5U][_S63];
        av_5[2U] = (*kernelContext_4->tileA_0)[5U][_S63];
        float _S109 = (*kernelContext_4->tileA_0)[5U][_S65];
        av_5[3U] = (*kernelContext_4->tileA_0)[5U][_S65];
        thread array<float, int(4)> bv_5;
        float _S110 = (*kernelContext_4->tileB_0)[5U][tx_0];
        bv_5[0U] = (*kernelContext_4->tileB_0)[5U][tx_0];
        float _S111 = (*kernelContext_4->tileB_0)[5U][_S68];
        bv_5[1U] = (*kernelContext_4->tileB_0)[5U][_S68];
        float _S112 = (*kernelContext_4->tileB_0)[5U][_S70];
        bv_5[2U] = (*kernelContext_4->tileB_0)[5U][_S70];
        float _S113 = (*kernelContext_4->tileB_0)[5U][_S72];
        bv_5[3U] = (*kernelContext_4->tileB_0)[5U][_S72];
        acc_1[0U][0U] = fma(_S106, _S110, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S106, _S111, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S106, _S112, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S106, _S113, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S107, _S110, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S107, _S111, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S107, _S112, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S107, _S113, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S108, _S110, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S108, _S111, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S108, _S112, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S108, _S113, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S109, _S110, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S109, _S111, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S109, _S112, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S109, _S113, acc_1[3U][3U]);
        thread array<float, int(4)> av_6;
        float _S114 = (*kernelContext_4->tileA_0)[6U][ty_0];
        av_6[0U] = (*kernelContext_4->tileA_0)[6U][ty_0];
        float _S115 = (*kernelContext_4->tileA_0)[6U][_S61];
        av_6[1U] = (*kernelContext_4->tileA_0)[6U][_S61];
        float _S116 = (*kernelContext_4->tileA_0)[6U][_S63];
        av_6[2U] = (*kernelContext_4->tileA_0)[6U][_S63];
        float _S117 = (*kernelContext_4->tileA_0)[6U][_S65];
        av_6[3U] = (*kernelContext_4->tileA_0)[6U][_S65];
        thread array<float, int(4)> bv_6;
        float _S118 = (*kernelContext_4->tileB_0)[6U][tx_0];
        bv_6[0U] = (*kernelContext_4->tileB_0)[6U][tx_0];
        float _S119 = (*kernelContext_4->tileB_0)[6U][_S68];
        bv_6[1U] = (*kernelContext_4->tileB_0)[6U][_S68];
        float _S120 = (*kernelContext_4->tileB_0)[6U][_S70];
        bv_6[2U] = (*kernelContext_4->tileB_0)[6U][_S70];
        float _S121 = (*kernelContext_4->tileB_0)[6U][_S72];
        bv_6[3U] = (*kernelContext_4->tileB_0)[6U][_S72];
        acc_1[0U][0U] = fma(_S114, _S118, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S114, _S119, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S114, _S120, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S114, _S121, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S115, _S118, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S115, _S119, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S115, _S120, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S115, _S121, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S116, _S118, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S116, _S119, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S116, _S120, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S116, _S121, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S117, _S118, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S117, _S119, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S117, _S120, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S117, _S121, acc_1[3U][3U]);
        thread array<float, int(4)> av_7;
        float _S122 = (*kernelContext_4->tileA_0)[7U][ty_0];
        av_7[0U] = (*kernelContext_4->tileA_0)[7U][ty_0];
        float _S123 = (*kernelContext_4->tileA_0)[7U][_S61];
        av_7[1U] = (*kernelContext_4->tileA_0)[7U][_S61];
        float _S124 = (*kernelContext_4->tileA_0)[7U][_S63];
        av_7[2U] = (*kernelContext_4->tileA_0)[7U][_S63];
        float _S125 = (*kernelContext_4->tileA_0)[7U][_S65];
        av_7[3U] = (*kernelContext_4->tileA_0)[7U][_S65];
        thread array<float, int(4)> bv_7;
        float _S126 = (*kernelContext_4->tileB_0)[7U][tx_0];
        bv_7[0U] = (*kernelContext_4->tileB_0)[7U][tx_0];
        float _S127 = (*kernelContext_4->tileB_0)[7U][_S68];
        bv_7[1U] = (*kernelContext_4->tileB_0)[7U][_S68];
        float _S128 = (*kernelContext_4->tileB_0)[7U][_S70];
        bv_7[2U] = (*kernelContext_4->tileB_0)[7U][_S70];
        float _S129 = (*kernelContext_4->tileB_0)[7U][_S72];
        bv_7[3U] = (*kernelContext_4->tileB_0)[7U][_S72];
        acc_1[0U][0U] = fma(_S122, _S126, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S122, _S127, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S122, _S128, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S122, _S129, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S123, _S126, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S123, _S127, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S123, _S128, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S123, _S129, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S124, _S126, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S124, _S127, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S124, _S128, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S124, _S129, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S125, _S126, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S125, _S127, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S125, _S128, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S125, _S129, acc_1[3U][3U]);
        thread array<float, int(4)> av_8;
        float _S130 = (*kernelContext_4->tileA_0)[8U][ty_0];
        av_8[0U] = (*kernelContext_4->tileA_0)[8U][ty_0];
        float _S131 = (*kernelContext_4->tileA_0)[8U][_S61];
        av_8[1U] = (*kernelContext_4->tileA_0)[8U][_S61];
        float _S132 = (*kernelContext_4->tileA_0)[8U][_S63];
        av_8[2U] = (*kernelContext_4->tileA_0)[8U][_S63];
        float _S133 = (*kernelContext_4->tileA_0)[8U][_S65];
        av_8[3U] = (*kernelContext_4->tileA_0)[8U][_S65];
        thread array<float, int(4)> bv_8;
        float _S134 = (*kernelContext_4->tileB_0)[8U][tx_0];
        bv_8[0U] = (*kernelContext_4->tileB_0)[8U][tx_0];
        float _S135 = (*kernelContext_4->tileB_0)[8U][_S68];
        bv_8[1U] = (*kernelContext_4->tileB_0)[8U][_S68];
        float _S136 = (*kernelContext_4->tileB_0)[8U][_S70];
        bv_8[2U] = (*kernelContext_4->tileB_0)[8U][_S70];
        float _S137 = (*kernelContext_4->tileB_0)[8U][_S72];
        bv_8[3U] = (*kernelContext_4->tileB_0)[8U][_S72];
        acc_1[0U][0U] = fma(_S130, _S134, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S130, _S135, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S130, _S136, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S130, _S137, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S131, _S134, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S131, _S135, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S131, _S136, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S131, _S137, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S132, _S134, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S132, _S135, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S132, _S136, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S132, _S137, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S133, _S134, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S133, _S135, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S133, _S136, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S133, _S137, acc_1[3U][3U]);
        thread array<float, int(4)> av_9;
        float _S138 = (*kernelContext_4->tileA_0)[9U][ty_0];
        av_9[0U] = (*kernelContext_4->tileA_0)[9U][ty_0];
        float _S139 = (*kernelContext_4->tileA_0)[9U][_S61];
        av_9[1U] = (*kernelContext_4->tileA_0)[9U][_S61];
        float _S140 = (*kernelContext_4->tileA_0)[9U][_S63];
        av_9[2U] = (*kernelContext_4->tileA_0)[9U][_S63];
        float _S141 = (*kernelContext_4->tileA_0)[9U][_S65];
        av_9[3U] = (*kernelContext_4->tileA_0)[9U][_S65];
        thread array<float, int(4)> bv_9;
        float _S142 = (*kernelContext_4->tileB_0)[9U][tx_0];
        bv_9[0U] = (*kernelContext_4->tileB_0)[9U][tx_0];
        float _S143 = (*kernelContext_4->tileB_0)[9U][_S68];
        bv_9[1U] = (*kernelContext_4->tileB_0)[9U][_S68];
        float _S144 = (*kernelContext_4->tileB_0)[9U][_S70];
        bv_9[2U] = (*kernelContext_4->tileB_0)[9U][_S70];
        float _S145 = (*kernelContext_4->tileB_0)[9U][_S72];
        bv_9[3U] = (*kernelContext_4->tileB_0)[9U][_S72];
        acc_1[0U][0U] = fma(_S138, _S142, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S138, _S143, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S138, _S144, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S138, _S145, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S139, _S142, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S139, _S143, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S139, _S144, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S139, _S145, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S140, _S142, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S140, _S143, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S140, _S144, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S140, _S145, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S141, _S142, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S141, _S143, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S141, _S144, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S141, _S145, acc_1[3U][3U]);
        thread array<float, int(4)> av_10;
        float _S146 = (*kernelContext_4->tileA_0)[10U][ty_0];
        av_10[0U] = (*kernelContext_4->tileA_0)[10U][ty_0];
        float _S147 = (*kernelContext_4->tileA_0)[10U][_S61];
        av_10[1U] = (*kernelContext_4->tileA_0)[10U][_S61];
        float _S148 = (*kernelContext_4->tileA_0)[10U][_S63];
        av_10[2U] = (*kernelContext_4->tileA_0)[10U][_S63];
        float _S149 = (*kernelContext_4->tileA_0)[10U][_S65];
        av_10[3U] = (*kernelContext_4->tileA_0)[10U][_S65];
        thread array<float, int(4)> bv_10;
        float _S150 = (*kernelContext_4->tileB_0)[10U][tx_0];
        bv_10[0U] = (*kernelContext_4->tileB_0)[10U][tx_0];
        float _S151 = (*kernelContext_4->tileB_0)[10U][_S68];
        bv_10[1U] = (*kernelContext_4->tileB_0)[10U][_S68];
        float _S152 = (*kernelContext_4->tileB_0)[10U][_S70];
        bv_10[2U] = (*kernelContext_4->tileB_0)[10U][_S70];
        float _S153 = (*kernelContext_4->tileB_0)[10U][_S72];
        bv_10[3U] = (*kernelContext_4->tileB_0)[10U][_S72];
        acc_1[0U][0U] = fma(_S146, _S150, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S146, _S151, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S146, _S152, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S146, _S153, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S147, _S150, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S147, _S151, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S147, _S152, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S147, _S153, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S148, _S150, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S148, _S151, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S148, _S152, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S148, _S153, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S149, _S150, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S149, _S151, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S149, _S152, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S149, _S153, acc_1[3U][3U]);
        thread array<float, int(4)> av_11;
        float _S154 = (*kernelContext_4->tileA_0)[11U][ty_0];
        av_11[0U] = (*kernelContext_4->tileA_0)[11U][ty_0];
        float _S155 = (*kernelContext_4->tileA_0)[11U][_S61];
        av_11[1U] = (*kernelContext_4->tileA_0)[11U][_S61];
        float _S156 = (*kernelContext_4->tileA_0)[11U][_S63];
        av_11[2U] = (*kernelContext_4->tileA_0)[11U][_S63];
        float _S157 = (*kernelContext_4->tileA_0)[11U][_S65];
        av_11[3U] = (*kernelContext_4->tileA_0)[11U][_S65];
        thread array<float, int(4)> bv_11;
        float _S158 = (*kernelContext_4->tileB_0)[11U][tx_0];
        bv_11[0U] = (*kernelContext_4->tileB_0)[11U][tx_0];
        float _S159 = (*kernelContext_4->tileB_0)[11U][_S68];
        bv_11[1U] = (*kernelContext_4->tileB_0)[11U][_S68];
        float _S160 = (*kernelContext_4->tileB_0)[11U][_S70];
        bv_11[2U] = (*kernelContext_4->tileB_0)[11U][_S70];
        float _S161 = (*kernelContext_4->tileB_0)[11U][_S72];
        bv_11[3U] = (*kernelContext_4->tileB_0)[11U][_S72];
        acc_1[0U][0U] = fma(_S154, _S158, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S154, _S159, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S154, _S160, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S154, _S161, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S155, _S158, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S155, _S159, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S155, _S160, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S155, _S161, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S156, _S158, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S156, _S159, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S156, _S160, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S156, _S161, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S157, _S158, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S157, _S159, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S157, _S160, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S157, _S161, acc_1[3U][3U]);
        thread array<float, int(4)> av_12;
        float _S162 = (*kernelContext_4->tileA_0)[12U][ty_0];
        av_12[0U] = (*kernelContext_4->tileA_0)[12U][ty_0];
        float _S163 = (*kernelContext_4->tileA_0)[12U][_S61];
        av_12[1U] = (*kernelContext_4->tileA_0)[12U][_S61];
        float _S164 = (*kernelContext_4->tileA_0)[12U][_S63];
        av_12[2U] = (*kernelContext_4->tileA_0)[12U][_S63];
        float _S165 = (*kernelContext_4->tileA_0)[12U][_S65];
        av_12[3U] = (*kernelContext_4->tileA_0)[12U][_S65];
        thread array<float, int(4)> bv_12;
        float _S166 = (*kernelContext_4->tileB_0)[12U][tx_0];
        bv_12[0U] = (*kernelContext_4->tileB_0)[12U][tx_0];
        float _S167 = (*kernelContext_4->tileB_0)[12U][_S68];
        bv_12[1U] = (*kernelContext_4->tileB_0)[12U][_S68];
        float _S168 = (*kernelContext_4->tileB_0)[12U][_S70];
        bv_12[2U] = (*kernelContext_4->tileB_0)[12U][_S70];
        float _S169 = (*kernelContext_4->tileB_0)[12U][_S72];
        bv_12[3U] = (*kernelContext_4->tileB_0)[12U][_S72];
        acc_1[0U][0U] = fma(_S162, _S166, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S162, _S167, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S162, _S168, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S162, _S169, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S163, _S166, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S163, _S167, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S163, _S168, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S163, _S169, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S164, _S166, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S164, _S167, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S164, _S168, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S164, _S169, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S165, _S166, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S165, _S167, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S165, _S168, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S165, _S169, acc_1[3U][3U]);
        thread array<float, int(4)> av_13;
        float _S170 = (*kernelContext_4->tileA_0)[13U][ty_0];
        av_13[0U] = (*kernelContext_4->tileA_0)[13U][ty_0];
        float _S171 = (*kernelContext_4->tileA_0)[13U][_S61];
        av_13[1U] = (*kernelContext_4->tileA_0)[13U][_S61];
        float _S172 = (*kernelContext_4->tileA_0)[13U][_S63];
        av_13[2U] = (*kernelContext_4->tileA_0)[13U][_S63];
        float _S173 = (*kernelContext_4->tileA_0)[13U][_S65];
        av_13[3U] = (*kernelContext_4->tileA_0)[13U][_S65];
        thread array<float, int(4)> bv_13;
        float _S174 = (*kernelContext_4->tileB_0)[13U][tx_0];
        bv_13[0U] = (*kernelContext_4->tileB_0)[13U][tx_0];
        float _S175 = (*kernelContext_4->tileB_0)[13U][_S68];
        bv_13[1U] = (*kernelContext_4->tileB_0)[13U][_S68];
        float _S176 = (*kernelContext_4->tileB_0)[13U][_S70];
        bv_13[2U] = (*kernelContext_4->tileB_0)[13U][_S70];
        float _S177 = (*kernelContext_4->tileB_0)[13U][_S72];
        bv_13[3U] = (*kernelContext_4->tileB_0)[13U][_S72];
        acc_1[0U][0U] = fma(_S170, _S174, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S170, _S175, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S170, _S176, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S170, _S177, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S171, _S174, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S171, _S175, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S171, _S176, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S171, _S177, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S172, _S174, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S172, _S175, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S172, _S176, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S172, _S177, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S173, _S174, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S173, _S175, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S173, _S176, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S173, _S177, acc_1[3U][3U]);
        thread array<float, int(4)> av_14;
        float _S178 = (*kernelContext_4->tileA_0)[14U][ty_0];
        av_14[0U] = (*kernelContext_4->tileA_0)[14U][ty_0];
        float _S179 = (*kernelContext_4->tileA_0)[14U][_S61];
        av_14[1U] = (*kernelContext_4->tileA_0)[14U][_S61];
        float _S180 = (*kernelContext_4->tileA_0)[14U][_S63];
        av_14[2U] = (*kernelContext_4->tileA_0)[14U][_S63];
        float _S181 = (*kernelContext_4->tileA_0)[14U][_S65];
        av_14[3U] = (*kernelContext_4->tileA_0)[14U][_S65];
        thread array<float, int(4)> bv_14;
        float _S182 = (*kernelContext_4->tileB_0)[14U][tx_0];
        bv_14[0U] = (*kernelContext_4->tileB_0)[14U][tx_0];
        float _S183 = (*kernelContext_4->tileB_0)[14U][_S68];
        bv_14[1U] = (*kernelContext_4->tileB_0)[14U][_S68];
        float _S184 = (*kernelContext_4->tileB_0)[14U][_S70];
        bv_14[2U] = (*kernelContext_4->tileB_0)[14U][_S70];
        float _S185 = (*kernelContext_4->tileB_0)[14U][_S72];
        bv_14[3U] = (*kernelContext_4->tileB_0)[14U][_S72];
        acc_1[0U][0U] = fma(_S178, _S182, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S178, _S183, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S178, _S184, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S178, _S185, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S179, _S182, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S179, _S183, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S179, _S184, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S179, _S185, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S180, _S182, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S180, _S183, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S180, _S184, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S180, _S185, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S181, _S182, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S181, _S183, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S181, _S184, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S181, _S185, acc_1[3U][3U]);
        thread array<float, int(4)> av_15;
        float _S186 = (*kernelContext_4->tileA_0)[15U][ty_0];
        av_15[0U] = (*kernelContext_4->tileA_0)[15U][ty_0];
        float _S187 = (*kernelContext_4->tileA_0)[15U][_S61];
        av_15[1U] = (*kernelContext_4->tileA_0)[15U][_S61];
        float _S188 = (*kernelContext_4->tileA_0)[15U][_S63];
        av_15[2U] = (*kernelContext_4->tileA_0)[15U][_S63];
        float _S189 = (*kernelContext_4->tileA_0)[15U][_S65];
        av_15[3U] = (*kernelContext_4->tileA_0)[15U][_S65];
        thread array<float, int(4)> bv_15;
        float _S190 = (*kernelContext_4->tileB_0)[15U][tx_0];
        bv_15[0U] = (*kernelContext_4->tileB_0)[15U][tx_0];
        float _S191 = (*kernelContext_4->tileB_0)[15U][_S68];
        bv_15[1U] = (*kernelContext_4->tileB_0)[15U][_S68];
        float _S192 = (*kernelContext_4->tileB_0)[15U][_S70];
        bv_15[2U] = (*kernelContext_4->tileB_0)[15U][_S70];
        float _S193 = (*kernelContext_4->tileB_0)[15U][_S72];
        bv_15[3U] = (*kernelContext_4->tileB_0)[15U][_S72];
        acc_1[0U][0U] = fma(_S186, _S190, acc_1[0U][0U]);
        acc_1[0U][1U] = fma(_S186, _S191, acc_1[0U][1U]);
        acc_1[0U][2U] = fma(_S186, _S192, acc_1[0U][2U]);
        acc_1[0U][3U] = fma(_S186, _S193, acc_1[0U][3U]);
        acc_1[1U][0U] = fma(_S187, _S190, acc_1[1U][0U]);
        acc_1[1U][1U] = fma(_S187, _S191, acc_1[1U][1U]);
        acc_1[1U][2U] = fma(_S187, _S192, acc_1[1U][2U]);
        acc_1[1U][3U] = fma(_S187, _S193, acc_1[1U][3U]);
        acc_1[2U][0U] = fma(_S188, _S190, acc_1[2U][0U]);
        acc_1[2U][1U] = fma(_S188, _S191, acc_1[2U][1U]);
        acc_1[2U][2U] = fma(_S188, _S192, acc_1[2U][2U]);
        acc_1[2U][3U] = fma(_S188, _S193, acc_1[2U][3U]);
        acc_1[3U][0U] = fma(_S189, _S190, acc_1[3U][0U]);
        acc_1[3U][1U] = fma(_S189, _S191, acc_1[3U][1U]);
        acc_1[3U][2U] = fma(_S189, _S192, acc_1[3U][2U]);
        acc_1[3U][3U] = fma(_S189, _S193, acc_1[3U][3U]);
        threadgroup_barrier(mem_flags::mem_threadgroup);
        k0_0 = k0_0 + 16U;
    }
    for(;;)
    {
        for(;;)
        {
            for(;;)
            {
                uint _S194 = _S29 + ty_0;
                _S18 = _S194;
                _S19 = pr_0->m_2;
                if(_S194 >= (pr_0->m_2))
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S195 = _S30 + tx_0;
                            _S20 = _S195;
                            _S21 = pr_0->n_2;
                            if(_S195 >= (pr_0->n_2))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S194, _S195, acc_1[0U][0U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_0 = _S20 + 16U;
                            if(col_0 >= _S21)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S194, col_0, acc_1[0U][1U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_1 = _S20 + 32U;
                            if(col_1 >= _S21)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S194, col_1, acc_1[0U][2U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_2 = _S20 + 48U;
                            if(col_2 >= _S21)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, _S194, col_2, acc_1[0U][3U], kernelContext_4);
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
                uint r_3 = _S18 + 16U;
                if(r_3 >= _S19)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S196 = _S30 + tx_0;
                            _S22 = _S196;
                            _S23 = pr_0->n_2;
                            if(_S196 >= (pr_0->n_2))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, _S196, acc_1[1U][0U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_3 = _S22 + 16U;
                            if(col_3 >= _S23)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_3, acc_1[1U][1U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_4 = _S22 + 32U;
                            if(col_4 >= _S23)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_4, acc_1[1U][2U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_5 = _S22 + 48U;
                            if(col_5 >= _S23)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_3, col_5, acc_1[1U][3U], kernelContext_4);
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
                uint r_4 = _S18 + 32U;
                if(r_4 >= _S19)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S197 = _S30 + tx_0;
                            _S24 = _S197;
                            _S25 = pr_0->n_2;
                            if(_S197 >= (pr_0->n_2))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, _S197, acc_1[2U][0U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_6 = _S24 + 16U;
                            if(col_6 >= _S25)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_6, acc_1[2U][1U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_7 = _S24 + 32U;
                            if(col_7 >= _S25)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_7, acc_1[2U][2U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_8 = _S24 + 48U;
                            if(col_8 >= _S25)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_4, col_8, acc_1[2U][3U], kernelContext_4);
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
                uint r_5 = _S18 + 48U;
                if(r_5 >= _S19)
                {
                    break;
                }
                for(;;)
                {
                    for(;;)
                    {
                        for(;;)
                        {
                            uint _S198 = _S30 + tx_0;
                            _S26 = _S198;
                            _S27 = pr_0->n_2;
                            if(_S198 >= (pr_0->n_2))
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, _S198, acc_1[3U][0U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_9 = _S26 + 16U;
                            if(col_9 >= _S27)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_9, acc_1[3U][1U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_10 = _S26 + 32U;
                            if(col_10 >= _S27)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_10, acc_1[3U][2U], kernelContext_4);
                            break;
                        }
                        break;
                    }
                    for(;;)
                    {
                        for(;;)
                        {
                            uint col_11 = _S26 + 48U;
                            if(col_11 >= _S27)
                            {
                                break;
                            }
                            gemmStore_0(pr_0, r_5, col_11, acc_1[3U][3U], kernelContext_4);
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

[[kernel]] void gemm_grouped_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_1 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(8)]], ProblemRecord_0 device* problems_1 [[buffer(6)]], uint device* errors_2 [[buffer(7)]], half device* a_4 [[buffer(0)]], half device* b_4 [[buffer(1)]], half device* c_2 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    thread KernelContext_0 kernelContext_5;
    (&kernelContext_5)->p_0 = p_1;
    (&kernelContext_5)->problems_0 = problems_1;
    (&kernelContext_5)->errors_1 = errors_2;
    (&kernelContext_5)->a_0 = a_4;
    (&kernelContext_5)->b_0 = b_4;
    (&kernelContext_5)->c_0 = c_2;
    (&kernelContext_5)->epBias_0 = epBias_1;
    (&kernelContext_5)->epGate_0 = epGate_1;
    (&kernelContext_5)->epResidual_0 = epResidual_1;
    threadgroup array<array<float, int(64)>, int(16)> tileA_1;
    (&kernelContext_5)->tileA_0 = &tileA_1;
    threadgroup array<array<float, int(64)>, int(16)> tileB_1;
    (&kernelContext_5)->tileB_0 = &tileB_1;
    uint z_0 = group_0.z;
    if(z_0 >= (p_1->count_0))
    {
        return;
    }
    ProblemRecord_0 device* _S199 = (&kernelContext_5)->problems_0+z_0;
    ProblemRecord_0 r_6 = *_S199;
    uint _S200 = group_0.x;
    bool ok_0;
    if((_S200 * 64U) >= ((*_S199).n_1))
    {
        ok_0 = true;
    }
    else
    {
        ok_0 = (group_0.y * 64U) >= (r_6.m_1);
    }
    if(ok_0)
    {
        return;
    }
    bool transA_1 = ((&kernelContext_5)->p_0->transA_0) != 0U;
    bool transB_1 = ((&kernelContext_5)->p_0->transB_0) != 0U;
    uint _S201;
    if(transA_1)
    {
        _S201 = r_6.k_1;
    }
    else
    {
        _S201 = r_6.m_1;
    }
    uint _S202;
    if(transA_1)
    {
        _S202 = r_6.m_1;
    }
    else
    {
        _S202 = r_6.k_1;
    }
    bool _S203 = fits_0(r_6.offsetA_0, _S201, _S202, r_6.lda_1, (&kernelContext_5)->p_0->aLength_0);
    if(_S203)
    {
        if(transB_1)
        {
            _S201 = r_6.n_1;
        }
        else
        {
            _S201 = r_6.k_1;
        }
        if(transB_1)
        {
            _S202 = r_6.k_1;
        }
        else
        {
            _S202 = r_6.n_1;
        }
        bool _S204 = fits_0(r_6.offsetB_0, _S201, _S202, r_6.ldb_1, (&kernelContext_5)->p_0->bLength_0);
        ok_0 = _S204;
    }
    else
    {
        ok_0 = false;
    }
    if(ok_0)
    {
        bool _S205 = fits_0(r_6.offsetC_0, r_6.m_1, r_6.n_1, r_6.ldc_1, (&kernelContext_5)->p_0->cLength_0);
        ok_0 = _S205;
    }
    else
    {
        ok_0 = false;
    }
    if(ok_0)
    {
        ok_0 = (r_6.m_1) <= ((&kernelContext_5)->p_0->m_0);
    }
    else
    {
        ok_0 = false;
    }
    if(ok_0)
    {
        ok_0 = (r_6.n_1) <= ((&kernelContext_5)->p_0->n_0);
    }
    else
    {
        ok_0 = false;
    }
    if(ok_0)
    {
        if(((&kernelContext_5)->p_0->bias_0) == 0U)
        {
            ok_0 = true;
        }
        else
        {
            if(((&kernelContext_5)->p_0->bias_0) == 1U)
            {
                _S201 = r_6.n_1;
            }
            else
            {
                _S201 = r_6.m_1;
            }
            if(((&kernelContext_5)->p_0->bias_0) == 1U)
            {
                _S202 = r_6.n_1;
            }
            else
            {
                _S202 = r_6.m_1;
            }
            bool _S206 = fits_0(r_6.offsetBias_0, 1U, _S201, _S202, (&kernelContext_5)->p_0->biasLength_0);
            ok_0 = _S206;
        }
    }
    else
    {
        ok_0 = false;
    }
    if(!ok_0)
    {
        if(_S200 == 0U)
        {
            ok_0 = (group_0.y) == 0U;
        }
        else
        {
            ok_0 = false;
        }
        if(ok_0)
        {
            ok_0 = (local_1.x) == 0U;
        }
        else
        {
            ok_0 = false;
        }
        if(ok_0)
        {
            ok_0 = (local_1.y) == 0U;
        }
        else
        {
            ok_0 = false;
        }
        if(ok_0)
        {
            dg_report_error_0((&kernelContext_5)->errors_1, 1U, z_0);
        }
        return;
    }
    thread GemmProblem_0 pr_1;
    (&pr_1)->m_2 = r_6.m_1;
    (&pr_1)->n_2 = r_6.n_1;
    (&pr_1)->k_3 = r_6.k_1;
    (&pr_1)->lda_2 = r_6.lda_1;
    (&pr_1)->ldb_2 = r_6.ldb_1;
    (&pr_1)->ldc_2 = r_6.ldc_1;
    (&pr_1)->baseA_0 = r_6.offsetA_0;
    (&pr_1)->baseB_0 = r_6.offsetB_0;
    (&pr_1)->baseC_0 = r_6.offsetC_0;
    (&pr_1)->baseBias_0 = r_6.offsetBias_0;
    uint2 _S207 = group_0.xy;
    thread GemmProblem_0 _S208 = pr_1;
    gemmTile_0(&_S208, _S207, local_1, &kernelContext_5);
    return;
}

