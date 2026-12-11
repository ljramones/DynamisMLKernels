package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 pre-work (Larry's overnight commission, 2026-12-11, step 6 b and c): C2.4 decode attention standalone, one row,
 * Llama 3.1 8B's shape (32 query heads, 8 KV heads, D = 128, 64-token pages) over a 32-layer cache at 4K and 32K keys,
 * to place the engine's in-step attention time against the standalone kernel:
 * <ul>
 *   <li>same layer, independent calls (today's standalone figure; 32 query/output/partials sets, no dependency);
 *   <li>same layer, a dependent chain (each call's output is the next call's query);
 *   <li>rotating through the 32 layers' KV, independent;
 *   <li>rotating through the 32 layers' KV, a dependent chain (the engine's pattern).
 * </ul>
 * Steady state (encoders of calls back to back, at least 0.3 s, mean per call, median of 3), repeated until two consecutive
 * measurements agree within 1% (at most 8); the first timed cell is measured once more and its first result discarded.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.decodeChain=true -Dtest=DecodeChainProbe#chain}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.decodeChain", matches = "true")
class DecodeChainProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    static final int LAYERS = 32, HEADS = 32, KV = 8, D = 128, SETS = 32;

    @Test void chain() {
        var r = new SplittableRandom(2411);
        float scale = (float) (1 / Math.sqrt(D));
        var report = new StringBuilder("DECODE-CHAIN C2.4 one row, steady us per call | rounds\n");
        boolean first = true;
        try (var a = DecodeAttention.create(device)) {
            for (int keys : new int[] {4096, 32768}) {
                var cache = PagedKvCache.create(device, new PagedKvCache.Config(LAYERS, KV, D, page(), Math.ceilDiv(keys, page()) + 2));
                var seq = cache.newSequence();
                var buffers = new ArrayList<GpuBuffer>();
                try {
                    byte[] kb = randomHalves(KV * keys * D, r.split(), 1f), vb = randomHalves(KV * keys * D, r.split(), 1f);
                    try (var gk = buffer(kb.length); var gv = buffer(vb.length)) {
                        try (var e = device.encoder()) {
                            e.upload(gk, kb).upload(gv, vb);
                            cache.reserve(e, seq, keys);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        }
                        for (int layer = 0; layer < LAYERS; layer++) {
                            try (var e = device.encoder()) {
                                cache.write(e, layer, seq, 0, gk, gv, keys, keys * D, D);
                                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                            }
                        }
                    }
                    byte[] qb = randomHalves(HEADS * D, r.split(), 1f);
                    GpuBuffer[] q = new GpuBuffer[SETS], o = new GpuBuffer[SETS], part = new GpuBuffer[SETS];
                    long partBytes = a.partialsBytes(HEADS, 1, D);
                    try (var e = device.encoder()) {
                        for (int i = 0; i < SETS; i++) {
                            q[i] = buffer(qb.length); o[i] = buffer(qb.length); part[i] = buffer(partBytes);
                            buffers.add(q[i]); buffers.add(o[i]); buffers.add(part[i]);
                            e.upload(q[i], qb).upload(o[i], qb);
                        }
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    var modes = new java.util.LinkedHashMap<String, Consumer<GpuCommandEncoder>>();
                    int[] n = {0, 0, 0, 0};
                    modes.put("same layer, independent", e -> { int i = n[0]++ % SETS; a.encode(e, q[i], cache, 0, seq, o[i], HEADS, 1, 0, scale, part[i]); });
                    modes.put("same layer, chain", e -> { int i = n[1]++; a.encode(e, o[i % 2], cache, 0, seq, o[(i + 1) % 2], HEADS, 1, 0, scale, part[i % 2]); });
                    modes.put("32 layers, independent", e -> { int i = n[2]++; a.encode(e, q[i % SETS], cache, i % LAYERS, seq, o[i % SETS], HEADS, 1, 0, scale, part[i % SETS]); });
                    modes.put("32 layers, chain", e -> { int i = n[3]++; a.encode(e, o[i % 2], cache, i % LAYERS, seq, o[(i + 1) % 2], HEADS, 1, 0, scale, part[i % 2]); });
                    for (var m : modes.entrySet()) {
                        for (int pass = 0; pass < (first ? 2 : 1); pass++) {
                            double est = probe(m.getValue());
                            List<Double> runs = new ArrayList<>();
                            do { runs.add(steady(m.getValue(), est)); }
                            while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                            report.append(String.format(Locale.ROOT, "%s%5d keys | %-24s | %7.2f | %d%s%n", first && pass == 0 ? "(discarded) " : "",
                                    keys, m.getKey(), runs.get(runs.size() - 1), runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                        }
                        first = false;
                    }
                } finally {
                    buffers.forEach(GpuBuffer::close);
                    seq.close();
                    cache.close();
                }
            }
        }
        System.out.println(report);
    }

    static byte[] randomHalves(int count, SplittableRandom r, float scale) {
        var b = java.nio.ByteBuffer.allocate(2 * count).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < count; i++) b.putShort(Float.floatToFloat16((float) (r.nextDouble() * 2 - 1) * scale));
        return b.array();
    }

    /** One submission of 8 calls: microseconds per call, to size a measurement. */
    double probe(Consumer<GpuCommandEncoder> call) {
        try (var e = device.encoder()) {
            for (int c = 0; c < 8; c++) call.accept(e);
            long t = System.nanoTime();
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return (System.nanoTime() - t) / 1e3 / 8;
        }
    }

    /** Encoders of calls back to back (at least 0.3 s of GPU work), mean per call; median of 3. */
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
