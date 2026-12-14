package org.dynamisengine.nn.gpu.primitives;

import java.util.ArrayList;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.ComputeException;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.KernelLibrary;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.gpu.api.compute.kit.DeviceFingerprint;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.vectrix.core.ReproducibleMath;

/**
 * Decode attention for passes of 1–16 query rows: contract v2's C2.4 (Phase 2a W2). This class holds the contract's
 * specification, its CPU twin {@link #reference}, which every device kernel equals bit for bit.
 * <p>
 * <b>The order</b> is derived from llama.cpp's Metal decode kernel ({@code kernel_flash_attn_ext_vec}, MIT, commit
 * 1579b025) with every arithmetic site fixed; {@link #reference} states it. Exponentials are the kit's software exp in
 * every mode (D5), so the result is the same on every device.
 * <p>
 * <b>The kernels</b> ({@link #encode}): per NSG class of the pass's rows, a stream kernel with one group per
 * (workgroup, query head, rows) and a SIMD group per stream; then the level-2 merge per (query head, row).
 * <ul>
 *   <li><b>Metal:</b> llama.cpp's kernels adapted to the contract ({@code src/main/metal/attn_decode_metal.metal}, MIT;
 *       see THIRD-PARTY-NOTICES). A group takes one or two rows of one NSG class ({@link #rowsPerGroup}, llama.cpp's
 *       tuned choice; the mapping is outside the contract). <b>The shared KV read</b> (Phase 3, 2026-12-14): with
 *       {@value #SHARED_HEADS} query heads per KV head, a group per (row, KV head) serves the KV head's
 *       {@value #SHARED_HEADS} query heads, in one of two mappings ({@link SharedKv}); each head's arithmetic is
 *       unchanged, so are the bits. <b>Off by default</b> ({@code -Ddynamismlkernels.attention.sharedKv}): the first
 *       mapping measured slower at every depth (2026-12-14 standalone window: +0.98 to +5.5 ms/token from 1K to 32K
 *       keys), and the second is not timed yet. Where opted in, it runs where its preconditions hold
 *       ({@link #sharedKvRefusal}: native Metal, SIMD width 32, the GQA factor, the shape); elsewhere one group per
 *       query head.
 *   <li><b>Fixed 32-wide subgroups</b> (Vulkan): the Slang kernels {@code attn_decode3_*}, one row per group.
 *   <li><b>Elsewhere</b> (MoltenVK, lavapipe): the portable Slang kernels {@code attn_decode3p_*}, without subgroup
 *       operations: a 32-thread workgroup per stream, exchanges through group memory, the same order.
 * </ul>
 * Every implementation's conformance also runs on Metal, so none can drift. C2.4 is defined with fused multiply-adds, so
 * every implementation requires {@code GpuCapabilities.FUSED_FMA}, which DynamisGPU measures by running an fma that one
 * rounding and two roundings answer differently (not from the driver's report); a device measuring two roundings is not
 * supported.
 * <p>
 * <b>Finite keys and values.</b> With finite K/V, rows are invariant; non-finite K/V is detected at write
 * ({@link PagedKvCache#write} fails the submission, {@link PagedKvCache#NONFINITE_KEY}, {@link PagedKvCache#NONFINITE_VALUE}).
 * The Metal kernels clamp value loads past a row's end to its group's last key (weight 0, and 0 times NaN is NaN), so a
 * non-finite value there could otherwise reach the other row of a pair. The check covers keys too: an additive mask
 * (llama.cpp's) turns a non-finite key's score into NaN rather than minus infinity.
 */
public final class DecodeAttention implements AutoCloseable {
    /** C2.4 (Larry, 2026-12-09): keys per chunk, and the groups of streams (workgroups). */
    public static final int CHUNK = 32, GROUPS = 32;

    /** NSG(n), llama.cpp's rule on the row's own n: 1, doubled while 2 * 32 * NSG * 32 < n, at most 4. */
    public static int subStreams(int keys) {
        int nsg = 1;
        while (2 * GROUPS * nsg * CHUNK < keys && nsg < 4) nsg *= 2;
        return nsg;
    }

    /** The row's streams: 32 * NSG(n); chunk c goes to stream c mod streams, group t / NSG, sub-stream t mod NSG. */
    public static int streams(int keys) { return GROUPS * subStreams(keys); }

    /** The implementations: llama.cpp's kernels adapted to C2.4 (Metal), the Slang kernels (32-wide subgroups), the portable ones. */
    enum Kernels { METAL, SLANG, PORTABLE }

    /** Test override of the implementation ({@code dynamismlkernels.attention.kernels}: metal, slang or portable); null: by device. */
    static volatile Kernels kernelsOverride = parse(System.getProperty("dynamismlkernels.attention.kernels"));
    /** Test override of the Metal kernels' rows per group ({@code dynamismlkernels.attention.rowsPerGroup}: 1 or 2); 0: the table. */
    static volatile int rowsOverride = Integer.getInteger("dynamismlkernels.attention.rowsPerGroup", 0);

    /** Query heads per KV head served by one group of the shared-KV-read kernels ({@code attn_decode_metal_*_kv4}). */
    public static final int SHARED_HEADS = 4;

    /**
     * Group memory of the shared-KV-read stream kernels at head dimension {@code d} (64 or 128) and {@code nsg} streams, in
     * bytes (attn_decode_metal.metal's SMEM): the 4 query rows, then per SIMD group its scores and O. Both mappings take the
     * same: the kv4 kernel's SIMD groups hold 4 rows each, the kvg4 kernel has 4 heads' SIMD groups of 1 row.
     */
    static long sharedKvGroupBytes(int d, int nsg) {
        int p = (d + 127) / 128 * 128, q = SHARED_HEADS;
        return 2L * (q * p + nsg * 4 * q * CHUNK + 2 * nsg * q * p);
    }

    /** Threads per group of the shared-KV-read stream kernel: 32 NSG (kv4) or 4 x 32 NSG (kvg4). */
    static int sharedKvGroupThreads(SharedKv mode, int nsg) { return mode == SharedKv.GROUPS ? SHARED_HEADS * 32 * nsg : 32 * nsg; }

    /** The shared KV read's mappings (Phase 3, 2026-12-14); every one gives the same bits. */
    enum SharedKv {
        /** One group per query head (the shipped mapping; the default). */
        OFF,
        /** {@code attn_decode_metal_*_kv4}: the KV head's 4 query heads are the rows of each SIMD group (measured slower). */
        ROWS,
        /** {@code attn_decode_metal_*_kvg4} (MLX's sdpa_vector shape): 4 heads x NSG SIMD groups, one per (head, stream). */
        GROUPS;

        /** {@code off}/{@code false} (the default), {@code rows}, {@code groups}/{@code true}. */
        static SharedKv parse(String v) {
            return switch (v == null ? "off" : v.trim().toLowerCase(java.util.Locale.ROOT)) {
                case "off", "false" -> OFF;
                case "rows" -> ROWS;
                case "groups", "true" -> GROUPS;
                default -> throw new IllegalArgumentException("dynamismlkernels.attention.sharedKv must be off, rows or groups: " + v);
            };
        }
    }

    /**
     * Which shared-KV-read mapping the Metal kernels take where it applies (heads = {@value #SHARED_HEADS} kvHeads and no
     * forced rows per group): {@code dynamismlkernels.attention.sharedKv}, default off (not timed faster yet).
     */
    static volatile SharedKv sharedKv = SharedKv.parse(System.getProperty("dynamismlkernels.attention.sharedKv", "off"));

    private static Kernels parse(String name) {
        return name == null ? null : Kernels.valueOf(name.toUpperCase(java.util.Locale.ROOT));
    }

    /** The Metal implementation's kernels (tools/build_metal_kernels.py). */
    static final KernelLibrary METAL_KERNELS = KernelLibrary.load(DecodeAttention.class, "kernels-metal", "kernels.properties",
            "dynamisgpu.primitives.", PrimitiveReplayBounds::forKernel);

    private static final List<Access> ATTEND = List.of(Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ);
    private static final List<Access> MERGE = List.of(Access.READ, Access.WRITE);
    private static final Set<String> SUBGROUPS = Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC);

    private final GpuDevice device;
    private final DeviceFingerprint fingerprint;
    private final Kernels kernels;
    private final boolean supported;
    private final Map<String, GpuComputePipeline> pipelines = new HashMap<>();
    private boolean closed;

    private DecodeAttention(GpuDevice device) {
        this.device = device;
        this.fingerprint = DeviceFingerprint.of(device);
        boolean metal = device.adapter().backend() == Backend.METAL;
        var override = kernelsOverride;
        var caps = device.capabilities();
        boolean fixed32 = caps.minSubgroupSize() == 32 && caps.maxSubgroupSize() == 32 && caps.shaderFeatures().containsAll(SUBGROUPS);
        this.kernels = override != null ? override : metal ? Kernels.METAL : fixed32 ? Kernels.SLANG : Kernels.PORTABLE;
        boolean fp16 = caps.dataTypes().contains(GpuCapabilities.FP16), fused = caps.shaderFeatures().contains(GpuCapabilities.FUSED_FMA);
        boolean simd32 = caps.minSubgroupSize() == 32 && caps.maxSubgroupSize() == 32 && caps.shaderFeatures().containsAll(SUBGROUPS) && fp16;
        this.supported = fused && switch (kernels) {
            case METAL -> metal && simd32 && caps.maxGroupThreads() >= 1024 && caps.maxGroupSize().x() >= 1024;
            case SLANG -> simd32 && caps.maxGroupThreads() >= 288 && caps.maxGroupSize().x() >= 288;
            case PORTABLE -> fp16 && caps.maxGroupThreads() >= 32 && caps.maxGroupSize().x() >= 32;
        };
    }

    /** Decode attention on {@code device}, FP16 output, with the software exp (bit-identical to {@link #reference}). */
    public static DecodeAttention create(GpuDevice device) {
        return new DecodeAttention(java.util.Objects.requireNonNull(device, "device"));
    }

    /** Whether this device runs the kernels (each implementation's needs, and a fused fma). */
    public boolean supported() { return supported; }

    /** The implementation in use. */
    Kernels kernels() { return kernels; }

    /**
     * Records C2.4 for a pass of {@code queries} rows (1 to 16) of {@code sequence}, whose {@code tokens()} keys include
     * the pass: row r attends keys 0 .. tokens - queries + r. Q and O are {@code [heads][queries][headDim]} FP16. The
     * cache's pages hold a multiple of 32 keys.
     *
     * @param window 0, or each row attends only its last {@code window} keys
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence,
            GpuBuffer o, int heads, int queries, int window, float scale) {
        if (closed) throw new IllegalStateException("closed");
        if (!supported) throw new ComputeException(ComputeException.Code.UNSUPPORTED,
                "C2.4 decode attention needs a fused fma and Metal, 32-wide subgroups or the portable kernels' features");
        var c = cache.config();
        int kvHeads = c.kvHeads(), d = c.headDim(), keys = sequence.tokens();
        if (d != 64 && d != 128 && d != 256) throw new IllegalArgumentException("head dimension must be 64, 128 or 256: " + d);
        if (heads % kvHeads != 0) throw new IllegalArgumentException("heads " + heads + " for " + kvHeads + " KV heads");
        if (queries < 1 || queries > 16 || keys < queries) throw new IllegalArgumentException(queries + " rows over " + keys + " keys");
        if (window < 0) throw new IllegalArgumentException("window " + window);
        if (c.pageSize() % CHUNK != 0) throw new IllegalArgumentException("page size must be a multiple of " + CHUNK + ": " + c.pageSize());
        try (var partials = device.allocate(new BufferDescriptor(partialsBytes(heads, queries, d), EnumSet.of(BufferUsage.STORAGE), Placement.PRIVATE)
                .withLabel("attention-v2-partials"))) {
            return encode(encoder, q, cache, layer, sequence, o, heads, queries, window, scale, partials);
        }
    }

    /**
     * The FP32 partials scratch a pass needs: {@code queries * heads * slots * (headDim + 2)} floats, with 32 slots (one
     * per workgroup) for the Metal and Slang kernels and 128 (one per stream) for the portable ones.
     */
    public long partialsBytes(int heads, int queries, int headDim) {
        return 4L * queries * heads * (kernels == Kernels.PORTABLE ? 4 * GROUPS : GROUPS) * (headDim + 2);
    }

    /**
     * As {@link #encode(GpuCommandEncoder, GpuBuffer, PagedKvCache, int, PagedKvCache.Sequence, GpuBuffer, int, int, int, float)},
     * with the caller's partials scratch of at least {@link #partialsBytes} bytes, which may be reused across passes.
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence,
            GpuBuffer o, int heads, int queries, int window, float scale, GpuBuffer partials) {
        if (closed) throw new IllegalStateException("closed");
        if (!supported) throw new ComputeException(ComputeException.Code.UNSUPPORTED,
                "C2.4 decode attention needs a fused fma and Metal, 32-wide subgroups or the portable kernels' features");
        var c = cache.config();
        int kvHeads = c.kvHeads(), d = c.headDim(), keys = sequence.tokens();
        if (d != 64 && d != 128 && d != 256) throw new IllegalArgumentException("head dimension must be 64, 128 or 256: " + d);
        if (heads % kvHeads != 0) throw new IllegalArgumentException("heads " + heads + " for " + kvHeads + " KV heads");
        if (queries < 1 || queries > 16 || keys < queries) throw new IllegalArgumentException(queries + " rows over " + keys + " keys");
        if (window < 0) throw new IllegalArgumentException("window " + window);
        if (c.pageSize() % CHUNK != 0) throw new IllegalArgumentException("page size must be a multiple of " + CHUNK + ": " + c.pageSize());
        if (partials.descriptor().bytes() < partialsBytes(heads, queries, d))
            throw new IllegalArgumentException("partials scratch " + partials.descriptor().bytes() + " bytes, needs " + partialsBytes(heads, queries, d));
        var stores = Map.of(0, q, 1, cache.keys(layer), 2, cache.values(layer));
        try (var table = cache.table(sequence)) {
            var buffers = new HashMap<Integer, GpuBuffer>(stores);
            buffers.put(3, partials);
            buffers.put(4, table);
            if (sharesKv(heads, kvHeads, d, c.pageSize())) {
                // a group per (row, KV head), serving the KV head's SHARED_HEADS query heads: one row per group
                var block = ParameterLayout.of(METAL_KERNELS, "attn_decode_metal_" + d + "_1_1");
                var mode = sharedKv;
                for (var s : plan(keys, queries, window, 1)) {
                    encoder.dispatch(metalShared(d, s.nsg(), mode), buffers,
                            metalParams(block, heads, kvHeads, queries, keys, scale, c.pageSize(), window, s.first()),
                            new Dimensions(s.groups(), kvHeads, GROUPS), "attention.decode.v2");
                }
                encoder.dispatch(metalReduce(d), Map.of(0, partials, 1, o),
                        metalParams(ParameterLayout.of(METAL_KERNELS, "attn_decode_metal_reduce_" + d), heads, kvHeads, queries, keys, scale,
                                c.pageSize(), window, 0),
                        new Dimensions(heads, queries, 1), "attention.combine.v2");
            } else if (kernels == Kernels.METAL) {
                var block = ParameterLayout.of(METAL_KERNELS, "attn_decode_metal_" + d + "_1_1");
                for (var s : plan(keys, queries, window, rowsPerGroup(d, keys, queries))) {
                    encoder.dispatch(metalStream(d, s.nsg(), s.rowsPerGroup()), buffers,
                            metalParams(block, heads, kvHeads, queries, keys, scale, c.pageSize(), window, s.first()),
                            new Dimensions(s.groups(), heads, GROUPS), "attention.decode.v2");
                }
                encoder.dispatch(metalReduce(d), Map.of(0, partials, 1, o),
                        metalParams(ParameterLayout.of(METAL_KERNELS, "attn_decode_metal_reduce_" + d), heads, kvHeads, queries, keys, scale,
                                c.pageSize(), window, 0),
                        new Dimensions(heads, queries, 1), "attention.combine.v2");
            } else if (kernels == Kernels.PORTABLE) {
                var block = ParameterLayout.of(GemmF16.KERNELS, "attn_decode3p_" + d);
                for (var s : plan(keys, queries, window, 1)) {
                    encoder.dispatch(portableStream(d), buffers,
                            portableParams(block, heads, kvHeads, queries, keys, scale, c.pageSize(), window, s.first(), s.nsg()),
                            new Dimensions(GROUPS * s.nsg(), heads, s.groups()), "attention.decode.v2");
                }
                encoder.dispatch(portableMerge(d), Map.of(0, partials, 1, o),
                        portableParams(ParameterLayout.of(GemmF16.KERNELS, "attn_decode3p_merge_" + d), heads, kvHeads, queries, keys, scale,
                                c.pageSize(), window, 0, 0),
                        new Dimensions(queries, heads, 1), "attention.combine.v2");
            } else {
                var block = ParameterLayout.of(GemmF16.KERNELS, "attn_decode3_" + d + "_1");
                for (var s : plan(keys, queries, window, 1)) {
                    encoder.dispatch(slangStream(d, s.nsg()), buffers,
                            slangParams(block, heads, kvHeads, queries, keys, d, scale, c.pageSize(), window, s.first()),
                            new Dimensions(GROUPS, heads, s.groups()), "attention.decode.v2");
                }
                encoder.dispatch(slangMerge(d), Map.of(0, partials, 1, o),
                        slangParams(ParameterLayout.of(GemmF16.KERNELS, "attn_decode3_merge_" + d), heads, kvHeads, queries, keys, d, scale,
                                c.pageSize(), window, 0),
                        new Dimensions(queries, heads, 1), "attention.combine.v2");
            }
        }
        return encoder;
    }

    /** Whether a pass of this shape runs the shared-KV-read kernels on this device ({@link #sharedKvRefusal} finds nothing). */
    boolean sharesKv(int heads, int kvHeads, int headDim, int pageSize) {
        return sharedKvRefusal(fingerprint, kernels, sharedKv, heads, kvHeads, headDim, pageSize) == null;
    }

    /**
     * The shared KV read's preconditions (the maintainer's routing rule, 2026-12-14: a fast route runs only where its
     * conformance test runs). The first that fails, or null where the route applies; a refused pass runs one group per
     * query head, with the same bits.
     * <ol>
     *   <li><b>The switch:</b> {@code dynamismlkernels.attention.sharedKv} is {@code rows} or {@code groups} (default
     *       {@code off}), and no forced rows per group.
     *   <li><b>Native Metal:</b> the device fingerprint's backend is Metal and the Metal implementation runs.
     *   <li><b>SIMD width 32:</b> the fingerprint's subgroup sizes are exactly 32 (the kernel's lanes and shuffles).
     *   <li><b>GQA factor:</b> {@value #SHARED_HEADS} query heads per KV head.
     *   <li><b>Shape:</b> head dimension 64 or 128 (the built {@code _kv4} and {@code _kvg4} entries), and the device takes
     *       the kernel's threads at NSG 4 ({@link #sharedKvGroupThreads}: 128 or 512) and its group memory
     *       ({@link #sharedKvGroupBytes}, at most 13,312 bytes: under half the 32 KiB limit, so it is also created under
     *       Metal shader validation).
     *   <li><b>Alignment:</b> pages hold a multiple of the 32-key chunk, so a chunk's keys of all 4 heads come from one
     *       page lookup (encode also requires it).
     * </ol>
     */
    static String sharedKvRefusal(DeviceFingerprint fp, Kernels kernels, SharedKv mode, int heads, int kvHeads, int headDim, int pageSize) {
        if (mode == null || mode == SharedKv.OFF) return "switched off (dynamismlkernels.attention.sharedKv is off)";
        if (rowsOverride != 0) return "rows per group forced (dynamismlkernels.attention.rowsPerGroup=" + rowsOverride + ")";
        if (fp.backend() != Backend.METAL || kernels != Kernels.METAL) return "not native Metal (" + fp.backend() + ", " + kernels + " kernels)";
        if (fp.minSubgroupSize() != 32 || fp.maxSubgroupSize() != 32)
            return "SIMD width not 32 (subgroups " + fp.minSubgroupSize() + " to " + fp.maxSubgroupSize() + ")";
        if (kvHeads <= 0 || heads != SHARED_HEADS * kvHeads) return "GQA factor not " + SHARED_HEADS + " (" + heads + " heads, " + kvHeads + " KV heads)";
        if (headDim != 64 && headDim != 128) return "head dimension " + headDim + " (the shared kernels: 64, 128)";
        if (fp.maxGroupThreads() < sharedKvGroupThreads(mode, 4) || fp.maxGroupSharedBytes() < sharedKvGroupBytes(headDim, 4))
            return "group size or memory (" + fp.maxGroupThreads() + " threads, " + fp.maxGroupSharedBytes() + " bytes)";
        if (pageSize <= 0 || pageSize % CHUNK != 0) return "page size " + pageSize + " not a multiple of " + CHUNK;
        return null;
    }

    /** One stream dispatch: {@code groups} groups of {@code rowsPerGroup} consecutive rows from {@code first}, all of one NSG class. */
    record Dispatch(int nsg, int rowsPerGroup, int first, int groups) {}

    /**
     * The stream dispatches of a pass. With {@code rowsPerGroup} 2, row r shares a group with row r + 1 when both attend
     * exactly the same chunks ({@link #sameChunks}), pairing greedily from the first row; other rows run one per group.
     * Rows of different NSG classes never share a group (their stream layouts differ), and the two-row Metal kernel
     * relies on the rest: a chunk holds attended keys for both rows or for neither, so it needs no per-row chunk test.
     * A pass of at most 16 rows crosses at most one boundary of each kind (NSG, last chunk, window-start chunk).
     * Consecutive groups of one size and class form one dispatch.
     */
    static List<Dispatch> plan(int keys, int queries, int window, int rowsPerGroup) {
        List<Dispatch> out = new ArrayList<>();
        for (int r = 0; r < queries; ) {
            int n = keys - queries + 1 + r, nsg = subStreams(n);
            int size = rowsPerGroup == 2 && r + 1 < queries && sameChunks(n, n + 1, window) ? 2 : 1;
            var last = out.isEmpty() ? null : out.getLast();
            if (last != null && last.nsg() == nsg && last.rowsPerGroup() == size && last.first() + last.groups() * size == r)
                out.set(out.size() - 1, new Dispatch(nsg, size, last.first(), last.groups() + 1));
            else out.add(new Dispatch(nsg, size, r, 1));
            r += size;
        }
        return out;
    }

    /** Whether rows of n and m keys under {@code window} have the same NSG and attend the same 32-key chunks. */
    static boolean sameChunks(int n, int m, int window) {
        return subStreams(n) == subStreams(m) && (n - 1) / CHUNK == (m - 1) / CHUNK
                && windowStart(n, window) / CHUNK == windowStart(m, window) / CHUNK;
    }

    /** The first key a row of n keys attends: 0, or n - window under a window shorter than n. */
    static int windowStart(int n, int window) { return window == 0 || n <= window ? 0 : n - window; }

    /**
     * Rows per group of the Metal kernels: llama.cpp's tuned choice (ggml-metal-tuning, Apple family 9: M3 Pro/Max, M4;
     * FP16 K/V), by the pass's key count (buckets 1K, 4K, 16K) and row count (2, 3, 4, 5+). One row below 1,024 keys and
     * for single-row passes. A mapping outside the contract: every choice gives the same bits.
     */
    static int rowsPerGroup(int d, int keys, int rows) {
        int forced = rowsOverride;
        if (forced != 0) {
            if (forced != 1 && forced != 2) throw new IllegalStateException("dynamismlkernels.attention.rowsPerGroup must be 1 or 2: " + forced);
            return forced;
        }
        if (rows < 2 || keys < 1024) return 1;
        int kb = keys < 4096 ? 1 : keys < 16384 ? 2 : 3, rb = Math.min(rows, 5) - 1;   // rb: 1 .. 4 for 2, 3, 4, 5+ rows
        boolean one = switch (d) {
            case 64 -> rb == 2 && kb <= 2;
            case 128 -> kb == 1 && rb != 3 || kb == 2 && (rb == 2 || rb == 4);
            default -> kb == 1 && (rb == 2 || rb == 4);
        };
        return one ? 1 : 2;
    }

    private static byte[] metalParams(ParameterLayout layout, int heads, int kvHeads, int queries, int keys, float scale, int pageSize,
            int window, int rowFirst) {
        return layout.block().u32("heads", heads).u32("kvHeads", kvHeads).u32("queries", queries).u32("keys", keys)
                .f32("scale", scale).u32("pageSize", pageSize).u32("window", window).u32("rowFirst", rowFirst).bytes();
    }

    private static byte[] portableParams(ParameterLayout layout, int heads, int kvHeads, int queries, int keys, float scale, int pageSize,
            int window, int rowFirst, int nsg) {
        return layout.block().u32("heads", heads).u32("kvHeads", kvHeads).u32("queries", queries).u32("keys", keys)
                .f32("scale", scale).u32("pageSize", pageSize).u32("window", window).u32("rowFirst", rowFirst).u32("nsg", nsg).bytes();
    }

    private static byte[] slangParams(ParameterLayout layout, int heads, int kvHeads, int queries, int keys, int d, float scale, int pageSize,
            int window, int rowFirst) {
        return layout.block().u32("heads", heads).u32("kvHeads", kvHeads).u32("queries", queries).u32("keys", keys).u32("headDim", d)
                .f32("scale", scale).u32("pageSize", pageSize).u32("window", window).u32("rowFirst", rowFirst).u32("rowCount", 0)
                .u32("partSize", 0).u32("partStride", 0).u32("partShift", 0).bytes();
    }

    GpuComputePipeline metalStream(int d, int nsg, int rows) {
        String name = "attn_decode_metal_" + d + "_" + nsg + "_" + rows;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(METAL_KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), SUBGROUPS)));
    }

    /** The shared-KV-read stream kernel of {@code mode}: a group per (row, KV head) serving its {@value #SHARED_HEADS} query heads. */
    GpuComputePipeline metalShared(int d, int nsg, SharedKv mode) {
        if (mode == SharedKv.OFF) throw new IllegalArgumentException("no shared-KV kernel when off");
        String name = "attn_decode_metal_" + d + "_" + nsg + (mode == SharedKv.GROUPS ? "_kvg" : "_kv") + SHARED_HEADS;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(METAL_KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), SUBGROUPS)));
    }

    GpuComputePipeline metalReduce(int d) {
        String name = "attn_decode_metal_reduce_" + d;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(METAL_KERNELS.pipeline(name, MERGE,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), SUBGROUPS)));
    }

    GpuComputePipeline portableStream(int d) {
        String name = "attn_decode3p_" + d;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), Set.of())));
    }

    GpuComputePipeline portableMerge(int d) {
        String name = "attn_decode3p_merge_" + d;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, MERGE,
                Set.of(GpuCapabilities.FP32), Set.of())));
    }

    GpuComputePipeline slangStream(int d, int nsg) {
        String name = "attn_decode3_" + d + "_" + nsg;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), SUBGROUPS, Map.of("REPRODUCIBLE_MATH", 1))));
    }

    GpuComputePipeline slangMerge(int d) {
        String name = "attn_decode3_merge_" + d;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, MERGE,
                Set.of(GpuCapabilities.FP32), SUBGROUPS, Map.of("REPRODUCIBLE_MATH", 1))));
    }

    @Override public void close() {
        closed = true;
        for (var pipeline : pipelines.values()) pipeline.close();
        pipelines.clear();
    }

    /** A row's keys and values as FP16 bits, by absolute key position and dimension. */
    public interface KeyValues {
        short key(int position, int dim);
        short value(int position, int dim);
    }

    /**
     * C2.4 for one query vector with the software exp: the FP32 output before rounding.
     *
     * @param q the query, {@code headDim} FP16 values
     * @param keys n, the row's key count (keys 0 .. n - 1)
     * @param windowStart the first key attended (0 for no window); {@code windowStart < keys}
     */
    /** C2.4 (llama.cpp-derived, Larry 2026-12-09): lanes per key, keys per chunk, workgroups (stream groups). */
    public static final int NE = 2, LANES_PER_KEY = 32 / NE, WORKGROUPS = 32;

    /**
     * C2.4 for one query vector with the software exp: the FP32 output. The specification, every site stated
     * (derived from llama.cpp's {@code kernel_flash_attn_ext_vec}, MIT, commit 1579b025; the definition stands alone):
     * <ol>
     *   <li><b>Streams.</b> 32-key chunks at absolute positions; chunk c goes to stream t = c mod (32 NSG(n)), group
     *       t / NSG, sub-stream t mod NSG. A stream starts at M = -FLT_MAX/2, S = 0, O = 0. A chunk with no attended key
     *       (key < n, key >= windowStart) is skipped.
     *   <li><b>Scores.</b> Key j: 16 lanes; lane x accumulates the 4-dimension blocks b = i*16 + x (i = 0 .. D/64 - 1) as
     *       one fma chain {@code a = fma(k, q, a)} over the block's dimensions in order; then a tree over the 16 lanes at
     *       strides 8, 4, 2, 1 (lane t takes t + w). {@code s = fma(qk, scale, 0)}; a key not attended scores -inf.
     *   <li><b>Softmax per chunk</b> (lane j on key j): {@code M' = max(M, max s)}; {@code ms = exp(M - M')};
     *       {@code p_j = exp(s_j - M')} (exp(-inf) = 0); {@code S = fl(S ms) + T(p)}, T the 32-lane tree at strides
     *       16, 8, 4, 2, 1 (lanes not attended add +0); {@code O = fl(O ms)}.
     *   <li><b>Values per chunk:</b> per dimension, two chains over the chunk's keys 2 cc + h (h = 0, 1; cc = 0 .. 15
     *       in order, every key, p = 0 where not attended): {@code a_h = fma(v, p, a_h)}; then {@code O = fl(O + fl(a_0 +
     *       a_1))}.
     *   <li><b>Level 1</b> (a group's NSG streams): rounds r = NSG/2 .. 1, stream s (s &lt; r) with s + r:
     *       {@code Mx = max}, {@code ms0 = exp(M0 - Mx)}, {@code ms1 = exp(M1 - Mx)}, {@code S = fl(S0 ms0) + fl(S1 ms1)},
     *       O likewise. An empty stream (S = 0, O = 0) is scaled toward 0 by the clamped exp: the scale-by-0 rule, which
     *       can turn an exact -0 into +0.
     *   <li><b>Level 2</b> (32 groups): {@code M = max M_g}; {@code ms_g = exp(M_g - M)}; {@code S = T(fl(S_g ms_g))};
     *       {@code r = S == 0 ? 0 : fl(1 / S)}; {@code O = fl(T(fl(O_g ms_g)) r)}.
     * </ol>
     * exp is the kit's software exp ({@code ReproducibleMath.exp}), and exactly 0 below -70 (the denormal policy: no subnormal
     * enters through exp or p v); a row that attends nothing gives O = 0 (S = 0, r = 0). All intermediates are FP32.
     *
     * @param q the query, {@code headDim} FP16 values (a multiple of 64)
     * @param keys n, the row's key count (keys 0 .. n - 1)
     * @param windowStart the first key attended (0 for no window); {@code windowStart < keys}
     */
    public static float[] reference(short[] q, KeyValues kv, int keys, int windowStart, float scale) {
        int d = q.length;
        if (d % 64 != 0) throw new IllegalArgumentException("head dimension must be a multiple of 64: " + d);
        if (windowStart < 0 || windowStart > keys) throw new IllegalArgumentException("window start " + windowStart + " for " + keys + " keys");
        float[] qf = new float[d];
        for (int i = 0; i < d; i++) qf[i] = Float.float16ToFloat(q[i]);
        int nsg = subStreams(keys), total = WORKGROUPS * nsg;
        float[] m = new float[total], sum = new float[total];
        float[][] o = new float[total][d];
        java.util.Arrays.fill(m, -Float.MAX_VALUE / 2);
        float[] sc = new float[CHUNK], p = new float[CHUNK];
        for (int c = 0; c * CHUNK < keys; c++) {
            int t = c % total, base = c * CHUNK;
            boolean any = false;
            for (int j = 0; j < CHUNK; j++) {
                int key = base + j;
                boolean attended = key < keys && key >= windowStart;
                any |= attended;
                sc[j] = attended ? Math.fma(qk(qf, kv, key), scale, 0f) : Float.NEGATIVE_INFINITY;
            }
            if (!any) continue;
            float top = m[t];
            for (int j = 0; j < CHUNK; j++) top = Math.max(top, sc[j]);
            float ms = exp(m[t] - top);
            for (int j = 0; j < CHUNK; j++) p[j] = exp(sc[j] - top);
            sum[t] = sum[t] * ms + tree32(p.clone());
            for (int x = 0; x < d; x++) {
                float a0 = 0f, a1 = 0f;
                for (int cc = 0; cc < CHUNK / 2; cc++) {
                    int k0 = base + 2 * cc, k1 = k0 + 1;
                    a0 = Math.fma(value(kv, k0, x, keys), p[2 * cc], a0);
                    a1 = Math.fma(value(kv, k1, x, keys), p[2 * cc + 1], a1);
                }
                o[t][x] = o[t][x] * ms;
                o[t][x] = o[t][x] + (a0 + a1);
            }
            m[t] = top;
        }
        // level 1 within each group, rounds r = NSG/2 .. 1
        float[] gm = new float[WORKGROUPS], gs = new float[WORKGROUPS];
        float[][] go = new float[WORKGROUPS][];
        for (int g = 0; g < WORKGROUPS; g++) {
            int b = g * nsg;
            for (int r = nsg / 2; r > 0; r /= 2)
                for (int s0 = 0; s0 < r; s0++) {
                    int a = b + s0, z = b + s0 + r;
                    float mx = Math.max(m[a], m[z]), ms0 = exp(m[a] - mx), ms1 = exp(m[z] - mx);
                    sum[a] = sum[a] * ms0 + sum[z] * ms1;
                    for (int x = 0; x < d; x++) o[a][x] = o[a][x] * ms0 + o[z][x] * ms1;
                    m[a] = mx;
                }
            gm[g] = m[b]; gs[g] = sum[b]; go[g] = o[b];
        }
        // level 2 across the 32 groups
        float top = -Float.MAX_VALUE;
        for (float x : gm) top = Math.max(top, x);
        float[] w = new float[WORKGROUPS], terms = new float[WORKGROUPS];
        for (int g = 0; g < WORKGROUPS; g++) { w[g] = exp(gm[g] - top); terms[g] = gs[g] * w[g]; }
        float total32 = tree32(terms);
        float r = total32 == 0f ? 0f : 1f / total32;
        float[] out = new float[d];
        for (int x = 0; x < d; x++) {
            for (int g = 0; g < WORKGROUPS; g++) terms[g] = go[g][x] * w[g];
            out[x] = tree32(terms.clone()) * r;
        }
        return out;
    }

    /** The score's dot product: 16 lanes over 4-dimension blocks i*16 + x (fma chains), then the tree at strides 8 .. 1. */
    static float qk(float[] q, KeyValues kv, int key) {
        int d = q.length;
        float[] lane = new float[16];
        for (int x = 0; x < 16; x++)
            for (int i = 0; i < d / 64; i++) {
                int b = 4 * (i * 16 + x);
                for (int e = 0; e < 4; e++) lane[x] = Math.fma(Float.float16ToFloat(kv.key(key, b + e)), q[b + e], lane[x]);
            }
        for (int w = 8; w > 0; w /= 2) for (int t = 0; t < w; t++) lane[t] = lane[t] + lane[t + w];
        return lane[0];
    }

    /** A value for the chunk's arithmetic: keys past the row's end read as 0 (their weight is 0). */
    static float value(KeyValues kv, int key, int dim, int keys) { return key < keys ? Float.float16ToFloat(kv.value(key, dim)) : 0f; }

    /** The 32-lane tree at strides 16, 8, 4, 2, 1 (lane t takes t + w). */
    static float tree32(float[] v) {
        for (int w = 16; w > 0; w /= 2) for (int t = 0; t < w; t++) v[t] = v[t] + v[t + w];
        return v[0];
    }

    /** The kit's software exp, with exp(-inf) = 0 exactly. */
    static float exp(float x) { return x < EXP_FLOOR ? 0f : ReproducibleMath.exp(x); }

    /**
     * The denormal policy (Larry, 2026-12-09): below -70, exp is 0 exactly. So every nonzero weight is at least
     * e^-70 (about 2^-101), and with nonzero FP16 |v| >= 2^-24 every value product is at least 2^-125, a normal number:
     * no subnormal arises through exp or p v on any backend (Apple GPUs flush FP32 subnormals, CPU backends may not).
     * Known limit: cancellation within a running sum near 1e-38, or O ms with a tiny O, may still meet the subnormal
     * range.
     */
    static final float EXP_FLOOR = -70.0f;
}
