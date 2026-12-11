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
    array<array<float, int(16)>, int(16)> threadgroup* smallA_0;
    array<array<float, int(16)>, int(16)> threadgroup* smallB_0;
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

[[kernel]] void gemm_small_bf16_h(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], GemmParams_0 constant* p_1 [[buffer(6)]], uint device* a_4 [[buffer(0)]], uint device* b_4 [[buffer(1)]], half device* c_2 [[buffer(2)]], half device* epBias_1 [[buffer(3)]], half device* epGate_1 [[buffer(4)]], half device* epResidual_1 [[buffer(5)]])
{
    bool _S13;
    thread KernelContext_0 kernelContext_5;
    (&kernelContext_5)->p_0 = p_1;
    (&kernelContext_5)->a_0 = a_4;
    (&kernelContext_5)->b_0 = b_4;
    (&kernelContext_5)->c_0 = c_2;
    (&kernelContext_5)->epBias_0 = epBias_1;
    (&kernelContext_5)->epGate_0 = epGate_1;
    (&kernelContext_5)->epResidual_0 = epResidual_1;
    threadgroup array<array<float, int(16)>, int(16)> smallA_1;
    (&kernelContext_5)->smallA_0 = &smallA_1;
    threadgroup array<array<float, int(16)>, int(16)> smallB_1;
    (&kernelContext_5)->smallB_0 = &smallB_1;
    GemmProblem_0 _S14 = gemmBatchProblem_0(group_0.z, &kernelContext_5);
    uint tx_0 = local_0.x;
    uint ty_0 = local_0.y;
    uint row0_0 = group_0.y * 16U;
    uint col0_0 = group_0.x * 16U;
    uint k0_0 = 0U;
    float acc_1 = 0.0;
    for(;;)
    {
        if(k0_0 < (_S14.k_0))
        {
        }
        else
        {
            break;
        }
        uint gr_0 = row0_0 + ty_0;
        uint gk_0 = k0_0 + tx_0;
        uint ai_0;
        if(((&kernelContext_5)->p_0->transA_0) != 0U)
        {
            ai_0 = gk_0 * _S14.lda_0 + gr_0;
        }
        else
        {
            ai_0 = gr_0 * _S14.lda_0 + gk_0;
        }
        if(gr_0 < (_S14.m_0))
        {
            _S13 = gk_0 < (_S14.k_0);
        }
        else
        {
            _S13 = false;
        }
        float _S15;
        if(_S13)
        {
            float _S16 = loadA_0(_S14.baseA_0 + ai_0, &kernelContext_5);
            _S15 = _S16;
        }
        else
        {
            _S15 = 0.0;
        }
        (*(&kernelContext_5)->smallA_0)[tx_0][ty_0] = _S15;
        uint hk_0 = k0_0 + ty_0;
        uint gc_0 = col0_0 + tx_0;
        uint bi_0;
        if(((&kernelContext_5)->p_0->transB_0) != 0U)
        {
            bi_0 = gc_0 * _S14.ldb_0 + hk_0;
        }
        else
        {
            bi_0 = hk_0 * _S14.ldb_0 + gc_0;
        }
        bool _S17;
        if(hk_0 < (_S14.k_0))
        {
            _S17 = gc_0 < (_S14.n_0);
        }
        else
        {
            _S17 = false;
        }
        float _S18;
        if(_S17)
        {
            float _S19 = loadB_0(_S14.baseB_0 + bi_0, &kernelContext_5);
            _S18 = _S19;
        }
        else
        {
            _S18 = 0.0;
        }
        (*(&kernelContext_5)->smallB_0)[ty_0][tx_0] = _S18;
        threadgroup_barrier(mem_flags::mem_threadgroup);
        float acc_2 = fma((*(&kernelContext_5)->smallA_0)[15U][ty_0], (*(&kernelContext_5)->smallB_0)[15U][tx_0], fma((*(&kernelContext_5)->smallA_0)[14U][ty_0], (*(&kernelContext_5)->smallB_0)[14U][tx_0], fma((*(&kernelContext_5)->smallA_0)[13U][ty_0], (*(&kernelContext_5)->smallB_0)[13U][tx_0], fma((*(&kernelContext_5)->smallA_0)[12U][ty_0], (*(&kernelContext_5)->smallB_0)[12U][tx_0], fma((*(&kernelContext_5)->smallA_0)[11U][ty_0], (*(&kernelContext_5)->smallB_0)[11U][tx_0], fma((*(&kernelContext_5)->smallA_0)[10U][ty_0], (*(&kernelContext_5)->smallB_0)[10U][tx_0], fma((*(&kernelContext_5)->smallA_0)[9U][ty_0], (*(&kernelContext_5)->smallB_0)[9U][tx_0], fma((*(&kernelContext_5)->smallA_0)[8U][ty_0], (*(&kernelContext_5)->smallB_0)[8U][tx_0], fma((*(&kernelContext_5)->smallA_0)[7U][ty_0], (*(&kernelContext_5)->smallB_0)[7U][tx_0], fma((*(&kernelContext_5)->smallA_0)[6U][ty_0], (*(&kernelContext_5)->smallB_0)[6U][tx_0], fma((*(&kernelContext_5)->smallA_0)[5U][ty_0], (*(&kernelContext_5)->smallB_0)[5U][tx_0], fma((*(&kernelContext_5)->smallA_0)[4U][ty_0], (*(&kernelContext_5)->smallB_0)[4U][tx_0], fma((*(&kernelContext_5)->smallA_0)[3U][ty_0], (*(&kernelContext_5)->smallB_0)[3U][tx_0], fma((*(&kernelContext_5)->smallA_0)[2U][ty_0], (*(&kernelContext_5)->smallB_0)[2U][tx_0], fma((*(&kernelContext_5)->smallA_0)[1U][ty_0], (*(&kernelContext_5)->smallB_0)[1U][tx_0], fma((*(&kernelContext_5)->smallA_0)[0U][ty_0], (*(&kernelContext_5)->smallB_0)[0U][tx_0], acc_1))))))))))))))));
        threadgroup_barrier(mem_flags::mem_threadgroup);
        k0_0 = k0_0 + 16U;
        acc_1 = acc_2;
    }
    uint row_0 = row0_0 + ty_0;
    uint col_0 = col0_0 + tx_0;
    if(row_0 < (_S14.m_0))
    {
        _S13 = col_0 < (_S14.n_0);
    }
    else
    {
        _S13 = false;
    }
    if(_S13)
    {
        thread GemmProblem_0 _S20 = _S14;
        gemmStore_0(&_S20, row_0, col_0, acc_1, &kernelContext_5);
    }
    return;
}

