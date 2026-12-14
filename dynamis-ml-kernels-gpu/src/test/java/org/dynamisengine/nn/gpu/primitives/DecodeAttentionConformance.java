package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertNotEquals;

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
import org.dynamisengine.gpu.api.compute.GpuRecording;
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
        return fill(PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, d, page(), Math.ceilDiv(keys, page()) + 2)),
                kvHeads, d, keys, r);
    }

    /** A new sequence of {@code keys} random tokens in {@code cache} (whose Filled.close() also closes the cache). */
    Filled fill(PagedKvCache cache, int kvHeads, int d, int keys, SplittableRandom r) {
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

    /**
     * Phase 2b, amendment C (2026-12-12): growing the pools, by reallocating and copying them, changes no bit. Decode
     * attention over a sequence gives the same output before and after a growth, a sequence written into pages that exist
     * only since the growth equals the twin, and the pool generation advances (recorded work is stale).
     */
    @Test void growingThePoolsKeepsTheBits() {
        var r = new SplittableRandom(77);
        int kvHeads = 2, heads = 8, d = 128, keys = 300, rows = 4;
        try (var f = fill(kvHeads, d, keys, r)) {
            var cache = f.cache();
            var q = queries(heads, rows, d, r);
            short[][][] before = run(f, q, 0);
            long generation = cache.poolGeneration();
            int pages = cache.config().pages(), grown = 2 * pages + 3;
            var pause = cache.grow(grown);
            System.out.println("kv growth " + device.adapter().name() + ": " + pages + " -> " + grown + " pages, " + pause.toNanos() / 1e6 + " ms");
            assertEquals(generation + 1, cache.poolGeneration());
            assertEquals(grown, cache.config().pages());
            assertEquals(grown - Math.ceilDiv(keys, page()), cache.stats().free());
            short[][][] after = run(f, q, 0);
            for (int h = 0; h < heads; h++)
                for (int row = 0; row < rows; row++) assertArrayEquals(before[h][row], after[h][row], "head " + h + ", row " + row + " after growth");
            assertSame(twin(f, q, keys, 0), after, keys, "after growth");
            int more = (grown - pages - 1) * page();
            var g = fill(cache, kvHeads, d, more, r);
            try {
                assertTrue(java.util.Arrays.stream(g.sequence().pages()).anyMatch(page -> page >= pages), "uses a page made by the growth");
                var q2 = queries(heads, rows, d, r);
                assertSame(twin(g, q2, more, 0), run(g, q2, 0), more, "on pages made by the growth");
            } finally {
                g.sequence().close();
            }
            assertThrows(IllegalArgumentException.class, () -> cache.grow(grown - 1));
        }
    }

    /**
     * Phase 2b gate (Larry, 2026-12-12): a step recorded before a growth is refused afterwards (requireCurrent), never
     * replayed against the old pool; re-recorded, it equals a fresh run.
     */
    @Test void aStaleRecordingIsRefusedAfterGrowth() {
        var r = new SplittableRandom(78);
        int kvHeads = 2, heads = 8, d = 128, keys = 300, rows = 2;
        try (var f = fill(kvHeads, d, keys, r)) {
            var cache = f.cache();
            var q = queries(heads, rows, d, r);
            short[][][] fresh = run(f, q, 0);
            long generation = cache.poolGeneration();
            assertArrayEquals(flat(fresh), flat(replayTwice(f, q)), "a recording replays like a fresh run");
            cache.grow(cache.config().pages() + 5);
            var stale = assertThrows(IllegalStateException.class, () -> cache.requireCurrent(generation));
            assertTrue(stale.getMessage().contains("re-record"), stale.getMessage());
            cache.requireCurrent(cache.poolGeneration());
            assertArrayEquals(flat(fresh), flat(replayTwice(f, q)), "re-recorded after growth, it equals the fresh run");
        }
    }

    /**
     * Phase 2b admission: admit gives a sequence pages without writing KV or advancing it; a fork shares only written
     * pages; an admission past the free pages is RESOURCE_EXHAUSTED and changes nothing; attention is unchanged.
     */
    @Test void admittedPagesAreReservedButNotWrittenOrShared() {
        var r = new SplittableRandom(79);
        int kvHeads = 2, heads = 8, d = 128, keys = 300, rows = 2;
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, d, page(), 64));
        try (var f = fill(cache, kvHeads, d, keys, r)) {
            var q = queries(heads, rows, d, r);
            short[][][] before = run(f, q, 0);
            int written = Math.ceilDiv(keys, page()), free = cache.stats().free();
            cache.admit(f.sequence(), 5 * page());
            assertEquals(keys, f.sequence().tokens(), "admission does not advance the sequence");
            assertEquals(Math.ceilDiv(keys + 5 * page(), page()), f.sequence().pages().length);
            assertEquals(free - (f.sequence().pages().length - written), cache.stats().free());
            cache.admit(f.sequence(), page());   // already covered: takes nothing
            assertEquals(Math.ceilDiv(keys + 5 * page(), page()), f.sequence().pages().length);
            try (var g = cache.fork(f.sequence())) {
                assertEquals(written, g.pages().length, "a fork shares only written pages");
                int[] parent = f.sequence().pages(), child = g.pages();
                for (int i = 0; i < child.length; i++) assertEquals(parent[i], child[i], "written page " + i + " is shared");
                for (int i = child.length; i < parent.length; i++)
                    for (int c : child) assertNotEquals(parent[i], c, "admitted page " + i + " is never the child's");
            }
            int freeNow = cache.stats().free();
            var refused = assertThrows(org.dynamisengine.gpu.api.compute.ComputeException.class, () -> cache.admit(f.sequence(), 1000 * page()));
            assertEquals(org.dynamisengine.gpu.api.compute.ComputeException.Code.RESOURCE_EXHAUSTED, refused.code());
            assertEquals(freeNow, cache.stats().free(), "a refused admission changes nothing");
            short[][][] after = run(f, q, 0);
            for (int h = 0; h < heads; h++)
                for (int row = 0; row < rows; row++) assertArrayEquals(before[h][row], after[h][row], "head " + h + ", row " + row);
            assertSame(twin(f, q, keys, 0), after, keys, "with admitted pages");
        }
    }

    /** Admission when the sequence ends exactly on a page boundary: no partial page, so a fork shares only full pages. */
    @Test void admissionAtAPageBoundaryIsNotShared() {
        var r = new SplittableRandom(80);
        int kvHeads = 2, d = 128, keys = 4 * page();
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, d, page(), 16));
        try (var f = fill(cache, kvHeads, d, keys, r)) {
            cache.admit(f.sequence(), 3 * page());
            assertEquals(7, f.sequence().pages().length);
            try (var g = cache.fork(f.sequence())) {
                assertEquals(4, g.pages().length, "only the 4 written pages");
                assertEquals(java.util.Arrays.toString(java.util.Arrays.copyOf(f.sequence().pages(), 4)), java.util.Arrays.toString(g.pages()));
                assertEquals(0, cache.pagesNeeded(f.sequence(), 3 * page()), "the parent's next 3 pages are its admitted ones");
                assertEquals(1, cache.pagesNeeded(g, 1), "the child takes a fresh page, not an admitted one");
            }
        }
    }

    private static short[] flat(short[][][] o) {
        int n = 0;
        for (short[][] h : o) for (short[] row : h) n += row.length;
        short[] out = new short[n];
        int i = 0;
        for (short[][] h : o) for (short[] row : h) for (short x : row) out[i++] = x;
        return out;
    }

    /** Records the pass once, checks the cache's generation, submits the recording twice, and returns the second output. */
    private short[][][] replayTwice(Filled f, short[][][] q) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length;
        var qb = ByteBuffer.allocate(2 * heads * queries * d).order(ByteOrder.LITTLE_ENDIAN);
        for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
        short[][][] o = new short[heads][queries][d];
        try (var attention = DecodeAttention.create(device); var gq = buffer(qb.capacity()); var go = buffer(qb.capacity())) {
            try (var e = device.encoder()) {
                e.upload(gq, qb.array());
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            long generation = f.cache().poolGeneration();
            GpuRecording recording;
            try (var e = device.encoder()) {
                attention.encode(e, gq, f.cache(), 0, f.sequence(), go, heads, queries, 0, (float) (1 / Math.sqrt(d)));
                recording = e.record();
            }
            try (recording) {
                for (int run = 0; run < 2; run++) {
                    f.cache().requireCurrent(generation);
                    try (var s = device.queue().submit(recording)) { assertTrue(s.await(WAIT)); }
                }
            }
            try (var e = device.encoder()) {
                var read = e.download(go);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                var shorts = ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
                for (short[][] h : o) for (short[] row : h) shorts.get(row);
            }
        }
        return o;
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

    /**
     * Phase 3 (2026-12-14): both shared KV reads (a group per KV head serving its 4 query heads: as the rows of each SIMD
     * group, {@code attn_decode_metal_*_kv4}, and as SIMD groups, {@code attn_decode_metal_*_kvg4}) equal the current
     * Metal kernels (a group per query head) and the CPU twin bit for bit, at the Llama 3.1 8B shape
     * (32 query heads, 8 KV heads, D 128, 64-key pages): 1K to 32K keys at page (64) and chunk (32) edges and every NSG
     * threshold, decode rows, passes of 5 and 16 rows, passes straddling an NSG threshold, and a window. One fill of
     * 33,024 keys, truncated case by case (longest first). D 64 and 256 run in {@link #equalsTheTwin} with every mapping.
     */
    @Test void sharedKvReadEqualsTheCurrentKernelsAndTheTwin() {
        var kv4 = new Mapping(DecodeAttention.Kernels.METAL, 0, DecodeAttention.SharedKv.ROWS);
        var kvg4 = new Mapping(DecodeAttention.Kernels.METAL, 0, DecodeAttention.SharedKv.GROUPS);
        var current = new Mapping(DecodeAttention.Kernels.METAL, 0);
        org.junit.jupiter.api.Assumptions.assumeTrue(mappings().contains(kvg4), "the Metal kernels");
        for (var m : List.of(kv4, kvg4))
            m.apply(() -> { try (var a = DecodeAttention.create(device)) { assertTrue(a.sharesKv(32, 8, 128, PAGE), m + ": applies at 32/8 heads, D 128 on this device"); } });
        current.apply(() -> { try (var a = DecodeAttention.create(device)) { assertTrue(!a.sharesKv(32, 8, 128, PAGE), "sharedKv=off runs the current kernels"); } });
        int[][] cases = {   // keys, rows, window; keys descending (the sequence is truncated)
            {33024, 1, 0}, {33024, 5, 0}, {32769, 1, 0}, {32768, 1, 0}, {32768, 16, 300}, {32767, 1, 0}, {16385, 1, 0}, {16384, 1, 0},
            {16383, 1, 0}, {8448, 1, 0}, {8193, 1, 0}, {8193, 5, 0}, {8192, 1, 0}, {8191, 1, 0}, {4352, 1, 0}, {4352, 16, 300},
            {4104, 16, 0}, {4097, 1, 0}, {4096, 1, 0}, {4096, 16, 0}, {4095, 1, 0}, {2056, 16, 0}, {2049, 1, 0}, {2048, 1, 0},
            {2047, 1, 0}, {1025, 1, 0}, {1025, 5, 0}, {1024, 1, 0}, {1024, 16, 0}, {1023, 1, 0}, {100, 1, 0}, {33, 4, 0}, {16, 16, 0}};
        var r = new SplittableRandom(2420);
        try (var f = fill(8, 128, 33024, r.split())) {
            for (int[] c : cases) {
                int keys = c[0], rows = c[1], window = c[2];
                f.cache().truncate(f.sequence(), keys);
                var q = queries(32, rows, 128, r.split());
                short[][][] want = twinParallel(f, q, keys, window);
                short[][][][] got = new short[3][][][];
                kv4.apply(() -> got[0] = run(f, q, window));
                kvg4.apply(() -> got[2] = run(f, q, window));
                current.apply(() -> got[1] = run(f, q, window));
                String what = "keys " + keys + " rows " + rows + " window " + window;
                assertSame(want, got[1], keys, "current kernels vs the twin, " + what);
                assertSame(want, got[0], keys, "shared KV read (kv4) vs the twin, " + what);
                assertSame(got[1], got[0], keys, "shared KV read (kv4) vs the current kernels, " + what);
                assertSame(want, got[2], keys, "shared KV read (kvg4) vs the twin, " + what);
                assertSame(got[1], got[2], keys, "shared KV read (kvg4) vs the current kernels, " + what);
            }
        }
    }

    /** {@link #twin}, heads in parallel. */
    static short[][][] twinParallel(Filled f, short[][][] q, int keys, int window) {
        int heads = q.length, queries = q[0].length, d = q[0][0].length, hpk = heads / f.k().length;
        short[][][] want = new short[heads][queries][d];
        java.util.stream.IntStream.range(0, heads * queries).parallel().forEach(hr -> {
            int h = hr / queries, row = hr % queries, n = keys - queries + 1 + row, start = window == 0 || n <= window ? 0 : n - window;
            float[] o = DecodeAttention.reference(q[h][row], f.of(h / hpk), n, start, (float) (1 / Math.sqrt(d)));
            for (int i = 0; i < d; i++) want[h][row][i] = Float.floatToFloat16(o[i]);
        });
        return want;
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

    /**
     * An implementation and mapping: the adapted Metal kernels with the shared KV read ({@code sharedKv}, where heads are
     * 4 per KV head) or forced rows per group (0: the table), or Slang.
     */
    record Mapping(DecodeAttention.Kernels kernels, int rowsPerGroup, DecodeAttention.SharedKv sharedKv) {
        Mapping(DecodeAttention.Kernels kernels, int rowsPerGroup) { this(kernels, rowsPerGroup, DecodeAttention.SharedKv.OFF); }

        void apply(Runnable body) {
            var kernels0 = DecodeAttention.kernelsOverride;
            int rows0 = DecodeAttention.rowsOverride;
            var shared0 = DecodeAttention.sharedKv;
            DecodeAttention.kernelsOverride = kernels;
            DecodeAttention.rowsOverride = rowsPerGroup;
            DecodeAttention.sharedKv = sharedKv;
            try {
                body.run();
            } finally {
                DecodeAttention.kernelsOverride = kernels0;
                DecodeAttention.rowsOverride = rows0;
                DecodeAttention.sharedKv = shared0;
            }
        }

        @Override public String toString() {
            return switch (kernels) {
                case SLANG -> "slang";
                case PORTABLE -> "portable";
                case METAL -> switch (sharedKv) {
                    case ROWS -> "metal, shared KV read, heads as rows (kv4; 4 query heads per KV head, else rows by table)";
                    case GROUPS -> "metal, shared KV read, heads as SIMD groups (kvg4; 4 query heads per KV head, else rows by table)";
                    case OFF -> "metal, rows per group " + (rowsPerGroup == 0 ? "by table" : rowsPerGroup);
                };
            };
        }
    }

    /** The mappings this device runs (the test is skipped when there are none). */
    List<Mapping> mappings() {
        List<Mapping> all = List.of(new Mapping(DecodeAttention.Kernels.METAL, 0, DecodeAttention.SharedKv.GROUPS),
                new Mapping(DecodeAttention.Kernels.METAL, 0, DecodeAttention.SharedKv.ROWS), new Mapping(DecodeAttention.Kernels.METAL, 0),
                new Mapping(DecodeAttention.Kernels.METAL, 1), new Mapping(DecodeAttention.Kernels.METAL, 2),
                new Mapping(DecodeAttention.Kernels.SLANG, 0), new Mapping(DecodeAttention.Kernels.PORTABLE, 0));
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
