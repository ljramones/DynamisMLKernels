package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2a instrument (W0): row invariance across the 16-row width, on the engine's own shapes. Row i of an m-row pass
 * (m = 1..16) must be byte-equal to computing row i alone. This holds for the quantized projections, with both of the
 * engine's factories and the packed down kernel's residual epilogue, and for decode attention in verify form (m query
 * rows at consecutive positions).
 * <p>
 * The probe prints a map of every case, then fails while any row differs. It runs only on request:
 * {@code -Dcompute.metal.required=true -Dphase2a.invariance=true -Dtest=RowInvarianceProbe}. Before Phase 2a it is
 * expected to fail. Contract v2 (C2.2 and C2.4) turns it green, and it then joins the default suite.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.invariance", matches = "true")
class RowInvarianceProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int MAX_ROWS = 16;
    GpuDevice device;
    final List<String> failures = new ArrayList<>();

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(bytes, 16), EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE,
                BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    static byte[] halves(SplittableRandom random, int count) {
        var b = ByteBuffer.allocate(2 * count).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < count; i++) b.putShort(Float.floatToFloat16((float) (random.nextDouble() * 2 - 1)));
        return b.array();
    }

    /** A K-quantized n x k matrix: 16 random rows quantized once and tiled, so the 128,256-row head stays small to build. */
    static byte[] tiledWeights(QuantizedMatrix w, SplittableRandom random) {
        var pattern = new QuantizedMatrix(w.format(), w.block(), MAX_ROWS, w.cols());
        float[] values = new float[MAX_ROWS * w.cols()];
        for (int i = 0; i < values.length; i++) values[i] = (float) (random.nextDouble() * 2 - 1);
        byte[] rows = pattern.quantize(values);
        int rowBytes = rows.length / MAX_ROWS;
        byte[] out = new byte[Math.multiplyExact(rowBytes, w.rows())];
        for (int r = 0; r < w.rows(); r++) System.arraycopy(rows, (r % MAX_ROWS) * rowBytes, out, r * rowBytes, rowBytes);
        return out;
    }

    // ------------------------------------------------------------------------------------------------ projections

    record Projection(String name, int n, int k) { }
    static final List<Projection> PROJECTIONS = List.of(new Projection("kv", 1024, 4096), new Projection("q/o", 4096, 4096),
            new Projection("up/gate", 14336, 4096), new Projection("down", 4096, 14336), new Projection("head", 128256, 4096));

    @Test void projectionsAreRowInvariant() {
        var random = new SplittableRandom(2026_12_09L);
        for (var format : new Format[] {Format.Q4K, Format.Q6K}) {
            for (var p : PROJECTIONS) {
                var w = new QuantizedMatrix(format, 256, p.n(), p.k());
                byte[] packed = tiledWeights(w, random);
                byte[] a = halves(random, MAX_ROWS * p.k());
                boolean head = p.name().equals("head");
                // The engine's factories: fixed dispatches with FP16 out for the layers, an ordinary FP32-out GEMM for the head.
                try (var fixed = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
                     var ordinary = QuantizedGemm.create(device, GemmF16.Input.FP16, head ? Precision.FP32 : Precision.FP16)) {
                    for (var gemm : head ? List.of(ordinary) : List.of(fixed, ordinary)) {
                        String factory = gemm == fixed ? "fixed-dispatch" : "ordinary";
                        compareRows(gemm, w, packed, a, p, format + " " + p.name() + " " + factory, GemmF16.Epilogue.NONE, head ? 4 : 2);
                        if (p.name().equals("down") && gemm == fixed)   // the packed down kernel needs the residual epilogue
                            compareRows(gemm, w, packed, a, p, format + " down+residual " + factory, GemmF16.Epilogue.NONE.withResidual(), 2);
                    }
                }
            }
        }
        report("projections");
    }

    void compareRows(QuantizedGemm gemm, QuantizedMatrix w, byte[] packed, byte[] a, Projection p, String what,
                     GemmF16.Epilogue epilogue, int outBytes) {
        long rowOut = (long) p.n() * outBytes;
        byte[] residual = epilogue.residual() ? halves(new SplittableRandom(7), MAX_ROWS * p.n()) : null;
        byte[][] single = new byte[MAX_ROWS][];
        String[] singleAlg = new String[MAX_ROWS];
        try (var gw = buffer(packed.length); var ga = buffer(a.length); var gc = buffer(rowOut * MAX_ROWS);
             var gr = buffer(residual == null ? 16 : residual.length)) {
            try (var e = device.encoder()) {
                e.upload(gw, packed).upload(ga, a);
                if (residual != null) e.upload(gr, residual);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            for (int i = 0; i < MAX_ROWS; i++) {
                var shape = GemmF16.Shape.ofTransposedB(1, p.n(), p.k(), 1, 0);
                singleAlg[i] = gemm.algorithm(shape, w).toString();
                try (var ai = ga.slice(2L * i * p.k(), 2L * p.k()); var ri = residual == null ? null : gr.slice(2L * i * p.n(), 2L * p.n())) {
                    single[i] = run(gemm, ai, w, gw, gc, shape, epilogue, ri, rowOut);
                }
            }
            StringBuilder line = new StringBuilder(what + ":");
            for (int m = 1; m <= MAX_ROWS; m++) {
                var shape = GemmF16.Shape.ofTransposedB(m, p.n(), p.k(), 1, 0);
                byte[] all = run(gemm, ga, w, gw, gc, shape, epilogue, residual == null ? null : gr, rowOut * m);
                int differ = 0;
                for (int i = 0; i < m; i++)
                    if (!Arrays.equals(all, (int) (i * rowOut), (int) ((i + 1) * rowOut), single[i], 0, (int) rowOut)) differ++;
                line.append(String.format(" m%d=%s%s", m, gemm.algorithm(shape, w), differ == 0 ? "" : "!" + differ));
                if (differ > 0) failures.add(what + " m=" + m + " (" + gemm.algorithm(shape, w) + " vs single " + singleAlg[0] + "): " + differ + " of " + m + " rows differ");
            }
            System.out.println(line);
        }
    }

    byte[] run(QuantizedGemm gemm, GpuBuffer a, QuantizedMatrix w, GpuBuffer gw, GpuBuffer gc, GemmF16.Shape shape,
               GemmF16.Epilogue epilogue, GpuBuffer residual, long outBytes) {
        try (var e = device.encoder(); var c = gc.slice(0, outBytes)) {
            gemm.encode(e, a, w, gw, c, shape, epilogue, null, null, epilogue.residual() ? residual : null);
            var read = e.download(c);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return read.bytes();
        }
    }

    // ------------------------------------------------------------------------------------------------ attention

    static final int H = 32, KV = 8, HD = 128, PAGE = 64;

    /**
     * Verify form: m query rows at positions start..start+m-1 of one sequence (causal), head-major [H][m][HD], as the
     * engine passes them. Row r against the same row decoded alone at its position.
     */
    @Test void decodeAttentionIsRowInvariant() {
        var random = new SplittableRandom(2026_12_10L);
        try (var attention = AttentionF16.create(device, Precision.FP16)) {
            for (int start : new int[] {495, 4079, 4096, 8192, 32752}) {
                int tokens = start + MAX_ROWS;
                var config = new PagedKvCache.Config(1, KV, HD, PAGE, Math.ceilDiv(tokens, PAGE));
                byte[] kv = halves(random, tokens * KV * HD);
                byte[] q = halves(random, H * MAX_ROWS * HD);           // token-major [MAX_ROWS][H][HD]
                try (var cache = PagedKvCache.create(device, config); var seq = cache.newSequence();
                     var gk = buffer(kv.length); var gq = buffer(q.length); var gqh = buffer(q.length); var go = buffer(q.length)) {
                    try (var e = device.encoder()) {
                        e.upload(gk, kv).upload(gq, q);
                        cache.reserve(e, seq, tokens);
                        cache.write(e, 0, seq, 0, gk, gk, tokens, HD, KV * HD);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    }
                    float scale = (float) (1 / Math.sqrt(HD));
                    long rowBytes = 2L * H * HD;
                    byte[][] single = new byte[MAX_ROWS][];
                    String[] singleKernel = new String[MAX_ROWS];
                    for (int r = 0; r < MAX_ROWS; r++) {
                        var shape = new AttentionF16.Shape(H, 1, start + r + 1, HD, scale, true, KV, start + r + 1);
                        singleKernel[r] = attention.fusedKernel(shape);
                        try (var qr = gq.slice(r * rowBytes, rowBytes)) {
                            single[r] = runAttention(attention, qr, cache, seq, go, shape, rowBytes, start + r + 1, tokens);
                        }
                    }
                    StringBuilder line = new StringBuilder("attention start=" + start + " single=" + singleKernel[0] + ":");
                    for (int m = 2; m <= MAX_ROWS; m++) {
                        byte[] headMajor = toHeadMajor(q, m);
                        try (var e = device.encoder(); var src = gqh.slice(0, headMajor.length)) {
                            e.upload(src, headMajor);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        }
                        var shape = new AttentionF16.Shape(H, m, start + m, HD, scale, true, KV, start + m);
                        byte[] out;
                        try (var qm = gqh.slice(0, 2L * H * m * HD)) {
                            out = runAttention(attention, qm, cache, seq, go, shape, 2L * H * m * HD, start + m, tokens);
                        }
                        int differ = 0;
                        for (int r = 0; r < m; r++) {
                            byte[] row = fromHeadMajor(out, m, r);
                            if (!Arrays.equals(row, single[r])) differ++;
                        }
                        line.append(String.format(" m%d=%s%s", m, attention.fusedKernel(shape), differ == 0 ? "" : "!" + differ));
                        if (differ > 0) failures.add("attention start=" + start + " m=" + m + " (" + attention.fusedKernel(shape) + " vs single "
                                + singleKernel[0] + "): " + differ + " of " + m + " rows differ");
                    }
                    System.out.println(line);
                }
            }
        }
        report("decode attention");
    }

    /** The cache holds {@code tokens} keys; attention over the first {@code keys} of them (truncated view). */
    byte[] runAttention(AttentionF16 attention, GpuBuffer q, PagedKvCache cache, PagedKvCache.Sequence seq, GpuBuffer go,
                        AttentionF16.Shape shape, long outBytes, int keys, int tokens) {
        try (var view = cache.fork(seq)) {
            cache.truncate(view, keys);
            try (var e = device.encoder(); var o = go.slice(0, outBytes)) {
                attention.encode(e, q, cache, 0, view, o, shape);
                var read = e.download(o);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                return read.bytes();
            }
        }
    }

    /** Token-major [m][H][HD] rows 0..m-1 of q to head-major [H][m][HD]. */
    static byte[] toHeadMajor(byte[] tokenMajor, int m) {
        byte[] out = new byte[2 * H * m * HD];
        for (int r = 0; r < m; r++)
            for (int h = 0; h < H; h++)
                System.arraycopy(tokenMajor, 2 * ((r * H + h) * HD), out, 2 * ((h * m + r) * HD), 2 * HD);
        return out;
    }

    /** Row r of a head-major [H][m][HD] output, as token-major [H][HD]. */
    static byte[] fromHeadMajor(byte[] headMajor, int m, int r) {
        byte[] out = new byte[2 * H * HD];
        for (int h = 0; h < H; h++) System.arraycopy(headMajor, 2 * ((h * m + r) * HD), out, 2 * h * HD, 2 * HD);
        return out;
    }

    void report(String what) {
        System.out.println(what + ": " + failures.size() + " failing cases");
        failures.forEach(f -> System.out.println("  " + f));
        assertEquals(List.of(), failures, what + " are not row-invariant");
    }
}
