#pragma once
#include "dynamis/reproducible.slang"

// Specialization keeps software transcendentals out of the throughput pipeline.
[vk::constant_id(2)] const uint REPRODUCIBLE_MATH = 0;
float attentionExp(float x) { return REPRODUCIBLE_MATH != 0 ? reproducibleExp(x) : exp(x); }
float attentionLog(float x) { return REPRODUCIBLE_MATH != 0 ? reproducibleLog(x) : log(x); }
// The fused attention's P and range weights (attn_flash_body, attn_combine_body; fast exact, C2.8): in reproducible
// mode the kit's exp with C2.4's floor, 0 below -70. Below about -87 the software exp is subnormal, which devices may
// flush, so the floor keeps the bits independent of a device's denormal handling.
float flashExp(float x) { return REPRODUCIBLE_MATH != 0 ? (x < -70.0f ? 0.0f : reproducibleExp(x)) : exp(x); }
// O = acc / l (fused attention): in reproducible mode acc * fl(1 / l). The reciprocal is checked correctly rounded on
// [1, 131072] on every backend (ReproducibleMathGpuTest); l lies in [1, keys] wherever this is used.
float attentionNormalize(float acc, float l) { return REPRODUCIBLE_MATH != 0 ? acc * (1.0f / l) : acc / l; }
