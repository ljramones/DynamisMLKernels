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
 * SKINNY order: the probe requires it to match the device's SKINNY bit for bit, which validates the emulation.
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
        var orders = Arrays.stream(System.getProperty("phase2a.orders", "SKINNY,TILED,EMU_L32,EMU_L16,EMU_L8,EMU_L16P,EMU_L8P").split(",")).toList();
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
                if (order.equals("EMU_L32") && skinny != null)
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
                + "Emulated L32 against device SKINNY: " + emulationMismatches + " differing outputs.\n\n"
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
        org.junit.jupiter.api.Assertions.assertEquals(0, emulationMismatches, "the L32 emulation must equal device SKINNY bit for bit");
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
