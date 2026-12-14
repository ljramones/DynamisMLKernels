// Test probe (Phase 3 item C): grouping g2c of the fused up/gate kernel storing each output's two FP32 sums.
#define UG_THREADS 64
#define UG_SHUFFLE_TREE 0
#define UG_TREE_ENTRIES 1024
#define UG_SUMS 1
#define UG_ENTRY ug_sums_g2c
#include "gemm_q4k_fused_up_gate_body.slang"
