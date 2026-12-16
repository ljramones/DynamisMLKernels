# DynamisMLKernels 0.2.1

0.2.1 adds fast routes for single-token decode and the paged-KV and sampler work behind ExpressoInference's pipelined
decode. **No output bit changes:** every new route gives the generic kernel's bytes, in default and fast exact mode, and
the four frozen engine captures (4K and 32K, both modes, 28 logit files) are byte-identical. Contract v2 is unchanged.
Requires DynamisGPU 2.1.0 and Vectrix 5.0.0. This is the kernel set ExpressoInference 0.3.0 was qualified on.

## Fast routes (native Metal, bit-identical to the generic kernel)

Each route checks its preconditions (native Metal, 32-wide SIMD groups with shuffle, shape and alignment) and falls back
to the generic kernel when one fails; there is one refusal test per precondition. On MoltenVK and lavapipe the generic
kernels run, as before.

- **Fast RMS norm** (`norm_rms_fast_*`): every load up front, values in registers, the fixed tree in one barrier.
- **One-row SKINNY entry** (`gemm_q_skinny1_*`) for single-row Q4_K and Q6_K GEMVs, and its llama.cpp launch geometry
  (`gemm_q_skinny1g_*`: 64-thread groups, the fixed tree as shuffles), which is the default.
  `-Ddynamismlkernels.skinny1.geometry=false` selects the 256-thread entry.
- **Fused up/gate grouping g1c** is the default (3.6% faster per call at the engine's shape);
  `-Ddynamismlkernels.upgate.variant=base` runs the shipped kernel. Groupings g2 and g2c are available.
- **Single-row q|k|v kernels** (`QuantizedGemm.encodePackedQkv`, and a variant with the attention-norm prologue): one
  dispatch for the three projections of a decode step.
- **RoPE and the paged KV write folded into the one-row q|k|v projections:** available and bit-identical; ExpressoInference
  0.3.0 leaves it off.
- **Eager pipelines:** `prepare` methods create a decode call's pipeline before its first encode, so no pipeline is
  compiled inside a timed decode step.

## Paged KV and sampling (behind pipelined decode)

- **`PagedKvCache.admit`:** pages for future positions without writing KV; forks share only written pages.
- **`PagedKvCache.pagesNeeded`:** the free pages a reserve would take.
- **KV growth:** the pools grow by reallocating and copying, one at a time; the page table is extended in place when a
  sequence only gains pages, so steady-state decode allocates nothing. Recordings bound to old pools are refused.
- **`Sampler`:** each encode takes its buffers from a ring. **Fix:** a slot is reused only once DynamisGPU has retired the
  last submission that used it (a passed fence is not retirement). Before the fix, a pipelined caller could overwrite a
  slot still in flight.
- **`Embedding.encode`** reports a bad token into the encoder's error batch, so the device-side token gather allocates
  nothing per decode step.

## Not in 0.2.1 (the next DMK release)

- The SiLU floor captures (the C2.8 amendment), the sampler parameter block and the sampler finiteness check.

## Verification

- Cross-backend chain: each fast route equals the generic kernel byte for byte on Metal (and on MoltenVK where it can be
  forced); the generic kernel equals its CPU twin on Metal, MoltenVK and lavapipe (the conformance suite). Fixed-order
  conformance: 2,218 of 2,218 on each backend.
- 1B, 3B and 70B shapes: conformance only (Metal default, heavy and validation; MoltenVK forced), 0 failures.
