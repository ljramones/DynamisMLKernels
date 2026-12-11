package org.dynamisengine.nn.gpu.primitives;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.ComputeException;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;

/**
 * Default-mode prefill attention: contract v2's C2.5 (Phase 2a W3), for passes of queries over a sequence's paged keys.
 * <p>
 * <b>The kernel</b> is MLX's steel attention (MIT, ml-explore/mlx v0.32.5, commit cfc675e9; see THIRD-PARTY-NOTICES),
 * adapted in {@code src/main/metal/attn_prefill_metal.metal}: paged K/V (one page-table lookup per key block), causal,
 * an optional key window, Q and O head-major. One threadgroup takes 32 query rows of one query head, 4 SIMD groups (8 at
 * head dimension 256) walking the key blocks in order with an online softmax over SIMD-group matrix products.
 * <p>
 * <b>Its order is device-specific</b> (D1: default-mode prefill may use the matrix units, whose accumulation order the
 * device defines), so the exp is the precise hardware {@code exp2} (D5 amended, Larry 2026-12-10), never a fast one.
 * <b>Conformance:</b> same-device repeatability, row invariance (a row's bits don't depend on the other rows of its pass
 * or on how the rows are split into passes) and the same-chunking contract (C2.6) hold bit for bit; across devices and
 * against a CPU reference the result is within a tolerance.
 * <p>
 * <b>Short passes</b> (Larry's W3 short-append decision, 2026-12-10): this kernel gives a pass of up to 64 rows only
 * {@code ceil(rows / 32) * heads} threadgroups, each walking every key, so {@link AttentionF16} (GQA-packed 16-row tiles,
 * keys split across about 256 groups) is faster up to 48 rows. Engines run prefill-form segments of 17-48 rows with
 * AttentionF16, the second prefill kernel in the conformance inventory, and 49 rows and more with this one. The switch
 * keys on each segment's own row count, never a packed pass's total (crossover: 48 rows 1.15x slower here, 49 rows 0.70x,
 * over 8K and 32K keys).
 */
public final class PrefillAttention implements AutoCloseable {
    /** MLX's FP16 block shape on this GPU family by head dimension: keys per block (BK) and SIMD groups across D (WN). */
    static int keysPerBlock(int d) { return d == 64 ? 32 : 16; }
    static int simdColumns(int d) { return d == 256 ? 2 : 1; }

    /** Query rows per threadgroup (MLX's BQ). */
    public static final int ROWS_PER_GROUP = 32;

    private static final List<Access> ACCESS = List.of(Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ);
    private static final Set<String> SUBGROUPS = Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC);

    private final GpuDevice device;
    private final boolean supported;
    private final Map<String, GpuComputePipeline> pipelines = new HashMap<>();
    private boolean closed;

    private PrefillAttention(GpuDevice device) {
        this.device = device;
        var caps = device.capabilities();
        this.supported = device.adapter().backend() == Backend.METAL && caps.minSubgroupSize() == 32 && caps.maxSubgroupSize() == 32
                && caps.shaderFeatures().containsAll(SUBGROUPS) && caps.dataTypes().contains(GpuCapabilities.FP16)
                && caps.maxGroupThreads() >= 256;
    }

    /** C2.5 default-mode prefill attention on {@code device}: Metal with 32-wide SIMD groups (else unsupported). */
    public static PrefillAttention create(GpuDevice device) {
        return new PrefillAttention(device);
    }

    /** Whether this device runs the kernels. */
    public boolean supported() { return supported; }

    /**
     * Records C2.5 for a pass of {@code queries} rows of {@code sequence}, whose {@code tokens()} keys include the pass:
     * row r attends keys 0 .. tokens - queries + r (with a window, only its last {@code window} keys). Q and O are
     * {@code [heads][queries][headDim]} FP16.
     *
     * @param window 0, or each row attends only its last {@code window} keys
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence,
            GpuBuffer o, int heads, int queries, int window, float scale) {
        return encode(encoder, q, cache, layer, sequence, sequence.tokens(), o, heads, queries, window, scale);
    }

    /** As the public form, over the sequence's first {@code keys} keys (tests: a pass ending before the sequence does). */
    GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence, int keys,
            GpuBuffer o, int heads, int queries, int window, float scale) {
        if (closed) throw new IllegalStateException("closed");
        if (!supported) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "C2.5 prefill attention needs Metal with 32-wide SIMD groups");
        var c = cache.config();
        int kvHeads = c.kvHeads(), d = c.headDim();
        if (d != 64 && d != 128 && d != 256) throw new IllegalArgumentException("head dimension must be 64, 128 or 256: " + d);
        if (heads % kvHeads != 0) throw new IllegalArgumentException("heads " + heads + " for " + kvHeads + " KV heads");
        if (keys < 1 || keys > sequence.tokens()) throw new IllegalArgumentException(keys + " keys of " + sequence.tokens());
        if (queries < 1 || queries > keys) throw new IllegalArgumentException(queries + " rows over " + keys + " keys");
        if (window < 0) throw new IllegalArgumentException("window " + window);
        int bk = keysPerBlock(d);
        if (c.pageSize() % bk != 0) throw new IllegalArgumentException("page size must be a multiple of " + bk + ": " + c.pageSize());
        String name = kernel(d, queries % ROWS_PER_GROUP == 0, keys % bk == 0, window > 0 && window < keys);
        byte[] params = ParameterLayout.of(DecodeAttention.METAL_KERNELS, name).block().u32("heads", heads).u32("kvHeads", kvHeads)
                .u32("queries", queries).u32("keys", keys).f32("scale", scale).u32("pageSize", c.pageSize())
                .u32("window", window > 0 && window < keys ? window : 0).bytes();
        try (var table = cache.table(sequence)) {
            encoder.dispatch(pipeline(name), Map.of(0, q, 1, cache.keys(layer), 2, cache.values(layer), 3, o, 4, table), params,
                    new Dimensions(Math.ceilDiv(queries, ROWS_PER_GROUP), heads, 1), "attention.prefill.v2");
        }
        return encoder;
    }

    /** The entry for head dimension {@code d}: Q rows a multiple of 32, keys a multiple of the key block, a window. */
    static String kernel(int d, boolean alignedQueries, boolean alignedKeys, boolean window) {
        return "attn_prefill_metal_" + d + "_" + (alignedQueries ? 1 : 0) + (alignedKeys ? 1 : 0) + (window ? 1 : 0);
    }

    GpuComputePipeline pipeline(String name) {
        return pipelines.computeIfAbsent(name, key -> device.pipeline(DecodeAttention.METAL_KERNELS.pipeline(name, ACCESS,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), SUBGROUPS)));
    }

    @Override public void close() {
        if (closed) return;
        closed = true;
        for (var p : pipelines.values()) p.close();
        pipelines.clear();
    }
}
