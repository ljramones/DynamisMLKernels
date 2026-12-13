// Phase 3: single-row q|k|v, q and k Q4_K, v Q4_K (gemm_qkv_single_body.slang).
#define V_FORMAT 4
#define ENTRY gemm_qkv_single_q4v
#include "gemm_qkv_single_body.slang"
