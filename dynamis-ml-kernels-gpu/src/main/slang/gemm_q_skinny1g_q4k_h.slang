// Quantized GEMV at one row, Q4_K weights, llama.cpp's launch geometry (64-thread groups, the shuffle tree): FP16
// activations, FP16 C (gemm_q_skinny1_body.slang).
#define SKINNY1_GEOMETRY 1
#define OUT_T half
#define ENTRY gemm_q_skinny1g_q4k_h
#include "gemm_q_skinny1_body.slang"
