package org.dynamisengine.nn.gpu.primitives;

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
 *   <li><b>Scores.</b> {@code s = fl(scale * dot(q, k))}. The dot product takes 8 interleaved lanes (lane l sums
 *       dimensions l, l + 8, .. as an fma chain in order; FP16 products are exact in FP32), combined as
 *       {@code ((l0 + l4) + (l2 + l6)) + ((l1 + l5) + (l3 + l7))}, the kit's {@code combineLanes}.
 *   <li><b>Online softmax within a partition,</b> in batches of 32 keys at absolute multiples of 32, in key order,
 *       over the batch's keys inside the window [windowStart, n): {@code m' = max(m, max s)}; {@code a = exp(m - m')}
 *       (0 while the partition is empty, 1 when {@code m' = m}); {@code l = l a}, then {@code l = l + p} per key;
 *       {@code acc = acc a}, then {@code acc = fma(p, v, acc)} per key; with {@code p = exp(s - m')}. A batch with no
 *       key inside the window changes nothing.
 *   <li><b>Partials:</b> (m, l, acc) in FP32 per partition; a partition with no key in the window is empty
 *       (m = -infinity).
 *   <li><b>Merge:</b> a pairwise tree over the partition index 0 .. P - 1 in rounds ((0,1), (2,3), .. then pairs of
 *       pairs; an odd last element is carried up). Merging with an empty partial returns the other unchanged;
 *       otherwise {@code M = max(ma, mb)}, {@code l = la exp(ma - M) + lb exp(mb - M)} and acc likewise per dimension.
 *       {@code O = acc / l}.
 * </ol>
 * Exponentials are the kit's software exp ({@code ReproducibleMath.exp}) in the FIXED build and fast exact mode; in
 * default mode a device may use its own exp, deterministic on the same device and OS build.
 */
public final class DecodeAttention {
    /** Keys per online-softmax batch; also the smallest partition. */
    public static final int BATCH = 32;
    /** No plan has more partitions. */
    public static final int MAX_PARTITIONS = 128;

    private DecodeAttention() { }

    /** The partition size for a row with {@code keys} keys: {@code max(32, 2^(k-4))} for keys in [2^k, 2^(k+1)). */
    public static int partitionSize(int keys) {
        if (keys < 1) throw new IllegalArgumentException("a row attends at least one key: " + keys);
        int k = 31 - Integer.numberOfLeadingZeros(keys);
        return Math.max(BATCH, k >= 4 ? 1 << (k - 4) : 1);
    }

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
        int size = partitionSize(keys), count = partitions(keys);
        Partial[] parts = new Partial[count];
        for (int j = 0; j < count; j++) parts[j] = partition(qf, kv, j * size, Math.min((j + 1) * size, keys), windowStart, scale);
        Partial result = tree(parts);
        float[] o = new float[d];
        for (int i = 0; i < d; i++) o[i] = result.acc[i] / result.l;
        return o;
    }

    /** One partition's partial over keys [start, end), attending those at or after {@code windowStart}. */
    static Partial partition(float[] q, KeyValues kv, int start, int end, int windowStart, float scale) {
        int d = q.length;
        var part = Partial.empty(d);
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

    /** dot(q, k_j): 8 interleaved fma lanes in dimension order, combined as the kit's combineLanes. */
    static float dot(float[] q, KeyValues kv, int j) {
        float[] lane = new float[8];
        for (int i = 0; i < q.length; i++) lane[i % 8] = Math.fma(q[i], Float.float16ToFloat(kv.key(j, i)), lane[i % 8]);
        return ((lane[0] + lane[4]) + (lane[2] + lane[6])) + ((lane[1] + lane[5]) + (lane[3] + lane[7]));
    }

    /** The pairwise merge tree over the partition index, in rounds; an odd last element is carried up. */
    static Partial tree(Partial[] parts) {
        Partial[] level = parts;
        while (level.length > 1) {
            Partial[] next = new Partial[Math.ceilDiv(level.length, 2)];
            for (int i = 0; i < level.length; i += 2) next[i / 2] = i + 1 < level.length ? merge(level[i], level[i + 1]) : level[i];
            level = next;
        }
        return level[0];
    }

    /** Merges two partials; an empty one (m = -infinity) leaves the other unchanged. */
    static Partial merge(Partial a, Partial b) {
        if (a.m == Float.NEGATIVE_INFINITY) return b;
        if (b.m == Float.NEGATIVE_INFINITY) return a;
        float m = Math.max(a.m, b.m), ea = exp(a.m - m), eb = exp(b.m - m);
        var out = Partial.empty(a.acc.length);
        out.m = m;
        out.l = a.l * ea + b.l * eb;
        for (int i = 0; i < out.acc.length; i++) out.acc[i] = a.acc[i] * ea + b.acc[i] * eb;
        return out;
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
