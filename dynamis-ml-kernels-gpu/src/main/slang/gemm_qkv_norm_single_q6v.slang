// Phase 3: single-row attention norm + q|k|v, v Q6_K (gemm_qkv_single_body.slang, NORM_PROLOGUE).
#define V_FORMAT 6
#define NORM_PROLOGUE 1
#define ENTRY gemm_qkv_norm_single_q6v
#include "gemm_qkv_single_body.slang"
