// Quantized GEMM, skinny kernel, Phase 2a variant c8 (prototype): FP16 activations, FP16 C.
#define IN_KIND 0
#define OUT_T half
#define ENTRY gemm_q_skinny_c8_h
#define SKINNY_CPT 8
#include "gemm_q_skinny_body.slang"
