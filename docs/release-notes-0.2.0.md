# DynamisMLKernels 0.2.0

0.2.0 implements contract v2: the inference kernels' summation orders are fixed, so outputs depend only on a computation's own inputs, never on how many rows share a pass or on the device's scheduling. Default mode is repeatable on a device; fast exact mode is the same on every device. The contract is in [`docs/primitives.md`](primitives.md#contract-v2-020). Requires DynamisGPU 2.1.0 and Vectrix 5.0.0.

## API changes

- **`Sampler` (C2.7, W4):**
  - `encode` takes each row's `Sampler.Draw`: its settings and the absolute position of the token it draws. There is also an overload for one `Settings` with one position per row.
  - The `(settings, step)` overload, keyed on (seed, row, step), is removed. A one-row call `encode(encoder, logits, token, Shape.of(1, vocab), settings, n)` still compiles, but `n` is now the token's absolute position.
  - `Sampler.reference(logits, offset, vocab, Draw)` replaces the `(…, settings, row, step)` form, and `Sampler.rand` is removed. `Sampler.gumbel(seed, position, token)` is new.
  - `Settings` rejects a temperature whose reciprocal overflows.

## Behaviour changes to check

- **Sampled tokens change; greedy doesn't (C2.7, W4).**
  - **The draw:** Gumbel-max keyed on (seed, absolute position, token id), with the kit's software exp and log. It replaces the inverse-CDF draw.
  - **Independence:** a row's token depends only on its own logits, settings and position, never on the other rows of the dispatch.
  - **Bit for bit:** every backend gives `Sampler.reference`'s token. The contract is FIXED / exact; before, it was device-ordered and bounded by exp.
  - **Top-p without top-k** is computed over the 1,024 most likely tokens, as before. It is now part of the contract and documented with how often it binds: on at most 1% of steps at T ≤ 1.0 and p ≤ 0.95 on coherent text, and often at p = 0.99 or T ≥ 1.2 (`docs/primitives.md`).
- **Quantized GEMV bits change (C2.1, W1):** a 16-accumulator summation order, the same on every device.
- **Decode attention bits change (C2.4, W2):** llama.cpp's vec-kernel arithmetic with fixed trees. Non-finite K or V written to the cache is reported (`NONFINITE_KEY` / `NONFINITE_VALUE`).
- **Prefill attention bits change (C2.5, W3):** MLX's steel attention, with safe math, contraction off and the precise exp2.

- **Fast exact mode's kernels (C2.8, W5), in reproducible mode (`KitOptions`):**
  - **`QuantizedGemm`:** runs C2.1 SKINNY for every pass of at most 16 rows, and TILED above. Before, reproducible mode pinned TILED at every size.
  - **The GEMM epilogue's SiLU and GELU:** they use the kit's software sigmoid and tanh (`ReproducibleMath`). The fused Q4_K up/gate kernel, whose SiLU is the device's, reports UNSUPPORTED there.
  - **`Norms`:** the mean is the sum times the host's fl(1/n), and the reciprocal square root is `Norms.fixedRsqrt` (three Newton steps with fma, within 2 ulp).
  - **`AttentionF16`'s flash and combine kernels:**
    - their exp has C2.4's floor, 0 below −70;
    - normalization is acc · fl(1/l), not acc / l;
    - so reproducible-mode attention outputs change bits. `AttentionF16.reproducibleReference` is their CPU twin.
  - **`Rope.Table.standard`** computes with `StrictMath`.
  - **Result:** each is bit for bit with its CPU twin on Metal, MoltenVK and lavapipe. Default mode's bits are unchanged.

## Performance

- **SKINNY passes of 2–16 rows load each weight once per 4 rows (W5).** Rows run in groups of R = 4, and the paired
  32-thread mapping reduces through a shuffle tree. This changes only the thread mapping: every row's C2.1 order, and
  so its bits, is unchanged (`skinnyEveryMappingEqualsTheC21Order`). On the Llama 3.1 8B engine (ExpressoInference, paired against
  the same engine without row groups), a 16-token append takes 0.56 of the time at 4K and 0.73–0.75 at 32K; 2- and
  4-token appends 0.96–0.99.
- **One-row passes are unchanged.** Their pipelines compile to the same GPU code as before row groups, byte for byte
  (96 pipelines checked on M4 Max: every one-row kernel, format and thread mapping, in both modes).

## Verification notes

- **The Metal shader-validation job** runs the compact counterparts of 14 staged attention kernels over 16 KB, as recorded in `docs/primitives.md`. A test fails if that set changes.
