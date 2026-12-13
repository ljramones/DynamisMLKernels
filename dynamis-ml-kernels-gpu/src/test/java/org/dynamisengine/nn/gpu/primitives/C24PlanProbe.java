package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3: the case for a C2.4 short-context plan change (the maintainer, 2026-12-13 14:40), opt-in. One query row of the
 * Llama 3.1 8B shape (32 query heads, 8 KV heads, D = 128, 64-token pages) on the Metal kernels, unprofiled, at key counts
 * in the middle of the 1K, 2K, 4K and 8K decode benchmarks' windows:
 * <ul>
 *   <li><b>Is the plan a lever?</b> The stream kernel at NSG 1, 2 and 4 (the built entries; the plan picks NSG by key
 *       count, capped at 4), then the level-2 reduce, with the KV cold: the calls rotate through copies of the KV
 *       totalling at least 160 MiB, as in decode, where each layer's KV is read once per step.
 *   <li><b>Memory or fixed cost?</b> The current plan with the KV hot (one copy reread), against cold.
 *   <li><b>The combine's share:</b> the reduce dispatch alone.
 * </ul>
 * Plans other than the current one give other bits (they change C2.4's combine order); only speed is measured. The
 * harness is checked first: its own encode of the current plan equals {@link DecodeAttention#encode} bit for bit.
 * Timing as {@link CacheBoundaryProbe}. Run in a gap between timing windows:
 * {@code -Dcompute.metal.required=true -Dphase3.c24Plan=true -Dtest=C24PlanProbe#plans}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.c24Plan", matches = "true")
class C24PlanProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    static final int HEADS = 32, KV_HEADS = 8, D = 128;
    static final int[] KEYS = {1280, 2304, 4352, 8448};
    static final long COLD_BYTES = 160L << 20;

    @Test void plans() {
        var r = new SplittableRandom(2412);
        float scale = (float) (1 / Math.sqrt(D));
        var report = new StringBuilder("C24-PLAN keys | plan NSG | case | us per layer | KV GB/s | repeats\n");
        try (var attention = DecodeAttention.create(device)) {
            Assumptions.assumeTrue(attention.kernels() == DecodeAttention.Kernels.METAL, "the Metal kernels");
            boolean first = true;
            for (int keys : KEYS) {
                long kvBytes = 2L * KV_HEADS * keys * D * 2;
                int copies = (int) Math.max(2, Math.ceilDiv(COLD_BYTES, kvBytes));
                int current = DecodeAttention.subStreams(keys);
                var caches = new ArrayList<Filled>();
                try (var gq = buffer(2L * HEADS * D); var go = buffer(2L * HEADS * D); var partials = buffer(attention.partialsBytes(HEADS, 1, D))) {
                    for (int c = 0; c < copies; c++) caches.add(fill(KV_HEADS, D, keys, r.split()));
                    var qb = ByteBuffer.allocate(2 * HEADS * D).order(ByteOrder.LITTLE_ENDIAN);
                    for (short[][] h : queries(HEADS, 1, D, r.split())) for (short x : h[0]) qb.putShort(x);
                    try (var e = device.encoder()) { e.upload(gq, qb.array()); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                    var f0 = caches.get(0);
                    byte[] viaEncode = read(e -> attention.encode(e, gq, f0.cache(), 0, f0.sequence(), go, HEADS, 1, 0, scale, partials), go);
                    byte[] viaProbe = read(e -> forced(attention, e, gq, f0, go, partials, keys, current, scale, true, true), go);
                    assertArrayEquals(viaEncode, viaProbe, "the probe's encode of NSG " + current + " equals DecodeAttention.encode at " + keys + " keys");
                    List<Object[]> cells = new ArrayList<>();   // {label, nsg, rotate, stream, reduce}
                    for (int nsg : new int[] {1, 2, 4}) cells.add(new Object[] {"cold, NSG " + nsg + (nsg == current ? " (plan)" : ""), nsg, true, true, true});
                    cells.add(new Object[] {"hot, NSG " + current + " (plan)", current, false, true, true});
                    cells.add(new Object[] {"reduce alone", current, false, false, true});
                    for (var cell : cells) {
                        int nsg = (int) cell[1];
                        boolean rotate = (boolean) cell[2], stream = (boolean) cell[3], reduce = (boolean) cell[4];
                        int used = rotate ? copies : 1;
                        int passes = first ? 2 : 1;   // the first timed cell of the process is measured twice, the first discarded
                        for (int pass = 0; pass < passes; pass++) {
                            int[] next = {0};
                            Consumer<GpuCommandEncoder> call = e -> {
                                forced(attention, e, gq, caches.get(next[0]), go, partials, keys, nsg, scale, stream, reduce);
                                next[0] = (next[0] + 1) % used;
                            };
                            double est = probe(call);
                            List<Double> runs = new ArrayList<>();
                            do { runs.add(steady(call, est, used)); }
                            while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                            double us = runs.get(runs.size() - 1);
                            report.append(String.format(Locale.ROOT, "%s%5d | %d | %-22s | %7.2f | %6.1f | %d%s%n", passes == 2 && pass == 0 ? "(discarded) " : "",
                                    keys, current, (String) cell[0], us, stream ? kvBytes / us / 1e3 : 0, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                        }
                        first = false;
                    }
                } finally {
                    caches.forEach(Filled::close);
                }
            }
        }
        System.out.println(report);
    }

    /** The stream kernel at {@code nsg} (one row) and/or the level-2 reduce, as {@link DecodeAttention#encode} records them. */
    private static void forced(DecodeAttention a, GpuCommandEncoder e, GpuBuffer q, Filled f, GpuBuffer o, GpuBuffer partials, int keys,
            int nsg, float scale, boolean stream, boolean reduce) {
        int page = f.cache().config().pageSize();
        if (stream) {
            try (var table = f.cache().table(f.sequence())) {
                byte[] p = ParameterLayout.of(DecodeAttention.METAL_KERNELS, "attn_decode_metal_" + D + "_1_1").block().u32("heads", HEADS)
                        .u32("kvHeads", KV_HEADS).u32("queries", 1).u32("keys", keys).f32("scale", scale).u32("pageSize", page)
                        .u32("window", 0).u32("rowFirst", 0).bytes();
                e.dispatch(a.metalStream(D, nsg, 1), Map.of(0, q, 1, f.cache().keys(0), 2, f.cache().values(0), 3, partials, 4, table), p,
                        new Dimensions(1, HEADS, DecodeAttention.GROUPS), "attention.decode.v2");
            }
        }
        if (reduce) {
            byte[] p = ParameterLayout.of(DecodeAttention.METAL_KERNELS, "attn_decode_metal_reduce_" + D).block().u32("heads", HEADS)
                    .u32("kvHeads", KV_HEADS).u32("queries", 1).u32("keys", keys).f32("scale", scale).u32("pageSize", page)
                    .u32("window", 0).u32("rowFirst", 0).bytes();
            e.dispatch(a.metalReduce(D), Map.of(0, partials, 1, o), p, new Dimensions(HEADS, 1, 1), "attention.combine.v2");
        }
    }

    private byte[] read(Consumer<GpuCommandEncoder> body, GpuBuffer o) {
        try (var e = device.encoder()) {
            body.accept(e);
            var r = e.download(o);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return r.bytes();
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
