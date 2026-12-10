package org.dynamisengine.nn.gpu.primitives;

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
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * Contract v2 C2.4 on a device (Phase 2a W2): the decode kernels equal {@link DecodeAttention#reference} bit for bit
 * with the software exp, and every row is independent of the pass it is in (also with the device exp): a row inside a
 * 1–16-row pass equals the same row computed alone, including passes that straddle a key-count range boundary.
 */
abstract class DecodeAttentionConformance {
    protected abstract GpuProvider provider();
    protected GpuDevice device;
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int PAGE = 64;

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
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, d, PAGE, Math.ceilDiv(keys, PAGE) + 2));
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
    short[][][] run(Filled f, short[][][] q, int window, boolean softwareExp) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length;
        var qb = ByteBuffer.allocate(2 * heads * queries * d).order(ByteOrder.LITTLE_ENDIAN);
        for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
        short[][][] o = new short[heads][queries][d];
        try (var attention = DecodeAttention.create(device, softwareExp); var gq = buffer(qb.capacity()); var go = buffer(qb.capacity());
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
    short[][][] solo(Filled f, short[][][] q, int window, boolean softwareExp, int keys) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length;
        short[][][] o = new short[heads][queries][d];
        for (int r = queries - 1; r >= 0; r--) {   // longest first: truncation only shrinks the sequence
            int n = keys - queries + 1 + r;
            f.cache().truncate(f.sequence(), n);
            short[][][] one = new short[heads][1][];
            for (int h = 0; h < heads; h++) one[h][0] = q[h][r];
            short[][][] out = run(f, one, window, softwareExp);
            for (int h = 0; h < heads; h++) o[h][r] = out[h][0];
        }
        return o;
    }

    void checkTwin(Filled f, short[][][] q, short[][][] got, int keys, int window, String what) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length, hpk = heads / f.k().length;
        for (int h = 0; h < heads; h++)
            for (int r = 0; r < queries; r++) {
                int n = keys - queries + 1 + r, start = window == 0 || n <= window ? 0 : n - window;
                float[] want = DecodeAttention.reference(q[h][r], f.of(h / hpk), n, start, (float) (1 / Math.sqrt(d)));
                for (int i = 0; i < d; i++)
                    assertEquals(Float.floatToFloat16(want[i]), got[h][r][i], what + " head " + h + " row " + r + " (n = " + n + ") dim " + i);
            }
    }

    /** In both kernel mappings the device has. */
    @Test void equalsTheTwin() { forEachMapping(this::equalsTheTwinInMapping); }

    private void equalsTheTwinInMapping() {
        var r = new SplittableRandom(2401);
        int[][] shapes = {{8, 2, 64}, {8, 2, 128}, {8, 2, 256}, {4, 4, 128}, {16, 2, 128}};   // heads, kvHeads, headDim
        for (int[] s : shapes) {
            for (int keys : new int[] {16, 33, 600, 1100, 4100}) {
                try (var f = fill(s[1], s[2], keys, r.split())) {
                    for (int queries : new int[] {1, 4, 16}) {
                        if (queries > keys) continue;
                        for (int window : new int[] {0, 300}) {
                            var q = queries(s[0], queries, s[2], r.split());
                            checkTwin(f, q, run(f, q, window, true), keys, window,
                                    "heads " + s[0] + "/" + s[1] + " d " + s[2] + " keys " + keys + " rows " + queries + " window " + window);
                        }
                    }
                }
            }
        }
    }

    /** In both kernel mappings the device has. */
    @Test void rowsAreIndependentOfThePass() { forEachMapping(this::rowsAreIndependentOfThePassInMapping); }

    private void rowsAreIndependentOfThePassInMapping() {
        var r = new SplittableRandom(2402);
        for (boolean softwareExp : new boolean[] {true, false}) {
            for (int keys : new int[] {1040, 4111}) {
                try (var f = fill(2, 128, keys, r.split())) {
                    var q = queries(8, 16, 128, r.split());
                    short[][][] pass = run(f, q, 0, softwareExp), alone = solo(f, q, 0, softwareExp, keys);
                    for (int h = 0; h < 8; h++)
                        for (int row = 0; row < 16; row++)
                            for (int i = 0; i < 128; i++)
                                assertEquals(alone[h][row][i], pass[h][row][i], "exp " + (softwareExp ? "software" : "device") + " keys " + keys + " head " + h + " row " + row + " dim " + i);
                }
            }
        }
    }

    /** Rows n = 16,383 .. 16,398: the first row has S = 512, the rest S = 1024; each equals the twin and its solo run. */
    /** In both kernel mappings the device has. */
    @Test void passStraddlingARangeBoundary() { forEachMapping(this::passStraddlingARangeBoundaryInMapping); }

    private void passStraddlingARangeBoundaryInMapping() {
        var r = new SplittableRandom(2403);
        int keys = 16398;
        try (var f = fill(2, 128, keys, r.split())) {
            var q = queries(8, 16, 128, r.split());
            short[][][] pass = run(f, q, 0, true);
            checkTwin(f, q, pass, keys, 0, "straddling pass");
            short[][][] alone = solo(f, q, 0, true, keys);
            for (int h = 0; h < 8; h++)
                for (int row = 0; row < 16; row++)
                    for (int i = 0; i < 128; i++)
                        assertEquals(alone[h][row][i], pass[h][row][i], "straddle head " + h + " row " + row + " dim " + i);
        }
    }

    /** Runs body in every kernel mapping (where it runs; else the portable kernel stands in): the same order, the same bits. */
    void forEachMapping(Runnable body) {
        var saved = DecodeAttention.forceMapping;
        try {
            for (var mapping : DecodeAttention.Mapping.values()) {
                DecodeAttention.forceMapping = mapping;
                body.run();
            }
        } finally {
            DecodeAttention.forceMapping = saved;
        }
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }
}
