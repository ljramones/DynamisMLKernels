package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.kernels.Reduce;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.StridedView;
import org.junit.jupiter.api.*;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.SplittableRandom;
import static org.junit.jupiter.api.Assertions.*;

/** The inference kernels (1.10.0) on a real device: norms, RoPE, embedding, sampling, activations, log-sum-exp. */
abstract class InferenceConformance {
    protected abstract GpuProvider provider();
    protected GpuDevice device;
    static final Duration WAIT = Duration.ofSeconds(60);

    @BeforeEach void open() { device = provider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L), EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE,
                BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** The bytes of {@code v} as {@code p} (FP16 rounded), padded to whole words. */
    static byte[] encode(float[] v, Precision p) {
        int n = p == Precision.FP16 ? v.length + (v.length & 1) : v.length;
        var b = ByteBuffer.allocate(p.bytes() * n).order(ByteOrder.LITTLE_ENDIAN);
        for (float f : v) { if (p == Precision.FP16) b.putShort(Float.floatToFloat16(f)); else b.putFloat(f); }
        return b.array();
    }
    static float[] decode(byte[] bytes, Precision p, int count) {
        var b = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN);
        float[] out = new float[count];
        for (int i = 0; i < count; i++) out[i] = p == Precision.FP16 ? Float.float16ToFloat(b.getShort(2 * i)) : b.getFloat(4 * i);
        return out;
    }
    static byte[] ints(int[] v) { var b = ByteBuffer.allocate(4 * v.length).order(ByteOrder.LITTLE_ENDIAN); for (int x : v) b.putInt(x); return b.array(); }
    static float[] values(int n, SplittableRandom r, double range, Precision p) {
        float[] f = new float[n];
        for (int i = 0; i < n; i++) { f[i] = (float) ((r.nextDouble() * 2 - 1) * range); if (p == Precision.FP16) f[i] = Float.float16ToFloat(Float.floatToFloat16(f[i])); }
        return f;
    }
    static float round(float v, Precision p) { return p == Precision.FP16 ? Float.float16ToFloat(Float.floatToFloat16(v)) : v; }

    byte[] run(java.util.function.Function<GpuCommandEncoder, GpuReadback> body) {
        try (var e = device.encoder()) {
            var read = body.apply(e);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            return read.bytes();
        }
    }

    // --- norms -----------------------------------------------------------------------------------------------------

    @Test void normsWithinTheirBound() {
        var r = new SplittableRandom(1);
        for (var in : Precision.values()) for (var out : Precision.values()) {
            try (var norms = Norms.create(device, in, out)) {
                for (var kind : Norms.Kind.values()) for (int n : new int[] {1, 7, 300, 4096}) for (int mode = 0; mode < 3; mode++) {   // plain, residual into h, in place
                    int rows = 3;
                    var s = Norms.Shape.of(rows, n, 1e-5f);
                    float[] x = values(rows * n, r, 2, in), res = values(rows * n, r, 1, in), w = values(n, r, 1.5, Precision.FP32),
                            b = kind == Norms.Kind.LAYER ? values(n, r, 0.5, Precision.FP32) : null;
                    byte[][] got = new byte[2][];
                    try (var gx = buffer(encode(x, in).length); var gr = buffer(encode(res, in).length); var gh = device.allocate(gx.descriptor());
                         var gw = buffer(4L * n); var gb = buffer(4L * n); var gy = buffer(encode(x, out).length); var e = device.encoder()) {
                        e.fill(gh, 0).upload(gx, encode(x, in)).upload(gr, encode(res, in)).upload(gw, encode(w, Precision.FP32)).upload(gy, encode(new float[rows * n], out));
                        if (b != null) e.upload(gb, encode(b, Precision.FP32));
                        var h = mode == 0 ? null : mode == 1 ? gh : gx;
                        norms.encode(e, kind, gx, mode == 0 ? null : gr, h, gw, b == null ? null : gb, gy, s);
                        var ry = e.download(gy); var rh = e.download(mode == 2 ? gx : gh);
                        try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                        got[0] = ry.bytes(); got[1] = rh.bytes();
                    }
                    float[] y = decode(got[0], out, rows * n), h = decode(got[1], in, rows * n);
                    float[] v = x.clone();
                    if (mode != 0) for (int i = 0; i < v.length; i++) v[i] = Norms.residualSum(x[i], res[i], in);
                    if (mode != 0) for (int i = 0; i < v.length; i++) assertEquals(Float.floatToRawIntBits(v[i]), Float.floatToRawIntBits(h[i]), "h is x + res exactly");
                    String what = kind + " " + in + "->" + out + " n=" + n + " mode " + mode;
                    for (int row = 0; row < rows; row++) {
                        double[] exact = Norms.exact(kind, v, row * n, n, w, b, s.eps());
                        double mean = 0, var = 0;
                        if (kind == Norms.Kind.LAYER) { for (int j = 0; j < n; j++) mean += v[row * n + j]; mean /= n; }
                        for (int j = 0; j < n; j++) { double d = v[row * n + j] - mean; var += d * d; }
                        double inv = 1 / Math.sqrt(var / n + s.eps());
                        for (int j = 0; j < n; j++) {
                            double scale = Math.abs(w[j] * (v[row * n + j] - mean) * inv) + (b == null ? 0 : Math.abs(b[j]));
                            double bound = (16 + n / 256.0) * 0x1p-24 * scale + 1e-30 + (out == Precision.FP16 ? Math.abs(exact[j]) * 0x1p-10 + 0x1p-24 : 0);
                            assertTrue(Math.abs(y[row * n + j] - exact[j]) <= bound, what + " y[" + row + "][" + j + "] = " + y[row * n + j] + ", exact " + exact[j]);
                        }
                    }
                }
            }
        }
    }

    // --- RoPE ------------------------------------------------------------------------------------------------------

    @Test void ropeUsesTheInputWhenTwoAllocationsShareADescriptor() {
        var shape = Rope.Shape.of(1, 1, 2, Rope.Layout.INTERLEAVED);
        var table = Rope.Table.of(1, 2, new float[] {0f, 1f});
        try (var rope = Rope.create(device, Precision.FP32, Precision.FP32);
             var input = buffer(8); var output = device.allocate(input.descriptor());
             var trig = buffer(8); var positions = buffer(4)) {
            byte[] result = run(e -> {
                e.upload(input, encode(new float[] {2f, 3f}, Precision.FP32)).fill(output, 0)
                        .upload(trig, table.bytes()).fill(positions, 0);
                rope.encode(e, input, positions, table, trig, output, shape);
                return e.download(output);
            });
            assertArrayEquals(new float[] {-3f, 2f}, decode(result, Precision.FP32, 2));
        }
    }

    @Test void ropeIsBitForBit() {
        var r = new SplittableRandom(2);
        var table = Rope.Table.standard(8192, 96, 10000);
        var partial = Rope.Table.scaled(8192, 32, 500000, 4);
        for (var in : Precision.values()) for (var out : Precision.values()) {
            try (var rope = Rope.create(device, in, out); var gt = buffer(4L * table.cosSin().length); var gp = buffer(4L * partial.cosSin().length)) {
                run(e -> { e.upload(gt, table.bytes()).upload(gp, partial.bytes()); return e.download(gt); });
                for (var layout : Rope.Layout.values()) for (boolean inPlace : in == out ? new boolean[] {false, true} : new boolean[] {false})
                        for (boolean backward : new boolean[] {false, true}) {   // the backward pass (1.14.0): the inverse rotation
                    for (var cs : new Object[][] {{Rope.Shape.of(5, 4, 96, layout), table, gt},
                            {new Rope.Shape(3, 2, 64, 32, 2 * 64 + 8, 2 * 64 + 8, 64, layout), partial, gp}}) {
                        var s = (Rope.Shape) cs[0]; var tab = (Rope.Table) cs[1]; var gtab = (GpuBuffer) cs[2];
                        int len = (int) s.elements(s.ldx());
                        float[] x = values(len, r, 3, in);
                        int[] pos = new int[s.tokens()];
                        for (int t = 0; t < pos.length; t++) pos[t] = t == 0 ? 8191 : r.nextInt(8192);
                        byte[] got;
                        try (var gx = buffer(encode(x, in).length); var gpos = buffer(4L * pos.length); var gy = buffer(encode(x, out).length)) {
                            got = run(e -> {
                                e.upload(gx, encode(x, in)).upload(gpos, ints(pos)).upload(gy, encode(x, out));
                                if (backward) rope.encodeBackward(e, gx, gpos, tab, gtab, inPlace ? gx : gy, s);
                                else rope.encode(e, gx, gpos, tab, gtab, inPlace ? gx : gy, s);
                                return e.download(inPlace ? gx : gy);
                            });
                        }
                        float[] expect = new float[len];
                        for (int i = 0; i < len; i++) expect[i] = round(x[i], out);   // untouched gaps keep the input
                        if (backward) Rope.referenceBackward(x, pos, tab, expect, s, out);
                        else Rope.reference(x, pos, tab, expect, s, out);
                        float[] y = decode(got, out, len);
                        for (int i = 0; i < len; i++)
                            assertEquals(Float.floatToRawIntBits(expect[i]), Float.floatToRawIntBits(y[i]), layout + " " + in + "->" + out + " in place " + inPlace
                                    + (backward ? " backward" : "") + " element " + i);
                    }
                }
                // a position past the table fails the submission
                try (var gx = buffer(4L * 96 * 4); var gy = buffer(4L * 96 * 4); var gpos = buffer(4)) {
                    var ex = assertThrows(ComputeException.class, () -> run(e -> {
                        e.upload(gpos, ints(new int[] {8192}));
                        rope.encode(e, gx, gpos, table, gt, gy, Rope.Shape.of(1, 4, 96, Rope.Layout.HALVES));
                        return e.download(gpos);
                    }));
                    assertEquals(ComputeException.Code.KERNEL_ERROR, ex.code());
                }
            }
        }
    }

    @Test void batchedRopeReportsFirstErrorAndIsolatesSubmissions() {
        var shape = Rope.Shape.of(3, 1, 4, Rope.Layout.INTERLEAVED);
        var tab = Rope.Table.standard(4, 4, 10000);
        float[] input = values(12, new SplittableRandom(1803), 3, Precision.FP32);
        var valid = new int[]{0, 1, 2};
        var oneBad = new int[]{0, 1, 9};
        var twoBad = new int[]{9, 1, 9};
        float[] expected = new float[input.length];
        Rope.reference(input, valid, tab, expected, shape, Precision.FP32);
        try (var rope = Rope.create(device, Precision.FP32, Precision.FP32);
                var x = buffer(48); var y = buffer(48); var good = buffer(12); var badOne = buffer(12);
                var badTwo = buffer(12); var cosSin = buffer(tab.bytes().length)) {
            run(e -> {
                e.upload(x, encode(input, Precision.FP32)).upload(good, ints(valid));
                e.upload(badOne, ints(oneBad)).upload(badTwo, ints(twoBad)).upload(cosSin, tab.bytes());
                return e.download(x);
            });
            // Put the same failing operations in different slots. Interleave ordinary checks in both orders.
            String first = ropeFault(rope, x, badOne, cosSin, y, tab, shape);
            String second = ropeFault(rope, x, badTwo, cosSin, y, tab, shape);
            assertNotEquals(first, second);
            for (int mode = 0; mode < 3; mode++) {
                try (var failing = device.encoder(); var clean = device.encoder()) {
                    var badSlots = failing.batchErrors(64);
                    var goodSlots = clean.batchErrors(64);
                    for (int i = 0; i < 64; i++) {
                        if (mode == 1 && i == 31) rope.encode(failing, x, badTwo, tab, cosSin, y, shape);
                        var pos = i == 31 ? badOne : i == 63 ? badTwo : good;
                        rope.encode(failing, x, pos, tab, cosSin, y, shape, badSlots);
                        if (mode == 2 && i == 31) rope.encode(failing, x, badTwo, tab, cosSin, y, shape);
                        rope.encode(clean, x, good, tab, cosSin, y, shape, goodSlots);
                    }
                    var diagnostic = failing.download(badOne);
                    var output = clean.download(y);
                    try (var badJob = device.queue().submit(failing); var goodJob = device.queue().submit(clean)) {
                        assertTrue(goodJob.await(WAIT));
                        assertArrayEquals(encode(expected, Precision.FP32), output.bytes());
                        var fault = assertThrows(ComputeException.class, () -> badJob.await(WAIT));
                        assertEquals(ComputeException.Code.KERNEL_ERROR, fault.code());
                        assertEquals(mode == 1 ? second : first, fault.getMessage());
                        assertArrayEquals(ints(oneBad), diagnostic.bytes());
                    }
                }
                assertFalse(device.memoryByLabel().containsKey("kernel-error-batch"));
            }
        }
    }

    private String ropeFault(Rope rope, GpuBuffer x, GpuBuffer pos, GpuBuffer table, GpuBuffer output,
            Rope.Table tab, Rope.Shape shape) {
        var ex = assertThrows(ComputeException.class, () -> run(e -> {
            rope.encode(e, x, pos, tab, table, output, shape);
            return e.download(pos);
        }));
        assertEquals(ComputeException.Code.KERNEL_ERROR, ex.code());
        return ex.getMessage();
    }

    @Test void batchedErrorsValidateCapacityOwnershipAndAbandonment() {
        try (var owner = device.encoder(); var foreign = device.encoder()) {
            assertThrows(ComputeException.class, () -> owner.batchErrors(0));
            assertThrows(ComputeException.class, () -> owner.batchErrors(Integer.MAX_VALUE));
            var batch = owner.batchErrors(2);
            assertThrows(ComputeException.class, () -> owner.batchErrors(1));
            assertThrows(ComputeException.class, owner::record);
            assertThrows(ComputeException.class, () -> batch.next(foreign));
            try (var first = batch.next(owner); var second = batch.next(owner)) {
                assertEquals(KernelErrors.BYTES, first.bytes());
                assertTrue(second.offset() - first.offset() >= KernelErrors.BYTES);
                assertEquals(0, second.offset() % device.capabilities().storageOffsetAlignment());
                assertThrows(ComputeException.class, () -> batch.next(owner));
            }
        }
        assertFalse(device.memoryByLabel().containsKey("kernel-error-batch"));
    }

    // --- embedding -------------------------------------------------------------------------------------------------

    @Test void embeddingIsBitForBit() {
        var r = new SplittableRandom(3);
        int vocab = 300, dim = 512;
        float[] values = values(vocab * dim, r, 1, Precision.FP32);
        var q8 = new QuantizedMatrix(QuantizedMatrix.Format.Q8, 32, vocab, dim);
        var q4k = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, vocab, dim);
        var q6k = new QuantizedMatrix(QuantizedMatrix.Format.Q6K, 256, vocab, dim);
        int[] tokens = {0, 299, 5, 5, 17, 123};
        for (var out : Precision.values()) {
            try (var emb = Embedding.create(device, out)) {
                for (Object[] c : new Object[][] {{Embedding.Table.of(vocab, dim, Precision.FP32), encode(values, Precision.FP32)},
                        {Embedding.Table.of(vocab, dim, Precision.FP16), encode(values, Precision.FP16)},
                        {Embedding.Table.quantized(q8), q8.quantize(values)}, {Embedding.Table.quantized(q4k), q4k.quantize(values)},
                        {Embedding.Table.quantized(q6k), q6k.quantize(values)}}) {
                    var tab = (Embedding.Table) c[0]; byte[] bytes = (byte[]) c[1];
                    byte[] got;
                    try (var gt = buffer(bytes.length); var gtok = buffer(4L * tokens.length); var gy = buffer((long) out.bytes() * tokens.length * dim)) {
                        byte[] padded = java.util.Arrays.copyOf(bytes, (bytes.length + 3) & ~3);
                        got = run(e -> {
                            e.upload(gt, padded).upload(gtok, ints(tokens));
                            emb.encode(e, gtok, tokens.length, tab, gt, gy, dim);
                            return e.download(gy);
                        });
                    }
                    float[] y = decode(got, out, tokens.length * dim);
                    for (int t = 0; t < tokens.length; t++) for (int j = 0; j < dim; j++) {
                        int row = tokens[t];
                        float v = tab.quantized() != null ? tab.quantized().value(bytes, row, j)
                                : tab.precision() == Precision.FP16 ? round(values[row * dim + j], Precision.FP16) : values[row * dim + j];
                        assertEquals(Float.floatToRawIntBits(round(v, out)), Float.floatToRawIntBits(y[t * dim + j]), tab + " token " + t + " element " + j);
                    }
                }
                // a token past the vocabulary fails the submission
                try (var gt = buffer(4L * vocab * dim); var gtok = buffer(4); var gy = buffer(4L * dim)) {
                    var ex = assertThrows(ComputeException.class, () -> run(e -> {
                        e.upload(gtok, ints(new int[] {vocab}));
                        emb.encode(e, gtok, 1, Embedding.Table.of(vocab, dim, Precision.FP32), gt, gy, dim);
                        return e.download(gtok);
                    }));
                    assertEquals(ComputeException.Code.KERNEL_ERROR, ex.code());
                }
            }
        }
    }

    /** 0.2.1: the error-batch form gathers the same bits, allocates no error buffer, and still fails a bad token. */
    @Test void embeddingReportsIntoTheEncodersErrorBatch() {
        var r = new SplittableRandom(4);
        int vocab = 300, dim = 512;
        var q4k = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, vocab, dim);
        byte[] bytes = q4k.quantize(values(vocab * dim, r, 1, Precision.FP32));
        byte[] padded = java.util.Arrays.copyOf(bytes, (bytes.length + 3) & ~3);
        var tab = Embedding.Table.quantized(q4k);
        int[] tokens = {0, 299, 5, 17};
        try (var emb = Embedding.create(device, Precision.FP16); var gt = buffer(padded.length); var gtok = buffer(4L * tokens.length);
             var gy = buffer(2L * tokens.length * dim); var gbad = buffer(4)) {
            byte[] batched = run(e -> {
                var batch = e.batchErrors(1);
                e.upload(gt, padded).upload(gtok, ints(tokens));
                emb.encode(e, gtok, tokens.length, tab, gt, gy, dim, batch);
                assertFalse(device.memoryByLabel().containsKey("embedding-errors"), "no error buffer of its own");
                return e.download(gy);
            });
            byte[] plain = run(e -> {
                e.upload(gt, padded).upload(gtok, ints(tokens));
                emb.encode(e, gtok, tokens.length, tab, gt, gy, dim);
                return e.download(gy);
            });
            assertArrayEquals(plain, batched);
            var ex = assertThrows(ComputeException.class, () -> run(e -> {
                var batch = e.batchErrors(1);
                e.upload(gbad, ints(new int[] {vocab}));
                emb.encode(e, gbad, 1, tab, gt, gy, dim, batch);
                return e.download(gbad);
            }));
            assertEquals(ComputeException.Code.KERNEL_ERROR, ex.code(), ex.getMessage());
        }
    }

    /**
     * Fast exact mode (contract v2 C2.8): RMS norm in reproducible mode, the mean as the sum times the host's fl(1/n) and
     * the reciprocal square root Norms.fixedRsqrt, equals its CPU twin bit for bit at the 8B width, on every backend. The
     * Phase 3 shape cases (2026-12-14) add the 1B, 3B and 70B widths (2048 and 3072, on the fast RMS kernel where the
     * device runs it; 8192, past Norms.FAST_MAX_N, on norm_* everywhere), after the 8B width, so its operands are as before.
     */
    @Test void fastExactRmsNormEqualsItsTwin() {
        float eps = 1e-5f;
        var r = new SplittableRandom(4242);
        for (int n : new int[] {4096, 2048, 3072, 8192})
        for (int rows : new int[] {1, 16}) {
            float[] x = values(rows * n, r, 4, Precision.FP16), w = values(n, r, 1, Precision.FP32);
            byte[] got = new org.dynamisengine.gpu.api.compute.kit.KitOptions(true, false).call(() -> {
                try (var norms = Norms.create(device, Precision.FP16, Precision.FP16); var gx = buffer(2L * rows * n);
                     var gw = buffer(4L * n); var gy = buffer(2L * rows * n)) {
                    return run(e -> {
                        e.upload(gx, encode(x, Precision.FP16)).upload(gw, encode(w, Precision.FP32));
                        norms.encode(e, Norms.Kind.RMS, gx, null, null, gw, null, gy, Norms.Shape.of(rows, n, eps));
                        return e.download(gy);
                    });
                }
            });
            var b = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
            for (int row = 0; row < rows; row++) {
                // the kernel's order: 256 thread partials over j = t, t + 256, ..., then the kit's tree (width halving)
                float[] red = new float[256];
                for (int t = 0; t < 256; t++) {
                    float partial = 0f;
                    for (int j = t; j < n; j += 256) { float v = x[row * n + j]; partial = partial + v * v; }
                    red[t] = partial;
                }
                for (int width = 128; width > 0; width /= 2) for (int t = 0; t < width; t++) red[t] = red[t] + red[t + width];
                float inv = Norms.fixedRsqrt(red[0] * (1f / n) + eps);
                for (int j = 0; j < n; j++) {
                    short expect = Float.floatToFloat16((x[row * n + j] - 0f) * inv * w[j]);
                    assertEquals(expect, b.getShort(2 * (row * n + j)), "n " + n + " rows " + rows + " row " + row + " element " + j);
                }
            }
        }
        System.out.printf("NORM-TWIN %s (%s): fast exact RMSNorm equals its CPU twin bit for bit at widths 4096, 2048, 3072 and 8192, 1 and 16 rows%n",
                device.adapter().name(), device.adapter().backend());
    }

    /**
     * Phase 3 (2026-12-14): Norms' fast RMS kernel (norm_rms_fast_*, on devices with fixed 32-wide subgroups) gives the
     * portable kernel's bits (norm_*), byte for byte: every input and output type, both modes, one row and many (more than
     * a grid row's worth is not needed: the grid only numbers the groups), rows with gaps between them that neither kernel
     * may touch, widths from 1 to Norms.FAST_MAX_N, and values with signed zeros, subnormals, a wide range, rows of
     * zeros, infinities and NaNs. Skipped where the device doesn't run the fast kernel (-Ddynamismlkernels.norms.fast=force
     * runs it on MoltenVK, whose reported subgroup sizes include 32). The Phase 3 shape cases (2026-12-14) add the 1B and 3B
     * widths, 2048 and 3072, which the fast kernel takes, and the 70B width, 8192, past Norms.FAST_MAX_N, where the fast
     * instance falls back to norm_* (the route checked here by Norms.fastShape; FastRouteRefusalTest checks the kernel it
     * dispatches there).
     */
    @Test void fastRmsNormEqualsThePortableKernel() {
        try (var probe = Norms.create(device, Precision.FP32, Precision.FP32)) {
            Assumptions.assumeTrue(probe.fastRoute(), "the fast RMS kernel doesn't run on " + device.adapter().name());
        }
        // rows, n, ldx, ldy
        int[][] shapes = {{1, 4096, 4096, 4096}, {16, 4096, 4096, 4096}, {3, 4096, 4100, 4104}, {33, 4096, 4096, 4096},
                {2, 1, 1, 1}, {3, 7, 9, 8}, {4, 300, 300, 302}, {2, 256, 256, 256}, {3, 4095, 4095, 4096}, {2, 2049, 2050, 2049},
                // the Phase 3 shape cases: 1B and 3B (the fast kernel), then 70B (the fallback), one row and rows with gaps
                {1, 2048, 2048, 2048}, {3, 2048, 2052, 2056}, {1, 3072, 3072, 3072}, {3, 3072, 3076, 3080},
                {1, 8192, 8192, 8192}, {3, 8192, 8196, 8200}};
        int shapeCases = 10;   // the first shape case: those draw from their own stream, so the shapes before keep their operands
        var r = new SplittableRandom(20261214);
        var rShapes = new SplittableRandom(20261215);
        int cases = 0, fallbacks = 0;
        for (var in : Precision.values()) for (var out : Precision.values()) for (boolean repro : new boolean[] {false, true}) {
            var options = new org.dynamisengine.gpu.api.compute.kit.KitOptions(repro, false);
            try (var fast = options.call(() -> Norms.create(device, in, out, true));
                 var portable = options.call(() -> Norms.create(device, in, out, false))) {
                assertTrue(fast.fastRoute(), "the fast kernel is compiled");
                assertFalse(portable.fastRoute(), "the portable instance runs norm_*");
                for (int si = 0; si < shapes.length; si++) {
                    int[] sh = shapes[si];
                    var rs = si < shapeCases ? r : rShapes;
                    int rows = sh[0], n = sh[1], ldx = sh[2], ldy = sh[3];
                    var s = new Norms.Shape(rows, n, ldx, n, n, ldy, 1e-5f);
                    float[] x = new float[(rows - 1) * ldx + n], w = new float[n];
                    for (int row = 0; row < rows; row++) normRow(x, row * ldx, n, row, rs, in);
                    for (int j = 0; j < n; j++) w[j] = j % 97 == 5 ? 0f : (float) (rs.nextDouble() * 4 - 2);
                    // the fast instance's route at this width: the fast kernel up to the 8B width, norm_* at the 70B width
                    boolean expectFast = n <= 4096;
                    assertEquals(expectFast, Norms.fastShape(Norms.Kind.RMS, false, n), "n " + n + ": the fast instance's route");
                    if (!expectFast) fallbacks++;
                    int yElements = (rows - 1) * ldy + n;
                    // the fill: signaling NaNs (FP16 0x7D5B in both halves, FP32 0x7FA5A5A5), which no arithmetic gives
                    int fillWord = out == Precision.FP16 ? 0x7D5B7D5B : 0x7FA5A5A5;
                    byte[][] got = new byte[2][];
                    for (int k = 0; k < 2; k++) {
                        var norms = k == 0 ? fast : portable;
                        try (var gx = buffer(encode(x, in).length); var gw = buffer(4L * n); var gy = buffer(encode(new float[yElements], out).length);
                             var e = device.encoder()) {
                            e.upload(gx, encode(x, in)).upload(gw, encode(w, Precision.FP32)).fill(gy, fillWord);
                            norms.encode(e, Norms.Kind.RMS, gx, null, null, gw, null, gy, s);
                            var ry = e.download(gy);
                            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            got[k] = ry.bytes();
                        }
                    }
                    String what = in + "->" + out + (repro ? " fast exact" : " default") + " rows " + rows + " n " + n + " ldx " + ldx + " ldy " + ldy;
                    int unit = out.bytes(), first = -1;
                    for (int i = 0; i < got[0].length && first < 0; i++) if (got[0][i] != got[1][i]) first = i / unit;
                    assertEquals(-1, first, what + ": the fast kernel differs from norm_* first at element " + first);
                    // every row element written; the gaps keep the fill
                    var b = ByteBuffer.wrap(got[0]).order(ByteOrder.LITTLE_ENDIAN);
                    for (int row = 0; row < rows; row++) for (int j = 0; j < ldy && row * ldy + j < yElements; j++) {
                        int i = row * ldy + j;
                        int bits = unit == 2 ? b.getShort(2 * i) & 0xFFFF : b.getInt(4 * i);
                        int filled = unit == 2 ? fillWord & 0xFFFF : fillWord;
                        if (j < n) assertNotEquals(filled, bits, what + ": y[" + row + "][" + j + "] unwritten");
                        else assertEquals(filled, bits, what + ": the gap after row " + row + " was written at " + j);
                    }
                    cases++;
                }
            }
        }
        assertEquals(2 * 2 * 2 * shapes.length, cases);
        var widths = new java.util.TreeSet<Integer>();
        for (int[] sh : shapes) widths.add(sh[1]);
        System.out.printf("NORM-FAST-EQUALITY %s (%s): %d shapes x FP16/FP32 x and y x default/fast exact = %d byte-for-byte comparisons with"
                + " norm_*, all equal; widths %s; %d past Norms.FAST_MAX_N (the 70B width, 8192), where the fast instance runs norm_*%n",
                device.adapter().name(), device.adapter().backend(), shapes.length, cases, widths, fallbacks);
    }

    /**
     * Row {@code row}'s n values from {@code off}, by row: N(0, 1); a wide range with signed zeros and subnormals of the
     * input type; tiny (the mean square below eps); outliers; all zeros; one infinity; one NaN.
     */
    static void normRow(float[] x, int off, int n, int row, SplittableRandom r, Precision in) {
        boolean half = in == Precision.FP16;
        for (int j = 0; j < n; j++) {
            float v = switch (row % 7) {
                case 0 -> (float) r.nextGaussian();
                case 1 -> switch (r.nextInt(16)) {
                    case 0 -> 0f;
                    case 1 -> -0f;
                    case 2 -> (r.nextBoolean() ? -1 : 1) * (half ? Float.float16ToFloat((short) r.nextInt(1, 0x400)) : Float.intBitsToFloat(r.nextInt(1, 0x800000)));
                    default -> (float) ((r.nextBoolean() ? -1 : 1) * Math.scalb(1.0 + r.nextDouble(), r.nextInt(-14, 15)));
                };
                case 2 -> (float) (1e-3 * r.nextGaussian());
                case 3 -> r.nextInt(256) == 0 ? (float) ((r.nextBoolean() ? -1 : 1) * (10 + 30 * r.nextDouble())) : (float) (0.05 * r.nextGaussian());
                case 4 -> 0f;
                case 5 -> j == n / 2 ? Float.POSITIVE_INFINITY : (float) r.nextGaussian();
                default -> j == n / 3 ? Float.NaN : (float) r.nextGaussian();
            };
            x[off + j] = half ? Float.float16ToFloat(Float.floatToFloat16(v)) : v;
        }
    }

    // --- sampling --------------------------------------------------------------------------------------------------

    /** Row r draws the token at position {@code first + r}. */
    static List<Sampler.Draw> draws(Sampler.Settings st, int rows, int first) {
        var out = new java.util.ArrayList<Sampler.Draw>();
        for (int r = 0; r < rows; r++) out.add(new Sampler.Draw(st, first + r));
        return out;
    }

    int[] sample(Sampler sampler, float[] logits, Sampler.Shape s, Sampler.Settings st, int first) {
        return sample(sampler, logits, s, draws(st, s.rows(), first));
    }

    int[] sample(Sampler sampler, float[] logits, Sampler.Shape s, List<Sampler.Draw> d) {
        try (var gl = buffer(4L * logits.length); var gt = buffer(4L * s.rows())) {
            byte[] got = run(e -> { e.upload(gl, encode(logits, Precision.FP32)); sampler.encode(e, gl, gt, s, d); return e.download(gt); });
            var b = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
            int[] out = new int[s.rows()];
            for (int i = 0; i < out.length; i++) out[i] = b.getInt(4 * i);
            return out;
        }
    }

    /** Every mode equals the CPU twin bit for bit (C2.7) and repeats for the same seed and positions. */
    @Test void samplingMatchesTheReference() {
        var r = new SplittableRandom(4);
        try (var sampler = Sampler.create(device)) {
            int rows = 4;
            // the last case: integer logits, so most of the k largest tie and their order (by index, across chunks and
            // merge rounds) decides the tokens (1.10.1)
            for (int vocab : new int[] {7, 1000, 32000, 128256, -128256}) {
                boolean tied = vocab < 0;
                vocab = Math.abs(vocab);
                var s = Sampler.Shape.of(rows, vocab);
                float[] logits = values(rows * vocab, r, 6, Precision.FP32);
                if (tied) for (int i = 0; i < logits.length; i++) logits[i] = r.nextInt(8);
                logits[3] = logits[vocab + 9] = 50f; logits[vocab + 2] = 50f;        // ties at the max: the first wins
                logits[2 * vocab + 1] = Float.NaN; logits[2 * vocab + 4] = Float.NEGATIVE_INFINITY;
                var settings = new Sampler.Settings[] {Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 0, 1f, 42),
                        new Sampler.Settings(1f, 40, 1f, 7), new Sampler.Settings(0.7f, 0, 0.9f, 9), new Sampler.Settings(1.2f, 50, 0.95f, 11),
                        new Sampler.Settings(1f, 1024, 1f, 13)};
                for (var st : settings) {
                    int mismatches = 0, draws = 0;
                    for (int step = 0; step < 12; step++) {
                        int[] got = sample(sampler, logits, s, st, step);
                        assertArrayEquals(got, sample(sampler, logits, s, st, step), "the same seed and positions give the same tokens");
                        for (int row = 0; row < rows; row++) {
                            int expect = Sampler.reference(logits, row * vocab, vocab, new Sampler.Draw(st, step + row));
                            draws++;
                            if (got[row] != expect) mismatches++;
                            assertTrue(got[row] >= 0 && got[row] < vocab);
                            if (st.equals(Sampler.Settings.greedy())) assertEquals(expect, got[row], "greedy, vocab " + vocab + " row " + row);
                        }
                    }
                    System.out.println("sampler " + device.adapter().name() + " vocab " + vocab + (tied ? " tied" : "") + " " + st + ": " + mismatches + " of " + draws + " differ from the reference");
                    assertEquals(0, mismatches, "draws differing from the reference: " + st);
                }
            }
        }
    }

    @Test void optionalSamplerPipelinesCanBeUnsupported() {
        GpuDevice fallback = new GpuDevice() {
            @Override public GpuAdapter adapter() { return device.adapter(); }
            @Override public GpuCapabilities capabilities() { return device.capabilities(); }
            @Override public GpuBuffer allocate(BufferDescriptor d) { return device.allocate(d); }
            @Override public GpuCommandEncoder encoder() { return device.encoder(); }
            @Override public GpuQueue queue() { return device.queue(); }
            @Override public void close() { }
            @Override public GpuComputePipeline pipeline(PipelineDescriptor d) {
                if (d.entryPoint().equals("sample_bounds") || d.entryPoint().equals("sample_shuffle"))
                    throw new ComputeException(ComputeException.Code.UNSUPPORTED, "per-kernel thread limit");
                return device.pipeline(d);
            }
        };
        int vocab = 65549;
        float[] logits = values(vocab, new SplittableRandom(791), 4, Precision.FP32);
        try (var sampler = Sampler.create(fallback)) {
            for (var st : List.of(Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 40, 0.95f, 1),
                    new Sampler.Settings(0.8f, 1024, 0.95f, 1))) {
                assertEquals(Sampler.reference(logits, 0, vocab, new Sampler.Draw(st, 1)),
                        sample(sampler, logits, Sampler.Shape.of(1, vocab), st, 1)[0]);
            }
        }
    }

    /**
     * Phase 2b (2026-12-12): the sampler takes each encode's buffers from a ring, reusing a slot only once the submission
     * that last used it completed. Gate, for the ring and for the fallback past its slots: with several encodes in flight,
     * every token equals the CPU twin (C2.7), as before the ring, and the logits are untouched. Encoding one step at a
     * time, as decode does, reuses the slots with no allocation and no fallback.
     */
    @Test void samplerRingKeepsTokensAndLogitsWithEncodesInFlight() {
        int rows = 4, vocab = 128256, inFlight = Sampler.RING_SLOTS + 2;
        var shape = Sampler.Shape.of(rows, vocab);
        var r = new SplittableRandom(21);
        var settings = new Sampler.Settings[] {Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 0, 1f, 42),
                new Sampler.Settings(1f, 40, 1f, 7), new Sampler.Settings(0.7f, 0, 0.9f, 9)};
        try (var sampler = Sampler.create(device)) {
            boolean ring = true;
            for (int wave = 0; wave < 3; wave++) {
                var before = sampler.ringStats();
                var logits = new float[inFlight][];
                var draws = new java.util.ArrayList<List<Sampler.Draw>>();
                var buffers = new java.util.ArrayList<GpuBuffer>();
                var encoders = new java.util.ArrayList<GpuCommandEncoder>();
                var tokens = new java.util.ArrayList<GpuReadback>();
                var kept = new java.util.ArrayList<GpuReadback>();
                var submissions = new java.util.ArrayList<GpuSubmission>();
                try {
                    for (int i = 0; i < inFlight; i++) {
                        logits[i] = values(rows * vocab, r, 6, Precision.FP32);
                        var d = new java.util.ArrayList<Sampler.Draw>();
                        for (int row = 0; row < rows; row++) d.add(new Sampler.Draw(settings[(i + row) % settings.length], 1000 * wave + 10 * i + row));
                        draws.add(d);
                        var gl = buffer(4L * logits[i].length);
                        var gt = buffer(4L * rows);
                        buffers.add(gl);
                        buffers.add(gt);
                        var e = device.encoder();
                        encoders.add(e);
                        e.upload(gl, encode(logits[i], Precision.FP32));
                        sampler.encode(e, gl, gt, shape, d);
                        tokens.add(e.download(gt));
                        kept.add(e.download(gl));
                    }
                    // every encode is recorded before any is submitted, so all of them are in flight together
                    for (var e : encoders) submissions.add(device.queue().submit(e));
                    for (var s : submissions) assertTrue(s.await(WAIT));
                    for (int i = 0; i < inFlight; i++) {
                        var b = ByteBuffer.wrap(tokens.get(i).bytes()).order(ByteOrder.LITTLE_ENDIAN);
                        for (int row = 0; row < rows; row++) {
                            int expect = Sampler.reference(logits[i], row * vocab, vocab, draws.get(i).get(row));
                            assertEquals(expect, b.getInt(4 * row), "wave " + wave + ", encode " + i + ", row " + row);
                        }
                        assertArrayEquals(encode(logits[i], Precision.FP32), kept.get(i).bytes(), "the sampler left the logits unchanged");
                    }
                } finally {
                    for (var s : submissions) s.close();
                    for (var e : encoders) e.close();
                    for (var b : buffers) b.close();
                }
                var after = sampler.ringStats();
                System.out.println("sampler ring " + device.adapter().name() + " wave " + wave + ": " + after);
                if (after.slots() == 0) { ring = false; continue; }   // a device without fences: every encode falls back
                assertEquals(Sampler.RING_SLOTS, after.slots());
                assertEquals(before.fallbacks() + inFlight - Sampler.RING_SLOTS, after.fallbacks(), "encodes past the slots fall back");
                if (wave > 0) assertEquals(before.allocations(), after.allocations(), "a later wave reuses the slots' buffers");
            }
            // decode's pattern: one encode in flight at a time
            var before = sampler.ringStats();
            float[] logits = values(rows * vocab, r, 6, Precision.FP32);
            for (int step = 0; step < 8; step++) {
                var d = draws(settings[step % settings.length], rows, 5000 + step);
                int[] got = sample(sampler, logits, shape, d);
                for (int row = 0; row < rows; row++) assertEquals(Sampler.reference(logits, row * vocab, vocab, d.get(row)), got[row]);
            }
            var after = sampler.ringStats();
            System.out.println("sampler ring " + device.adapter().name() + " one in flight: " + after);
            if (ring) {
                assertEquals(before.allocations(), after.allocations(), "steady state allocates nothing");
                assertEquals(before.fallbacks(), after.fallbacks(), "steady state never falls back");
            }
        }
    }

    /**
     * The sampler race's stress (phase3/sampler-race-2026-12-14.md, T2; the maintainer's rule of 2026-12-14 13:50): one
     * sampler, many encodes in flight. Each command buffer draws one row of 128,256 logits into its own token: one of 8
     * uploaded rows; greedy, T 0.8 over the whole vocabulary, top-k 40 and top-p 0.9 in turn, so consecutive draws
     * differ and a draw that read another's settings would show; a position that moves every 32 draws. Phases of
     * {@code n} draws each:
     * <ol>
     *   <li>depth d = 1, 2, 3, 4, 8, 32: at most d submissions outstanding, the oldest awaited first;</li>
     *   <li>level 2's pattern (Level2Probe): batches of 16, each submitted before the previous batch is awaited;</li>
     *   <li>fence-first, the engine's exposed interleaving forced: each command buffer also signals a fence to its
     *       number; the host spins on that fence's value (no runtime poll) until the previous draw's command buffer has
     *       signalled, then encodes the next draw at once, so the ring meets a slot past its fence that the runtime may
     *       not have retired yet.</li>
     * </ol>
     * After a warm-up that sizes every slot, the phases run three times. Asserts: no exception; every token equals
     * {@link Sampler#reference} (C2.7); the logits are unchanged; at most RING_SLOTS slots and no ring allocation after
     * the warm-up; no fallback in the phases that always leave a slot free (d <= RING_SLOTS, fence-first); and the three
     * repeats' tokens byte-identical. Prints the ring's counters per phase ({@code skipped}: slots passed over because
     * the runtime hadn't retired them yet). {@code n} is 32 by default (CI runs this on lavapipe and under validation
     * layers); {@code -Ddynamismlkernels.samplerStress.encodes=2000} is the full local stress.
     */
    @Test void samplerRingStressManyEncodesInFlight() {
        int n = Integer.getInteger("dynamismlkernels.samplerStress.encodes", 32), vocab = 128256, uploaded = 8;
        var shape = Sampler.Shape.of(1, vocab);
        var r = new SplittableRandom(20261214);
        var settings = new Sampler.Settings[] {Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 0, 1f, 42),
                new Sampler.Settings(1f, 40, 1f, 7), new Sampler.Settings(0.7f, 0, 0.9f, 9)};
        float[][] rows = new float[uploaded][];
        var expected = new java.util.HashMap<List<Integer>, Integer>();   // (row, settings, position) -> the CPU twin's token
        int align = Math.max(4, device.capabilities().storageOffsetAlignment());
        long stride = Math.ceilDiv(16L, align) * align;                   // each draw's token in its own aligned slot
        var shared = new java.util.ArrayList<AutoCloseable>();
        try (var sampler = Sampler.create(device)) {
            var logits = new GpuBuffer[uploaded];
            for (int i = 0; i < uploaded; i++) {
                rows[i] = values(vocab, r, 6, Precision.FP32);
                logits[i] = buffer(4L * vocab);
                shared.add(logits[i]);
                var b = logits[i];
                int row = i;
                run(e -> { e.upload(b, encode(rows[row], Precision.FP32)); return e.download(b); });
            }
            GpuFence fence;
            try {
                fence = device.fence();
                shared.add(fence);
            } catch (ComputeException e) {
                if (e.code() != ComputeException.Code.UNSUPPORTED) throw e;
                fence = null;
            }
            // draw i: row i % 8, settings i % 4, position 1000 + (i / 32) % 16; token at i * stride of the phase's buffer
            java.util.function.IntFunction<Sampler.Draw> drawOf = i -> new Sampler.Draw(settings[i % settings.length], 1000 + (i / 32) % 16);
            // warm-up: every slot takes every setting once (RING_SLOTS draws recorded before any is submitted), so later
            // phases allocate nothing in the ring
            try (var warm = buffer(stride * Sampler.RING_SLOTS)) {
                for (var st : settings) {
                    var encoders = new java.util.ArrayList<GpuCommandEncoder>();
                    var subs = new java.util.ArrayList<GpuSubmission>();
                    try {
                        for (int k = 0; k < Sampler.RING_SLOTS; k++) {
                            var e = device.encoder();
                            encoders.add(e);
                            try (var t = warm.slice(k * stride, 4)) { sampler.encode(e, logits[k], t, shape, List.of(new Sampler.Draw(st, 5))); }
                        }
                        for (var e : encoders) subs.add(device.queue().submit(e));
                        for (var s : subs) assertTrue(s.await(WAIT));
                    } finally {
                        for (var s : subs) s.close();
                        for (var e : encoders) e.close();
                    }
                }
            }
            var base = sampler.ringStats();
            boolean ring = base.slots() > 0;   // a device without fences has no ring: every draw falls back
            if (ring) assertEquals(Sampler.RING_SLOTS, base.slots(), "the warm-up filled the ring");
            else assertNull(fence, "a device with fences has a ring");
            var phases = new java.util.ArrayList<String>();
            for (int d : new int[] {1, 2, 3, 4, 8, 32}) phases.add("depth-" + d);
            phases.add("level2");
            if (fence != null) phases.add("fence-first");
            else System.out.println("sampler stress " + device.adapter().name() + ": no fences, so no ring and no fence-first phase");
            int[][] repeats = new int[3][];
            long fenceValue = 0;
            for (int rep = 0; rep < repeats.length; rep++) {
                var all = new int[phases.size() * n];
                for (int p = 0; p < phases.size(); p++) {
                    String phase = phases.get(p);
                    var before = sampler.ringStats();
                    try (var tokens = buffer(stride * n)) {
                        var pending = new java.util.ArrayDeque<GpuSubmission>();
                        try {
                            int depth = phase.startsWith("depth-") ? Integer.parseInt(phase.substring(6)) : 0;
                            for (int i = 0; i < n; i++) {
                                if (depth > 0) {
                                    while (pending.size() >= depth) { var s = pending.removeFirst(); assertTrue(s.await(WAIT)); s.close(); }
                                } else if (phase.equals("level2") && i % 16 == 0) {
                                    // the batch before last: everything but the 16 just submitted
                                    while (pending.size() > 16) { var s = pending.removeFirst(); assertTrue(s.await(WAIT)); s.close(); }
                                } else if (phase.equals("fence-first") && i > 0) {
                                    long deadline = System.nanoTime() + WAIT.toNanos();
                                    while (fence.value() < fenceValue) {   // the previous draw's command buffer has signalled
                                        if (System.nanoTime() - deadline > 0) fail("draw " + (i - 1) + " did not signal within " + WAIT);
                                        Thread.onSpinWait();
                                    }
                                }
                                var e = device.encoder();
                                try (var t = tokens.slice(i * stride, 4)) {
                                    sampler.encode(e, logits[i % uploaded], t, shape, List.of(drawOf.apply(i)));
                                } catch (RuntimeException | Error failure) {
                                    e.close();
                                    throw failure;
                                }
                                if (phase.equals("fence-first")) e.signal(fence, ++fenceValue);
                                pending.addLast(device.queue().submit(e));
                                if (phase.equals("fence-first")) {
                                    // retire only what came before the previous draw: that one stays for the next draw to meet
                                    while (pending.size() > 2) { var s = pending.removeFirst(); assertTrue(s.await(WAIT)); s.close(); }
                                }
                            }
                            while (!pending.isEmpty()) { var s = pending.removeFirst(); assertTrue(s.await(WAIT)); s.close(); }
                        } finally {
                            for (var s : pending) s.close();
                        }
                        var got = ByteBuffer.wrap(run(e -> e.download(tokens))).order(ByteOrder.LITTLE_ENDIAN);
                        for (int i = 0; i < n; i++) {
                            var draw = drawOf.apply(i);
                            int row = i % uploaded;
                            int want = expected.computeIfAbsent(List.of(row, i % settings.length, draw.position()),
                                    key -> Sampler.reference(rows[row], 0, vocab, draw));
                            int token = got.getInt((int) (i * stride));
                            assertEquals(want, token, phase + ", repeat " + rep + ", draw " + i + ": the CPU twin's token");
                            all[p * n + i] = token;
                        }
                    }
                    var after = sampler.ringStats();
                    System.out.printf("sampler stress %s repeat %d %s: %d draws; ring %s (this phase: skipped %d, fallbacks %d)%n",
                            device.adapter().name(), rep, phase, n, after, after.skipped() - before.skipped(), after.fallbacks() - before.fallbacks());
                    if (ring) {
                        assertEquals(Sampler.RING_SLOTS, after.slots(), phase);
                        assertEquals(base.allocations(), after.allocations(), phase + ": the ring allocates nothing after the warm-up");
                        boolean slotAlwaysFree = phase.equals("fence-first") || (phase.startsWith("depth-") && Integer.parseInt(phase.substring(6)) <= Sampler.RING_SLOTS);
                        if (slotAlwaysFree) assertEquals(before.fallbacks(), after.fallbacks(), phase + ": a slot is always free, so no fallback");
                    }
                }
                for (int i = 0; i < uploaded; i++) {
                    var b = logits[i];
                    assertArrayEquals(encode(rows[i], Precision.FP32), run(e -> e.download(b)), "repeat " + rep + ": logits row " + i + " unchanged");
                }
                repeats[rep] = all;
            }
            for (int rep = 1; rep < repeats.length; rep++) assertArrayEquals(repeats[0], repeats[rep], "repeat " + rep + "'s tokens equal repeat 0's");
            var end = sampler.ringStats();
            System.out.printf("sampler stress %s VERDICT: %d phases x %d draws x %d repeats, every token the CPU twin's, repeats byte-identical; ring %s%n",
                    device.adapter().name(), phases.size(), n, repeats.length, end);
        } finally {
            for (int i = shared.size() - 1; i >= 0; i--) {
                try { shared.get(i).close(); } catch (Exception e) { throw new IllegalStateException(e); }
            }
        }
    }

    @Test void restrictedSamplingHonorsTiesAndPartialChunks() {
        int vocab = 65549, rows = 5;
        var shape = new Sampler.Shape(rows, vocab, vocab + 11);
        var data = new float[rows * shape.ldl()];
        for (int j = 0; j < vocab; j++) {
            data[j] = (j & 1) == 0 ? -0.0f : 0.0f;
            data[shape.ldl() + j] = j % 64 == 0 ? Float.NaN : Float.NEGATIVE_INFINITY;
            data[2 * shape.ldl() + j] = j >= vocab - 13 ? 10 : j % 7;
            data[3 * shape.ldl() + j] = j % 64 == 39 ? -10 : j % 5;
            data[4 * shape.ldl() + j] = j % 7 == 0 ? Float.NEGATIVE_INFINITY : j;
        }
        try (var sampler = Sampler.create(device)) {
            for (int k : new int[] {2, 13, 39, 40, 64, 65, 257, 1024}) {
                var st = new Sampler.Settings(0.8f, k, 0.95f, 901);
                for (int step = 0; step < 4; step++) {
                    var tokens = sample(sampler, data, shape, st, step);
                    for (int row = 0; row < rows; row++) {
                        assertEquals(Sampler.reference(data, row * shape.ldl(), vocab, new Sampler.Draw(st, step + row)), tokens[row],
                                "top-k " + k + " row " + row + " step " + step);
                    }
                }
            }
        }
    }

    /** Over many steps the draws follow the softmax: each token's frequency within 5 standard deviations. */
    @Test void samplingFollowsTheDistribution() {
        try (var sampler = Sampler.create(device)) {
            float[] logits = {1f, 2f, 0.5f, -1f, 3f, 0f, 2.5f, -3f};
            var st = new Sampler.Settings(1f, 0, 1f, 2024);
            int steps = 3000;   // independent draws: one row each, the same logits
            int[] counts = new int[logits.length];
            float[] rows = new float[steps * logits.length];
            for (int i = 0; i < steps; i++) System.arraycopy(logits, 0, rows, i * logits.length, logits.length);
            try (var gl = buffer(4L * rows.length); var gt = buffer(4L * steps)) {
                byte[] got = run(e -> {
                    e.upload(gl, encode(rows, Precision.FP32));
                    sampler.encode(e, gl, gt, Sampler.Shape.of(steps, logits.length), draws(st, steps, 0));
                    return e.download(gt);
                });
                var b = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
                for (int i = 0; i < steps; i++) counts[b.getInt(4 * i)]++;
            }
            double z = 0;
            for (float l : logits) z += Math.exp(l);
            for (int j = 0; j < logits.length; j++) {
                double pj = Math.exp(logits[j]) / z, sd = Math.sqrt(steps * pj * (1 - pj));
                assertTrue(Math.abs(counts[j] - steps * pj) <= 5 * sd + 1, "token " + j + ": " + counts[j] + " draws, expected " + steps * pj);
            }
        }
    }

    /** W4 (C2.7): 10,000 seeded draws per mode equal the CPU twin, each row of a dispatch at its own position. */
    @Test void tenThousandDrawsPerModeEqualTheTwin() {
        int vocab = 4096, rows = 1000;
        var r = new SplittableRandom(2027);
        float[] logits = values(rows * vocab, r, 4, Precision.FP32);
        var modes = new Sampler.Settings[] {Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 0, 1f, 0x5EED_0001L),
                new Sampler.Settings(1f, 40, 1f, -7L), new Sampler.Settings(0.7f, 0, 0.9f, 1L << 40),
                new Sampler.Settings(1.2f, 50, 0.95f, 11L)};
        try (var sampler = Sampler.create(device)) {
            for (var st : modes) {
                int draws = 0;
                for (int batch = 0; batch < 10; batch++) {
                    int first = batch * 7919;   // positions far apart, as in long contexts
                    int[] got = sample(sampler, logits, Sampler.Shape.of(rows, vocab), st, first);
                    for (int row = 0; row < rows; row++, draws++) {
                        assertEquals(Sampler.reference(logits, row * vocab, vocab, new Sampler.Draw(st, first + row)), got[row],
                                st + " row " + row + " position " + (first + row));
                    }
                }
                assertEquals(10_000, draws);
            }
        }
    }

    /**
     * W4 (C2.7): a row's token doesn't depend on the dispatch around it. The same rows drawn alone, together with rows
     * of every other mode (so the candidate lists hold up to 1024 and take the unfiltered path), and in reverse order
     * give the same tokens; so does the cutoff, which decides them. A coupled drafter's row, the same logits and draw in
     * another dispatch, is the solo case.
     */
    @Test void rowsDrawTheSameTokenAloneBatchedAndReordered() {
        int vocab = 128256;
        var r = new SplittableRandom(77);
        var settings = List.of(Sampler.Settings.greedy(), new Sampler.Settings(0.8f, 0, 1f, 3), new Sampler.Settings(1f, 40, 0.95f, 5),
                new Sampler.Settings(0.7f, 0, 0.9f, 9), new Sampler.Settings(1f, 1024, 1f, 13), new Sampler.Settings(0.9f, 7, 0.5f, 21));
        int rows = settings.size();
        float[] logits = values(rows * vocab, r, 6, Precision.FP32);
        var mixed = new java.util.ArrayList<Sampler.Draw>();
        for (int i = 0; i < rows; i++) mixed.add(new Sampler.Draw(settings.get(i), 4096 + 31 * i));
        try (var sampler = Sampler.create(device)) {
            int[] batched = sample(sampler, logits, Sampler.Shape.of(rows, vocab), mixed);
            float[] reversed = new float[logits.length];
            var reversedDraws = new java.util.ArrayList<Sampler.Draw>();
            for (int i = 0; i < rows; i++) {
                System.arraycopy(logits, (rows - 1 - i) * vocab, reversed, i * vocab, vocab);
                reversedDraws.add(mixed.get(rows - 1 - i));
            }
            int[] backwards = sample(sampler, reversed, Sampler.Shape.of(rows, vocab), reversedDraws);
            for (int i = 0; i < rows; i++) {
                float[] one = Arrays.copyOfRange(logits, i * vocab, (i + 1) * vocab);
                int alone = sample(sampler, one, Sampler.Shape.of(1, vocab), List.of(mixed.get(i)))[0];
                int expect = Sampler.reference(logits, i * vocab, vocab, mixed.get(i));
                assertEquals(expect, alone, "alone: " + mixed.get(i));
                assertEquals(expect, batched[i], "batched: " + mixed.get(i));
                assertEquals(expect, backwards[rows - 1 - i], "reordered: " + mixed.get(i));
            }
        }
    }

    /** W4: the host cost of recording one token's draw, at most 0.2 ms (median of 200, after warm-up). */
    @Test void recordingADrawCostsTheHostLittle() {
        int vocab = 128256;
        try (var sampler = Sampler.create(device); var gl = buffer(4L * vocab); var gt = buffer(4)) {
            for (var st : List.of(new Sampler.Settings(0.8f, 40, 0.95f, 1), new Sampler.Settings(0.8f, 0, 1f, 1))) {
                long[] ns = new long[200];
                for (int round = 0; round < 2; round++) {
                    try (var e = device.encoder()) {
                        for (int i = 0; i < ns.length; i++) {
                            long t0 = System.nanoTime();
                            sampler.encode(e, gl, gt, Sampler.Shape.of(1, vocab), st, i);
                            ns[i] = System.nanoTime() - t0;
                        }
                    }
                }
                Arrays.sort(ns);
                double ms = ns[ns.length / 2] / 1e6;
                System.out.printf("sampler host cost %s %s: %.3f ms per draw (median)%n", device.adapter().name(), st, ms);
                assertTrue(ms <= 0.2, "host cost per draw " + ms + " ms");
            }
        }
    }

    /** The chain stays on the GPU: the sampled token is the next embedding gather's input. */
    @Test void sampledTokensFeedTheEmbedding() {
        int vocab = 64, dim = 32;
        float[] table = new float[vocab * dim];
        for (int i = 0; i < table.length; i++) table[i] = i;
        float[] logits = new float[vocab];
        logits[37] = 10f;
        try (var sampler = Sampler.create(device); var emb = Embedding.create(device, Precision.FP32); var gl = buffer(4L * vocab);
             var gtok = buffer(4); var gtab = buffer(4L * table.length); var gy = buffer(4L * dim)) {
            byte[] got = run(e -> {
                e.upload(gl, encode(logits, Precision.FP32)).upload(gtab, encode(table, Precision.FP32));
                sampler.encode(e, gl, gtok, Sampler.Shape.of(1, vocab), Sampler.Settings.greedy(), 0);
                emb.encode(e, gtok, 1, Embedding.Table.of(vocab, dim, Precision.FP32), gtab, gy, dim);
                return e.download(gy);
            });
            float[] y = decode(got, Precision.FP32, dim);
            for (int j = 0; j < dim; j++) assertEquals(37 * dim + j, y[j]);
        }
    }

    // --- activations and log-sum-exp -------------------------------------------------------------------------------

    /**
     * Optimizer (1.12.0): three AdamW and SGD steps on the GPU bit for bit the Java references, for FP32 and FP16
     * gradients, with and without a GPU-side gradient scale, and the FP16 copy of the parameters (odd n: the last word).
     * Values stay normal (Apple GPUs flush subnormals).
     */
    @Test void optimizerMatchesItsReferenceBitForBit() {
        int n = 100003;
        boolean fp16 = device.capabilities().dataTypes().contains(GpuCapabilities.FP16);
        try (var opt = Optimizer.create(device)) {
            for (var gt : fp16 ? Precision.values() : new Precision[] {Precision.FP32}) for (int kind = 0; kind < 3; kind++) for (boolean scaled : new boolean[] {false, true}) {
                var r = new SplittableRandom(90 + kind * 4 + (scaled ? 1 : 0) + gt.ordinal() * 16);
                float[] p = normals(n, r, 2), m = new float[n], v = new float[n];
                float scale = scaled ? 0.37f : 1f;
                var adam = Optimizer.AdamW.of(1e-3f, 0.01f);
                var sgd = new Optimizer.Sgd(0.05f, 0.9f, kind == 1 ? 0f : 1e-4f, kind == 2);
                try (var gp = buffer(4L * n); var gg = buffer((long) gt.bytes() * n); var gm = buffer(4L * n); var gv = buffer(4L * n);
                     var gs = buffer(4); var gsh = buffer(2L * n + 2)) {
                    run(e -> { e.upload(gp, encode(p, Precision.FP32)).fill(gm, 0).fill(gv, 0).upload(gs, encode(new float[] {scale}, Precision.FP32)); return e.download(gs); });
                    for (int step = 1; step <= 3; step++) {
                        float[] g = normals(n, r, 1);
                        if (gt == Precision.FP16) for (int i = 0; i < n; i++) g[i] = Float.float16ToFloat(Float.floatToFloat16(g[i]));
                        if (kind == 0) Optimizer.adamWReference(p, g, m, v, scale, adam, step); else Optimizer.sgdReference(p, g, m, scale, sgd);
                        final int st = step;
                        byte[][] got = new byte[4][];
                        try (var e = device.encoder()) {
                            e.upload(gg, encode(g, gt));
                            if (kind == 0) opt.adamW(e, gp, gg, gt, gm, gv, scaled ? gs : null, gsh, n, adam, st);
                            else opt.sgd(e, gp, gg, gt, gm, scaled ? gs : null, gsh, n, sgd);
                            var a = e.download(gp); var b = e.download(gm); var c = e.download(gv); var d = e.download(gsh);
                            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            got[0] = a.bytes(); got[1] = b.bytes(); got[2] = c.bytes(); got[3] = d.bytes();
                        }
                        float[] P = decode(got[0], Precision.FP32, n), M = decode(got[1], Precision.FP32, n), V = decode(got[2], Precision.FP32, n);
                        var sh = ByteBuffer.wrap(got[3]).order(ByteOrder.nativeOrder());
                        String what = (kind == 0 ? "AdamW" : kind == 1 ? "SGD" : "SGD nesterov") + " " + gt + " grads" + (scaled ? ", scaled" : "") + ", step " + step;
                        for (int i = 0; i < n; i++) {
                            assertEquals(Float.floatToIntBits(p[i]), Float.floatToIntBits(P[i]), what + ": p[" + i + "]");
                            assertEquals(Float.floatToIntBits(m[i]), Float.floatToIntBits(M[i]), what + ": m[" + i + "]");
                            if (kind == 0) assertEquals(Float.floatToIntBits(v[i]), Float.floatToIntBits(V[i]), what + ": v[" + i + "]");
                            assertEquals(Float.floatToFloat16(p[i]), sh.getShort(2 * i), what + ": the FP16 copy of p[" + i + "]");
                        }
                    }
                }
            }
        }
    }

    /** Values of magnitude in [2^-8 spread, spread], random signs: normal through an optimizer's arithmetic. */
    static float[] normals(int n, SplittableRandom r, double spread) {
        float[] v = new float[n];
        for (int i = 0; i < n; i++) v[i] = (float) ((r.nextBoolean() ? 1 : -1) * spread * (0x1p-8 + r.nextDouble() * (1 - 0x1p-8)));
        return v;
    }

    /**
     * CrossEntropy (1.12.0): the loss of each row and the gradient, against double from the same logits, within the
     * log-sum-exp's bound carried through; ignored rows exactly 0; in place and loss-only; a bad target fails.
     */
    @Test void crossEntropyWithinItsBound() {
        final double U = 0x1p-24;
        var r = new SplittableRandom(80);
        try (var ce = CrossEntropy.create(device)) {
            for (int vocab : new int[] {300, 128256}) for (int mode = 0; mode < 3; mode++) {   // gradient, in place, loss only
                int rows = 6, ld = vocab + (mode == 0 ? 5 : 0);
                float[] logits = values(rows * ld, r, 8, Precision.FP32);
                int[] targets = {0, vocab - 1, CrossEntropy.IGNORE, r.nextInt(vocab), r.nextInt(vocab), 7 % vocab};
                float scale = 1f / 5;
                var s = new CrossEntropy.Shape(rows, vocab, ld, ld);
                byte[][] got = new byte[2][];
                try (var gl = buffer(4L * logits.length); var gt = buffer(4L * rows); var gloss = buffer(4L * rows);
                     var gd = device.allocate(gl.descriptor()); var e = device.encoder()) {
                    e.fill(gd, 0).upload(gl, encode(logits, Precision.FP32)).upload(gt, ints(targets));
                    ce.encode(e, gl, gt, gloss, mode == 0 ? gd : mode == 1 ? gl : null, scale, s);
                    var a = e.download(gloss); var b = e.download(mode == 1 ? gl : gd);
                    try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                    got[0] = a.bytes(); got[1] = b.bytes();
                }
                float[] loss = decode(got[0], Precision.FP32, rows), dl = decode(got[1], Precision.FP32, logits.length);
                double worstLoss = 0, worstGrad = 0;
                for (int row = 0; row < rows; row++) {
                    int off = row * ld, t = targets[row];
                    double mx = Double.NEGATIVE_INFINITY;
                    for (int j = 0; j < vocab; j++) mx = Math.max(mx, logits[off + j]);
                    double sum = 0, dev = 0;
                    for (int j = 0; j < vocab; j++) { sum += Math.exp(logits[off + j] - mx); dev = Math.max(dev, mx - logits[off + j]); }
                    double lse = mx + Math.log(sum);
                    double dLse = U * Math.abs(mx) + (vocab + 10 + 2 * dev) * U + 4 * Math.ulp((float) Math.log(sum));
                    double exactLoss = CrossEntropy.lossExact(logits, off, vocab, t);
                    if (t == CrossEntropy.IGNORE) assertEquals(0f, loss[row], "ignored row's loss");
                    else {
                        double bound = dLse + U * (Math.abs(exactLoss) + Math.abs(logits[off + t])) + 0x1p-126;
                        assertTrue(Math.abs(loss[row] - exactLoss) <= bound, "loss[" + row + "] = " + loss[row] + ", exact " + exactLoss + ", bound " + bound);
                        worstLoss = Math.max(worstLoss, Math.abs(loss[row] - exactLoss) / bound);
                    }
                    if (mode == 2) continue;
                    for (int j = 0; j < vocab; j++) {
                        float g = dl[off + j];
                        if (t == CrossEntropy.IGNORE) { assertEquals(0f, g, "ignored row's gradient"); continue; }
                        double x = logits[off + j] - lse, p = Math.exp(x), exact = scale * (p - (j == t ? 1 : 0));
                        double bound = Math.abs(scale) * (p * (dLse + U * Math.abs(x) + (8 + 4 * Math.abs(x)) * U) * 1.01 + U * Math.abs(p - (j == t ? 1 : 0)))
                                + U * Math.abs(exact) + 0x1p-126;
                        double err = Math.abs(g - exact);
                        assertTrue(err <= bound, "dl[" + row + "][" + j + "] = " + g + ", exact " + exact + ", bound " + bound + " (vocab " + vocab + ")");
                        worstGrad = Math.max(worstGrad, err / bound);
                    }
                }
                if (vocab == 128256 && mode < 2)
                    System.out.printf("cross-entropy %s on %s: worst loss error/bound %.3g, gradient %.3g%n", mode == 1 ? "in place" : "", device.adapter().name(), worstLoss, worstGrad);
            }
            try (var gl = buffer(4L * 40); var gt = buffer(4); var gloss = buffer(4); var gd = buffer(4L * 40)) {
                var ex = assertThrows(ComputeException.class, () -> run(e -> {
                    e.upload(gt, ints(new int[] {40}));
                    ce.encode(e, gl, gt, gloss, gd, 1f, CrossEntropy.Shape.of(1, 40));
                    return e.download(gloss);
                }));
                assertEquals(ComputeException.Code.KERNEL_ERROR, ex.code());
            }
        }
    }

    /**
     * Norms.backward (1.12.0): dv, and the weight and bias gradients accumulated over the rows, against the backward
     * pass in double from the same v, w and dy, within the contract's bound; with and without accumulation into dv.
     */
    @Test void normBackwardWithinItsBound() {
        final double U = 0x1p-24;
        for (var in : Precision.values()) {
            if (in == Precision.FP16 && !device.capabilities().dataTypes().contains(GpuCapabilities.FP16)) continue;
            try (var norms = Norms.create(device, in, Precision.FP32)) {
                for (var kind : Norms.Kind.values()) for (int[] shape : new int[][] {{37, 300}, {5, 4096}, {40, 1}, {3, 7}}) for (int mode = 0; mode < 2; mode++) {
                    int rows = shape[0], n = shape[1], ldv = n + 3, lddy = n + 1, lddv = n + 5;
                    boolean accumulate = mode == 1;
                    var r = new SplittableRandom(70 + rows * 7 + n + mode);
                    float[] v = values(rows * ldv, r, 4, in), w = values(n, r, 2, Precision.FP32), dy = values(rows * lddy, r, 3, Precision.FP32);
                    float[] dv0 = values(rows * lddv, r, 1, Precision.FP32), dw0 = values(n, r, 1, Precision.FP32), db0 = values(n, r, 1, Precision.FP32);
                    float eps = 1e-5f;
                    var s = new Norms.BackwardShape(rows, n, ldv, lddy, lddv, eps);
                    boolean layer = kind == Norms.Kind.LAYER;
                    byte[][] got = new byte[3][];
                    try (var gv = buffer(in.bytes() * (long) v.length); var gw = buffer(4L * n); var gdy = buffer(4L * dy.length); var gdv = buffer(4L * dv0.length);
                         var gdw = buffer(4L * n); var gdb = buffer(4L * n); var e = device.encoder()) {
                        e.upload(gv, encode(v, in)).upload(gw, encode(w, Precision.FP32)).upload(gdy, encode(dy, Precision.FP32))
                                .upload(gdv, encode(dv0, Precision.FP32)).upload(gdw, encode(dw0, Precision.FP32)).upload(gdb, encode(db0, Precision.FP32));
                        norms.backward(e, kind, gv, gw, gdy, gdv, gdw, layer ? gdb : null, s, accumulate);
                        var a = e.download(gdv); var b = e.download(gdw); var c = e.download(gdb);
                        try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                        got[0] = a.bytes(); got[1] = b.bytes(); got[2] = c.bytes();
                    }
                    float[] gdv = decode(got[0], Precision.FP32, dv0.length), gdw = decode(got[1], Precision.FP32, n), gdb = decode(got[2], Precision.FP32, n);
                    double[] dwSum = new double[n], dwAbs = new double[n], dbSum = new double[n], dbAbs = new double[n];
                    double worst = 0, eInv = (n / 256.0 + 16) * U, k = n / 256.0 + 16;
                    for (int row = 0; row < rows; row++) {
                        double[] dwRow = new double[n], dbRow = new double[n];
                        double[] exact = Norms.backwardExact(kind, v, row * ldv, n, w, dy, row * lddy, eps, dwRow, dbRow);
                        double mean = 0, absV = 0, var = 0;
                        if (layer) { for (int j = 0; j < n; j++) mean += v[row * ldv + j]; mean /= n; }
                        for (int j = 0; j < n; j++) { double d = v[row * ldv + j] - mean; var += d * d; absV += Math.abs(v[row * ldv + j]); }
                        double inv = 1 / Math.sqrt(var / n + eps), sAbsG = 0, sAbsGX = 0;
                        for (int j = 0; j < n; j++) {
                            double g = (double) w[j] * dy[row * lddy + j], xh = (v[row * ldv + j] - mean) * inv;
                            sAbsG += Math.abs(g); sAbsGX += Math.abs(g * xh);
                        }
                        double dMean = layer ? k * U * absV / n : 0;
                        for (int j = 0; j < n; j++) {
                            double g = (double) w[j] * dy[row * lddy + j], xh = (v[row * ldv + j] - mean) * inv;
                            double terms = Math.abs(g) + (layer ? sAbsG / n : 0) + Math.abs(xh) * sAbsGX / n;
                            double bound = inv * (terms * (4 * eInv + k * U) + inv * dMean * (sAbsGX / n + Math.abs(xh) * sAbsG / n) * 2) * 1.01 + 0x1p-126;
                            double want = exact[j] + (accumulate ? dv0[row * lddv + j] : 0);
                            if (accumulate) bound += U * (Math.abs(want) + Math.abs(exact[j]));
                            double err = Math.abs(gdv[row * lddv + j] - want);
                            assertTrue(err <= bound, kind + " " + in + " dv[" + row + "][" + j + "] = " + gdv[row * lddv + j] + ", exact " + want + ", bound " + bound + " (n " + n + ")");
                            worst = Math.max(worst, err / bound);
                            dwSum[j] += dwRow[j]; dwAbs[j] += Math.abs(dwRow[j]) * (1 + 2 * eInv / U * U) + Math.abs(dy[row * lddy + j]) * inv * dMean;
                            dbSum[j] += dbRow[j]; dbAbs[j] += Math.abs(dbRow[j]);
                        }
                    }
                    for (int j = 0; j < n; j++) {
                        double want = dw0[j] + dwSum[j];
                        double bound = (rows + k) * U * (dwAbs[j] + Math.abs(dw0[j])) + 4 * eInv * dwAbs[j] + 0x1p-126;
                        assertTrue(Math.abs(gdw[j] - want) <= bound, kind + " " + in + " dWeight[" + j + "] = " + gdw[j] + ", exact " + want + ", bound " + bound);
                        if (layer) {
                            double wb = db0[j] + dbSum[j], bb = (rows + 2) * U * (dbAbs[j] + Math.abs(db0[j])) + 0x1p-126;
                            assertTrue(Math.abs(gdb[j] - wb) <= bb, kind + " " + in + " dBias[" + j + "] = " + gdb[j] + ", exact " + wb + ", bound " + bb);
                        }
                    }
                    if (n == 4096 && mode == 0) System.out.printf("norm backward %s %s v on %s: worst dv error/bound %.3g%n", kind, in, device.adapter().name(), worst);
                }
            }
        }
    }

    /**
     * The activations' backward passes (1.12.0) against their derivatives in double, within bounds carried through
     * each step of the kernels' arithmetic (absolute: the derivatives cross zero).
     */
    @Test void activationGradientsWithinTheirBound() {
        var r = new SplittableRandom(55);
        int n = 20000;
        float[] x = values(n, r, 12, Precision.FP32), dy = values(n, r, 3, Precision.FP32);
        x[0] = -1.2784645f; x[1] = -0.7517916f; x[2] = 0f; x[3] = -0f; x[4] = 40f; x[5] = -40f; x[6] = Float.MIN_NORMAL;
        final double E = 0x1p-24;
        try (var ew = Activations.create(device); var gx = buffer(4L * n); var gd = buffer(4L * n); var gy = buffer(4L * n)) {
            var v = StridedView.contiguous(n);
            for (var op : new Activations.Binary[] {Activations.Binary.SILU_BACKWARD, Activations.Binary.GELU_BACKWARD, Activations.Binary.RELU_BACKWARD}) {
                float[] y = decode(run(e -> {
                    e.upload(gx, encode(x, Precision.FP32)).upload(gd, encode(dy, Precision.FP32));
                    ew.binary(e, op, gx, v, gd, v, gy, v);
                    return e.download(gy);
                }), Precision.FP32, n);
                double worst = 0;
                for (int i = 0; i < n; i++) {
                    double a = x[i], g = dy[i], exact, bound;
                    if (op == Activations.Binary.RELU_BACKWARD) {
                        assertEquals(Float.floatToIntBits(Activations.apply(op, x[i], dy[i])), Float.floatToIntBits(y[i]), "relu backward at " + a);
                        continue;
                    }
                    if (op == Activations.Binary.SILU_BACKWARD) {
                        double s = 1 / (1 + Math.exp(-a)), q = 1 - s, w = a * q, z = 1 + w, t = s * z;
                        exact = g * t;
                        double es = s * (7 + 2 * Math.abs(a)) * 2 * E + 0x1p-126;   // sigmoid, absolute
                        double eq = es + Math.abs(q) * E;
                        double ew2 = Math.abs(a) * eq + Math.abs(w) * E;
                        double ez = ew2 + Math.abs(z) * E;
                        double et = Math.abs(z) * es + s * ez + Math.abs(t) * E;
                        bound = Math.abs(g) * et * 1.01 + Math.abs(exact) * E + 0x1p-126;
                    } else {
                        double c = Math.sqrt(2 / Math.PI), k = 0.044715;
                        double u = c * (a + k * a * a * a), du = c * (1 + 3 * k * a * a);
                        double t = Math.tanh(u), A = 0.5 * (1 + t), B = 0.5 * a * (1 - t * t) * du;
                        exact = g * (A + B);
                        double eu = c * (Math.abs(a) + k * Math.abs(a * a * a)) * 4 * E;     // u's roundings, absolute
                        double uu = Math.min(Math.abs(u), 30);
                        double e2 = Math.exp(2 * Math.min(u, 40));
                        double relE = (4 + 4 * uu) * 2 * E + 2 * eu;                           // exp(2u), relative
                        double frac = 2 / (e2 + 1);
                        double et = frac * (relE * e2 / (e2 + 1) + 6 * E) + E;                // t, absolute
                        double eA = 0.5 * (et + Math.abs(1 + t) * E);
                        double e1t = 2 * Math.abs(t) * et + 2 * E;
                        double eB = Math.abs(0.5 * a * du) * (e1t + Math.abs(1 - t * t) * 6 * E) + Math.abs(B) * 4 * E;
                        bound = Math.abs(g) * (eA + eB + (Math.abs(A) + Math.abs(B)) * E) * 1.01 + Math.abs(exact) * E + 0x1p-126;
                    }
                    double err = Math.abs(y[i] - exact);
                    assertTrue(err <= bound, op + "(" + a + ", " + g + ") = " + y[i] + ", exact " + exact + ", bound " + bound);
                    worst = Math.max(worst, err / bound);
                }
                if (op != Activations.Binary.RELU_BACKWARD)
                    System.out.printf("activation gradient %s on %s: worst error/bound %.3g%n", op, device.adapter().name(), worst);
            }
        }
    }

    @Test void activationsWithinTheirBound() {
        var r = new SplittableRandom(5);
        int n = 20000;
        float[] a = values(n, r, 12, Precision.FP32), b = values(n, r, 3, Precision.FP32);
        try (var ew = Activations.create(device); var ga = buffer(4L * n); var gb = buffer(4L * n); var gy = buffer(4L * n)) {
            var v = StridedView.contiguous(n);
            for (Object op : new Object[] {Activations.Unary.SILU, Activations.Unary.GELU, Activations.Binary.SWIGLU}) {
                byte[] got = run(e -> {
                    e.upload(ga, encode(a, Precision.FP32)).upload(gb, encode(b, Precision.FP32));
                    if (op instanceof Activations.Unary u) ew.unary(e, u, ga, v, gy, v); else ew.binary(e, (Activations.Binary) op, ga, v, gb, v, gy, v);
                    return e.download(gy);
                });
                float[] y = decode(got, Precision.FP32, n);
                double worst = 0;
                for (int i = 0; i < n; i++) {
                    double x = a[i], exact;
                    if (op == Activations.Unary.SILU) exact = x / (1 + Math.exp(-x));
                    else if (op == Activations.Unary.GELU) exact = 0.5 * x * (1 + Math.tanh(Math.sqrt(2 / Math.PI) * (x + 0.044715 * x * x * x)));
                    else exact = x / (1 + Math.exp(-x)) * b[i];
                    double u = Math.sqrt(2 / Math.PI) * (x + 0.044715 * x * x * x);
                    double bound = op == Activations.Unary.GELU ? (8 + 4 * Math.min(Math.abs(u), 30)) * Math.ulp((float) exact) + Math.abs(x) * 0x1p-22
                            : (8 + 2 * Math.abs(x)) * Math.ulp((float) exact) + 1e-37;
                    assertTrue(Math.abs(y[i] - exact) <= bound, op + "(" + x + ") = " + y[i] + ", exact " + exact);
                    worst = Math.max(worst, Math.abs(y[i] - exact) / Math.ulp((float) exact));
                }
                System.out.println("activation " + op + " on " + device.adapter().name() + ": worst " + worst + " ULP");
            }
        }
    }

    @Test void logSumExpWithinItsBound() {
        // one chunk, one past a chunk of 4096, and many chunks (1.10.1)
        for (int n : new int[] {300, 4097, 50000}) logSumExpWithinItsBound(n);
    }

    void logSumExpWithinItsBound(int n) {
        var r = new SplittableRandom(6 + n);
        int rows = 5;
        float[] x = values(rows * n, r, 20, Precision.FP32);
        for (int j = 0; j < n; j++) x[3 * n + j] = Float.NEGATIVE_INFINITY;   // a row of -infinity
        x[4 * n + 7] = Float.NaN;
        try (var reduce = Reduce.create(device); var gx = buffer(4L * x.length); var gy = buffer(4L * rows)) {
            byte[] got = run(e -> {
                e.upload(gx, encode(x, Precision.FP32));
                reduce.logSumExp(e, gx, StridedView.matrix(rows, n), gy, StridedView.contiguous(rows));
                return e.download(gy);
            });
            float[] y = decode(got, Precision.FP32, rows);
            for (int row = 0; row < rows; row++) {
                double exact = Reduce.logSumExpExact(x, row * n, n);
                if (row == 3) { assertEquals(Float.NEGATIVE_INFINITY, y[row]); continue; }
                if (row == 4) { assertTrue(Float.isNaN(y[row])); continue; }
                double bound = 0x1p-24 * 20 + (n + 10 + 2 * 40) * 0x1p-24 + 4 * Math.ulp((float) Math.log(n));
                assertTrue(Math.abs(y[row] - exact) <= bound, "lse n " + n + " row " + row + " = " + y[row] + ", exact " + exact);
            }
        }
    }

    /** GPU microseconds per run of {@code body}: an untimed round, then the best of 4 rounds of about 20 ms. */
    double micros(java.util.function.Consumer<GpuCommandEncoder> body) {
        return GpuBenchmark.measure(device, body).gpuMicros();
    }

    /** Whole encodes on tied and varied logits. A fast prefilter can depend on their distribution. */
    @Test void topKBenchmark() {
        Assumptions.assumeTrue(Boolean.getBoolean("inference.benchmark"));
        int vocab = Integer.getInteger("sampler.benchVocab", 128256);
        var shape = Sampler.Shape.of(1, vocab);
        var st = new Sampler.Settings(0.8f, Integer.getInteger("sampler.benchK", 40), 0.95f, 1);
        int k = st.topK() == 0 ? Math.min(vocab, Sampler.MAX_K) : st.topK();
        try (var sampler = Sampler.create(device); var gl = buffer(4L * vocab); var gt = buffer(4)) {
            for (String pattern : new String[] {"tied", "varied", "skewed", "concentrated", "weak-bound", "ascending"}) {
                var data = new float[vocab];
                var random = new SplittableRandom(4329);
                for (int i = 0; i < vocab; i++) {
                    data[i] = switch (pattern) {
                        case "tied" -> 0f;
                        case "ascending" -> i;
                        case "concentrated" -> i >= 1024 && i < 2048 ? i % 7 : Float.NEGATIVE_INFINITY;
                        case "weak-bound" -> i == k - 1 || i / 1024 % k == 0
                                ? -12f : (float) random.nextDouble(-6, 6);
                        case "skewed" -> i % 64 == 39 ? -12f : (float) random.nextDouble(-6, 6);
                        default -> (float) random.nextDouble(-6, 6);
                    };
                }
                run(e -> { e.upload(gl, encode(data, Precision.FP32)); return e.download(gl); });
                double best = micros(e -> sampler.encode(e, gl, gt, shape, st, 0));
                System.out.printf("sampler-benchmark %s vocab=%d k=%d %s %.2f us%n", device.adapter().name(), vocab, st.topK(), pattern, best);
            }
        }
    }

    /** -Dinference.benchmark=true: a decode step's kernels at llama-like sizes. */
    @Test void benchmark() {
        Assumptions.assumeTrue(Boolean.getBoolean("inference.benchmark"), "set -Dinference.benchmark=true");
        int dim = 4096, heads = 32, headDim = 128, vocab = 128256;
        try (var norms = Norms.create(device, Precision.FP16, Precision.FP16); var rope = Rope.create(device, Precision.FP16, Precision.FP16);
             var emb = Embedding.create(device, Precision.FP16); var sampler = Sampler.create(device); var reduce = Reduce.create(device);
             var gx = buffer(2L * dim * 512); var gr = buffer(2L * dim * 512); var gw = buffer(4L * dim); var gy = buffer(2L * dim * 512);
             var gq = buffer(2L * heads * headDim * 512); var gpos = buffer(4L * 512); var gtab = buffer(4L * 8192 * headDim);
             var gl = buffer(4L * vocab); var gtok = buffer(4); var gemb = buffer(2L * vocab * dim); var glse = buffer(4)) {
            var table = Rope.Table.standard(8192, headDim, 500000);
            run(e -> { e.fill(gx, 0x3C003C00).fill(gr, 0x3C003C00).fill(gw, Float.floatToRawIntBits(1f)).fill(gq, 0x3C003C00).fill(gpos, 7)
                    .upload(gtab, table.bytes()).fill(gl, 0).fill(gtok, 5).fill(gemb, 0x3C003C00); return e.download(gtok); });
            for (int tokens : new int[] {1, 512}) {
                var ns = Norms.Shape.of(tokens, dim, 1e-5f);
                double rms = micros(e -> norms.encode(e, Norms.Kind.RMS, gx, gr, gx, gw, null, gy, ns));
                var rs = Rope.Shape.of(tokens, heads, headDim, Rope.Layout.HALVES);
                double ro = micros(e -> rope.encode(e, gq, gpos, table, gtab, gq, rs));
                System.out.printf("inference %s tokens=%d: add+RMSNorm(%d) %.1f us, RoPE(%dx%d) %.1f us%n", device.adapter().name(), tokens, dim, rms, heads, headDim, ro);
            }
            double gather = micros(e -> emb.encode(e, gtok, 1, Embedding.Table.of(vocab, dim, Precision.FP16), gemb, gy, dim));
            double lse = micros(e -> reduce.logSumExp(e, gl, StridedView.matrix(1, vocab), glse, StridedView.contiguous(1)));
            var shape = Sampler.Shape.of(1, vocab);
            double greedy = micros(e -> sampler.encode(e, gl, gtok, shape, Sampler.Settings.greedy(), 0));
            double temp = micros(e -> sampler.encode(e, gl, gtok, shape, new Sampler.Settings(0.8f, 0, 1f, 1), 0));
            double topk = micros(e -> sampler.encode(e, gl, gtok, shape, new Sampler.Settings(0.8f, 40, 0.95f, 1), 0));
            System.out.printf("inference %s vocab=%d: embedding row %.1f us, log-sum-exp %.1f us, sample greedy %.1f us, temperature %.1f us, top-k 40 + top-p %.1f us%n",
                    device.adapter().name(), vocab, gather, lse, greedy, temp, topk);
            if (device.capabilities().timestamps()) {
                for (var st : new Sampler.Settings[] {new Sampler.Settings(0.8f, 40, 0.95f, 1), new Sampler.Settings(0.8f, 0, 1f, 1)}) {
                    try (var e = device.encoder()) {
                        e.profile();
                        for (int i = 0; i < 50; i++) sampler.encode(e, gl, gtok, shape, st, 0);
                        try (var sub = device.queue().submit(e)) {
                            assertTrue(sub.await(WAIT));
                            var times = new java.util.TreeMap<String, Double>();
                            for (var d : sub.dispatchTimings()) times.merge(d.label(), d.time().toNanos() / 1e3 / 50, Double::sum);
                            System.out.println("inference stages " + st + ": " + times);
                        }
                    }
                }
            }
        }
    }
}
