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
                for (int window : new int[] {0, n / 3, Math.max(0, n - 40), n}) {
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
     * C2.4 again, structured differently from {@link DecodeAttention#reference}: stream-major (each stream walks its own
     * chunks), every tree as an xor butterfly over all lanes (the same pairs; IEEE addition is commutative), level 1 as an
     * explicit table of merge pairs per NSG, and its own exp with the -70 floor.
     */
    static float[] second(short[] q, DecodeAttention.KeyValues kv, int n, int window, float scale) {
        int d = q.length, nsg = DecodeAttention.subStreams(n), streams = 32 * nsg, chunks = Math.ceilDiv(n, 32);
        float[] qf = new float[d];
        for (int i = 0; i < d; i++) qf[i] = Float.float16ToFloat(q[i]);
        float[] m = new float[streams], s = new float[streams];
        float[][] o = new float[streams][d];
        for (int t = 0; t < streams; t++) {
            m[t] = -Float.MAX_VALUE / 2;
            for (int c = t; c < chunks; c += streams) {
                int base = c * 32;
                boolean any = false;
                float[] score = new float[32];
                for (int j = 0; j < 32; j++) {
                    int key = base + j;
                    boolean on = key < n && key >= window;
                    any |= on;
                    score[j] = on ? Math.fma(dot(qf, kv, key), scale, 0f) : Float.NEGATIVE_INFINITY;
                }
                if (!any) continue;
                float top = m[t];
                for (float x : score) top = Math.max(top, x);
                float ms = exp(m[t] - top);
                float[] p = new float[32];
                for (int j = 0; j < 32; j++) p[j] = exp(score[j] - top);
                s[t] = s[t] * ms + butterfly(p, 32);
                for (int x = 0; x < d; x++) {
                    float even = 0f, odd = 0f;
                    for (int j = 0; j < 32; j += 2) {
                        even = Math.fma(base + j < n ? Float.float16ToFloat(kv.value(base + j, x)) : 0f, p[j], even);
                        odd = Math.fma(base + j + 1 < n ? Float.float16ToFloat(kv.value(base + j + 1, x)) : 0f, p[j + 1], odd);
                    }
                    o[t][x] = o[t][x] * ms + (even + odd);
                }
                m[t] = top;
            }
        }
        // level 1: the merge pairs of strides NSG/2 .. 1, listed per NSG
        int[][] pairs = nsg == 1 ? new int[0][] : nsg == 2 ? new int[][] {{0, 1}} : new int[][] {{0, 2}, {1, 3}, {0, 1}};
        float[] gm = new float[32], gs = new float[32];
        float[][] go = new float[32][];
        for (int g = 0; g < 32; g++) {
            for (int[] pair : pairs) {
                int a = g * nsg + pair[0], b = g * nsg + pair[1];
                float mx = Math.max(m[a], m[b]), e0 = exp(m[a] - mx), e1 = exp(m[b] - mx);
                s[a] = s[a] * e0 + s[b] * e1;
                for (int x = 0; x < d; x++) o[a][x] = o[a][x] * e0 + o[b][x] * e1;
                m[a] = mx;
            }
            gm[g] = m[g * nsg]; gs[g] = s[g * nsg]; go[g] = o[g * nsg];
        }
        // level 2
        float top = gm[0];
        for (float x : gm) top = Math.max(top, x);
        float[] w = new float[32], lane = new float[32];
        for (int g = 0; g < 32; g++) { w[g] = exp(gm[g] - top); lane[g] = gs[g] * w[g]; }
        float total = butterfly(lane, 32), r = total == 0f ? 0f : 1f / total;
        float[] out = new float[d];
        for (int x = 0; x < d; x++) {
            for (int g = 0; g < 32; g++) lane[g] = go[g][x] * w[g];
            out[x] = butterfly(lane, 32) * r;
        }
        return out;
    }

    /** The score's dot product: lane x of 16 over blocks i*16 + x, then a 16-lane xor butterfly. */
    static float dot(float[] q, DecodeAttention.KeyValues kv, int key) {
        float[] lane = new float[16];
        for (int x = 0; x < 16; x++)
            for (int b = x; b < q.length / 4; b += 16)
                for (int e = 0; e < 4; e++) lane[x] = Math.fma(Float.float16ToFloat(kv.key(key, 4 * b + e)), q[4 * b + e], lane[x]);
        return butterfly(lane, 16);
    }

    /** An xor butterfly over the first `lanes` values (every lane ends with the tree's value); returns lane 0. */
    static float butterfly(float[] values, int lanes) {
        float[] v = java.util.Arrays.copyOf(values, lanes);
        for (int w = lanes / 2; w > 0; w >>= 1) {
            float[] next = new float[lanes];
            for (int t = 0; t < lanes; t++) next[t] = v[t] + v[t ^ w];
            v = next;
        }
        return v[0];
    }

    /** The attention exp: 0 below -70 (the denormal policy), else the kit's software exp. */
    static float exp(float x) { return x < -70f ? 0f : ReproducibleMath.exp(x); }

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
