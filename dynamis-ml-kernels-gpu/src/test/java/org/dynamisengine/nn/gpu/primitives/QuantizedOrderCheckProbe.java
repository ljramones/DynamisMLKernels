package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.channels.FileChannel;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.IntStream;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a instrument (W0): the per-operation order check for quantized GEMVs (contract v2, C2.1). For every weight of
 * a GOQ1 operand set, captured from the engine by ExpressoInference's CaptureProjectionOperands, each requested order
 * runs on the device at FP32 output, and each output is scored against the exact product of the same FP16 activations
 * and quantized weights. The exact product is Σ a (D code − M) in FP64, from the codes and the exact FP32 sub-block
 * parameters.
 * <p>
 * Errors are in units of u·Σ|a||w| (u = 2^-24). Per shape class (k = 4096: q, k, v, o, up/gate, vocab head; k = 14336:
 * down) the probe reports mean, p99 and max, and each order's mean and max relative to TILED. TILED is the single
 * sequential chain: each 32-element unit in order, then the units in order. The C2.1 admission rule takes a candidate
 * if both ratios are ≤ 0.5 for every shape class.
 * <p>
 * Candidate orders that have no kernel yet are emulated exactly on the CPU in FP32 ({@code EMU_L<lanes>[P]}). Units are
 * dealt to L lanes (unit u to lane u % L), each lane adds its units' terms in order, and the lanes combine in a fixed
 * tree. Within a unit, s is either one k-ordered fma chain or, with {@code P}, 4 partials of 8 elements combined as
 * (p0 + p1) + (p2 + p3); Q6K's two 16-element halves each take (p0 + p1) and (p2 + p3). {@code EMU_L32} is today's
 * v1 SKINNY order; it matched v1's device SKINNY in every output (2026-12-09), which validated the emulation.
 * {@code EMU_L16} is contract v2's C2.1 order (16 accumulators).
 * <p>
 * {@link #kernelsEqualContractOrder} checks every C2.1 kernel against {@code EMU_L16} bit for bit on the same operands,
 * in every thread mapping (16 threads per output; 8 with two accumulators each; 32, paired): SKINNY at FP32 output for m = 16,
 * 4 and 1; the fixed packed K/V and down kernels at FP16 output; the fused up/gate kernel against the separate SKINNY
 * up and SwiGLU gate it replaces.
 * <p>
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.operands=FILE.goq [-Dphase2a.orders=SKINNY,TILED,EMU_L32,...]
 * -Dtest=QuantizedOrderCheckProbe}. The report goes to {@code target/order-check/report.md}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.operands", matches = ".+")
class QuantizedOrderCheckProbe {
    static final Duration WAIT = Duration.ofSeconds(300);
    static final double U = 0x1p-24;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    record Group(String name, QuantizedMatrix matrix, byte[] packed, short[][] rows) { }

    /** Per order and shape class: every output's error in units of u·Σ|a||w|. */
    static final class Errors {
        final List<double[]> chunks = new ArrayList<>();
        double[] sorted() {
            int n = chunks.stream().mapToInt(c -> c.length).sum();
            double[] all = new double[n];
            int at = 0;
            for (double[] c : chunks) { System.arraycopy(c, 0, all, at, c.length); at += c.length; }
            Arrays.sort(all);
            return all;
        }
    }

    @Test void ordersAgainstExactProducts() throws IOException {
        var groups = read(Path.of(System.getProperty("phase2a.operands")));
        var orders = Arrays.stream(System.getProperty("phase2a.orders", "SKINNY,TILED,EMU_L16").split(",")).toList();
        Map<String, Map<String, Errors>> classes = new LinkedHashMap<>();
        long emulationMismatches = 0;
        for (var g : groups) {
            var w = g.matrix();
            int n = w.rows(), k = w.cols(), m = g.rows().length;
            double[][] exact = new double[m][n], scale = new double[m][n];
            exactProducts(w, g.packed(), g.rows(), exact, scale);
            String shapeClass = "k=" + k;
            float[][] skinny = null;
            for (var order : orders) {
                float[][] got = order.startsWith("EMU_L")
                        ? emulate(w, g.packed(), g.rows(), Integer.parseInt(order.substring(5).replace("P", "")), order.endsWith("P"))
                        : run(QuantizedGemm.Algorithm.valueOf(order), w, g.packed(), g.rows());
                if (order.equals("SKINNY")) skinny = got;
                if (order.equals("EMU_L16") && skinny != null)
                    for (int i = 0; i < m; i++) for (int j = 0; j < n; j++)
                        if (Float.floatToRawIntBits(got[i][j]) != Float.floatToRawIntBits(skinny[i][j])) emulationMismatches++;
                double[] errors = new double[m * n];
                for (int i = 0; i < m; i++)
                    for (int j = 0; j < n; j++)
                        errors[i * n + j] = scale[i][j] == 0 ? 0 : Math.abs(got[i][j] - exact[i][j]) / (U * scale[i][j]);
                classes.computeIfAbsent(shapeClass, c -> new LinkedHashMap<>()).computeIfAbsent(order, o -> new Errors()).chunks.add(errors);
                classes.computeIfAbsent(g.name(), c -> new LinkedHashMap<>()).computeIfAbsent(order, o -> new Errors()).chunks.add(errors);
            }
            System.out.println("scored " + g.name() + " " + w.format() + " " + n + "x" + k + " x" + m);
        }
        var report = new StringBuilder("# Quantized GEMV order check\n\nOperands: `" + Path.of(System.getProperty("phase2a.operands")).getFileName()
                + "`. Errors are in units of u·Σ|a||w|. The ratios are against TILED, the single sequential chain. "
                + "Emulated L16 (contract v2 C2.1) against device SKINNY: " + emulationMismatches + " differing outputs.\n\n"
                + "| Shape class / weight | Order | Mean | p99 | Max | Mean / chain | Max / chain |\n|---|---|---:|---:|---:|---:|---:|\n");
        for (var entry : classes.entrySet()) {
            Map<String, double[]> stats = new LinkedHashMap<>();
            for (var oe : entry.getValue().entrySet()) {
                double[] all = oe.getValue().sorted();
                double mean = Arrays.stream(all).average().orElse(0);
                stats.put(oe.getKey(), new double[] {mean, all[(int) Math.min(all.length - 1, Math.floor(0.99 * all.length))], all[all.length - 1]});
            }
            double[] chain = stats.get("TILED");
            for (var se : stats.entrySet()) {
                double[] s = se.getValue();
                report.append(String.format("| %s | %s | %.3f | %.2f | %.2f | %s | %s |%n", entry.getKey(), se.getKey(), s[0], s[1], s[2],
                        chain == null ? "—" : String.format("%.3f", s[0] / chain[0]), chain == null ? "—" : String.format("%.3f", s[2] / chain[2])));
            }
        }
        Path out = Path.of("target/order-check");
        Files.createDirectories(out);
        Files.writeString(out.resolve("report.md"), report);
        System.out.println(report);
        if (orders.contains("SKINNY") && orders.contains("EMU_L16"))
            org.junit.jupiter.api.Assertions.assertEquals(0, emulationMismatches, "device SKINNY must equal the EMU_L16 order bit for bit");
    }

    /** Every C2.1 kernel, in every thread mapping, equals EMU_L16 bit for bit on the captured operands. */
    @Test void kernelsEqualContractOrder() throws IOException {
        var groups = read(Path.of(System.getProperty("phase2a.operands")));
        var report = new StringBuilder("# C2.1 kernels against EMU_L16\n\n| Weight | Kernel | Threads per output | Outputs | Differing |\n|---|---|---:|---:|---:|\n");
        long differing = 0;
        int saved = QuantizedGemm.skinnyThreads, savedPacked = QuantizedGemm.packedThreads, savedFused = QuantizedGemm.fusedThreads;
        boolean savedPipe = QuantizedGemm.pairedPipelined;
        try {
            Map<String, float[][]> emulated = new LinkedHashMap<>();
            for (var g : groups) emulated.put(g.name(), emulate(g.matrix(), g.packed(), g.rows(), 16, false));
            // 16, 8, 32 (paired), and 33 standing for 32 paired with the pipelined shuffle
            for (int mapping : new int[] {16, 8, 32, 33}) {
                int threads = Math.min(mapping, 32);
                QuantizedGemm.pairedPipelined = mapping == 33;
                QuantizedGemm.skinnyThreads = threads;
                QuantizedGemm.packedThreads = threads;
                QuantizedGemm.fusedThreads = threads;
                for (var g : groups) {
                    var w = g.matrix();
                    float[][] want = emulated.get(g.name());
                    int m = g.rows().length, n = w.rows();
                    // SKINNY at FP32 output: all rows (QROWS 16), the first 4 (QROWS 4), and each row alone (QROWS 1)
                    long bad = differing(run(QuantizedGemm.Algorithm.SKINNY, w, g.packed(), g.rows()), want, 0);
                    bad += differing(run(QuantizedGemm.Algorithm.SKINNY, w, g.packed(), Arrays.copyOf(g.rows(), 4)), want, 0);
                    for (int i = 0; i < m; i++)
                        bad += differing(run(QuantizedGemm.Algorithm.SKINNY, w, g.packed(), new short[][] {g.rows()[i]}), want, i);
                    report.append(String.format("| %s | SKINNY m = %d, 4, 1 | %s | %d | %d |%n", g.name(), m, label(mapping), (long) (m + 4 + m) * n, bad));
                    differing += bad;
                    boolean kv = n == 1024 && w.cols() == 4096, down = n == 4096 && w.cols() == 14336;
                    if (kv || down) {
                        long packedBad = 0;
                        for (int i = 0; i < m; i++) {
                            short[] got = runPacked(w, g.packed(), g.rows()[i], down);
                            for (int j = 0; j < n; j++)
                                if (got[j] != Float.floatToFloat16(want[i][j] + 0f)) packedBad++;
                        }
                        report.append(String.format("| %s | packed %s | %s | %d | %d |%n", g.name(), kv ? "K/V" : "down", label(mapping), (long) m * n, packedBad));
                        differing += packedBad;
                    }
                    if (g.name().endsWith("ffn_up.weight")) {
                        var gate = groups.stream().filter(o -> o.name().equals(g.name().replace("ffn_up", "ffn_gate"))).findFirst().orElseThrow();
                        long fusedBad = 0;
                        for (int i = 0; i < m; i++) {
                            if (!Arrays.equals(g.rows()[i], gate.rows()[i])) throw new IllegalStateException("up and gate inputs differ at row " + i);
                            short[][] got = runFused(w, g.packed(), gate.packed(), g.rows()[i]);
                            for (int j = 0; j < n; j++) {
                                if (got[0][j] != Float.floatToFloat16(want[i][j])) fusedBad++;   // the separate up, FP16
                                if (got[1][j] != got[2][j]) fusedBad++;                            // fused against up + SwiGLU gate
                            }
                        }
                        report.append(String.format("| %s + gate | fused up/gate | %s | %d | %d |%n", g.name(), label(mapping), 2L * m * n, fusedBad));
                        differing += fusedBad;
                    }
                }
                System.out.println("mapping " + label(mapping) + ": " + differing + " differing so far");
            }
        } finally {
            QuantizedGemm.skinnyThreads = saved;
            QuantizedGemm.packedThreads = savedPacked;
            QuantizedGemm.fusedThreads = savedFused;
            QuantizedGemm.pairedPipelined = savedPipe;
        }
        report.append("\nTotal differing: ").append(differing).append('\n');
        Path out = Path.of("target/order-check");
        Files.createDirectories(out);
        Files.writeString(out.resolve("kernels-v2.md"), report);
        System.out.println(report);
        org.junit.jupiter.api.Assertions.assertEquals(0, differing, "every C2.1 kernel must equal EMU_L16 bit for bit");
    }

    static String label(int mapping) { return mapping == 33 ? "32 paired, pipelined" : mapping == 32 ? "32 paired" : mapping + " x " + 16 / mapping; }

    static long differing(float[][] got, float[][] want, int firstRow) {
        long bad = 0;
        for (int i = 0; i < got.length; i++)
            for (int j = 0; j < got[i].length; j++)
                if (Float.floatToRawIntBits(got[i][j]) != Float.floatToRawIntBits(want[firstRow + i][j])) bad++;
        return bad;
    }

    /** The fixed packed K/V or down kernel on one row (down with a zero residual), FP16 output; checks it was routed there. */
    short[] runPacked(QuantizedMatrix w, byte[] packed, short[] row, boolean down) {
        int n = w.rows(), k = w.cols();
        var shape = GemmF16.Shape.ofTransposedB(1, n, k, 1, 0);
        try (var gemm = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
             var gw = buffer(packed.length); var ga = buffer(2L * k); var gc = buffer(2L * n); var gr = buffer(2L * n); var e = device.encoder()) {
            e.profile().upload(gw, packed).upload(ga, halfBytes(row)).fill(gr, 0);
            if (down) gemm.encode(e, ga, w, gw, gc, shape, GemmF16.Epilogue.NONE.withResidual(), null, null, gr);
            else gemm.encode(e, ga, w, gw, gc, shape);
            var read = e.download(gc);
            try (var s = device.queue().submit(e)) {
                assertTrue(s.await(WAIT));
                String label = s.dispatchTimings().getFirst().label();
                if (!label.startsWith("qgemm.skinny.q")) throw new IllegalStateException("not routed to a packed kernel: " + label);
            }
            short[] out = new short[n];
            ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out);
            return out;
        }
    }

    /** {separate SKINNY up (FP16), separate SKINNY gate with the SwiGLU epilogue on that up, fused up/gate}, one row. */
    short[][] runFused(QuantizedMatrix w, byte[] up, byte[] gate, short[] row) {
        int n = w.rows(), k = w.cols();
        var shape = GemmF16.Shape.ofTransposedB(1, n, k, 1, 0);
        try (var gemm = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP16);
             var ga = buffer(2L * k); var uw = buffer(up.length); var gw = buffer(gate.length);
             var gu = buffer(2L * n); var separate = buffer(2L * n); var fused = buffer(2L * n); var e = device.encoder()) {
            e.upload(ga, halfBytes(row)).upload(uw, up).upload(gw, gate);
            gemm.encode(e, ga, w, uw, gu, shape);
            gemm.encode(e, ga, w, gw, separate, shape, GemmF16.Epilogue.swiGlu(), null, gu, null);
            gemm.encodeFusedQ4kUpGate(e, ga, w, uw, w, gw, fused);
            var reads = List.of(e.download(gu), e.download(separate), e.download(fused));
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            short[][] out = new short[3][n];
            for (int t = 0; t < 3; t++) ByteBuffer.wrap(reads.get(t).bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out[t]);
            return out;
        }
    }

    static byte[] halfBytes(short[] values) {
        var b = ByteBuffer.allocate(2 * values.length).order(ByteOrder.LITTLE_ENDIAN);
        for (short v : values) b.putShort(v);
        return b.array();
    }

    /** FP32 emulation of an L-lane quantized GEMV order (see the class comment); rows x n outputs. */
    static float[][] emulate(QuantizedMatrix w, byte[] packed, short[][] rows, int lanes, boolean pairwise) {
        int n = w.rows(), k = w.cols(), m = rows.length, units = k / 32;
        var format = w.format();
        if (format != Format.Q4K && format != Format.Q6K) throw new IllegalArgumentException("emulation covers Q4K and Q6K: " + format);
        float[][] a = new float[m][k];
        for (int i = 0; i < m; i++) for (int q = 0; q < k; q++) a[i][q] = Float.float16ToFloat(rows[i][q]);
        float[][] out = new float[m][n];
        IntStream.range(0, n).parallel().forEach(j -> {
            float[] codes = new float[k];
            for (int q = 0; q < k; q++) codes[q] = w.code(packed, j, q);
            float[] d0 = new float[units], d1 = new float[units];
            for (int u = 0; u < units; u++) {
                float[] first = w.subBlockScale(packed, j, u * 32);
                if (format == Format.Q6K) { d0[u] = first[0]; d1[u] = w.subBlockScale(packed, j, u * 32 + 16)[0]; }
                else { d0[u] = first[0]; d1[u] = first[1]; }
            }
            float[] acc = new float[lanes];
            for (int i = 0; i < m; i++) {
                Arrays.fill(acc, 0f);
                float[] ai = a[i];
                for (int u = 0; u < units; u++) {
                    int base = u * 32;
                    float term;
                    if (format == Format.Q6K) {
                        float s = sum(ai, codes, base, 16, pairwise), s2 = sum(ai, codes, base + 16, 16, pairwise);
                        float t0 = d0[u] * s, t1 = d1[u] * s2;
                        acc[u % lanes] = (acc[u % lanes] + t0) + t1;
                        continue;
                    }
                    float s = sum(ai, codes, base, 32, pairwise), sumA = sumA(ai, base, pairwise);
                    float ds = d0[u] * s, ms = d1[u] * sumA;
                    term = ds - ms;
                    acc[u % lanes] = acc[u % lanes] + term;
                }
                for (int width = lanes / 2; width > 0; width /= 2)
                    for (int t = 0; t < width; t++) acc[t] = acc[t] + acc[t + width];
                out[i][j] = acc[0];
            }
        });
        return out;
    }

    /** Σ a q over [base, base + len): one fma chain, or partials of 8 combined pairwise in a fixed tree. */
    static float sum(float[] a, float[] q, int base, int len, boolean pairwise) {
        if (!pairwise) {
            float s = 0f;
            for (int t = base; t < base + len; t++) s = Math.fma(a[t], q[t], s);
            return s;
        }
        float[] part = new float[len / 8];
        for (int p = 0; p < part.length; p++) {
            float s = 0f;
            for (int t = base + 8 * p; t < base + 8 * p + 8; t++) s = Math.fma(a[t], q[t], s);
            part[p] = s;
        }
        return part.length == 2 ? part[0] + part[1] : (part[0] + part[1]) + (part[2] + part[3]);
    }

    /** Σ a over a 32-element unit: in order, or (as {@link #sum}) partials of 8 combined pairwise. */
    static float sumA(float[] a, int base, boolean pairwise) {
        if (!pairwise) {
            float s = 0f;
            for (int t = base; t < base + 32; t++) s = s + a[t];
            return s;
        }
        float[] part = new float[4];
        for (int p = 0; p < 4; p++) {
            float s = 0f;
            for (int t = base + 8 * p; t < base + 8 * p + 8; t++) s = s + a[t];
            part[p] = s;
        }
        return (part[0] + part[1]) + (part[2] + part[3]);
    }

    /** Σ a (D code − M) and Σ |a (D code − M)| in FP64, per row of activations and output column. */
    static void exactProducts(QuantizedMatrix w, byte[] packed, short[][] rows, double[][] exact, double[][] scale) {
        int k = w.cols(), m = rows.length;
        double[][] a = new double[m][k];
        for (int i = 0; i < m; i++) for (int q = 0; q < k; q++) a[i][q] = Float.float16ToFloat(rows[i][q]);
        int sub = w.format().kQuant() ? w.format().subBlock() : w.block();
        IntStream.range(0, w.rows()).parallel().forEach(j -> {
            double[] col = new double[k];
            for (int q0 = 0; q0 < k; q0 += sub) {
                double d, mn;
                if (w.format().kQuant()) {
                    float[] dm = w.subBlockScale(packed, j, q0);
                    d = dm[0]; mn = dm[1];
                } else {
                    d = w.parameter(packed, j, q0 / w.block(), 0);
                    mn = w.format() == Format.Q4M ? w.parameter(packed, j, q0 / w.block(), 1) : 0;
                }
                for (int q = q0; q < q0 + sub; q++) col[q] = d * w.code(packed, j, q) - mn;
            }
            for (int i = 0; i < m; i++) {
                double s = 0, abs = 0;
                for (int q = 0; q < k; q++) { double t = a[i][q] * col[q]; s += t; abs += Math.abs(t); }
                exact[i][j] = s;
                scale[i][j] = abs;
            }
        });
    }

    float[][] run(QuantizedGemm.Algorithm order, QuantizedMatrix w, byte[] packed, short[][] rows) {
        int m = rows.length, n = w.rows(), k = w.cols();
        var a = ByteBuffer.allocate(2 * m * k).order(ByteOrder.LITTLE_ENDIAN);
        for (short[] r : rows) for (short h : r) a.putShort(h);
        float[][] out = new float[m][n];
        try (var gemm = QuantizedGemm.create(device, order, GemmF16.Input.FP16, Precision.FP32);
             var gw = buffer(packed.length); var ga = buffer(a.capacity()); var gc = buffer(4L * m * n); var e = device.encoder()) {
            e.upload(gw, packed).upload(ga, a.array());
            gemm.encode(e, ga, w, gw, gc, GemmF16.Shape.ofTransposedB(m, n, k, 1, 0));
            var read = e.download(gc);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            var f = ByteBuffer.wrap(read.bytes()).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer();
            for (int i = 0; i < m; i++) f.get(out[i]);
        }
        return out;
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE,
                BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    static List<Group> read(Path path) throws IOException {
        try (var channel = FileChannel.open(path, StandardOpenOption.READ)) {
            var buf = channel.map(FileChannel.MapMode.READ_ONLY, 0, channel.size()).order(ByteOrder.LITTLE_ENDIAN);
            byte[] magic = new byte[4];
            buf.get(magic);
            if (!new String(magic, StandardCharsets.US_ASCII).equals("GOQ1")) throw new IOException("not a GOQ1 operand set");
            var groups = new ArrayList<Group>();
            for (int g = buf.getInt(); g > 0; g--) {
                String name = string(buf), format = string(buf);
                int block = buf.getInt(), rows = buf.getInt(), cols = buf.getInt();
                byte[] packed = new byte[Math.toIntExact(buf.getLong())];
                buf.get(packed);
                var matrix = new QuantizedMatrix(Format.valueOf(format), block, rows, cols);
                short[][] activations = new short[buf.getInt()][cols];
                for (short[] r : activations) {
                    buf.asShortBuffer().get(r);
                    buf.position(buf.position() + 2 * cols);
                }
                groups.add(new Group(name, matrix, packed, activations));
            }
            return groups;
        }
    }

    static String string(ByteBuffer buf) {
        byte[] b = new byte[buf.getInt()];
        buf.get(b);
        return new String(b, StandardCharsets.UTF_8);
    }
}
