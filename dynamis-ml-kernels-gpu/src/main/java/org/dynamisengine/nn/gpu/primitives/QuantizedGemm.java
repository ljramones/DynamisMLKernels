package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.AccuracyContract;
import org.dynamisengine.gpu.api.compute.kit.Checks;
import org.dynamisengine.gpu.api.compute.kit.KitOptions;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.gpu.api.compute.kit.PipelineSet;
import org.dynamisengine.gpu.api.compute.kit.ReplayBounds;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Elements;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Epilogue;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Input;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Shape;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Matrix multiply with block-quantized weights (1.9.0): {@code C = epilogue(alpha * A * W^T + beta * C)}, with A
 * ({@code m x k}) FP16 or BF16 activations, W a packed {@link QuantizedMatrix} ({@code n x k}, the weights of a linear
 * layer, as {@link Quantize} or {@link QuantizedMatrix#quantize} writes it) dequantized inside the kernel, and C in FP32
 * or FP16. The shape is a {@link GemmF16.Shape} with B transposed ({@code n} and {@code k} those of W; {@code ldb} is
 * not used), optionally a batch of A and C sharing W; the {@link GemmF16.Epilogue}s apply as in {@code GemmF16}.
 * <p>
 * <b>Why:</b> decode is limited by memory bandwidth, and 4-bit weights with block 32 take 0.28 of FP16's bytes.
 * <p>
 * <b>Accuracy.</b> Products of an activation and a code are exact in FP32, so each block's sum {@code s = sum a q}
 * depends only on its order, and the block adds {@code fl(d s)} (Q4M also {@code fl(m sum a)}) to its total; the K
 * formats (1.9.1) work by 32-element units the same way, with their sub-blocks' scales {@code D} and {@code M}. Both
 * algorithms fix every order, so the result is the same bits on every device: {@link #reference} computes them. Against
 * the FP32 product of A and the dequantized W the error is at most {@code (k + 2) 2^-24 sum |a w|} plus the blocks'
 * roundings; the quantization error itself is the format's ({@link QuantizedMatrix#errorBound}).
 */
public final class QuantizedGemm implements AutoCloseable {
    /** How the multiply is computed. */
    public enum Algorithm {
        /**
         * Decode ({@code m <= 16}), contract v2 C2.1: a row of W's units (blocks; 32 elements of a K format) goes to 16
         * accumulators (unit {@code u} to accumulator {@code u % 16}); each adds its units' terms in order, then the
         * accumulators combine in a fixed tree at strides 8, 4, 2, 1. The thread mapping is outside the order. (Through
         * 0.1.x: 32 lanes, unit {@code u} to lane {@code u % 32}.)
         */
        SKINNY,
        /** Any m: 64 x 64 tiles, each element adding its units' terms in order. */
        TILED
    }

    /** The largest m {@link Algorithm#SKINNY} computes. */
    public static final int SKINNY_MAX_M = 16;
    static final int LANES = 32, TILE = 64;
    /** Contract v2 C2.1: a row's units go to 16 accumulators (unit u to u % 16), combined at strides 8, 4, 2, 1. */
    static final int ACCUMULATORS = 16;
    /**
     * The thread mapping of every quantized GEMV (SKINNY, the fixed packed K/V and down kernels, the fused up/gate
     * kernel), which isn't part of the C2.1 order: both mappings give the same bits. One mapping per device class, the
     * same for every kernel (Phase 2a W1):
     * <ul>
     *   <li>32 threads per output, paired, on devices with 32-wide subgroups and subgroup shuffle. Threads t and t + 16
     *       compute consecutive units of accumulator t, and t takes t + 16's terms by shuffle; the loads are 0.1.x's.
     *   <li>16 threads per output elsewhere, one accumulator each.
     * </ul>
     * {@code dynamismlkernels.gemv.threads} (16 or 32) overrides it, as {@link #threadsOverride} does in tests.
     */
    static volatile int threadsOverride = Integer.getInteger("dynamismlkernels.gemv.threads", 0);

    /** Whether the device runs the paired mapping: 32-wide subgroups with shuffle. */
    static boolean pairedFits(GpuCapabilities caps) {
        return caps.minSubgroupSize() == LANES && caps.maxSubgroupSize() == LANES
                && caps.shaderFeatures().contains(GpuCapabilities.SUBGROUP_SHUFFLE);
    }

    /** Threads per output for a device: the override if set, else 32 (paired) where it fits and 16 elsewhere. */
    static int threadsFor(GpuCapabilities caps) {
        int t = threadsOverride;
        if (t == 0) return pairedFits(caps) ? 32 : 16;
        if (t != 16 && t != 32) throw new IllegalStateException("dynamismlkernels.gemv.threads must be 16 or 32: " + t);
        if (t == 32 && !pairedFits(caps)) throw new IllegalStateException("the paired mapping needs 32-wide subgroups with shuffle");
        return t;
    }

    /** SKINNY columns per 256-thread group: 256 / threads per column set, 2 columns per thread. */
    static int skinnyColumns(int threads) { return 256 / threads * 2; }

    /**
     * The SKINNY reduction tree (Phase 2a W5; Larry 2026-12-11), thread mapping only, each row's C2.1 sum unchanged:
     * "sh" runs the fixed 16-accumulator tree as subgroup shuffles (the same adds, no group barriers; the 32-thread
     * mapping only), "" through group memory. Null (default): "sh" for passes of more than one row where the 32-thread
     * mapping runs, "" otherwise, so one-row passes are untouched. {@code -Ddynamismlkernels.skinny.variant=sh|""} forces
     * one; tests set the field.
     */
    static volatile String skinnyVariant = System.getProperty("dynamismlkernels.skinny.variant");

    /** The SKINNY tree for this mapping (threads per column set) and rows tier: {@link #skinnyVariant}'s default. */
    static String skinnyTree(int threads, int tier) {
        String forced = skinnyVariant;
        if (forced != null) return forced;
        return threads == 32 && tier > 1 ? "sh" : "";
    }

    /** SKINNY columns per group. */
    static int skinnyColumns(int threads, String variant) { return 256 / threads * 2; }

    /** Whether {@code variant} supports this mapping (threads per column set). */
    static boolean skinnyVariantSupports(String variant, int threads, int tier, QuantizedMatrix w) {
        return switch (variant) {
            case "" -> true;
            case "sh" -> threads == 32;
            default -> false;
        };
    }

    /**
     * The one-row SKINNY entry (Phase 3, 2026-12-14; {@code gemm_q_skinny1_{q4k,q6k}[_h]}, gemm_q_skinny1_body.slang): the
     * same bits as the generic SKINNY at one row, the code written for that case (16-byte loads, straight-line units, the
     * scale decode in registers, the residual a specialization constant). {@code dynamismlkernels.skinny1}: {@code true}
     * (the default) takes it where {@link #path} allows, {@code false} never (the generic SKINNY everywhere, so an engine
     * arm can compare the two within one jar), {@code force} (tests only) also on devices whose reported subgroup sizes
     * merely include 32 (MoltenVK reports 4 to 32), to run its SPIR-V where the hardware's are 32 wide. Read when an
     * instance is created; tests set the field.
     */
    static volatile String skinny1Mode = System.getProperty("dynamismlkernels.skinny1", "true").trim().toLowerCase(java.util.Locale.ROOT);
    /**
     * The one-row entry's launch geometry (Phase 3 item 4, 2026-12-14): {@code dynamismlkernels.skinny1.geometry} {@code true}
     * (the default) runs {@code gemm_q_skinny1g_*}, llama.cpp's mul_mv grid (64-thread groups of 2 column sets, n / 4
     * groups) with the fixed tree as subgroup shuffles (the same adds, no group memory or barriers); {@code false} the
     * 256-thread one-row entry with the group-memory tree. Thread mapping only: the same bits. Read when an instance is
     * created; tests set the field.
     */
    static volatile String skinny1GeometryMode = System.getProperty("dynamismlkernels.skinny1.geometry", "true").trim().toLowerCase(java.util.Locale.ROOT);
    /** Columns per group of the one-row entry (the paired mapping: 8 column sets of 2), so n must be a multiple. */
    static final int SKINNY1_COLUMNS = 16;
    /** Columns per group of the one-row entry in llama.cpp's geometry (2 column sets of 2). */
    static final int SKINNY1G_COLUMNS = 4;
    /** k must be a multiple: 32 units of 32 elements, so every thread of a column set has a unit at every step. */
    static final int SKINNY1_K = 1024;
    /** A, W, C and the residual must start on 16 bytes (the uint4 views). */
    static final int SKINNY1_ALIGNMENT = 16;

    /**
     * The one-row entry's device preconditions, each required (the routing rule, the maintainer 2026-12-14 12:40: a fast
     * route runs only on the backends where its conformance test runs, checks its preconditions and falls back to the
     * generic kernel otherwise): native Metal; SIMD width 32, from the fingerprint's minimum and maximum subgroup size (the
     * kernel's 32-thread column sets are subgroups); subgroup shuffle; 256-thread groups; and this instance's mapping the
     * paired one (32 threads per output, not the 16 x 1 override). The call's own preconditions are {@link #path}'s.
     */
    static boolean skinny1Fits(Backend backend, GpuCapabilities caps, int threads) {
        return backend == Backend.METAL && caps.minSubgroupSize() == LANES && caps.maxSubgroupSize() == LANES
                && caps.shaderFeatures().contains(GpuCapabilities.SUBGROUP_SHUFFLE)
                && caps.maxGroupThreads() >= 256 && caps.maxGroupSize().x() >= 256 && threads == LANES;
    }

    /** Whether an instance on this backend and device, with this mapping, compiles the one-row entry ({@link #skinny1Mode}). */
    static boolean skinny1Compiles(Backend backend, GpuCapabilities caps, int threads) {
        return switch (skinny1Mode) {
            case "false" -> false;
            // tests only: also where the reported subgroup sizes merely include 32 (MoltenVK), to run the SPIR-V
            case "force" -> skinny1Fits(backend, caps, threads) || caps.minSubgroupSize() <= LANES && caps.maxSubgroupSize() >= LANES
                    && caps.shaderFeatures().contains(GpuCapabilities.SUBGROUP_SHUFFLE) && caps.maxGroupThreads() >= 256;
            default -> skinny1Fits(backend, caps, threads);
        };
    }

    /** The one-row entry for this format, output and geometry: gemm_q_skinny1[g]_{q4k,q6k}[_h]. */
    static String skinny1Kernel(QuantizedMatrix.Format format, Precision output, boolean geometry) {
        return "gemm_q_skinny1" + (geometry ? "g" : "") + "_" + (format == QuantizedMatrix.Format.Q6K ? "q6k" : "q4k") + (output == Precision.FP16 ? "_h" : "");
    }

    /** The thread mapping's specialization (constant 4). */
    static Map<Integer, Integer> mapping(int threads) { return Map.of(4, threads); }
    private static final List<Access> ACCESSES = List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ, Access.READ, Access.READ);

    static final String FUSED_FFN_KERNEL = "gemm_q4k_fused_up_gate";
    static final QuantizedMatrix FUSED_FFN_WEIGHTS = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 14336, 4096);
    /** 256-thread groups of the fused kernel: each computes 256 / threads up/gate pairs. */
    static Dimensions fusedGroups(int threads) { return fusedGroups(FUSED_FFN_KERNEL, threads); }
    /** Groups of a fused up/gate kernel: each computes (its group size) / threads up/gate pairs, in output order. */
    static Dimensions fusedGroups(String kernel, int threads) {
        return new Dimensions(FUSED_FFN_WEIGHTS.rows() / (GemmF16.KERNELS.localSize(kernel).x() / threads), 1, 1);
    }

    /**
     * The fused up/gate kernel's grouping of its outputs (Phase 3 item C, 2026-12-14): a thread mapping outside the
     * contract, each output's bits unchanged (C2.1 for each projection, then the fused epilogue). Each grouping runs
     * gemm_q4k_fused_up_gate_{name} (gemm_q4k_fused_up_gate_body.slang: the shipped unit loop, each output's 32 threads
     * one subgroup) and needs the paired mapping; {@code base} is the kernel shipped before it:
     * <ul>
     *   <li>{@code g1c} (the default since item C's A/B, 2026-12-14 18:00: 3.6% faster than base at the engine's shape):
     *       1 output per 32-thread group (14,336 groups), the group-memory tree in a 4 KiB array, which caps the groups
     *       resident per core, so fewer outputs are in flight and the weight reads in flight span a narrower window;
     *   <li>{@code g2c}: 2 outputs per 64-thread group, the group-memory tree in an 8 KiB array (the same cap per thread;
     *       3.5% faster);
     *   <li>{@code g2}: 2 outputs per 64-thread group (7,168 groups), the tree as subgroup shuffles (the same adds;
     *       1.0% faster);
     *   <li>{@code base}: gemm_q4k_fused_up_gate, 8 outputs per 256-thread group, 1,792 groups, the tree in group memory.
     * </ul>
     * Where a grouping's preconditions fail ({@link #upgateVariantFor}) the instance runs {@code base}.
     * {@code -Ddynamismlkernels.upgate.variant=<name>} ({@code base} for the shipped kernel). Read when an instance is
     * created; tests set the field.
     */
    static volatile String upgateVariant = System.getProperty("dynamismlkernels.upgate.variant", "g1c").trim();
    /** The fused up/gate groupings: {@code base} (gemm_q4k_fused_up_gate) first. */
    static final List<String> UPGATE_VARIANTS = List.of("base", "g2", "g1c", "g2c");

    /** The fused up/gate kernel of a grouping: gemm_q4k_fused_up_gate (base), or gemm_q4k_fused_up_gate_{variant}. */
    static String upgateKernel(String variant) { return variant.equals("base") ? FUSED_FFN_KERNEL : FUSED_FFN_KERNEL + "_" + variant; }

    /**
     * The grouping an instance runs ({@link #upgateVariant}), given its backend, capabilities and mapping. Each
     * precondition refuses a variant, which falls back to {@code base} (the shipped kernel): native Metal (where its conformance tests
     * run), 32-wide subgroups with shuffle and the paired mapping (each output's 32 threads one subgroup), and the
     * variant's group size, group memory and group count within the device's limits. The shape and alignment are the
     * fused call's own (it throws otherwise).
     */
    static String upgateVariantFor(Backend backend, GpuCapabilities caps, int threads) {
        String v = upgateVariant == null ? "g1c" : upgateVariant;
        if (!UPGATE_VARIANTS.contains(v))
            throw new IllegalStateException("dynamismlkernels.upgate.variant must be one of " + UPGATE_VARIANTS + ": \"" + v + "\"");
        if (v.equals("base") || backend != Backend.METAL || !pairedFits(caps) || threads != LANES) return "base";
        var kernel = upgateKernel(v);
        var size = GemmF16.KERNELS.localSize(kernel);
        return caps.maxGroupThreads() >= size.x() && caps.maxGroupSize().x() >= size.x()
                && caps.maxGroupSharedBytes() >= GemmF16.KERNELS.groupSharedBytes(kernel)
                && caps.maxGroupCount().x() >= fusedGroups(kernel, threads).x() ? v : "base";
    }
    private static final Shape DOWN_SHAPE = Shape.ofTransposedB(1, 4096, 14336, 1, 0);
    private static final Epilogue DOWN_EPILOGUE = Epilogue.NONE.withResidual();
    /** 64-thread groups of the fixed packed kernels: each computes 64 / threads outputs. */
    static Dimensions packedGroups(Shape s, int threads) { return new Dimensions(s.n() / (64 / threads), 1, 1); }
    private static final Shape KV_SHAPE = Shape.ofTransposedB(1, 1024, 4096, 1, 0);
    private static final byte[] NO_PARAMETERS = new byte[0];

    private final GpuDevice device;
    /** The algorithms this instance runs. */
    private final List<Algorithm> algorithms;
    /** Pipelines by algorithm, format, block size and (SKINNY) rows tier, compiled on first use. */
    private final Map<String, GpuComputePipeline> pipelines = new java.util.HashMap<>();
    private final boolean dispatch;
    private final boolean reproducible = KitOptions.current().reproducible();
    private final Set<PrimitiveRoute> routes;
    private final boolean fusedQ4k;
    private final boolean packedSingle;
    private final Input input;
    private final Precision output;
    private final ParameterLayout layout;
    private final int threads;
    /** Whether this instance takes the one-row entry where a call fits ({@link #skinny1Compiles}): FP16 input too. */
    private final boolean skinny1;
    /** Whether its one-row entry runs llama.cpp's geometry ({@link #skinny1GeometryMode}). */
    private final boolean skinny1Geometry;
    /** Whether the device meets the RoPE + KV-write fold's device preconditions ({@link #ropeKvDeviceFits}). */
    private final boolean ropeKvDevice;
    /** The fused up/gate grouping this instance runs ({@link #upgateVariantFor}). */
    private final String upgate;
    private PipelineSet placeholders;

    private QuantizedGemm(GpuDevice device, List<Algorithm> algorithms, boolean fixedDispatches, Input input, Precision output) {
        this.device = device; this.algorithms = algorithms; this.dispatch = algorithms.size() > 1; this.input = input; this.output = output;
        this.routes = PrimitiveRoute.forDevice(device);
        var caps = device.capabilities();
        this.fusedQ4k = routes.contains(PrimitiveRoute.FUSED_Q4K) && input == Input.FP16 && output == Precision.FP16
                && algorithms.contains(Algorithm.SKINNY) && fusedUpGateFits(caps);
        this.packedSingle = fixedDispatches && routes.contains(PrimitiveRoute.PACKED_PROJECTIONS)
                && input == Input.FP16 && output == Precision.FP16
                && caps.minSubgroupSize() == LANES && caps.maxSubgroupSize() == LANES
                && caps.shaderFeatures().contains(GpuCapabilities.SUBGROUP_SHUFFLE)
                && caps.maxGroupThreads() >= 64 && caps.maxGroupSize().x() >= 64
                && caps.maxGroupCount().x() >= packedGroups(DOWN_SHAPE, 16).x() && caps.maxBufferBindings() >= 5;
        this.layout = ParameterLayout.of(GemmF16.KERNELS, kernel(Algorithm.SKINNY, Input.FP16, Precision.FP32));
        this.threads = threadsFor(caps);
        this.skinny1 = input == Input.FP16 && algorithms.contains(Algorithm.SKINNY) && skinny1Compiles(device.adapter().backend(), caps, threads);
        this.skinny1Geometry = !"false".equals(skinny1GeometryMode);
        this.ropeKvDevice = ropeKvDeviceFits(device.adapter().backend(), caps, skinny1Mode);
        this.upgate = fusedQ4k ? upgateVariantFor(device.adapter().backend(), caps, threads) : "base";
    }

    /** The fused up/gate grouping this instance runs: a {@link #UPGATE_VARIANTS} name ({@code base}: gemm_q4k_fused_up_gate). */
    String upgateRoute() { return upgate; }

    /** This instance's thread mapping: threads per output of every quantized GEMV (32 paired, or 16). */
    int threads() { return threads; }

    /** Whether this instance takes the one-row entry for the calls that fit it ({@link #path}). */
    boolean skinny1Route() { return skinny1; }

    /** Whether this instance's one-row entry runs llama.cpp's geometry ({@link Path#SKINNY1G}) rather than {@link Path#SKINNY1}. */
    boolean skinny1Geometry() { return skinny1Geometry; }

    /**
     * Both algorithms, selected for the shape and packed weights by {@link #algorithm(Shape, QuantizedMatrix)}.
     * The kernels use different fixed addition orders and match their respective CPU references for exact epilogues.
     * On M4 Max, selected short batches of two or four Q6_K products can use SKINNY where AUTO previously chose
     * TILED. Their different fixed summation orders can change the output's low bits. Forcing either algorithm pins
     * its order.
     * Reproducible mode (fast exact, contract v2 C2.8) selects C2.1 SKINNY for at most 16 rows and TILED above.
     */
    public static QuantizedGemm create(GpuDevice device, Input input, Precision output) {
        return compile(device, List.of(Algorithm.SKINNY, Algorithm.TILED), false, input, output);
    }

    /**
     * Selects algorithms for fixed dispatches. Eligible single-token projections may use a shape-specific pipeline
     * and a compact binding layout. Their recordings support replay with the original parameters, groups and
     * bindings. Use {@link #create(GpuDevice, Input, Precision)} for recordings that change individual dispatch
     * arguments. Recording-level fences, names, and tags retain their usual semantics.
     */
    public static QuantizedGemm createForFixedDispatches(GpuDevice device, Input input, Precision output) {
        return compile(device, List.of(Algorithm.SKINNY, Algorithm.TILED), true, input, output);
    }

    /** One algorithm for every shape. */
    public static QuantizedGemm create(GpuDevice device, Algorithm algorithm, Input input, Precision output) {
        return compile(device, List.of(Checks.notNull(algorithm, "algorithm")), false, input, output);
    }

    private static QuantizedGemm compile(GpuDevice device, List<Algorithm> algorithms, boolean fixedDispatches, Input input, Precision output) {
        Checks.notNull(device, "device"); Checks.notNull(input, "input"); Checks.notNull(output, "output");
        if (input == Input.FP32)
            throw new ComputeException(ComputeException.Code.UNSUPPORTED, "quantized GEMM takes FP16 or BF16 activations, whose products with codes are exact");
        if (!device.capabilities().dataTypes().containsAll(types(input, output)))
            throw new ComputeException(ComputeException.Code.UNSUPPORTED, "quantized GEMM with " + input + " activations and " + output + " C needs FP16");
        long shared = GemmF16.KERNELS.groupSharedBytes(kernel(Algorithm.TILED, input, output));
        if (algorithms.contains(Algorithm.TILED) && device.capabilities().maxGroupSharedBytes() < shared)
            throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the quantized tiled GEMM needs " + shared + " bytes of group memory; the device has "
                    + device.capabilities().maxGroupSharedBytes());
        return new QuantizedGemm(device, List.copyOf(algorithms), fixedDispatches, input, output);
    }

    private static Set<String> types(Input input, Precision output) {
        return input == Input.FP16 || output == Precision.FP16 ? Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16) : Set.of(GpuCapabilities.FP32);
    }

    /**
     * Rows of A per weight load (Phase 2a W5; Larry 2026-12-11): SKINNY passes of more than one row run in groups of R
     * rows (threadgroup row y takes rows y*R .. y*R+R-1), each loading the weights once for its R rows. A thread mapping
     * outside the contract: each row's C2.1 sum is unchanged. R = 4 cut 16-row passes from 13.9-17.5x one row to
     * 5.9-8.3x. One-row passes are untouched. {@code -Ddynamismlkernels.skinny.rowsPerLoad=R} (0: one group of the rows
     * tier, the 1.x mapping); tests set the field.
     */
    static volatile int rowsPerLoad = Integer.getInteger("dynamismlkernels.skinny.rowsPerLoad", 4);

    /** The rows of A a SKINNY pipeline group computes: 1, 4 or 16, so decode holds one row of accumulators (or R). */
    static int rowsTier(int m) {
        int r = rowsPerLoad;
        if (r > 0 && m > 1) return Math.min(r, SKINNY_MAX_M);
        return m <= 1 ? 1 : m <= 4 ? 4 : SKINNY_MAX_M;
    }

    /** The SKINNY pipeline that a pass of m rows over {@code w} uses (probes: its limits). */
    GpuComputePipeline skinnyPipeline(QuantizedMatrix w, int m) { return pipeline(Algorithm.SKINNY, w, m); }

    /** The pipeline of {@code algorithm} for {@code w}'s format and block (and SKINNY's rows tier for m), compiled once. */
    private GpuComputePipeline pipeline(Algorithm algorithm, QuantizedMatrix w, int m) {
        int rows = algorithm == Algorithm.SKINNY ? rowsTier(m) : 0;
        String variant = algorithm == Algorithm.SKINNY && input == Input.FP16 ? skinnyTree(threads, rows) : "";
        if (!skinnyVariantSupports(variant, threads, rows, w))
            throw new IllegalArgumentException("SKINNY variant " + variant + " does not support threads " + threads + ", rows " + rows + ", " + w.format());
        String key = algorithm + "/" + w.format() + "/" + w.block() + "/" + rows + "/" + variant;
        var p = pipelines.get(key);
        if (p == null) {
            Map<String, Object> constants = new java.util.HashMap<>(Map.of("QFORMAT", w.format().ordinal(), "QBLOCK", w.block()));
            if (reproducible) constants.put("REPRODUCIBLE_MATH", 1);   // the mode at creation, not at this lazy compile
            if (algorithm == Algorithm.SKINNY) { constants.put("QROWS", rows); constants.put("QTPC", threads); }
            String name = variant.isEmpty() ? kernel(algorithm, input, output)
                    : "gemm_q_skinny_" + variant + (output == Precision.FP16 ? "_h" : "");
            p = device.pipeline(GemmF16.KERNELS.pipeline(name, ACCESSES, types(input, output),
                    algorithm == Algorithm.SKINNY && threads == 32 ? Set.of(GpuCapabilities.SUBGROUP_SHUFFLE) : Set.of(), constants));
            pipelines.put(key, p);
        }
        return p;
    }

    static String kernel(Algorithm algorithm, Input input, Precision output) {
        return "gemm_q_" + (algorithm == Algorithm.SKINNY ? "skinny" : "tiled") + (input == Input.BF16 ? "_bf16" : "")
                + (output == Precision.FP16 ? "_h" : "");
    }

    /**
     * The algorithm {@link #encode} runs for {@code s} with weights of a format other than Q6K. For any format use
     * {@link #algorithm(Shape, QuantizedMatrix)}.
     */
    public Algorithm algorithm(Shape s) {
        if (!dispatch) return algorithms.getFirst();
        // contract v2: C2.1 SKINNY for at most 16 rows, in reproducible mode too (fast exact, C2.8), else TILED
        return s.m() <= SKINNY_MAX_M ? Algorithm.SKINNY : Algorithm.TILED;
    }

    /** The algorithm {@link #encode} runs for {@code s} and the weights {@code w}. @since 1.15.0 */
    public Algorithm algorithm(Shape s, QuantizedMatrix w) {
        Checks.notNull(w, "weights");
        if (!dispatch) return algorithms.getFirst();
        // fast exact (C2.8): reproducible mode runs C2.1 SKINNY for every pass of at most 16 rows, TILED above
        if (reproducible) return s.m() <= SKINNY_MAX_M ? Algorithm.SKINNY : Algorithm.TILED;
        return s.m() <= skinnyMaxM(w.format(), s) ? Algorithm.SKINNY : Algorithm.TILED;
    }

    /** The ordinary AUTO row cutoff for this device and precision pair. */
    private int skinnyMaxM(QuantizedMatrix.Format format, Shape s) {
        if (routes.contains(PrimitiveRoute.Q6K_ROWS) && format == QuantizedMatrix.Format.Q6K && s.k() >= 4096 && s.k() <= 8192) {
            return m4MaxQ6kRows(input, output, device.adapter().backend(), s);
        }
        return skinnyMaxM(format, s.n());
    }

    /** Only the tested Apple device profile uses these crossovers. The input conversion affects TILED's throughput. */
    static int m4MaxQ6kRows(Input input, Precision output, Backend backend, Shape s) {
        if (s.batch() == 4 && s.n() > 1024) {
            // Native Metal's BF16 TILED falls behind at 1025 columns. On MoltenVK the first tile above 1024
            // is competitive. At 16-bit FP outputs in particular, the winning widths form an interval.
            int bfLimit = backend == Backend.METAL ? 1536 : 1344;
            if (output == Precision.FP16) bfLimit = 1152;
            if (input == Input.BF16 && s.n() <= bfLimit && (backend == Backend.METAL || s.n() >= 1089)) return SKINNY_MAX_M;
            int fpLimit = output == Precision.FP16 ? 1280 : 1152;
            if (input == Input.FP16 && s.k() >= 5632 && s.n() >= 1089 && s.n() <= fpLimit) return SKINNY_MAX_M;
        }
        boolean pair = (input == Input.FP16 && output == Precision.FP16) || (input == Input.BF16 && output == Precision.FP32);
        if (!pair) return skinnyMaxM(QuantizedMatrix.Format.Q6K, s.n());
        // More independent activation matrices share W as batch rises, giving TILED more active groups.
        int widthLimit = switch (s.batch()) {
            case 1 -> 3200;
            case 2 -> {
                if (s.k() < 5632) yield 1600;
                yield input == Input.BF16 && backend == Backend.METAL ? 2048 : 1856;
            }
            default -> 1024;
        };
        return s.n() <= widthLimit ? SKINNY_MAX_M : 13;
    }

    /**
     * The portable SKINNY row cutoff when the width of W is unknown (1.15.0). This is 13 for Q6K and 16 otherwise.
     * For the selection on an actual device and shape, use {@link #algorithm(Shape, QuantizedMatrix)}.
     */
    public static int skinnyMaxM(QuantizedMatrix.Format format) {
        return Checks.notNull(format, "format") == QuantizedMatrix.Format.Q6K ? 13 : SKINNY_MAX_M;
    }

    /**
     * The portable SKINNY row cutoff at {@code n} output columns (1.15.0). For Q6K it is 16 up to 1024 columns
     * and 13 beyond. Other formats keep 16. The measured M4 Max profile can override this baseline;
     * {@link #algorithm(Shape, QuantizedMatrix)} reports the selected algorithm including that profile.
     */
    public static int skinnyMaxM(QuantizedMatrix.Format format, int n) {
        if (n <= 0) throw new IllegalArgumentException("n must be positive: " + n);
        return Checks.notNull(format, "format") == QuantizedMatrix.Format.Q6K && n <= 1024 ? SKINNY_MAX_M : skinnyMaxM(format);
    }

    public Input input() { return input; }
    public Precision output() { return output; }

    /** Records {@code C = alpha A W^T + beta C}. */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, GpuBuffer c, Shape s) {
        return encode(encoder, a, w, packed, c, s, Epilogue.NONE, null, null, null);
    }

    /** Records {@code C = epilogue(alpha A W^T + beta C)}; the epilogue's operands as in {@code GemmF16.encode}. */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, GpuBuffer c, Shape s,
            Epilogue epilogue, GpuBuffer bias, GpuBuffer gate, GpuBuffer residual) {
        Checks.notNull(w, "weights"); Checks.notNull(s, "shape"); Checks.notNull(epilogue, "epilogue");
        if (!s.transposeB() || s.transposeA()) throw new IllegalArgumentException("the weights are W^T, A is not transposed: " + s);
        if (s.n() != w.rows() || s.k() != w.cols()) throw new IllegalArgumentException("shape " + s.n() + "x" + s.k() + " does not match the weights " + w);
        if (s.strideB() != 0 && s.batch() > 1) throw new IllegalArgumentException("a batch shares the weights: strideB must be 0");
        Algorithm run = algorithm(s, w);
        if (run == Algorithm.SKINNY && s.m() > SKINNY_MAX_M) throw new IllegalArgumentException("SKINNY needs m <= " + SKINNY_MAX_M + ": " + s);
        Checks.range(a, 0, s.aElements(), input.bytes(), "A");
        Checks.range(packed, 0, w.bytes() / 4, 4, "weights");
        Checks.range(c, 0, s.cElements(), output.bytes(), "C");
        if (a.offset() % 4 != 0 || packed.offset() % 4 != 0) throw new IllegalArgumentException("A and the weights must start on 4 bytes");
        bias = operand(bias, epilogue.bias() != Epilogue.Bias.NONE, epilogue.bias() == Epilogue.Bias.ROW ? s.m() : s.n(), "bias");
        gate = operand(gate, epilogue.gated(), s.cElements(), "gate");
        residual = operand(residual, epilogue.residual(), s.cElements(), "residual");
        var path = path(a, w, packed, c, s, epilogue, residual);
        if (path == Path.PACKED_DOWN) return encodePackedDown(encoder, a, packed, residual, c, w);
        if (path == Path.PACKED_KV) return encodePackedKv(encoder, a, packed, c, w);
        byte[] params = layout.block().u32("m", s.m()).u32("n", s.n()).u32("k", s.k()).u32("lda", s.lda()).u32("ldb", s.k())
                .u32("ldc", s.ldc()).f32("alpha", s.alpha()).f32("beta", s.beta()).bool("transB", true).u32("strideA", s.strideA())
                .u32("strideB", 0).u32("strideC", s.strideC()).bool("transA", false).u32("bias", epilogue.bias().ordinal())
                .u32("act", epilogue.activation().ordinal()).bool("gated", epilogue.gated()).bool("residual", epilogue.residual())
                .u32("qparams", w.parameterOffset() / 4).u32("qhigh", w.highOffset() / 4).bytes();
        var bindings = Map.of(0, a, 1, packed, 2, c, 3, bias, 4, gate, 5, residual);
        // the one-row entry keeps the generic kernels' six slots and parameter block (a replay edits it as it does SKINNY)
        if (path == Path.SKINNY1 || path == Path.SKINNY1G)
            return encoder.dispatch(skinny1Pipeline(w.format(), epilogue.residual(), path == Path.SKINNY1G), bindings, params,
                    new Dimensions(s.n() / (path == Path.SKINNY1G ? SKINNY1G_COLUMNS : SKINNY1_COLUMNS), 1, 1), path.label(w.format()));
        String variantNow = run == Algorithm.SKINNY && input == Input.FP16 ? skinnyTree(threads, rowsTier(s.m())) : "";
        var groups = run == Algorithm.SKINNY ? new Dimensions(Math.ceilDiv(s.n(), skinnyColumns(threads, variantNow)), Math.ceilDiv(s.m(), rowsTier(s.m())), s.batch())
                : new Dimensions(Math.ceilDiv(s.n(), TILE), Math.ceilDiv(s.m(), TILE), s.batch());
        return encoder.dispatch(pipeline(run, w, s.m()), bindings, params, groups, path.label(w.format()));
    }

    /**
     * Creates now the pipeline {@link #encode} dispatches for this call, and records nothing (Phase 3, eager pipelines: an
     * engine creates its decode pipelines when it loads, so no decode step compiles one). The arguments are encode's (the
     * bias and gate, which don't choose the kernel, left out; {@code residual} may be null without the residual epilogue),
     * and the route is encode's ({@link #path}, alignment included), so encoding the same call afterwards creates no
     * pipeline. Throws as encode does for an invalid call.
     */
    public void prepare(GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, GpuBuffer c, Shape s, Epilogue epilogue, GpuBuffer residual) {
        Checks.notNull(w, "weights"); Checks.notNull(s, "shape"); Checks.notNull(epilogue, "epilogue");
        if (!s.transposeB() || s.transposeA()) throw new IllegalArgumentException("the weights are W^T, A is not transposed: " + s);
        if (s.n() != w.rows() || s.k() != w.cols()) throw new IllegalArgumentException("shape " + s.n() + "x" + s.k() + " does not match the weights " + w);
        if (s.strideB() != 0 && s.batch() > 1) throw new IllegalArgumentException("a batch shares the weights: strideB must be 0");
        Algorithm run = algorithm(s, w);
        if (run == Algorithm.SKINNY && s.m() > SKINNY_MAX_M) throw new IllegalArgumentException("SKINNY needs m <= " + SKINNY_MAX_M + ": " + s);
        Checks.range(a, 0, s.aElements(), input.bytes(), "A");
        Checks.range(packed, 0, w.bytes() / 4, 4, "weights");
        Checks.range(c, 0, s.cElements(), output.bytes(), "C");
        if (a.offset() % 4 != 0 || packed.offset() % 4 != 0) throw new IllegalArgumentException("A and the weights must start on 4 bytes");
        if (epilogue.residual()) Checks.range(Checks.notNull(residual, "residual"), 0, s.cElements(), output.bytes(), "residual");
        var path = path(a, w, packed, c, s, epilogue, residual);
        boolean q6 = w.format() == QuantizedMatrix.Format.Q6K;
        switch (path) {
            // the kernels encodePackedDown and encodePackedKv dispatch
            case PACKED_DOWN -> fixedPipeline(q6 ? "gemm_q6k_down" : "gemm_q4k_down", w, true);
            case PACKED_KV -> fixedPipeline(q6 ? "gemm_q6k_kv" : "gemm_q4k_kv", w, false);
            case SKINNY1, SKINNY1G -> skinny1Pipeline(w.format(), epilogue.residual(), path == Path.SKINNY1G);
            case SKINNY, TILED -> pipeline(run, w, s.m());
        }
    }

    /** The kernel {@link #encode} runs for a call. */
    enum Path {
        /** {@link Algorithm#TILED}. */
        TILED,
        /** The generic SKINNY (gemm_q_skinny_body.slang). */
        SKINNY,
        /** The one-row SKINNY entry (gemm_q_skinny1_body.slang): the generic SKINNY's bits. */
        SKINNY1,
        /** The one-row SKINNY entry in llama.cpp's launch geometry (gemm_q_skinny1g_*): the same bits. */
        SKINNY1G,
        /** The fixed packed down kernel (gemm_q#k_down). */
        PACKED_DOWN,
        /** The fixed packed K/V kernel (gemm_q#k_kv). */
        PACKED_KV;

        /** The dispatch label. */
        String label(QuantizedMatrix.Format format) {
            String q = format == QuantizedMatrix.Format.Q6K ? "q6k" : "q4k";
            return switch (this) {
                case TILED -> "qgemm.tiled";
                case SKINNY -> "qgemm.skinny";
                case SKINNY1 -> "qgemm.skinny1." + q;
                case SKINNY1G -> "qgemm.skinny1g." + q;
                case PACKED_DOWN -> "qgemm.skinny." + q + ".down";
                case PACKED_KV -> "qgemm.skinny." + q + ".kv";
            };
        }
    }

    /**
     * The kernel {@link #encode} runs for this call (probes and tests read it). After TILED and the fixed packed kernels,
     * the one-row entry where the instance takes it ({@link #skinny1Route}) and the call fits: one row of one matrix,
     * Q4_K or Q6_K, n a multiple of {@value #SKINNY1_COLUMNS} and k of {@value #SKINNY1_K}, no bias, activation or gate
     * (the residual and any alpha and beta are kept), A, W, C and the residual on {@value #SKINNY1_ALIGNMENT} bytes, and
     * SKINNY's group-memory tree at one row (a forced tree variant keeps the generic kernel); else the generic SKINNY.
     * The one-row entry is {@link Path#SKINNY1G} where the instance runs llama.cpp's geometry ({@link #skinny1Geometry}).
     * {@code residual} may be null without the residual epilogue.
     */
    Path path(GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, GpuBuffer c, Shape s, Epilogue epilogue, GpuBuffer residual) {
        if (algorithm(s, w) == Algorithm.TILED) return Path.TILED;
        boolean kFormat = w.format() == QuantizedMatrix.Format.Q4K || w.format() == QuantizedMatrix.Format.Q6K;
        if (packedSingle && kFormat && a.offset() % 16 == 0 && packed.offset() % 16 == 0 && c.offset() % 2 == 0) {
            if (DOWN_SHAPE.equals(s) && DOWN_EPILOGUE.equals(epilogue) && residual.offset() % 2 == 0) return Path.PACKED_DOWN;
            if (KV_SHAPE.equals(s) && Epilogue.NONE.equals(epilogue)) return Path.PACKED_KV;
        }
        if (skinny1 && kFormat && s.m() == 1 && s.batch() == 1 && s.n() % SKINNY1_COLUMNS == 0 && s.k() % SKINNY1_K == 0
                && epilogue.bias() == Epilogue.Bias.NONE && epilogue.activation() == Epilogue.Activation.NONE && !epilogue.gated()
                && skinnyTree(threads, 1).isEmpty()
                && a.offset() % SKINNY1_ALIGNMENT == 0 && packed.offset() % SKINNY1_ALIGNMENT == 0 && c.offset() % SKINNY1_ALIGNMENT == 0
                && (!epilogue.residual() || residual.offset() % SKINNY1_ALIGNMENT == 0))
            return skinny1Geometry ? Path.SKINNY1G : Path.SKINNY1;
        return Path.SKINNY;
    }

    /** The one-row entry for this format, this instance's output and geometry and the epilogue, compiled once (probes: its limits). */
    GpuComputePipeline skinny1Pipeline(QuantizedMatrix.Format format, boolean residual) { return skinny1Pipeline(format, residual, skinny1Geometry); }

    /** The one-row entry for this format, this instance's output, the geometry and the epilogue, compiled once. */
    GpuComputePipeline skinny1Pipeline(QuantizedMatrix.Format format, boolean residual, boolean geometry) {
        String name = skinny1Kernel(format, output, geometry);
        return pipelines.computeIfAbsent("SKINNY1/" + name + "/" + residual, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ACCESSES,
                types(input, output), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE), Map.of("RESIDUAL", residual ? 1 : 0))));
    }

    private GpuCommandEncoder encodePackedKv(GpuCommandEncoder encoder, GpuBuffer a, GpuBuffer weights, GpuBuffer c,
            QuantizedMatrix w) {
        boolean q6 = w.format() == QuantizedMatrix.Format.Q6K;
        String kernel = q6 ? "gemm_q6k_kv" : "gemm_q4k_kv";
        var pipeline = fixedPipeline(kernel, w, false);
        var bindings = q6 ? Map.of(0, a, 1, weights, 2, weights, 3, c) : Map.of(0, a, 1, weights, 2, c);
        return encoder.dispatch(pipeline, bindings, NO_PARAMETERS, packedGroups(KV_SHAPE, threads), q6 ? "qgemm.skinny.q6k.kv" : "qgemm.skinny.q4k.kv");
    }

    /**
     * The RoPE + KV-write fold (Phase 3, 2026-12-14; {@link #encodeRopeKv}). {@code dynamismlkernels.fold}: {@code true}
     * (the default) folds where {@link #ropeKvPath} allows, {@code false} never ({@link #supportsRopeKv} answers false, so a
     * caller runs the separate dispatches and an engine arm can compare both within one jar). Read at each call; tests
     * set the field.
     */
    static volatile boolean foldEnabled = !"false".equalsIgnoreCase(System.getProperty("dynamismlkernels.fold", "true").trim());

    /**
     * The fold's device preconditions (the maintainer's routing rule, 2026-12-14: a fast route is enabled only on the
     * backends its conformance test runs on): native Metal, with 32-wide SIMD groups and subgroup shuffle in the device
     * fingerprint (the paired mapping). {@code dynamismlkernels.skinny1=force} (tests only) also admits a device whose
     * reported subgroup sizes include 32, which is how {@code RopeKvConformance} runs the one-row fold on MoltenVK. Elsewhere
     * {@link #supportsRopeKv} answers false and the caller runs the projection, RoPE and the KV write apart.
     */
    static boolean ropeKvDeviceFits(Backend backend, GpuCapabilities caps, String skinny1Mode) {
        if ("force".equals(skinny1Mode))
            return caps.minSubgroupSize() <= LANES && caps.maxSubgroupSize() >= LANES && caps.shaderFeatures().contains(GpuCapabilities.SUBGROUP_SHUFFLE);
        return backend == Backend.METAL && pairedFits(caps);
    }

    /** The fold's one-row SKINNY entry for this format and output: gemm_rope_kv1_{q4k,q6k}[_h]. */
    static String ropeKvKernel(QuantizedMatrix.Format format, Precision output) {
        return "gemm_rope_kv1_" + (format == QuantizedMatrix.Format.Q6K ? "q6k" : "q4k") + (output == Precision.FP16 ? "_h" : "");
    }

    /**
     * The kernel {@link #encodeRopeKv} runs for a call, or null where it doesn't fold (probes and tests read it):
     * {@link Path#PACKED_KV} (the fixed packed K/V kernel's fold, {@code gemm_q#k_kv_fold}) where this instance takes the
     * packed K/V kernel for the call's shape and the rows are k alone or v alone; {@link Path#SKINNY1} (the one-row entry's
     * fold, {@code gemm_rope_kv1_*}) where it takes the one-row entry. Both need the switch on ({@link #foldEnabled}), the
     * device preconditions ({@link #ropeKvDeviceFits}), FP16 activations, Q4_K or Q6_K weights, SKINNY for the shape, the
     * interleaved layout, a table rotating whole heads of the cache's dimension, q rows in whole heads, k and v rows each
     * zero or the cache's KV heads times the head dimension, and A and W on 16 bytes; the one-row fold also the queries on
     * 16 bytes when there are q rows.
     */
    Path ropeKvPath(GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, RopeKv.Rows rows, RopeKv.Target t) {
        if (!foldEnabled || !ropeKvDevice || input != Input.FP16) return null;
        boolean kFormat = w.format() == QuantizedMatrix.Format.Q4K || w.format() == QuantizedMatrix.Format.Q6K;
        if (!kFormat || t.layout() != Rope.Layout.INTERLEAVED || !t.wholeHeads() || rows.total() != w.rows()) return null;
        var config = t.cache().config();
        int hd = config.headDim(), kv = config.kvHeads() * hd;
        if (rows.q() % hd != 0 || (rows.k() != 0 && rows.k() != kv) || (rows.v() != 0 && rows.v() != kv)) return null;
        if (rows.q() > 0 && t.queries() == null) return null;
        if (a.offset() % 16 != 0 || packed.offset() % 16 != 0) return null;
        var shape = Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0);
        if (algorithm(shape, w) == Algorithm.TILED) return null;
        if (packedSingle && KV_SHAPE.equals(shape) && rows.q() == 0 && (rows.k() == 0) != (rows.v() == 0)) return Path.PACKED_KV;
        if (skinny1 && w.rows() % SKINNY1_COLUMNS == 0 && w.cols() % SKINNY1_K == 0 && skinnyTree(threads, 1).isEmpty()
                && (rows.q() == 0 || t.queries().offset() % SKINNY1_ALIGNMENT == 0))
            return Path.SKINNY1;
        return null;
    }

    /** Whether {@link #encodeRopeKv} folds this call (else the caller runs the projection, RoPE and the KV write apart). */
    public boolean supportsRopeKv(GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, RopeKv.Rows rows, RopeKv.Target target) {
        Checks.notNull(a, "A"); Checks.notNull(w, "weights"); Checks.notNull(packed, "weights buffer");
        Checks.notNull(rows, "rows"); Checks.notNull(target, "target");
        return ropeKvPath(a, w, packed, rows, target) != null;
    }

    /**
     * Phase 3 (the maintainer, 2026-12-14): the one-row projection {@code A W^T} (A one FP16 row of k, W n x k Q4_K or Q6_K,
     * alpha 1, beta 0, no epilogue) with RoPE and the paged KV write folded into its epilogue. W's rows are {@code rows}:
     * q rows rotated into the target's queries (this instance's C type), k rows rotated into, and v rows copied into, the
     * target's layer of the cache at its position, bit for bit this instance's {@link #encode} of the same projection,
     * then {@link Rope#encode} (interleaved, rotaryDim = headDim; q to the queries, k to a buffer) and
     * {@link PagedKvCache#write} of that k and the v rows (with an FP32 C, the k rotation rounded to FP16 as
     * {@code rope_f32_h} does and v rounded to FP16 before the write). One dispatch ({@link #ropeKvPath}); unsupported
     * calls throw {@link ComputeException.Code#UNSUPPORTED}. {@code errors} null: this call allocates its report and
     * checks it when the encoder is submitted; else the next slot of the encoder's batch.
     */
    public GpuCommandEncoder encodeRopeKv(GpuCommandEncoder encoder, GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, RopeKv.Rows rows,
            RopeKv.Target target, GpuCommandEncoder.ErrorBatch errors) {
        Checks.notNull(encoder, "encoder");
        var path = supportsRopeKv(a, w, packed, rows, target) ? ropeKvPath(a, w, packed, rows, target) : null;
        if (path == null)
            throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the RoPE + KV-write fold doesn't take " + w + " with rows " + rows
                    + (foldEnabled ? "" : " (dynamismlkernels.fold=false)"));
        target.check(1);
        Checks.range(a, 0, w.cols(), 2, "A");
        Checks.range(packed, 0, w.bytes() / 4, 4, "weights");
        if (rows.q() > 0) Checks.range(target.queries(), 0, rows.q(), output.bytes(), "queries");
        var config = target.cache().config();
        try (var write = target.cache().fusedWrite(encoder, target.layer(), target.sequence(), target.position(), 1);
             var slot = errors != null ? errors.next(encoder) : device.allocate(KernelErrors.descriptor().withLabel("rope-kv-fold-errors"))) {
            if (errors == null) encoder.resetErrors(slot);
            if (path == Path.PACKED_KV) {
                boolean q6 = w.format() == QuantizedMatrix.Format.Q6K, values = rows.v() > 0;
                String kernel = q6 ? "gemm_q6k_kv_fold" : "gemm_q4k_kv_fold";
                var pipeline = kvFoldPipeline(q6, values);
                byte[] params = ParameterLayout.of(GemmF16.KERNELS, kernel).block().u32("headDim", config.headDim()).u32("pageSize", write.pageSize())
                        .u32("position", target.position()).u32("reservedTokens", write.reservedTokens()).u32("tablePositions", target.table().positions())
                        .bytes();
                var bindings = new java.util.HashMap<Integer, GpuBuffer>();
                int at = 0;
                bindings.put(at++, a);
                bindings.put(at++, packed);
                if (q6) bindings.put(at++, packed);
                bindings.put(at++, target.positions());
                bindings.put(at++, target.tableBuffer());
                bindings.put(at++, values ? write.values() : write.keys());
                bindings.put(at++, write.table());
                bindings.put(at, slot);
                encoder.dispatch(pipeline, bindings, params, packedGroups(KV_SHAPE, threads),
                        (q6 ? "qgemm.skinny.q6k.kv" : "qgemm.skinny.q4k.kv") + (values ? ".fold-v" : ".fold-k"));
            } else {
                String kernel = ropeKvKernel(w.format(), output);
                var pipeline = ropeKv1Pipeline(w.format());
                var s = Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0);
                byte[] params = ParameterLayout.of(GemmF16.KERNELS, kernel).block().u32("m", 1).u32("n", s.n()).u32("k", s.k()).u32("lda", s.lda())
                        .u32("ldb", s.k()).u32("ldc", s.ldc()).f32("alpha", 1f).f32("beta", 0f).bool("transB", true).u32("strideA", s.strideA())
                        .u32("strideB", 0).u32("strideC", s.strideC()).bool("transA", false).u32("bias", 0).u32("act", 0).bool("gated", false)
                        .bool("residual", false).u32("qparams", w.parameterOffset() / 4).u32("qhigh", w.highOffset() / 4).u32("qRows", rows.q()).u32("kRows", rows.k()).u32("vRows", rows.v())
                        .u32("headDim", config.headDim()).u32("kvHeads", config.kvHeads()).u32("pageSize", write.pageSize())
                        .u32("position", target.position()).u32("reservedTokens", write.reservedTokens())
                        .u32("tablePositions", target.table().positions()).bytes();
                if (rows.q() == 0 && placeholders == null) placeholders = PipelineSet.compile(device, List.of());
                GpuBuffer queries = rows.q() > 0 ? target.queries() : placeholders.placeholder();
                encoder.dispatch(pipeline, Map.of(0, a, 1, packed, 2, queries, 3, target.positions(), 4, target.tableBuffer(), 5, write.keys(),
                        6, write.values(), 7, write.table(), 8, slot), params, new Dimensions(w.rows() / SKINNY1_COLUMNS, 1, 1),
                        Path.SKINNY1.label(w.format()) + ".fold");
            }
            if (errors == null) encoder.checkErrors(slot);
        }
        return encoder;
    }

    /** The fixed packed K/V kernel's fold for this format, k or v rows ({@code gemm_q#k_kv_fold}), compiled once. */
    private GpuComputePipeline kvFoldPipeline(boolean q6, boolean values) {
        String kernel = q6 ? "gemm_q6k_kv_fold" : "gemm_q4k_kv_fold";
        return pipelines.computeIfAbsent(kernel + "/" + values, key -> {
            var accesses = new java.util.ArrayList<>(List.of(Access.READ, Access.READ));
            if (q6) accesses.add(Access.READ);
            accesses.addAll(List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ, Access.READ_WRITE));
            return device.pipeline(GemmF16.KERNELS.pipeline(kernel, accesses, types(input, output), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE),
                    Map.of("TPC", threads, "FOLD_VALUES", values ? 1 : 0)));
        });
    }

    /** The one-row entry's fold for this format and this instance's output ({@code gemm_rope_kv1_*}), compiled once. */
    private GpuComputePipeline ropeKv1Pipeline(QuantizedMatrix.Format format) {
        String kernel = ropeKvKernel(format, output);
        return pipelines.computeIfAbsent("ROPEKV1/" + kernel, key -> device.pipeline(GemmF16.KERNELS.pipeline(kernel,
                List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ, Access.READ, Access.READ_WRITE, Access.READ_WRITE,
                        Access.READ, Access.READ_WRITE),
                types(input, Precision.FP16), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE))));
    }

    /**
     * Creates now the pipeline {@link #encodeRopeKv} dispatches for this call, and records nothing (Phase 3, eager
     * pipelines: an engine creates its decode pipelines when it loads, so no decode step compiles one). The route is
     * encodeRopeKv's ({@link #ropeKvPath}). False, with nothing created, where the call doesn't fold ({@link #supportsRopeKv}).
     */
    public boolean prepareRopeKv(GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, RopeKv.Rows rows, RopeKv.Target target) {
        var path = supportsRopeKv(a, w, packed, rows, target) ? ropeKvPath(a, w, packed, rows, target) : null;
        if (path == null) return false;
        if (path == Path.PACKED_KV) kvFoldPipeline(w.format() == QuantizedMatrix.Format.Q6K, rows.v() > 0);
        else ropeKv1Pipeline(w.format());
        return true;
    }

    /** The 8B shapes of the single-row q|k|v dispatch (Phase 3): q 4096 x 4096, k and v 1024 x 4096. */
    static final QuantizedMatrix QKV_Q = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 4096, 4096);
    static final QuantizedMatrix QKV_K = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 1024, 4096);

    /** Whether {@link #encodePackedQkv} runs here: the packed single-row route (native M4 Max Metal, FP16 in and out). */
    public boolean supportsPackedQkv() { return packedSingle; }

    /**
     * Phase 3 (the maintainer, 2026-12-13): the single-row q, k and v projections of the 8B shapes in one dispatch, q and k
     * Q4_K, v Q4_K or Q6_K as the checkpoint stores it. Output: 6,144 FP16 values, q's 4096, then k's 1024, then v's 1024.
     * Every row keeps the SKINNY order (contract v2 C2.1), so the bits equal the three separate SKINNY dispatches; each
     * thread reads an activation unit once for 4 rows. Requires {@link #supportsPackedQkv}; A and the packed weights on
     * 16 bytes, the output on 2.
     */
    public GpuCommandEncoder encodePackedQkv(GpuCommandEncoder encoder, GpuBuffer a, QuantizedMatrix q, GpuBuffer qPacked,
            QuantizedMatrix k, GpuBuffer kPacked, QuantizedMatrix v, GpuBuffer vPacked, GpuBuffer out) {
        if (!packedSingle) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the single-row q|k|v dispatch needs the packed-projection route");
        if (!QKV_Q.equals(q) || !QKV_K.equals(k) || v.rows() != 1024 || v.cols() != 4096
                || (v.format() != QuantizedMatrix.Format.Q4K && v.format() != QuantizedMatrix.Format.Q6K))
            throw new IllegalArgumentException("q|k|v shapes: q " + q + ", k " + k + ", v " + v);
        Checks.range(a, 0, 4096, 2, "A");
        Checks.range(qPacked, 0, q.bytes() / 4, 4, "q weights");
        Checks.range(kPacked, 0, k.bytes() / 4, 4, "k weights");
        Checks.range(vPacked, 0, v.bytes() / 4, 4, "v weights");
        Checks.range(out, 0, 6144, 2, "output");
        if (a.offset() % 16 != 0 || qPacked.offset() % 16 != 0 || kPacked.offset() % 16 != 0 || vPacked.offset() % 16 != 0 || out.offset() % 2 != 0)
            throw new IllegalArgumentException("A and the weights must start on 16 bytes, the output on 2");
        boolean q6 = v.format() == QuantizedMatrix.Format.Q6K;
        var pipeline = packedQkvPipeline(q, k, v);
        // 64-thread groups of 16 rows (4 lane sets of 16 threads, 4 rows each)
        return encoder.dispatch(pipeline, Map.of(0, a, 1, qPacked, 2, kPacked, 3, vPacked, 4, out), NO_PARAMETERS, new Dimensions(6144 / 16, 1, 1),
                q6 ? "qgemm.qkv.q6v" : "qgemm.qkv.q4v");
    }

    /**
     * Phase 3 (design note section 3a): {@link #encodePackedQkv} with the attention RMS norm folded in. {@code x} is the
     * residual row (FP16, 4096), {@code normWeights} the norm's FP32 weights. Every group recomputes the norm exactly as
     * {@link Norms} does for one row (its 256-partial tree, its mean and rsqrt or fixed rsqrt in reproducible mode, its
     * FP16 rounding), so the q|k|v bits equal norm then the three SKINNY projections.
     */
    public GpuCommandEncoder encodePackedQkvNorm(GpuCommandEncoder encoder, GpuBuffer x, GpuBuffer normWeights, float eps,
            QuantizedMatrix q, GpuBuffer qPacked, QuantizedMatrix k, GpuBuffer kPacked, QuantizedMatrix v, GpuBuffer vPacked, GpuBuffer out) {
        if (!packedSingle) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the single-row q|k|v dispatch needs the packed-projection route");
        if (!QKV_Q.equals(q) || !QKV_K.equals(k) || v.rows() != 1024 || v.cols() != 4096
                || (v.format() != QuantizedMatrix.Format.Q4K && v.format() != QuantizedMatrix.Format.Q6K))
            throw new IllegalArgumentException("q|k|v shapes: q " + q + ", k " + k + ", v " + v);
        Checks.range(x, 0, 4096, 2, "x");
        Checks.range(normWeights, 0, 4096, 4, "norm weights");
        Checks.range(qPacked, 0, q.bytes() / 4, 4, "q weights");
        Checks.range(kPacked, 0, k.bytes() / 4, 4, "k weights");
        Checks.range(vPacked, 0, v.bytes() / 4, 4, "v weights");
        Checks.range(out, 0, 6144, 2, "output");
        if (x.offset() % 16 != 0 || qPacked.offset() % 16 != 0 || kPacked.offset() % 16 != 0 || vPacked.offset() % 16 != 0
                || normWeights.offset() % 4 != 0 || out.offset() % 2 != 0)
            throw new IllegalArgumentException("x and the weights must start on 16 bytes, the norm weights on 4, the output on 2");
        String kernel = v.format() == QuantizedMatrix.Format.Q6K ? "gemm_qkv_norm_single_q6v" : "gemm_qkv_norm_single_q4v";
        var pipeline = packedQkvNormPipeline(v);
        byte[] params = ParameterLayout.of(GemmF16.KERNELS, kernel).block().f32("eps", eps).f32("invN", 1f / 4096).bytes();
        return encoder.dispatch(pipeline, Map.of(0, x, 1, qPacked, 2, kPacked, 3, vPacked, 4, out, 5, normWeights), params,
                new Dimensions(6144 / 16, 1, 1), v.format() == QuantizedMatrix.Format.Q6K ? "qgemm.qkvnorm.q6v" : "qgemm.qkvnorm.q4v");
    }

    /** The single-row q|k|v kernel for v's format ({@code gemm_qkv_single_q#v}), compiled once. */
    private GpuComputePipeline packedQkvPipeline(QuantizedMatrix q, QuantizedMatrix k, QuantizedMatrix v) {
        String kernel = v.format() == QuantizedMatrix.Format.Q6K ? "gemm_qkv_single_q6v" : "gemm_qkv_single_q4v";
        return pipelines.computeIfAbsent(kernel, name -> {
            var library = GemmF16.KERNELS;
            var slots = List.of(new BindingLayout.BufferBinding(0, Access.READ, 2L * 4096), new BindingLayout.BufferBinding(1, Access.READ, q.bytes()),
                    new BindingLayout.BufferBinding(2, Access.READ, k.bytes()), new BindingLayout.BufferBinding(3, Access.READ, v.bytes()),
                    new BindingLayout.BufferBinding(4, Access.WRITE, 2L * 6144));
            return device.pipeline(new PipelineDescriptor(library.bundle(name), library.entryPoint(name), new BindingLayout(slots, 0),
                    library.localSize(name), Map.of(), types(input, output), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE),
                    PrimitiveReplayBounds.fixed(16, 16, 16, 16, 2)));
        });
    }

    /** The single-row q|k|v kernel with the attention norm folded in, for v's format ({@code gemm_qkv_norm_single_q#v}), compiled once. */
    private GpuComputePipeline packedQkvNormPipeline(QuantizedMatrix v) {
        String kernel = v.format() == QuantizedMatrix.Format.Q6K ? "gemm_qkv_norm_single_q6v" : "gemm_qkv_norm_single_q4v";
        return pipelines.computeIfAbsent(kernel, name -> device.pipeline(GemmF16.KERNELS.pipeline(name,
                List.of(Access.READ, Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ), types(input, output),
                Set.of(GpuCapabilities.SUBGROUP_SHUFFLE), reproducible ? Map.of("REPRODUCIBLE_MATH", 1) : Map.of())));
    }

    /** The shapes {@link #encodePackedQkv} and {@link #encodePackedQkvNorm} take. */
    private void checkPackedQkv(QuantizedMatrix q, QuantizedMatrix k, QuantizedMatrix v) {
        if (!packedSingle) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the single-row q|k|v dispatch needs the packed-projection route");
        if (!QKV_Q.equals(q) || !QKV_K.equals(k) || v.rows() != 1024 || v.cols() != 4096
                || (v.format() != QuantizedMatrix.Format.Q4K && v.format() != QuantizedMatrix.Format.Q6K))
            throw new IllegalArgumentException("q|k|v shapes: q " + q + ", k " + k + ", v " + v);
    }

    /**
     * Creates now the pipeline {@link #encodePackedQkv} dispatches for these weights, and records nothing (eager pipelines).
     * Throws as encodePackedQkv does where the route or the shapes don't fit.
     */
    public void preparePackedQkv(QuantizedMatrix q, QuantizedMatrix k, QuantizedMatrix v) {
        checkPackedQkv(q, k, v);
        packedQkvPipeline(q, k, v);
    }

    /**
     * Creates now the pipeline {@link #encodePackedQkvNorm} dispatches for these weights, and records nothing (eager
     * pipelines). Throws as encodePackedQkvNorm does where the route or the shapes don't fit.
     */
    public void preparePackedQkvNorm(QuantizedMatrix q, QuantizedMatrix k, QuantizedMatrix v) {
        checkPackedQkv(q, k, v);
        packedQkvNormPipeline(v);
    }

    private GpuComputePipeline fixedPipeline(String kernel, QuantizedMatrix w, boolean residual) {
        var specialization = mapping(threads);
        return pipelines.computeIfAbsent(kernel, name -> {
            var slots = new java.util.ArrayList<BindingLayout.BufferBinding>();
            slots.add(new BindingLayout.BufferBinding(0, Access.READ, 2L * w.cols()));
            slots.add(new BindingLayout.BufferBinding(1, Access.READ, w.bytes()));
            if (w.format() == QuantizedMatrix.Format.Q6K)
                slots.add(new BindingLayout.BufferBinding(2, Access.READ, w.bytes()));
            if (residual) slots.add(new BindingLayout.BufferBinding(slots.size(), Access.READ, 2L * w.rows()));
            slots.add(new BindingLayout.BufferBinding(slots.size(), Access.WRITE, 2L * w.rows()));
            var library = GemmF16.KERNELS;
            return device.pipeline(new PipelineDescriptor(library.bundle(name), library.entryPoint(name),
                    new BindingLayout(slots, 0), library.localSize(name), specialization, types(input, output),
                    Set.of(GpuCapabilities.SUBGROUP_SHUFFLE), packedReplayBounds(w.format(), residual)));
        });
    }

    private static ReplayBounds packedReplayBounds(QuantizedMatrix.Format format,
            boolean residual) {
        if (format == QuantizedMatrix.Format.Q4K)
            return residual ? PrimitiveReplayBounds.fixed(16, 16, 2, 2) : PrimitiveReplayBounds.fixed(4, 4, 2);
        return residual ? PrimitiveReplayBounds.fixed(16, 16, 4, 2, 2) : PrimitiveReplayBounds.fixed(16, 16, 4, 2);
    }

    /** One output per 32 threads (paired) or 16 threads. Q6_K reads its high bits and scales through a second view of the same weights. */
    private GpuCommandEncoder encodePackedDown(GpuCommandEncoder encoder, GpuBuffer a, GpuBuffer weights, GpuBuffer residual,
            GpuBuffer c, QuantizedMatrix w) {
        boolean q6 = w.format() == QuantizedMatrix.Format.Q6K;
        String kernel = q6 ? "gemm_q6k_down" : "gemm_q4k_down";
        var pipeline = fixedPipeline(kernel, w, true);
        var bindings = q6 ? Map.of(0, a, 1, weights, 2, weights, 3, residual, 4, c) : Map.of(0, a, 1, weights, 2, residual, 3, c);
        return encoder.dispatch(pipeline, bindings, NO_PARAMETERS, packedGroups(DOWN_SHAPE, threads), q6 ? "qgemm.skinny.q6k.down" : "qgemm.skinny.q4k.down");
    }

    /**
     * Experimental native M4 Max single-row FFN dispatch for FP16 activations and output. Each of the two
     * 14336-by-4096 Q4_K projections takes its SKINNY reduction order. The up product rounds to FP16,
     * exactly as if it had been stored; the gate applies SiLU in FP32, multiplies by that rounded up value,
     * then rounds the final result to FP16. Input and the two packed-weight views require 16-byte alignment.
     */
    public GpuCommandEncoder encodeFusedQ4kUpGate(GpuCommandEncoder encoder, GpuBuffer input, QuantizedMatrix up,
            GpuBuffer upPacked, QuantizedMatrix gate, GpuBuffer gatePacked, GpuBuffer output) {
        if (!supportsFusedQ4kUpGate())
            throw new ComputeException(ComputeException.Code.UNSUPPORTED, "fused Q4_K up/gate requires an opted-in profile and compatible FP16 SKINNY pipeline");
        // its SiLU is the device's exp: fast exact mode runs the separate projections with the fixed epilogue
        if (reproducible) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "fused Q4_K up/gate is not fixed-order (reproducible mode)");
        if (!FUSED_FFN_WEIGHTS.equals(up) || !FUSED_FFN_WEIGHTS.equals(gate))
            throw new IllegalArgumentException("both FFN weights must be Q4_K, 14336 rows by 4096 columns");
        Checks.range(input, 0, up.cols(), this.input.bytes(), "input");
        Checks.range(upPacked, 0, up.bytes() / 16, 16, "up weights");
        Checks.range(gatePacked, 0, gate.bytes() / 16, 16, "gate weights");
        Checks.range(output, 0, up.rows(), this.output.bytes(), "output");
        if (input.offset() % 16 != 0 || upPacked.offset() % 16 != 0 || gatePacked.offset() % 16 != 0 || output.offset() % 2 != 0)
            throw new IllegalArgumentException("fused up/gate needs 16-byte-aligned inputs and FP16-aligned output");
        // the grouping (upgateVariant) changes the kernel and grid only; every grouping keeps the label
        String kernel = upgateKernel(upgate);
        var pipeline = fusedUpGatePipeline();
        return encoder.dispatch(pipeline, Map.of(0, input, 1, upPacked, 2, gatePacked, 3, output),
                NO_PARAMETERS, fusedGroups(kernel, threads), "qgemm.skinny.q4k.fused-up-gate");
    }

    /** Whether this instance can run the profiled single-token fused projection. */
    public boolean supportsFusedQ4kUpGate() { return fusedQ4k; }

    /** This instance's fused up/gate grouping ({@link #upgateKernel}), compiled once. */
    private GpuComputePipeline fusedUpGatePipeline() {
        return pipelines.computeIfAbsent(upgateKernel(upgate), name -> device.pipeline(fusedUpGateDescriptor(name, threads)));
    }

    /**
     * Creates now the pipeline {@link #encodeFusedQ4kUpGate} dispatches, and records nothing (eager pipelines). False, with
     * nothing created, where encodeFusedQ4kUpGate refuses with UNSUPPORTED (no fused route here, or reproducible mode).
     */
    public boolean prepareFusedQ4kUpGate() {
        if (!supportsFusedQ4kUpGate() || reproducible) return false;
        fusedUpGatePipeline();
        return true;
    }

    static boolean fusedUpGateFits(GpuCapabilities caps) {
        // Each of the 256 lanes stores a float2 in shared memory. All four slots are storage buffers.
        return caps.dataTypes().containsAll(types(Input.FP16, Precision.FP16))
                && caps.maxGroupThreads() >= 256 && caps.maxGroupSize().x() >= 256
                && caps.maxGroupSharedBytes() >= 256L * 2 * Float.BYTES
                && caps.maxGroupCount().x() >= fusedGroups(16).x() && caps.maxBufferBindings() >= 4
                && caps.maxBufferBytes() >= FUSED_FFN_WEIGHTS.bytes() && caps.maxStorageRange() >= FUSED_FFN_WEIGHTS.bytes();
    }

    static PipelineDescriptor fusedUpGateDescriptor(int threads) { return fusedUpGateDescriptor(FUSED_FFN_KERNEL, threads); }

    /** A fused up/gate kernel's pipeline: the shipped kernel takes the mapping (constant 4); a grouping variant is paired only. */
    static PipelineDescriptor fusedUpGateDescriptor(String kernel, int threads) {
        var weights = FUSED_FFN_WEIGHTS;
        var slots = List.of(new BindingLayout.BufferBinding(0, Access.READ, 2L * weights.cols()),
                new BindingLayout.BufferBinding(1, Access.READ, weights.bytes()),
                new BindingLayout.BufferBinding(2, Access.READ, weights.bytes()),
                new BindingLayout.BufferBinding(3, Access.WRITE, 2L * weights.rows()));
        var kernels = GemmF16.KERNELS;
        return new PipelineDescriptor(kernels.bundle(kernel), kernels.entryPoint(kernel),
                new BindingLayout(slots, 0), kernels.localSize(kernel), kernel.equals(FUSED_FFN_KERNEL) ? mapping(threads) : Map.of(),
                types(Input.FP16, Precision.FP16), Set.of(), PrimitiveReplayBounds.fixed(16, 16, 16, 2));
    }

    private GpuBuffer operand(GpuBuffer buffer, boolean used, long elements, String name) {
        if (!used) {
            if (buffer != null) throw new IllegalArgumentException(name + " given, but the epilogue does not use it");
            if (placeholders == null) placeholders = PipelineSet.compile(device, List.of());
            return placeholders.placeholder();
        }
        if (buffer == null) throw new IllegalArgumentException("the epilogue needs " + name);
        Checks.range(buffer, 0, elements, output.bytes(), name);
        return buffer;
    }

    // --- the CPU reference -----------------------------------------------------------------------------------------

    /** Elements per unit, which the algorithms deal out and add terms by: a block, or 32 elements of a K format. */
    static int unit(QuantizedMatrix w) { return w.format().kQuant() ? 32 : w.block(); }

    /**
     * {@code acc} plus unit {@code u}'s term(s) for row i of A (matrix z) and row j of W: {@code fl(d s)},
     * {@code fl(fl(d s) + fl(m sum a))} (Q4M), {@code fl(fl(D s) - fl(M sum a))} (Q4K, Q5K), or for Q6K its two
     * sub-blocks' {@code fl(D s)} added in turn; each {@code s = sum a q} in order of k, the products exact.
     */
    private static float addUnit(float acc, Elements a, QuantizedMatrix w, byte[] packed, Shape s, int z, int i, int j, int u) {
        var f = w.format();
        int size = unit(w), parts = f == QuantizedMatrix.Format.Q6K ? 2 : 1, part = size / parts;
        for (int h = 0; h < parts; h++) {
            float sum = 0, sumA = 0;
            int c0 = u * size + h * part;
            for (int t = 0; t < part; t++) {
                float av = a.at(s.aIndex(z, i, c0 + t));
                sumA = sumA + av;
                sum = Math.fma(av, (float) w.code(packed, j, c0 + t), sum);   // an exact product
            }
            float term;
            if (f.kQuant()) {
                float[] dm = w.subBlockScale(packed, j, c0);
                term = dm[0] * sum;
                if (f != QuantizedMatrix.Format.Q6K) term = term - dm[1] * sumA;
            } else {
                term = w.parameter(packed, j, u, 0) * sum;
                if (f == QuantizedMatrix.Format.Q4M) term = term + w.parameter(packed, j, u, 1) * sumA;
            }
            acc = acc + term;
        }
        return acc;
    }

    private static float sum(Algorithm algorithm, Elements a, QuantizedMatrix w, byte[] packed, Shape s, int z, int i, int j) {
        int units = w.cols() / unit(w);
        if (algorithm == Algorithm.TILED) {
            float acc = 0;
            for (int u = 0; u < units; u++) acc = addUnit(acc, a, w, packed, s, z, i, j, u);
            return acc;
        }
        float[] part = new float[ACCUMULATORS];
        for (int u = 0; u < units; u++) part[u % ACCUMULATORS] = addUnit(part[u % ACCUMULATORS], a, w, packed, s, z, i, j, u);
        for (int wd = ACCUMULATORS / 2; wd > 0; wd /= 2) for (int t = 0; t < wd; t++) part[t] += part[t + wd];
        return part[0];
    }

    /**
     * The CPU result of {@code algorithm} with an FP32 C, bit for bit on every device:
     * {@code C = epilogue(fl(fl(alpha acc) + fl(beta c)))}, with {@code acc} the algorithm's sum of block terms. The
     * epilogue's GELU and SiLU use {@code Math.exp} (the device's {@code exp} differs; see {@code GemmF16}).
     */
    public static void reference(Algorithm algorithm, Elements a, QuantizedMatrix w, byte[] packed, float[] c, Shape s, Epilogue epilogue,
            float[] bias, float[] gate, float[] residual) {
        for (int z = 0; z < s.batch(); z++) {
            for (int i = 0; i < s.m(); i++) {
                for (int j = 0; j < s.n(); j++) {
                    float acc = sum(algorithm, a, w, packed, s, z, i, j);
                    int idx = (int) s.cIndex(z, i, j);
                    float r = s.beta() == 0 ? s.alpha() * acc : s.alpha() * acc + s.beta() * c[idx];
                    GemmF16.Operand b = bias == null ? x -> { throw new IllegalArgumentException("bias missing"); } : x -> bias[x];
                    c[idx] = GemmF16.epilogue(r, i, j, idx, epilogue, b, gate == null ? null : x -> gate[x], residual == null ? null : x -> residual[x]);
                }
            }
        }
    }

    /** As {@link #reference} with an FP16 C and FP16 epilogue operands (raw bits), rounded once to half. */
    public static void referenceF16(Algorithm algorithm, Elements a, QuantizedMatrix w, byte[] packed, short[] c, Shape s, Epilogue epilogue,
            short[] bias, short[] gate, short[] residual) {
        for (int z = 0; z < s.batch(); z++) {
            for (int i = 0; i < s.m(); i++) {
                for (int j = 0; j < s.n(); j++) {
                    float acc = sum(algorithm, a, w, packed, s, z, i, j);
                    int idx = (int) s.cIndex(z, i, j);
                    float r = s.beta() == 0 ? s.alpha() * acc : s.alpha() * acc + s.beta() * Float.float16ToFloat(c[idx]);
                    GemmF16.Operand b = bias == null ? x -> { throw new IllegalArgumentException("bias missing"); } : x -> Float.float16ToFloat(bias[x]);
                    c[idx] = Float.floatToFloat16(GemmF16.epilogue(r, i, j, idx, epilogue, b, gate == null ? null : x -> Float.float16ToFloat(gate[x]),
                            residual == null ? null : x -> Float.float16ToFloat(residual[x])));
                }
            }
        }
    }

    /** The contract of {@code algorithm} with {@code input} activations, writing {@code output} through {@code epilogue}. */
    public static AccuracyContract contract(Algorithm algorithm, Input input, Precision output, Epilogue epilogue) {
        String order = algorithm == Algorithm.SKINNY
                ? "FP32: per block s = sum a q in order of k (exact products), then fl(d s) [+ fl(m sum a)]; blocks to 16 accumulators (block u to u % 16), each in order, then a fixed tree at strides 8, 4, 2, 1 (contract v2 C2.1)"
                : "FP32: per block s = sum a q in order of k (exact products), then fl(d s) [+ fl(m sum a)]; blocks in order";
        String bound = "against A times the dequantized W: |C - exact| <= (k + 2) 2^-24 sum |a w|"
                + (epilogue.equals(Epilogue.NONE) ? "" : "; then the epilogue in FP32") + (output == Precision.FP16 ? "; then one rounding to half" : "");
        var b = epilogue.exact() ? new AccuracyContract.Bound(AccuracyContract.Bound.Kind.EXACT, 0, "bit for bit QuantizedGemm.reference; " + bound)
                : AccuracyContract.Bound.formula(bound + "; GELU and SiLU use the device's exp");
        return new AccuracyContract("QuantizedGemm " + algorithm + ", " + input + " activations, " + output + " C", List.of(input.name(), "Q8/Q4/Q4M blocks"),
                order, output + ", epilogue(fl(fl(alpha acc) + fl(beta c)))", AccuracyContract.Order.FIXED, b, "QuantizedGemm.reference");
    }

    @Override public void close() {
        var all = new java.util.ArrayList<AutoCloseable>(pipelines.values());
        all.add(placeholders);
        PipelineSet.closeAll(all.toArray(AutoCloseable[]::new));
    }
}
