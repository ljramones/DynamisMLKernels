// Quantized GEMV at one row, Q4_K weights: FP16 activations, FP16 C (gemm_q_skinny1_body.slang).
#define OUT_T half
#define ENTRY gemm_q_skinny1_q4k_h
#include "gemm_q_skinny1_body.slang"
