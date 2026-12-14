// The fused up/gate kernel, grouping g2 (Phase 3 item C): 2 outputs per 64-thread group (7,168 groups), the tree as subgroup shuffles (gemm_q4k_fused_up_gate_body.slang).
#define UG_THREADS 64
#define UG_SHUFFLE_TREE 1
#define UG_ENTRY gemm_q4k_fused_up_gate_g2
#include "gemm_q4k_fused_up_gate_body.slang"
