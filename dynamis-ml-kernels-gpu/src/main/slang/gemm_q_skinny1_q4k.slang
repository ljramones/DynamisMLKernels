// Quantized GEMV at one row, Q4_K weights: FP16 activations, FP32 C (gemm_q_skinny1_body.slang).
#define OUT_T float
#define ENTRY gemm_q_skinny1_q4k
#include "gemm_q_skinny1_body.slang"
