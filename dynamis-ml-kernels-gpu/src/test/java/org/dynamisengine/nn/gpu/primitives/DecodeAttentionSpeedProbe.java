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
 * Phase 2a W2 speed probe (opt-in): GPU time per call of C2.4 decode attention against today's paths, Llama 3.1 8B's
 * shape (32 query heads, 8 KV heads, D = 128, 64-token pages), at 4K and 32K keys and 1, 4 and 16 rows. Each sample
 * records 32 calls (a decode step's layers) in one profiled encoder, so the GPU stays busy; the probe reports the
 * median over samples of the summed attention dispatch times per call.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.attentionSpeed=true -Dtest=DecodeAttentionSpeedProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.attentionSpeed", matches = "true")
class DecodeAttentionSpeedProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    static final int REPEATS = 9, CALLS = 32;

    @Test void speed() {
        var r = new SplittableRandom(2410);
        var report = new StringBuilder("keys rows | today us (path) | v2 us | v2/today\n");
        for (int keys : new int[] {4096, 32768}) {
            try (var f = fill(8, 128, keys, r.split()); var today = AttentionF16.create(device, Precision.FP16);
                 var v2 = DecodeAttention.create(device, false)) {
                for (int rows : new int[] {1, 4, 8, 16}) {
                    var q = queries(32, rows, 128, r.split());
                    var qb = java.nio.ByteBuffer.allocate(2 * 32 * rows * 128).order(java.nio.ByteOrder.LITTLE_ENDIAN);
                    for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
                    try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity())) {
                        try (var e = device.encoder()) { e.upload(gq, qb.array()); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                        var shape = new AttentionF16.Shape(32, rows, keys, 128, (float) (1 / Math.sqrt(128)), true, 8, keys);
                        String[] todayPath = new String[1];
                        double t0 = median(e -> today.encode(e, gq, f.cache(), 0, f.sequence(), go, shape), todayPath);
                        String[] v2Path = new String[1];
                        double t2 = median(e -> v2.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, (float) (1 / Math.sqrt(128))), v2Path);
                        report.append(String.format(Locale.ROOT, "%5d %4d | %8.1f (%s) | %8.1f (%s) | %.2f%n", keys, rows, t0, todayPath[0], t2, v2Path[0], t2 / t0));
                        double w0 = wall(e -> today.encode(e, gq, f.cache(), 0, f.sequence(), go, shape));
                        double w2 = wall(e -> v2.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, (float) (1 / Math.sqrt(128))));
                        double ws;
                        try (var exact = DecodeAttention.create(device, true)) {
                            ws = wall(e -> exact.encode(e, gq, f.cache(), 0, f.sequence(), go, 32, rows, 0, (float) (1 / Math.sqrt(128))));
                        }
                        report.append(String.format(Locale.ROOT, "      wall clock: today %8.1f | v2 device exp %8.1f | v2 software exp %8.1f (software/device %.3f)%n",
                                w0, w2, ws, ws / w2));
                    }
                }
            }
        }
        System.out.println(report);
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
