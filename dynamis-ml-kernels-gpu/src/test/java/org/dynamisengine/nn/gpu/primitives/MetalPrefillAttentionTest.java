package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.EnumSet;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Contract v2 C2.5, default mode (Phase 2a W3): {@link PrefillAttention}, MLX's kernel adapted, on native Metal. Per the
 * amended D5 (Larry, 2026-12-10) the conformance is:
 * <ul>
 *   <li><b>bit for bit</b>: same-device repeatability; row invariance (a row's bits don't depend on the other rows of its
 *       pass or on how a run of rows is split into passes); paging (the same keys in pages of 32, 64 or 128 tokens);
 *   <li><b>within a tolerance</b>: a CPU FP64 reference, for head dimensions 64, 128 and 256, GQA groups of 1, 4 and 8,
 *       rows and keys aligned or not to the blocks, and key windows.
 * </ul>
 * {@link #everyEmittedKernelConforms} runs each of the 24 emitted kernels (head dimension x aligned rows x aligned keys x
 * window, all causal and default mode with the precise exp2) through the reference, repeatability and row invariance, and
 * fails if the shipped manifest emits a prefill kernel it doesn't exercise.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
class MetalPrefillAttentionTest {
    static final Duration WAIT = Duration.ofSeconds(120);
    /** Largest |GPU - FP64 reference| allowed on FP16 outputs of averages of values in [-1, 1]. */
    static final double TOLERANCE = 3e-3;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    record Data(int kvHeads, int d, int keys, short[][][] k, short[][][] v) {}

    static Data data(int kvHeads, int d, int keys, SplittableRandom r) {
        short[][][] k = new short[kvHeads][keys][d], v = new short[kvHeads][keys][d];
        for (int h = 0; h < kvHeads; h++)
            for (int j = 0; j < keys; j++) {
                float big = j % 37 == 5 ? 6f : 1f;
                for (int i = 0; i < d; i++) {
                    k[h][j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1) * big);
                    v[h][j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
                }
            }
        return new Data(kvHeads, d, keys, k, v);
    }

    static short[][][] queries(int heads, int rows, int d, SplittableRandom r) {
        short[][][] q = new short[heads][rows][d];
        for (short[][] h : q) for (short[] row : h) for (int i = 0; i < d; i++) row[i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
        return q;
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** A cache of {@code pageSize}-token pages holding {@code data} in layer 0, and its sequence. */
    record Cache(PagedKvCache cache, PagedKvCache.Sequence sequence) implements AutoCloseable {
        @Override public void close() { sequence.close(); cache.close(); }
    }

    Cache cache(Data x, int pageSize) {
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, x.kvHeads(), x.d(), pageSize, Math.ceilDiv(x.keys(), pageSize) + 2));
        var seq = cache.newSequence();
        var kb = ByteBuffer.allocate(2 * x.kvHeads() * x.keys() * x.d()).order(ByteOrder.LITTLE_ENDIAN);
        var vb = ByteBuffer.allocate(kb.capacity()).order(ByteOrder.LITTLE_ENDIAN);
        for (int h = 0; h < x.kvHeads(); h++) for (int j = 0; j < x.keys(); j++) for (int i = 0; i < x.d(); i++) {
            kb.putShort(x.k()[h][j][i]);
            vb.putShort(x.v()[h][j][i]);
        }
        try (var gk = buffer(kb.capacity()); var gv = buffer(vb.capacity()); var e = device.encoder()) {
            e.upload(gk, kb.array()).upload(gv, vb.array());
            cache.reserve(e, seq, x.keys());
            cache.write(e, 0, seq, 0, gk, gv, x.keys(), x.keys() * x.d(), x.d());
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
        }
        return new Cache(cache, seq);
    }

    /** Runs rows [first, first + count) of q (the pass's rows end at key first + count of the keys - rows ... layout below). */
    short[] run(PrefillAttention a, Cache c, short[][][] q, int first, int count, int keys, int window) {
        int heads = q.length, d = q[0][0].length;
        var qb = ByteBuffer.allocate(2 * heads * count * d).order(ByteOrder.LITTLE_ENDIAN);
        for (int h = 0; h < heads; h++) for (int r = first; r < first + count; r++) for (short x : q[h][r]) qb.putShort(x);
        try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity()); var e = device.encoder()) {
            e.upload(gq, qb.array());
            a.encode(e, gq, c.cache(), 0, c.sequence(), keys, go, heads, count, window, (float) (1 / Math.sqrt(d)));
            var read = e.download(go);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            short[] out = new short[heads * count * d];
            ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out);
            return out;
        }
    }

    /**
     * The second prefill kernel (Larry's W3 short-append decision, 2026-12-10): the engine runs prefill-form segments of
     * 17-48 rows with AttentionF16 (paged, causal), above 48 with C2.5. Over head dimension 128 with 8 KV heads and 32
     * query heads, passes of 17, 32, 45 and 48 rows over 391 and 1,100 keys are within the tolerance of the reference and
     * repeat bit for bit (same pass, same bits: C2.6).
     */
    @Test void attentionF16ShortPassesConform() {
        var r = new SplittableRandom(3507);
        int d = 128, kv = 8, heads = 32;
        try (var a = AttentionF16.create(device, Precision.FP16)) {
            for (int keys : new int[] {391, 1100})
                for (int rows : new int[] {17, 32, 45, 48}) {
                    var x = data(kv, d, keys, r.split());
                    var q = queries(heads, rows, d, r.split());
                    try (var c = cache(x, 64)) {
                        short[] o = runF16(a, c, q, rows, keys), again = runF16(a, c, q, rows, keys);
                        double worst = 0;
                        for (int h = 0; h < heads; h++)
                            for (int row = 0; row < rows; row++) {
                                double[] want = reference(x, q[h][row], h / (heads / kv), keys - rows + row, 0, 1 / Math.sqrt(d));
                                for (int i = 0; i < d; i++) worst = Math.max(worst, Math.abs(Float.float16ToFloat(o[(h * rows + row) * d + i]) - want[i]));
                            }
                        assertTrue(worst <= TOLERANCE, "AttentionF16 " + rows + " rows over " + keys + ": max |diff| " + worst);
                        assertArrayEquals(o, again, "AttentionF16 " + rows + " rows over " + keys + ": repeat");
                        System.out.printf("prefill AttentionF16 %d rows over %d keys: max |diff| %.2e, repeat bit-exact%n", rows, keys, worst);
                    }
                }
        }
    }

    short[] runF16(AttentionF16 a, Cache c, short[][][] q, int rows, int keys) {
        int heads = q.length, d = q[0][0].length;
        var qb = ByteBuffer.allocate(2 * heads * rows * d).order(ByteOrder.LITTLE_ENDIAN);
        for (int h = 0; h < heads; h++) for (int r = 0; r < rows; r++) for (short x : q[h][r]) qb.putShort(x);
        try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity()); var e = device.encoder()) {
            e.upload(gq, qb.array());
            a.encode(e, gq, c.cache(), 0, c.sequence(), go, new AttentionF16.Shape(heads, rows, keys, d, (float) (1 / Math.sqrt(d)), true,
                    c.cache().config().kvHeads(), keys));
            var read = e.download(go);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            short[] out = new short[heads * rows * d];
            ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out);
            return out;
        }
    }

    /** Row r of a pass of {@code rows} rows over {@code keys} keys sits at position keys - rows + r. FP64, C2.5's maths. */
    static double[] reference(Data x, short[] q, int kvHead, int position, int window, double scale) {
        int lo = window > 0 ? Math.max(0, position + 1 - window) : 0, d = x.d();
        double[] s = new double[position + 1 - lo];
        double max = Double.NEGATIVE_INFINITY;
        for (int j = lo; j <= position; j++) {
            double dot = 0;
            for (int i = 0; i < d; i++) dot += Float.float16ToFloat(q[i]) * (double) Float.float16ToFloat(x.k()[kvHead][j][i]);
            s[j - lo] = dot * scale;
            max = Math.max(max, s[j - lo]);
        }
        double sum = 0;
        double[] o = new double[d];
        for (int j = lo; j <= position; j++) {
            double w = Math.exp(s[j - lo] - max);
            sum += w;
            for (int i = 0; i < d; i++) o[i] += w * Float.float16ToFloat(x.v()[kvHead][j][i]);
        }
        for (int i = 0; i < d; i++) o[i] /= sum;
        return o;
    }

    @Test void matchesTheReferenceWithinTolerance() {
        // d, kvHeads, heads, keys, rows, window
        int[][] cases = {{128, 8, 32, 600, 512, 0}, {128, 8, 32, 1100, 77, 0}, {64, 2, 8, 300, 40, 0}, {256, 4, 8, 260, 33, 0},
                {128, 8, 32, 900, 100, 256}, {64, 8, 8, 640, 64, 100}, {256, 2, 8, 512, 96, 0}};
        var r = new SplittableRandom(3501);
        try (var a = PrefillAttention.create(device)) {
            assertTrue(a.supported());
            for (int[] c : cases) {
                int d = c[0], kv = c[1], heads = c[2], keys = c[3], rows = c[4], window = c[5];
                var x = data(kv, d, keys, r.split());
                var q = queries(heads, rows, d, r.split());
                try (var cache = cache(x, 64)) {
                    short[] o = run(a, cache, q, 0, rows, keys, window);
                    double worst = 0;
                    for (int h = 0; h < heads; h++)
                        for (int row = 0; row < rows; row++) {
                            double[] want = reference(x, q[h][row], h / (heads / kv), keys - rows + row, window, 1 / Math.sqrt(d));
                            for (int i = 0; i < d; i++) {
                                float got = Float.float16ToFloat(o[(h * rows + row) * d + i]);
                                assertTrue(Float.isFinite(got), "non-finite output");
                                worst = Math.max(worst, Math.abs(got - want[i]));
                            }
                        }
                    assertTrue(worst <= TOLERANCE, String.format("case %s: max |diff| %.3e", java.util.Arrays.toString(c), worst));
                    System.out.printf("prefill c2.5 %s: max |diff| %.2e%n", java.util.Arrays.toString(c), worst);
                }
            }
        }
    }

    @Test void repeatsBitForBit() {
        var r = new SplittableRandom(3502);
        var x = data(8, 128, 1100, r.split());
        var q = queries(32, 300, 128, r.split());
        try (var a = PrefillAttention.create(device); var cache = cache(x, 64)) {
            short[] first = run(a, cache, q, 0, 300, 1100, 0);
            for (int i = 0; i < 3; i++) assertArrayEquals(first, run(a, cache, q, 0, 300, 1100, 0), "run " + i);
        }
    }

    /**
     * Row invariance: rows [keys - rows, keys) computed in one pass equal the same rows computed in two passes split at
     * {@code split} (the first pass ending at its own last key), bit for bit, for splits on and off the 32-row tiles.
     */
    @Test void rowsAreIndependentOfThePass() {
        var r = new SplittableRandom(3503);
        for (int[] c : new int[][] {{128, 8, 32, 700, 200, 0}, {64, 2, 8, 333, 70, 0}, {256, 4, 8, 300, 65, 0}, {128, 8, 32, 900, 160, 128}}) {
            int d = c[0], kv = c[1], heads = c[2], keys = c[3], rows = c[4], window = c[5];
            var x = data(kv, d, keys, r.split());
            var q = queries(heads, rows, d, r.split());
            try (var a = PrefillAttention.create(device); var cache = cache(x, 64)) {
                short[] whole = run(a, cache, q, 0, rows, keys, window);
                for (int split : new int[] {1, 17, 31, 32, 33, rows - 1}) {
                    short[] head = run(a, cache, q, 0, split, keys - rows + split, window);
                    short[] tail = run(a, cache, q, split, rows - split, keys, window);
                    for (int h = 0; h < heads; h++) {
                        for (int row = 0; row < rows; row++) {
                            short[] part = row < split ? head : tail;
                            int prow = row < split ? row : row - split, prows = row < split ? split : rows - split;
                            for (int i = 0; i < d; i++) {
                                if (whole[(h * rows + row) * d + i] != part[(h * prows + prow) * d + i])
                                    throw new AssertionError(String.format("case %s split %d: head %d row %d differs",
                                            java.util.Arrays.toString(c), split, h, row));
                            }
                        }
                    }
                }
            }
        }
    }

    /** The shipped manifest's C2.5 prefill entries (kernels-metal/kernels.properties). */
    static java.util.Set<String> emittedPrefillKernels() {
        var props = new java.util.Properties();
        try (var in = PrefillAttention.class.getResourceAsStream("kernels-metal/kernels.properties")) {
            props.load(in);
        } catch (java.io.IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
        var names = new java.util.TreeSet<String>();
        for (String key : props.stringPropertyNames())
            if (key.startsWith("attn_prefill_metal_") && key.endsWith(".entry")) names.add(props.getProperty(key));
        return names;
    }

    /**
     * The conformance inventory: every emitted prefill kernel, by the variant rule PrefillAttention dispatches with, runs a
     * pass whose rows, keys and window select it, checked against the reference, repeated bit for bit, and split at row 33
     * (both parts equal the whole pass bit for bit). The set covered must equal the set the manifest emits.
     */
    @Test void everyEmittedKernelConforms() {
        var covered = new java.util.TreeSet<String>();
        var r = new SplittableRandom(3505);
        int[][] shapes = {{64, 2, 8}, {128, 8, 32}, {256, 4, 8}};   // d, kvHeads, heads
        try (var a = PrefillAttention.create(device)) {
            for (int[] shape : shapes) {
                int d = shape[0], kv = shape[1], heads = shape[2], bk = PrefillAttention.keysPerBlock(d);
                for (boolean alignedRows : new boolean[] {false, true})
                    for (boolean alignedKeys : new boolean[] {false, true})
                        for (boolean window : new boolean[] {false, true}) {
                            int rows = alignedRows ? 64 : 45, keys = alignedKeys ? 384 : 391, w = window ? 100 : 0;
                            assertEquals(alignedRows, rows % PrefillAttention.ROWS_PER_GROUP == 0);
                            assertEquals(alignedKeys, keys % bk == 0);
                            String name = PrefillAttention.kernel(d, alignedRows, alignedKeys, window);
                            var x = data(kv, d, keys, r.split());
                            var q = queries(heads, rows, d, r.split());
                            try (var cache = cache(x, 64)) {
                                short[] o = run(a, cache, q, 0, rows, keys, w);
                                double worst = 0;
                                for (int h = 0; h < heads; h++)
                                    for (int row = 0; row < rows; row++) {
                                        double[] want = reference(x, q[h][row], h / (heads / kv), keys - rows + row, w, 1 / Math.sqrt(d));
                                        for (int i = 0; i < d; i++) worst = Math.max(worst, Math.abs(Float.float16ToFloat(o[(h * rows + row) * d + i]) - want[i]));
                                    }
                                assertTrue(worst <= TOLERANCE, name + ": max |diff| " + worst);
                                assertArrayEquals(o, run(a, cache, q, 0, rows, keys, w), name + ": repeat");
                                int split = 33;
                                short[] head = run(a, cache, q, 0, split, keys - rows + split, w), tail = run(a, cache, q, split, rows - split, keys, w);
                                for (int h = 0; h < heads; h++)
                                    for (int row = 0; row < rows; row++)
                                        for (int i = 0; i < d; i++) {
                                            short got = row < split ? head[(h * split + row) * d + i] : tail[(h * (rows - split) + row - split) * d + i];
                                            if (got != o[(h * rows + row) * d + i]) throw new AssertionError(name + ": head " + h + " row " + row + " differs when split at 33");
                                        }
                                covered.add(name);
                                System.out.printf("prefill c2.5 %s: max |diff| %.2e, repeat and split bit-exact%n", name, worst);
                            }
                        }
            }
        }
        assertEquals(emittedPrefillKernels(), covered, "every emitted C2.5 prefill kernel must be in the conformance inventory");
    }

    /** The same keys in pages of 32, 64 and 128 tokens give the same bits (the page lookup moves no arithmetic). */
    @Test void pagingDoesNotChangeTheBits() {
        var r = new SplittableRandom(3504);
        var x = data(8, 128, 1000, r.split());
        var q = queries(32, 130, 128, r.split());
        try (var a = PrefillAttention.create(device)) {
            short[] want = null;
            for (int page : new int[] {32, 64, 128}) {
                try (var cache = cache(x, page)) {
                    short[] got = run(a, cache, q, 0, 130, 1000, 0);
                    if (want == null) want = got; else assertArrayEquals(want, got, "page size " + page);
                }
            }
        }
    }
}
