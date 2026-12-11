// Quantized GEMM, skinny kernel, Phase 2a variant st (prototype): FP16 activations, FP32 C.
#define IN_KIND 0
#define OUT_T float
#define ENTRY gemm_q_skinny_st
#define SKINNY_STAGE_A 1
#include "gemm_q_skinny_body.slang"
