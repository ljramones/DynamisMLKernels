package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.Checks;
import org.dynamisengine.gpu.api.compute.kit.Grid;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * A decode step's RoPE and paged KV write, fused (Phase 3, 2026-12-14): the rotation of q into a buffer and the rotation
 * of k and the copy of v into a {@link PagedKvCache}'s layer, bit for bit what {@link Rope#encode} on q, {@link Rope#encode}
 * on k and {@link PagedKvCache#write} store (FP16, rotaryDim = headDim).
 * <ul>
 *   <li><b>Folded into the projection</b> ({@link QuantizedGemm#encodeRopeKv}): the one-row projection itself rotates and
 *       stores, so the three dispatches go. The rows of W are {@link Rows q, then k, then v rows}; the interleaved layout
 *       only (each RoPE pair is in one thread).
 *   <li><b>The fallback</b> ({@link #encode}, kernel {@code rope_kv_write}): one dispatch after the projections, for any
 *       projection, any token count of one sequence, either layout.
 * </ul>
 * Both report as the separate kernels do: a position past the table ({@code DG_ERROR_INDEX}), a NaN or an infinity
 * stored ({@link PagedKvCache#NONFINITE_KEY}, {@link PagedKvCache#NONFINITE_VALUE}), through a {@link KernelErrors} slot.
 * On those error paths the bytes left behind may differ from the separate sequence's (it rotates nothing into the cache for a
 * token whose position is past the table, where the separate KV write copies whatever its k buffer held), and the
 * reports land in one slot instead of three; the submission fails the same way.
 */
public final class RopeKv implements AutoCloseable {
    /**
     * The rows of a projection whose RoPE and KV write fold into it ({@link QuantizedGemm#encodeRopeKv}): {@code q} rows
     * of queries, then {@code k} rows of keys, then {@code v} rows of values. Any may be zero (q alone; k alone; v alone;
     * the stacked q|k|v).
     */
    public record Rows(int q, int k, int v) {
        public Rows {
            if (q < 0 || k < 0 || v < 0 || (long) q + k + v == 0 || (long) q + k + v > Integer.MAX_VALUE)
                throw new IllegalArgumentException("rows must be non-negative, and some: " + q + ", " + k + ", " + v);
        }
        /** All rows. */
        public int total() { return q + k + v; }
    }

    /**
     * Where a step's queries, keys and values go: q rotated into {@code queries} (FP16, or the projection's C type when
     * folded), k rotated and v into layer {@code layer}'s pools of {@code cache}, at positions {@code position ..} of
     * {@code sequence} (already {@link PagedKvCache#reserve reserved}; the KV slots), each token's angle from
     * {@code positions} (uint32 per token, as {@link Rope#encode} reads them) and {@code table} ({@code tableBuffer}
     * holds {@link Rope.Table#bytes}). {@code queries} may be null when there are no q rows.
     */
    public record Target(GpuBuffer positions, Rope.Table table, GpuBuffer tableBuffer, Rope.Layout layout, GpuBuffer queries,
            PagedKvCache cache, int layer, PagedKvCache.Sequence sequence, int position) {
        public Target {
            Checks.notNull(positions, "positions"); Checks.notNull(table, "table"); Checks.notNull(tableBuffer, "tableBuffer");
            Checks.notNull(layout, "layout"); Checks.notNull(cache, "cache"); Checks.notNull(sequence, "sequence");
            if (layer < 0 || position < 0) throw new IllegalArgumentException("layer and position must be non-negative: " + layer + ", " + position);
        }

        /** The cache's head dimension, which the table must rotate whole. */
        int headDim() { return cache.config().headDim(); }

        /** Whether the table rotates whole heads of the cache's dimension. */
        boolean wholeHeads() { return table.rotaryDim() == headDim(); }

        /** The table's checks, for {@code tokens} tokens. */
        void check(int tokens) {
            if (!wholeHeads())
                throw new IllegalArgumentException("the table rotates " + table.rotaryDim() + " of the cache's " + headDim() + " head elements; RopeKv rotates whole heads");
            Checks.range(positions, 0, tokens, 4, "positions");
            Checks.range(tableBuffer, 0, (long) table.positions() * table.rotaryDim(), 4, "table");
        }
    }

    private static final String KERNEL = "rope_kv_write";
    private final GpuDevice device;
    private final GpuComputePipeline pipeline;
    private final ParameterLayout layout;

    private RopeKv(GpuDevice device, GpuComputePipeline pipeline) {
        this.device = device; this.pipeline = pipeline;
        this.layout = ParameterLayout.of(GemmF16.KERNELS, KERNEL);
    }

    /** Compiles the fallback kernel; it needs {@link GpuCapabilities#FP16}. */
    public static RopeKv create(GpuDevice device) {
        Checks.notNull(device, "device");
        var accesses = List.of(Access.READ, Access.READ, Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ_WRITE,
                Access.READ_WRITE, Access.READ, Access.READ_WRITE);
        return new RopeKv(device, device.pipeline(GemmF16.KERNELS.pipeline(KERNEL, accesses, Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), Set.of())));
    }

    /**
     * Records the fallback: for {@code tokens} tokens, q ({@code heads} heads, token-major, dense) rotated into the target's
     * queries, k (the cache's KV heads, token-major, dense) rotated and v copied into the target's layer at positions
     * {@code target.position() ..}, all FP16, in one dispatch. {@code errors} null: this call allocates its report and checks
     * it when the encoder is submitted; else the next slot of the encoder's batch.
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, GpuBuffer k, GpuBuffer v, int tokens, int heads, Target target,
            GpuCommandEncoder.ErrorBatch errors) {
        Checks.notNull(encoder, "encoder"); Checks.notNull(target, "target");
        if (tokens <= 0 || heads <= 0) throw new IllegalArgumentException("tokens and heads must be positive: " + tokens + ", " + heads);
        Checks.notNull(target.queries(), "queries");
        target.check(tokens);
        var config = target.cache().config();
        int hd = config.headDim(), kvHeads = config.kvHeads();
        long qElements = (long) tokens * heads * hd, kvElements = (long) tokens * kvHeads * hd;
        Checks.range(q, 0, qElements, 2, "q");
        Checks.range(k, 0, kvElements, 2, "k");
        Checks.range(v, 0, kvElements, 2, "v");
        Checks.range(target.queries(), 0, qElements, 2, "queries");
        if (Norms.same(q, target.queries())) throw new IllegalArgumentException("q and the rotated queries must be different buffers");
        long count = (long) tokens * (heads + 2L * kvHeads) * (hd / 2);
        var grid = Grid.forThreads(device.capabilities(), count, 256);
        try (var write = target.cache().fusedWrite(encoder, target.layer(), target.sequence(), target.position(), tokens)) {
            byte[] params = layout.block().u32("tokens", tokens).u32("heads", heads).u32("kvHeads", kvHeads).u32("headDim", hd)
                    .u32("ldq", (long) heads * hd).u32("ldk", (long) kvHeads * hd).u32("ldv", (long) kvHeads * hd).u32("ldy", (long) heads * hd)
                    .u32("layout", target.layout().ordinal()).u32("positions", target.table().positions()).u32("position", target.position())
                    .u32("pageSize", write.pageSize()).u32("reservedTokens", write.reservedTokens()).u32("count", count).u32("gridX", grid.gridX())
                    .bytes();
            try (var slot = errors != null ? errors.next(encoder) : device.allocate(KernelErrors.descriptor().withLabel("rope-kv-errors"))) {
                if (errors == null) encoder.resetErrors(slot);
                encoder.dispatch(pipeline, Map.of(0, q, 1, k, 2, v, 3, target.positions(), 4, target.tableBuffer(), 5, target.queries(),
                        6, write.keys(), 7, write.values(), 8, write.table(), 9, slot), params, grid.groups(), "rope-kv.write");
                if (errors == null) encoder.checkErrors(slot);
            }
        }
        return encoder;
    }

    @Override public void close() { pipeline.close(); }
}
