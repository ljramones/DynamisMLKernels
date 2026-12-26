// The fused up/gate kernel, grouping g1c (Phase 3 item C): 1 output per 32-thread group (14,336 groups), the group-memory tree in a 512-entry array (4 KiB: a residency cap) (gemm_q4k_fused_up_gate_body.slang).
#define UG_THREADS 32
#define UG_SHUFFLE_TREE 0
#define UG_TREE_ENTRIES 512
#define UG_ENTRY gemm_q4k_fused_up_gate_g1c
#include "gemm_q4k_fused_up_gate_body.slang"
