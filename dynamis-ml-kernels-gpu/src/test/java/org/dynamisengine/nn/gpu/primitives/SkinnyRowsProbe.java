package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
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
 * Phase 2a multi-row SKINNY investigation (Larry's cliff-check review, 2026-12-10), opt-in: the quantized SKINNY GEMM at
 * the Llama 3.1 8B decode projections, FP16 activations and output, Epilogue.NONE.
 * <ul>
 *   <li>m = 1, 2, 4, 8 and 16 rows, each one row group (R = m): the call time against one row's;
 *   <li>16 rows as row groups of R = 2, 4 and 8 rows per weight load (QuantizedGemm.rowsPerLoad), against R = 16 (today);
 *   <li>each pipeline's maxThreads (Metal's maxTotalThreadsPerThreadgroup, lowered by register use: the register proxy
 *       the API exposes; exact registers per thread need Xcode's shader statistics).
 * </ul>
 * Timing: cold (calls cycle through copies of the weights totalling at least 256 MiB, so no call finds its weights in
 * the caches, as in decode), steady state (encoders back to back, at least 0.3 s, mean per call, median of 3), repeated
 * until two consecutive measurements agree within 1% (at most 8); the first timed cell is measured once more and its
 * first result discarded. Before timing, 16 rows at every R are checked bit for bit against R = 16.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.skinnyRows=true -Dtest=SkinnyRowsProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.skinnyRows", matches = "true")
class SkinnyRowsProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final long COLD_BYTES = 256L << 20;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    record Case(String name, Format format, int n, int k) {}

    @Test void rows() {
        var cases = List.of(new Case("q/o", Format.Q4K, 4096, 4096), new Case("up/gate", Format.Q4K, 14336, 4096),
                new Case("down", Format.Q4K, 4096, 14336), new Case("down", Format.Q6K, 4096, 14336));
        var report = new StringBuilder("SKINNY-ROWS cold steady us per call | GB/s (weights once) | us per row | x 1 row | maxThreads | repeats\n");
        int saved = QuantizedGemm.rowsPerLoad;
        boolean first = true;
        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
            for (var c : cases) {
                var r = new SplittableRandom(4242 ^ c.n() ^ ((long) c.k() << 20) ^ c.format().ordinal());
                var w = new QuantizedMatrix(c.format(), 256, c.n(), c.k());
                float[] values = new float[c.n() * c.k()];
                for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
                byte[] packed = w.quantize(values);
                byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
                int copies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, (long) w.bytes()));
                short[] a = new short[16 * c.k()];
                for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) (r.nextGaussian()));
                byte[] ab = QuantizedConformance.halfBytes(a);
                var weights = new ArrayList<GpuBuffer>();
                try (var ga = buffer(ab.length); var gc = buffer(2L * 16 * c.n())) {
                    for (int i = 0; i < copies; i++) weights.add(buffer(up.length));
                    try (var e = device.encoder()) {
                        e.upload(ga, ab);
                        for (var wb : weights) e.upload(wb, up);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    // 16 rows at every R equal R = 16 (today's single group) bit for bit
                    QuantizedGemm.rowsPerLoad = 0;
                    byte[] today = once(g, ga, w, weights.get(0), gc, 16);
                    for (int rr : new int[] {2, 4, 8}) {
                        QuantizedGemm.rowsPerLoad = rr;
                        assertArrayEquals(today, once(g, ga, w, weights.get(0), gc, 16), c + ": 16 rows at R = " + rr + " differ from R = 16");
                    }
                    double one = 0;
                    List<int[]> cells = new ArrayList<>();   // {m, R}
                    for (int m : new int[] {1, 2, 4, 8, 16}) cells.add(new int[] {m, m});
                    for (int rr : new int[] {2, 4, 8}) cells.add(new int[] {16, rr});
                    if (first) { cells.add(0, cells.get(0)); }
                    for (int ci = 0; ci < cells.size(); ci++) {
                        int m = cells.get(ci)[0], rr = cells.get(ci)[1];
                        QuantizedGemm.rowsPerLoad = m == 1 ? 0 : rr;
                        int maxThreads = g.skinnyPipeline(w, m).limits().maxThreads();
                        int[] next = {0};
                        Consumer<GpuCommandEncoder> call = e -> {
                            g.encode(e, ga, w, weights.get(next[0]), gc, GemmF16.Shape.ofTransposedB(m, c.n(), c.k(), 1, 0));
                            next[0] = (next[0] + 1) % weights.size();
                        };
                        double est = probe(call);
                        List<Double> runs = new ArrayList<>();
                        do { runs.add(steady(call, est, weights.size())); }
                        while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                        double us = runs.get(runs.size() - 1);
                        boolean discarded = first && ci == 0;
                        if (!discarded && m == 1) one = us;
                        report.append(String.format(Locale.ROOT, "%s%-8s %s %5d x %5d | m %2d R %2d | %8.1f | %6.1f | %7.2f | %5.2f | %4d | %d%s%n",
                                discarded ? "(discarded) " : "", c.name(), c.format(), c.n(), c.k(), m, rr, us, w.bytes() / us / 1e3, us / m,
                                one > 0 ? us / one : 0, maxThreads, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                    }
                    first = false;
                } finally {
                    weights.forEach(GpuBuffer::close);
                }
            }
        } finally {
            QuantizedGemm.rowsPerLoad = saved;
        }
        System.out.println(report);
    }

    /**
     * SKINNY variants (overnight 2026-12-11, Larry's commission step 4), opt-in with {@code -Dphase2a.skinnyVariants=,c4,...}
     * (the empty name is today's kernel; list only variants that passed the W1 order test): R = 4 rows per weight load,
     * m = 1, 2, 4, 8 and 16, the variants interleaved per cell, cold, under the stability rule; before timing, each
     * variant's 16 rows equal today's kernel bit for bit. Reported against the scalar ceiling for SKINNY under C2.1
     * (about 1.5x one row at 4 rows, 2.2x at 8, 3.5x at 16).
     */
    @Test void variants() {
        String list = System.getProperty("phase2a.skinnyVariants");
        org.junit.jupiter.api.Assumptions.assumeTrue(list != null, "set -Dphase2a.skinnyVariants");
        var names = new ArrayList<String>(List.of(""));
        for (String v : list.split(",")) if (!v.isBlank() && !names.contains(v.trim())) names.add(v.trim());
        var cases = List.of(new Case("q/o", Format.Q4K, 4096, 4096), new Case("up/gate", Format.Q4K, 14336, 4096),
                new Case("down", Format.Q4K, 4096, 14336), new Case("down", Format.Q6K, 4096, 14336));
        double[] ceiling = {1, 1, 1.5, 2.2, 3.5};   // m = 1, 2 (not given), 4, 8, 16
        int[] ms = {1, 2, 4, 8, 16};
        var report = new StringBuilder("SKINNY-VARIANTS R=4, cold steady us per call | x today's 1 row | scalar ceiling | GB/s | repeats\n");
        String savedVariant = QuantizedGemm.skinnyVariant;
        int savedRows = QuantizedGemm.rowsPerLoad;
        boolean first = true;
        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
            for (var c : cases) {
                var r = new SplittableRandom(4343 ^ c.n() ^ ((long) c.k() << 20) ^ c.format().ordinal());
                var w = new QuantizedMatrix(c.format(), 256, c.n(), c.k());
                float[] values = new float[c.n() * c.k()];
                for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
                byte[] packed = w.quantize(values);
                byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
                int copies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, (long) w.bytes()));
                short[] a = new short[16 * c.k()];
                for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) (r.nextGaussian()));
                byte[] ab = QuantizedConformance.halfBytes(a);
                var weights = new ArrayList<GpuBuffer>();
                try (var ga = buffer(ab.length); var gc = buffer(2L * 16 * c.n())) {
                    for (int i = 0; i < copies; i++) weights.add(buffer(up.length));
                    try (var e = device.encoder()) {
                        e.upload(ga, ab);
                        for (var wb : weights) e.upload(wb, up);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    QuantizedGemm.rowsPerLoad = 4;
                    QuantizedGemm.skinnyVariant = "";
                    byte[] today = once(g, ga, w, weights.get(0), gc, 16);
                    var usable = new ArrayList<String>();
                    for (String v : names) {
                        QuantizedGemm.skinnyVariant = v;
                        try {
                            byte[] got = once(g, ga, w, weights.get(0), gc, 16);
                            if (java.util.Arrays.equals(today, got)) usable.add(v);
                            else report.append(String.format(Locale.ROOT, "%s %s: variant '%s' DIFFERS from today's kernel at 16 rows: not timed%n", c.name(), c.format(), v));
                        } catch (RuntimeException ex) {
                            report.append(String.format(Locale.ROOT, "%s %s: variant '%s' failed (%s): not timed%n", c.name(), c.format(), v, ex.getMessage()));
                        }
                    }
                    double one = 0;
                    for (int mi = 0; mi < ms.length; mi++) {
                        int m = ms[mi];
                        for (int pass = 0; pass < (first ? 2 : 1); pass++) {   // the first timed cell of the process is discarded
                            for (String v : usable) {
                                QuantizedGemm.skinnyVariant = v;
                                QuantizedGemm.rowsPerLoad = m == 1 ? 0 : 4;
                                int[] next = {0};
                                Consumer<GpuCommandEncoder> call = e -> {
                                    g.encode(e, ga, w, weights.get(next[0]), gc, GemmF16.Shape.ofTransposedB(m, c.n(), c.k(), 1, 0));
                                    next[0] = (next[0] + 1) % weights.size();
                                };
                                double est = probe(call);
                                List<Double> runs = new ArrayList<>();
                                do { runs.add(steady(call, est, weights.size())); }
                                while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                                double us = runs.get(runs.size() - 1);
                                boolean discarded = first && pass == 0;
                                if (!discarded && m == 1 && v.isEmpty()) one = us;
                                report.append(String.format(Locale.ROOT, "%s%-8s %s | m %2d | %-6s | %8.1f | %5.2f | %4.1f | %6.1f | %d%s%n",
                                        discarded ? "(discarded) " : "", c.name(), c.format(), m, v.isEmpty() ? "today" : v, us,
                                        one > 0 ? us / one : 0, ceiling[mi], w.bytes() / us / 1e3, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                            }
                            if (first && pass == 0) continue;
                        }
                        first = false;
                    }
                } finally {
                    weights.forEach(GpuBuffer::close);
                }
            }
        } finally {
            QuantizedGemm.skinnyVariant = savedVariant;
            QuantizedGemm.rowsPerLoad = savedRows;
        }
        System.out.println(report);
    }

    byte[] once(QuantizedGemm g, GpuBuffer a, QuantizedMatrix w, GpuBuffer packed, GpuBuffer c, int m) {
        try (var e = device.encoder()) {
            g.encode(e, a, w, packed, c, GemmF16.Shape.ofTransposedB(m, w.rows(), w.cols(), 1, 0));
            var read = e.download(c);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return java.util.Arrays.copyOf(read.bytes(), 2 * m * w.rows());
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

    /** Encoders of calls back to back (at least 0.3 s of GPU work, whole cycles of the weight copies), mean per call; median of 3. */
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
