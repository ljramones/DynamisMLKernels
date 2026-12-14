#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
float jmax_0(float a_0, float b_0)
{
    if(a_0 != a_0)
    {
        return a_0;
    }
    bool _S1;
    if(a_0 == 0.0)
    {
        _S1 = b_0 == 0.0;
    }
    else
    {
        _S1 = false;
    }
    if(_S1)
    {
        _S1 = (as_type<uint>((a_0))) == 2147483648U;
    }
    else
    {
        _S1 = false;
    }
    if(_S1)
    {
        return b_0;
    }
    float _S2;
    if(a_0 >= b_0)
    {
        _S2 = a_0;
    }
    else
    {
        _S2 = b_0;
    }
    return _S2;
}

float jmin_0(float a_1, float b_1)
{
    if(a_1 != a_1)
    {
        return a_1;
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
        _S3 = (as_type<uint>((b_1))) == 2147483648U;
    }
    else
    {
        _S3 = false;
    }
    if(_S3)
    {
        return b_1;
    }
    float _S4;
    if(a_1 <= b_1)
    {
        _S4 = a_1;
    }
    else
    {
        _S4 = b_1;
    }
    return _S4;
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

float evaluate_0(uint fn_0, float x_1)
{
    switch(fn_0)
    {
    case 0U:
        {
            float _S5;
            if(x_1 < -70.0)
            {
                _S5 = 0.0;
            }
            else
            {
                _S5 = reproducibleExp_0(x_1);
            }
            return _S5;
        }
    case 1U:
        {
            return exp2(x_1 * 1.4426950216293335);
        }
    case 2U:
        {
            return exp(x_1);
        }
    default:
        {
            return (as_type<float>((2143289344U)));
        }
    }
}

struct ProbeParams_0
{
    uint fn_1;
    uint base_0;
    uint stride_0;
    uint count_0;
    uint gridX_0;
};

struct KernelContext_0
{
    ProbeParams_0 constant* p_0;
    uint device* outBits_0;
};

[[kernel]] void expProbe(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], ProbeParams_0 constant* p_1 [[buffer(1)]], uint device* outBits_1 [[buffer(0)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->outBits_0 = outBits_1;
    uint i_0 = (group_0.y * p_1->gridX_0 + group_0.x) * 64U + local_0.x;
    if(i_0 >= (p_1->count_0))
    {
        return;
    }
    *((&kernelContext_0)->outBits_0+i_0) = (as_type<uint>((evaluate_0((&kernelContext_0)->p_0->fn_1, (as_type<float>(((&kernelContext_0)->p_0->base_0 + i_0 * (&kernelContext_0)->p_0->stride_0)))))));
    return;
}

