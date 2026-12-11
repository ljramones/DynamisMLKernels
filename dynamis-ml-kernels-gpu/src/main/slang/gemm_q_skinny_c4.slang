// Quantized GEMM, skinny kernel, Phase 2a variant c4 (prototype): FP16 activations, FP32 C.
#define IN_KIND 0
#define OUT_T float
#define ENTRY gemm_q_skinny_c4
#define SKINNY_CPT 4
#include "gemm_q_skinny_body.slang"
