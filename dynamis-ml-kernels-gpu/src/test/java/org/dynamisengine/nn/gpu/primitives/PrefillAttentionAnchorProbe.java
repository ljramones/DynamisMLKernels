package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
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
 * Phase 2a W3 anchor probe (opt-in): today's prefill attention ({@link AttentionF16} over the paged cache, the engine's
 * path for passes above 16 rows) at the anchor shapes, to set beside llama.cpp's and MLX's kernels timed at the same
 * shapes. Llama 3.1 8B's attention (32 query heads, 8 KV heads, D = 128, 64-token pages), causal, the rows being the last
 * positions of the keys:
 * <ul>
 *   <li>512-row prompt chunks (the engine's prefill batch) over 512 to 32,768 keys;
 *   <li>64-, 128- and 256-row appends over 8K and 32K prefixes.
 * </ul>
 * Each cell is timed steady state (encoders of calls back to back, at least 0.3 s of GPU work, the mean per call, median of
 * 3: test-backend-ops' method) under the stability rule (Larry, 2026-12-10): repeated until two consecutive measurements
 * agree within 1% (at most 8), reporting the last and the number of repeats.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.prefillAnchor=true -Dtest=PrefillAttentionAnchorProbe#anchor}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.prefillAnchor", matches = "true")
class PrefillAttentionAnchorProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    /** The anchor cells as (rows, keys); {@code -Dphase2a.prefillCells=rows:keys,...} overrides them. */
    static List<int[]> cells() {
        String given = System.getProperty("phase2a.prefillCells");
        List<int[]> cells = new ArrayList<>();
        if (given != null) {
            for (String c : given.split(",")) cells.add(new int[] {Integer.parseInt(c.split(":")[0]), Integer.parseInt(c.split(":")[1])});
            return cells;
        }
        for (int keys : new int[] {512, 1024, 2048, 4096, 8192, 16384, 32768}) cells.add(new int[] {512, keys});
        for (int prefix : new int[] {8192, 32768})
            for (int rows : new int[] {64, 128, 256}) cells.add(new int[] {rows, prefix + rows});
        return cells;
    }

    @Test void anchor() {
        var r = new SplittableRandom(3101);
        float scale = (float) (1 / Math.sqrt(128));
        var report = new StringBuilder("PREFILL-ANCHOR today's AttentionF16 (paged, causal), steady us per call | repeats to 1% | path\n");
        boolean first = true;
        try (var attention = AttentionF16.create(device, Precision.FP16)) {
            for (int[] cell : cells()) {
                int rows = cell[0], keys = cell[1];
                try (var f = fill(8, 128, keys, r.split())) {
                    var q = queries(32, rows, 128, r.split());
                    var qb = ByteBuffer.allocate(2 * 32 * rows * 128).order(ByteOrder.LITTLE_ENDIAN);
                    for (short[][] h : q) for (short[] row : h) for (short x : row) qb.putShort(x);
                    try (var gq = buffer(qb.capacity()); var go = buffer(qb.capacity())) {
                        try (var e = device.encoder()) { e.upload(gq, qb.array()); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                        var shape = new AttentionF16.Shape(32, rows, keys, 128, scale, true, 8, keys);
                        Consumer<GpuCommandEncoder> call = e -> attention.encode(e, gq, f.cache(), 0, f.sequence(), go, shape);
                        if (first) {   // let the GPU clocks settle before the first cell
                            for (int w = 0; w < 3; w++) steady(call, probe(call));
                            first = false;
                        }
                        String path = labels(call);
                        double estimate = probe(call), previous = steady(call, estimate), now = previous;
                        int repeats = 1;
                        while (repeats < 8) {
                            now = steady(call, estimate);
                            repeats++;
                            if (Math.abs(now / previous - 1) <= 0.01) break;
                            previous = now;
                        }
                        report.append(String.format(Locale.ROOT, "%4d rows %6d keys | %10.1f | %d%s | %s%n", rows, keys, now, repeats,
                                Math.abs(now / previous - 1) <= 0.01 ? "" : " (unstable)", path));
                    }
                }
            }
        }
        System.out.println(report);
    }

    /** The dispatch labels of one call (a profiled submission), to record which kernels today's path picked. */
    String labels(Consumer<GpuCommandEncoder> call) {
        try (var e = device.encoder()) {
            e.profile();
            call.accept(e);
            try (var s = device.queue().submit(e)) {
                assertTrue(s.await(WAIT));
                var names = new java.util.LinkedHashSet<String>();
                for (var t : s.dispatchTimings()) names.add(t.label());
                return String.join(" + ", names);
            }
        }
    }

    /** One submission of 2 calls: microseconds per call, to size a measurement. */
    double probe(Consumer<GpuCommandEncoder> call) {
        try (var e = device.encoder()) {
            for (int c = 0; c < 2; c++) call.accept(e);
            long t = System.nanoTime();
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return (System.nanoTime() - t) / 1e3 / 2;
        }
    }

    /**
     * Throughput per call as test-backend-ops measures it: encoders of calls submitted back to back, at least 0.3 s of GPU
     * work, the mean per call; the median of 3 such runs. {@code estimateUs} sizes the run.
     */
    double steady(Consumer<GpuCommandEncoder> call, double estimateUs) {
        int perEncoder = (int) Math.max(1, Math.min(64, 25_000 / Math.max(1, estimateUs)));
        int encoders = (int) Math.max(4, Math.ceil(0.3e6 / (estimateUs * perEncoder)));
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
