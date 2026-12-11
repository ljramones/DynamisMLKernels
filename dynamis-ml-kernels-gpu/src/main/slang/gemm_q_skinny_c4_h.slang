// Quantized GEMM, skinny kernel, Phase 2a variant c4 (prototype): FP16 activations, FP16 C.
#define IN_KIND 0
#define OUT_T half
#define ENTRY gemm_q_skinny_c4_h
#define SKINNY_CPT 4
#include "gemm_q_skinny_body.slang"
