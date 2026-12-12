// Quantized GEMM, skinny kernel, Phase 2a variant sh (prototype): FP16 activations, FP16 C.
#define IN_KIND 0
#define OUT_T half
#define ENTRY gemm_q_skinny_sh_h
#define SKINNY_SHUFFLE_TREE 1
#include "gemm_q_skinny_body.slang"
