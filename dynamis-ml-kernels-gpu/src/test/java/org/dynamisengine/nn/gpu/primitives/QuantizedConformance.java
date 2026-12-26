package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.kernels.Cast;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.KitOptions;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.*;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.time.Duration;
import java.util.EnumSet;
import java.util.List;
import java.util.SplittableRandom;
import static org.junit.jupiter.api.Assertions.*;

/** Quantized weights on a real device (1.9.0): the GPU quantizer and dequantizer bit for bit against the CPU's. */
abstract class QuantizedConformance {
    protected abstract GpuProvider provider();
    protected GpuDevice device;
    static final Duration WAIT = Duration.ofSeconds(60);

    @BeforeEach void open() { device = provider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    static byte[] bytes(float[] f) { var b = ByteBuffer.allocate(4 * f.length).order(ByteOrder.LITTLE_ENDIAN); for (float v : f) b.putFloat(v); return b.array(); }

    /** Weights with awkward blocks: ties at half a step, zero blocks, a lone extreme, equal magnitudes of both signs. */
    static float[] weights(QuantizedMatrix m, SplittableRandom r) {
        int n = m.rows() * m.cols();
        float[] x = new float[n];
        for (int i = 0; i < n; i++) {
            int block = i / m.block(), kind = block % 6;
            double v = r.nextDouble() * 2 - 1;
            x[i] = switch (kind) {
                case 0 -> (float) v;
                case 1 -> (float) (v * 1e-3);
                case 2 -> 0f;                                            // an all-zero block
                case 3 -> i % m.block() == 5 ? 100f : (float) v;         // a lone extreme
                case 4 -> (i % 2 == 0 ? 1 : -1) * (float) Math.rint(v * 16) / 16f;   // many ties, equal magnitudes
                default -> (float) (v * 3e4);
            };
        }
        return x;
    }

    /** pack gives the CPU encoder's bytes and unpack its values, for every format and block size. */
    @Test void packsAndUnpacksBitForBit() {
        var r = new SplittableRandom(17);
        try (var q = Quantize.create(device)) {
            for (var format : Format.values()) {
                for (int block : format.kQuant() ? new int[] {256} : new int[] {32, 64, 128}) {
                    for (int[] shape : new int[][] {{7, 3 * block}, {64, 4 * block}, {1, block}}) {
                        var m = new QuantizedMatrix(format, block, shape[0], shape[1]);
                        float[] x = weights(m, r);
                        byte[] expected = m.quantize(x);
                        float[] values = m.dequantize(expected);
                        byte[] packed, unpacked, unpacked16;
                        try (var gx = buffer(4L * x.length); var gp = buffer(m.bytes()); var gy = buffer(4L * x.length);
                             var gh = buffer(2L * x.length); var e = device.encoder()) {
                            e.upload(gx, bytes(x)).fill(gp, 0xDEADBEEF).fill(gh, 0xDEADBEEF);
                            if (format.kQuant()) e.upload(gp, expected);   // no GPU encoder: unpack the CPU's blocks
                            else q.pack(e, gx, m, gp);
                            q.unpack(e, m, gp, gy);
                            q.unpackF16(e, m, gp, gh);
                            var rp = e.download(gp); var ry = e.download(gy); var rh = e.download(gh);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                            packed = rp.bytes(); unpacked = ry.bytes(); unpacked16 = rh.bytes();
                        }
                        String what = format + "/" + block + " " + shape[0] + "x" + shape[1];
                        int differ = 0, first = -1;
                        for (int i = 0; i < expected.length; i++) if (packed[i] != expected[i]) { differ++; if (first < 0) first = i; }
                        assertEquals(0, differ, what + ": bytes differing from QuantizedMatrix.quantize, first at " + first);
                        var got = ByteBuffer.wrap(unpacked).order(ByteOrder.LITTLE_ENDIAN);
                        for (int i = 0; i < values.length; i++)
                            assertEquals(Float.floatToRawIntBits(values[i]), Float.floatToRawIntBits(got.getFloat(4 * i)), what + ": value " + i);
                        // unpackF16 (1.15.0): each value rounded once to FP16, as Float.floatToFloat16
                        var got16 = ByteBuffer.wrap(unpacked16).order(ByteOrder.LITTLE_ENDIAN);
                        for (int i = 0; i < values.length; i++)
                            assertEquals(Float.floatToFloat16(values[i]), got16.getShort(2 * i), what + ": FP16 value " + i);
                    }
                }
            }
        }
    }

    /**
     * unpackF16 (1.15.0) gives the same FP16 bits as unpack followed by Cast, and as Float.floatToFloat16 of
     * QuantizedMatrix.dequantize, for every format over weights at three scales. The scales are chosen so that the
     * dequantized values reach exact FP16 ties, FP16 subnormals and finite values beyond FP16's range, and the test
     * counts each, failing if any of the three never occurred. All 18 format and scale pairs run: the large scale for
     * Q4M uses values spread over [30000, 70000], since Gaussian values that large give a block minimum (Q4M's offset)
     * below FP16's range, which quantize rejects.
     */
    @Test void unpackF16MatchesUnpackThenCast() {
        var r = new SplittableRandom(1615);
        long ties = 0, subnormals = 0, overflows = 0, compared = 0;
        int pairs = 0;
        try (var q = Quantize.create(device); var cast = Cast.create(device)) {
            for (var format : Format.values()) {
                for (double scale : new double[] {0.02, 1e-5, 2e4}) {
                    var m = new QuantizedMatrix(format, format.kQuant() ? 256 : 32, 64, 4096);
                    int count = m.rows() * m.cols();
                    float[] x = new float[count];
                    boolean spread = format == Format.Q4M && scale > 1;
                    for (int i = 0; i < count; i++)
                        x[i] = spread ? 30000f + 40000f * ((i * 37) % 101) / 100f : (float) (r.nextGaussian() * scale);
                    byte[] packed = m.quantize(x);   // every pair must quantize; an exception fails the test
                    pairs++;
                    float[] values = m.dequantize(packed);
                    byte[] viaCast, direct;
                    try (var gp = buffer(m.bytes()); var g32 = buffer(4L * count); var g16a = buffer(2L * count); var g16b = buffer(2L * count);
                         var e = device.encoder()) {
                        var view = org.dynamisengine.gpu.api.compute.kit.StridedView.contiguous(count);
                        e.upload(gp, packed.length % 4 == 0 ? packed : java.util.Arrays.copyOf(packed, (packed.length + 3) & ~3))
                                .fill(g16a, 0xDEADBEEF).fill(g16b, 0xDEADBEEF);
                        q.unpack(e, m, gp, g32);
                        cast.cast(e, Cast.Type.FP32, Cast.Type.FP16, g32, view, g16a, view);
                        q.unpackF16(e, m, gp, g16b);
                        var ra = e.download(g16a); var rb = e.download(g16b);
                        try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                        viaCast = ra.bytes(); direct = rb.bytes();
                    }
                    var ba = ByteBuffer.wrap(viaCast).order(ByteOrder.LITTLE_ENDIAN);
                    var bb = ByteBuffer.wrap(direct).order(ByteOrder.LITTLE_ENDIAN);
                    String what = format + " at scale " + scale;
                    for (int i = 0; i < count; i++) {
                        short want = Float.floatToFloat16(values[i]);
                        assertEquals(want, ba.getShort(2 * i), what + ": unpack + Cast, element " + i + " (" + values[i] + ")");
                        assertEquals(want, bb.getShort(2 * i), what + ": unpackF16, element " + i + " (" + values[i] + ")");
                        float v = Math.abs(values[i]);
                        if (v >= 65520f) overflows++;   // rounds to infinity
                        else if (v != 0 && v < 0x1p-14f) {
                            subnormals++;
                            double units = v * 0x1p24;
                            if (units - Math.floor(units) == 0.5) ties++;
                        } else if (v >= 0x1p-14f && (Float.floatToRawIntBits(v) & 0x1FFF) == 0x1000) ties++;
                    }
                    compared += count;
                }
            }
        }
        System.out.printf("unpackF16 on %s: %d format/scale pairs, %d values bit for bit, %d ties, %d FP16 subnormals, %d overflows%n",
                device.adapter().name(), pairs, compared, ties, subnormals, overflows);
        assertEquals(3 * Format.values().length, pairs, "format and scale pairs run");
        assertTrue(ties > 0, "no FP16 ties exercised");
        assertTrue(subnormals > 0, "no FP16 subnormals exercised");
        assertTrue(overflows > 0, "no FP16 overflow exercised");
    }

    static byte[] halfBytes(short[] h) {
        var b = ByteBuffer.allocate(2 * (h.length + (h.length & 1))).order(ByteOrder.LITTLE_ENDIAN);
        for (short v : h) b.putShort(v);
        return b.array();
    }

    /** Activations of {@code input} (FP16 or BF16) as raw bits, random in [-1, 1]. */
    static short[] activations(GemmF16.Input input, int count, SplittableRandom r) {
        short[] h = new short[count];
        for (int i = 0; i < count; i++) {
            float v = (float) (r.nextDouble() * 2 - 1);
            h[i] = input == GemmF16.Input.BF16 ? Cast.floatToBf16(v) : Float.floatToFloat16(v);
        }
        return h;
    }

    /** Runs {@code body} once per thread mapping the device has (16, and 32 paired where it fits): mappings give the same bits. */
    protected void forEachMapping(Runnable body) {
        int saved = QuantizedGemm.threadsOverride;
        try {
            for (int threads : QuantizedGemm.pairedFits(device.capabilities()) ? new int[] {16, 32} : new int[] {16}) {
                QuantizedGemm.threadsOverride = threads;
                body.run();
            }
        } finally {
            QuantizedGemm.threadsOverride = saved;
        }
    }

    /**
     * Contract v2 C2.1 in every thread mapping: SKINNY equals the order's CPU twin bit for bit at both k of the 8B
     * decode projections, in every rows tier (m = 1, 4, 16), on decode-like operands with activation outliers. The
     * mapping is outside the contract, so this check is what lets a mapping change (per device, or for speed) without
     * re-qualifying the order. W5 (Larry, 2026-12-11): row groups of R = 0 (the rows tier), 2, 4 (the default) and 8, a
     * partial last group (m = 7), and both reduction trees: the default (the shuffle tree for more than one row under
     * the 32-thread mapping) and the group-memory tree forced.
     */
    @Test void skinnyEveryMappingEqualsTheC21Order() {
        int savedRows = QuantizedGemm.rowsPerLoad;
        String savedVariant = QuantizedGemm.skinnyVariant;
        try {
        for (String variant : new String[] {null, ""}) {   // null: the default tree; "": the group-memory tree
        QuantizedGemm.skinnyVariant = variant;
        for (int rowsPerLoad : new int[] {0, 2, 4, 8}) {   // row groups of R rows per weight load (0: the rows tier)
        QuantizedGemm.rowsPerLoad = rowsPerLoad;
        forEachMapping(() -> {
            var r = new SplittableRandom(2113);
            for (var format : List.of(Format.Q4K, Format.Q6K)) {
                for (int k : new int[] {4096, 14336}) {
                    var w = new QuantizedMatrix(format, 256, 40, k);
                    byte[] packed = C21Emulation.weights(w, r);
                    for (int m : new int[] {1, 4, 7, 16}) {   // 7: a partial last row group
                        short[] a = new short[m * k];
                        for (int i = 0; i < m; i++) System.arraycopy(C21Emulation.activations(k, r), 0, a, i * k, k);
                        var s = GemmF16.Shape.ofTransposedB(m, w.rows(), k, 1, 0);
                        float[] expect = new float[m * w.rows()];
                        QuantizedGemm.reference(QuantizedGemm.Algorithm.SKINNY, GemmF16.Elements.fp16(a), w, packed, expect, s,
                                GemmF16.Epilogue.NONE, null, null, null);
                        byte[] got, ab = halfBytes(a);
                        // the tree this mapping and rows tier run; a forced tree's unsupported combinations are skipped
                        int threadsNow = QuantizedGemm.threadsOverride != 0 ? QuantizedGemm.threadsOverride : 32;
                        String tree = QuantizedGemm.skinnyTree(threadsNow, QuantizedGemm.rowsTier(m));
                        if (!QuantizedGemm.skinnyVariantSupports(tree, threadsNow, QuantizedGemm.rowsTier(m), w)) continue;
                        try (var g = QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, GemmF16.Input.FP16, Precision.FP32);
                             var ga = buffer(ab.length); var gw = buffer(packed.length); var gc = buffer(4L * expect.length);
                             var e = device.encoder()) {
                            e.upload(ga, ab).upload(gw, packed);
                            g.encode(e, ga, w, gw, gc, s);
                            var rc = e.download(gc);
                            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            got = rc.bytes();
                        }
                        var f = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer();
                        for (int i = 0; i < expect.length; i++)
                            assertEquals(Float.floatToRawIntBits(expect[i]), Float.floatToRawIntBits(f.get(i)),
                                    "tree '" + tree + "' threads " + QuantizedGemm.threadsOverride + " rows per load " + QuantizedGemm.rowsPerLoad + " " + format
                                            + " k=" + k + " m=" + m + " element " + i);
                    }
                }
            }
        });
        }
        }
        } finally {
            QuantizedGemm.rowsPerLoad = savedRows;
            QuantizedGemm.skinnyVariant = savedVariant;
        }
    }

    /**
     * Fast exact mode (contract v2 C2.8, reproducible mode): C2.1 SKINNY for every pass of at most 16 rows and TILED above,
     * with the SiLU epilogue in software, each bit for bit with QuantizedGemm.reference at the 8B decode reduction lengths
     * (k = 4096 and 14336), on every backend this suite runs on. That is the cross-device identity fast exact promises.
     */
    @Test void fastExactRunsSkinnyToSixteenRowsWithAFixedEpilogue() {
        new org.dynamisengine.gpu.api.compute.kit.KitOptions(true, false).run(() -> {
            try (var g = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16)) {
                record Case(Format format, int rows, int cols, GemmF16.Epilogue epilogue) {}
                for (var c : List.of(
                        new Case(Format.Q4K, 4096, 4096, GemmF16.Epilogue.NONE),
                        new Case(Format.Q4K, 1024, 4096, GemmF16.Epilogue.NONE.withActivation(GemmF16.Epilogue.Activation.SILU)),
                        new Case(Format.Q6K, 512, 14336, GemmF16.Epilogue.NONE.withResidual()))) {
                    var w = new QuantizedMatrix(c.format(), 256, c.rows(), c.cols());
                    for (int m : new int[] {1, 4, 16, 17}) {
                        var s = GemmF16.Shape.ofTransposedB(m, c.rows(), c.cols(), 1, 0);
                        assertEquals(m <= 16 ? QuantizedGemm.Algorithm.SKINNY : QuantizedGemm.Algorithm.TILED, g.algorithm(s, w),
                                "fast exact routing at m = " + m);
                        checkQuantized(g, w, s, c.epilogue(), 9000L + m);
                    }
                }
            }
        });
    }

    /** One call of {@link #skinny1EqualsTheGenericSkinny}: its operands' layout and the path the one-row instance takes. */
    record OneRowCase(String name, Format format, GemmF16.Shape shape, GemmF16.Epilogue epilogue, int aOffset, int wOffset,
            int cOffset, int rOffset, boolean raw, int aStyle, QuantizedGemm.Path expect) {
        OneRowCase(String name, Format format, GemmF16.Shape shape, GemmF16.Epilogue epilogue, boolean raw, int aStyle, QuantizedGemm.Path expect) {
            this(name, format, shape, epilogue, 0, 0, 0, 0, raw, aStyle, expect);
        }
    }

    static GemmF16.Shape row(int n, int k) { return GemmF16.Shape.ofTransposedB(1, n, k, 1, 0); }

    /**
     * {@code -Dphase3.heavyShapes=true} (Phase 3 shape cases, 2026-12-14): also the opt-in heavy shape cases, those whose
     * weights are larger than any the default suite holds (the 8B head, 128256 x 4096 Q6_K, 415 MiB), so the default CI's
     * largest buffer stays where it was. One today: the 70B head, 128256 x 8192 Q6_K (830 MiB).
     */
    static final boolean HEAVY_SHAPES = Boolean.getBoolean("phase3.heavyShapes");

    /**
     * Phase 3 (2026-12-14): QuantizedGemm's one-row SKINNY entry (gemm_q_skinny1_*, {@link QuantizedGemm.Path#SKINNY1})
     * gives the generic SKINNY's bits (gemm_q_skinny_*), byte for byte, FP16 and FP32 C, default and fast exact mode:
     * <ul>
     *   <li>the engine's single-row shapes: q and o 4096 x 4096 Q4_K, o with the residual, the stacked q|k|v 6144 x 4096
     *       Q4_K, the head 128256 x 4096 Q6_K, k and v 1024 x 4096 in both formats, up 14336 x 4096, down 4096 x 14336 with
     *       the residual in both formats (the AUTO instance: the fixed-dispatch one takes the packed kernels there);
     *   <li>edges it takes: one group of one step (16 x 1024), alpha and beta with C read, the residual on and off, and
     *       every region at a non-zero 16-byte offset;
     *   <li>calls that must fall back to the generic kernel, checked by path and compared too: odd n, n and k off their
     *       multiples, two rows, a batch, a bias, an activation, Q5_K and Q4, and A, W, C or the residual off 16 bytes
     *       (dispatched where the device binds 4-byte offsets, else the path alone: Metal and MoltenVK can't bind them);
     *   <li>the Phase 3 shape cases (2026-12-14), synthetic seeded weights at the one-row projections of Llama 3.2 1B
     *       (d 2048, KV rows 512, ff 8192), 3.2 3B (d 3072, KV rows 1024, ff 8192) and 3.1 70B (d 8192, KV rows 1024, ff
     *       28672), n x k as the 8B rows (n the outputs, k the reduction): q and o with the residual, the stacked q|k|v,
     *       k and v (Q6_K), up, down with the residual (1B Q6_K, 3B Q4_K, 70B both) and the head, so both formats at every
     *       new k (2048, 3072, 8192, 28672); each meets the entry's preconditions and takes it. Then one fallback per
     *       model at its shapes (two rows, a batch). The 70B head is opt-in ({@link #HEAVY_SHAPES}).
     * </ul>
     * Weights are quantized (awkward blocks) or raw random bytes (every code, high bit and scale byte random, d and dmin
     * random finite halves of either sign with zeros and subnormals); activations Gaussian, uniform or wide-range with
     * signed zeros and subnormals. C starts as distinct NaN patterns where beta is 0, so an unwritten element can't match;
     * small cases are also checked against the CPU twin (QuantizedGemm.reference, SKINNY). Skipped where the device doesn't
     * take the entry (-Ddynamismlkernels.skinny1=force runs it on MoltenVK, whose reported subgroup sizes include 32).
     */
    @Test void skinny1EqualsTheGenericSkinny() {
        String saved = QuantizedGemm.skinny1Mode;
        var in = GemmF16.Input.FP16;
        Precision[] outs = {Precision.FP16, Precision.FP32};
        // the one-row entry in both launch geometries (Phase 3 item 4: llama.cpp's 64-thread grid; the 256-thread one)
        String savedGeometry = QuantizedGemm.skinny1GeometryMode;
        String[] geometries = {"true", "false"};
        var ones = new QuantizedGemm[geometries.length][4];
        var generic = new QuantizedGemm[4];
        try {
            for (int i = 0; i < 4; i++) {
                var out = outs[i / 2];
                var options = new KitOptions(i % 2 == 1, false);
                for (int g = 0; g < geometries.length; g++) {
                    QuantizedGemm.skinny1GeometryMode = geometries[g];
                    try {
                        ones[g][i] = options.call(() -> QuantizedGemm.create(device, in, out));
                    } finally {
                        QuantizedGemm.skinny1GeometryMode = savedGeometry;
                    }
                    assertEquals(g == 0, ones[g][i].skinny1Geometry(), "the instance's launch geometry");
                }
                QuantizedGemm.skinny1Mode = "false";
                try {
                    generic[i] = options.call(() -> QuantizedGemm.create(device, in, out));
                } finally {
                    QuantizedGemm.skinny1Mode = saved;
                }
                assertFalse(generic[i].skinny1Route(), "the generic instance never takes the one-row entry");
            }
            Assumptions.assumeTrue(ones[0][0].skinny1Route(), "the one-row SKINNY entry doesn't run on " + device.adapter().name());
            var caps = device.capabilities();
            int align = Math.max(16, caps.storageOffsetAlignment());
            var none = GemmF16.Epilogue.NONE;
            var res = none.withResidual();
            var s1 = QuantizedGemm.Path.SKINNY1;
            var sk = QuantizedGemm.Path.SKINNY;
            var cases = new java.util.ArrayList<>(List.of(
                    new OneRowCase("q / o", Format.Q4K, row(4096, 4096), none, false, 0, s1),
                    new OneRowCase("o + residual", Format.Q4K, row(4096, 4096), res, true, 1, s1),
                    new OneRowCase("stacked q|k|v", Format.Q4K, row(6144, 4096), none, true, 0, s1),
                    new OneRowCase("head", Format.Q6K, row(128256, 4096), none, true, 0, s1),
                    new OneRowCase("k / v Q4_K", Format.Q4K, row(1024, 4096), none, false, 2, s1),
                    new OneRowCase("v Q6_K", Format.Q6K, row(1024, 4096), none, false, 1, s1),
                    new OneRowCase("up", Format.Q4K, row(14336, 4096), none, true, 2, s1),
                    new OneRowCase("down Q4_K + residual", Format.Q4K, row(4096, 14336), res, true, 1, s1),
                    new OneRowCase("down Q6_K + residual", Format.Q6K, row(4096, 14336), res, false, 0, s1),
                    new OneRowCase("one group, one step, alpha and beta", Format.Q4K, GemmF16.Shape.ofTransposedB(1, 16, 1024, -0.5f, 0.75f), none, true, 1, s1),
                    new OneRowCase("Q6_K alpha, beta and residual", Format.Q6K, GemmF16.Shape.ofTransposedB(1, 32, 2048, 2f, -1f), res, true, 1, s1),
                    new OneRowCase("Q4_K at 16-byte offsets", Format.Q4K, row(48, 3072), res, align, 2 * align, align, 3 * align, true, 1, s1),
                    new OneRowCase("Q6_K at 16-byte offsets", Format.Q6K, row(48, 3072), res, 3 * align, align, 2 * align, align, false, 2, s1),
                    new OneRowCase("odd n", Format.Q4K, row(4095, 4096), res, true, 1, sk),
                    new OneRowCase("n % 16 = 8", Format.Q6K, row(40, 4096), none, true, 0, sk),
                    new OneRowCase("k % 1024 = 256, Q4_K", Format.Q4K, row(64, 4352), none, true, 1, sk),
                    new OneRowCase("k = 512, Q6_K", Format.Q6K, row(64, 512), res, false, 0, sk),
                    new OneRowCase("two rows", Format.Q4K, GemmF16.Shape.ofTransposedB(2, 64, 4096, 1, 0), none, true, 1, sk),
                    new OneRowCase("a batch of two", Format.Q6K, row(64, 4096).withBatch(2, 4096, 0, 64), none, true, 1, sk),
                    new OneRowCase("bias", Format.Q4K, row(64, 4096), none.withBias(GemmF16.Epilogue.Bias.COLUMN), true, 0, sk),
                    new OneRowCase("SiLU", Format.Q6K, row(64, 4096), none.withActivation(GemmF16.Epilogue.Activation.SILU), true, 0, sk),
                    new OneRowCase("Q5_K", Format.Q5K, row(64, 4096), none, true, 1, sk),
                    new OneRowCase("Q4", Format.Q4, row(64, 4096), none, false, 1, sk)));
            // regions off 16 bytes: dispatched where the device binds 4-byte offsets, else (Metal and MoltenVK report a
            // coarser storage offset alignment, so no such region can be bound there) the path is checked alone
            cases.add(new OneRowCase("A on 4 bytes", Format.Q4K, row(64, 4096), none, 4, 0, 0, 0, true, 1, sk));
            cases.add(new OneRowCase("W on 4 bytes", Format.Q6K, row(64, 4096), none, 0, 4, 0, 0, true, 1, sk));
            cases.add(new OneRowCase("C on 4 bytes", Format.Q4K, row(64, 4096), res, 0, 0, 4, 0, true, 1, sk));
            cases.add(new OneRowCase("residual on 4 bytes", Format.Q6K, row(64, 4096), res, 0, 0, 0, 4, true, 1, sk));
            // the Phase 3 shape cases: 1B, 3B and 70B (n x k as above). Appended, so every case above keeps its seed
            cases.addAll(List.of(
                    new OneRowCase("1B q / o + residual", Format.Q4K, row(2048, 2048), res, true, 1, s1),
                    new OneRowCase("1B stacked q|k|v", Format.Q4K, row(3072, 2048), none, false, 0, s1),
                    new OneRowCase("1B k / v Q6_K", Format.Q6K, row(512, 2048), none, false, 2, s1),
                    new OneRowCase("1B up", Format.Q4K, row(8192, 2048), none, true, 2, s1),
                    new OneRowCase("1B down Q6_K + residual", Format.Q6K, row(2048, 8192), res, false, 0, s1),
                    new OneRowCase("1B head", Format.Q6K, row(128256, 2048), none, true, 0, s1),
                    new OneRowCase("3B q / o + residual", Format.Q4K, row(3072, 3072), res, false, 2, s1),
                    new OneRowCase("3B stacked q|k|v", Format.Q4K, row(5120, 3072), none, true, 1, s1),
                    new OneRowCase("3B k / v Q6_K", Format.Q6K, row(1024, 3072), none, true, 1, s1),
                    new OneRowCase("3B up", Format.Q4K, row(8192, 3072), none, false, 0, s1),
                    new OneRowCase("3B down Q4_K + residual", Format.Q4K, row(3072, 8192), res, true, 1, s1),
                    new OneRowCase("3B head", Format.Q6K, row(128256, 3072), none, true, 0, s1),
                    new OneRowCase("70B q / o + residual", Format.Q4K, row(8192, 8192), res, true, 1, s1),
                    new OneRowCase("70B stacked q|k|v", Format.Q4K, row(10240, 8192), none, false, 0, s1),
                    new OneRowCase("70B k / v Q6_K", Format.Q6K, row(1024, 8192), none, false, 2, s1),
                    new OneRowCase("70B up", Format.Q4K, row(28672, 8192), none, true, 2, s1),
                    new OneRowCase("70B down Q4_K + residual", Format.Q4K, row(8192, 28672), res, false, 1, s1),
                    new OneRowCase("70B down Q6_K + residual", Format.Q6K, row(8192, 28672), res, true, 0, s1),
                    // fallbacks at the models' shapes: a precondition fails (one row of one matrix), so the generic kernel
                    new OneRowCase("1B q / o, two rows", Format.Q4K, GemmF16.Shape.ofTransposedB(2, 2048, 2048, 1, 0), none, true, 1, sk),
                    new OneRowCase("3B down Q6_K, a batch of two", Format.Q6K, row(3072, 8192).withBatch(2, 8192, 0, 3072), none, false, 0, sk),
                    new OneRowCase("70B q / o + residual, two rows", Format.Q4K, GemmF16.Shape.ofTransposedB(2, 8192, 8192, 1, 0), res, true, 2, sk)));
            // the opt-in heavy case, last, so its presence changes no other case's seed
            if (HEAVY_SHAPES) cases.add(new OneRowCase("70B head (heavy)", Format.Q6K, row(128256, 8192), none, true, 0, s1));
            int compared = 0, twins = 0, pathOnly = 0;
            long seed = 20261214;
            for (var cs : cases) {
                var s = cs.shape();
                var w = new QuantizedMatrix(cs.format(), cs.format().kQuant() ? 256 : 32, s.n(), s.k());
                var r = new SplittableRandom(seed++);
                byte[] packed = cs.raw() ? rawWeights(w, r) : quantizedWeights(w, r);
                short[] a = skinny1Activations((int) s.aElements(), cs.aStyle(), r);
                int cLen = (int) s.cElements();
                float[] c0 = halfValues(cLen, r), residual = halfValues(cLen, r), bias = halfValues(s.n(), r);
                boolean small = (long) s.n() * s.k() <= 1 << 20;
                try (var ga = buffer(cs.aOffset() + 2L * a.length + 16); var gw = buffer(cs.wOffset() == 0 ? packed.length : cs.wOffset() + packed.length + 16L)) {
                    try (var e = device.encoder()) {
                        e.upload(ga, placed(cs.aOffset(), halfBytes(a), ga.bytes()));
                        e.upload(gw, cs.wOffset() == 0 ? packed : placed(cs.wOffset(), packed, gw.bytes()));
                        try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                    }
                    for (int i = 0; i < 4; i++) {
                        var out = outs[i / 2];
                        int width = out.bytes();
                        String what = cs.name() + " (" + w + ", " + s.m() + "x" + s.n() + "x" + s.k() + " batch " + s.batch() + ", " + cs.epilogue() + "), "
                                + out + (i % 2 == 1 ? " fast exact" : " default");
                        byte[] cBytes = width == 4 ? bytes(c0) : halfBytes(toHalves(c0));
                        byte[] rBytes = width == 4 ? bytes(residual) : halfBytes(toHalves(residual));
                        byte[] bBytes = width == 4 ? bytes(bias) : halfBytes(toHalves(bias));
                        // regions of whole words; only the first cLen elements of C are compared
                        long cRegion = ((long) width * cLen + 3) & ~3L, bRegion = ((long) width * s.n() + 3) & ~3L;
                        for (int g = 0; g < geometries.length; g++) {
                        var one = ones[g][i];
                        // the one-row entry's path in this instance's geometry
                        var expectOne = cs.expect() == s1 && one.skinny1Geometry() ? QuantizedGemm.Path.SKINNY1G : cs.expect();
                        String whatG = what + (one.skinny1Geometry() ? ", geometry 64" : ", geometry 256");
                        try (var gc1 = buffer(cs.cOffset() + cBytes.length + 16L); var gc2 = buffer(cs.cOffset() + cBytes.length + 16L);
                             var gr = buffer(cs.rOffset() + rBytes.length + 16L); var gb = buffer(bBytes.length + 16L);
                             var av = ga.slice(cs.aOffset(), 2L * a.length); var wv = gw.slice(cs.wOffset(), packed.length);
                             var cv1 = gc1.slice(cs.cOffset(), cRegion); var cv2 = gc2.slice(cs.cOffset(), cRegion);
                             var rv = gr.slice(cs.rOffset(), cRegion); var bv = gb.slice(0, bRegion)) {
                            var ep = cs.epilogue();
                            GpuBuffer biasArg = ep.bias() == GemmF16.Epilogue.Bias.NONE ? null : bv, resArg = ep.residual() ? rv : null;
                            assertEquals(expectOne, one.path(av, w, wv, cv1, s, ep, resArg), whatG + ": the one-row instance's path");
                            assertEquals(QuantizedGemm.Path.SKINNY, generic[i].path(av, w, wv, cv2, s, ep, resArg), whatG + ": the generic instance's path");
                            int bind = caps.storageOffsetAlignment();
                            if (cs.aOffset() % bind != 0 || cs.wOffset() % bind != 0 || cs.cOffset() % bind != 0 || cs.rOffset() % bind != 0) {
                                pathOnly++;
                                continue;
                            }
                            byte[] got1, got2;
                            try (var e = device.encoder()) {
                                if (s.beta() == 0) {
                                    // distinct NaN fills: an element either kernel leaves unwritten can't match
                                    e.fill(gc1, width == 4 ? 0x7FC00001 : 0x7E017E01).fill(gc2, width == 4 ? 0x7F800002 : 0x7C027C02);
                                } else {
                                    byte[] init = placed(cs.cOffset(), cBytes, gc1.bytes());
                                    e.upload(gc1, init).upload(gc2, init);
                                }
                                e.upload(gr, placed(cs.rOffset(), rBytes, gr.bytes())).upload(gb, placed(0, bBytes, gb.bytes()));
                                one.encode(e, av, w, wv, cv1, s, ep, biasArg, null, resArg);
                                generic[i].encode(e, av, w, wv, cv2, s, ep, biasArg, null, resArg);
                                var d1 = e.download(cv1);
                                var d2 = e.download(cv2);
                                try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                                got1 = d1.bytes();
                                got2 = d2.bytes();
                            }
                            int first = -1;
                            for (int j = 0; j < width * cLen && first < 0; j++) if (got1[j] != got2[j]) first = j / width;
                            assertEquals(-1, first, whatG + ": differs from the generic SKINNY first at element " + first);
                            compared++;
                            if (small && cs.expect() == s1) {
                                // and the CPU twin of the C2.1 order
                                String what1 = whatG;
                                var elements = GemmF16.Elements.fp16(a);
                                var bb = ByteBuffer.wrap(got1).order(ByteOrder.LITTLE_ENDIAN);
                                if (width == 4) {
                                    float[] expect = c0.clone();
                                    QuantizedGemm.reference(QuantizedGemm.Algorithm.SKINNY, elements, w, packed, expect, s, ep, bias, null, residual);
                                    for (int j = 0; j < cLen; j++)
                                        assertEquals(Float.floatToRawIntBits(expect[j]), bb.getInt(4 * j), what1 + ": the CPU twin at " + j);
                                } else {
                                    short[] expect = toHalves(c0);
                                    QuantizedGemm.referenceF16(QuantizedGemm.Algorithm.SKINNY, elements, w, packed, expect, s, ep, toHalves(bias), null, toHalves(residual));
                                    for (int j = 0; j < cLen; j++) assertEquals(expect[j], bb.getShort(2 * j), what1 + ": the CPU twin at " + j);
                                }
                                twins++;
                            }
                        }
                        }
                    }
                }
            }
            assertEquals(geometries.length * 4 * cases.size(), compared + pathOnly);
            assertTrue(twins >= geometries.length * 4 * 4, "the CPU twin checked the small cases the entry takes");
            long taken = cases.stream().filter(c -> c.expect() == s1).count();
            System.out.println("SKINNY1-EQUALITY " + device.adapter().name() + " (" + device.adapter().backend() + "): " + cases.size() + " cases ("
                    + taken + " on the one-row entry, " + (cases.size() - taken) + " fallbacks) x geometry 64/256 x FP16/FP32 C x default/fast exact: " + compared
                    + " byte-for-byte comparisons with the generic SKINNY, all equal; " + twins + " also equal to the CPU twin; " + pathOnly
                    + " path checks only (regions the device can't bind: storage offset alignment " + caps.storageOffsetAlignment() + ")");
            System.out.println("SKINNY1-EQUALITY heavy shapes: " + (HEAVY_SHAPES ? "included (-Dphase3.heavyShapes=true)"
                    : "not run (-Dphase3.heavyShapes=true adds the 70B head, 128256 x 8192 Q6_K)"));
            for (var cs : cases) System.out.println("SKINNY1-EQUALITY case | " + cs.name() + " | " + cs.format() + " " + cs.shape().m() + "x" + cs.shape().n() + "x"
                    + cs.shape().k() + " batch " + cs.shape().batch() + " | " + cs.epilogue() + " | offsets A " + cs.aOffset() + " W " + cs.wOffset()
                    + " C " + cs.cOffset() + " residual " + cs.rOffset() + " | " + cs.expect());
        } finally {
            QuantizedGemm.skinny1Mode = saved;
            QuantizedGemm.skinny1GeometryMode = savedGeometry;
            for (var set : ones) for (var g : set) if (g != null) g.close();
            for (var g : generic) if (g != null) g.close();
        }
    }

    /** {@code bytes} at {@code offset} in an array of {@code total} bytes (zeros elsewhere). */
    static byte[] placed(int offset, byte[] bytes, long total) {
        byte[] all = new byte[Math.toIntExact(total)];
        System.arraycopy(bytes, 0, all, offset, bytes.length);
        return all;
    }

    /** n values exactly representable in FP16, so FP32 and FP16 operands hold the same numbers. */
    static float[] halfValues(int n, SplittableRandom r) {
        float[] v = new float[n];
        for (int i = 0; i < n; i++) v[i] = Float.float16ToFloat(Float.floatToFloat16((float) r.nextGaussian()));
        return v;
    }

    /** FP16 activations: 0 Gaussian, 1 wide range (subnormals to ~2^7) with +0, -0, the smallest subnormals and 255.9, 2 uniform. */
    static short[] skinny1Activations(int count, int style, SplittableRandom r) {
        if (style == 2) return activations(GemmF16.Input.FP16, count, r);
        short[] h = new short[count];
        for (int i = 0; i < count; i++) {
            float v = (float) r.nextGaussian();
            if (style == 1) v = Math.scalb(v, r.nextInt(-22, 5));
            h[i] = Float.floatToFloat16(v);
        }
        if (style == 1 && count >= 5) { h[0] = 0; h[1] = (short) 0x8000; h[2] = 1; h[3] = (short) 0x8001; h[4] = (short) 0x5BFF; }
        return h;
    }

    /** Quantized weights with awkward blocks ({@link #weights}), whole or (K formats, rows a multiple of 256) as 256 rows repeated. */
    static byte[] quantizedWeights(QuantizedMatrix w, SplittableRandom r) {
        if (!w.format().kQuant() || w.rows() % 256 != 0 || w.rows() == 256) return w.quantize(weights(w, r));
        var pattern = new QuantizedMatrix(w.format(), 256, 256, w.cols());
        return repeatKRows(w, pattern, pattern.quantize(weights(pattern, r)));
    }

    /**
     * Raw random bytes of a K-format matrix: every code, high bit and scale byte random, and each record's d (and dmin)
     * a random finite half of either sign, from zero and subnormals to below 2^-5.
     */
    static byte[] rawWeights(QuantizedMatrix w, SplittableRandom r) {
        if (!w.format().kQuant()) throw new IllegalArgumentException("raw weights are for the K formats: " + w);
        byte[] out = new byte[Math.toIntExact(w.bytes())];
        for (int i = 0; i < out.length; i += 8) {
            long v = r.nextLong();
            for (int j = 0; j < 8 && i + j < out.length; j++) out[i + j] = (byte) (v >>> (8 * j));
        }
        var bb = ByteBuffer.wrap(out).order(ByteOrder.LITTLE_ENDIAN);
        int record = w.format() == Format.Q6K ? 20 : 16;
        long records = (long) w.rows() * (w.cols() / 256);
        for (long i = 0; i < records; i++) {
            int at = Math.toIntExact(w.parameterOffset() + i * record);
            bb.putShort(at, randomHalf(r));
            if (w.format() != Format.Q6K) bb.putShort(at + 2, randomHalf(r));
        }
        return out;
    }

    static short randomHalf(SplittableRandom r) {
        int exponent = r.nextInt(0, 10), mantissa = r.nextInt(1024), sign = r.nextBoolean() ? 0x8000 : 0;
        return (short) (sign | exponent << 10 | mantissa);
    }

    /** Runs {@code g} on {@code s} and checks every element of C against QuantizedGemm.reference, bit for bit. */
    void checkQuantized(QuantizedGemm g, QuantizedMatrix w, GemmF16.Shape s, GemmF16.Epilogue ep, long seed) {
        var r = new SplittableRandom(seed);
        var in = g.input(); var out = g.output();
        boolean fp32 = out == Precision.FP32;
        short[] a = activations(in, (int) s.aElements() + 1, r);
        var elements = in == GemmF16.Input.BF16 ? GemmF16.Elements.bf16(a) : GemmF16.Elements.fp16(a);
        float[] values = new float[w.rows() * w.cols()];
        for (int i = 0; i < values.length; i++) values[i] = (float) (r.nextDouble() * 2 - 1);
        byte[] packed = w.quantize(values);
        int cLen = (int) s.cElements() + 1, biasLen = ep.bias() == GemmF16.Epilogue.Bias.ROW ? s.m() : s.n();
        float[] c = new float[cLen], bias = new float[biasLen + 1], residual = new float[cLen];
        for (float[] f : new float[][] {c, bias, residual}) for (int i = 0; i < f.length; i++) f[i] = Float.float16ToFloat(Float.floatToFloat16((float) (r.nextDouble() * 2 - 1)));
        byte[] cb = fp32 ? bytes(c) : halfBytes(toHalves(c)), bb = fp32 ? bytes(bias) : halfBytes(toHalves(bias)), rb = fp32 ? bytes(residual) : halfBytes(toHalves(residual));
        byte[] ab = halfBytes(a);
        byte[] got;
        try (var ga = buffer(ab.length); var gw = buffer(packed.length); var gc = buffer(cb.length); var gbias = buffer(bb.length); var gres = buffer(rb.length);
             var e = device.encoder()) {
            e.upload(ga, ab).upload(gw, packed).upload(gc, cb).upload(gbias, bb).upload(gres, rb);
            g.encode(e, ga, w, gw, gc, s, ep, ep.bias() == GemmF16.Epilogue.Bias.NONE ? null : gbias, null, ep.residual() ? gres : null);
            var rc = e.download(gc);
            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
            got = rc.bytes();
        }
        var alg = g.algorithm(s, w);
        var bufG = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
        String what = alg + " " + w + " " + in + " " + out + " " + ep + " " + s.m() + "x" + s.n() + "x" + s.k() + "x" + s.batch();
        int differ = 0, first = -1;
        if (fp32) {
            float[] expect = c.clone();
            QuantizedGemm.reference(alg, elements, w, packed, expect, s, ep, bias, null, residual);
            for (int i = 0; i < cLen; i++) if (Float.floatToRawIntBits(expect[i]) != Float.floatToRawIntBits(bufG.getFloat(4 * i))) { differ++; if (first < 0) first = i; }
        } else {
            short[] expect = toHalves(c);
            QuantizedGemm.referenceF16(alg, elements, w, packed, expect, s, ep, toHalves(bias), null, toHalves(residual));
            for (int i = 0; i < cLen; i++) if (expect[i] != bufG.getShort(2 * i)) { differ++; if (first < 0) first = i; }
        }
        assertEquals(0, differ, what + ": elements differing from QuantizedGemm.reference, first at " + first);
        // and the reference is near the FP32 product of A and the dequantized weights
        if (ep.equals(GemmF16.Epilogue.NONE) && s.beta() == 0 && fp32) {
            float[] dq = w.dequantize(packed);
            for (int z = 0; z < s.batch(); z++) for (int i = 0; i < s.m(); i++) for (int j = 0; j < s.n(); j++) {
                double exact = 0, abs = 0;
                for (int q = 0; q < s.k(); q++) { double t = (double) elements.at(s.aIndex(z, i, q)) * dq[j * s.k() + q]; exact += t; abs += Math.abs(t); }
                double v = bufG.getFloat(4 * (int) s.cIndex(z, i, j));
                assertTrue(Math.abs(v - s.alpha() * exact) <= (s.k() + 2) * 0x1p-24 * Math.abs(s.alpha()) * abs * 2 + 1e-30, what + " C[" + i + "][" + j + "]");
            }
        }
    }

    static short[] toHalves(float[] f) { short[] h = new short[f.length]; for (int i = 0; i < f.length; i++) h[i] = Float.floatToFloat16(f[i]); return h; }

    /** Every format, block size, activation and output type, both algorithms, with an epilogue, beta and a batch. */
    @Test void quantizedGemmMatchesTheReference() {
        var none = GemmF16.Epilogue.NONE;
        var epilogue = none.withBias(GemmF16.Epilogue.Bias.COLUMN).withActivation(GemmF16.Epilogue.Activation.RELU).withResidual();
        long seed = 1;
        for (var in : new GemmF16.Input[] {GemmF16.Input.FP16, GemmF16.Input.BF16}) {
            for (var out : Precision.values()) {
                for (var alg : QuantizedGemm.Algorithm.values()) {
                    try (var g = QuantizedGemm.create(device, alg, in, out)) {
                        for (var format : Format.values()) {
                            for (int block : format.kQuant() ? new int[] {256} : new int[] {32, 64, 128}) {
                                int k = format.kQuant() ? 512 : 4 * block;
                                var w = new QuantizedMatrix(format, block, 37, k);
                                checkQuantized(g, w, GemmF16.Shape.ofTransposedB(1, 37, k, 1f, 0f), none, seed++);
                                checkQuantized(g, w, GemmF16.Shape.ofTransposedB(3, 37, k, -0.5f, 0.75f), epilogue, seed++);
                                checkQuantized(g, w, GemmF16.Shape.ofTransposedB(2, 37, k, 1f, 0f).withBatch(3, 2L * k + 3, 0, 2 * 37 + 5), none, seed++);
                                if (alg == QuantizedGemm.Algorithm.TILED) {
                                    var big = new QuantizedMatrix(format, block, 65, 2 * k);
                                    checkQuantized(g, big, GemmF16.Shape.ofTransposedB(70, 65, 2 * k, 1f, 0f), none, seed++);
                                    checkQuantized(g, big, new GemmF16.Shape(33, 65, 2 * k, 2 * k + 1, 2 * k, 67, 1f, 0.5f, true, 1, 0, 0, 0), epilogue, seed++);
                                }
                            }
                        }
                    }
                }
            }
        }
        // decode-sized: the 32-lane split over many blocks
        try (var g = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP32)) {
            for (var format : Format.values())
                checkQuantized(g, new QuantizedMatrix(format, format.kQuant() ? 256 : 32, 96, 4096), GemmF16.Shape.ofTransposedB(4, 96, 4096, 1f, 0f), none, seed++);
            assertEquals(QuantizedGemm.Algorithm.SKINNY, g.algorithm(GemmF16.Shape.ofTransposedB(16, 96, 4096, 1f, 0f)));
            assertEquals(QuantizedGemm.Algorithm.TILED, g.algorithm(GemmF16.Shape.ofTransposedB(17, 96, 4096, 1f, 0f)));
            // FP16 to FP32 uses the portable Q6K policy, including its 1024-column exception.
            var q6k = new QuantizedMatrix(Format.Q6K, 256, 1088, 4096);
            assertEquals(QuantizedGemm.Algorithm.SKINNY, g.algorithm(GemmF16.Shape.ofTransposedB(13, 1088, 4096, 1f, 0f), q6k));
            assertEquals(QuantizedGemm.Algorithm.TILED, g.algorithm(GemmF16.Shape.ofTransposedB(14, 1088, 4096, 1f, 0f), q6k));
            var q6kKv = new QuantizedMatrix(Format.Q6K, 256, 1024, 4096);
            for (int m : new int[] {13, 14, 16})
                assertEquals(QuantizedGemm.Algorithm.SKINNY, g.algorithm(GemmF16.Shape.ofTransposedB(m, 1024, 4096, 1f, 0f), q6kKv));
            assertEquals(QuantizedGemm.Algorithm.TILED, g.algorithm(GemmF16.Shape.ofTransposedB(17, 1024, 4096, 1f, 0f), q6kKv));
            assertEquals(QuantizedGemm.Algorithm.SKINNY, g.algorithm(GemmF16.Shape.ofTransposedB(16, 96, 4096, 1f, 0f), new QuantizedMatrix(Format.Q6K, 256, 96, 4096)));
            assertEquals(13, QuantizedGemm.skinnyMaxM(Format.Q6K, 4096));
            assertEquals(16, QuantizedGemm.skinnyMaxM(Format.Q6K, 1024));
            assertEquals(16, QuantizedGemm.skinnyMaxM(Format.Q4K, 4096));
            assertEquals(QuantizedGemm.Algorithm.SKINNY, g.algorithm(GemmF16.Shape.ofTransposedB(16, 96, 4096, 1f, 0f), new QuantizedMatrix(Format.Q5K, 256, 96, 4096)));
            // the dispatched products, TILED and SKINNY, at 14 rows
            checkQuantized(g, q6k, GemmF16.Shape.ofTransposedB(14, 1088, 4096, 1f, 0f), none, seed++);
            checkQuantized(g, q6kKv, GemmF16.Shape.ofTransposedB(14, 1024, 4096, 1f, 0f), none, seed++);
        }
    }

    /** In every thread mapping the device has. */
    @Test void fusedFfnMatchesDependentSkinnyWithRoundedUp() { forEachMapping(this::fusedFfnMatchesDependentSkinnyWithRoundedUpInMapping); }

    private void fusedFfnMatchesDependentSkinnyWithRoundedUpInMapping() {
        var w = new QuantizedMatrix(Format.Q4K, 256, 14336, 4096);
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        try (var gemm = QuantizedGemm.create(device, skinny, GemmF16.Input.FP16, Precision.FP16);
             var encoder = device.encoder()) {
            if (device.adapter().backend() != Backend.METAL || !"Apple M4 Max".equals(device.adapter().name())) {
                var failure = assertThrows(ComputeException.class, () ->
                        gemm.encodeFusedQ4kUpGate(encoder, null, w, null, w, null, null));
                assertEquals(ComputeException.Code.UNSUPPORTED, failure.code());
                return;
            }
            var patterns = new QuantizedMatrix(Format.Q4K, 256, 16, w.cols());
            var random = new SplittableRandom(23011);
            byte[][] compact = new byte[2][];
            for (int matrix = 0; matrix < compact.length; matrix++) {
                float[] values = new float[patterns.rows() * patterns.cols()];
                for (int i = 0; i < values.length; i++) {
                    int row = i / patterns.cols();
                    float scale = row == 0 ? 0f : (row % 3 == 0 ? 0x1p-12f : 0.125f);
                    values[i] = (float) random.nextDouble(-1, 1) * scale;
                }
                compact[matrix] = patterns.quantize(values);
            }
            short[] a = activations(GemmF16.Input.FP16, w.cols(), random);
            a[0] = 0; a[1] = (short) 0x8000; a[2] = 1;
            short[] expectedUp = new short[patterns.rows()];
            var referenceShape = GemmF16.Shape.ofTransposedB(1, patterns.rows(), patterns.cols(), 1f, 0f);
            QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(a), patterns, compact[0], expectedUp,
                    referenceShape, GemmF16.Epilogue.NONE, null, null, null);
            var shape = GemmF16.Shape.ofTransposedB(1, w.rows(), w.cols(), 1f, 0f);
            try (var input = buffer(2L * a.length); var uw = buffer(w.bytes()); var gw = buffer(w.bytes());
                 var up = buffer(2L * w.rows()); var separate = buffer(2L * w.rows()); var fused = buffer(2L * w.rows())) {
                encoder.upload(input, halfBytes(a));
                encoder.upload(uw, repeatKRows(w, patterns, compact[0]));
                encoder.upload(gw, repeatKRows(w, patterns, compact[1]));
                gemm.encode(encoder, input, w, uw, up, shape);
                gemm.encode(encoder, input, w, gw, separate, shape, GemmF16.Epilogue.swiGlu(), null, up, null);
                gemm.encodeFusedQ4kUpGate(encoder, input, w, uw, w, gw, fused);
                var upRead = encoder.download(up);
                var stockRead = encoder.download(separate);
                var fusedRead = encoder.download(fused);
                try (var sub = device.queue().submit(encoder)) { assertTrue(sub.await(WAIT)); }
                var actualUp = ByteBuffer.wrap(upRead.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
                for (int i = 0; i < w.rows(); i++) assertEquals(expectedUp[i % patterns.rows()], actualUp.get(i));
                assertArrayEquals(stockRead.bytes(), fusedRead.bytes());
                // Phase 3 item C: every grouping of the fused kernel's outputs (QuantizedGemm.upgateVariant; the instance
                // above ran the default, g1c) gives the stock pair's bytes; under the 16-thread mapping each runs base
                String saved = QuantizedGemm.upgateVariant;
                try {
                    for (String variant : QuantizedGemm.UPGATE_VARIANTS) {
                        QuantizedGemm.upgateVariant = variant;
                        try (var grouped = QuantizedGemm.create(device, skinny, GemmF16.Input.FP16, Precision.FP16);
                             var out = buffer(2L * w.rows()); var e = device.encoder()) {
                            assertEquals(gemm.threads() == QuantizedGemm.LANES ? variant : "base", grouped.upgateRoute(), "the grouping this mapping runs");
                            grouped.encodeFusedQ4kUpGate(e, input, w, uw, w, gw, out);
                            var read = e.download(out);
                            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            assertArrayEquals(stockRead.bytes(), read.bytes(), "grouping " + variant + " against the stock SKINNY pair");
                        }
                    }
                } finally {
                    QuantizedGemm.upgateVariant = saved;
                }
            }
        }
    }

    /** Repeat equal-size row patterns separately in each contiguous section of a packed K-format matrix. */
    static byte[] repeatKRows(QuantizedMatrix full, QuantizedMatrix patterns, byte[] packed) {
        byte[] all = new byte[Math.toIntExact(full.bytes())];
        int count = full.rows() / patterns.rows();
        int[] offsets = {0, Math.toIntExact(patterns.highOffset()), Math.toIntExact(patterns.parameterOffset()), packed.length};
        int[] destinations = {0, Math.toIntExact(full.highOffset()), Math.toIntExact(full.parameterOffset())};
        for (int section = 0; section < destinations.length; section++) {
            int bytes = offsets[section + 1] - offsets[section];
            for (int i = 0; i < count; i++)
                System.arraycopy(packed, offsets[section], all, destinations[section] + i * bytes, bytes);
        }
        return all;
    }

    /** The short-prompt Q6K policy depends on device, types, inner dimension and batch occupancy. */
    @Test void q6kShortPromptSelection() {
        boolean calibrated = "Apple M4 Max".equals(device.adapter().name());
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        var tiled = QuantizedGemm.Algorithm.TILED;
        var shape = GemmF16.Shape.ofTransposedB(16, 1025, 4096, 1f, 0f);
        var w = new QuantizedMatrix(Format.Q6K, 256, 1025, 4096);
        var ordinary = new KitOptions(false, false);
        var reproducible = new KitOptions(true, false);
        for (var input : new GemmF16.Input[] {GemmF16.Input.FP16, GemmF16.Input.BF16}) {
            for (var output : Precision.values()) {
                try (var gemm = QuantizedGemm.create(device, input, output)) {
                    boolean pair = input == GemmF16.Input.FP16 ? output == Precision.FP16 : output == Precision.FP32;
                    var expected = calibrated && pair ? skinny : tiled;
                    ordinary.run(() -> {
                        assertEquals(expected, gemm.algorithm(shape, w));
                        assertEquals(expected, gemm.algorithm(shape.withBatch(2, 16L * 4096, 0, 16L * 1025), w));
                        var wide = new QuantizedMatrix(Format.Q6K, 256, 4096, 4096);
                        assertEquals(tiled, gemm.algorithm(GemmF16.Shape.ofTransposedB(16, 4096, 4096, 1f, 0f), wide));
                        var shortK = new QuantizedMatrix(Format.Q6K, 256, 1025, 512);
                        assertEquals(tiled, gemm.algorithm(GemmF16.Shape.ofTransposedB(16, 1025, 512, 1f, 0f), shortK));
                        int longKWidth = input == GemmF16.Input.BF16 && device.adapter().backend() == Backend.METAL
                                ? 2048 : 1856;
                        int[][] boundaries = {{1, 8192, 3200}, {2, 4096, 1600}, {2, 5632, longKWidth}, {2, 8192, longKWidth}};
                        for (int[] boundary : boundaries) {
                            int batch = boundary[0], k = boundary[1], lastSkinnyWidth = boundary[2];
                            for (int n = lastSkinnyWidth; n <= lastSkinnyWidth + 1; n++) {
                                var batched = GemmF16.Shape.ofTransposedB(16, n, k, 1f, 0f)
                                        .withBatch(batch, 16L * k, 0, 16L * n);
                                var weights = new QuantizedMatrix(Format.Q6K, 256, n, k);
                                assertEquals(n == lastSkinnyWidth ? expected : tiled, gemm.algorithm(batched, weights),
                                        input + " to " + output + " batch=" + batch + " k=" + k + " n=" + n);
                            }
                        }
                        for (int batch : new int[] {3, 4}) {
                            boolean nativeBf16 = calibrated && batch == 4 && input == GemmF16.Input.BF16
                                    && device.adapter().backend() == Backend.METAL;
                            assertEquals(nativeBf16 ? skinny : tiled, gemm.algorithm(shape.withBatch(batch, 16L * 4096, 0, 16L * 1025), w));
                            var kv = GemmF16.Shape.ofTransposedB(16, 1024, 4096, 1f, 0f).withBatch(batch, 16L * 4096, 0, 16L * 1024);
                            assertEquals(skinny, gemm.algorithm(kv, new QuantizedMatrix(Format.Q6K, 256, 1024, 4096)));
                        }
                    });
                    reproducible.run(() -> assertEquals(expected, gemm.algorithm(shape, w)));
                    try (var exact = reproducible.call(() -> QuantizedGemm.create(device, input, output))) {
                        // fast exact (contract v2 C2.8): reproducible mode runs C2.1 SKINNY up to 16 rows, TILED above
                        ordinary.run(() -> assertEquals(shape.m() <= QuantizedGemm.SKINNY_MAX_M ? skinny : tiled, exact.algorithm(shape, w)));
                    }
                }
            }
        }
        for (var algorithm : QuantizedGemm.Algorithm.values()) {
            try (var forced = QuantizedGemm.create(device, algorithm, GemmF16.Input.FP16, Precision.FP16)) {
                reproducible.run(() -> assertEquals(algorithm, forced.algorithm(shape, w)));
            }
        }
    }

    /**
     * -Dquant.decode=true: decode with quantized weights against FP16 weights (GemmF16 SKINNY), as GB/s of the
     * weights' bytes and time per product. The quantized weights rotate through copies over 256 MiB, so the system
     * cache cannot serve them; the FP16 weights (32 MiB and more) are measured as before.
     */
    @Test void decodeBandwidth() {
        Assumptions.assumeTrue(Boolean.getBoolean("quant.decode"), "set -Dquant.decode=true");
        int[][] shapes = Boolean.getBoolean("quant.short") ? new int[][] {{4096, 4096}} : new int[][] {{4096, 4096}, {11008, 4096}, {4096, 11008}};
        try (var q = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP32); var f = GemmF16.create(device, GemmF16.Algorithm.SKINNY, Precision.FP32)) {
            // warm up: the GPU's clocks ramp up under load, and the first shape measured otherwise runs slow
            var warm = GemmF16.Shape.ofTransposedB(1, 11008, 4096, 1f, 0f);
            try (var ga = buffer(2L * 4096); var gb = buffer(warm.bBytes()); var gc = buffer(warm.cBytes())) {
                long end = System.nanoTime() + 2_000_000_000L;
                while (System.nanoTime() < end) nanos(e -> f.encode(e, ga, gb, gc, warm));
            }
            for (int[] nk : shapes) {
                for (int m : java.util.Arrays.stream(System.getProperty("quant.m", "1,4,16,64,512").split(",")).mapToInt(Integer::parseInt).toArray()) {
                    var s = GemmF16.Shape.ofTransposedB(m, nk[0], nk[1], 1f, 0f);
                    double fp16 = -1;
                    if (m <= 16) try (var ga = buffer(2L * m * nk[1]); var gb = buffer(s.bBytes()); var gc = buffer(s.cBytes()); var e0 = device.encoder()) {
                        e0.fill(ga, 0x3C003C00).fill(gb, 0x3C003C00);
                        try (var sub = device.queue().submit(e0)) { assertTrue(sub.await(WAIT)); }
                        fp16 = nanos(e -> f.encode(e, ga, gb, gc, s));
                    }
                    var line = new StringBuilder(String.format("qgemm decode %s m=%d n=%d k=%d: FP16 %s", device.adapter().name(), m, nk[0], nk[1],
                            fp16 < 0 ? "-" : String.format("%.1f us", fp16 / 1e3)));
                    for (var w : new QuantizedMatrix[] {new QuantizedMatrix(Format.Q8, 32, nk[0], nk[1]), new QuantizedMatrix(Format.Q4, 32, nk[0], nk[1]),
                            new QuantizedMatrix(Format.Q4M, 32, nk[0], nk[1]), new QuantizedMatrix(Format.Q4M, 128, nk[0], nk[1]),
                            new QuantizedMatrix(Format.Q4K, 256, nk[0], nk[1]), new QuantizedMatrix(Format.Q5K, 256, nk[0], nk[1]),
                            new QuantizedMatrix(Format.Q6K, 256, nk[0], nk[1])}) {
                        var format = w.format() + (w.block() == 128 ? "/128" : "");
                        if (System.getProperty("quant.formats") != null && !java.util.List.of(System.getProperty("quant.formats").split(",")).contains(format)) continue;
                        // copies of the weights to rotate through, over 256 MiB, so the system cache cannot serve them
                        int copies = (int) Math.max(1, (256L << 20) / w.bytes() + 1);
                        var gws = new java.util.ArrayList<GpuBuffer>();
                        try (var ga = buffer(2L * m * nk[1] + 4); var gc = buffer(s.cBytes())) {
                            for (int i = 0; i < copies; i++) gws.add(buffer(w.bytes()));
                            try (var e = device.encoder()) {
                                e.fill(ga, 0x3C003C00);
                                for (var gw : gws) e.fill(gw, 0);
                                try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            }
                            int[] next = {0};
                            double ns = nanos(e -> q.encode(e, ga, w, gws.get(next[0]++ % copies), gc, s));
                            gws.forEach(GpuBuffer::close);
                            line.append(String.format(", %s %.1f us (%.0f GB/s%s)", format, ns / 1e3, w.bytes() / ns,
                                    fp16 > 0 ? String.format(", %.2fx FP16", fp16 / ns) : ""));
                        }
                    }
                    System.out.println(line);
                }
            }
        }
    }

    /**
     * GPU nanoseconds per run of {@code body}: an untimed round, then the best of 4 rounds sized to about 20 ms of GPU
     * work, so the GPU's clocks are up (rounds of 1 ms after the host-side setup between formats ran up to twice slow).
     */
    double nanos(java.util.function.Consumer<GpuCommandEncoder> body) {
        double first = round(body, 20);
        int reps = (int) Math.max(20, Math.min(2000, 20e6 / first));
        double best = Double.MAX_VALUE;
        for (int r = 0; r < 4; r++) best = Math.min(best, round(body, reps));
        return best;
    }

    private double round(java.util.function.Consumer<GpuCommandEncoder> body, int reps) {
        try (var e = device.encoder()) {
            for (int i = 0; i < reps; i++) body.accept(e);
            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); return sub.gpuTime().orElseThrow().toNanos() / (double) reps; }
        }
    }

    /**
     * -Dgguf.samples=file (written by the GGML oracle script from real models): their blocks, imported, dequantize on
     * the GPU to gguf-py's values bit for bit, and multiply bit for bit as QuantizedGemm.reference.
     */
    @Test void realModelBlocks() throws Exception {
        String path = System.getProperty("gguf.samples");
        Assumptions.assumeTrue(path != null, "set -Dgguf.samples=<file>");
        List<GgufBlocksTest.Sample> samples;
        try (var in = java.nio.file.Files.newInputStream(java.nio.file.Path.of(path))) { samples = GgufBlocksTest.read(in); }
        var r = new SplittableRandom(3);
        try (var q = Quantize.create(device); var g = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP32)) {
            for (var sample : samples) {
                var packed = GgufBlocks.fromGgml(sample.type(), sample.raw(), 0, sample.rows(), sample.cols());
                var m = packed.matrix();
                byte[] got;
                try (var gp = buffer(m.bytes()); var gy = buffer(4L * m.rows() * m.cols()); var e = device.encoder()) {
                    e.upload(gp, packed.bytes());
                    q.unpack(e, m, gp, gy);
                    var ry = e.download(gy);
                    try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                    got = ry.bytes();
                }
                var values = ByteBuffer.wrap(got).order(ByteOrder.LITTLE_ENDIAN);
                for (int i = 0; i < sample.values().length; i++)
                    assertEquals(Float.floatToRawIntBits(sample.values()[i]), Float.floatToRawIntBits(values.getFloat(4 * i)), sample.type() + " value " + i);
                // a decode and a prefill product with the real weights
                for (int rows : new int[] {1, 20}) {
                    short[] a = activations(GemmF16.Input.FP16, rows * m.cols() + 1, r);
                    var shape = GemmF16.Shape.ofTransposedB(rows, m.rows(), m.cols(), 1f, 0f);
                    float[] expect = new float[rows * m.rows()];
                    QuantizedGemm.reference(g.algorithm(shape, m), GemmF16.Elements.fp16(a), m, packed.bytes(), expect, shape, GemmF16.Epilogue.NONE, null, null, null);
                    try (var ga = buffer(halfBytes(a).length); var gw = buffer(m.bytes()); var gc = buffer(4L * expect.length); var e = device.encoder()) {
                        e.upload(ga, halfBytes(a)).upload(gw, packed.bytes());
                        g.encode(e, ga, m, gw, gc, shape);
                        var rc = e.download(gc);
                        try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                        var cv = ByteBuffer.wrap(rc.bytes()).order(ByteOrder.LITTLE_ENDIAN);
                        for (int i = 0; i < expect.length; i++)
                            assertEquals(Float.floatToRawIntBits(expect[i]), Float.floatToRawIntBits(cv.getFloat(4 * i)), sample.type() + " " + g.algorithm(shape, m) + " C[" + i + "]");
                    }
                }
            }
            System.out.println("quantized real samples on " + device.adapter().name() + ": " + samples.size());
        }
    }

    /** A non-finite value, or a scale beyond FP16, fails the submission. */
    @Test void refusesNonFiniteValues() {
        var m = new QuantizedMatrix(Format.Q8, 32, 2, 32);
        try (var q = Quantize.create(device)) {
            for (float bad : new float[] {Float.NaN, Float.POSITIVE_INFINITY, 1e30f}) {
                float[] x = new float[64];
                x[40] = bad;
                try (var gx = buffer(256); var gp = buffer(m.bytes()); var e = device.encoder()) {
                    e.upload(gx, bytes(x));
                    q.pack(e, gx, m, gp);
                    var s = device.queue().submit(e);
                    assertEquals(ComputeException.Code.KERNEL_ERROR, assertThrows(ComputeException.class, () -> s.await(WAIT)).code(), "value " + bad);
                    s.close();
                }
            }
        }
    }
}
