package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * Contract v2 C2.4 on a device (Phase 2a W2): the decode kernels equal {@link DecodeAttention#reference} bit for bit,
 * and every row is independent of the pass it is in: a row inside a 1–16-row pass equals the same row computed alone,
 * including passes whose rows straddle an NSG threshold. Every test runs in every implementation and mapping the
 * device has ({@link #mappings}): on Metal the adapted llama.cpp kernels with one, two and the table's rows per group,
 * the Slang kernels and the portable ones; elsewhere those of the Slang and portable kernels the device runs.
 */
abstract class DecodeAttentionConformance {
    protected abstract GpuProvider provider();
    protected GpuDevice device;
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int PAGE = 64;

    /** Keys per cache page (the engine's 64); the speed probe can change it. */
    int page() { return PAGE; }

    @BeforeEach void open() { device = provider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    /** A filled cache: K and V of {@code keys} tokens, [kvHeads][keys][headDim] FP16, random with some large keys. */
    record Filled(PagedKvCache cache, PagedKvCache.Sequence sequence, short[][][] k, short[][][] v) implements AutoCloseable {
        DecodeAttention.KeyValues of(int kvHead) {
            return new DecodeAttention.KeyValues() {
                @Override public short key(int position, int dim) { return k[kvHead][position][dim]; }
                @Override public short value(int position, int dim) { return v[kvHead][position][dim]; }
            };
        }
        @Override public void close() { sequence.close(); cache.close(); }
    }

    Filled fill(int kvHeads, int d, int keys, SplittableRandom r) {
        short[][][] k = new short[kvHeads][keys][d], v = new short[kvHeads][keys][d];
        var kb = ByteBuffer.allocate(2 * kvHeads * keys * d).order(ByteOrder.LITTLE_ENDIAN);
        var vb = ByteBuffer.allocate(2 * kvHeads * keys * d).order(ByteOrder.LITTLE_ENDIAN);
        for (int h = 0; h < kvHeads; h++)
            for (int j = 0; j < keys; j++) {
                float scale = j % 37 == 5 ? 6f : 1f;
                for (int i = 0; i < d; i++) {
                    k[h][j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1) * scale);
                    v[h][j][i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
                    kb.putShort(k[h][j][i]);
                    vb.putShort(v[h][j][i]);
                }
            }
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, d, page(), Math.ceilDiv(keys, page()) + 2));
        var sequence = cache.newSequence();
        try (var gk = buffer(kb.capacity()); var gv = buffer(vb.capacity()); var e = device.encoder()) {
            e.upload(gk, kb.array()).upload(gv, vb.array());
            cache.reserve(e, sequence, keys);
            cache.write(e, 0, sequence, 0, gk, gv, keys, keys * d, d);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
        }
        return new Filled(cache, sequence, k, v);
    }

    static short[][][] queries(int heads, int queries, int d, SplittableRandom r) {
        short[][][] q = new short[heads][queries][d];
        for (short[][] h : q) for (short[] row : h) for (int i = 0; i < d; i++) row[i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
        return q;
    }

    /** Runs a pass of q's rows (the last q[0].length positions of the cache's keys), returning O as [heads][queries][d]. */
    short[][][] run(Filled f, short[][][] q, int window) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length;
        var qb = ByteBuffer.allocate(2 * heads * queries * d).order(ByteOrder.LITTLE_ENDIAN);
        for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
        short[][][] o = new short[heads][queries][d];
        try (var attention = DecodeAttention.create(device); var gq = buffer(qb.capacity()); var go = buffer(qb.capacity());
             var e = device.encoder()) {
            e.upload(gq, qb.array());
            attention.encode(e, gq, f.cache(), 0, f.sequence(), go, heads, queries, window, (float) (1 / Math.sqrt(d)));
            var read = e.download(go);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            var shorts = ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
            for (short[][] h : o) for (short[] row : h) shorts.get(row);
        }
        return o;
    }

    /** The pass's last rows alone: row r of a pass ending at `keys` attends keys - queries + 1 + r keys. */
    short[][][] solo(Filled f, short[][][] q, int window, int keys) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length;
        short[][][] o = new short[heads][queries][d];
        for (int r = queries - 1; r >= 0; r--) {   // longest first: truncation only shrinks the sequence
            int n = keys - queries + 1 + r;
            f.cache().truncate(f.sequence(), n);
            short[][][] one = new short[heads][1][];
            for (int h = 0; h < heads; h++) one[h][0] = q[h][r];
            short[][][] out = run(f, one, window);
            for (int h = 0; h < heads; h++) o[h][r] = out[h][0];
        }
        return o;
    }

    /** The twin's FP16 output for every row of the pass, [heads][queries][d]. */
    static short[][][] twin(Filled f, short[][][] q, int keys, int window) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length, hpk = heads / f.k().length;
        short[][][] want = new short[heads][queries][d];
        for (int h = 0; h < heads; h++)
            for (int r = 0; r < queries; r++) {
                int n = keys - queries + 1 + r, start = window == 0 || n <= window ? 0 : n - window;
                float[] o = DecodeAttention.reference(q[h][r], f.of(h / hpk), n, start, (float) (1 / Math.sqrt(d)));
                for (int i = 0; i < d; i++) want[h][r][i] = Float.floatToFloat16(o[i]);
            }
        return want;
    }

    static void assertSame(short[][][] want, short[][][] got, int keys, String what) {
        int queries = want[0].length;
        for (int h = 0; h < want.length; h++)
            for (int r = 0; r < queries; r++)
                for (int i = 0; i < want[h][r].length; i++)
                    assertEquals(want[h][r][i], got[h][r][i], what + " head " + h + " row " + r + " (n = " + (keys - queries + 1 + r) + ") dim " + i);
    }

    @Test void equalsTheTwin() {
        var mappings = mappings();
        var r = new SplittableRandom(2401);
        int[][] shapes = {{8, 2, 64}, {8, 2, 128}, {8, 2, 256}, {4, 4, 128}, {16, 2, 128}};   // heads, kvHeads, headDim
        for (int[] s : shapes) {
            for (int keys : new int[] {16, 33, 600, 1100, 4100}) {
                try (var f = fill(s[1], s[2], keys, r.split())) {
                    for (int queries : new int[] {1, 4, 5, 16}) {
                        if (queries > keys) continue;
                        for (int window : new int[] {0, 300}) {
                            var q = queries(s[0], queries, s[2], r.split());
                            short[][][] want = twin(f, q, keys, window);
                            String what = "heads " + s[0] + "/" + s[1] + " d " + s[2] + " keys " + keys + " rows " + queries + " window " + window;
                            for (var m : mappings) m.apply(() -> assertSame(want, run(f, q, window), keys, m + ": " + what));
                        }
                    }
                }
            }
        }
    }

    /** solo() truncates the sequence, so each mapping gets a fresh fill of the same keys and values (same seed). */
    @Test void rowsAreIndependentOfThePass() {
        var mappings = mappings();
        for (int keys : new int[] {1040, 4111}) {
            var q = queries(8, 16, 128, new SplittableRandom(2402 + keys));
            for (var m : mappings) {
                try (var f = fill(2, 128, keys, new SplittableRandom(2412 + keys))) {
                    m.apply(() -> {
                        short[][][] pass = run(f, q, 0);
                        assertSame(solo(f, q, 0, keys), pass, keys, m + ": keys " + keys + " pass against alone");
                    });
                }
            }
        }
    }

    /**
     * Passes whose rows straddle an NSG threshold (n = 2,048 / 2,049 and 4,096 / 4,097) at an odd row, where pairing
     * the pass's rows in order would put the two classes' rows in one group: each row equals the twin and its solo run.
     */
    @Test void passStraddlingAnNsgThreshold() {
        var mappings = mappings();
        int[][] cases = {{2051, 6, 0, 64}, {4109, 16, 0, 128}, {4109, 16, 300, 128}, {4101, 8, 0, 256}};   // keys, rows, window, d
        for (int[] c : cases) {
            int keys = c[0], window = c[2], d = c[3];
            long seed = 2403L * keys + c[1] + window + d;
            var q = queries(8, c[1], d, new SplittableRandom(seed + 1));
            short[][][] want;
            try (var f = fill(2, d, keys, new SplittableRandom(seed))) {
                want = twin(f, q, keys, window);
            }
            String what = "keys " + keys + " rows " + c[1] + " window " + window + " d " + d;
            for (var m : mappings) {
                try (var f = fill(2, d, keys, new SplittableRandom(seed))) {   // solo() truncates: a fresh fill per mapping
                    m.apply(() -> {
                        assertSame(want, run(f, q, window), keys, m + ": straddling pass, " + what);
                        assertSame(want, solo(f, q, window, keys), keys, m + ": straddling rows alone, " + what);
                    });
                }
            }
        }
    }

    /**
     * Non-finite bits in the pool past the sequence's end (memory the sequence never wrote; the write check keeps NaN and
     * infinity out of written tokens) never reach the output: the kernels read no value past the last row's keys and
     * mask every score there.
     */
    @Test void staleValuesPastTheEndDoNotLeak() {
        var mappings = mappings();
        for (int[] c : new int[][] {{1100, 1}, {1100, 16}, {4100, 5}, {600, 4}}) {   // keys (not a multiple of the page), rows
            int keys = c[0], rows = c[1];
            var q = queries(8, rows, 128, new SplittableRandom(2404L + keys + rows));
            short[][][] want;
            try (var f = fill(2, 128, keys, new SplittableRandom(2414L + keys))) {
                want = twin(f, q, keys, 0);
            }
            for (var m : mappings) {
                try (var f = fill(2, 128, keys, new SplittableRandom(2414L + keys))) {
                    poisonTail(f, keys);
                    m.apply(() -> assertSame(want, run(f, q, 0), keys, m + ": NaN past the end, keys " + keys + " rows " + rows));
                }
            }
        }
    }

    /** Puts NaN keys and values straight into the pool at positions keys .. the end of the last page. */
    void poisonTail(Filled f, int keys) {
        int kvHeads = f.k().length, d = f.k()[0][0].length, ps = page(), tail = Math.ceilDiv(keys, ps) * ps - keys;
        var nan = ByteBuffer.allocate(2 * tail * d).order(ByteOrder.LITTLE_ENDIAN);
        while (nan.hasRemaining()) nan.putShort((short) 0x7E00);
        int last = f.sequence().pages()[keys / ps];
        try (var e = device.encoder()) {
            for (int h = 0; h < kvHeads; h++) {
                long at = 2L * d * (((long) last * kvHeads + h) * ps + keys % ps);
                try (var k = f.cache().keys(0).slice(at, nan.capacity()); var v = f.cache().values(0).slice(at, nan.capacity())) {
                    e.upload(k, nan.array()).upload(v, nan.array());
                }
            }
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
        }
    }

    /** An implementation and mapping: the adapted Metal kernels with forced rows per group (0: the table), or Slang. */
    record Mapping(DecodeAttention.Kernels kernels, int rowsPerGroup) {
        void apply(Runnable body) {
            var kernels0 = DecodeAttention.kernelsOverride;
            int rows0 = DecodeAttention.rowsOverride;
            DecodeAttention.kernelsOverride = kernels;
            DecodeAttention.rowsOverride = rowsPerGroup;
            try {
                body.run();
            } finally {
                DecodeAttention.kernelsOverride = kernels0;
                DecodeAttention.rowsOverride = rows0;
            }
        }

        @Override public String toString() {
            return switch (kernels) {
                case SLANG -> "slang";
                case PORTABLE -> "portable";
                case METAL -> "metal, rows per group " + (rowsPerGroup == 0 ? "by table" : rowsPerGroup);
            };
        }
    }

    /** The mappings this device runs (the test is skipped when there are none). */
    List<Mapping> mappings() {
        List<Mapping> all = List.of(new Mapping(DecodeAttention.Kernels.METAL, 0), new Mapping(DecodeAttention.Kernels.METAL, 1),
                new Mapping(DecodeAttention.Kernels.METAL, 2), new Mapping(DecodeAttention.Kernels.SLANG, 0),
                new Mapping(DecodeAttention.Kernels.PORTABLE, 0));
        List<Mapping> runs = new ArrayList<>();
        for (var m : all) {
            m.apply(() -> {
                try (var probe = DecodeAttention.create(device)) {
                    if (probe.supported()) runs.add(m);
                }
            });
        }
        org.junit.jupiter.api.Assumptions.assumeFalse(runs.isEmpty(), "needs Metal or 32-wide subgroups");
        return runs;
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }
}
