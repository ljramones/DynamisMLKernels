// Quantized GEMV at one row, Q6_K weights: FP16 activations, FP16 C (gemm_q_skinny1_body.slang).
#define SKINNY1_Q6K 1
#define OUT_T half
#define ENTRY gemm_q_skinny1_q6k_h
#include "gemm_q_skinny1_body.slang"
