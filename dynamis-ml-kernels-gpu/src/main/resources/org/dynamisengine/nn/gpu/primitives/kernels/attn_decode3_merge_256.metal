#pragma METAL fp math_mode(safe)
#pragma METAL fp contract(off)
#include <metal_stdlib>
#include <metal_math>
#include <metal_texture>
using namespace metal;
constant uint fc_REPRODUCIBLE_MATH_0 [[function_constant(2)]];
constant uint REPRODUCIBLE_MATH_0 = is_function_constant_defined(fc_REPRODUCIBLE_MATH_0) ? fc_REPRODUCIBLE_MATH_0 : 0U;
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

float attentionExp_0(float x_1)
{
    float _S5;
    if(REPRODUCIBLE_MATH_0 != 0U)
    {
        _S5 = reproducibleExp_0(x_1);
    }
    else
    {
        _S5 = exp(x_1);
    }
    return _S5;
}

void treeRound_0(array<float, int(32)> thread* t_0, array<bool, int(32)> thread* live_0, uint w_0)
{
    for(;;)
    {
        int _S6;
        bool _S7;
        for(;;)
        {
            for(;;)
            {
                if(w_0 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[0U])
                {
                    _S7 = (*live_0)[w_0];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[0U] = (*t_0)[0U] + (*t_0)[w_0];
                }
                else
                {
                    if(!(*live_0)[0U])
                    {
                        (*t_0)[0U] = (*t_0)[w_0];
                    }
                }
                if((*live_0)[0U])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[w_0];
                }
                (*live_0)[0U] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_2 = 2U * w_0;
                uint b_2 = a_2 + w_0;
                if(b_2 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_2])
                {
                    _S7 = (*live_0)[b_2];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_2] = (*t_0)[a_2] + (*t_0)[b_2];
                }
                else
                {
                    if(!(*live_0)[a_2])
                    {
                        (*t_0)[a_2] = (*t_0)[b_2];
                    }
                }
                if((*live_0)[a_2])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_2];
                }
                (*live_0)[a_2] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_3 = 4U * w_0;
                uint b_3 = a_3 + w_0;
                if(b_3 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_3])
                {
                    _S7 = (*live_0)[b_3];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_3] = (*t_0)[a_3] + (*t_0)[b_3];
                }
                else
                {
                    if(!(*live_0)[a_3])
                    {
                        (*t_0)[a_3] = (*t_0)[b_3];
                    }
                }
                if((*live_0)[a_3])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_3];
                }
                (*live_0)[a_3] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_4 = 6U * w_0;
                uint b_4 = a_4 + w_0;
                if(b_4 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_4])
                {
                    _S7 = (*live_0)[b_4];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_4] = (*t_0)[a_4] + (*t_0)[b_4];
                }
                else
                {
                    if(!(*live_0)[a_4])
                    {
                        (*t_0)[a_4] = (*t_0)[b_4];
                    }
                }
                if((*live_0)[a_4])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_4];
                }
                (*live_0)[a_4] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_5 = 8U * w_0;
                uint b_5 = a_5 + w_0;
                if(b_5 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_5])
                {
                    _S7 = (*live_0)[b_5];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_5] = (*t_0)[a_5] + (*t_0)[b_5];
                }
                else
                {
                    if(!(*live_0)[a_5])
                    {
                        (*t_0)[a_5] = (*t_0)[b_5];
                    }
                }
                if((*live_0)[a_5])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_5];
                }
                (*live_0)[a_5] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_6 = 10U * w_0;
                uint b_6 = a_6 + w_0;
                if(b_6 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_6])
                {
                    _S7 = (*live_0)[b_6];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_6] = (*t_0)[a_6] + (*t_0)[b_6];
                }
                else
                {
                    if(!(*live_0)[a_6])
                    {
                        (*t_0)[a_6] = (*t_0)[b_6];
                    }
                }
                if((*live_0)[a_6])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_6];
                }
                (*live_0)[a_6] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_7 = 12U * w_0;
                uint b_7 = a_7 + w_0;
                if(b_7 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_7])
                {
                    _S7 = (*live_0)[b_7];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_7] = (*t_0)[a_7] + (*t_0)[b_7];
                }
                else
                {
                    if(!(*live_0)[a_7])
                    {
                        (*t_0)[a_7] = (*t_0)[b_7];
                    }
                }
                if((*live_0)[a_7])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_7];
                }
                (*live_0)[a_7] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_8 = 14U * w_0;
                uint b_8 = a_8 + w_0;
                if(b_8 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_8])
                {
                    _S7 = (*live_0)[b_8];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_8] = (*t_0)[a_8] + (*t_0)[b_8];
                }
                else
                {
                    if(!(*live_0)[a_8])
                    {
                        (*t_0)[a_8] = (*t_0)[b_8];
                    }
                }
                if((*live_0)[a_8])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_8];
                }
                (*live_0)[a_8] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_9 = 16U * w_0;
                uint b_9 = a_9 + w_0;
                if(b_9 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_9])
                {
                    _S7 = (*live_0)[b_9];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_9] = (*t_0)[a_9] + (*t_0)[b_9];
                }
                else
                {
                    if(!(*live_0)[a_9])
                    {
                        (*t_0)[a_9] = (*t_0)[b_9];
                    }
                }
                if((*live_0)[a_9])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_9];
                }
                (*live_0)[a_9] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_10 = 18U * w_0;
                uint b_10 = a_10 + w_0;
                if(b_10 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_10])
                {
                    _S7 = (*live_0)[b_10];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_10] = (*t_0)[a_10] + (*t_0)[b_10];
                }
                else
                {
                    if(!(*live_0)[a_10])
                    {
                        (*t_0)[a_10] = (*t_0)[b_10];
                    }
                }
                if((*live_0)[a_10])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_10];
                }
                (*live_0)[a_10] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_11 = 20U * w_0;
                uint b_11 = a_11 + w_0;
                if(b_11 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_11])
                {
                    _S7 = (*live_0)[b_11];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_11] = (*t_0)[a_11] + (*t_0)[b_11];
                }
                else
                {
                    if(!(*live_0)[a_11])
                    {
                        (*t_0)[a_11] = (*t_0)[b_11];
                    }
                }
                if((*live_0)[a_11])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_11];
                }
                (*live_0)[a_11] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_12 = 22U * w_0;
                uint b_12 = a_12 + w_0;
                if(b_12 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_12])
                {
                    _S7 = (*live_0)[b_12];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_12] = (*t_0)[a_12] + (*t_0)[b_12];
                }
                else
                {
                    if(!(*live_0)[a_12])
                    {
                        (*t_0)[a_12] = (*t_0)[b_12];
                    }
                }
                if((*live_0)[a_12])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_12];
                }
                (*live_0)[a_12] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_13 = 24U * w_0;
                uint b_13 = a_13 + w_0;
                if(b_13 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_13])
                {
                    _S7 = (*live_0)[b_13];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_13] = (*t_0)[a_13] + (*t_0)[b_13];
                }
                else
                {
                    if(!(*live_0)[a_13])
                    {
                        (*t_0)[a_13] = (*t_0)[b_13];
                    }
                }
                if((*live_0)[a_13])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_13];
                }
                (*live_0)[a_13] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_14 = 26U * w_0;
                uint b_14 = a_14 + w_0;
                if(b_14 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_14])
                {
                    _S7 = (*live_0)[b_14];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_14] = (*t_0)[a_14] + (*t_0)[b_14];
                }
                else
                {
                    if(!(*live_0)[a_14])
                    {
                        (*t_0)[a_14] = (*t_0)[b_14];
                    }
                }
                if((*live_0)[a_14])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_14];
                }
                (*live_0)[a_14] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_15 = 28U * w_0;
                uint b_15 = a_15 + w_0;
                if(b_15 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_15])
                {
                    _S7 = (*live_0)[b_15];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_15] = (*t_0)[a_15] + (*t_0)[b_15];
                }
                else
                {
                    if(!(*live_0)[a_15])
                    {
                        (*t_0)[a_15] = (*t_0)[b_15];
                    }
                }
                if((*live_0)[a_15])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_15];
                }
                (*live_0)[a_15] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        for(;;)
        {
            for(;;)
            {
                uint a_16 = 30U * w_0;
                uint b_16 = a_16 + w_0;
                if(b_16 >= 32U)
                {
                    _S6 = int(0);
                    break;
                }
                if((*live_0)[a_16])
                {
                    _S7 = (*live_0)[b_16];
                }
                else
                {
                    _S7 = false;
                }
                if(_S7)
                {
                    (*t_0)[a_16] = (*t_0)[a_16] + (*t_0)[b_16];
                }
                else
                {
                    if(!(*live_0)[a_16])
                    {
                        (*t_0)[a_16] = (*t_0)[b_16];
                    }
                }
                if((*live_0)[a_16])
                {
                    _S7 = true;
                }
                else
                {
                    _S7 = (*live_0)[b_16];
                }
                (*live_0)[a_16] = _S7;
                _S6 = int(2);
                break;
            }
            if(_S6 != int(2))
            {
                break;
            }
            _S6 = int(1);
            break;
        }
        if(_S6 != int(1))
        {
            break;
        }
        break;
    }
    return;
}

float tree32_0(const array<float, int(32)> thread* t_1, const array<bool, int(32)> thread* live_1)
{
    thread array<float, int(32)> _S8 = *t_1;
    thread array<bool, int(32)> _S9 = *live_1;
    treeRound_0(&_S8, &_S9, 1U);
    treeRound_0(&_S8, &_S9, 2U);
    treeRound_0(&_S8, &_S9, 4U);
    treeRound_0(&_S8, &_S9, 8U);
    treeRound_0(&_S8, &_S9, 16U);
    return _S8[int(0)];
}

uint qF32ToF16_0(float f_0)
{
    uint x_2 = (as_type<uint>((f_0)));
    uint sign_0 = (x_2 >> 16U) & 32768U;
    uint e_0 = (x_2 >> 23U) & 255U;
    uint mant_0 = x_2 & 8388607U;
    uint h_0;
    if(e_0 == 255U)
    {
        uint _S10 = sign_0 | 31744U;
        if(mant_0 != 0U)
        {
            h_0 = 512U | (mant_0 >> 13U);
        }
        else
        {
            h_0 = 0U;
        }
        return _S10 | h_0;
    }
    int exp_0 = int(e_0) - int(112);
    if(exp_0 >= int(31))
    {
        return sign_0 | 31744U;
    }
    bool _S11;
    if(exp_0 <= int(0))
    {
        if(exp_0 < int(-10))
        {
            return sign_0;
        }
        uint mant_1 = mant_0 | 8388608U;
        uint shift_0 = uint(int(14) - exp_0);
        uint h_1 = mant_1 >> shift_0;
        uint rem_0 = mant_1 & ((1U << shift_0) - 1U);
        uint halfway_0 = 1U << (shift_0 - 1U);
        if(rem_0 > halfway_0)
        {
            _S11 = true;
        }
        else
        {
            if(rem_0 == halfway_0)
            {
                _S11 = (h_1 & 1U) != 0U;
            }
            else
            {
                _S11 = false;
            }
        }
        if(_S11)
        {
            h_0 = h_1 + 1U;
        }
        else
        {
            h_0 = h_1;
        }
        return sign_0 | h_0;
    }
    uint h_2 = (uint(exp_0) << 10U) | (mant_0 >> 13U);
    uint rem_1 = mant_0 & 8191U;
    if(rem_1 > 4096U)
    {
        _S11 = true;
    }
    else
    {
        if(rem_1 == 4096U)
        {
            _S11 = (h_2 & 1U) != 0U;
        }
        else
        {
            _S11 = false;
        }
    }
    if(_S11)
    {
        h_0 = h_2 + 1U;
    }
    else
    {
        h_0 = h_2;
    }
    return sign_0 | h_0;
}

uint attnPack_0(float lo_0, float hi_0)
{
    return (qF32ToF16_0(lo_0)) | ((qF32ToF16_0(hi_0)) << 16U);
}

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

struct KernelContext_0
{
    Decode2Params_0 constant* p_0;
    float device* partials_0;
    uint device* o_0;
    array<float, int(32)> threadgroup* gm_0;
    array<float, int(32)> threadgroup* gw_0;
    array<float, int(257)> threadgroup* result_0;
};

[[kernel]] void attn_decode3_merge_256(uint3 group_0 [[threadgroup_position_in_grid]], uint3 local_0 [[thread_position_in_threadgroup]], Decode2Params_0 constant* p_1 [[buffer(2)]], float device* partials_1 [[buffer(0)]], uint device* o_1 [[buffer(1)]])
{
    thread KernelContext_0 kernelContext_0;
    (&kernelContext_0)->p_0 = p_1;
    (&kernelContext_0)->partials_0 = partials_1;
    (&kernelContext_0)->o_0 = o_1;
    threadgroup array<float, int(32)> gm_1;
    (&kernelContext_0)->gm_0 = &gm_1;
    threadgroup array<float, int(32)> gw_1;
    (&kernelContext_0)->gw_0 = &gw_1;
    threadgroup array<float, int(257)> result_1;
    (&kernelContext_0)->result_0 = &result_1;
    uint d_0 = local_0.x;
    uint row_0 = group_0.x;
    uint head_0 = group_0.y;
    float negInf_0 = (as_type<float>((4286578688U)));
    uint base_0 = (row_0 * p_1->heads_0 + head_0) * 32U;
    uint _S12 = 2U * p_1->queries_0 * p_1->heads_0 * 32U;
    bool _S13 = d_0 < 32U;
    if(_S13)
    {
        (*(&kernelContext_0)->gm_0)[d_0] = *((&kernelContext_0)->partials_0+2U * (base_0 + d_0));
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float _S14 = max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(max(negInf_0, (*(&kernelContext_0)->gm_0)[0U]), (*(&kernelContext_0)->gm_0)[1U]), (*(&kernelContext_0)->gm_0)[2U]), (*(&kernelContext_0)->gm_0)[3U]), (*(&kernelContext_0)->gm_0)[4U]), (*(&kernelContext_0)->gm_0)[5U]), (*(&kernelContext_0)->gm_0)[6U]), (*(&kernelContext_0)->gm_0)[7U]), (*(&kernelContext_0)->gm_0)[8U]), (*(&kernelContext_0)->gm_0)[9U]), (*(&kernelContext_0)->gm_0)[10U]), (*(&kernelContext_0)->gm_0)[11U]), (*(&kernelContext_0)->gm_0)[12U]), (*(&kernelContext_0)->gm_0)[13U]), (*(&kernelContext_0)->gm_0)[14U]), (*(&kernelContext_0)->gm_0)[15U]), (*(&kernelContext_0)->gm_0)[16U]), (*(&kernelContext_0)->gm_0)[17U]), (*(&kernelContext_0)->gm_0)[18U]), (*(&kernelContext_0)->gm_0)[19U]), (*(&kernelContext_0)->gm_0)[20U]), (*(&kernelContext_0)->gm_0)[21U]), (*(&kernelContext_0)->gm_0)[22U]), (*(&kernelContext_0)->gm_0)[23U]), (*(&kernelContext_0)->gm_0)[24U]), (*(&kernelContext_0)->gm_0)[25U]), (*(&kernelContext_0)->gm_0)[26U]), (*(&kernelContext_0)->gm_0)[27U]), (*(&kernelContext_0)->gm_0)[28U]), (*(&kernelContext_0)->gm_0)[29U]), (*(&kernelContext_0)->gm_0)[30U]), (*(&kernelContext_0)->gm_0)[31U]);
    float x_3;
    if(_S13)
    {
        if(((*(&kernelContext_0)->gm_0)[d_0]) == negInf_0)
        {
            x_3 = 0.0;
        }
        else
        {
            x_3 = attentionExp_0((*(&kernelContext_0)->gm_0)[d_0] - _S14);
        }
        (*(&kernelContext_0)->gw_0)[d_0] = x_3;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    bool _S15;
    if(d_0 <= 256U)
    {
        _S15 = _S14 != negInf_0;
    }
    else
    {
        _S15 = false;
    }
    if(_S15)
    {
        thread array<float, int(32)> t_2;
        thread array<bool, int(32)> live_2;
        bool _S16 = ((*(&kernelContext_0)->gm_0)[0U]) != negInf_0;
        live_2[0U] = _S16;
        if(_S16)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * base_0 + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + base_0 * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[0U] = x_3 * (*(&kernelContext_0)->gw_0)[0U];
        bool _S17 = ((*(&kernelContext_0)->gm_0)[1U]) != negInf_0;
        live_2[1U] = _S17;
        if(_S17)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 1U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 1U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[1U] = x_3 * (*(&kernelContext_0)->gw_0)[1U];
        bool _S18 = ((*(&kernelContext_0)->gm_0)[2U]) != negInf_0;
        live_2[2U] = _S18;
        if(_S18)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 2U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 2U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[2U] = x_3 * (*(&kernelContext_0)->gw_0)[2U];
        bool _S19 = ((*(&kernelContext_0)->gm_0)[3U]) != negInf_0;
        live_2[3U] = _S19;
        if(_S19)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 3U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 3U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[3U] = x_3 * (*(&kernelContext_0)->gw_0)[3U];
        bool _S20 = ((*(&kernelContext_0)->gm_0)[4U]) != negInf_0;
        live_2[4U] = _S20;
        if(_S20)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 4U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 4U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[4U] = x_3 * (*(&kernelContext_0)->gw_0)[4U];
        bool _S21 = ((*(&kernelContext_0)->gm_0)[5U]) != negInf_0;
        live_2[5U] = _S21;
        if(_S21)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 5U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 5U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[5U] = x_3 * (*(&kernelContext_0)->gw_0)[5U];
        bool _S22 = ((*(&kernelContext_0)->gm_0)[6U]) != negInf_0;
        live_2[6U] = _S22;
        if(_S22)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 6U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 6U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[6U] = x_3 * (*(&kernelContext_0)->gw_0)[6U];
        bool _S23 = ((*(&kernelContext_0)->gm_0)[7U]) != negInf_0;
        live_2[7U] = _S23;
        if(_S23)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 7U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 7U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[7U] = x_3 * (*(&kernelContext_0)->gw_0)[7U];
        bool _S24 = ((*(&kernelContext_0)->gm_0)[8U]) != negInf_0;
        live_2[8U] = _S24;
        if(_S24)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 8U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 8U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[8U] = x_3 * (*(&kernelContext_0)->gw_0)[8U];
        bool _S25 = ((*(&kernelContext_0)->gm_0)[9U]) != negInf_0;
        live_2[9U] = _S25;
        if(_S25)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 9U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 9U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[9U] = x_3 * (*(&kernelContext_0)->gw_0)[9U];
        bool _S26 = ((*(&kernelContext_0)->gm_0)[10U]) != negInf_0;
        live_2[10U] = _S26;
        if(_S26)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 10U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 10U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[10U] = x_3 * (*(&kernelContext_0)->gw_0)[10U];
        bool _S27 = ((*(&kernelContext_0)->gm_0)[11U]) != negInf_0;
        live_2[11U] = _S27;
        if(_S27)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 11U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 11U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[11U] = x_3 * (*(&kernelContext_0)->gw_0)[11U];
        bool _S28 = ((*(&kernelContext_0)->gm_0)[12U]) != negInf_0;
        live_2[12U] = _S28;
        if(_S28)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 12U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 12U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[12U] = x_3 * (*(&kernelContext_0)->gw_0)[12U];
        bool _S29 = ((*(&kernelContext_0)->gm_0)[13U]) != negInf_0;
        live_2[13U] = _S29;
        if(_S29)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 13U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 13U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[13U] = x_3 * (*(&kernelContext_0)->gw_0)[13U];
        bool _S30 = ((*(&kernelContext_0)->gm_0)[14U]) != negInf_0;
        live_2[14U] = _S30;
        if(_S30)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 14U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 14U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[14U] = x_3 * (*(&kernelContext_0)->gw_0)[14U];
        bool _S31 = ((*(&kernelContext_0)->gm_0)[15U]) != negInf_0;
        live_2[15U] = _S31;
        if(_S31)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 15U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 15U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[15U] = x_3 * (*(&kernelContext_0)->gw_0)[15U];
        bool _S32 = ((*(&kernelContext_0)->gm_0)[16U]) != negInf_0;
        live_2[16U] = _S32;
        if(_S32)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 16U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 16U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[16U] = x_3 * (*(&kernelContext_0)->gw_0)[16U];
        bool _S33 = ((*(&kernelContext_0)->gm_0)[17U]) != negInf_0;
        live_2[17U] = _S33;
        if(_S33)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 17U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 17U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[17U] = x_3 * (*(&kernelContext_0)->gw_0)[17U];
        bool _S34 = ((*(&kernelContext_0)->gm_0)[18U]) != negInf_0;
        live_2[18U] = _S34;
        if(_S34)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 18U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 18U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[18U] = x_3 * (*(&kernelContext_0)->gw_0)[18U];
        bool _S35 = ((*(&kernelContext_0)->gm_0)[19U]) != negInf_0;
        live_2[19U] = _S35;
        if(_S35)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 19U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 19U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[19U] = x_3 * (*(&kernelContext_0)->gw_0)[19U];
        bool _S36 = ((*(&kernelContext_0)->gm_0)[20U]) != negInf_0;
        live_2[20U] = _S36;
        if(_S36)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 20U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 20U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[20U] = x_3 * (*(&kernelContext_0)->gw_0)[20U];
        bool _S37 = ((*(&kernelContext_0)->gm_0)[21U]) != negInf_0;
        live_2[21U] = _S37;
        if(_S37)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 21U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 21U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[21U] = x_3 * (*(&kernelContext_0)->gw_0)[21U];
        bool _S38 = ((*(&kernelContext_0)->gm_0)[22U]) != negInf_0;
        live_2[22U] = _S38;
        if(_S38)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 22U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 22U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[22U] = x_3 * (*(&kernelContext_0)->gw_0)[22U];
        bool _S39 = ((*(&kernelContext_0)->gm_0)[23U]) != negInf_0;
        live_2[23U] = _S39;
        if(_S39)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 23U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 23U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[23U] = x_3 * (*(&kernelContext_0)->gw_0)[23U];
        bool _S40 = ((*(&kernelContext_0)->gm_0)[24U]) != negInf_0;
        live_2[24U] = _S40;
        if(_S40)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 24U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 24U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[24U] = x_3 * (*(&kernelContext_0)->gw_0)[24U];
        bool _S41 = ((*(&kernelContext_0)->gm_0)[25U]) != negInf_0;
        live_2[25U] = _S41;
        if(_S41)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 25U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 25U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[25U] = x_3 * (*(&kernelContext_0)->gw_0)[25U];
        bool _S42 = ((*(&kernelContext_0)->gm_0)[26U]) != negInf_0;
        live_2[26U] = _S42;
        if(_S42)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 26U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 26U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[26U] = x_3 * (*(&kernelContext_0)->gw_0)[26U];
        bool _S43 = ((*(&kernelContext_0)->gm_0)[27U]) != negInf_0;
        live_2[27U] = _S43;
        if(_S43)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 27U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 27U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[27U] = x_3 * (*(&kernelContext_0)->gw_0)[27U];
        bool _S44 = ((*(&kernelContext_0)->gm_0)[28U]) != negInf_0;
        live_2[28U] = _S44;
        if(_S44)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 28U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 28U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[28U] = x_3 * (*(&kernelContext_0)->gw_0)[28U];
        bool _S45 = ((*(&kernelContext_0)->gm_0)[29U]) != negInf_0;
        live_2[29U] = _S45;
        if(_S45)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 29U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 29U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[29U] = x_3 * (*(&kernelContext_0)->gw_0)[29U];
        bool _S46 = ((*(&kernelContext_0)->gm_0)[30U]) != negInf_0;
        live_2[30U] = _S46;
        if(_S46)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 30U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 30U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[30U] = x_3 * (*(&kernelContext_0)->gw_0)[30U];
        bool _S47 = ((*(&kernelContext_0)->gm_0)[31U]) != negInf_0;
        live_2[31U] = _S47;
        if(_S47)
        {
            if(d_0 == 256U)
            {
                x_3 = *((&kernelContext_0)->partials_0+(2U * (base_0 + 31U) + 1U));
            }
            else
            {
                x_3 = *((&kernelContext_0)->partials_0+(_S12 + (base_0 + 31U) * 256U + d_0));
            }
        }
        else
        {
            x_3 = 0.0;
        }
        t_2[31U] = x_3 * (*(&kernelContext_0)->gw_0)[31U];
        thread array<float, int(32)> _S48 = t_2;
        thread array<bool, int(32)> _S49 = live_2;
        float _S50 = tree32_0(&_S48, &_S49);
        (*(&kernelContext_0)->result_0)[d_0] = _S50;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(d_0 < 128U)
    {
        uint device* _S51 = (&kernelContext_0)->o_0+((head_0 * p_1->queries_0 + row_0) * 128U + d_0);
        uint _S52;
        if(_S14 == negInf_0)
        {
            _S52 = 0U;
        }
        else
        {
            uint _S53 = 2U * d_0;
            _S52 = attnPack_0((*(&kernelContext_0)->result_0)[_S53] / (*(&kernelContext_0)->result_0)[int(256)], (*(&kernelContext_0)->result_0)[_S53 + 1U] / (*(&kernelContext_0)->result_0)[int(256)]);
        }
        *_S51 = _S52;
    }
    return;
}

