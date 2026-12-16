// Phase 3: single-row q|k|v, q and k Q4_K, v Q6_K (gemm_qkv_single_body.slang).
#define V_FORMAT 6
#define ENTRY gemm_qkv_single_q6v
#include "gemm_qkv_single_body.slang"
