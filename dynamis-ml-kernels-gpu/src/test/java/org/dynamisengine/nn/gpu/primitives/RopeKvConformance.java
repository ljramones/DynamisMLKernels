package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.KitOptions;
import org.dynamisengine.gpu.api.compute.kit.StridedView;
import org.dynamisengine.gpu.kernels.Cast;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.*;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.SplittableRandom;
import static org.junit.jupiter.api.Assertions.*;

/**
 * Phase 3 (the maintainer, 2026-12-14): the RoPE + KV-write fold ({@link QuantizedGemm#encodeRopeKv}) and its fallback
 * ({@link RopeKv#encode}) against the separate dispatches they replace, byte for byte: the rotated queries and every byte of
 * the cache's K and V pools (pre-filled with a NaN sentinel, so an unwritten or misplaced half can't match), for the
 * engine's layers (the stacked q|k|v; q, k and v apart with a Q6_K v), smaller heads, FP16 and FP32 C, default and fast
 * exact mode, both thread mappings of the packed kernels, positions at page edges of a non-contiguous page table, and RoPE
 * positions apart from the KV position. Small cases are also checked against the CPU twins. The Phase 3 shape cases
 * (2026-12-14) add both layer forms at the head geometries of Llama 3.2 1B (32 / 8 heads of 64, k 2048), 3.2 3B (24 / 8
 * of 128, k 3072) and 3.1 70B (64 / 8 of 128, k 8192), to the fold and, as geometries, to the fallback.
 */
abstract class RopeKvConformance {
    protected abstract GpuProvider provider();
    protected GpuDevice device;
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int PAGE = 64, TABLE = 256, LAYER = 1;
    static final int SENTINEL = 0x7E017E01;   // two NaN halves no kernel produces

    @BeforeEach void open() { device = provider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(16, (bytes + 15) & ~15L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** Uploads {@code bytes} to the start of {@code buffer} (an upload must fill its destination exactly). */
    static GpuCommandEncoder put(GpuCommandEncoder e, GpuBuffer buffer, byte[] bytes) {
        try (var view = buffer.slice(0, bytes.length)) { return e.upload(view, bytes); }
    }

    /**
     * Weights of realistic magnitude (Gaussian, 0.02): one pattern of up to 256 rows quantized and repeated (K formats keep
     * codes, high bits and parameters in separate regions; {@link QuantizedConformance#repeatKRows} repeats each).
     */
    static byte[] gaussianWeights(QuantizedMatrix w, SplittableRandom r) {
        int rows = w.rows() % 256 == 0 ? 256 : w.rows();
        var pattern = new QuantizedMatrix(w.format(), 256, rows, w.cols());
        float[] x = new float[rows * w.cols()];
        for (int i = 0; i < x.length; i++) x[i] = (float) (r.nextGaussian() * 0.02);
        byte[] one = pattern.quantize(x);
        return rows == w.rows() ? one : QuantizedConformance.repeatKRows(w, pattern, one);
    }

    void submit(GpuCommandEncoder e) {
        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
    }

    /** A llama-3-style table: angle p theta^(-2i/d) / factor[i], factors 1..7, from double, as the engine builds it. */
    static Rope.Table table(int positions, int headDim) {
        float[] cs = new float[positions * headDim];
        for (int i = 0; i < headDim / 2; i++) {
            double frequency = StrictMath.pow(500000.0, -2.0 * i / headDim) / (1 + i % 7);
            for (int p = 0; p < positions; p++) {
                cs[p * headDim + 2 * i] = (float) StrictMath.cos(p * frequency);
                cs[p * headDim + 2 * i + 1] = (float) StrictMath.sin(p * frequency);
            }
        }
        return Rope.Table.of(positions, headDim, cs);
    }

    /** One projection of a layer: its format and the q, k and v rows it holds (in that order). */
    record Proj(Format format, RopeKv.Rows rows) {}
    /** A layer's q|k|v projections, in row order, over one FP16 row of k elements. */
    record Case(String name, int heads, int kvHeads, int headDim, int k, List<Proj> projections, boolean twin) {
        int q() { return heads * headDim; }
        int kv() { return kvHeads * headDim; }
        int rows() { return q() + 2 * kv(); }
    }

    static List<Case> cases() {
        return List.of(
                new Case("engine stacked q|k|v, Q4_K (16 same-format layers)", 32, 8, 128, 4096,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(4096, 1024, 1024))), false),
                new Case("engine q, k, v apart, Q6_K v (16 Q6_K-v layers)", 32, 8, 128, 4096,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(4096, 0, 0)), new Proj(Format.Q4K, new RopeKv.Rows(0, 1024, 0)),
                                new Proj(Format.Q6K, new RopeKv.Rows(0, 0, 1024))), false),
                new Case("stacked q|k|v, Q6_K", 32, 8, 128, 4096, List.of(new Proj(Format.Q6K, new RopeKv.Rows(4096, 1024, 1024))), false),
                new Case("q|k stacked, v apart Q4_K, Q6_K k (small heads)", 4, 2, 64, 2048,
                        List.of(new Proj(Format.Q6K, new RopeKv.Rows(256, 128, 0)), new Proj(Format.Q4K, new RopeKv.Rows(0, 0, 128))), true),
                new Case("small heads stacked, Q4_K", 4, 2, 64, 1024, List.of(new Proj(Format.Q4K, new RopeKv.Rows(256, 128, 128))), true),
                // k and v alone at the packed kernels' shape (no q projection), so the 16-thread mapping's packed fold runs too
                new Case("k Q4_K and v Q6_K apart, the packed shape", 0, 8, 128, 4096,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(0, 1024, 0)), new Proj(Format.Q6K, new RopeKv.Rows(0, 0, 1024))), false),
                // Phase 3 shape cases (2026-12-14), the engine's two layer forms at each model: Llama 3.2 1B (32 / 8 heads
                // of 64, k 2048), 3.2 3B (24 / 8 heads of 128, k 3072) and 3.1 70B (64 / 8 heads of 128, k 8192). None is
                // the packed K/V kernels' shape, so every instance that folds takes the one-row fold. Appended, so the
                // cases above keep their seeds and indices (foldReportsAsTheSeparateKernelsDo takes cases 3 and 4)
                new Case("1B stacked q|k|v, Q4_K", 32, 8, 64, 2048,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(2048, 512, 512))), false),
                new Case("1B q, k, v apart, Q6_K v", 32, 8, 64, 2048,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(2048, 0, 0)), new Proj(Format.Q4K, new RopeKv.Rows(0, 512, 0)),
                                new Proj(Format.Q6K, new RopeKv.Rows(0, 0, 512))), false),
                new Case("3B stacked q|k|v, Q4_K", 24, 8, 128, 3072,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(3072, 1024, 1024))), false),
                new Case("3B q, k, v apart, Q6_K v", 24, 8, 128, 3072,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(3072, 0, 0)), new Proj(Format.Q4K, new RopeKv.Rows(0, 1024, 0)),
                                new Proj(Format.Q6K, new RopeKv.Rows(0, 0, 1024))), false),
                new Case("70B stacked q|k|v, Q4_K", 64, 8, 128, 8192,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(8192, 1024, 1024))), false),
                new Case("70B q, k, v apart, Q6_K v", 64, 8, 128, 8192,
                        List.of(new Proj(Format.Q4K, new RopeKv.Rows(8192, 0, 0)), new Proj(Format.Q4K, new RopeKv.Rows(0, 1024, 0)),
                                new Proj(Format.Q6K, new RopeKv.Rows(0, 0, 1024))), false));
    }

    /** (KV position, RoPE position) pairs: page edges of the non-contiguous table, and a RoPE angle apart from the slot. */
    static final int[][] POSITIONS = {{0, 0}, {63, 63}, {64, 64}, {150, 150}, {199, 199}, {5, 255}, {130, 17}};

    /** The cache and a sequence of 200 tokens over pages 0, 2, 4 and 5 (another sequence holds 1 and 3). */
    record Kv(PagedKvCache cache, PagedKvCache.Sequence seq, PagedKvCache.Sequence other) implements AutoCloseable {
        @Override public void close() { seq.close(); other.close(); cache.close(); }
    }

    Kv kv(int kvHeads, int headDim) {
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(2, kvHeads, headDim, PAGE, 8));
        var seq = cache.newSequence();
        var other = cache.newSequence();
        try (var e = device.encoder()) {
            cache.reserve(e, seq, 64);
            cache.reserve(e, other, 64);
            cache.reserve(e, seq, 64);
            cache.reserve(e, other, 32);
            cache.reserve(e, seq, 72);
            submit(e);
        }
        assertArrayEquals(new int[] {0, 2, 4, 5}, seq.pages());
        return new Kv(cache, seq, other);
    }

    /** Fills both layers' pools and the queries with the sentinel. */
    void fill(GpuCommandEncoder e, PagedKvCache cache, GpuBuffer queries) {
        for (int l = 0; l < 2; l++) e.fill(cache.keys(l), SENTINEL).fill(cache.values(l), SENTINEL);
        e.fill(queries, SENTINEL);
    }

    /** Downloads of the queries (the first {@code qBytes}) and both layers' pools. */
    List<GpuReadback> read(GpuCommandEncoder e, PagedKvCache cache, GpuBuffer queries, long qBytes) {
        var reads = new ArrayList<GpuReadback>();
        try (var qv = queries.slice(0, Math.max(16, qBytes))) { reads.add(e.download(qv)); }
        for (int l = 0; l < 2; l++) { reads.add(e.download(cache.keys(l))); reads.add(e.download(cache.values(l))); }
        return reads;
    }

    static void assertSameBytes(List<GpuReadback> expect, List<GpuReadback> got, String what) {
        String[] names = {"queries", "layer 0 keys", "layer 0 values", "layer 1 keys", "layer 1 values"};
        for (int i = 0; i < expect.size(); i++) {
            byte[] x = expect.get(i).bytes(), y = got.get(i).bytes();
            assertEquals(x.length, y.length, what + ": " + names[i] + " length");
            int first = -1;
            for (int j = 0; j < x.length && first < 0; j++) if (x[j] != y[j]) first = j;
            assertEquals(-1, first, what + ": " + names[i] + " differ first at byte " + first);
        }
    }

    /** The separate dispatches of one layer (the engine's): each projection, RoPE of q and k, the KV write. */
    final class Separate implements AutoCloseable {
        final Rope ropeQ, ropeK;
        final Cast cast = Cast.create(device);
        final Precision out;
        Separate(Precision out) {
            this.out = out;
            ropeQ = Rope.create(device, out, out);
            ropeK = Rope.create(device, out, Precision.FP16);
        }
        void encode(GpuCommandEncoder e, QuantizedGemm g, Case cs, GpuBuffer a, List<QuantizedMatrix> ws, List<GpuBuffer> packed,
                GpuBuffer c, GpuBuffer kr, GpuBuffer vh, RopeKv.Target t) {
            int ob = out.bytes(), row = 0;
            for (int p = 0; p < ws.size(); p++) {
                var w = ws.get(p);
                try (var cv = c.slice((long) ob * row, (long) ob * w.rows())) {
                    g.encode(e, a, w, packed.get(p), cv, GemmF16.Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0));
                }
                row += w.rows();
            }
            try (var kv = c.slice((long) ob * cs.q(), (long) ob * cs.kv()); var vv = c.slice((long) ob * (cs.q() + cs.kv()), (long) ob * cs.kv())) {
                if (cs.q() > 0) {
                    try (var qv = c.slice(0, (long) ob * cs.q())) {
                        ropeQ.encode(e, qv, t.positions(), t.table(), t.tableBuffer(), t.queries(), Rope.Shape.of(1, cs.heads(), cs.headDim(), Rope.Layout.INTERLEAVED));
                    }
                }
                ropeK.encode(e, kv, t.positions(), t.table(), t.tableBuffer(), kr, Rope.Shape.of(1, cs.kvHeads(), cs.headDim(), Rope.Layout.INTERLEAVED));
                GpuBuffer v = vv;
                if (out == Precision.FP32) {
                    cast.cast(e, Cast.Type.FP32, Cast.Type.FP16, vv, StridedView.contiguous(cs.kv()), vh, StridedView.contiguous(cs.kv()));
                    v = vh;
                }
                t.cache().write(e, t.layer(), t.sequence(), t.position(), kr, v, 1, cs.headDim(), cs.kv());
            }
        }
        @Override public void close() { ropeQ.close(); ropeK.close(); cast.close(); }
    }

    /** One QuantizedGemm configuration: its output, mode and (packed kernels) thread mapping. */
    record Instance(String name, QuantizedGemm gemm, Precision out) {}

    /**
     * The fold equals the separate dispatches, byte for byte, on every instance the device runs it on: the portable
     * instance (the one-row entry's fold) in FP16 and FP32 C, default and fast exact; the fixed-dispatch instance (the packed
     * K/V kernels' fold where the device takes them) in both thread mappings.
     */
    @Test void foldEqualsTheSeparateDispatches() {
        int savedThreads = QuantizedGemm.threadsOverride;
        var instances = new ArrayList<Instance>();
        int folded = 0, compared = 0, twins = 0, packedRuns = 0;
        var report = new StringBuilder();
        try {
            for (var out : List.of(Precision.FP16, Precision.FP32))
                for (boolean exact : new boolean[] {false, true})
                    instances.add(new Instance("portable " + out + (exact ? " fast exact" : " default"),
                            new KitOptions(exact, false).call(() -> QuantizedGemm.create(device, GemmF16.Input.FP16, out)), out));
            for (int threads : QuantizedGemm.pairedFits(device.capabilities()) ? new int[] {32, 16} : new int[] {16}) {
                QuantizedGemm.threadsOverride = threads;
                for (boolean exact : new boolean[] {false, true})
                    instances.add(new Instance("fixed FP16 threads " + threads + (exact ? " fast exact" : " default"),
                            new KitOptions(exact, false).call(() -> QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16)),
                            Precision.FP16));
            }
            QuantizedGemm.threadsOverride = savedThreads;
            Assumptions.assumeTrue(instances.stream().anyMatch(i -> i.gemm().skinny1Route() || i.gemm().supportsPackedQkv()),
                    "neither fold runs on " + device.adapter().name());
            long seed = 20261214;
            for (var cs : cases()) {
                var r = new SplittableRandom(seed++);
                var ws = new ArrayList<QuantizedMatrix>();
                var bytes = new ArrayList<byte[]>();
                for (var p : cs.projections()) {
                    var w = new QuantizedMatrix(p.format(), 256, p.rows().total(), cs.k());
                    ws.add(w);
                    bytes.add(seed % 2 == 0 ? QuantizedConformance.rawWeights(w, r) : gaussianWeights(w, r));
                }
                short[] a = QuantizedConformance.skinny1Activations(cs.k(), (int) (seed % 2) * 2, r);
                var tab = table(TABLE, cs.headDim());
                var packed = new ArrayList<GpuBuffer>();
                try (var kv = kv(cs.kvHeads(), cs.headDim()); var ga = buffer(2L * cs.k()); var gt = buffer(4L * TABLE * cs.headDim());
                     var gp = buffer(16); var c = buffer(4L * cs.rows()); var kr = buffer(2L * cs.kv()); var vh = buffer(2L * cs.kv());
                     var qr1 = buffer(4L * cs.q()); var qr2 = buffer(4L * cs.q())) {
                    try (var e = device.encoder()) {
                        put(e, ga, QuantizedConformance.halfBytes(a)); put(e, gt, tab.bytes());
                        for (int p = 0; p < ws.size(); p++) {
                            var b = buffer(bytes.get(p).length);
                            packed.add(b);
                            put(e, b, bytes.get(p));
                        }
                        submit(e);
                    }
                    for (var inst : instances) {
                        var g = inst.gemm();
                        var probe = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr2, kv.cache(), LAYER, kv.seq(), 0);
                        var paths = new ArrayList<QuantizedGemm.Path>();
                        for (int p = 0; p < ws.size(); p++) paths.add(g.ropeKvPath(ga, ws.get(p), packed.get(p), cs.projections().get(p).rows(), probe));
                        // the route each projection takes: the packed fold where the instance takes the packed K/V kernel, else the
                        // one-row entry's where it takes that, else none
                        for (int p = 0; p < ws.size(); p++) {
                            var w = ws.get(p);
                            var rows = cs.projections().get(p).rows();
                            boolean kvShape = w.rows() == 1024 && w.cols() == 4096 && rows.q() == 0;
                            var expect = g.supportsPackedQkv() && kvShape ? QuantizedGemm.Path.PACKED_KV
                                    : g.skinny1Route() ? QuantizedGemm.Path.SKINNY1 : null;
                            assertEquals(expect, paths.get(p), inst.name() + ", " + cs.name() + ": projection " + p + "'s fold route");
                        }
                        if (paths.contains(null)) continue;
                        if (paths.contains(QuantizedGemm.Path.PACKED_KV)) packedRuns++;
                        folded++;
                        try (var separate = new Separate(inst.out())) {
                            int ob = inst.out().bytes();
                            for (int[] pos : POSITIONS) {
                                String what = inst.name() + ", " + cs.name() + ", KV position " + pos[0] + ", RoPE position " + pos[1] + " " + paths;
                                var t1 = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr1, kv.cache(), LAYER, kv.seq(), pos[0]);
                                var t2 = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr2, kv.cache(), LAYER, kv.seq(), pos[0]);
                                byte[] posBytes = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).putInt(pos[1]).array();
                                List<GpuReadback> expect, got;
                                try (var e = device.encoder()) {
                                    put(e, gp, posBytes).fill(c, SENTINEL).fill(kr, SENTINEL).fill(vh, SENTINEL);
                                    fill(e, kv.cache(), qr1);
                                    separate.encode(e, g, cs, ga, ws, packed, c, kr, vh, t1);
                                    expect = read(e, kv.cache(), qr1, (long) ob * cs.q());
                                    submit(e);
                                }
                                try (var e = device.encoder()) {
                                    fill(e, kv.cache(), qr2);
                                    // the engine's form (one batch for the step) and the self-checked form, alternately
                                    var batch = pos[0] % 2 == 0 ? e.batchErrors(ws.size()) : null;
                                    for (int p = 0; p < ws.size(); p++)
                                        g.encodeRopeKv(e, ga, ws.get(p), packed.get(p), cs.projections().get(p).rows(), t2, batch);
                                    got = read(e, kv.cache(), qr2, (long) ob * cs.q());
                                    submit(e);
                                }
                                assertSameBytes(expect, got, what);
                                compared++;
                                if (cs.twin() && inst.out() == Precision.FP16) {
                                    twin(cs, ws, bytes, a, tab, kv, pos, got);
                                    twins++;
                                }
                            }
                        }
                    }
                } finally {
                    packed.forEach(GpuBuffer::close);
                }
            }
            report.append(String.format("ROPEKV-FOLD %s (%s): %d instances x %d cases: %d folded configurations (%d with the packed K/V fold), %d x %d positions = %d"
                            + " byte-for-byte comparisons of the queries and both layers' K and V pools with the separate dispatches, all equal; %d also equal to the CPU twins",
                    device.adapter().name(), device.adapter().backend(), instances.size(), cases().size(), folded, packedRuns, folded, POSITIONS.length, compared, twins));
            System.out.println(report);
            assertTrue(compared > 0);
        } finally {
            QuantizedGemm.threadsOverride = savedThreads;
            for (var i : instances) i.gemm().close();
        }
    }

    /** The CPU twins: QuantizedGemm.referenceF16 (SKINNY), then Rope.reference, placed at kv_write's slots. */
    void twin(Case cs, List<QuantizedMatrix> ws, List<byte[]> bytes, short[] a, Rope.Table tab, Kv kv, int[] pos, List<GpuReadback> got) {
        short[] c = new short[cs.rows()];
        int row = 0;
        for (int p = 0; p < ws.size(); p++) {
            var w = ws.get(p);
            short[] part = new short[w.rows()];
            QuantizedGemm.referenceF16(QuantizedGemm.Algorithm.SKINNY, GemmF16.Elements.fp16(a), w, bytes.get(p), part,
                    GemmF16.Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0), GemmF16.Epilogue.NONE, null, null, null);
            System.arraycopy(part, 0, c, row, part.length);
            row += part.length;
        }
        float[] x = new float[cs.rows()];
        for (int i = 0; i < x.length; i++) x[i] = Float.float16ToFloat(c[i]);
        float[] q = new float[cs.q()], k = new float[cs.kv()];
        Rope.reference(java.util.Arrays.copyOfRange(x, 0, cs.q()), new int[] {pos[1]}, tab, q, Rope.Shape.of(1, cs.heads(), cs.headDim(), Rope.Layout.INTERLEAVED), Precision.FP16);
        Rope.reference(java.util.Arrays.copyOfRange(x, cs.q(), cs.q() + cs.kv()), new int[] {pos[1]}, tab, k,
                Rope.Shape.of(1, cs.kvHeads(), cs.headDim(), Rope.Layout.INTERLEAVED), Precision.FP16);
        var qb = ByteBuffer.wrap(got.get(0).bytes()).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < cs.q(); i++) assertEquals(Float.floatToFloat16(q[i]), qb.getShort(2 * i), "the CPU twin's rotated q at " + i);
        var kb = ByteBuffer.wrap(got.get(3).bytes()).order(ByteOrder.LITTLE_ENDIAN);
        var vb = ByteBuffer.wrap(got.get(4).bytes()).order(ByteOrder.LITTLE_ENDIAN);
        int page = kv.seq().pages()[pos[0] / PAGE];
        for (int h = 0; h < cs.kvHeads(); h++)
            for (int e = 0; e < cs.headDim(); e++) {
                long at = (((long) page * cs.kvHeads() + h) * PAGE + pos[0] % PAGE) * cs.headDim() + e;
                assertEquals(Float.floatToFloat16(k[h * cs.headDim() + e]), kb.getShort((int) (2 * at)), "the CPU twin's key " + h + "/" + e);
                assertEquals(c[cs.q() + cs.kv() + h * cs.headDim() + e], vb.getShort((int) (2 * at)), "the CPU twin's value " + h + "/" + e);
            }
    }

    /**
     * Error paths: a NaN or an infinity among the new keys and values fails the step with the separate kernels' codes and
     * position, the bytes stored still equal theirs (NaNs included); a RoPE position past the table reports
     * DG_ERROR_INDEX and leaves the rotated q and K unwritten (the separate KV write copies the stale k buffer instead),
     * V written as before.
     */
    @Test void foldReportsAsTheSeparateKernelsDo() {
        try (var g = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP16)) {
            Assumptions.assumeTrue(g.skinny1Route(), "the one-row fold doesn't run on " + device.adapter().name());
            for (var cs : List.of(cases().get(4), cases().get(3))) {
                var r = new SplittableRandom(77);
                var ws = new ArrayList<QuantizedMatrix>();
                var bytes = new ArrayList<byte[]>();
                for (var p : cs.projections()) {
                    var w = new QuantizedMatrix(p.format(), 256, p.rows().total(), cs.k());
                    ws.add(w);
                    bytes.add(gaussianWeights(w, r));
                }
                short[] a = QuantizedConformance.skinny1Activations(cs.k(), 0, r);
                a[3] = (short) 0x7C00;   // +inf: every sum is infinite or NaN
                var tab = table(TABLE, cs.headDim());
                var packed = new ArrayList<GpuBuffer>();
                try (var kv = kv(cs.kvHeads(), cs.headDim()); var ga = buffer(2L * cs.k()); var gt = buffer(4L * TABLE * cs.headDim());
                     var gp = buffer(16); var c = buffer(2L * cs.rows()); var kr = buffer(2L * cs.kv()); var vh = buffer(16);
                     var qr1 = buffer(2L * cs.q()); var qr2 = buffer(2L * cs.q()); var separate = new Separate(Precision.FP16)) {
                    try (var e = device.encoder()) {
                        put(e, gt, tab.bytes());
                        for (int p = 0; p < ws.size(); p++) {
                            var b = buffer(bytes.get(p).length);
                            packed.add(b);
                            put(e, b, bytes.get(p));
                        }
                        submit(e);
                    }
                    // the fold's reports: one slot per projection, the first failing slot in encoding order
                    int foldCodes = 0;
                    for (var p : cs.projections()) {
                        int codes = (p.rows().k() > 0 ? PagedKvCache.NONFINITE_KEY : 0) | (p.rows().v() > 0 ? PagedKvCache.NONFINITE_VALUE : 0);
                        if (codes != 0) { foldCodes = codes; break; }
                    }
                    for (boolean pastTable : new boolean[] {false, true}) {
                        int position = 70, rope = pastTable ? TABLE : 70;
                        var t1 = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr1, kv.cache(), LAYER, kv.seq(), position);
                        var t2 = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr2, kv.cache(), LAYER, kv.seq(), position);
                        byte[] ab = QuantizedConformance.halfBytes(a);
                        if (pastTable) ab = QuantizedConformance.halfBytes(QuantizedConformance.skinny1Activations(cs.k(), 0, new SplittableRandom(5)));
                        byte[] posBytes = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).putInt(rope).array();
                        String want = pastTable ? String.format("codes 0x%08x, first index 0,", 1)
                                : String.format("codes 0x%08x, first index %d,", PagedKvCache.NONFINITE_KEY | PagedKvCache.NONFINITE_VALUE, position);
                        String wantFold = pastTable ? want : String.format("codes 0x%08x, first index %d,", foldCodes, position);
                        List<GpuReadback> expect, got;
                        try (var e = device.encoder()) {
                            put(e, ga, ab); put(e, gp, posBytes).fill(kr, SENTINEL).fill(c, SENTINEL);
                            fill(e, kv.cache(), qr1);
                            separate.encode(e, g, cs, ga, ws, packed, c, kr, vh, t1);
                            expect = read(e, kv.cache(), qr1, 2L * cs.q());
                            var failure = assertThrows(ComputeException.class, () -> submit(e));
                            assertEquals(ComputeException.Code.KERNEL_ERROR, failure.code());
                            assertTrue(failure.getMessage().contains(want), cs.name() + " separate: " + failure.getMessage());
                        }
                        try (var e = device.encoder()) {
                            fill(e, kv.cache(), qr2);
                            var batch = e.batchErrors(ws.size());
                            for (int p = 0; p < ws.size(); p++) g.encodeRopeKv(e, ga, ws.get(p), packed.get(p), cs.projections().get(p).rows(), t2, batch);
                            got = read(e, kv.cache(), qr2, 2L * cs.q());
                            var failure = assertThrows(ComputeException.class, () -> submit(e));
                            assertEquals(ComputeException.Code.KERNEL_ERROR, failure.code());
                            assertTrue(failure.getMessage().contains(wantFold), cs.name() + " fold: " + failure.getMessage());
                        }
                        if (!pastTable) {
                            assertSameBytes(expect, got, cs.name() + ", non-finite keys and values");
                        } else {
                            // V as the separate write stores it; the rotated q and the K pool left as they were
                            assertArrayEquals(expect.get(2).bytes(), got.get(2).bytes(), "layer 0 values");
                            assertArrayEquals(expect.get(4).bytes(), got.get(4).bytes(), "layer 1 values");
                            for (int i : new int[] {0, 1, 3}) {
                                var b = ByteBuffer.wrap(got.get(i).bytes()).order(ByteOrder.LITTLE_ENDIAN);
                                while (b.remaining() >= 4) assertEquals(SENTINEL, b.getInt(), "untouched after the table check, readback " + i);
                            }
                        }
                    }
                } finally {
                    packed.forEach(GpuBuffer::close);
                }
            }
        }
    }

    /**
     * The routing rule (the maintainer, 2026-12-14): the fold runs only where its conformance test runs, and each
     * precondition, failing, refuses the route ({@code supportsRopeKv} false, {@code encodeRopeKv} UNSUPPORTED), so the
     * caller runs the separate dispatches. On a device outside the fold's preconditions (not native Metal, or no 32-wide
     * SIMD groups with shuffle; QuantizedGemm.ropeKvDeviceFits, whose cases RopeKvRoutingTest covers) every call is
     * refused, the engine's shapes included. Where the device fits, one call at a time breaks one precondition against a
     * control that folds: the switch, the 16-thread mapping (the one-row fold), a TILED-only instance, the halves layout, a
     * partial rotation, k or v rows other than the cache's, q rows off whole heads, no queries buffer, n % 16, k % 1024,
     * a format other than Q4_K and Q6_K, and A, W or the queries off 16 bytes.
     */
    @Test void foldIsRefusedWhereAPreconditionFails() {
        boolean savedFold = QuantizedGemm.foldEnabled;
        int savedThreads = QuantizedGemm.threadsOverride;
        var caps = device.capabilities();
        boolean fits = QuantizedGemm.ropeKvDeviceFits(device.adapter().backend(), caps, QuantizedGemm.skinny1Mode);
        var qkv = new QuantizedMatrix(Format.Q4K, 256, 6144, 4096);
        var rows = new RopeKv.Rows(4096, 1024, 1024);
        int refused = 0;
        try (var g = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP16);
             var fixed = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16); var kv = kv(8, 128);
             var ga = buffer(2 * 4352 + 64); var gw = buffer(qkv.bytes() + 64); var gp = buffer(16); var gt = buffer(4L * TABLE * 128);
             var qr = buffer(8192 + 64)) {
            var t = new RopeKv.Target(gp, table(TABLE, 128), gt, Rope.Layout.INTERLEAVED, qr, kv.cache(), LAYER, kv.seq(), 3);
            var k1 = new QuantizedMatrix(Format.Q4K, 256, 1024, 4096);
            if (!fits) {
                for (var inst : List.of(g, fixed)) {
                    assertFalse(inst.supportsRopeKv(ga, qkv, gw, rows, t), "the stacked q|k|v off the fold's devices");
                    assertFalse(inst.supportsRopeKv(ga, k1, gw, new RopeKv.Rows(0, 1024, 0), t), "k alone off the fold's devices");
                    assertFalse(inst.supportsRopeKv(ga, k1, gw, new RopeKv.Rows(0, 0, 1024), t), "v alone off the fold's devices");
                    try (var e = device.encoder()) {
                        var failure = assertThrows(ComputeException.class, () -> inst.encodeRopeKv(e, ga, qkv, gw, rows, t, null));
                        assertEquals(ComputeException.Code.UNSUPPORTED, failure.code());
                    }
                }
                System.out.printf("ROPEKV-ROUTING %s (%s): outside the fold's device preconditions; every call refused%n",
                        device.adapter().name(), device.adapter().backend());
                return;
            }
            assertTrue(g.supportsRopeKv(ga, qkv, gw, rows, t), "the control: the engine's stacked q|k|v folds");
            // the switch
            QuantizedGemm.foldEnabled = false;
            assertFalse(g.supportsRopeKv(ga, qkv, gw, rows, t), "dynamismlkernels.fold=false");
            assertFalse(fixed.supportsRopeKv(ga, k1, gw, new RopeKv.Rows(0, 1024, 0), t), "dynamismlkernels.fold=false, packed");
            try (var e = device.encoder()) {
                var failure = assertThrows(ComputeException.class, () -> g.encodeRopeKv(e, ga, qkv, gw, rows, t, null));
                assertEquals(ComputeException.Code.UNSUPPORTED, failure.code());
            }
            QuantizedGemm.foldEnabled = true;
            refused += 3;
            // the 16-thread mapping: no one-row entry, so no one-row fold (the packed fold keeps its own mapping). Under
            // dynamismlkernels.skinny1=force (tests only) the entry ignores the mapping override, as it always has
            if (!"force".equals(QuantizedGemm.skinny1Mode)) {
                QuantizedGemm.threadsOverride = 16;
                try (var g16 = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP16)) {
                    assertFalse(g16.supportsRopeKv(ga, qkv, gw, rows, t), "the 16-thread mapping");
                }
                QuantizedGemm.threadsOverride = savedThreads;
            }
            // an instance that runs TILED
            try (var tiled = QuantizedGemm.create(device, QuantizedGemm.Algorithm.TILED, GemmF16.Input.FP16, Precision.FP16)) {
                assertFalse(tiled.supportsRopeKv(ga, qkv, gw, rows, t), "a TILED instance");
            }
            refused += 2;
            // the operands
            assertFalse(g.supportsRopeKv(ga, qkv, gw, rows, new RopeKv.Target(gp, t.table(), gt, Rope.Layout.HALVES, qr, kv.cache(), LAYER, kv.seq(), 3)),
                    "the halves layout");
            assertFalse(g.supportsRopeKv(ga, qkv, gw, rows, new RopeKv.Target(gp, table(TABLE, 64), gt, Rope.Layout.INTERLEAVED, qr, kv.cache(), LAYER, kv.seq(), 3)),
                    "a table rotating 64 of 128 elements");
            assertFalse(g.supportsRopeKv(ga, qkv, gw, new RopeKv.Rows(4096, 2048, 0), t), "k rows other than the cache's KV heads");
            assertFalse(g.supportsRopeKv(ga, qkv, gw, new RopeKv.Rows(4096, 1024, 0), t), "rows that don't cover W");
            assertFalse(g.supportsRopeKv(ga, qkv, gw, new RopeKv.Rows(4000, 1072, 1072), t), "q rows off whole heads");
            assertFalse(g.supportsRopeKv(ga, qkv, gw, rows, new RopeKv.Target(gp, t.table(), gt, Rope.Layout.INTERLEAVED, null, kv.cache(), LAYER, kv.seq(), 3)),
                    "q rows without a queries buffer");
            refused += 6;
            // n % 16 (heads of 8: 24 rows) against heads of 16 (48 rows), k % 1024 against k = 4096, the formats
            try (var small = kv(1, 8); var smallOk = kv(1, 16)) {
                var t8 = new RopeKv.Target(gp, table(TABLE, 8), gt, Rope.Layout.INTERLEAVED, qr, small.cache(), LAYER, small.seq(), 3);
                var t16 = new RopeKv.Target(gp, table(TABLE, 16), gt, Rope.Layout.INTERLEAVED, qr, smallOk.cache(), LAYER, smallOk.seq(), 3);
                assertFalse(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q4K, 256, 24, 4096), gw, new RopeKv.Rows(8, 8, 8), t8), "n % 16 = 8");
                assertTrue(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q4K, 256, 48, 4096), gw, new RopeKv.Rows(16, 16, 16), t16), "the control: n = 48");
            }
            assertFalse(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q4K, 256, 6144, 4352), gw, rows, t), "k % 1024 = 256");
            assertFalse(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q5K, 256, 6144, 4096), gw, rows, t), "Q5_K");
            assertFalse(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q4, 32, 6144, 4096), gw, rows, t), "Q4");
            assertTrue(g.supportsRopeKv(ga, new QuantizedMatrix(Format.Q6K, 256, 6144, 4096), gw, rows, t), "the control: Q6_K");
            refused += 4;
            // A, W or the queries off 16 bytes (the path only: the device may not bind such a region)
            try (var a4 = ga.slice(4, 2L * 4096); var w4 = gw.slice(4, qkv.bytes()); var q4 = qr.slice(4, 8192);
                 var a16 = ga.slice(16, 2L * 4096); var w16 = gw.slice(16, qkv.bytes()); var q16 = qr.slice(16, 8192)) {
                assertFalse(g.supportsRopeKv(a4, qkv, gw, rows, t), "A on 4 bytes");
                assertFalse(g.supportsRopeKv(ga, qkv, w4, rows, t), "W on 4 bytes");
                assertFalse(g.supportsRopeKv(ga, qkv, gw, rows, new RopeKv.Target(gp, t.table(), gt, Rope.Layout.INTERLEAVED, q4, kv.cache(), LAYER, kv.seq(), 3)),
                        "the queries on 4 bytes");
                assertTrue(g.supportsRopeKv(a16, qkv, w16, rows, new RopeKv.Target(gp, t.table(), gt, Rope.Layout.INTERLEAVED, q16, kv.cache(), LAYER, kv.seq(), 3)),
                        "the control: A, W and the queries on 16 bytes");
                if (fixed.supportsPackedQkv()) {
                    assertFalse(fixed.supportsRopeKv(a4, k1, gw, new RopeKv.Rows(0, 1024, 0), t), "A on 4 bytes, packed");
                    assertTrue(fixed.supportsRopeKv(a16, k1, w16, new RopeKv.Rows(0, 1024, 0), t), "the control: packed on 16 bytes");
                }
            }
            refused += 3;
            System.out.printf("ROPEKV-ROUTING %s (%s): the fold's device preconditions hold; %d single-precondition failures refused, their controls fold%n",
                    device.adapter().name(), device.adapter().backend(), refused);
        } finally {
            QuantizedGemm.foldEnabled = savedFold;
            QuantizedGemm.threadsOverride = savedThreads;
        }
    }

    /**
     * The fallback ({@link RopeKv#encode}, one dispatch after the projections) equals RoPE of q, RoPE of k and the KV write,
     * byte for byte: 1, 3 and 5 tokens (crossing a page), both layouts, the engine's heads and small ones, the sources apart
     * or as views of one stacked row, RoPE positions at and apart from the KV positions. The Phase 3 shape cases
     * (2026-12-14) add the 1B (32 / 8 heads of 64), 3B (24 / 8 of 128) and 70B (64 / 8 of 128) geometries: where the fold
     * is refused at those models (any device outside its preconditions), this is the kernel that runs.
     */
    @Test void fallbackEqualsTheSeparateDispatches() {
        int compared = 0;
        try (var ropeKv = RopeKv.create(device); var rope = Rope.create(device, Precision.FP16, Precision.FP16)) {
            record Geometry(int heads, int kvHeads, int headDim) {}
            for (var geo : List.of(new Geometry(32, 8, 128), new Geometry(4, 2, 64),
                    new Geometry(32, 8, 64), new Geometry(24, 8, 128), new Geometry(64, 8, 128))) {
                int q = geo.heads() * geo.headDim(), kvw = geo.kvHeads() * geo.headDim();
                var tab = table(TABLE, geo.headDim());
                try (var kv = kv(geo.kvHeads(), geo.headDim()); var gt = buffer(4L * TABLE * geo.headDim()); var gp = buffer(4L * 8);
                     var gq = buffer(2L * 5 * q); var gk = buffer(2L * 5 * kvw); var gv = buffer(2L * 5 * kvw); var stacked = buffer(2L * (q + 2 * kvw));
                     var kr = buffer(2L * 5 * kvw); var qr1 = buffer(2L * 5 * q); var qr2 = buffer(2L * 5 * q)) {
                    try (var e = device.encoder()) { put(e, gt, tab.bytes()); submit(e); }
                    var r = new SplittableRandom(geo.headDim());
                    for (var layout : Rope.Layout.values()) {
                        for (int tokens : new int[] {1, 3, 5}) {
                            for (int[] base : new int[][] {{0, 0}, {62, 62}, {195, 195}, {100, 7}}) {
                                if (base[0] + tokens > 200) continue;
                                for (boolean fromStacked : tokens == 1 ? new boolean[] {false, true} : new boolean[] {false}) {
                                    short[] hq = QuantizedConformance.skinny1Activations(tokens * q, 1, r);
                                    short[] hk = QuantizedConformance.skinny1Activations(tokens * kvw, 0, r);
                                    short[] hv = QuantizedConformance.skinny1Activations(tokens * kvw, 2, r);
                                    var pos = ByteBuffer.allocate(32).order(ByteOrder.LITTLE_ENDIAN);
                                    for (int t = 0; t < tokens; t++) pos.putInt(base[1] + t);
                                    String what = geo + " " + layout + " tokens " + tokens + " at " + base[0] + " RoPE " + base[1] + (fromStacked ? " (stacked)" : "");
                                    try (var e = device.encoder()) {
                                        put(e, gq, QuantizedConformance.halfBytes(hq));
                                        put(e, gk, QuantizedConformance.halfBytes(hk));
                                        put(e, gv, QuantizedConformance.halfBytes(hv));
                                        put(e, gp, pos.array());
                                        if (fromStacked) {
                                            short[] all = new short[q + 2 * kvw];
                                            System.arraycopy(hq, 0, all, 0, q);
                                            System.arraycopy(hk, 0, all, q, kvw);
                                            System.arraycopy(hv, 0, all, q + kvw, kvw);
                                            put(e, stacked, QuantizedConformance.halfBytes(all));
                                        }
                                        submit(e);
                                    }
                                    var t1 = new RopeKv.Target(gp, tab, gt, layout, qr1, kv.cache(), LAYER, kv.seq(), base[0]);
                                    var t2 = new RopeKv.Target(gp, tab, gt, layout, qr2, kv.cache(), LAYER, kv.seq(), base[0]);
                                    List<GpuReadback> expect, got;
                                    try (var e = device.encoder(); var xq = gq.slice(0, 2L * tokens * q); var xk = gk.slice(0, 2L * tokens * kvw);
                                         var xv = gv.slice(0, 2L * tokens * kvw); var yk = kr.slice(0, 2L * tokens * kvw)) {
                                        fill(e, kv.cache(), qr1);
                                        rope.encode(e, xq, gp, tab, gt, qr1, Rope.Shape.of(tokens, geo.heads(), geo.headDim(), layout));
                                        rope.encode(e, xk, gp, tab, gt, yk, Rope.Shape.of(tokens, geo.kvHeads(), geo.headDim(), layout));
                                        kv.cache().write(e, LAYER, kv.seq(), base[0], yk, xv, tokens, geo.headDim(), kvw);
                                        expect = read(e, kv.cache(), qr1, 2L * tokens * q);
                                        submit(e);
                                    }
                                    try (var e = device.encoder();
                                         var xq = fromStacked ? stacked.slice(0, 2L * q) : gq.slice(0, 2L * tokens * q);
                                         var xk = fromStacked ? stacked.slice(2L * q, 2L * kvw) : gk.slice(0, 2L * tokens * kvw);
                                         var xv = fromStacked ? stacked.slice(2L * (q + kvw), 2L * kvw) : gv.slice(0, 2L * tokens * kvw)) {
                                        fill(e, kv.cache(), qr2);
                                        ropeKv.encode(e, xq, xk, xv, tokens, geo.heads(), t2, compared % 2 == 0 ? e.batchErrors(1) : null);
                                        got = read(e, kv.cache(), qr2, 2L * tokens * q);
                                        submit(e);
                                    }
                                    assertSameBytes(expect, got, what);
                                    compared++;
                                }
                            }
                        }
                    }
                }
            }
        }
        System.out.printf("ROPEKV-FALLBACK %s (%s): %d byte-for-byte comparisons of the queries and both layers' K and V pools with rope, rope"
                + " and kv_write, all equal%n", device.adapter().name(), device.adapter().backend(), compared);
        assertTrue(compared > 0);
    }

    /** The fallback's reports: a non-finite value, and a RoPE position past the table. */
    @Test void fallbackReportsAsTheSeparateKernelsDo() {
        try (var ropeKv = RopeKv.create(device); var kv = kv(2, 64); var gt = buffer(4L * TABLE * 64); var gp = buffer(16);
             var gq = buffer(2L * 256); var gk = buffer(2L * 128); var gv = buffer(2L * 128); var qr = buffer(2L * 256)) {
            var tab = table(TABLE, 64);
            var r = new SplittableRandom(3);
            short[] v = QuantizedConformance.skinny1Activations(128, 0, r);
            v[70] = (short) 0xFC00;
            try (var e = device.encoder()) {
                put(e, gt, tab.bytes());
                put(e, gq, QuantizedConformance.halfBytes(QuantizedConformance.skinny1Activations(256, 0, r)));
                put(e, gk, QuantizedConformance.halfBytes(QuantizedConformance.skinny1Activations(128, 0, r)));
                put(e, gv, QuantizedConformance.halfBytes(v));
                submit(e);
            }
            for (int rope : new int[] {9, TABLE}) {
                var t = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr, kv.cache(), LAYER, kv.seq(), 9);
                try (var e = device.encoder()) {
                    put(e, gp, ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).putInt(rope).array());
                    ropeKv.encode(e, gq, gk, gv, 1, 4, t, null);
                    var failure = assertThrows(ComputeException.class, () -> submit(e));
                    assertEquals(ComputeException.Code.KERNEL_ERROR, failure.code());
                    // past the table: the RoPE index error (token 0) and, from v, the value's (position 9)
                    String want = rope == TABLE ? String.format("codes 0x%08x, first index 0,", 1 | PagedKvCache.NONFINITE_VALUE)
                            : String.format("codes 0x%08x, first index 9,", PagedKvCache.NONFINITE_VALUE);
                    assertTrue(failure.getMessage().contains(want), failure.getMessage());
                }
            }
        }
    }
}
