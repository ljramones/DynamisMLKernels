package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.SplittableRandom;
import org.dynamisengine.vectrix.core.ReproducibleMath;
import org.junit.jupiter.api.Test;

/**
 * Contract v2 C2.4, portable: the partition plan's table, and a second formulation of the order, written
 * independently of {@link DecodeAttention#reference}, that must agree with it bit for bit. The second formulation
 * walks keys one at a time and finds batch edges from absolute positions, computes the dot product's lane tree as an xor
 * butterfly, and merges with a recursive tree over the compacted non-empty partials.
 */
class C24OrderTest {
    @Test void streamPlan() {
        int[][] expect = {{1, 1}, {2048, 1}, {2049, 2}, {4096, 2}, {4097, 4}, {32768, 4}, {131072, 4}};
        for (int[] e : expect) {
            assertEquals(e[1], DecodeAttention.subStreams(e[0]), "NSG for n = " + e[0]);
            assertEquals(32 * e[1], DecodeAttention.streams(e[0]), "streams for n = " + e[0]);
        }
    }

    @Test void secondFormulationEqualsTheReference() {
        var r = new SplittableRandom(2404);
        for (int d : new int[] {64, 128, 256}) {
            for (int n : new int[] {1, 31, 32, 33, 100, 511, 1025, 2048, 2049, 3000, 4096, 4097, 6000}) {
                for (int window : new int[] {0, n / 3, Math.max(0, n - 40)}) {
                    var kv = new RandomKeyValues(n, d, r.split());
                    short[] q = new short[d];
                    for (int i = 0; i < d; i++) q[i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
                    float scale = (float) (1 / Math.sqrt(d));
                    float[] want = DecodeAttention.reference(q, kv, n, window, scale);
                    float[] got = second(q, kv, n, window, scale);
                    for (int i = 0; i < d; i++)
                        assertEquals(Float.floatToRawIntBits(want[i]), Float.floatToRawIntBits(got[i]), "d=" + d + " n=" + n + " window=" + window + " dim " + i);
                }
            }
        }
    }

    /**
     * Derived C2.4 again, structured differently: for each stream, its chunks are listed first and their keys walked one
     * at a time (the dot's lane tree as an xor butterfly); the two-level merge is recursive, an empty element (null) an
     * identity at both levels.
     */
    static float[] second(short[] q, DecodeAttention.KeyValues kv, int n, int window, float scale) {
        int d = q.length, nsg = DecodeAttention.subStreams(n), total = 32 * nsg, chunks = Math.ceilDiv(n, 32);
        float[][] streamState = new float[total][];   // {m, l, acc..} or null when empty
        for (int t = 0; t < total; t++) {
            float m = Float.NEGATIVE_INFINITY, l = 0;
            float[] acc = new float[d];
            for (int c = t; c < chunks; c += total) {
                int lo = Math.max(c * 32, window), hi = Math.min(c * 32 + 32, n);
                if (lo >= hi) continue;
                float[] scores = new float[hi - lo];
                float best = Float.NEGATIVE_INFINITY;
                for (int key = lo; key < hi; key++) {
                    float[] lanes = new float[32];
                    for (int i = 0; i < d; i++) lanes[i / (d / 32)] = Math.fma(Float.float16ToFloat(q[i]), Float.float16ToFloat(kv.key(key, i)), lanes[i / (d / 32)]);
                    for (int w = 16; w > 0; w >>= 1) {
                        float[] next = new float[32];
                        for (int x = 0; x < 32; x++) next[x] = lanes[x] + lanes[x ^ w];
                        lanes = next;
                    }
                    scores[key - lo] = scale * lanes[0];
                    best = Math.max(best, scores[key - lo]);
                }
                float mNew = Math.max(m, best);
                float alpha = m == Float.NEGATIVE_INFINITY ? 0f : ReproducibleMath.exp(m - mNew);
                l *= alpha;
                for (int i = 0; i < d; i++) acc[i] *= alpha;
                for (int key = lo; key < hi; key++) {
                    float w = ReproducibleMath.exp(scores[key - lo] - mNew);
                    l += w;
                    for (int i = 0; i < d; i++) acc[i] = Math.fma(w, Float.float16ToFloat(kv.value(key, i)), acc[i]);
                }
                m = mNew;
            }
            if (m != Float.NEGATIVE_INFINITY) {
                float[] state = new float[d + 2];
                state[0] = m; state[1] = l;
                System.arraycopy(acc, 0, state, 2, d);
                streamState[t] = state;
            }
        }
        float[][] groups = new float[32][];
        for (int g = 0; g < 32; g++) groups[g] = levelOf(java.util.Arrays.copyOfRange(streamState, g * nsg, (g + 1) * nsg), d);
        float[] top = levelOf(groups, d);
        float[] o = new float[d];
        if (top == null) return o;
        for (int i = 0; i < d; i++) o[i] = top[2 + i] / top[1];
        return o;
    }

    /** One D4 level: max over the non-empty items, weights, then the recursive pairwise tree with null identities. */
    static float[] levelOf(float[][] items, int d) {
        float top = Float.NEGATIVE_INFINITY;
        for (float[] item : items) if (item != null) top = Math.max(top, item[0]);
        if (top == Float.NEGATIVE_INFINITY) return null;
        float[][] terms = new float[items.length][];
        for (int i = 0; i < items.length; i++) {
            if (items[i] == null) continue;
            float w = ReproducibleMath.exp(items[i][0] - top);
            terms[i] = new float[d + 1];
            terms[i][0] = items[i][1] * w;
            for (int x = 0; x < d; x++) terms[i][1 + x] = items[i][2 + x] * w;
        }
        float[] sum = summed(terms, 0, terms.length);
        float[] out = new float[d + 2];
        out[0] = top; out[1] = sum[0];
        System.arraycopy(sum, 1, out, 2, d);
        return out;
    }

    /** The round-based tree over terms[first .. first + count) (left subtree: the largest power of two below count); null is an identity. */
    static float[] summed(float[][] terms, int first, int count) {
        if (count == 1) return terms[first];
        int left = Integer.highestOneBit(count - 1);
        float[] a = summed(terms, first, left), b = summed(terms, first + left, count - left);
        if (a == null) return b;
        if (b == null) return a;
        float[] s = new float[a.length];
        for (int i = 0; i < a.length; i++) s[i] = a[i] + b[i];
        return s;
    }

    /** Keys and values uniform in [-1, 1] (some scaled up, so scores span a range), generated once. */
    static final class RandomKeyValues implements DecodeAttention.KeyValues {
        final short[][] k, v;
        RandomKeyValues(int n, int d, SplittableRandom r) {
            k = new short[n][d]; v = new short[n][d];
            for (int j = 0; j < n; j++) {
                float kScale = j % 17 == 3 ? 4f : 1f;
                for (int i = 0; i < d; i++) {
                    k[j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1) * kScale);
                    v[j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
                }
            }
        }
        @Override public short key(int position, int dim) { return k[position][dim]; }
        @Override public short value(int position, int dim) { return v[position][dim]; }
    }
}
