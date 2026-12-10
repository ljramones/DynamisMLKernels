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
 *   <li><b>Streams</b> (derived from llama.cpp's Metal decode kernel, Larry 2026-12-09). Keys fall in chunks of 32
 *       at absolute positions; chunk c goes to stream t = c mod (32 NSG(n)), group t / NSG, sub-stream t mod NSG, with
 *       NSG(n) in {1, 2, 4} by llama.cpp's rule on the row's own n ({@link #subStreams}). Each stream runs the online
 *       softmax over its chunks in key order.
 *   <li><b>Scores.</b> {@code s = fl(scale * dot(q, k))}. The dot product (D1): lane l of 32 runs an fma chain over
 *       its D/32 consecutive dimensions in order (FP16 products are exact in FP32); then a tree combines the lanes at
 *       strides 16, 8, 4, 2, 1, lane t taking lane t + w. The tree is defined by its pairings: an xor butterfly is the
 *       same order (each step adds the same two values; IEEE addition is commutative).
 *   <li><b>Online softmax within a stream,</b> one chunk (32 keys at an absolute multiple of 32) at a time, in key order,
 *       over the batch's keys inside the window [windowStart, n): {@code m' = max(m, max s)}; {@code a = exp(m - m')}
 *       (0 while the partition is empty, 1 when {@code m' = m}); {@code l = l a}, then {@code l = l + p} per key;
 *       {@code acc = acc a}, then {@code acc = fma(p, v, acc)} per key; with {@code p = exp(s - m')}. A batch with no
 *       key inside the window changes nothing.
 *   <li><b>Partials:</b> (m, l, acc) in FP32 per stream; a stream with no key attended is empty (m = -infinity).
 *   <li><b>Merge</b> (D4, two levels): within each group over its NSG streams, then across the 32 groups. Each
 *       level: {@code M} = the max of m over the non-empty items (exact in any order); {@code w = exp(m - M)} per
 *       non-empty item; l and each dimension of acc summed in the pairwise tree in rounds over the full index, terms
 *       {@code fl(l w)} and {@code fl(acc w)}, an empty item an identity (merging with it returns the other, no
 *       addition). {@code O = acc / l}; with nothing attended, O = 0.
 * </ol>
 * Exponentials are the kit's software exp ({@code ReproducibleMath.exp}) in the FIXED build and fast exact mode; in
 * default mode a device may use its own exp, deterministic on the same device and OS build.
 * <p>
 * <b>The kernels</b> ({@link #encode}): a stream kernel with one group per (stream group, query head, row), a SIMD group
 * per stream; then the level-2 merge per (row, query head).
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
                && caps.dataTypes().contains(GpuCapabilities.FP16)
                && caps.maxGroupThreads() >= 288 && caps.maxGroupSize().x() >= 288;
    }

    /**
     * Decode attention on {@code device}, FP16 output. {@code softwareExp}: the kit's software exp (the FIXED build and
     * fast exact mode; bit-identical to {@link #reference}), else the device exp. Needs 32-wide subgroups with shuffle and
     * arithmetic (a portable variant is still to come).
     */
    public static DecodeAttention create(GpuDevice device, boolean softwareExp) {
        return new DecodeAttention(java.util.Objects.requireNonNull(device, "device"), softwareExp);
    }

    /** Whether this device runs these kernels (32-wide subgroups with shuffle and arithmetic). */
    public boolean supported() { return simdFits; }

    /**
     * Records C2.4 for a pass of {@code queries} rows (1 to 16) of {@code sequence}, whose {@code tokens()} keys include
     * the pass: row r attends keys 0 .. tokens - queries + r. Q and O are {@code [heads][queries][headDim]} FP16.
     * The stream kernel runs once per NSG class of the pass's rows (at most two), then the level-2 merge.
     *
     * @param window 0, or each row attends only its last {@code window} keys
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer q, PagedKvCache cache, int layer, PagedKvCache.Sequence sequence,
            GpuBuffer o, int heads, int queries, int window, float scale) {
        if (closed) throw new IllegalStateException("closed");
        if (!simdFits) throw new org.dynamisengine.gpu.api.compute.ComputeException(org.dynamisengine.gpu.api.compute.ComputeException.Code.UNSUPPORTED,
                "C2.4 decode attention needs 32-wide subgroups with shuffle and arithmetic");
        var c = cache.config();
        int kvHeads = c.kvHeads(), d = c.headDim(), keys = sequence.tokens();
        if (d != 64 && d != 128 && d != 256) throw new IllegalArgumentException("head dimension must be 64, 128 or 256: " + d);
        if (heads % kvHeads != 0) throw new IllegalArgumentException("heads " + heads + " for " + kvHeads + " KV heads");
        if (queries < 1 || queries > 16 || keys < queries) throw new IllegalArgumentException(queries + " rows over " + keys + " keys");
        if (window < 0) throw new IllegalArgumentException("window " + window);
        long partialWords = (long) queries * heads * GROUPS * (d + 2);
        var block = ParameterLayout.of(GemmF16.KERNELS, "attn_decode3_" + d + "_1");
        try (var table = cache.table(sequence);
             var partials = device.allocate(new BufferDescriptor(4 * partialWords, EnumSet.of(BufferUsage.STORAGE), Placement.PRIVATE)
                     .withLabel("attention-v2-partials"))) {
            for (int first = 0; first < queries; ) {
                int nsg = subStreams(keys - queries + 1 + first), last = first;
                while (last + 1 < queries && subStreams(keys - queries + 2 + last) == nsg) last++;
                encoder.dispatch(stream(d, nsg), Map.of(0, q, 1, cache.keys(layer), 2, cache.values(layer), 3, partials, 4, table),
                        params(block, heads, kvHeads, queries, keys, d, scale, c.pageSize(), window, first),
                        new Dimensions(GROUPS, heads, last - first + 1), "attention.decode.v2");
                first = last + 1;
            }
            encoder.dispatch(merge(d), Map.of(0, partials, 1, o),
                    params(ParameterLayout.of(GemmF16.KERNELS, "attn_decode3_merge_" + d), heads, kvHeads, queries, keys, d, scale, c.pageSize(), window, 0),
                    new Dimensions(queries, heads, 1), "attention.combine.v2");
        }
        return encoder;
    }

    private static byte[] params(ParameterLayout layout, int heads, int kvHeads, int queries, int keys, int d, float scale, int pageSize,
            int window, int rowFirst) {
        return layout.block().u32("heads", heads).u32("kvHeads", kvHeads).u32("queries", queries).u32("keys", keys).u32("headDim", d)
                .f32("scale", scale).u32("pageSize", pageSize).u32("window", window).u32("rowFirst", rowFirst).u32("rowCount", 0)
                .u32("partSize", 0).u32("partStride", 0).u32("partShift", 0).bytes();
    }

    private GpuComputePipeline stream(int d, int nsg) {
        String name = "attn_decode3_" + d + "_" + nsg;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, ATTEND,
                Set.of(GpuCapabilities.FP32, GpuCapabilities.FP16), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC),
                Map.of("REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
    }

    private GpuComputePipeline merge(int d) {
        String name = "attn_decode3_merge_" + d;
        return pipelines.computeIfAbsent(name, key -> device.pipeline(GemmF16.KERNELS.pipeline(name, MERGE,
                Set.of(GpuCapabilities.FP32), Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC),
                Map.of("REPRODUCIBLE_MATH", softwareExp ? 1 : 0))));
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

    /** A partition's online-softmax state: running max, weight sum and weighted values, in FP32. */
    static final class Partial {
        float m = Float.NEGATIVE_INFINITY, l;
        final float[] acc;
        private Partial(int d) { acc = new float[d]; }
        static Partial empty(int d) { return new Partial(d); }
    }
}
