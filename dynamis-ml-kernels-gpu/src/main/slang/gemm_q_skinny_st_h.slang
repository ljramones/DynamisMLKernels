// Quantized GEMM, skinny kernel, Phase 2a variant st (prototype): FP16 activations, FP16 C.
#define IN_KIND 0
#define OUT_T half
#define ENTRY gemm_q_skinny_st_h
#define SKINNY_STAGE_A 1
#include "gemm_q_skinny_body.slang"
