// Test probe (Phase 3 item C): the shipped grouping of the fused up/gate kernel (8 outputs per 256-thread group, the
// group-memory tree) through gemm_q4k_fused_up_gate_body.slang, storing each output's two FP32 sums.
#define UG_THREADS 256
#define UG_SHUFFLE_TREE 0
#define UG_SUMS 1
#define UG_ENTRY ug_sums_256
#include "gemm_q4k_fused_up_gate_body.slang"
