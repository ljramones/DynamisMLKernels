package org.dynamisengine.nn.gpu.primitives;

import java.util.ArrayList;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.vectrix.core.ReproducibleMath;

/**
 * Decode attention for passes of 1–16 query rows: contract v2's C2.4 (Phase 2a W2). This class holds the contract's
 * definition, its CPU twin ({@link #reference}), which every device kernel must equal bit for bit when it computes
 * exponentials with the software exp.
 * <p>
 * <b>The order, per query vector</b> (one query row of one query head) with {@code n} keys:
 * <ol>
 *   <li><b>Partition plan.</b> For n in [2^k, 2^(k+1)), the partition size is {@code S = max(32, 2^(k-4))}
 *       ({@link #partitionSize}). Partition j covers keys [j S, min((j+1) S, n)), so there are ⌈n / S⌉ partitions: 16
 *       to 32 from 512 keys up, fewer below, never more than 128. The plan depends on n only; boundaries are absolute
 *       key positions, so rows of one pass in the same range share every full partition.
 *   <li><b>Scores.</b> {@code s = fl(scale * dot(q, k))}. The dot product (D1): lane l of 32 runs an fma chain over
 *       its D/32 consecutive dimensions in order (FP16 products are exact in FP32); then a tree combines the lanes at
 *       strides 16, 8, 4, 2, 1, lane t taking lane t + w. The tree is defined by its pairings: an xor butterfly is the
 *       same order (each step adds the same two values; IEEE addition is commutative).
 *   <li><b>Online softmax within a partition,</b> in batches of 32 keys at absolute multiples of 32, in key order,
 *       over the batch's keys inside the window [windowStart, n): {@code m' = max(m, max s)}; {@code a = exp(m - m')}
 *       (0 while the partition is empty, 1 when {@code m' = m}); {@code l = l a}, then {@code l = l + p} per key;
 *       {@code acc = acc a}, then {@code acc = fma(p, v, acc)} per key; with {@code p = exp(s - m')}. A batch with no
 *       key inside the window changes nothing.
 *   <li><b>Partials:</b> (m, l, acc) in FP32 per partition; a partition with no key in the window is empty
 *       (m = -infinity).
 *   <li><b>Merge</b> (D4): {@code M} = the max of m over the non-empty partitions (exact in any order);
 *       {@code w = exp(m - M)} per non-empty partition. l and each dimension of acc are summed over the compacted,
 *       index-ordered list of non-empty partitions, terms {@code fl(l w)} and {@code fl(acc w)}, in a pairwise tree in
 *       rounds ((0,1), (2,3), .. then pairs of pairs; an odd last element is carried up). {@code O = acc / l}; with no
 *       non-empty partition (nothing attended), O = 0.
 * </ol>
 * Exponentials are the kit's software exp ({@code ReproducibleMath.exp}) in the FIXED build and fast exact mode; in
 * default mode a device may use its own exp, deterministic on the same device and OS build.
 * <p>
 * <b>The kernels</b> ({@link #encode}): one group per (KV head, partition) takes every query vector of its rows on
 * that KV head's query heads and walks the partition's keys once (keys outer), then a merge per (row, query head).
 * A pass's rows are dispatched by key-count range (at most two), in chunks of at most 16 query vectors per group.
 */
public final class DecodeAttention implements AutoCloseable {
    /** Keys per online-softmax batch; also the smallest partition. */
    public static final int BATCH = 32;
    /** Derived C2.4 (Larry, 2026-12-09): keys per chunk, and the groups of streams. */
    public static final int CHUNK = 32, GROUPS = 32;

    /** NSG(n), llama.cpp's rule on the row's own n: 1, doubled while 2 * 32 * NSG * 32 < n, at most 4. */
    public static int subStreams(int keys) {
        int nsg = 1;
        while (2 * GROUPS * nsg * CHUNK < keys && nsg < 4) nsg *= 2;
        return nsg;
    }

    /** The row's streams: 32 * NSG(n); chunk c goes to stream c mod streams, group t / NSG, sub-stream t mod NSG. */
    public static int streams(int keys) { return GROUPS * subStreams(keys); }
    /** No plan has more partitions. */
    public static final int MAX_PARTITIONS = 128;

    /** Query vectors a group of the portable kernel holds (rows times query heads per KV head). */
    static final int VMAX = 16;
    /** Query vectors a group of the SIMD-group kernels holds: 16 rows of 4 query heads. */
    static final int SIMD_VMAX = 64;

    /**
     * The kernel mapping, outside the contract (every mapping computes the same order, so the same bits):
     * <ul>
     *   <li>{@code SPLIT} (a test mapping; measured 2.9-17x slower than today's paths, 2026-12-09): per batch, scores by
     *       SIMD groups holding at most 4 query vectors each against a share of the keys (K straight from memory; only
     *       scores in group memory); per-vector max and weights in-SIMD; one thread per (vector, dimension pair)
     *       accumulator reading V in key order;
     *   <li>{@code STAGED} (the default where 32-wide subgroups with shuffle and arithmetic exist, D 64 or 128): K and
     *       V batches staged once per group in group memory, a SIMD group per vector;
     *   <li>{@code REGISTER}: query vectors in registers, four per SIMD group; K and V read straight from memory, no
     *       group memory. Measured 2-6x slower than STAGED (2026-12-09): one SIMD group walks a whole partition key by
     *       key, too few threads to hide memory latency with C2.4's 16-32 partitions;
     *   <li>{@code PORTABLE}: every device.
     * </ul>
     */
    enum Mapping { SPLIT, STAGED, REGISTER, PORTABLE }
    /** Test knob: a mapping to use where it runs, instead of the default. */
    static volatile Mapping forceMapping = null;
    private static final List<Access> ATTEND = List.of(Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ);
    private static final List<Access> MERGE = List.of(Access.READ, Access.WRITE);

    private final GpuDevice device;
    private final boolean softwareExp;
    private final boolean simdFits;
    private final Map<String, GpuComputePipeline> pipelines = new HashMap<>();
    private boolean closed;

    private DecodeAttention(GpuDevice device, boolean softwareExp) {
        this.device = device;
        this.softwareExp = softwareExp;
        var caps = device.capabilities();
        this.simdFits = caps.minSubgroupSize() == 32 && caps.maxSubgroupSize() == 32
                && caps.shaderFeatures().containsAll(Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC))
                && caps.maxGroupThreads() >= 512 && caps.maxGroupSize().x() >= 512;
    }

    /**
     * Decode attention on {@code device}, FP16 output. {@code softwareExp}: the kit's software exp (the FIXED build and
     * fast exact mode; bit-identical to {@link #reference}), else the device exp.
     */
    public static DecodeAttention create(GpuDevice device, boolean softwareExp) {
        return new DecodeAttention(java.util.Objects.requireNonNull(device, "device"), softwareExp);
    }

    /**
     * Records C2.4 for a pass of {@code queries} rows (1 to 16) of {@code sequence}, whose {@code tokens()} keys include
     * the pass: row r attends keys 0 .. tokens - queries + r. Q and O are {@code [heads][queries][headDim]} FP16.
     *
     * @param window 0, or each row attends only its last {@code window} keys
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence,
            GpuBuffer o, int heads, int queries, int window, float scale) {
        if (closed) throw new IllegalStateException("closed");
        var c = cache.config();
        int kvHeads = c.kvHeads(), d = c.headDim(), keys = sequence.tokens();
        if (d != 64 && d != 128 && d != 256) throw new IllegalArgumentException("head dimension must be 64, 128 or 256: " + d);
        if (heads % kvHeads != 0 || heads / kvHeads > VMAX) throw new IllegalArgumentException("heads " + heads + " for " + kvHeads + " KV heads");
        if (queries < 1 || queries > 16 || keys < queries) throw new IllegalArgumentException(queries + " rows over " + keys + " keys");
        if (window < 0) throw new IllegalArgumentException("window " + window);
        int hpk = heads / kvHeads;
        var mapping = !simdFits || hpk > SIMD_VMAX ? Mapping.PORTABLE : forceMapping != null ? forceMapping : Mapping.STAGED;
        if (mapping == Mapping.STAGED && d == 256) mapping = Mapping.PORTABLE;
        int rowsPerGroup = (mapping == Mapping.PORTABLE ? VMAX : SIMD_VMAX) / hpk;
        int[] n = new int[queries];
        int stride = 0;
        for (int r = 0; r < queries; r++) { n[r] = keys - queries + 1 + r; stride = Math.max(stride, partitions(n[r])); }
        long partialWords = (long) queries * heads * stride * (d + 2);
        var block = ParameterLayout.of(GemmF16.KERNELS, "attn_decode2_" + d);
        try (var table = cache.table(sequence);
             var partials = device.allocate(new BufferDescriptor(4 * partialWords, EnumSet.of(BufferUsage.STORAGE), Placement.PRIVATE)
                     .withLabel("attention-v2-partials"))) {
            for (int first = 0; first < queries; ) {
                // rows of one key-count range, at most rowsPerGroup per dispatch
                int size = partitionSize(n[first]), last = first;
                while (last + 1 < queries && last + 1 - first < rowsPerGroup && partitionSize(n[last + 1]) == size) last++;
                int count = last - first + 1;
                byte[] params = params(block, heads, kvHeads, queries, keys, d, scale, c.pageSize(), window, first, count, size, stride);
                int vectors = count * hpk;
                var pipeline = switch (mapping) {
                    case SPLIT -> splitAttend(d, vectors <= 32 ? 256 : 512);
                    case REGISTER -> registerAttend(d, vectors <= 4 ? 32 : vectors <= 16 ? 128 : vectors <= 32 ? 256 : 512);
                    case STAGED -> simdAttend(d, vectors <= 4 ? 128 : 512, vectors <= 16 ? 1 : 4);
                    case PORTABLE -> attend(d, vectors <= 4 ? 4 : VMAX);
                };
                encoder.dispatch(pipeline, Map.of(0, q, 1, cache.keys(layer), 2, cache.values(layer), 3, partials, 4, table),
                        params, new Dimensions(partitions(n[last]), kvHeads, 1), "attention.decode.v2");
                first = last + 1;
            }
            byte[] params = params(ParameterLayout.of(GemmF16.KERNELS, "attn_decode2_combine_" + d), heads, kvHeads, queries, keys, d, scale,
                    c.pageSize(), window, 0, queries, 0, stride);
            encoder.dispatch(merge(d), Map.of(0, partials, 1, o), params, new Dimensions(queries, heads, 1), "attention.combine.v2");
        }
        return encoder;
    }

    private static byte[] params(ParameterLayout layout, int heads, int kvHeads, int queries, int keys, int d, float scale, int pageSize,
            int window, int rowFirst, int rowCount, int partSize, int partStride) {
        return layout.block().u32("heads", heads).u32("kvHeads", kvHeads).u32("queries", queries).u32("keys", keys).u32("headDim", d)
                .f32("scale", scale).u32("pageSize", pageSize).u32("window", window).u32("rowFirst", rowFirst).u32("rowCount", rowCount)
                .u32("partSize", partSize).u32("partStride", partStride).u32("partShift", partitionShift).bytes();
    }

    private GpuComputePipeline attend(int d, int tier) {
        return pipelines.computeIfAbsent("attend/" + d + "/" + tier, key -> device.pipeline(GemmF16.KERNELS.pipeline("attn_decode2_" + d,
                ATTEND, Set.of(GpuCapabilities.FP32), Set.of(), Map.of("VTIER", tier, "REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    private GpuComputePipeline simdAttend(int d, int threads, int perSimd) {
        String name = "attn_decode2s_" + d + "_" + threads;
        return pipelines.computeIfAbsent(name + "/" + perSimd, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC),
                Map.of("VPS", perSimd, "REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    private GpuComputePipeline splitAttend(int d, int threads) {
        String name = "attn_decode2p_" + d + "_" + threads;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC),
                Map.of("REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    private GpuComputePipeline registerAttend(int d, int threads) {
        String name = "attn_decode2r_" + d + "_" + threads;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC),
                Map.of("REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    private GpuComputePipeline merge(int d) {
        return pipelines.computeIfAbsent("merge/" + d, key -> device.pipeline(GemmF16.KERNELS.pipeline("attn_decode2_combine_" + d,
                MERGE, Set.of(GpuCapabilities.FP32), Set.of(), Map.of("REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    @Override public void close() {
        closed = true;
        for (var pipeline : pipelines.values()) pipeline.close();
        pipelines.clear();
    }

    /** The partition size for a row with {@code keys} keys: {@code max(32, 2^(k-4))} for keys in [2^k, 2^(k+1)). */
    public static int partitionSize(int keys) {
        if (keys < 1) throw new IllegalArgumentException("a row attends at least one key: " + keys);
        int k = 31 - Integer.numberOfLeadingZeros(keys), shift = partitionShift;
        return Math.max(BATCH, k >= shift ? 1 << (k - shift) : 1);
    }

    /** Measurement knob for decision W2-D3 only: the size table's shift (C2.4: 4, so 16 to 32 partitions). */
    static volatile int partitionShift = 4;

    /** The partition count for a row with {@code keys} keys: ⌈keys / partitionSize(keys)⌉. */
    public static int partitions(int keys) {
        int p = Math.ceilDiv(keys, partitionSize(keys));
        if (p > MAX_PARTITIONS) throw new IllegalStateException("plan exceeds " + MAX_PARTITIONS + " partitions: " + keys);
        return p;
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
    public static float[] reference(short[] q, KeyValues kv, int keys, int windowStart, float scale) {
        int d = q.length;
        if (d % 8 != 0) throw new IllegalArgumentException("head dimension must be a multiple of 8: " + d);
        if (windowStart < 0 || windowStart >= keys) throw new IllegalArgumentException("window start " + windowStart + " for " + keys + " keys");
        float[] qf = new float[d];
        for (int i = 0; i < d; i++) qf[i] = Float.float16ToFloat(q[i]);
        int nsg = subStreams(keys), total = GROUPS * nsg;
        Partial[] stream = new Partial[total];
        for (int t = 0; t < total; t++) stream[t] = Partial.empty(d);
        // each stream takes its chunks c = t, t + total, .. in key order
        for (int c = 0; c * CHUNK < keys; c++) update(stream[c % total], qf, kv, c * CHUNK, Math.min((c + 1) * CHUNK, keys), windowStart, scale);
        Partial[] groups = new Partial[GROUPS];
        for (int g = 0; g < GROUPS; g++) groups[g] = level(java.util.Arrays.copyOfRange(stream, g * nsg, (g + 1) * nsg), d);
        var top = level(groups, d);
        float[] o = new float[d];
        if (top.m == Float.NEGATIVE_INFINITY) return o;   // nothing attended
        for (int i = 0; i < d; i++) o[i] = top.acc[i] / top.l;
        return o;
    }

    /**
     * One level of D4 over the full index: M = the max over the non-empty items; each non-empty item's terms
     * fl(l w), fl(acc w) with w = exp(m - M); summed in the pairwise tree in rounds, where an empty item is an identity
     * (merging with it returns the other unchanged, no addition). The result has m = M (empty when every item is).
     */
    static Partial level(Partial[] items, int d) {
        float top = Float.NEGATIVE_INFINITY;
        for (var item : items) top = Math.max(top, item.m);
        var out = Partial.empty(d);
        if (top == Float.NEGATIVE_INFINITY) return out;
        float[][] terms = new float[items.length][];   // null: empty (an identity)
        for (int i = 0; i < items.length; i++) {
            if (items[i].m == Float.NEGATIVE_INFINITY) continue;
            float w = exp(items[i].m - top);
            float[] term = new float[d + 1];
            term[d] = items[i].l * w;
            for (int x = 0; x < d; x++) term[x] = items[i].acc[x] * w;
            terms[i] = term;
        }
        int count = terms.length;
        while (count > 1) {
            int next = 0;
            for (int i = 0; i < count; i += 2) {
                float[] a = terms[i], b = i + 1 < count ? terms[i + 1] : null;
                if (a == null) terms[next++] = b;
                else if (b == null) terms[next++] = a;
                else {
                    float[] sum = new float[d + 1];
                    for (int x = 0; x <= d; x++) sum[x] = a[x] + b[x];
                    terms[next++] = sum;
                }
            }
            count = next;
        }
        out.m = top;
        out.l = terms[0][d];
        System.arraycopy(terms[0], 0, out.acc, 0, d);
        return out;
    }

    /** One chunk's keys [from, to) into a stream's online-softmax state (D2: one batch, keys inside the window). */
    static void update(Partial part, float[] q, KeyValues kv, int from, int to, int windowStart, float scale) {
        var next = partition(q, kv, from, to, windowStart, scale, part);
        part.m = next.m;
        part.l = next.l;
        System.arraycopy(next.acc, 0, part.acc, 0, part.acc.length);
    }

    /** One partition's partial over keys [start, end), attending those at or after {@code windowStart}. */
    static Partial partition(float[] q, KeyValues kv, int start, int end, int windowStart, float scale) {
        return partition(q, kv, start, end, windowStart, scale, Partial.empty(q.length));
    }

    /** Continues {@code part}'s state over keys [start, end) in 32-key batches (returns it). */
    static Partial partition(float[] q, KeyValues kv, int start, int end, int windowStart, float scale, Partial part) {
        int d = q.length;
        float[] s = new float[BATCH];
        for (int b = start; b < end; b += BATCH) {
            int from = Math.max(b, windowStart), to = Math.min(b + BATCH, end);
            if (from >= to) continue;   // no key of this batch inside the window
            float max = Float.NEGATIVE_INFINITY;
            for (int j = from; j < to; j++) {
                s[j - b] = scale * dot(q, kv, j);
                max = Math.max(max, s[j - b]);
            }
            float m = Math.max(part.m, max);
            float a = part.m == Float.NEGATIVE_INFINITY ? 0f : exp(part.m - m);
            part.l = part.l * a;
            for (int i = 0; i < d; i++) part.acc[i] = part.acc[i] * a;
            for (int j = from; j < to; j++) {
                float p = exp(s[j - b] - m);
                part.l = part.l + p;
                for (int i = 0; i < d; i++) part.acc[i] = Math.fma(p, Float.float16ToFloat(kv.value(j, i)), part.acc[i]);
            }
            part.m = m;
        }
        return part;
    }

    /** dot(q, k_j): 32 lanes, each an fma chain over its D/32 consecutive dimensions, then the tree at strides 16 .. 1. */
    static float dot(float[] q, KeyValues kv, int j) {
        float[] lane = new float[32];
        int per = q.length / 32;
        for (int l = 0; l < 32; l++)
            for (int i = l * per; i < (l + 1) * per; i++) lane[l] = Math.fma(q[i], Float.float16ToFloat(kv.key(j, i)), lane[l]);
        for (int w = 16; w > 0; w /= 2) for (int t = 0; t < w; t++) lane[t] = lane[t] + lane[t + w];
        return lane[0];
    }

    /** D4: the global max over non-empty partials, one weight each, then the pairwise tree sums over the compacted list. */
    static float[] merge(Partial[] parts, int d) {
        List<Partial> live = new ArrayList<>();
        for (var part : parts) if (part.m != Float.NEGATIVE_INFINITY) live.add(part);
        float[] o = new float[d];
        if (live.isEmpty()) return o;
        float m = Float.NEGATIVE_INFINITY;
        for (var part : live) m = Math.max(m, part.m);
        float[] l = new float[live.size()];
        float[][] acc = new float[live.size()][d];
        for (int i = 0; i < live.size(); i++) {
            float w = exp(live.get(i).m - m);
            l[i] = live.get(i).l * w;
            for (int x = 0; x < d; x++) acc[i][x] = live.get(i).acc[x] * w;
        }
        float sum = tree(l);
        float[] column = new float[live.size()];
        for (int x = 0; x < d; x++) {
            for (int i = 0; i < live.size(); i++) column[i] = acc[i][x];
            o[x] = tree(column) / sum;
        }
        return o;
    }

    /** The pairwise tree sum in rounds ((0,1), (2,3), .. then pairs of pairs); an odd last element is carried up. */
    static float tree(float[] values) {
        float[] level = values.clone();
        int count = level.length;
        while (count > 1) {
            int next = 0;
            for (int i = 0; i < count; i += 2) level[next++] = i + 1 < count ? level[i] + level[i + 1] : level[i];
            count = next;
        }
        return level[0];
    }

    static float exp(float x) { return ReproducibleMath.exp(x); }

    /** A partition's online-softmax state: running max, weight sum and weighted values, in FP32. */
    static final class Partial {
        float m = Float.NEGATIVE_INFINITY, l;
        final float[] acc;
        private Partial(int d) { acc = new float[d]; }
        static Partial empty(int d) { return new Partial(d); }
    }
}
