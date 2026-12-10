package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.List;
import java.util.SplittableRandom;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.Test;

/**
 * Contract v2 C2.1 has two independent CPU implementations: {@link QuantizedGemm#reference} (SKINNY), which every
 * device kernel is checked against, and {@link C21Emulation}. They must agree bit for bit, at both k of the Llama 3.1
 * 8B decode projections, on decode-like operands with activation outliers. Portable: runs without a GPU.
 */
class C21OrderTest {
    @Test void emulationEqualsTheCpuReference() {
        var r = new SplittableRandom(2112);
        for (var format : List.of(Format.Q4K, Format.Q6K)) {
            for (int k : new int[] {4096, 14336}) {
                var w = new QuantizedMatrix(format, 256, 24, k);
                byte[] packed = C21Emulation.weights(w, r);
                int m = 3, n = w.rows();
                short[][] rows = new short[m][];
                short[] flat = new short[m * k];
                for (int i = 0; i < m; i++) {
                    rows[i] = C21Emulation.activations(k, r);
                    System.arraycopy(rows[i], 0, flat, i * k, k);
                }
                float[][] emulated = C21Emulation.emulate(w, packed, rows, 16, false);
                float[] c = new float[m * n];
                QuantizedGemm.reference(QuantizedGemm.Algorithm.SKINNY, GemmF16.Elements.fp16(flat), w, packed, c,
                        GemmF16.Shape.ofTransposedB(m, n, k, 1, 0), GemmF16.Epilogue.NONE, null, null, null);
                for (int i = 0; i < m; i++)
                    for (int j = 0; j < n; j++)
                        assertEquals(Float.floatToRawIntBits(emulated[i][j]), Float.floatToRawIntBits(c[i * n + j]),
                                format + " k=" + k + " row " + i + " column " + j);
            }
        }
    }
}
