package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a W2 speed probe (opt-in): C2.4 decode attention against today's paths and the spec fork's timings, Llama 3.1
 * 8B's shape (32 query heads, 8 KV heads, D = 128, 64-token pages), at 4K and 32K keys and 1, 4, 8 and 16 rows. The
 * figures are wall clock per call (llama.cpp's method: 64 calls in one unprofiled submission, median), with the Metal
 * implementation's profiled per-kernel split.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.attentionSpeed=true -Dtest=DecodeAttentionSpeedProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.attentionSpeed", matches = "true")
class DecodeAttentionSpeedProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    static final int REPEATS = 9, CALLS = 32;

    /** {@code -Dphase2a.attentionPage}: keys per cache page (default the engine's 64). */
    @Override int page() { return Integer.getInteger("phase2a.attentionPage", PAGE); }

    /** The spec fork's safe-math timings (us per layer, test-backend-ops), the Metal implementation's targets. */
    static final java.util.Map<Integer, double[]> FORK = java.util.Map.of(4096, new double[] {36.1, 89.0, 205.0, 392.6},
            32768, new double[] {285.6, 533.6, 1050.0, 2064.0});

    @Test void speed() {
        var r = new SplittableRandom(2410);
        var report = new StringBuilder("steady = back to back, >= 0.3 s of GPU work, mean per call (test-backend-ops' method); wall = 64 calls per submission\n"
                + "keys rows | today steady | metal steady | metal wall, new partials / reused (profiled: stream + reduce) | slang steady | spec fork | metal steady/fork\n");
        int[] rowCounts = {1, 4, 8, 16};
        for (int keys : new int[] {4096, 32768}) {
            try (var f = fill(8, 128, keys, r.split()); var today = AttentionF16.create(device, Precision.FP16);
                 var scratch = buffer(4L * 16 * 32 * DecodeAttention.GROUPS * 130)) {
                for (int i = 0; i < rowCounts.length; i++) {
                    int rows = rowCounts[i];
                    var q = queries(32, rows, 128, r.split());
                    var qb = java.nio.ByteBuffer.allocate(2 * 32 * rows * 128).order(java.nio.ByteOrder.LITTLE_ENDIAN);
                    for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
                    try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity())) {
                        try (var e = device.encoder()) { e.upload(gq, qb.array()); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                        var shape = new AttentionF16.Shape(32, rows, keys, 128, (float) (1 / Math.sqrt(128)), true, 8, keys);
                        float scale = (float) (1 / Math.sqrt(128));
                        if (keys == 4096 && rows == 1) {   // the first cell: let the GPU clocks settle first
                            for (int warm = 0; warm < 5; warm++) {
                                wall(e -> today.encode(e, gq, f.cache(), 0, f.sequence(), go, shape));
                                with(DecodeAttention.Kernels.METAL, a -> wall(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch)));
                            }
                        }
                        double w0 = wall(e -> today.encode(e, gq, f.cache(), 0, f.sequence(), go, shape));
                        String[] path = new String[1];
                        double wm = with(DecodeAttention.Kernels.METAL, a -> wall(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale)));
                        double wr = with(DecodeAttention.Kernels.METAL, a -> wall(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch)));
                        with(DecodeAttention.Kernels.METAL, a -> median(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch), path));
                        double ws = with(DecodeAttention.Kernels.SLANG, a -> wall(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale)));
                        double fork = FORK.get(keys)[i];
                        double s0 = steady(e -> today.encode(e, gq, f.cache(), 0, f.sequence(), go, shape), w0);
                        double sm = with(DecodeAttention.Kernels.METAL, a -> steady(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch), wr));
                        double ss = with(DecodeAttention.Kernels.SLANG, a -> steady(e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch), ws));
                        report.append(String.format(Locale.ROOT, "%5d %4d | %7.1f | %7.1f | %7.1f / %7.1f (%s) | %7.1f | %7.1f | %.3f%n",
                                keys, rows, s0, sm, wm, wr, path[0], ss, fork, sm / fork));
                    }
                }
            }
        }
        System.out.println(report);
    }

    /**
     * The Metal implementation alone, steady state (back to back, after a short warm-up; {@link #steady}), for the cells in
     * {@code -Dphase2a.attentionCells=keys:rows,...} (default: 4096:1,4096:4,32768:1,32768:16).
     */
    @Test void metalSteady() {
        var r = new SplittableRandom(2410);
        var report = new StringBuilder("METAL-STEADY");
        String cells = System.getProperty("phase2a.attentionCells", "4096:1,4096:4,32768:1,32768:16");
        float scale = (float) (1 / Math.sqrt(128));
        for (String cell : cells.split(",")) {
            int keys = Integer.parseInt(cell.split(":")[0]), rows = Integer.parseInt(cell.split(":")[1]);
            try (var f = fill(8, 128, keys, r.split()); var scratch = buffer(4L * 16 * 32 * DecodeAttention.GROUPS * 130)) {
                var q = queries(32, rows, 128, r.split());
                var qb = java.nio.ByteBuffer.allocate(2 * 32 * rows * 128).order(java.nio.ByteOrder.LITTLE_ENDIAN);
                for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
                try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity())) {
                    try (var e = device.encoder()) { e.upload(gq, qb.array()); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                    double t = with(DecodeAttention.Kernels.METAL, a -> {
                        Consumer<GpuCommandEncoder> call = e -> a.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, scale, scratch);
                        double estimate = probe(call);
                        try (var e = device.encoder()) {   // warm-up: one submission of 64 calls
                            for (int c = 0; c < 64; c++) call.accept(e);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        }
                        return steady(call, estimate);
                    });
                    report.append(String.format(Locale.ROOT, " %d:%d=%.1f", keys, rows, t));
                }
            }
        }
        System.out.println(report);
    }

    /** body on a DecodeAttention with the given implementation. */
    double with(DecodeAttention.Kernels kernels, java.util.function.ToDoubleFunction<DecodeAttention> body) {
        var k0 = DecodeAttention.kernelsOverride;
        DecodeAttention.kernelsOverride = kernels;
        try (var a = DecodeAttention.create(device)) {
            return body.applyAsDouble(a);
        } finally {
            DecodeAttention.kernelsOverride = k0;
        }
    }

    /**
     * Mean time per call the way test-backend-ops perf times an op: submissions of about 25 ms of calls (its graph of
     * 100 GFLOP's worth), one warm-up submission, then submissions one after another until at least 1 s, the mean.
     */
    double forkLike(Consumer<GpuCommandEncoder> call) {
        long probe = (long) (probe(call) * 1e3);
        int calls = (int) Math.max(4, Math.min(1024, 25_000_000L / Math.max(1, probe)));
        long total = 0, runs = 0;
        for (boolean warm = true; warm || total < 1_000_000_000L; warm = false) {
            try (var e = device.encoder()) {
                for (int c = 0; c < calls; c++) call.accept(e);
                long t = System.nanoTime();
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                if (!warm) { total += System.nanoTime() - t; runs += calls; }
            }
        }
        return total / 1e3 / runs;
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

    /**
     * Throughput per call as test-backend-ops measures it: encoders of 64 calls submitted back to back (no idle gap), at
     * least 0.3 s of GPU work, the mean per call; the median of 3 such runs. {@code estimateUs} sizes the run.
     */
    double steady(Consumer<GpuCommandEncoder> call, double estimateUs) {
        int perEncoder = 64, encoders = (int) Math.max(4, Math.ceil(0.3e6 / (estimateUs * perEncoder)));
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

    /** Wall clock per call: 64 calls back to back in one unprofiled submission, median of 7 (after 2 warm-ups). */
    double wall(Consumer<GpuCommandEncoder> call) {
        List<Double> times = new ArrayList<>();
        for (int i = 0; i < 9; i++) {
            try (var e = device.encoder()) {
                for (int c = 0; c < 64; c++) call.accept(e);
                long t = System.nanoTime();
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                if (i >= 2) times.add((System.nanoTime() - t) / 1e3 / 64);
            }
        }
        times.sort(null);
        return times.get(times.size() / 2);
    }

    /** Median over REPEATS (after 3 warm-ups) of one call's summed GPU dispatch time, in microseconds. */
    double median(Consumer<GpuCommandEncoder> call, String[] labels) {
        List<Double> times = new ArrayList<>();
        for (int i = 0; i < REPEATS + 3; i++) {
            try (var e = device.encoder()) {
                e.profile();
                for (int c = 0; c < CALLS; c++) call.accept(e);
                try (var s = device.queue().submit(e)) {
                    assertTrue(s.await(WAIT));
                    long ns = 0;
                    var names = new java.util.LinkedHashMap<String, Long>();
                    for (var t : s.dispatchTimings()) { ns += t.time().toNanos(); names.merge(t.label(), t.time().toNanos(), Long::sum); }
                    if (labels != null) labels[0] = String.join(" + ", names.entrySet().stream()
                            .map(x -> x.getKey() + " " + String.format(Locale.ROOT, "%.1f", x.getValue() / 1e3 / CALLS)).toList());
                    if (i >= 3) times.add(ns / 1e3 / CALLS);
                }
            }
        }
        times.sort(null);
        return times.get(times.size() / 2);
    }
}
