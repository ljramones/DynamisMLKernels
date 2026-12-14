// The fused up/gate kernel, grouping g2c (Phase 3 item C): 2 outputs per 64-thread group (7,168 groups), the group-memory tree in a 1,024-entry array (8 KiB: a residency cap) (gemm_q4k_fused_up_gate_body.slang).
#define UG_THREADS 64
#define UG_SHUFFLE_TREE 0
#define UG_TREE_ENTRIES 1024
#define UG_ENTRY gemm_q4k_fused_up_gate_g2c
#include "gemm_q4k_fused_up_gate_body.slang"
