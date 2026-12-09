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
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.operands=FILE.goq [-Dphase2a.orders=SKINNY,TILED]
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
        var orders = Arrays.stream(System.getProperty("phase2a.orders", "SKINNY,TILED").split(","))
                .map(QuantizedGemm.Algorithm::valueOf).toList();
        Map<String, Map<QuantizedGemm.Algorithm, Errors>> classes = new LinkedHashMap<>();
        for (var g : groups) {
            var w = g.matrix();
            int n = w.rows(), k = w.cols(), m = g.rows().length;
            double[][] exact = new double[m][n], scale = new double[m][n];
            exactProducts(w, g.packed(), g.rows(), exact, scale);
            String shapeClass = "k=" + k;
            for (var order : orders) {
                float[][] got = run(order, w, g.packed(), g.rows());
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
                + "`. Errors are in units of u·Σ|a||w|. The ratios are against TILED, the single sequential chain.\n\n"
                + "| Shape class / weight | Order | Mean | p99 | Max | Mean / chain | Max / chain |\n|---|---|---:|---:|---:|---:|---:|\n");
        for (var entry : classes.entrySet()) {
            Map<QuantizedGemm.Algorithm, double[]> stats = new LinkedHashMap<>();
            for (var oe : entry.getValue().entrySet()) {
                double[] all = oe.getValue().sorted();
                double mean = Arrays.stream(all).average().orElse(0);
                stats.put(oe.getKey(), new double[] {mean, all[(int) Math.min(all.length - 1, Math.floor(0.99 * all.length))], all[all.length - 1]});
            }
            double[] chain = stats.get(QuantizedGemm.Algorithm.TILED);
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
