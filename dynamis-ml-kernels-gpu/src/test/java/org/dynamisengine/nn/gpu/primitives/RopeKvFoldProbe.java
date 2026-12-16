package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuSubmission;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 (the maintainer, 2026-12-14), opt-in: the RoPE + KV-write fold timed against the separate dispatches it replaces,
 * per layer at the engine's shapes, so the itemized estimate's "added epilogue cost" is measured. Each cell is one layer's
 * single-row q|k|v work through the engine's own instance ({@link QuantizedGemm#createForFixedDispatches}) and calls:
 * <ul>
 *   <li><b>same-format layer</b> (16 per token with fusedQkv): the stacked 6,144-row Q4_K q|k|v, then {@code rope} q,
 *       {@code rope} k and {@code kv.write} (separate); the folded stacked dispatch (fold); the stacked GEMV then
 *       {@code rope_kv_write} (fallback); and the stacked GEMV alone;
 *   <li><b>Q6_K-v layer</b> (16 per token): q (Q4_K, one-row entry), k (Q4_K, packed) and v (Q6_K, packed), then the three
 *       (separate); the three folded (fold); the three then {@code rope_kv_write} (fallback); the three alone;
 *   <li>each folded projection against its plain GEMV.
 * </ul>
 * Weights cold (at least 256 MiB of distinct copies cycled; Gaussian values, so no key or value overflows and fails the
 * step), the activation, table and cache hot; one error batch per encoder as the engine's step has, every cell
 * included (the GEMV-alone cells hold as many unused slots as their folded counterparts use, since the batch's clear
 * and readback are per encoder, and the engine's step has its batch either way), KV position 4,000 of a 4,096-token
 * sequence. Unprofiled; timing as {@link CacheBoundaryProbe}: encoders back to back, at least 0.3 s and whole cycles of the
 * copies, mean per call, median of 3, repeated until two measurements agree within 1% (at most 8); the first cell measured
 * twice, its first result discarded. Run under the benchmark lock, between timing windows:
 * {@code -Dcompute.metal.required=true -Dphase3.foldTiming=true -Dtest=RopeKvFoldProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.foldTiming", matches = "true")
class RopeKvFoldProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int D = 4096, KD = 1024, HD = 128, KV = 8, H = 32, PAGE = 64, TOKENS = 4096, POSITION = 4000;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(16, (bytes + 15) & ~15L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** One call of a cell: its dispatches on {@code e} over copy {@code copy} of the weights, its error slots from {@code batch}. */
    interface Call { void encode(GpuCommandEncoder e, GpuCommandEncoder.ErrorBatch batch, List<GpuBuffer> copy); }

    record Cell(String name, int slots, Call call) {}

    @Test void timings() {
        var qkv = new QuantizedMatrix(Format.Q4K, 256, D + 2 * KD, D);
        var q = new QuantizedMatrix(Format.Q4K, 256, D, D);
        var k = new QuantizedMatrix(Format.Q4K, 256, KD, D);
        var v6 = new QuantizedMatrix(Format.Q6K, 256, KD, D);
        var none = GemmF16.Epilogue.NONE;
        var tab = RopeKvConformance.table(TOKENS, HD);
        var report = new StringBuilder("ROPEKV-TIMING cell | dispatches | us per call | repeats\n");
        try (var g = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
             var rope = Rope.create(device, Precision.FP16, Precision.FP16); var ropeKv = RopeKv.create(device);
             var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, KV, HD, PAGE, TOKENS / PAGE)); var seq = cache.newSequence();
             var a = buffer(2L * D); var c = buffer(2L * (D + 2 * KD)); var qr = buffer(2L * D); var kr = buffer(2L * KD);
             var gt = buffer(4L * TOKENS * HD); var gp = buffer(16)) {
            assertTrue(g.supportsPackedQkv() && g.skinny1Route(), "the engine's single-row routes (native M4 Max Metal)");
            var r = new SplittableRandom(99);
            short[] x = new short[D];
            for (int i = 0; i < D; i++) x[i] = Float.floatToFloat16((float) r.nextGaussian());
            try (var e = device.encoder()) {
                e.upload(a, QuantizedConformance.halfBytes(x)).upload(gt, tab.bytes())
                        .upload(gp, java.nio.ByteBuffer.allocate(16).order(java.nio.ByteOrder.LITTLE_ENDIAN).putInt(POSITION).array());
                cache.reserve(e, seq, TOKENS);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            var target = new RopeKv.Target(gp, tab, gt, Rope.Layout.INTERLEAVED, qr, cache, 0, seq, POSITION);
            var qkvRows = new RopeKv.Rows(D, KD, KD);
            // the weights: per set, the stacked q|k|v, then q, k and v of a Q6_K-v layer; copies to >= 256 MiB
            var mats = List.of(qkv, q, k, v6);
            var packed = new ArrayList<byte[]>();
            for (int m = 0; m < mats.size(); m++) packed.add(RopeKvConformance.gaussianWeights(mats.get(m), new SplittableRandom(7 + m)));
            long setBytes = mats.stream().mapToLong(QuantizedMatrix::bytes).sum();
            int n = (int) Math.max(1, Math.ceilDiv(256L << 20, setBytes));
            var copies = new ArrayList<List<GpuBuffer>>();
            try {
                for (int i = 0; i < n; i++) {
                    var set = new ArrayList<GpuBuffer>();
                    try (var e = device.encoder()) {
                        for (byte[] b : packed) { var buf = buffer(b.length); set.add(buf); RopeKvConformance.put(e, buf, b); }
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    copies.add(set);
                }
                GemmF16.Shape sQkv = GemmF16.Shape.ofTransposedB(1, D + 2 * KD, D, 1, 0), sQ = GemmF16.Shape.ofTransposedB(1, D, D, 1, 0),
                        sKv = GemmF16.Shape.ofTransposedB(1, KD, D, 1, 0);
                // the engine's separate tail: rope q, rope k, kv.write (from the q|k|v rows in c)
                Call tail = (e, b, w) -> {
                    try (var qv = c.slice(0, 2L * D); var kv = c.slice(2L * D, 2L * KD); var vv = c.slice(2L * (D + KD), 2L * KD)) {
                        rope.encode(e, qv, gp, tab, gt, qr, Rope.Shape.of(1, H, HD, Rope.Layout.INTERLEAVED), b);
                        rope.encode(e, kv, gp, tab, gt, kr, Rope.Shape.of(1, KV, HD, Rope.Layout.INTERLEAVED), b);
                        cache.write(e, 0, seq, POSITION, kr, vv, 1, HD, KD, b);
                    }
                };
                Call fallback = (e, b, w) -> {
                    try (var qv = c.slice(0, 2L * D); var kv = c.slice(2L * D, 2L * KD); var vv = c.slice(2L * (D + KD), 2L * KD)) {
                        ropeKv.encode(e, qv, kv, vv, 1, H, target, b);
                    }
                };
                Call stacked = (e, b, w) -> g.encode(e, a, qkv, w.get(0), c, sQkv);
                Call apart = (e, b, w) -> {
                    try (var qv = c.slice(0, 2L * D); var kv = c.slice(2L * D, 2L * KD); var vv = c.slice(2L * (D + KD), 2L * KD)) {
                        g.encode(e, a, q, w.get(1), qv, sQ);
                        g.encode(e, a, k, w.get(2), kv, sKv);
                        g.encode(e, a, v6, w.get(3), vv, sKv);
                    }
                };
                var cells = List.of(
                        new Cell("same-format layer: separate (stacked GEMV, rope, rope, kv.write)", 3, (e, b, w) -> { stacked.encode(e, b, w); tail.encode(e, b, w); }),
                        new Cell("same-format layer: fold (one dispatch)", 1, (e, b, w) -> g.encodeRopeKv(e, a, qkv, w.get(0), qkvRows, target, b)),
                        new Cell("same-format layer: fallback (stacked GEMV, rope_kv_write)", 1, (e, b, w) -> { stacked.encode(e, b, w); fallback.encode(e, b, w); }),
                        new Cell("same-format layer: stacked GEMV alone", 1, stacked),
                        new Cell("Q6_K-v layer: separate (q, k, v, rope, rope, kv.write)", 3, (e, b, w) -> { apart.encode(e, b, w); tail.encode(e, b, w); }),
                        new Cell("Q6_K-v layer: fold (q, k, v folded)", 3, (e, b, w) -> {
                            g.encodeRopeKv(e, a, q, w.get(1), new RopeKv.Rows(D, 0, 0), target, b);
                            g.encodeRopeKv(e, a, k, w.get(2), new RopeKv.Rows(0, KD, 0), target, b);
                            g.encodeRopeKv(e, a, v6, w.get(3), new RopeKv.Rows(0, 0, KD), target, b);
                        }),
                        new Cell("Q6_K-v layer: fallback (q, k, v, rope_kv_write)", 1, (e, b, w) -> { apart.encode(e, b, w); fallback.encode(e, b, w); }),
                        new Cell("Q6_K-v layer: q, k, v GEMVs alone", 3, apart),
                        new Cell("q 4096x4096 Q4_K: GEMV (one-row entry)", 1, (e, b, w) -> g.encode(e, a, q, w.get(1), c, sQ)),
                        new Cell("q 4096x4096 Q4_K: folded", 1, (e, b, w) -> g.encodeRopeKv(e, a, q, w.get(1), new RopeKv.Rows(D, 0, 0), target, b)),
                        new Cell("k 1024x4096 Q4_K: GEMV (packed)", 1, (e, b, w) -> g.encode(e, a, k, w.get(2), c, sKv)),
                        new Cell("k 1024x4096 Q4_K: folded (packed)", 1, (e, b, w) -> g.encodeRopeKv(e, a, k, w.get(2), new RopeKv.Rows(0, KD, 0), target, b)),
                        new Cell("v 1024x4096 Q6_K: GEMV (packed)", 1, (e, b, w) -> g.encode(e, a, v6, w.get(3), c, sKv)),
                        new Cell("v 1024x4096 Q6_K: folded (packed)", 1, (e, b, w) -> g.encodeRopeKv(e, a, v6, w.get(3), new RopeKv.Rows(0, 0, KD), target, b)));
                var us = new java.util.LinkedHashMap<String, Double>();
                boolean first = true;
                for (var cell : cells) {
                    for (int pass = 0; pass < (first ? 2 : 1); pass++) {
                        int[] next = {0};
                        Call cycled = (e, b, w) -> { cell.call().encode(e, b, copies.get(next[0])); next[0] = (next[0] + 1) % n; };
                        double est = probe(cycled, cell.slots());
                        List<Double> runs = new ArrayList<>();
                        do { runs.add(steady(cycled, cell.slots(), est, n)); }
                        while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                        double t = runs.get(runs.size() - 1);
                        report.append(String.format(Locale.ROOT, "ROPEKV-TIMING %s%-66s | %9.2f | %d%s%n", first && pass == 0 ? "(discarded) " : "",
                                cell.name(), t, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                        if (!(first && pass == 0)) us.put(cell.name(), t);
                    }
                    first = false;
                }
                double sepA = us.get(cells.get(0).name()), foldA = us.get(cells.get(1).name()), fbA = us.get(cells.get(2).name()), gemvA = us.get(cells.get(3).name());
                double sepB = us.get(cells.get(4).name()), foldB = us.get(cells.get(5).name()), fbB = us.get(cells.get(6).name()), gemvB = us.get(cells.get(7).name());
                report.append(String.format(Locale.ROOT, "ROPEKV-TIMING per token (16 same-format + 16 Q6_K-v layers): separate %.1f us, fold %.1f us,"
                                + " fallback %.1f us, GEMVs alone %.1f us%n", 16 * (sepA + sepB), 16 * (foldA + foldB), 16 * (fbA + fbB), 16 * (gemvA + gemvB)));
                report.append(String.format(Locale.ROOT, "ROPEKV-TIMING per token: fold saves %.1f us, fallback saves %.1f us; the fold's added epilogue"
                                + " (fold - GEMVs alone) %.1f us; the separate tail (separate - GEMVs alone) %.1f us%n",
                        16 * (sepA + sepB - foldA - foldB), 16 * (sepA + sepB - fbA - fbB), 16 * (foldA + foldB - gemvA - gemvB), 16 * (sepA + sepB - gemvA - gemvB)));
                for (int i = 8; i < cells.size(); i += 2)
                    report.append(String.format(Locale.ROOT, "ROPEKV-TIMING epilogue %s: %+.2f us per call%n", cells.get(i).name().replaceAll(":.*", ""),
                            us.get(cells.get(i + 1).name()) - us.get(cells.get(i).name())));
            } finally {
                for (var set : copies) set.forEach(GpuBuffer::close);
            }
        }
        System.out.println(report);
    }

    /** One submission of 4 calls: microseconds per call, to size a measurement. */
    double probe(Call call, int slots) {
        try (var e = device.encoder()) {
            var batch = slots > 0 ? e.batchErrors(4 * slots) : null;
            for (int i = 0; i < 4; i++) call.encode(e, batch, null);
            long t = System.nanoTime();
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return (System.nanoTime() - t) / 1e3 / 4;
        }
    }

    /** Encoders of calls back to back (at least 0.3 s, whole cycles of the copies), mean per call; median of 3. */
    double steady(Call call, int slots, double estimateUs, int copies) {
        int perEncoder = (int) Math.max(1, Math.min(64, 25_000 / Math.max(1, estimateUs)));
        int encoders = (int) Math.max(4, Math.ceil(Math.max(0.3e6 / (estimateUs * perEncoder), (double) copies / perEncoder)));
        List<Double> runs = new ArrayList<>();
        for (int rep = 0; rep < 3; rep++) {
            List<GpuCommandEncoder> recorded = new ArrayList<>();
            for (int i = 0; i < encoders; i++) {
                var e = device.encoder();
                var batch = slots > 0 ? e.batchErrors(perEncoder * slots) : null;
                for (int c = 0; c < perEncoder; c++) call.encode(e, batch, null);
                recorded.add(e);
            }
            var submissions = new ArrayList<GpuSubmission>();
            long t = System.nanoTime();
            for (var e : recorded) submissions.add(device.queue().submit(e));
            for (var s : submissions) assertTrue(s.await(WAIT));
            runs.add((System.nanoTime() - t) / 1e3 / ((double) encoders * perEncoder));
            for (var s : submissions) s.close();
            for (var e : recorded) e.close();
        }
        runs.sort(null);
        return runs.get(1);
    }
}
