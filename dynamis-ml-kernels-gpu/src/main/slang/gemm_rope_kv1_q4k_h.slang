// The RoPE + KV-write fold on the one-row SKINNY entry, Q4_K weights: FP16 activations, FP16 C (gemm_q_skinny1_body.slang).
#define ROPE_KV 1
#define OUT_T half
#define ENTRY gemm_rope_kv1_q4k_h
#include "gemm_q_skinny1_body.slang"
