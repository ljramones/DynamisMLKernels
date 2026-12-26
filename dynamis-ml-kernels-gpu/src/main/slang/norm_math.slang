// Norms' scalar math, shared by the forward kernels (norm_body.slang, norm_rms_fast_body.slang).
#pragma once

// Fast exact mode's reciprocal square root (Norms.fixedRsqrt): the classic estimate, then three Newton steps
// y = y fma(-x/2, fl(y y), 1.5), each operation rounded as written. Subnormal x is scaled by 2^24 (the result by
// 2^12). 0 gives +inf, +inf gives 0, a negative value or NaN gives NaN.
float fixedRsqrt(float x)
{
    if (!(x > 0.0f)) return x == 0.0f ? asfloat(0x7F800000u) : asfloat(0x7FC00000u);
    if (x == asfloat(0x7F800000u)) return 0.0f;
    float scale = 1.0f;
    if (x < asfloat(0x00800000u)) { x = x * 16777216.0f; scale = 4096.0f; }
    float y = asfloat(0x5F375A86u - (asuint(x) >> 1));
    float hx = 0.5f * x;
    [ForceUnroll]
    for (int i = 0; i < 3; i++) y = y * fma(-hx, y * y, 1.5f);
    return y * scale;
}
