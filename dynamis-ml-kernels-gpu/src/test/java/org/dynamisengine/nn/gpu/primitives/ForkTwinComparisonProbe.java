package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a W2 instrument (opt-in): the C2.4 twin against the spec-conformant llama.cpp fork (the measurement
 * reference: DynamisGPU compile settings, software exp, explicit fmas, lanes per key pinned to 2), bit for bit, on
 * the fork's dumped cases ({@code fa_dump}). Run: {@code -Dphase2a.forkDump=DIR -Dtest=ForkTwinComparisonProbe}.
 */
@EnabledIfSystemProperty(named = "phase2a.forkDump", matches = ".+")
class ForkTwinComparisonProbe {
    @Test void twinEqualsTheFork() throws IOException {
        var dir = Path.of(System.getProperty("phase2a.forkDump"));
        long differing = 0, total = 0;
        try (var files = Files.list(dir)) {
            for (var file : files.sorted().toList()) {
                var b = ByteBuffer.wrap(Files.readAllBytes(file)).order(ByteOrder.LITTLE_ENDIAN);
                int d = b.getInt(), h = b.getInt(), hkv = b.getInt(), n = b.getInt(), window = b.getInt();
                float scale = b.getFloat();
                short[][] q = new short[h][d];
                for (short[] row : q) for (int i = 0; i < d; i++) row[i] = b.getShort();
                short[][][] k = new short[hkv][n][d], v = new short[hkv][n][d];
                for (short[][] head : k) for (short[] key : head) for (int i = 0; i < d; i++) key[i] = b.getShort();
                for (short[][] head : v) for (short[] key : head) for (int i = 0; i < d; i++) key[i] = b.getShort();
                long caseDiffering = 0;
                for (int head = 0; head < h; head++) {
                    int kvh = head / (h / hkv);
                    var kv = new DecodeAttention.KeyValues() {
                        @Override public short key(int position, int dim) { return k[kvh][position][dim]; }
                        @Override public short value(int position, int dim) { return v[kvh][position][dim]; }
                    };
                    float[] twin = DecodeAttention.reference(q[head], kv, n, window, scale);
                    for (int i = 0; i < d; i++) {
                        float fork = b.getFloat();
                        if (Float.floatToRawIntBits(fork) != Float.floatToRawIntBits(twin[i])) caseDiffering++;
                        total++;
                    }
                }
                System.out.printf("%s: n = %d, window start %d: %d of %d outputs differ%n", file.getFileName(), n, window, caseDiffering, h * d);
                differing += caseDiffering;
            }
        }
        assertEquals(0, differing, "the twin must equal the fork bit for bit (" + total + " outputs)");
    }
}
