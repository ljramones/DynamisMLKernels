package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 cache-boundary sweep (the maintainer, 2026-12-12; design note section 9a), opt-in: each single-row decode GEMV
 * the engine runs, timed while its working set grows across the cache capacity. The calls cycle through N distinct copies
 * of the weights, N chosen so the working set is 1 copy, then 4, 8, 16, 32, 64, 128 and 256 MiB.
 * <ul>
 *   <li>GB/s about the same at 1 copy and at 256 MiB: the kernel is limited by parallelism or latency (too little work in
 *       flight), not by bandwidth; the fix is more work in flight.
 *   <li>GB/s much higher while the working set fits: it is limited by its memory access; the fix is the access pattern.
 * </ul>
 * Subjects, through the engine's own constructor ({@link QuantizedGemm#createForFixedDispatches}), so the routes are the
 * engine's: q/o 4096 x 4096 Q4_K (SKINNY), k/v 1024 x 4096 Q4_K and Q6_K (the packed {@code gemm_q#k_kv} kernels), and
 * the single-row q|k|v kernel (Q4_K and Q6_K v) for comparison. FP16 in and out, m = 1, no epilogue.
 * Timing as {@link SkinnyRowsProbe}: encoders back to back, at least 0.3 s and whole cycles of the copies, mean per call,
 * median of 3, repeated until two measurements agree within 1% (at most 8); the first timed cell is measured twice and its
 * first result discarded. Unprofiled. Run in a gap between timing windows:
 * {@code -Dcompute.metal.required=true -Dphase3.cacheSweep=true -Dtest=CacheBoundaryProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.cacheSweep", matches = "true")
class CacheBoundaryProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final long[] WORKING_SET_MIB = {0, 4, 8, 16, 32, 64, 128, 256};   // 0: one copy
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    static byte[] weights(QuantizedMatrix w, long seed) {
        var r = new SplittableRandom(seed);
        float[] values = new float[w.rows() * w.cols()];
        for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
        byte[] packed = w.quantize(values);
        return packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
    }

    /** One subject: its matrices (one weight buffer each per copy), and the call over copy i. */
    record Subject(String name, List<QuantizedMatrix> matrices) {
        long bytes() { return matrices.stream().mapToLong(QuantizedMatrix::bytes).sum(); }
    }

    @Test void sweep() {
        var q = new QuantizedMatrix(Format.Q4K, 256, 4096, 4096);
        var k = new QuantizedMatrix(Format.Q4K, 256, 1024, 4096);
        var v6 = new QuantizedMatrix(Format.Q6K, 256, 1024, 4096);
        var subjects = List.of(new Subject("q/o SKINNY", List.of(q)), new Subject("k/v q4k_kv", List.of(k)),
                new Subject("v q6k_kv", List.of(v6)), new Subject("qkv 1-row q4v", List.of(q, k, k)),
                new Subject("qkv 1-row q6v", List.of(q, k, v6)));
        var report = new StringBuilder("CACHE-BOUNDARY subject | working set MiB | copies | us per call | GB/s | repeats\n");
        var summary = new StringBuilder("CACHE-BOUNDARY summary: subject | GB/s at 1 copy | GB/s at 256 MiB | ratio\n");
        boolean first = true;
        try (var g = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16)) {
            assertTrue(g.supportsPackedQkv(), "the packed single-row route (native M4 Max Metal)");
            var r = new SplittableRandom(99);
            short[] a = new short[4096];
            for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) r.nextGaussian());
            byte[] ab = QuantizedConformance.halfBytes(a);
            for (var subject : subjects) {
                var packed = new ArrayList<byte[]>();
                for (int m = 0; m < subject.matrices().size(); m++) packed.add(weights(subject.matrices().get(m), 7 + m));
                int maxCopies = (int) Math.max(1, Math.ceilDiv(WORKING_SET_MIB[WORKING_SET_MIB.length - 1] << 20, subject.bytes()));
                var copies = new ArrayList<List<GpuBuffer>>();
                try (var ga = buffer(ab.length); var gc = buffer(2L * 6144)) {
                    for (int c = 0; c < maxCopies; c++) {
                        var set = new ArrayList<GpuBuffer>();
                        for (byte[] p : packed) set.add(buffer(p.length));
                        copies.add(set);
                    }
                    try (var e = device.encoder()) {
                        e.upload(ga, ab);
                        for (var set : copies) for (int m = 0; m < set.size(); m++) e.upload(set.get(m), packed.get(m));
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    double hot = 0, cold = 0;
                    for (int wi = 0; wi < WORKING_SET_MIB.length; wi++) {
                        int n = WORKING_SET_MIB[wi] == 0 ? 1 : (int) Math.max(1, Math.ceilDiv(WORKING_SET_MIB[wi] << 20, subject.bytes()));
                        int passes = first ? 2 : 1;   // the first timed cell of the process is measured twice, the first discarded
                        for (int pass = 0; pass < passes; pass++) {
                            int[] next = {0};
                            int used = n;
                            Consumer<GpuCommandEncoder> call = e -> {
                                var set = copies.get(next[0]);
                                encode(g, e, subject, set, ga, gc);
                                next[0] = (next[0] + 1) % used;
                            };
                            double est = probe(call);
                            List<Double> runs = new ArrayList<>();
                            do { runs.add(steady(call, est, used)); }
                            while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                            double us = runs.get(runs.size() - 1), gbs = subject.bytes() / us / 1e3;
                            boolean discarded = passes == 2 && pass == 0;
                            if (!discarded && wi == 0) hot = gbs;
                            if (!discarded && wi == WORKING_SET_MIB.length - 1) cold = gbs;
                            report.append(String.format(Locale.ROOT, "%s%-14s | %6.1f | %4d | %8.2f | %6.1f | %d%s%n", discarded ? "(discarded) " : "",
                                    subject.name(), (double) n * subject.bytes() / (1 << 20), n, us, gbs, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                        }
                        first = false;
                    }
                    summary.append(String.format(Locale.ROOT, "%-14s | %6.1f | %6.1f | %5.2f%n", subject.name(), hot, cold, hot / cold));
                } finally {
                    for (var set : copies) set.forEach(GpuBuffer::close);
                }
            }
        }
        System.out.println(report);
        System.out.println(summary);
    }

    /**
     * Phase 3 per-shape comparison (the maintainer, 2026-12-13 19:50), opt-in with {@code -Dphase3.gemvShapes=true} as well:
     * every single-row decode GEMV shape through the engine's own routes, cold (at least 256 MiB of distinct copies cycled;
     * the head, 431 MB, is one copy), unprofiled, timed as {@link #sweep}. Weights are random values quantized once per
     * 1,024 rows and tiled (timing doesn't depend on the values). Run with {@code -Dtest=CacheBoundaryProbe#shapes}.
     * Each cell times the route the engine's call resolves to and names its kernel in the last column: since Phase 3
     * step 3 the one-row SKINNY entry for q/o, o with the residual, the stacked q|k|v, up and the head: in llama.cpp's
     * launch geometry ({@code qgemm.skinny1g.*}, the default), or with {@code -Ddynamismlkernels.skinny1.geometry=false}
     * the 256-thread entry ({@code qgemm.skinny1.*}); {@code -Ddynamismlkernels.skinny1=false} times the generic SKINNY
     * ({@code qgemm.skinny}) there instead.
     */
    @Test @EnabledIfSystemProperty(named = "phase3.gemvShapes", matches = "true") void shapes() {
        var q = new QuantizedMatrix(Format.Q4K, 256, 4096, 4096);
        var k = new QuantizedMatrix(Format.Q4K, 256, 1024, 4096);
        var v6 = new QuantizedMatrix(Format.Q6K, 256, 1024, 4096);
        var qkv = new QuantizedMatrix(Format.Q4K, 256, 6144, 4096);
        var up = new QuantizedMatrix(Format.Q4K, 256, 14336, 4096);
        var down4 = new QuantizedMatrix(Format.Q4K, 256, 4096, 14336);
        var down6 = new QuantizedMatrix(Format.Q6K, 256, 4096, 14336);
        var head = new QuantizedMatrix(Format.Q6K, 256, 128256, 4096);
        record Cell(String name, String route, List<QuantizedMatrix> m) {
            long bytes() { return m.stream().mapToLong(QuantizedMatrix::bytes).sum(); }
        }
        var cells = List.of(
                new Cell("q / o 4096x4096 Q4_K", "skinny", List.of(q)),
                new Cell("k 1024x4096 Q4_K", "skinny", List.of(k)),
                new Cell("v 1024x4096 Q6_K", "skinny", List.of(v6)),
                new Cell("q|k|v fused 6144x4096 Q4_K", "skinny", List.of(qkv)),
                new Cell("q|k|v 1-row, Q4_K v", "qkv", List.of(q, k, k)),
                new Cell("q|k|v 1-row, Q6_K v", "qkv", List.of(q, k, v6)),
                new Cell("up 14336x4096 Q4_K", "skinny", List.of(up)),
                new Cell("up+gate fused 2x14336x4096 Q4_K", "upgate", List.of(up, up)),
                new Cell("o 4096x4096 Q4_K (residual)", "residual", List.of(q)),
                new Cell("down 4096x14336 Q4_K", "residual", List.of(down4)),
                new Cell("down 4096x14336 Q6_K", "residual", List.of(down6)),
                new Cell("head 128256x4096 Q6_K", "head", List.of(head)));
        var report = new StringBuilder("GEMV-SHAPES subject | bytes per call MB | copies | us per call | GB/s | repeats | kernel\n");
        report.append("GEMV-SHAPES dynamismlkernels.skinny1=").append(QuantizedGemm.skinny1Mode).append('\n');
        boolean first = true;
        try (var g = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
             var hg = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP32)) {
            assertTrue(g.supportsPackedQkv() && g.supportsFusedQ4kUpGate(), "the engine's single-row routes (native M4 Max Metal)");
            var r = new SplittableRandom(99);
            short[] a = new short[14336];
            for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) r.nextGaussian());
            byte[] ab = QuantizedConformance.halfBytes(a);
            for (var cell : cells) {
                var packed = new ArrayList<byte[]>();
                for (int m = 0; m < cell.m().size(); m++) packed.add(tiled(cell.m().get(m), 7 + m));
                int n = (int) Math.max(1, Math.ceilDiv(256L << 20, cell.bytes()));
                var copies = new ArrayList<List<GpuBuffer>>();
                try (var ga = buffer(ab.length); var gc = buffer(4L * 128256); var gr = buffer(2L * 4096)) {
                    for (int c = 0; c < n; c++) {
                        var set = new ArrayList<GpuBuffer>();
                        for (byte[] b : packed) set.add(buffer(b.length));
                        copies.add(set);
                    }
                    for (var set : copies) {
                        try (var e = device.encoder()) {
                            e.upload(ga, ab);
                            for (int m = 0; m < set.size(); m++) e.upload(set.get(m), packed.get(m));
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        }
                    }
                    // the kernel the engine's call resolves to (the dispatch label)
                    var m0 = cell.m().get(0);
                    var shape0 = GemmF16.Shape.ofTransposedB(1, m0.rows(), m0.cols(), 1, 0);
                    String kernel = switch (cell.route()) {
                        case "qkv" -> cell.m().get(2).format() == Format.Q6K ? "qgemm.qkv.q6v" : "qgemm.qkv.q4v";
                        case "upgate" -> "qgemm.skinny.q4k.fused-up-gate";
                        case "residual" -> g.path(ga, m0, copies.get(0).get(0), gc, shape0, GemmF16.Epilogue.NONE.withResidual(), gr).label(m0.format());
                        case "head" -> hg.path(ga, m0, copies.get(0).get(0), gc, shape0, GemmF16.Epilogue.NONE, null).label(m0.format());
                        default -> g.path(ga, m0, copies.get(0).get(0), gc, shape0, GemmF16.Epilogue.NONE, null).label(m0.format());
                    };
                    int passes = first ? 2 : 1;
                    for (int pass = 0; pass < passes; pass++) {
                        int[] next = {0};
                        Consumer<GpuCommandEncoder> call = e -> {
                            var set = copies.get(next[0]);
                            var m = cell.m();
                            switch (cell.route()) {
                                case "qkv" -> g.encodePackedQkv(e, ga, m.get(0), set.get(0), m.get(1), set.get(1), m.get(2), set.get(2), gc);
                                case "upgate" -> g.encodeFusedQ4kUpGate(e, ga, m.get(0), set.get(0), m.get(1), set.get(1), gc);
                                // the engine's o and down carry the residual add; with it, down takes the packed down kernel
                                case "residual" -> g.encode(e, ga, m.get(0), set.get(0), gc, GemmF16.Shape.ofTransposedB(1, m.get(0).rows(), m.get(0).cols(), 1, 0),
                                        GemmF16.Epilogue.NONE.withResidual(), null, null, gr);
                                case "head" -> hg.encode(e, ga, m.get(0), set.get(0), gc, GemmF16.Shape.ofTransposedB(1, m.get(0).rows(), m.get(0).cols(), 1, 0));
                                default -> g.encode(e, ga, m.get(0), set.get(0), gc, GemmF16.Shape.ofTransposedB(1, m.get(0).rows(), m.get(0).cols(), 1, 0));
                            }
                            next[0] = (next[0] + 1) % n;
                        };
                        double est = probe(call);
                        List<Double> runs = new ArrayList<>();
                        do { runs.add(steady(call, est, n)); }
                        while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                        double us = runs.get(runs.size() - 1), gbs = cell.bytes() / us / 1e3;
                        report.append(String.format(Locale.ROOT, "%s%-32s | %8.2f | %3d | %9.2f | %6.1f | %d%s | %s%n", passes == 2 && pass == 0 ? "(discarded) " : "",
                                cell.name(), cell.bytes() / 1e6, n, us, gbs, runs.size(), runs.size() == 8 ? " (unstable)" : "", kernel));
                    }
                    first = false;
                } finally {
                    for (var set : copies) set.forEach(GpuBuffer::close);
                }
            }
        }
        System.out.println(report);
    }

    /** Random weights quantized for at most 1,024 rows, tiled to the full matrix (rows are independent in Q4_K and Q6_K). */
    static byte[] tiled(QuantizedMatrix w, long seed) {
        if (w.rows() <= 1024) return weights(w, seed);
        var part = new QuantizedMatrix(w.format(), 256, 1024, w.cols());
        byte[] one = weights(part, seed);
        long perRow = part.bytes() / 1024;
        if (perRow * w.rows() != w.bytes()) throw new IllegalStateException("row bytes");
        byte[] all = new byte[(int) ((w.bytes() + 3) & ~3L)];
        for (long row = 0; row < w.rows(); row += 1024) {
            int rows = (int) Math.min(1024, w.rows() - row);
            System.arraycopy(one, 0, all, (int) (row * perRow), (int) (rows * perRow));
        }
        return all;
    }

    private static void encode(QuantizedGemm g, GpuCommandEncoder e, Subject subject, List<GpuBuffer> set, GpuBuffer a, GpuBuffer c) {
        var m = subject.matrices();
        if (m.size() == 3) {
            g.encodePackedQkv(e, a, m.get(0), set.get(0), m.get(1), set.get(1), m.get(2), set.get(2), c);
        } else {
            var w = m.get(0);
            g.encode(e, a, w, set.get(0), c, GemmF16.Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0));
        }
    }

    /** One submission of 4 calls: microseconds per call, to size a measurement. */
    double probe(Consumer<GpuCommandEncoder> call) {
        try (var e = device.encoder()) {
            for (int c = 0; c < 4; c++) call.accept(e);
            long t = System.nanoTime();
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return (System.nanoTime() - t) / 1e3 / 4;
        }
    }

    /** Encoders of calls back to back (at least 0.3 s of GPU work, whole cycles of the copies), mean per call; median of 3. */
    double steady(Consumer<GpuCommandEncoder> call, double estimateUs, int copies) {
        int perEncoder = (int) Math.max(1, Math.min(64, 25_000 / Math.max(1, estimateUs)));
        int encoders = (int) Math.max(4, Math.ceil(Math.max(0.3e6 / (estimateUs * perEncoder), (double) copies / perEncoder)));
        List<Double> runs = new ArrayList<>();
        for (int rep = 0; rep < 3; rep++) {
            List<GpuCommandEncoder> recorded = new ArrayList<>();
            for (int i = 0; i < encoders; i++) {
                var e = device.encoder();
                for (int c = 0; c < perEncoder; c++) call.accept(e);
                recorded.add(e);
            }
            var submissions = new ArrayList<org.dynamisengine.gpu.api.compute.GpuSubmission>();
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
