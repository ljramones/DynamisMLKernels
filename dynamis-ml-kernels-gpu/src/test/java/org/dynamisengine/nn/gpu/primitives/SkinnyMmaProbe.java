package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import java.util.stream.IntStream;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BindingLayout;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.KernelBundle;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a prototype (Larry's overnight review item 3, 2026-12-11; prototype first, then decide): default-mode SKINNY on
 * matrix units, one kernel for 1-16 rows, Q4_K, structured after MLX's affine_qmv_mma
 * ({@code prototype/gemv_q4k_mma.metal}). FP16 activations and output, no epilogue, at the Llama 3.1 8B Q4_K projections.
 * <p>
 * {@link #conformance}, the adoption gates that are about bits, on every shape:
 * <ul>
 *   <li><b>FP32 accumulation</b> (Larry's review, 2026-12-11): the _f32 entries store the kernel's FP32 sums unrounded; their
 *       FP16 rounding equals the FP16 entry's output, and their error against FP64 in units of 2^-24 sum|a w| is reported
 *       beside an FP32-output SKINNY (C2.1) on the same operands (FP16 accumulation would be about 2^13 times larger);
 *   <li>against an FP64 reference of llama.cpp's dequantized weights, within FP16 output rounding plus a small FP32
 *       accumulation term (and the same against today's SKINNY, as a cross-check);
 *   <li><b>row invariance across row counts:</b> for m = 1-16, every row of an m-row pass equals that row alone, bit for bit;
 *   <li><b>row invariance across positions:</b> one row placed at each position 0-15 of a 16-row pass, and as the last
 *       row of a (p + 1)-row pass, equals that row alone, bit for bit;
 *   <li><b>same-device repeatability:</b> a 16-row pass twice, bit for bit.
 * </ul>
 * {@link #timing}: m = 1, 2, 4, 8 and 16, the prototype against today's SKINNY (C2.1, default mapping) and the banked
 * scalar variant (shuffle tree, R = 4 rows per weight load), interleaved per cell; cold (weight copies of at least 256 MiB
 * in rotation), steady state, under the stability rule, the process's first timed cell discarded. It runs only after
 * {@link #conformance}'s checks pass for the shape. Adoption gates on time: 1 row no slower than today's; the 8-row cost
 * reported.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.skinnyMma=true -Dtest=SkinnyMmaProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.skinnyMma", matches = "true")
class SkinnyMmaProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final long COLD_BYTES = 256L << 20;
    static final String SOURCE = "/org/dynamisengine/nn/gpu/primitives/prototype/gemv_q4k_mma.metal";
    GpuDevice device;
    GpuComputePipeline tm1, tm2, tm1f, tm2f;

    record Case(String name, int n, int k) {}
    static final List<Case> CASES = List.of(new Case("q/o", 4096, 4096), new Case("up/gate", 14336, 4096), new Case("down", 4096, 14336));

    @BeforeEach void open() {
        device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open();
        byte[] source;
        try (var in = SkinnyMmaProbe.class.getResourceAsStream(SOURCE)) {
            source = in.readAllBytes();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        var bundle = new KernelBundle("phase2a.prototype.gemv-q4k-mma", "1",
                Map.of(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, source)));
        var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ, 4),
                new BindingLayout.BufferBinding(1, Access.READ, 4), new BindingLayout.BufferBinding(2, Access.READ_WRITE, 4)), 16);
        tm1 = device.pipeline(new PipelineDescriptor(bundle, "gemv_q4k_mma_tm1", layout, new Dimensions(128, 1, 1), Map.of(),
                Set.of("FP32", "FP16"), Set.of()));
        tm2 = device.pipeline(new PipelineDescriptor(bundle, "gemv_q4k_mma_tm2", layout, new Dimensions(128, 1, 1), Map.of(),
                Set.of("FP32", "FP16"), Set.of()));
        tm1f = device.pipeline(new PipelineDescriptor(bundle, "gemv_q4k_mma_tm1_f32", layout, new Dimensions(128, 1, 1), Map.of(),
                Set.of("FP32", "FP16"), Set.of()));
        tm2f = device.pipeline(new PipelineDescriptor(bundle, "gemv_q4k_mma_tm2_f32", layout, new Dimensions(128, 1, 1), Map.of(),
                Set.of("FP32", "FP16"), Set.of()));
    }

    @AfterEach void close() {
        tm1.close();
        tm2.close();
        tm1f.close();
        tm2f.close();
        device.close();
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    void mma(GpuCommandEncoder e, GpuBuffer x, QuantizedMatrix w, GpuBuffer weights, GpuBuffer y, int m) {
        mma(e, x, w, weights, y, m, false);
    }

    void mma(GpuCommandEncoder e, GpuBuffer x, QuantizedMatrix w, GpuBuffer weights, GpuBuffer y, int m, boolean f32) {
        byte[] p = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(m).putInt(w.rows()).putInt(w.cols()).putInt((int) w.parameterOffset()).array();
        var pipeline = f32 ? (m <= 8 ? tm1f : tm2f) : (m <= 8 ? tm1 : tm2);
        e.dispatch(pipeline, Map.of(0, x, 1, weights, 2, y), p, new Dimensions(w.rows() / 16, 1, 1));
    }

    /** FP32 outputs (m x n) of the prototype's _f32 entries or of an FP32-output SKINNY. */
    float[] f32(java.util.function.Consumer<GpuCommandEncoder> call, GpuBuffer gy, int count) {
        try (var e = device.encoder()) {
            call.accept(e);
            var read = e.download(gy);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            float[] out = new float[count];
            ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer().get(out);
            return out;
        }
    }

    /** The prototype once on rows {@code x} (m x k FP16): the m x n FP16 output bytes. */
    byte[] once(GpuBuffer gx, byte[] x, QuantizedMatrix w, GpuBuffer weights, GpuBuffer gy, int m) {
        try (var e = device.encoder()) {
            e.upload(gx, x).fill(gy, 0x7e007e00);
            mma(e, gx, w, weights, gy, m);
            var read = e.download(gy);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return java.util.Arrays.copyOf(read.bytes(), 2 * m * w.rows());
        }
    }

    byte[] skinny(QuantizedGemm g, GpuBuffer gx, byte[] x, QuantizedMatrix w, GpuBuffer weights, GpuBuffer gy, int m) {
        try (var e = device.encoder()) {
            e.upload(gx, x);
            g.encode(e, gx, w, weights, gy, GemmF16.Shape.ofTransposedB(m, w.rows(), w.cols(), 1, 0));
            var read = e.download(gy);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return java.util.Arrays.copyOf(read.bytes(), 2 * m * w.rows());
        }
    }

    /** The rows {@code which} of x, then zero rows up to 16: an upload must fill the 16-row activation buffer. */
    static byte[] rows(short[][] x, int... which) {
        var b = ByteBuffer.allocate(2 * x[0].length * 16).order(ByteOrder.LITTLE_ENDIAN);
        for (int r : which) for (short h : x[r]) b.putShort(h);
        return b.array();
    }

    static byte[] row(byte[] out, int n, int r) { return java.util.Arrays.copyOfRange(out, 2 * r * n, 2 * (r + 1) * n); }

    @Test void conformance() {
        var report = new StringBuilder("SKINNY-MMA conformance (Q4_K, FP16 in/out)\n");
        for (var c : CASES) {
            var r = new SplittableRandom(5151 ^ c.n() ^ ((long) c.k() << 20));
            var w = new QuantizedMatrix(Format.Q4K, 256, c.n(), c.k());
            float[] values = new float[c.n() * c.k()];
            for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
            byte[] packed = w.quantize(values);
            byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
            // 32 distinct activation rows: 0-15 the pass, 16-31 fillers for the position test
            short[][] x = new short[32][c.k()];
            for (short[] xr : x) for (int i = 0; i < xr.length; i++) xr[i] = Float.floatToFloat16((float) r.nextGaussian());
            try (var gx = buffer(2L * 16 * c.k()); var gy = buffer(2L * 16 * c.n()); var gw = buffer(up.length);
                 var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
                try (var e = device.encoder()) {
                    e.upload(gw, up);
                    try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                }
                int[] all = IntStream.range(0, 16).toArray();
                byte[] sixteen = once(gx, rows(x, all), w, gw, gy, 16);
                // FP64 reference of the dequantized weights
                float[] deq = new float[c.n() * c.k()];
                IntStream.range(0, c.n()).parallel().forEach(n -> {
                    for (int k = 0; k < c.k(); k++) deq[n * c.k() + k] = w.value(packed, n, k);
                });
                double[] worst = {0, 0};   // max |err| / bound, max |err| / |ref|
                double[] worstSkinny = {0};
                byte[] today = skinny(g, gx, rows(x, all), w, gw, gy, 16);
                for (int m = 0; m < 16; m++) {
                    final int row = m;
                    double[][] stats = IntStream.range(0, c.n()).parallel().mapToObj(n -> {
                        double sum = 0, mag = 0;
                        for (int k = 0; k < c.k(); k++) {
                            double t = (double) Float.float16ToFloat(x[row][k]) * deq[n * c.k() + k];
                            sum += t;
                            mag += Math.abs(t);
                        }
                        double got = Float.float16ToFloat(ByteBuffer.wrap(sixteen).order(ByteOrder.LITTLE_ENDIAN).getShort(2 * (row * c.n() + n)));
                        double ref16 = Float.float16ToFloat(ByteBuffer.wrap(today).order(ByteOrder.LITTLE_ENDIAN).getShort(2 * (row * c.n() + n)));
                        // FP16 output rounding (half an ulp is at most 2^-11 relative; 2^-10 for slack), FP32 accumulation, FP16's smallest step
                        double bound = Math.abs(sum) * 0x1p-10 + 1e-5 * mag + 0x1p-24;
                        return new double[] {Math.abs(got - sum) / bound, Math.abs(got - ref16) / (2 * bound)};
                    }).toArray(double[][]::new);
                    for (double[] s : stats) {
                        worst[0] = Math.max(worst[0], s[0]);
                        worstSkinny[0] = Math.max(worstSkinny[0], s[1]);
                    }
                }
                assertTrue(worst[0] <= 1, c + ": outside the FP64 bound by " + worst[0]);
                // FP32 accumulation: the _f32 entries store the same sums unrounded. Their FP16 rounding must equal the
                // FP16 entry's output, and their error against FP64, in units of 2^-24 sum|a w| (FP32's unit roundoff), is
                // reported beside an FP32-output SKINNY (C2.1, FP32 accumulation) on the same operands. FP16 accumulation
                // would show errors about 2^13 times larger in these units.
                double[] u32 = new double[2], mean32 = new double[2];
                try (var gy32 = buffer(4L * 16 * c.n());
                     var g32 = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP32)) {
                    float[] mma32 = f32(e -> { e.upload(gx, rows(x, all)); mma(e, gx, w, gw, gy32, 16, true); }, gy32, 16 * c.n());
                    float[] skinny32 = f32(e -> { e.upload(gx, rows(x, all));
                        g32.encode(e, gx, w, gw, gy32, GemmF16.Shape.ofTransposedB(16, c.n(), c.k(), 1, 0)); }, gy32, 16 * c.n());
                    var halves = ByteBuffer.wrap(sixteen).order(ByteOrder.LITTLE_ENDIAN);
                    for (int i = 0; i < 16 * c.n(); i++)
                        assertTrue(Float.floatToFloat16(mma32[i]) == halves.getShort(2 * i), c + ": FP16 output is not the FP32 sum rounded, at " + i);
                    double[][] err = IntStream.range(0, 16 * c.n()).parallel().mapToObj(i -> {
                        int row = i / c.n(), n = i % c.n();
                        double sum = 0, mag = 0;
                        for (int k = 0; k < c.k(); k++) {
                            double t = (double) Float.float16ToFloat(x[row][k]) * deq[n * c.k() + k];
                            sum += t;
                            mag += Math.abs(t);
                        }
                        double unit = 0x1p-24 * mag;
                        return new double[] {Math.abs(mma32[i] - sum) / unit, Math.abs(skinny32[i] - sum) / unit};
                    }).toArray(double[][]::new);
                    for (double[] e2 : err) for (int j = 0; j < 2; j++) { u32[j] = Math.max(u32[j], e2[j]); mean32[j] += e2[j] / err.length; }
                }
                assertTrue(u32[0] < 1024, c + ": accumulation error " + u32[0] + " u32 units, not FP32 accumulation");
                assertTrue(worstSkinny[0] <= 1, c + ": differs from today's SKINNY beyond the bound by " + worstSkinny[0]);
                // row invariance across row counts
                byte[][] solo = new byte[32][];
                for (int i = 0; i < 32; i++) solo[i] = once(gx, rows(x, i), w, gw, gy, 1);
                int checked = 0;
                for (int m = 1; m <= 16; m++) {
                    byte[] out = once(gx, rows(x, IntStream.range(0, m).toArray()), w, gw, gy, m);
                    for (int i = 0; i < m; i++, checked++)
                        assertArrayEquals(solo[i], row(out, c.n(), i), c + ": row " + i + " of a " + m + "-row pass differs from the row alone");
                }
                // row invariance across positions: row 0 at position p among fillers
                for (int p = 0; p < 16; p++) {
                    int[] order = new int[16];
                    for (int i = 0, f = 16; i < 16; i++) order[i] = i == p ? 0 : f++;
                    byte[] out16 = once(gx, rows(x, order), w, gw, gy, 16);
                    assertArrayEquals(solo[0], row(out16, c.n(), p), c + ": row at position " + p + " of 16 differs from the row alone");
                    for (int i = 0; i < 16; i++)
                        assertArrayEquals(solo[order[i]], row(out16, c.n(), i), c + ": filler at position " + i + " differs");
                    byte[] outP = once(gx, rows(x, java.util.Arrays.copyOf(order, p + 1)), w, gw, gy, p + 1);
                    assertArrayEquals(solo[0], row(outP, c.n(), p), c + ": row as the last of " + (p + 1) + " differs from the row alone");
                    checked += 18;
                }
                // repeatability
                assertArrayEquals(sixteen, once(gx, rows(x, all), w, gw, gy, 16), c + ": 16-row pass not repeatable");
                report.append(String.format(Locale.ROOT,
                        "%-8s %5d x %5d | FP64 bound use %.3f | vs SKINNY %.3f | FP32 accumulation: error vs FP64 in 2^-24 sum|aw| units, max/mean mma %.2f/%.3f, SKINNY C2.1 %.2f/%.3f; FP16 out = FP32 sum rounded | row invariance: %d row comparisons bit-exact | repeatable%n",
                        c.name(), c.n(), c.k(), worst[0], worstSkinny[0], u32[0], mean32[0], u32[1], mean32[1], checked));
            }
        }
        System.out.println(report);
    }

    @Test void timing() {
        conformance();
        int[] ms = {1, 2, 4, 8, 16};
        var report = new StringBuilder("SKINNY-MMA timing, cold steady us per call | x today's 1 row | GB/s | repeats\n");
        String savedVariant = QuantizedGemm.skinnyVariant;
        int savedRows = QuantizedGemm.rowsPerLoad;
        boolean first = true;
        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
            for (var c : CASES) {
                var r = new SplittableRandom(5252 ^ c.n() ^ ((long) c.k() << 20));
                var w = new QuantizedMatrix(Format.Q4K, 256, c.n(), c.k());
                float[] values = new float[c.n() * c.k()];
                for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
                byte[] packed = w.quantize(values);
                byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
                int copies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, (long) w.bytes()));
                short[] a = new short[16 * c.k()];
                for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) r.nextGaussian());
                byte[] ab = QuantizedConformance.halfBytes(a);
                var weights = new ArrayList<GpuBuffer>();
                try (var ga = buffer(ab.length); var gc = buffer(2L * 16 * c.n())) {
                    for (int i = 0; i < copies; i++) weights.add(buffer(up.length));
                    try (var e = device.encoder()) {
                        e.upload(ga, ab);
                        for (var wb : weights) e.upload(wb, up);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    String[] arms = {"mma", "today", "sh R4"};
                    double one = 0;
                    for (int m : ms) {
                        for (int pass = 0; pass < (first ? 2 : 1); pass++) {
                            for (String arm : arms) {
                                int[] next = {0};
                                Consumer<GpuCommandEncoder> call;
                                if (arm.equals("mma")) {
                                    call = e -> { mma(e, ga, w, weights.get(next[0]), gc, m); next[0] = (next[0] + 1) % weights.size(); };
                                } else {
                                    QuantizedGemm.skinnyVariant = arm.equals("today") ? "" : "sh";
                                    QuantizedGemm.rowsPerLoad = arm.equals("today") || m == 1 ? 0 : 4;
                                    call = e -> {
                                        g.encode(e, ga, w, weights.get(next[0]), gc, GemmF16.Shape.ofTransposedB(m, c.n(), c.k(), 1, 0));
                                        next[0] = (next[0] + 1) % weights.size();
                                    };
                                }
                                double est = probe(call);
                                List<Double> runs = new ArrayList<>();
                                do { runs.add(steady(call, est, weights.size())); }
                                while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                                double us = runs.get(runs.size() - 1);
                                boolean discarded = first && pass == 0;
                                if (!discarded && m == 1 && arm.equals("today")) one = us;
                                report.append(String.format(Locale.ROOT, "%s%-8s %5d x %5d | m %2d | %-6s | %8.1f | %5.2f | %6.1f | %d%s%n",
                                        discarded ? "(discarded) " : "", c.name(), c.n(), c.k(), m, arm, us, one > 0 ? us / one : 0,
                                        w.bytes() / us / 1e3, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                            }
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

    record Variant(String name, int wk, int bn) {}

    /**
     * Thread-mapping sweep (2026-12-11, after the 1-row gate missed by 13-27%): WK 4/8 simdgroups splitting K and BN 16/32
     * columns per threadgroup. Each variant first passes its own row invariance (every row of 1-16-row passes equals the
     * row alone; one row at each position 0-15) and repeatability, and stays within the FP64 bound at 16 rows; only then
     * is it timed at m = 1, 8 and 16, interleaved with today's SKINNY, cold, under the stability rule.
     */
    @Test void sweep() {
        var variants = List.of(new Variant("w4b16", 4, 16), new Variant("w8b16", 8, 16), new Variant("w4b32", 4, 32), new Variant("w8b32", 8, 32));
        var report = new StringBuilder("SKINNY-MMA sweep, cold steady us per call | x today's 1 row | GB/s | repeats\n");
        byte[] source;
        try (var in = SkinnyMmaProbe.class.getResourceAsStream(SOURCE)) { source = in.readAllBytes(); }
        catch (IOException e) { throw new UncheckedIOException(e); }
        var bundle = new KernelBundle("phase2a.prototype.gemv-q4k-mma", "2",
                Map.of(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, source)));
        var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ, 4),
                new BindingLayout.BufferBinding(1, Access.READ, 4), new BindingLayout.BufferBinding(2, Access.READ_WRITE, 4)), 16);
        var pipes = new java.util.LinkedHashMap<String, GpuComputePipeline[]>();
        for (var v : variants) {
            String base = v.name().equals("w4b16") ? "gemv_q4k_mma" : "gemv_q4k_mma_" + v.name();
            var local = new Dimensions(32 * v.wk(), 1, 1);
            pipes.put(v.name(), new GpuComputePipeline[] {
                    device.pipeline(new PipelineDescriptor(bundle, base + "_tm1", layout, local, Map.of(), Set.of("FP32", "FP16"), Set.of())),
                    device.pipeline(new PipelineDescriptor(bundle, base + "_tm2", layout, local, Map.of(), Set.of("FP32", "FP16"), Set.of()))});
        }
        boolean first = true;
        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
            for (var c : CASES) {
                var r = new SplittableRandom(5353 ^ c.n() ^ ((long) c.k() << 20));
                var w = new QuantizedMatrix(Format.Q4K, 256, c.n(), c.k());
                float[] values = new float[c.n() * c.k()];
                for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
                byte[] packed = w.quantize(values);
                byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
                int copies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, (long) w.bytes()));
                short[][] x = new short[32][c.k()];
                for (short[] xr : x) for (int i = 0; i < xr.length; i++) xr[i] = Float.floatToFloat16((float) r.nextGaussian());
                var weights = new ArrayList<GpuBuffer>();
                try (var gx = buffer(2L * 16 * c.k()); var gy = buffer(2L * 16 * c.n())) {
                    for (int i = 0; i < copies; i++) weights.add(buffer(up.length));
                    try (var e = device.encoder()) {
                        for (var wb : weights) e.upload(wb, up);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    var gw = weights.get(0);
                    var timed = new ArrayList<String>();
                    for (var v : variants) {
                        var pp = pipes.get(v.name());
                        java.util.function.BiFunction<byte[], Integer, byte[]> run = (xb, m) -> {
                            try (var e = device.encoder()) {
                                e.upload(gx, xb).fill(gy, 0x7e007e00);
                                byte[] pr = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
                                        .putInt(m).putInt(w.rows()).putInt(w.cols()).putInt((int) w.parameterOffset()).array();
                                e.dispatch(m <= 8 ? pp[0] : pp[1], Map.of(0, gx, 1, gw, 2, gy), pr, new Dimensions(w.rows() / v.bn(), 1, 1));
                                var read = e.download(gy);
                                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                                return java.util.Arrays.copyOf(read.bytes(), 2 * m * w.rows());
                            }
                        };
                        try {
                            byte[][] solo = new byte[32][];
                            for (int i = 0; i < 32; i++) solo[i] = run.apply(rows(x, i), 1);
                            for (int m = 1; m <= 16; m++) {
                                byte[] out = run.apply(rows(x, IntStream.range(0, m).toArray()), m);
                                for (int i = 0; i < m; i++) assertArrayEquals(solo[i], row(out, c.n(), i), v + " row " + i + " of " + m);
                            }
                            for (int p = 0; p < 16; p++) {
                                int[] order = new int[16];
                                for (int i = 0, f = 16; i < 16; i++) order[i] = i == p ? 0 : f++;
                                assertArrayEquals(solo[0], row(run.apply(rows(x, order), 16), c.n(), p), v + " position " + p);
                            }
                            int[] all = IntStream.range(0, 16).toArray();
                            byte[] sixteen = run.apply(rows(x, all), 16);
                            assertArrayEquals(sixteen, run.apply(rows(x, all), 16), v + " repeat");
                            var hv = ByteBuffer.wrap(sixteen).order(ByteOrder.LITTLE_ENDIAN);
                            double worst = IntStream.range(0, 16 * c.n()).parallel().mapToDouble(idx -> {
                                int row = idx / c.n(), n = idx % c.n();
                                double sum = 0, mag = 0;
                                for (int k = 0; k < c.k(); k++) {
                                    double t = (double) Float.float16ToFloat(x[row][k]) * w.value(packed, n, k);
                                    sum += t; mag += Math.abs(t);
                                }
                                return Math.abs(Float.float16ToFloat(hv.getShort(2 * idx)) - sum) / (Math.abs(sum) * 0x1p-10 + 1e-5 * mag + 0x1p-24);
                            }).max().orElse(0);
                            assertTrue(worst <= 1, v + " FP64 bound " + worst);
                            timed.add(v.name());
                            report.append(String.format(Locale.ROOT, "%-8s %s: row invariance and repeatability bit-exact, FP64 bound use %.3f%n", c.name(), v.name(), worst));
                        } catch (AssertionError | RuntimeException ex) {
                            report.append(String.format(Locale.ROOT, "%-8s %s FAILED its checks (%s): not timed%n", c.name(), v.name(), ex.getMessage()));
                        }
                    }
                    byte[] ab = rows(x, IntStream.range(0, 16).toArray());
                    try (var e = device.encoder()) { e.upload(gx, ab); try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); } }
                    double one = 0;
                    for (int m : new int[] {1, 8, 16}) {
                        for (int pass = 0; pass < (first ? 2 : 1); pass++) {
                            var arms = new ArrayList<String>(List.of("today"));
                            arms.addAll(timed);
                            for (String arm : arms) {
                                int[] next = {0};
                                Consumer<GpuCommandEncoder> call;
                                if (arm.equals("today")) {
                                    QuantizedGemm.skinnyVariant = "";
                                    QuantizedGemm.rowsPerLoad = 0;
                                    call = e -> { g.encode(e, gx, w, weights.get(next[0]), gy, GemmF16.Shape.ofTransposedB(m, c.n(), c.k(), 1, 0));
                                        next[0] = (next[0] + 1) % weights.size(); };
                                } else {
                                    var v = variants.stream().filter(q -> q.name().equals(arm)).findFirst().orElseThrow();
                                    var pp = pipes.get(arm);
                                    byte[] pr = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
                                            .putInt(m).putInt(w.rows()).putInt(w.cols()).putInt((int) w.parameterOffset()).array();
                                    call = e -> { e.dispatch(m <= 8 ? pp[0] : pp[1], Map.of(0, gx, 1, weights.get(next[0]), 2, gy), pr,
                                            new Dimensions(w.rows() / v.bn(), 1, 1)); next[0] = (next[0] + 1) % weights.size(); };
                                }
                                double est = probe(call);
                                List<Double> runs = new ArrayList<>();
                                do { runs.add(steady(call, est, weights.size())); }
                                while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                                double us = runs.get(runs.size() - 1);
                                boolean discarded = first && pass == 0;
                                if (!discarded && m == 1 && arm.equals("today")) one = us;
                                report.append(String.format(Locale.ROOT, "%s%-8s %5d x %5d | m %2d | %-6s | %8.1f | %5.2f | %6.1f | %d%s%n",
                                        discarded ? "(discarded) " : "", c.name(), c.n(), c.k(), m, arm, us, one > 0 ? us / one : 0,
                                        w.bytes() / us / 1e3, runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                            }
                        }
                        first = false;
                    }
                } finally {
                    weights.forEach(GpuBuffer::close);
                }
            }
        } finally {
            QuantizedGemm.skinnyVariant = "";
            QuantizedGemm.rowsPerLoad = 0;
            pipes.values().forEach(a -> { a[0].close(); a[1].close(); });
        }
        System.out.println(report);
    }

    static final String MLX_SOURCE = "/org/dynamisengine/nn/gpu/primitives/prototype/mlx_qmv.metal";

    /**
     * Larry's prototype review item 2 (2026-12-11): MLX's own kernels in our harness, beside the prototype and today's
     * SKINNY, cold, each dispatch completing before the next (the engine's dependent order), m = 1, 2, 4, 8 and 16 on the
     * three shapes, GB/s reported. MLX's kernels read its affine 4-bit format at group 64 (weights, then FP16 scale and
     * bias per 64): 4.5 bits per weight, as Q4_K. Arms, interleaved per cell:
     * <ul>
     *   <li>mlx-fast: MLX's single-row kernel (qmv_fast; m rows read the weights m times, as MLX runs them on that path);
     *   <li>mlx-mma: MLX's matrix-unit kernel (affine_qmv_mma, WK 4, BN 16, TM 1 or 2), at every m;
     *   <li>each MLX kernel at three compile settings (Larry's addition, 2026-12-11): ours (safe math, contraction off),
     *       /own (contraction allowed: how MLX ships them, prebuilt with -fno-fast-math) and /fastmath (fast math and
     *       contraction: MLX's JIT option), so the cost of our settings is reported apart from the port gap;
     *   <li>w4b16 and w8b16: the prototype in MLX's mapping and in its best mapping from the sweep;
     *   <li>today: SKINNY (C2.1, default mapping).
     * </ul>
     * Before timing, both MLX kernels are checked at 16 rows against an FP64 reference of MLX's dequantization
     * (x = q scale + bias) within FP16 output rounding plus an FP32 accumulation term.
     */
    @Test void mlxReference() {
        byte[] mlxSource, protoSource;
        try (var a = SkinnyMmaProbe.class.getResourceAsStream(MLX_SOURCE); var b = SkinnyMmaProbe.class.getResourceAsStream(SOURCE)) {
            mlxSource = a.readAllBytes();
            protoSource = b.readAllBytes();
        } catch (IOException e) { throw new UncheckedIOException(e); }
        // Compile settings (Larry's addition, 2026-12-11): "ours" is DynamisGPU's prelude (safe math, contraction off);
        // "own" re-enables contraction after it, which is how MLX ships these kernels (prebuilt with -fno-fast-math,
        // Metal's default contraction); "fastmath" also switches to fast math, MLX's JIT option.
        var settings = new java.util.LinkedHashMap<String, String>();
        settings.put("", "");
        settings.put("/own", "#pragma METAL fp contract(fast)\n");
        settings.put("/fastmath", "#pragma METAL fp math_mode(fast)\n#pragma METAL fp contract(fast)\n");
        var mlxPipes = new java.util.LinkedHashMap<String, GpuComputePipeline[]>();   // suffix -> {fast, mma1, mma2}
        var slots = new ArrayList<BindingLayout.BufferBinding>();
        for (int i = 0; i < 8; i++) slots.add(new BindingLayout.BufferBinding(i, i == 4 ? Access.READ_WRITE : Access.READ, 4));
        var mlxLayout = new BindingLayout(slots, 0);
        for (var setting : settings.entrySet()) {
            byte[] src = (setting.getValue() + new String(mlxSource, java.nio.charset.StandardCharsets.UTF_8)).getBytes(java.nio.charset.StandardCharsets.UTF_8);
            var bundle = new KernelBundle("phase2a.reference.mlx-qmv" + setting.getKey().replace('/', '.'), "1",
                    Map.of(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, src)));
            mlxPipes.put(setting.getKey(), new GpuComputePipeline[] {
                    device.pipeline(new PipelineDescriptor(bundle, "mlx_qmv_fast", mlxLayout, new Dimensions(64, 1, 1), Map.of(), Set.of("FP32", "FP16"), Set.of())),
                    device.pipeline(new PipelineDescriptor(bundle, "mlx_qmv_mma_tm1", mlxLayout, new Dimensions(128, 1, 1), Map.of(), Set.of("FP32", "FP16"), Set.of())),
                    device.pipeline(new PipelineDescriptor(bundle, "mlx_qmv_mma_tm2", mlxLayout, new Dimensions(128, 1, 1), Map.of(), Set.of("FP32", "FP16"), Set.of()))});
        }
        var protoBundle = new KernelBundle("phase2a.prototype.gemv-q4k-mma", "2", Map.of(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, protoSource)));
        var protoLayout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ, 4),
                new BindingLayout.BufferBinding(1, Access.READ, 4), new BindingLayout.BufferBinding(2, Access.READ_WRITE, 4)), 16);
        var proto = new java.util.LinkedHashMap<String, GpuComputePipeline[]>();
        for (var v : List.of(new Variant("w4b16", 4, 16), new Variant("w8b16", 8, 16))) {
            String base = v.name().equals("w4b16") ? "gemv_q4k_mma" : "gemv_q4k_mma_" + v.name();
            var local = new Dimensions(32 * v.wk(), 1, 1);
            proto.put(v.name(), new GpuComputePipeline[] {
                    device.pipeline(new PipelineDescriptor(protoBundle, base + "_tm1", protoLayout, local, Map.of(), Set.of("FP32", "FP16"), Set.of())),
                    device.pipeline(new PipelineDescriptor(protoBundle, base + "_tm2", protoLayout, local, Map.of(), Set.of("FP32", "FP16"), Set.of()))});
        }
        var report = new StringBuilder("SKINNY-MMA MLX reference, cold, dependent dispatches: us per call | GB/s | x the arm's own 1 row | x today's 1 row | repeats\n");
        int[] ms = {1, 2, 4, 8, 16};
        boolean first = true;
        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16)) {
            for (var c : CASES) {
                int n = c.n(), k = c.k(), groups = k / 64;
                var r = new SplittableRandom(5454 ^ n ^ ((long) k << 20));
                // MLX affine 4-bit, group 64
                int[] wq = new int[n * k / 8];
                for (int i = 0; i < wq.length; i++) wq[i] = r.nextInt();
                short[] sc = new short[n * groups], bi = new short[n * groups];
                for (int i = 0; i < sc.length; i++) {
                    sc[i] = Float.floatToFloat16((float) (0.002 + 0.004 * r.nextDouble()));
                    bi[i] = Float.floatToFloat16((float) (-0.03 + 0.01 * r.nextGaussian()));
                }
                var wb = ByteBuffer.allocate(4 * wq.length).order(ByteOrder.LITTLE_ENDIAN);
                for (int v : wq) wb.putInt(v);
                byte[] wBytes = wb.array(), sBytes = QuantizedConformance.halfBytes(sc), bBytes = QuantizedConformance.halfBytes(bi);
                long mlxBytes = wBytes.length + sBytes.length + bBytes.length;
                // Q4_K for the prototype and today's SKINNY
                var w = new QuantizedMatrix(Format.Q4K, 256, n, k);
                float[] values = new float[n * k];
                for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextGaussian() * 0.02);
                byte[] packed = w.quantize(values);
                byte[] up = packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3);
                short[][] x = new short[16][k];
                for (short[] xr : x) for (int i = 0; i < xr.length; i++) xr[i] = Float.floatToFloat16((float) r.nextGaussian());
                byte[] ab = rows(x, IntStream.range(0, 16).toArray());
                int mlxCopies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, mlxBytes)), qCopies = (int) Math.max(1, Math.ceilDiv(COLD_BYTES, (long) w.bytes()));
                var mw = new ArrayList<GpuBuffer[]>();
                var qw = new ArrayList<GpuBuffer>();
                var ints = new java.util.HashMap<Integer, GpuBuffer>();
                try (var gx = buffer(ab.length); var gy = buffer(2L * 16 * n)) {
                    try (var e = device.encoder()) {
                        e.upload(gx, ab);
                        for (int i = 0; i < mlxCopies; i++) {
                            var set = new GpuBuffer[] {buffer(wBytes.length), buffer(sBytes.length), buffer(bBytes.length)};
                            e.upload(set[0], wBytes).upload(set[1], sBytes).upload(set[2], bBytes);
                            mw.add(set);
                        }
                        for (int i = 0; i < qCopies; i++) { var b = buffer(up.length); e.upload(b, up); qw.add(b); }
                        for (int v : new int[] {k, n, 1, 2, 4, 8, 16}) {
                            if (ints.containsKey(v)) continue;
                            var b = buffer(4);
                            e.upload(b, ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(v).array());
                            ints.put(v, b);
                        }
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    java.util.function.BiFunction<String, Integer, Consumer<GpuCommandEncoder>> arm = (name, m) -> {
                        int[] next = {0};
                        switch (name) {
                            case "mlx-fast", "mlx-mma", "mlx-fast/own", "mlx-mma/own", "mlx-fast/fastmath", "mlx-mma/fastmath" -> {
                                boolean isFast = name.startsWith("mlx-fast");
                                var mp = mlxPipes.get(name.contains("/") ? name.substring(name.indexOf('/')) : "");
                                var pipe = isFast ? mp[0] : (m <= 8 ? mp[1] : mp[2]);
                                var grid = isFast ? new Dimensions(m, n / 8, 1) : new Dimensions(n / 16, 1, 1);
                                return e -> {
                                    var set = mw.get(next[0]);
                                    e.dispatch(pipe, Map.of(0, set[0], 1, set[1], 2, set[2], 3, gx, 4, gy, 5, ints.get(k), 6, ints.get(n), 7, ints.get(m)), new byte[0], grid);
                                    next[0] = (next[0] + 1) % mw.size();
                                };
                            }
                            case "today" -> {
                                return e -> {
                                    QuantizedGemm.skinnyVariant = "";
                                    QuantizedGemm.rowsPerLoad = 0;
                                    g.encode(e, gx, w, qw.get(next[0]), gy, GemmF16.Shape.ofTransposedB(m, n, k, 1, 0));
                                    next[0] = (next[0] + 1) % qw.size();
                                };
                            }
                            default -> {
                                var pp = proto.get(name);
                                int bn = 16;
                                byte[] pr = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).putInt(m).putInt(n).putInt(k).putInt((int) w.parameterOffset()).array();
                                return e -> {
                                    e.dispatch(m <= 8 ? pp[0] : pp[1], Map.of(0, gx, 1, qw.get(next[0]), 2, gy), pr, new Dimensions(n / bn, 1, 1));
                                    next[0] = (next[0] + 1) % qw.size();
                                };
                            }
                        }
                    };
                    // correctness of both MLX kernels at 16 rows against FP64 of MLX's dequantization
                    for (String name : List.of("mlx-fast", "mlx-mma", "mlx-fast/own", "mlx-mma/own", "mlx-fast/fastmath", "mlx-mma/fastmath")) {
                        byte[] got;
                        try (var e = device.encoder()) {
                            e.fill(gy, 0x7e007e00);
                            arm.apply(name, 16).accept(e);
                            var read = e.download(gy);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                            got = read.bytes();
                        }
                        var hv = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
                        double worst = IntStream.range(0, 16 * n).parallel().mapToDouble(idx -> {
                            int row = idx / n, o = idx % n;
                            double sum = 0, mag = 0;
                            for (int kk = 0; kk < k; kk++) {
                                int q = (wq[(o * k + kk) / 8] >>> (4 * (kk % 8))) & 15;
                                int gi = o * groups + kk / 64;
                                double wv = q * (double) Float.float16ToFloat(sc[gi]) + Float.float16ToFloat(bi[gi]);
                                double t = Float.float16ToFloat(x[row][kk]) * wv;
                                sum += t; mag += Math.abs(t);
                            }
                            return Math.abs(Float.float16ToFloat(hv.getShort(2 * idx)) - sum) / (Math.abs(sum) * 0x1p-10 + 1e-5 * mag + 0x1p-24);
                        }).max().orElse(0);
                        assertTrue(worst <= 1, c + " " + name + ": outside the FP64 bound by " + worst);
                        report.append(String.format(Locale.ROOT, "%-8s %s: FP64 bound use %.3f%n", c.name(), name, worst));
                    }
                    var own = new java.util.HashMap<String, Double>();
                    double today1 = 0;
                    List<String> arms = List.of("mlx-fast", "mlx-fast/own", "mlx-fast/fastmath", "mlx-mma", "mlx-mma/own", "mlx-mma/fastmath", "w4b16", "w8b16", "today");
                    for (int m : ms) {
                        for (int pass = 0; pass < (first ? 2 : 1); pass++) {
                            for (String name : arms) {
                                var call = arm.apply(name, m);
                                int copies = name.startsWith("mlx") ? mw.size() : qw.size();
                                double est = probe(call);
                                List<Double> runs = new ArrayList<>();
                                do { runs.add(steady(call, est, copies)); }
                                while (runs.size() < 8 && (runs.size() < 2 || Math.abs(runs.get(runs.size() - 1) / runs.get(runs.size() - 2) - 1) > 0.01));
                                double us = runs.get(runs.size() - 1);
                                boolean discarded = first && pass == 0;
                                long bytes = name.startsWith("mlx") ? mlxBytes : w.bytes();
                                if (!discarded && m == 1) own.put(name, us);
                                if (!discarded && m == 1 && name.equals("today")) today1 = us;
                                report.append(String.format(Locale.ROOT, "%s%-8s %5d x %5d | m %2d | %-8s | %8.1f | %6.1f | %5.2f | %5.2f | %d%s%n",
                                        discarded ? "(discarded) " : "", c.name(), n, k, m, name, us, bytes / us / 1e3,
                                        own.containsKey(name) ? us / own.get(name) : 0, today1 > 0 ? us / today1 : 0,
                                        runs.size(), runs.size() == 8 ? " (unstable)" : ""));
                            }
                        }
                        first = false;
                    }
                } finally {
                    mw.forEach(set -> { for (var b : set) b.close(); });
                    qw.forEach(GpuBuffer::close);
                    ints.values().forEach(GpuBuffer::close);
                }
            }
        } finally {
            QuantizedGemm.skinnyVariant = "";
            QuantizedGemm.rowsPerLoad = 0;
            mlxPipes.values().forEach(a -> { for (var q : a) q.close(); });
            proto.values().forEach(a -> { a[0].close(); a[1].close(); });
        }
        System.out.println(report);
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

    /** Encoders of calls back to back (at least 0.3 s, whole cycles of the weight copies), mean per call; median of 3. */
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
