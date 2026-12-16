# DynamisMLKernels

CPU and GPU kernels for neural network training and LLM inference: fixed-order CPU math, GEMM and quantized GEMM (Q4_0, Q4_K, Q6_K), paged FP16 attention and KV caches, RoPE, normalization, sampling and optimizers on DynamisGPU. [NNJava](https://github.com/ljramones/NNJava) (framework and GPU backend) and [ExpressoInference](https://github.com/ljramones/ExpressoInference) (Llama 3.1 inference engine) both depend on these artifacts; neither depends on the other.

## Coordinates

| Artifact | Contents | JPMS module and package |
|---|---|---|
| `org.dynamisengine:dynamis-ml-kernels-cpu:0.2.1` | Fixed-order CPU kernels (RoPE, block quantization, reductions, activations) on Vectrix | `org.dynamisengine.nn.cpu` |
| `org.dynamisengine:dynamis-ml-kernels-gpu:0.2.1` | GPU kernels, Slang sources and generated Metal/SPIR-V shaders, device routing profiles | `org.dynamisengine.nn.gpu.primitives` |

Runtime dependencies are DynamisGPU `2.1.0` (`dynamis-gpu-api`, `dynamis-gpu-kernels`) and Vectrix `5.0.0`. Releases are GitHub Maven bundles ([v0.2.1](https://github.com/ljramones/DynamisMLKernels/releases/tag/v0.2.1), Phase 3 fast routes, bit-identical; [v0.2.0](https://github.com/ljramones/DynamisMLKernels/releases/tag/v0.2.0), contract v2; [v0.1.1](https://github.com/ljramones/DynamisMLKernels/releases/tag/v0.1.1); [v0.1.0](https://github.com/ljramones/DynamisMLKernels/releases/tag/v0.1.0)); install with the bundle's `install.sh` after the parent, Vectrix and DynamisGPU bundles.

## History

These kernels began in DynamisGPU. They moved into NNJava on 2026-12-05 (`nnjava-gpu-primitives`, `nnjava-cpu-kernels`) and into this repository on 2026-12-08, so that the engine and the framework share them without depending on each other. Imported commits carry an `NNJava-Original-Commit` trailer. Java packages and module names are unchanged, so callers only change Maven coordinates:

| Before | After |
|---|---|
| `org.dynamisengine:nnjava-cpu-kernels` | `org.dynamisengine:dynamis-ml-kernels-cpu` |
| `org.dynamisengine:nnjava-gpu-primitives` | `org.dynamisengine:dynamis-ml-kernels-gpu` |

## Build and test

```sh
MAVEN_REPOSITORY=~/.m2/repository .github/scripts/install-bundles.sh   # verified Dynamis release bundles
mvn clean verify
```

A release bundle is built with `scripts/package-release.sh` (reproducible: two builds from one commit give identical assets).

Hardware conformance runs one backend at a time (`metal`, `moltenvk`, `lavapipe`) in `fidelity` or `validation` mode:

```sh
python3 tools/build_gpu_shaders.py --check       # generated shaders match the Slang sources
python3 tools/build_metal_kernels.py --check     # hand-written Metal kernels match src/main/metal
python3 tools/check_notices.py                    # third-party notices travel with the derived kernels
bash .github/scripts/gpu-conformance.sh metal fidelity
```

CI runs the portable suite on GitHub-hosted runners and the hardware conformance through DynamisGPU's reusable workflow: lavapipe, plus Metal and MoltenVK on the self-hosted M4 Max runner, which never runs code from forks. Timing gates share the host GPU lock (`/tmp/dynamis-gpu-benchmark.lock`).

Kernel numerics are contracts for both consumers. ExpressoInference qualifies its Llama 3.1 outputs byte for byte against these kernels. Note any change to results or to performance-relevant routing in the release notes, so consumers re-run their gates before upgrading.

Details: [docs/primitives.md](docs/primitives.md) (GPU kernels) and [docs/cpu-kernels.md](docs/cpu-kernels.md).

## Licence

Apache 2.0 ([LICENSE](LICENSE)). Two sets of Metal kernels in `dynamis-ml-kernels-gpu/src/main/metal` are derived from MIT-licensed projects: decode attention (`attn_decode_metal.metal`, C2.4) from llama.cpp, and default-mode prefill attention (`attn_prefill_metal.metal`, C2.5) from MLX, regenerated from an MLX v0.32.5 checkout by `tools/make_prefill_source.py`. Their notices are in [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES), which ships in every jar's `META-INF` and in the release bundle; `tools/check_notices.py` checks each derived file for its own source's notice.
