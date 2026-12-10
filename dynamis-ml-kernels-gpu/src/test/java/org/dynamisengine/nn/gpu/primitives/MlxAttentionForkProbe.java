package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BindingLayout;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.KernelBundle;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a W3 pricing fork (Larry, 2026-12-10): MLX's steel attention kernel (MIT, mlx v0.32.5, commit cfc675e9e59c),
 * flattened by {@code split-work/phase2a/w3-anchor/flatten_mlx_attention.py} and compiled by DynamisGPU at run time, in
 * four variants that differ only in the online softmax's exp2 and in fp contraction:
 * <ul>
 *   <li>{@code mlxsettings}: fast::exp2, contraction allowed (MLX's own settings, in our harness);
 *   <li>{@code shipped}: fast::exp2 under our settings (safe math, precise functions, contraction off);
 *   <li>{@code precise}: precise exp2 (our rules allow no fast functions);
 *   <li>{@code soft}: the kit's software exp (D5).
 * </ul>
 * Each variant's output is first checked against today's AttentionF16 at every cell (a different order, so within a
 * tolerance), then the variants are timed interleaved, steady state, under the stability rule (rounds until each
 * variant's last two measurements agree within 1%, at most 8), together with today's AttentionF16 ("today") in the same
 * session. Each call waits for the previous one (one serial encoder), as the engine's layers do. Cells as
 * {@link PrefillAttentionAnchorProbe#cells}.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.prefillAnchor=true -Dphase2a.mlxFork=DIR -Dtest=MlxAttentionForkProbe#fork}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.mlxFork", matches = ".+")
class MlxAttentionForkProbe extends PrefillAttentionAnchorProbe {
    static final int BQ = 32, BK = 16, D = 128, HEADS = 32, KV_HEADS = 8;
    static final float TOLERANCE = 4e-3f;

    List<String> variants() {
        return List.of(System.getProperty("phase2a.mlxVariants", "mlxsettings,shipped,precise,soft").split(","));
    }

    GpuComputePipeline pipeline(String variant) {
        byte[] source;
        try {
            source = Files.readAllBytes(Path.of(System.getProperty("phase2a.mlxFork"), "mlx_attention_" + variant + ".metal"));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        var ex = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
        ex.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, source));
        var bundle = new KernelBundle("w3.mlx_attention_" + variant, "test", ex);
        var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ, 2), new BindingLayout.BufferBinding(1, Access.READ, 2),
                new BindingLayout.BufferBinding(2, Access.READ, 2), new BindingLayout.BufferBinding(3, Access.READ_WRITE, 2),
                new BindingLayout.BufferBinding(4, Access.READ, 152)), 0);   // AttnParams (152 bytes) as a constant buffer
        return device.pipeline(new PipelineDescriptor(bundle, "mlx_attention", layout, new Dimensions(32, 4, 1), Map.of(),
                Set.of("FP32", "FP16"), Set.of()));
    }

    /** MLX's AttnParams for Q [1][32][rows][128], K/V [1][8][keys][128], O like Q; causal, rows the last positions. */
    static byte[] params(int rows, int keys) {
        int nq = Math.ceilDiv(rows, BQ), nk = Math.ceilDiv(keys, BK), nqa = rows / BQ, nka = keys / BK;
        var p = ByteBuffer.allocate(152).order(ByteOrder.LITTLE_ENDIAN);
        p.putInt(1).putInt(HEADS).putInt(D).putInt(rows).putInt(keys).putInt(HEADS / KV_HEADS).putFloat((float) (1 / Math.sqrt(D)))
                .putInt(nq).putInt(nk).putInt(nqa).putInt(nka).putInt(rows - nqa * BQ).putInt(keys - nka * BK).putInt(keys - rows);
        long qh = (long) rows * D, kh = (long) keys * D;
        p.putLong(HEADS * qh).putLong(qh).putLong(D);
        p.putLong(KV_HEADS * kh).putLong(kh).putLong(D);
        p.putLong(KV_HEADS * kh).putLong(kh).putLong(D);
        p.putLong(HEADS * qh).putLong(qh).putLong(D);
        return p.array();
    }

    static byte[] contiguous(short[][][] x) {
        var b = ByteBuffer.allocate(2 * x.length * x[0].length * x[0][0].length).order(ByteOrder.LITTLE_ENDIAN);
        for (short[][] h : x) for (short[] row : h) for (short v : row) b.putShort(v);
        return b.array();
    }

    @Test void fork() {
        var r = new SplittableRandom(3201);
        float scale = (float) (1 / Math.sqrt(D));
        var names = variants();
        var pipelines = new LinkedHashMap<String, GpuComputePipeline>();
        for (String v : names) pipelines.put(v, pipeline(v));
        var report = new StringBuilder("MLX-FORK steady us per call (rounds to 1%) | max |diff| against AttentionF16\n");
        boolean first = true;
        try (var today = AttentionF16.create(device, Precision.FP16); var c25 = PrefillAttention.create(device)) {
            for (int[] cell : cells()) {
                int rows = cell[0], keys = cell[1];
                if (rows % BQ != 0 || keys % BK != 0) throw new IllegalArgumentException("the fork is instantiated for aligned cells: " + rows + ":" + keys);
                try (var f = fill(KV_HEADS, D, keys, r.split())) {
                    var q = queries(HEADS, rows, D, r.split());
                    byte[] qb = contiguous(q);
                    byte[] p = params(rows, keys);
                    try (var gq = buffer(qb.length); var gk = buffer(2L * KV_HEADS * keys * D); var gv = buffer(2L * KV_HEADS * keys * D);
                         var ref = buffer(qb.length); var go = buffer(qb.length); var gp = buffer(p.length)) {
                        try (var e = device.encoder()) {
                            e.upload(gq, qb).upload(gk, contiguous(f.k())).upload(gv, contiguous(f.v())).upload(gp, p);
                            today.encode(e, gq, f.cache(), 0, f.sequence(), ref, new AttentionF16.Shape(HEADS, rows, keys, D, scale, true, KV_HEADS, keys));
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        }
                        var calls = new LinkedHashMap<String, Consumer<GpuCommandEncoder>>();
                        float worst = 0;
                        for (var entry : pipelines.entrySet()) {
                            Consumer<GpuCommandEncoder> call = e -> e.dispatch(entry.getValue(), Map.of(0, gq, 1, gk, 2, gv, 3, go, 4, gp), new byte[0],
                                    new Dimensions(Math.ceilDiv(rows, BQ), HEADS, 1));
                            float diff = maxDiff(call, go, ref);
                            assertTrue(diff <= TOLERANCE, entry.getKey() + " at " + rows + ":" + keys + " differs from AttentionF16 by " + diff);
                            worst = Math.max(worst, diff);
                            calls.put(entry.getKey(), call);
                        }
                        // C2.5 as shipped (the paged adaptation of this kernel): checked like the variants, then timed
                        Consumer<GpuCommandEncoder> paged = e -> c25.encode(e, gq, f.cache(), 0, f.sequence(), go, HEADS, rows, 0, scale);
                        float pagedDiff = maxDiff(paged, go, ref);
                        assertTrue(pagedDiff <= TOLERANCE, "c25 at " + rows + ":" + keys + " differs from AttentionF16 by " + pagedDiff);
                        worst = Math.max(worst, pagedDiff);
                        calls.put("c25", paged);
                        var shape = new AttentionF16.Shape(HEADS, rows, keys, D, scale, true, KV_HEADS, keys);
                        calls.put("today", e -> today.encode(e, gq, f.cache(), 0, f.sequence(), ref, shape));   // same session, same harness
                        if (first) {
                            for (var call : calls.values()) for (int w = 0; w < 2; w++) steady(call, probe(call));
                            first = false;
                        }
                        var estimate = new LinkedHashMap<String, Double>();
                        for (var c : calls.entrySet()) estimate.put(c.getKey(), probe(c.getValue()));
                        var last = new LinkedHashMap<String, List<Double>>();
                        for (String v : calls.keySet()) last.put(v, new ArrayList<>());
                        int rounds = 0;
                        boolean stable = false;
                        while (rounds < 8 && !stable) {
                            for (var c : calls.entrySet()) last.get(c.getKey()).add(steady(c.getValue(), estimate.get(c.getKey())));
                            rounds++;
                            stable = rounds >= 2 && last.values().stream().allMatch(t -> Math.abs(t.get(t.size() - 1) / t.get(t.size() - 2) - 1) <= 0.01);
                        }
                        report.append(String.format(Locale.ROOT, "%4d rows %6d keys |", rows, keys));
                        for (String v : calls.keySet()) report.append(String.format(Locale.ROOT, " %s %.1f", v, last.get(v).get(last.get(v).size() - 1)));
                        report.append(String.format(Locale.ROOT, " | rounds %d%s | maxdiff %.2e%n", rounds, stable ? "" : " (unstable)", worst));
                    }
                }
            }
        } finally {
            for (var pl : pipelines.values()) pl.close();
        }
        System.out.println(report);
    }

    /** MLX's AttnParams for {@code kvHeads} KV heads (GQA factor 32 / kvHeads); otherwise as {@link #params(int, int)}. */
    static byte[] params(int rows, int keys, int kvHeads) {
        byte[] p = params(rows, keys);
        var b = ByteBuffer.wrap(p).order(ByteOrder.LITTLE_ENDIAN);
        long kh = (long) keys * D;
        b.putInt(20, HEADS / kvHeads);
        b.putLong(56 + 24, kvHeads * kh).putLong(56 + 48, kvHeads * kh);
        return p;
    }

    /**
     * W3 item 4 (a) in this harness (Larry, 2026-12-10): the forked kernel ({@code -Dphase2a.mlxVariant}, default precise)
     * on a 512-row chunk with 32 query heads and {@code -Dphase2a.mlxKvHeads} KV heads (default 2,4,8,16,32), keys
     * {@code -Dphase2a.mlxKeys} (default 4K-32K). Within each key count the KV-head counts are interleaved round by round
     * until each one's last two measurements agree within 1% (at most 8 rounds). K and V are random FP16 uploaded
     * directly (no cache); outputs aren't checked here (the kernel is checked at 8 KV heads by {@link #fork}).
     */
    @Test void kvHeads() {
        String variant = System.getProperty("phase2a.mlxVariant", "precise");
        int[] kvs = java.util.Arrays.stream(System.getProperty("phase2a.mlxKvHeads", "2,4,8,16,32").split(",")).mapToInt(Integer::parseInt).toArray();
        int[] keyCounts = java.util.Arrays.stream(System.getProperty("phase2a.mlxKeys", "4096,8192,16384,24576,32768").split(",")).mapToInt(Integer::parseInt).toArray();
        int rows = 512;
        var r = new java.util.Random(3401);
        var report = new StringBuilder("MLX-KVHEADS " + variant + " TFLOPS (causal) | rounds\n");
        try (var pl = pipeline(variant)) {
            byte[] qb = new byte[2 * HEADS * rows * D];
            for (int i = 0; i < qb.length; i += 2) { short h = Float.floatToFloat16(r.nextFloat() * 2 - 1); qb[i] = (byte) h; qb[i + 1] = (byte) (h >> 8); }
            try (var gq = buffer(qb.length); var go = buffer(qb.length)) {
                try (var e = device.encoder()) { e.upload(gq, qb); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                for (int keys : keyCounts) {
                    var bufs = new ArrayList<GpuBuffer>();
                    var calls = new LinkedHashMap<Integer, Consumer<GpuCommandEncoder>>();
                    try {
                        for (int kv : kvs) {
                            byte[] kvb = new byte[2 * kv * keys * D];
                            for (int i = 0; i < kvb.length; i += 2) { short h = Float.floatToFloat16(r.nextFloat() * 2 - 1); kvb[i] = (byte) h; kvb[i + 1] = (byte) (h >> 8); }
                            var gk = buffer(kvb.length); var gv = buffer(kvb.length); byte[] p = params(rows, keys, kv); var gp = buffer(p.length);
                            bufs.add(gk); bufs.add(gv); bufs.add(gp);
                            try (var e = device.encoder()) { e.upload(gk, kvb).upload(gv, kvb).upload(gp, p); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                            calls.put(kv, e -> e.dispatch(pl, Map.of(0, gq, 1, gk, 2, gv, 3, go, 4, gp), new byte[0], new Dimensions(rows / BQ, HEADS, 1)));
                        }
                        var est = new LinkedHashMap<Integer, Double>();
                        for (var c : calls.entrySet()) { steady(c.getValue(), probe(c.getValue())); est.put(c.getKey(), probe(c.getValue())); }
                        var last = new LinkedHashMap<Integer, List<Double>>();
                        for (int kv : kvs) last.put(kv, new ArrayList<>());
                        int rounds = 0; boolean stable = false;
                        while (rounds < 8 && !stable) {
                            for (var c : calls.entrySet()) last.get(c.getKey()).add(steady(c.getValue(), est.get(c.getKey())));
                            rounds++;
                            stable = rounds >= 2 && last.values().stream().allMatch(t -> Math.abs(t.get(t.size() - 1) / t.get(t.size() - 2) - 1) <= 0.01);
                        }
                        double flop = (rows * (double) (keys - rows) + rows * (rows + 1) / 2.0) * 4 * D * HEADS;
                        report.append(String.format(Locale.ROOT, "%6d keys |", keys));
                        for (int kv : kvs) report.append(String.format(Locale.ROOT, " kv%d %.2f", kv, flop / (last.get(kv).get(last.get(kv).size() - 1) * 1e-6) / 1e12));
                        report.append(String.format(Locale.ROOT, " | rounds %d%s%n", rounds, stable ? "" : " (unstable)"));
                    } finally {
                        for (var b : bufs) b.close();
                    }
                }
            }
        }
        System.out.println(report);
    }

    /** Runs one call into {@code out} and returns the largest absolute difference from {@code ref} (both FP16). */
    float maxDiff(Consumer<GpuCommandEncoder> call, GpuBuffer out, GpuBuffer ref) {
        try (var e = device.encoder()) {
            e.fill(out, 0);
            call.accept(e);
            var a = e.download(out);
            var b = e.download(ref);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            var x = ByteBuffer.wrap(a.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
            var y = ByteBuffer.wrap(b.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
            float worst = 0;
            while (x.hasRemaining()) {
                float u = Float.float16ToFloat(x.get()), w = Float.float16ToFloat(y.get());
                if (!Float.isFinite(u)) return Float.POSITIVE_INFINITY;
                worst = Math.max(worst, Math.abs(u - w));
            }
            return worst;
        }
    }
}
