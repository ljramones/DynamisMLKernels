package org.dynamisengine.nn.gpu.primitives;

import java.util.Arrays;
import java.util.SplittableRandom;
import java.util.stream.IntStream;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;

/**
 * An exact CPU emulation of quantized GEMV orders, written independently of {@link QuantizedGemm}'s reference.
 * {@code emulate(..., 16, false)} is contract v2's C2.1 order: device SKINNY matched it in every output on captured
 * Llama 3.1 8B operands, and {@link C21OrderTest} keeps it equal to the CPU reference. The 32-lane order was 0.1.x's.
 */
final class C21Emulation {
    private C21Emulation() { }

    /**
     * FP32 emulation of an L-lane quantized GEMV order; rows x n outputs. Units (32 elements) go to L accumulators
     * (unit u to u % L), each adds its units' terms in order, then a fixed tree at strides L/2 .. 1. Within a unit, s is
     * one fma chain in k order, or with {@code pairwise} 4 partials of 8 combined as (p0 + p1) + (p2 + p3) (Q6K's
     * 16-element halves: p0 + p1). The terms are Q4K's fl(fl(D s) - fl(M sum a)) and Q6K's fl(D0 s) then fl(D1 s2).
     */
    static float[][] emulate(QuantizedMatrix w, byte[] packed, short[][] rows, int lanes, boolean pairwise) {
        int n = w.rows(), k = w.cols(), m = rows.length, units = k / 32;
        var format = w.format();
        if (format != Format.Q4K && format != Format.Q6K) throw new IllegalArgumentException("emulation covers Q4K and Q6K: " + format);
        float[][] a = new float[m][k];
        for (int i = 0; i < m; i++) for (int q = 0; q < k; q++) a[i][q] = Float.float16ToFloat(rows[i][q]);
        float[][] out = new float[m][n];
        IntStream.range(0, n).parallel().forEach(j -> {
            float[] codes = new float[k];
            for (int q = 0; q < k; q++) codes[q] = w.code(packed, j, q);
            float[] d0 = new float[units], d1 = new float[units];
            for (int u = 0; u < units; u++) {
                float[] first = w.subBlockScale(packed, j, u * 32);
                if (format == Format.Q6K) { d0[u] = first[0]; d1[u] = w.subBlockScale(packed, j, u * 32 + 16)[0]; }
                else { d0[u] = first[0]; d1[u] = first[1]; }
            }
            float[] acc = new float[lanes];
            for (int i = 0; i < m; i++) {
                Arrays.fill(acc, 0f);
                float[] ai = a[i];
                for (int u = 0; u < units; u++) {
                    int base = u * 32;
                    float term;
                    if (format == Format.Q6K) {
                        float s = sum(ai, codes, base, 16, pairwise), s2 = sum(ai, codes, base + 16, 16, pairwise);
                        float t0 = d0[u] * s, t1 = d1[u] * s2;
                        acc[u % lanes] = (acc[u % lanes] + t0) + t1;
                        continue;
                    }
                    float s = sum(ai, codes, base, 32, pairwise), sumA = sumA(ai, base, pairwise);
                    float ds = d0[u] * s, ms = d1[u] * sumA;
                    term = ds - ms;
                    acc[u % lanes] = acc[u % lanes] + term;
                }
                for (int width = lanes / 2; width > 0; width /= 2)
                    for (int t = 0; t < width; t++) acc[t] = acc[t] + acc[t + width];
                out[i][j] = acc[0];
            }
        });
        return out;
    }

    /** Σ a q over [base, base + len): one fma chain, or partials of 8 combined pairwise in a fixed tree. */
    static float sum(float[] a, float[] q, int base, int len, boolean pairwise) {
        if (!pairwise) {
            float s = 0f;
            for (int t = base; t < base + len; t++) s = Math.fma(a[t], q[t], s);
            return s;
        }
        float[] part = new float[len / 8];
        for (int p = 0; p < part.length; p++) {
            float s = 0f;
            for (int t = base + 8 * p; t < base + 8 * p + 8; t++) s = Math.fma(a[t], q[t], s);
            part[p] = s;
        }
        return part.length == 2 ? part[0] + part[1] : (part[0] + part[1]) + (part[2] + part[3]);
    }

    /** Σ a over a 32-element unit: in order, or (as {@link #sum}) partials of 8 combined pairwise. */
    static float sumA(float[] a, int base, boolean pairwise) {
        if (!pairwise) {
            float s = 0f;
            for (int t = base; t < base + 32; t++) s = s + a[t];
            return s;
        }
        float[] part = new float[4];
        for (int p = 0; p < 4; p++) {
            float s = 0f;
            for (int t = base + 8 * p; t < base + 8 * p + 8; t++) s = s + a[t];
            part[p] = s;
        }
        return (part[0] + part[1]) + (part[2] + part[3]);
    }

    /**
     * Decode-like FP16 activations: uniform in [-1, 1] with outliers of about ±300 every 97th element (as the residual
     * stream's outlier channels), and a zero and a negative zero.
     */
    static short[] activations(int k, SplittableRandom r) {
        short[] a = new short[k];
        for (int q = 0; q < k; q++) {
            float v = (float) (r.nextDouble() * 2 - 1);
            if (q % 97 == 13) v *= 300;
            a[q] = Float.floatToFloat16(v);
        }
        a[0] = 0;
        a[1] = (short) 0x8000;
        return a;
    }

    /** Quantized weights uniform in [-1, 1], rows scaled by 1/1024, 1 or 32 in turn, so the block scales vary widely. */
    static byte[] weights(QuantizedMatrix w, SplittableRandom r) {
        float[] values = new float[w.rows() * w.cols()];
        for (int i = 0; i < values.length; i++) {
            int row = i / w.cols();
            float scale = row % 3 == 0 ? 1f / 1024 : row % 3 == 1 ? 1f : 32f;
            values[i] = (float) (r.nextDouble() * 2 - 1) * scale;
        }
        return w.quantize(values);
    }
}
