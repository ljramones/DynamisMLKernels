package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuReadback;
import org.dynamisengine.gpu.api.compute.GpuSubmission;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 level-2 SKINNY test (the maintainer, 2026-12-14 10:00), opt-in: the single-row decode GEMVs between standalone
 * and the engine. Each kernel family runs as producer, GEMV, consumer in one command buffer, with the engine's kernels
 * and shapes, and the transfer ratio is level-2 delta / standalone delta between arms:
 * <ul>
 *   <li>{@code qkv}: the attention RMS norm (Norms, the fast norm), the stacked q|k|v 6144 x 4096 Q4_K (the engine's
 *       fusedQkv route), then RoPE of q (32 heads) and k (8 heads) from views of its output, with one error batch;
 *   <li>{@code o}: C2.4's reduce ({@code attn_decode_metal_reduce_128}, the combine before o, over partials of 32
 *       workgroups), o 4096 x 4096 Q4_K with the residual epilogue, then the FFN RMS norm of its output;
 *   <li>{@code head}: the final RMS norm, the head 128256 x 4096 Q6_K (FP32 logits, the engine's m = 1 head instance),
 *       then the sampler's draw (C2.7, T 0.7 over the whole vocabulary, as BenchRun's decode).
 * </ul>
 * Arms ({@code phase3.level2.arms}, default {@code generic,skinny1,skinny1g}): {@code generic} creates its QuantizedGemm
 * instances with {@code dynamismlkernels.skinny1=false}, {@code skinny1} with the 256-thread one-row entry
 * ({@code dynamismlkernels.skinny1.geometry=false}), {@code skinny1g} with the entry in llama.cpp's launch geometry (Phase 3
 * item 4, the default route). Each arm's GEMV is also timed
 * alone ({@code standalone}, the same harness). Before any timing every arm's sequence runs once and its outputs must
 * equal the first arm's byte for byte, and each GEMV's path is checked.
 * <p>
 * Timing: unprofiled, each command buffer's GPU time from its timestamps ({@code GpuSubmission.gpuTime}). Cold weights:
 * each GEMV cycles through distinct copies of at least 256 MiB (the head, 435 MB, is one copy), so it reads DRAM as in the
 * engine; producer and consumer operands stay resident, as in the engine. Per rep every (arm, kind) cell runs once, in an
 * order rotated by the rep; command buffers are submitted back to back in batches ({@code phase3.level2.batch} reps), the
 * next batch submitted before the last is awaited so the queue never runs dry, and the first two batches discarded. Output: per cell the median, p10, p90 and min; per arm against the first, the median of the
 * paired per-rep differences; and the transfer ratio. Properties: {@code phase3.level2=true} (required),
 * {@code phase3.level2.reps} (default 200; 0 runs the route and bit checks only, nothing timed), {@code phase3.level2.batch}
 * (default 16), {@code phase3.level2.families}
 * (default {@code qkv,o,head}), {@code phase3.level2.out} (a directory for {@code level2-report.txt}). Run with
 * {@code -Dcompute.metal.required=true -Dphase3.level2=true -Dtest=Level2Probe}; collate with
 * {@code phase3/skinny1-2026-12-14/level2-collate.py}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.level2", matches = "true")
class Level2Probe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int D = 4096, KD = 1024, H = 32, KV = 8, HD = 128, VOCAB = 128256, POSITION = 4096;
    static final float EPS = 1e-5f;
    static final long COLD_BYTES = 256L << 20;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** One arm: the engine's two QuantizedGemm instances (fixed dispatches FP16 -> FP16; the m = 1 head FP16 -> FP32). */
    record Arm(String name, QuantizedGemm quant, QuantizedGemm head, QuantizedGemm.Path expect) implements AutoCloseable {
        @Override public void close() { quant.close(); head.close(); }
    }

    /** The arm's instances, created under its switches (read at creation). */
    Arm arm(String name) {
        String saved = QuantizedGemm.skinny1Mode, savedGeometry = QuantizedGemm.skinny1GeometryMode;
        QuantizedGemm.Path expect = switch (name) {
            case "generic" -> QuantizedGemm.Path.SKINNY;
            case "skinny1" -> QuantizedGemm.Path.SKINNY1;
            case "skinny1g" -> QuantizedGemm.Path.SKINNY1G;
            default -> throw new IllegalArgumentException("phase3.level2.arms: generic, skinny1 or skinny1g, not " + name);
        };
        QuantizedGemm.skinny1Mode = name.equals("generic") ? "false" : "true";
        QuantizedGemm.skinny1GeometryMode = name.equals("skinny1g") ? "true" : "false";
        try {
            var quant = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
            var head = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP32);
            return new Arm(name, quant, head, expect);
        } finally {
            QuantizedGemm.skinny1Mode = saved;
            QuantizedGemm.skinny1GeometryMode = savedGeometry;
        }
    }

    static List<String> list(String property, String fallback) {
        var out = new ArrayList<String>();
        for (String s : System.getProperty(property, fallback).split(",")) if (!s.isBlank()) out.add(s.trim());
        return out;
    }

    /** One family: its GEMV's weights (one buffer per copy) and how to encode it with and without its neighbours. */
    interface Family {
        String name();
        QuantizedMatrix weights();
        /** Producer, GEMV on weight copy {@code w}, consumer. */
        void level2(GpuCommandEncoder e, Arm arm, GpuBuffer w);
        /** The GEMV alone. */
        void standalone(GpuCommandEncoder e, Arm arm, GpuBuffer w);
        /** The path the arm's GEMV takes here. */
        QuantizedGemm.Path path(Arm arm, GpuBuffer w);
        /** The buffers the sequence leaves its results in (compared across arms). */
        List<GpuBuffer> results();
    }

    record Cell(String family, String kind, String arm) {}

    @Test void level2() {
        int reps = Integer.getInteger("phase3.level2.reps", 200), batch = Integer.getInteger("phase3.level2.batch", 16);
        var armNames = list("phase3.level2.arms", "generic,skinny1,skinny1g");
        var familyNames = list("phase3.level2.families", "qkv,o,head");
        var report = new StringBuilder(String.format(Locale.ROOT,
                "LEVEL2 %s; arms %s; %d reps (batches of %d, two warm-up batches discarded, the queue kept busy); unprofiled command-buffer GPU time; cold weights (>= %d MiB of copies cycled)%n",
                device.adapter().name(), armNames, reps, batch, COLD_BYTES >> 20));
        var r = new SplittableRandom(20261214);
        var arms = new ArrayList<Arm>();
        var shared = new ArrayList<AutoCloseable>();
        try (var norms = Norms.create(device, Precision.FP16, Precision.FP16);
             var rope = Rope.create(device, Precision.FP16, Precision.FP16);
             var attention = DecodeAttention.create(device)) {
            for (String a : armNames) arms.add(arm(a));
            assertTrue(attention.supported() && attention.kernels() == DecodeAttention.Kernels.METAL, "C2.4's Metal kernels (the engine's reduce)");
            // the operands every family shares: the residual row, norm weights, RoPE's table and position
            GpuBuffer x = track(shared, buffer(2L * D)), normOut = track(shared, buffer(2L * D)), n1 = track(shared, buffer(4L * D)),
                    n2 = track(shared, buffer(4L * D)), nf = track(shared, buffer(4L * D)), positions = track(shared, buffer(4));
            var table = Rope.Table.standard(2 * POSITION, HD, 500000.0);
            GpuBuffer tableBuf = track(shared, buffer(4L * table.cosSin().length));
            try (var e = device.encoder()) {
                e.upload(x, QuantizedConformance.halfBytes(halves(D, r, 1.0))).upload(n1, floats(D, r)).upload(n2, floats(D, r)).upload(nf, floats(D, r))
                        .upload(positions, ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(POSITION).array()).upload(tableBuf, table.bytes());
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            var families = new ArrayList<Family>();
            for (String f : familyNames) families.add(switch (f) {
                case "qkv" -> qkv(shared, norms, rope, x, normOut, n1, positions, table, tableBuf);
                case "o" -> o(shared, norms, attention, x, n2, r);
                case "head" -> head(shared, norms, 2 * batch * arms.size(), x, normOut, nf);
                default -> throw new IllegalArgumentException("phase3.level2.families: qkv, o or head, not " + f);
            });
            var times = new LinkedHashMap<Cell, List<Double>>();
            for (var family : families) runFamily(family, arms, reps, batch, times, report);
            if (reps > 0) summarize(times, armNames, familyNames, report);
            else report.append("LEVEL2 checks only (phase3.level2.reps=0): routes and bits, nothing timed\n");
        } finally {
            for (var a : arms) a.close();
            for (int i = shared.size() - 1; i >= 0; i--) {
                try { shared.get(i).close(); } catch (Exception ex) { throw new IllegalStateException(ex); }
            }
        }
        publish(report);
    }

    static <T extends AutoCloseable> T track(List<AutoCloseable> list, T t) { list.add(t); return t; }

    static short[] halves(int n, SplittableRandom r, double scale) {
        short[] h = new short[n];
        for (int i = 0; i < n; i++) h[i] = Float.floatToFloat16((float) (r.nextGaussian() * scale));
        return h;
    }

    static byte[] floats(int n, SplittableRandom r) {
        var b = ByteBuffer.allocate(4 * n).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < n; i++) b.putFloat((float) (0.5 + r.nextDouble()));
        return b.array();
    }

    /** At least COLD_BYTES of copies of {@code w}'s (tiled, random) weights, uploaded. */
    List<GpuBuffer> copies(List<AutoCloseable> shared, QuantizedMatrix w, long seed) {
        byte[] packed = CacheBoundaryProbe.tiled(w, seed);
        int n = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, w.bytes()));
        var list = new ArrayList<GpuBuffer>();
        for (int c = 0; c < n; c++) {
            var b = track(shared, buffer(packed.length));
            try (var e = device.encoder()) {
                e.upload(b, packed);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            list.add(b);
        }
        return list;
    }

    // --- the families --------------------------------------------------------------------------------------------

    Family qkv(List<AutoCloseable> shared, Norms norms, Rope rope, GpuBuffer x, GpuBuffer normOut, GpuBuffer n1, GpuBuffer positions,
            Rope.Table table, GpuBuffer tableBuf) {
        var w = new QuantizedMatrix(Format.Q4K, 256, D + 2 * KD, D);
        var shape = GemmF16.Shape.ofTransposedB(1, w.rows(), D, 1, 0);
        GpuBuffer out = track(shared, buffer(2L * w.rows())), qr = track(shared, buffer(2L * D)), kr = track(shared, buffer(2L * KD));
        GpuBuffer q = track(shared, out.slice(0, 2L * D)), k = track(shared, out.slice(2L * D, 2L * KD));
        return new Family() {
            public String name() { return "qkv"; }
            public QuantizedMatrix weights() { return w; }
            public void level2(GpuCommandEncoder e, Arm arm, GpuBuffer wb) {
                var errors = e.batchErrors(2);
                norms.encode(e, Norms.Kind.RMS, x, null, null, n1, null, normOut, Norms.Shape.of(1, D, EPS));
                arm.quant().encode(e, normOut, w, wb, out, shape);
                rope.encode(e, q, positions, table, tableBuf, qr, Rope.Shape.of(1, H, HD, Rope.Layout.INTERLEAVED), errors);
                rope.encode(e, k, positions, table, tableBuf, kr, Rope.Shape.of(1, KV, HD, Rope.Layout.INTERLEAVED), errors);
            }
            public void standalone(GpuCommandEncoder e, Arm arm, GpuBuffer wb) { arm.quant().encode(e, normOut, w, wb, out, shape); }
            public QuantizedGemm.Path path(Arm arm, GpuBuffer wb) { return arm.quant().path(normOut, w, wb, out, shape, GemmF16.Epilogue.NONE, null); }
            public List<GpuBuffer> results() { return List.of(out, qr, kr); }
        };
    }

    Family o(List<AutoCloseable> shared, Norms norms, DecodeAttention attention, GpuBuffer x, GpuBuffer n2, SplittableRandom r) {
        var w = new QuantizedMatrix(Format.Q4K, 256, D, D);
        var shape = GemmF16.Shape.ofTransposedB(1, D, D, 1, 0);
        var epilogue = GemmF16.Epilogue.NONE.withResidual();
        long partialsBytes = attention.partialsBytes(H, 1, HD);
        GpuBuffer partials = track(shared, buffer(partialsBytes)), attnOut = track(shared, buffer(2L * D)), mid = track(shared, buffer(2L * D)),
                norm2 = track(shared, buffer(2L * D));
        // partials as the stream kernels leave them: 32 workgroups' FP32 accumulators per head, then each one's (S, M)
        int groups = 32, accFloats = H * HD * groups;
        assertEquals(4L * (accFloats + 2L * H * groups), partialsBytes, "C2.4's partials layout");
        var pb = ByteBuffer.allocate((int) partialsBytes).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < accFloats; i++) pb.putFloat((float) r.nextGaussian());
        for (int i = 0; i < H * groups; i++) { pb.putFloat((float) (1 + 40 * r.nextDouble())); pb.putFloat((float) (8 * r.nextDouble() - 4)); }
        try (var e = device.encoder()) {
            e.upload(partials, pb.array());
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
        }
        var reduce = attention.metalReduce(HD);
        byte[] reduceParams = ParameterLayout.of(DecodeAttention.METAL_KERNELS, "attn_decode_metal_reduce_" + HD).block().u32("heads", H).u32("kvHeads", KV)
                .u32("queries", 1).u32("keys", POSITION + 1).f32("scale", (float) (1 / Math.sqrt(HD))).u32("pageSize", 64).u32("window", 0)
                .u32("rowFirst", 0).bytes();
        return new Family() {
            public String name() { return "o"; }
            public QuantizedMatrix weights() { return w; }
            public void level2(GpuCommandEncoder e, Arm arm, GpuBuffer wb) {
                e.dispatch(reduce, Map.of(0, partials, 1, attnOut), reduceParams, new Dimensions(H, 1, 1), "attention.combine.v2");
                arm.quant().encode(e, attnOut, w, wb, mid, shape, epilogue, null, null, x);
                norms.encode(e, Norms.Kind.RMS, mid, null, null, n2, null, norm2, Norms.Shape.of(1, D, EPS));
            }
            public void standalone(GpuCommandEncoder e, Arm arm, GpuBuffer wb) { arm.quant().encode(e, attnOut, w, wb, mid, shape, epilogue, null, null, x); }
            public QuantizedGemm.Path path(Arm arm, GpuBuffer wb) { return arm.quant().path(attnOut, w, wb, mid, shape, epilogue, x); }
            public List<GpuBuffer> results() { return List.of(attnOut, mid, norm2); }
        };
    }

    /**
     * The head family. Its sampler draws from a pool of {@code samplers} instances, one per command buffer two batches deep:
     * a Sampler reuses a ring slot once the slot's fence has passed, but DynamisGPU keeps the slot's draws buffer in flight
     * until the submission retires, so with many command buffers queued a reused slot's map can fail. No instance is used
     * again before its last command buffer has been awaited.
     */
    Family head(List<AutoCloseable> shared, Norms norms, int samplers, GpuBuffer x, GpuBuffer normOut, GpuBuffer nf) {
        var w = new QuantizedMatrix(Format.Q6K, 256, VOCAB, D);
        var shape = GemmF16.Shape.ofTransposedB(1, VOCAB, D, 1, 0);
        GpuBuffer logits = track(shared, buffer(4L * VOCAB)), token = track(shared, buffer(4));
        var draw = List.of(new Sampler.Draw(new Sampler.Settings(0.7f, 0, 1f, 16999L), POSITION + 1));
        var pool = new ArrayList<Sampler>();
        for (int i = 0; i < samplers; i++) pool.add(track(shared, Sampler.create(device)));
        int[] next = {0};
        return new Family() {
            public String name() { return "head"; }
            public QuantizedMatrix weights() { return w; }
            public void level2(GpuCommandEncoder e, Arm arm, GpuBuffer wb) {
                norms.encode(e, Norms.Kind.RMS, x, null, null, nf, null, normOut, Norms.Shape.of(1, D, EPS));
                arm.head().encode(e, normOut, w, wb, logits, shape);
                pool.get(next[0]++ % pool.size()).encode(e, logits, token, Sampler.Shape.of(1, VOCAB), draw);
            }
            public void standalone(GpuCommandEncoder e, Arm arm, GpuBuffer wb) { arm.head().encode(e, normOut, w, wb, logits, shape); }
            public QuantizedGemm.Path path(Arm arm, GpuBuffer wb) { return arm.head().path(normOut, w, wb, logits, shape, GemmF16.Epilogue.NONE, null); }
            public List<GpuBuffer> results() { return List.of(logits, token); }
        };
    }

    // --- timing ----------------------------------------------------------------------------------------------------

    void runFamily(Family f, List<Arm> arms, int reps, int batch, Map<Cell, List<Double>> times, StringBuilder report) {
        var shared = new ArrayList<AutoCloseable>();
        try {
            var copies = copies(shared, f.weights(), 7);
            // routes, then the same bits from every arm (level-2 outputs, on copy 0)
            byte[][] first = null;
            for (var arm : arms) {
                assertEquals(arm.expect(), f.path(arm, copies.getFirst()), f.name() + ": arm " + arm.name() + "'s path");
                var reads = new ArrayList<GpuReadback>();
                try (var e = device.encoder()) {
                    for (var b : f.results()) e.fill(b, 0x7E017E01);
                    f.level2(e, arm, copies.getFirst());
                    for (var b : f.results()) reads.add(e.download(b));
                    try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                }
                byte[][] got = reads.stream().map(GpuReadback::bytes).toArray(byte[][]::new);
                if (first == null) first = got;
                else for (int i = 0; i < got.length; i++) assertArrayEquals(first[i], got[i], f.name() + ": arm " + arm.name() + " result " + i + " differs from arm " + arms.getFirst().name());
            }
            report.append(String.format(Locale.ROOT, "LEVEL2-FAMILY %s | %s %dx%d | %d copies (%.0f MiB) | every arm bit-identical (level-2 outputs) | paths %s%n",
                    f.name(), f.weights().format(), f.weights().rows(), f.weights().cols(), copies.size(), copies.size() * f.weights().bytes() / 1048576.0,
                    arms.stream().map(a -> a.name() + "=" + f.path(a, copies.getFirst()).label(f.weights().format())).toList()));
            if (reps == 0) return;   // the checks only (outside a timing window): routes and bits, nothing timed
            var cells = new ArrayList<Cell>();
            for (String kind : List.of("level2", "standalone")) for (var arm : arms) cells.add(new Cell(f.name(), kind, arm.name()));
            int[] next = {0};
            int warm = 2, batches = Math.ceilDiv(reps, batch) + warm;   // the first `warm` batches are discarded
            // the queue never runs dry: batch b is submitted before batch b - 1 is awaited, so the GPU stays busy (and
            // clocked) as in the engine's decode, and each command buffer's GPU time is its own work
            record Batch(List<GpuSubmission> subs, List<GpuCommandEncoder> encoders, List<Cell> order) {}
            Batch pending = null;
            try {
                for (int bi = 0; bi <= batches; bi++) {
                    Batch current = null;
                    if (bi < batches) {
                        current = new Batch(new ArrayList<>(), new ArrayList<>(), new ArrayList<>());
                        for (int rep = 0; rep < batch; rep++) {
                            int rot = (bi * batch + rep) % cells.size();
                            for (int c = 0; c < cells.size(); c++) {
                                var cell = cells.get((c + rot) % cells.size());
                                var arm = arms.stream().filter(a -> a.name().equals(cell.arm())).findFirst().orElseThrow();
                                var wb = copies.get(next[0]);
                                next[0] = (next[0] + 1) % copies.size();
                                var e = device.encoder();
                                current.encoders().add(e);
                                if (cell.kind().equals("level2")) f.level2(e, arm, wb);
                                else f.standalone(e, arm, wb);
                                current.subs().add(device.queue().submit(e));
                                current.order().add(cell);
                            }
                        }
                    }
                    if (pending != null) {
                        try {
                            for (var s : pending.subs()) assertTrue(s.await(WAIT));
                            if (bi - 1 >= warm) {
                                for (int i = 0; i < pending.subs().size(); i++) {
                                    var time = pending.subs().get(i).gpuTime()
                                            .orElseThrow(() -> new IllegalStateException("no GPU timestamps on " + device.adapter().name()));
                                    times.computeIfAbsent(pending.order().get(i), k -> new ArrayList<>()).add(time.toNanos() / 1e3);
                                }
                            }
                        } finally {
                            for (var s : pending.subs()) s.close();
                            for (var e : pending.encoders()) e.close();
                        }
                    }
                    pending = current;
                }
            } finally {
                if (pending != null) {
                    for (var s : pending.subs()) { s.await(WAIT); s.close(); }
                    for (var e : pending.encoders()) e.close();
                }
            }
        } finally {
            for (int i = shared.size() - 1; i >= 0; i--) {
                try { shared.get(i).close(); } catch (Exception ex) { throw new IllegalStateException(ex); }
            }
        }
    }

    static double quantile(double[] sorted, double q) {
        if (sorted.length == 0) return Double.NaN;
        double at = q * (sorted.length - 1);
        int lo = (int) Math.floor(at), hi = (int) Math.ceil(at);
        return sorted[lo] + (sorted[hi] - sorted[lo]) * (at - lo);
    }

    static double[] sorted(List<Double> v) { double[] a = v.stream().mapToDouble(Double::doubleValue).toArray(); Arrays.sort(a); return a; }

    void summarize(Map<Cell, List<Double>> times, List<String> armNames, List<String> familyNames, StringBuilder report) {
        report.append("LEVEL2 family | kind | arm | n | median us | p10 | p90 | min\n");
        for (var en : times.entrySet()) {
            double[] s = sorted(en.getValue());
            var c = en.getKey();
            report.append(String.format(Locale.ROOT, "LEVEL2 %s | %s | %s | %d | %.2f | %.2f | %.2f | %.2f%n", c.family(), c.kind(), c.arm(), s.length,
                    quantile(s, 0.5), quantile(s, 0.1), quantile(s, 0.9), s[0]));
        }
        // each arm against the first: the median of the per-rep differences (cells of one rep run adjacent)
        String base = armNames.getFirst();
        report.append("LEVEL2-DELTA family | kind | arm - " + base + " | paired median us | p10 | p90 | median of medians us\n");
        var deltas = new LinkedHashMap<String, Double>();
        for (String f : familyNames) for (String kind : List.of("level2", "standalone")) for (String a : armNames.subList(1, armNames.size())) {
            var b = times.get(new Cell(f, kind, base)); var v = times.get(new Cell(f, kind, a));
            if (b == null || v == null) continue;
            int n = Math.min(b.size(), v.size());
            double[] d = new double[n];
            for (int i = 0; i < n; i++) d[i] = v.get(i) - b.get(i);
            Arrays.sort(d);
            double paired = quantile(d, 0.5);
            deltas.put(f + "/" + kind + "/" + a, paired);
            report.append(String.format(Locale.ROOT, "LEVEL2-DELTA %s | %s | %s | %+.2f | %+.2f | %+.2f | %+.2f%n", f, kind, a, paired, quantile(d, 0.1),
                    quantile(d, 0.9), quantile(sorted(v), 0.5) - quantile(sorted(b), 0.5)));
        }
        report.append("LEVEL2-TRANSFER family | arm | standalone delta us | level-2 delta us | transfer (level-2 / standalone)\n");
        for (String f : familyNames) for (String a : armNames.subList(1, armNames.size())) {
            Double s = deltas.get(f + "/standalone/" + a), l = deltas.get(f + "/level2/" + a);
            if (s == null || l == null) continue;
            report.append(String.format(Locale.ROOT, "LEVEL2-TRANSFER %s | %s | %+.2f | %+.2f | %.2f%n", f, a, s, l, l / s));
        }
    }

    void publish(StringBuilder report) {
        String text = report.toString();
        System.out.println(text);
        String out = System.getProperty("phase3.level2.out", "");
        if (out.isEmpty()) return;
        try {
            Files.createDirectories(Path.of(out));
            Files.writeString(Path.of(out, "level2-report.txt"), text);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
