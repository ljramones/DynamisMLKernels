package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.SplittableRandom;
import org.dynamisengine.vectrix.core.ReproducibleMath;
import org.junit.jupiter.api.Test;

/**
 * Contract v2 C2.4, portable: the partition plan's table, and a second formulation of the order, written
 * independently of {@link DecodeAttention#reference}, that must agree with it bit for bit. The second formulation
 * walks keys one at a time and finds batch edges from absolute positions, keeps every partial, and merges them with a
 * recursive tree.
 */
class C24OrderTest {
    @Test void planTable() {
        int[][] expect = {{1, 32, 1}, {31, 32, 1}, {33, 32, 2}, {511, 32, 16}, {512, 32, 16}, {1023, 32, 32}, {1024, 64, 16},
                {4095, 128, 32}, {4096, 256, 16}, {8191, 256, 32}, {16383, 512, 32}, {16384, 1024, 16}, {32768, 2048, 16},
                {65535, 2048, 32}, {131072, 8192, 16}};
        for (int[] e : expect) {
            assertEquals(e[1], DecodeAttention.partitionSize(e[0]), "S for n = " + e[0]);
            assertEquals(e[2], DecodeAttention.partitions(e[0]), "P for n = " + e[0]);
        }
        for (int n = 512; n <= 1 << 20; n += 97) {
            int p = DecodeAttention.partitions(n);
            assertTrue(p >= 16 && p <= 32, "16 to 32 partitions from 512 keys: n = " + n + ", P = " + p);
        }
    }

    @Test void rowsOfOneRangeShareEveryFullPartition() {
        // n = 16,384 .. 16,399 (one range): S = 1024 for all, so every boundary below each row's last partition is shared
        for (int n = 16384; n < 16400; n++) assertEquals(1024, DecodeAttention.partitionSize(n));
        // straddling 16,383 / 16,384: different S on each side
        assertEquals(512, DecodeAttention.partitionSize(16383));
    }

    @Test void secondFormulationEqualsTheReference() {
        var r = new SplittableRandom(2404);
        for (int d : new int[] {64, 128, 256}) {
            for (int n : new int[] {1, 31, 32, 33, 100, 511, 512, 1023, 1024, 1025, 4095, 4096, 4097}) {
                for (int window : new int[] {0, n / 3}) {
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

    /** C2.4 again, structured differently (see the class comment). */
    static float[] second(short[] q, DecodeAttention.KeyValues kv, int n, int window, float scale) {
        int d = q.length, size = DecodeAttention.partitionSize(n), parts = Math.ceilDiv(n, size);
        float[][] acc = new float[parts][d];
        float[] m = new float[parts], l = new float[parts];
        java.util.Arrays.fill(m, Float.NEGATIVE_INFINITY);
        for (int part = 0; part < parts; part++) {
            int end = Math.min((part + 1) * size, n);
            for (int batch = part * size; batch < end; batch += 32) {
                int lo = Math.max(batch, window), hi = Math.min(batch + 32, end);
                if (lo >= hi) continue;
                float[] scores = new float[hi - lo];
                float best = Float.NEGATIVE_INFINITY;
                for (int key = lo; key < hi; key++) {
                    float[] lanes = new float[8];
                    for (int lane = 0; lane < 8; lane++)
                        for (int i = lane; i < d; i += 8) lanes[lane] = Math.fma(Float.float16ToFloat(q[i]), Float.float16ToFloat(kv.key(key, i)), lanes[lane]);
                    float dot = ((lanes[0] + lanes[4]) + (lanes[2] + lanes[6])) + ((lanes[1] + lanes[5]) + (lanes[3] + lanes[7]));
                    scores[key - lo] = scale * dot;
                    best = Math.max(best, scores[key - lo]);
                }
                float mNew = Math.max(m[part], best);
                float alpha = m[part] == Float.NEGATIVE_INFINITY ? 0f : ReproducibleMath.exp(m[part] - mNew);
                l[part] *= alpha;
                for (int i = 0; i < d; i++) acc[part][i] *= alpha;
                for (int key = lo; key < hi; key++) {
                    float w = ReproducibleMath.exp(scores[key - lo] - mNew);
                    l[part] += w;
                    for (int i = 0; i < d; i++) acc[part][i] = Math.fma(w, Float.float16ToFloat(kv.value(key, i)), acc[part][i]);
                }
                m[part] = mNew;
            }
        }
        float[][] state = merged(m, l, acc, 0, parts, 1);
        float[] o = new float[d];
        for (int i = 0; i < d; i++) o[i] = state[2][i] / state[1][0];
        return o;
    }

    /**
     * The merge of partitions first, first + stride, .. (count of them) as the round-based pairwise tree computes it:
     * rounds pair neighbours, so the tree over count leaves splits at the largest power of two below count.
     * Returns {{m}, {l}, acc}.
     */
    static float[][] merged(float[] m, float[] l, float[][] acc, int first, int count, int stride) {
        if (count == 1) return new float[][] {{m[first]}, {l[first]}, acc[first].clone()};
        int left = Integer.highestOneBit(count - 1);
        float[][] a = merged(m, l, acc, first, left, stride), b = merged(m, l, acc, first + left, count - left, stride);
        if (a[0][0] == Float.NEGATIVE_INFINITY) return b;
        if (b[0][0] == Float.NEGATIVE_INFINITY) return a;
        float mm = Math.max(a[0][0], b[0][0]), ea = ReproducibleMath.exp(a[0][0] - mm), eb = ReproducibleMath.exp(b[0][0] - mm);
        float[] out = new float[a[2].length];
        for (int i = 0; i < out.length; i++) out[i] = a[2][i] * ea + b[2][i] * eb;
        return new float[][] {{mm}, {a[1][0] * ea + b[1][0] * eb}, out};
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
