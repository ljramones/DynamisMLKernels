package org.dynamisengine.nn.gpu.primitives;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.List;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.DispatchTiming;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.dynamisengine.gpu.api.compute.kit.KitOptions;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
class MetalQuantizedTest extends QuantizedConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    /**
     * The label of a SKINNY call that fits the one-row entry: qgemm.skinny1g (llama.cpp's geometry) or qgemm.skinny1 where
     * the instance runs the entry (Phase 3), else the generic qgemm.skinny.
     */
    static String oneRowLabel(QuantizedGemm g, QuantizedMatrix.Format format) {
        if (!g.skinny1Route()) return "qgemm.skinny";
        return (g.skinny1Geometry() ? "qgemm.skinny1g." : "qgemm.skinny1.") + (format == QuantizedMatrix.Format.Q6K ? "q6k" : "q4k");
    }

    /** In every thread mapping the device has. */
    @Test void packedDownMatchesFixedOrderWithResidual() { forEachMapping(this::packedDownMatchesFixedOrderWithResidualInMapping); }

    private void packedDownMatchesFixedOrderWithResidualInMapping() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var input = GemmF16.Input.FP16;
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        var epilogue = GemmF16.Epilogue.NONE.withResidual();
        var random = new SplittableRandom(17121);
        var shape = GemmF16.Shape.ofTransposedB(1, 4096, 14336, 1, 0);
        var small = GemmF16.Shape.ofTransposedB(1, 8, shape.k(), 1, 0);
        short[] x = activations(input, shape.k(), random);
        x[0] = 0; x[1] = (short) 0x8000; x[2] = 1;
        short[] residual = activations(input, shape.n(), random);
        for (int i = small.n(); i < residual.length; i++) residual[i] = residual[i % small.n()];
        try (var auto = QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16);
             var exact = new KitOptions(true, false).call(() -> QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16));
             var forced = QuantizedGemm.create(device, skinny, input, Precision.FP16)) {
            for (var format : List.of(QuantizedMatrix.Format.Q4K, QuantizedMatrix.Format.Q6K)) {
                var weights = new QuantizedMatrix(format, 256, shape.n(), shape.k());
                var patterns = new QuantizedMatrix(format, 256, small.n(), small.k());
                byte[] compact = patterns.quantize(QuantizedMatrixTest.random(small.n() * small.k(), random, 0.125));
                if (format == QuantizedMatrix.Format.Q6K) {
                    for (int i = Math.toIntExact(patterns.parameterOffset()); i < compact.length; i += 20)
                        compact[i + 4] = -97;   // exercise signed per-sub-block scales
                }
                short[] expected = new short[small.n()];
                QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(x), patterns, compact, expected,
                        small, epilogue, null, null, residual);
                try (var a = buffer(2L * shape.k()); var w = buffer(weights.bytes()); var r = buffer(2L * shape.n());
                     var c = buffer(2L * shape.n()); var e = device.encoder()) {
                    e.profile().upload(a, halfBytes(x)).upload(w, repeatKRows(weights, patterns, compact)).upload(r, halfBytes(residual));
                    auto.encode(e, a, weights, w, c, shape, epilogue, null, null, r);
                    var direct = e.download(c);
                    forced.encode(e, a, weights, w, c, shape, epilogue, null, null, r);
                    var stock = e.download(c);
                    exact.encode(e, a, weights, w, c, shape, epilogue, null, null, r);
                    String label = format == QuantizedMatrix.Format.Q4K ? "qgemm.skinny.q4k.down" : "qgemm.skinny.q6k.down";
                    // the forced SKINNY instance: the one-row entry where it runs (Phase 3; the paired mapping), else the generic kernel
                    String stockLabel = oneRowLabel(forced, format);
                    try (var sub = device.queue().submit(e)) {
                        assertTrue(sub.await(WAIT));
                        // fast exact (contract v2 C2.8): reproducible mode runs C2.1 at one row, here the packed kernel
                        assertEquals(List.of(label, stockLabel, label),
                                sub.dispatchTimings().stream().map(DispatchTiming::label).toList());
                    }
                    assertArrayEquals(stock.bytes(), direct.bytes());
                    var actual = ByteBuffer.wrap(direct.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
                    for (int i = 0; i < shape.n(); i++) assertEquals(expected[i % small.n()], actual.get(i));
                }
            }
        }
    }

    /** In every thread mapping the device has. */
    @Test void packedKvMatchesCpuAndHonoursForcedAndReproducibleRouting() { forEachMapping(this::packedKvMatchesCpuAndHonoursForcedAndReproducibleRoutingInMapping); }

    private void packedKvMatchesCpuAndHonoursForcedAndReproducibleRoutingInMapping() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var shape = GemmF16.Shape.ofTransposedB(1, 1024, 4096, 1, 0);
        var scaled = GemmF16.Shape.ofTransposedB(1, 1024, 4096, 0.5f, 0);
        var rng = new SplittableRandom(1700419);
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        var input = GemmF16.Input.FP16;
        short[] x = activations(input, shape.k(), rng);
        x[0] = 0; x[1] = (short) 0x8000; x[2] = 1;
        try (var auto = QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16);
             var exact = new KitOptions(true, false).call(() -> QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16));
             var stock = QuantizedGemm.create(device, skinny, input, Precision.FP16)) {
            for (var format : List.of(QuantizedMatrix.Format.Q4K, QuantizedMatrix.Format.Q6K)) {
                var w = new QuantizedMatrix(format, 256, shape.n(), shape.k());
                byte[] packed = w.quantize(QuantizedMatrixTest.random(shape.n() * shape.k(), rng, 0.125));
                if (format == QuantizedMatrix.Format.Q6K) {
                    for (int i = Math.toIntExact(w.parameterOffset()); i < packed.length; i += 20)
                        packed[i + 4] = -101;
                }
                short[] expected = new short[shape.n()];
                QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(x), w, packed, expected,
                        shape, GemmF16.Epilogue.NONE, null, null, null);
                try (var a = buffer(2L * shape.k()); var weights = buffer(w.bytes());
                     var c = buffer(2L * shape.n()); var e = device.encoder()) {
                    e.profile().upload(a, halfBytes(x)).upload(weights, packed);
                    auto.encode(e, a, w, weights, c, shape);
                    var direct = e.download(c);
                    stock.encode(e, a, w, weights, c, shape);
                    var forced = e.download(c);
                    exact.encode(e, a, w, weights, c, shape);
                    auto.encode(e, a, w, weights, c, scaled);
                    String label = format == QuantizedMatrix.Format.Q4K ? "qgemm.skinny.q4k.kv" : "qgemm.skinny.q6k.kv";
                    // SKINNY at this shape outside the packed kernel (the forced instance, and alpha 0.5): the one-row entry
                    // where it runs (Phase 3; the paired mapping), else the generic kernel
                    assertEquals(auto.skinny1Route(), stock.skinny1Route());
                    String one = oneRowLabel(auto, format);
                    try (var sub = device.queue().submit(e)) {
                        assertTrue(sub.await(WAIT));
                        // fast exact (contract v2 C2.8): reproducible mode runs C2.1 at one row, here the packed kernel
                        assertEquals(List.of(label, one, label, one),
                                sub.dispatchTimings().stream().map(DispatchTiming::label).toList());
                    }
                    assertArrayEquals(halfBytes(expected), direct.bytes());
                    assertArrayEquals(forced.bytes(), direct.bytes());
                }
            }
        }
    }

    /**
     * Phase 3: the single-row q|k|v dispatch equals the three SKINNY dispatches byte for byte, and the CPU reference
     * (C2.1), with v in Q4_K and in Q6_K, in default and reproducible (fast exact) mode.
     */
    @Test void packedQkvMatchesTheThreeSkinnyDispatches() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var rng = new SplittableRandom(1700420);
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        var input = GemmF16.Input.FP16;
        var qShape = GemmF16.Shape.ofTransposedB(1, 4096, 4096, 1, 0);
        var kvShape = GemmF16.Shape.ofTransposedB(1, 1024, 4096, 1, 0);
        short[] x = activations(input, 4096, rng);
        x[0] = 0; x[1] = (short) 0x8000; x[2] = 1;
        try (var auto = QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16);
             var exact = new KitOptions(true, false).call(() -> QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16));
             var stock = QuantizedGemm.create(device, skinny, input, Precision.FP16)) {
            assertTrue(auto.supportsPackedQkv());
            for (var vFormat : List.of(QuantizedMatrix.Format.Q4K, QuantizedMatrix.Format.Q6K)) {
                var q = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 4096, 4096);
                var k = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 1024, 4096);
                var v = new QuantizedMatrix(vFormat, 256, 1024, 4096);
                byte[] qp = q.quantize(QuantizedMatrixTest.random(4096 * 4096, rng, 0.125));
                byte[] kp = k.quantize(QuantizedMatrixTest.random(1024 * 4096, rng, 0.125));
                byte[] vp = v.quantize(QuantizedMatrixTest.random(1024 * 4096, rng, 0.125));
                if (vFormat == QuantizedMatrix.Format.Q6K) {
                    for (int i = Math.toIntExact(v.parameterOffset()); i < vp.length; i += 20)
                        vp[i + 4] = -101;
                }
                short[] eq = new short[4096], ek = new short[1024], ev = new short[1024];
                QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(x), q, qp, eq, qShape, GemmF16.Epilogue.NONE, null, null, null);
                QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(x), k, kp, ek, kvShape, GemmF16.Epilogue.NONE, null, null, null);
                QuantizedGemm.referenceF16(skinny, GemmF16.Elements.fp16(x), v, vp, ev, kvShape, GemmF16.Epilogue.NONE, null, null, null);
                short[] expected = new short[6144];
                System.arraycopy(eq, 0, expected, 0, 4096);
                System.arraycopy(ek, 0, expected, 4096, 1024);
                System.arraycopy(ev, 0, expected, 5120, 1024);
                try (var a = buffer(2L * 4096); var qw = buffer(q.bytes()); var kw = buffer(k.bytes()); var vw = buffer(v.bytes());
                     var fused = buffer(2L * 6144); var fusedExact = buffer(2L * 6144); var separate = buffer(2L * 6144);
                     var sq = separate.slice(0, 2L * 4096); var sk = separate.slice(2L * 4096, 2L * 1024); var sv = separate.slice(2L * 5120, 2L * 1024);
                     var e = device.encoder()) {
                    e.profile().upload(a, halfBytes(x)).upload(qw, qp).upload(kw, kp).upload(vw, vp);
                    auto.encodePackedQkv(e, a, q, qw, k, kw, v, vw, fused);
                    exact.encodePackedQkv(e, a, q, qw, k, kw, v, vw, fusedExact);
                    stock.encode(e, a, q, qw, sq, qShape);
                    stock.encode(e, a, k, kw, sk, kvShape);
                    stock.encode(e, a, v, vw, sv, kvShape);
                    var f = e.download(fused);
                    var fx = e.download(fusedExact);
                    var sep = e.download(separate);
                    String label = vFormat == QuantizedMatrix.Format.Q4K ? "qgemm.qkv.q4v" : "qgemm.qkv.q6v";
                    // the three SKINNY dispatches take the one-row entry where it runs (Phase 3): the generic SKINNY's bits
                    String qLabel = oneRowLabel(stock, QuantizedMatrix.Format.Q4K);
                    String vLabel = oneRowLabel(stock, vFormat);
                    try (var sub = device.queue().submit(e)) {
                        assertTrue(sub.await(WAIT));
                        assertEquals(List.of(label, label, qLabel, qLabel, vLabel),
                                sub.dispatchTimings().stream().map(DispatchTiming::label).toList());
                    }
                    assertArrayEquals(halfBytes(expected), f.bytes(), vFormat + ": fused against the CPU reference");
                    assertArrayEquals(sep.bytes(), f.bytes(), vFormat + ": fused against the three SKINNY dispatches");
                    assertArrayEquals(f.bytes(), fx.bytes(), vFormat + ": reproducible mode");
                }
            }
        }
    }

    /**
     * Phase 3 (design note 3a): the q|k|v dispatch with the attention norm folded in equals the norm kernel followed by
     * the three SKINNY dispatches, byte for byte, v in Q4_K and in Q6_K, in default and reproducible (fast exact) mode.
     */
    @Test void packedQkvNormMatchesNormThenTheThreeSkinnyDispatches() throws Exception {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var rng = new SplittableRandom(1700421);
        var input = GemmF16.Input.FP16;
        var qShape = GemmF16.Shape.ofTransposedB(1, 4096, 4096, 1, 0);
        var kvShape = GemmF16.Shape.ofTransposedB(1, 1024, 4096, 1, 0);
        float eps = 1e-5f;
        short[] x = activations(input, 4096, rng);
        float[] nw = new float[4096];
        for (int i = 0; i < nw.length; i++) nw[i] = (float) (0.5 + rng.nextDouble());
        var nwBytes = ByteBuffer.allocate(4 * 4096).order(ByteOrder.LITTLE_ENDIAN);
        for (float f : nw) nwBytes.putFloat(f);
        for (boolean reproducible : new boolean[] {false, true}) {
            var options = new KitOptions(reproducible, false);
            try (var gemm = options.call(() -> QuantizedGemm.createForFixedDispatches(device, input, Precision.FP16));
                 var norms = options.call(() -> Norms.create(device, Precision.FP16, Precision.FP16));
                 var stock = options.call(() -> QuantizedGemm.create(device, QuantizedGemm.Algorithm.SKINNY, input, Precision.FP16))) {
                for (var vFormat : List.of(QuantizedMatrix.Format.Q4K, QuantizedMatrix.Format.Q6K)) {
                    var q = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 4096, 4096);
                    var k = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, 1024, 4096);
                    var v = new QuantizedMatrix(vFormat, 256, 1024, 4096);
                    byte[] qp = q.quantize(QuantizedMatrixTest.random(4096 * 4096, rng, 0.125));
                    byte[] kp = k.quantize(QuantizedMatrixTest.random(1024 * 4096, rng, 0.125));
                    byte[] vp = v.quantize(QuantizedMatrixTest.random(1024 * 4096, rng, 0.125));
                    try (var a = buffer(2L * 4096); var w = buffer(4L * 4096); var y = buffer(2L * 4096);
                         var qw = buffer(q.bytes()); var kw = buffer(k.bytes()); var vw = buffer(v.bytes());
                         var fused = buffer(2L * 6144); var separate = buffer(2L * 6144);
                         var sq = separate.slice(0, 2L * 4096); var sk = separate.slice(2L * 4096, 2L * 1024); var sv = separate.slice(2L * 5120, 2L * 1024);
                         var e = device.encoder()) {
                        e.profile().upload(a, halfBytes(x)).upload(w, nwBytes.array()).upload(qw, qp).upload(kw, kp).upload(vw, vp);
                        gemm.encodePackedQkvNorm(e, a, w, eps, q, qw, k, kw, v, vw, fused);
                        norms.encode(e, Norms.Kind.RMS, a, null, null, w, null, y, Norms.Shape.of(1, 4096, eps));
                        stock.encode(e, y, q, qw, sq, qShape);
                        stock.encode(e, y, k, kw, sk, kvShape);
                        stock.encode(e, y, v, vw, sv, kvShape);
                        var f = e.download(fused);
                        var sep = e.download(separate);
                        try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                        assertArrayEquals(sep.bytes(), f.bytes(), vFormat + (reproducible ? " reproducible" : " default") + ": norm prologue against norm + SKINNY");
                    }
                }
            }
        }
    }

    /** In every thread mapping the device has. */
    @Test void ordinaryAutoRecordingCanRebindQ6WeightsAndUpdateParametersGroupsAndFences() { forEachMapping(this::ordinaryAutoRecordingCanRebindQ6WeightsAndUpdateParametersGroupsAndFencesInMapping); }

    private void ordinaryAutoRecordingCanRebindQ6WeightsAndUpdateParametersGroupsAndFencesInMapping() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var shape = GemmF16.Shape.ofTransposedB(1, 4096, 14336, 1, 0);
        var small = GemmF16.Shape.ofTransposedB(1, 1, shape.k(), 0.5f, 0);
        var w = new QuantizedMatrix(QuantizedMatrix.Format.Q6K, 256, shape.n(), shape.k());
        var unit = new QuantizedMatrix(w.format(), 256, 1, w.cols());
        var ep = GemmF16.Epilogue.NONE.withResidual();
        short[] x = new short[shape.k()];
        java.util.Arrays.fill(x, Float.floatToFloat16(1f / 16384));
        var values = new float[shape.k()];
        java.util.Arrays.fill(values, 1.0f);
        byte[] row = unit.quantize(values);
        short[] one = {Float.floatToFloat16(1.0f)}, expected = new short[1];
        QuantizedGemm.referenceF16(QuantizedGemm.Algorithm.SKINNY, GemmF16.Elements.fp16(x), unit, row, expected, small, ep, null, null, one);
        assertNotEquals(one[0], expected[0]);
        try (var policy = QuantizedGemm.create(device, GemmF16.Input.FP16, Precision.FP16);
             var a = buffer(2L * w.cols()); var empty = buffer(w.bytes()); var replacement = buffer(w.bytes());
             var c = buffer(2L * w.rows()); var dst = buffer(c.bytes()); var residual = buffer(c.bytes()); var ones = buffer(c.bytes());
             var fence = device.fence()) {
            try (var setup = device.encoder()) {
                setup.upload(a, halfBytes(x)).fill(empty, 0).upload(replacement, repeatKRows(w, unit, row))
                        .fill(residual, 0).fill(ones, 0x3c003c00).fill(c, 0).fill(dst, 0xc200c200);
                try (var done = device.queue().submit(setup)) { assertTrue(done.await(WAIT)); }
            }
            try (var e = device.encoder()) {
                policy.encode(e, a, w, empty, c, shape, ep, null, null, residual);
                try (var rec = e.record()) {
                    assertEquals(1, rec.dispatches());
                    rec.signal(fence, 1);
                    try (var first = device.queue().submit(rec)) {
                        assertTrue(fence.await(1, WAIT)); assertTrue(first.await(WAIT));
                    }
                    assertThrows(org.dynamisengine.gpu.api.compute.ComputeException.class, () -> rec.bind(0, 2, empty));
                    assertThrows(org.dynamisengine.gpu.api.compute.ComputeException.class, () -> rec.parameters(0, new byte[0]));
                    byte[] params = org.dynamisengine.gpu.api.compute.kit.ParameterLayout.of(GemmF16.KERNELS, "gemm_q_skinny_h").block()
                            .u32("m", 1).u32("n", w.rows()).u32("k", w.cols()).u32("lda", shape.lda()).u32("ldb", w.cols())
                            .u32("ldc", shape.ldc()).f32("alpha", 0.5f).f32("beta", 0).bool("transB", true)
                            .u32("strideA", shape.strideA()).u32("strideB", 0).u32("strideC", shape.strideC()).bool("transA", false)
                            .u32("bias", 0).u32("act", 0).bool("gated", false).bool("residual", true)
                            .u32("qparams", w.parameterOffset() / 4).u32("qhigh", w.highOffset() / 4).bytes();
                    rec.bind(0, 1, replacement).bind(0, 2, dst).bind(0, 5, ones)
                            .parameters(0, params).groups(0, new org.dynamisengine.gpu.api.compute.Dimensions(1, 1, 1))
                            .waitFor(fence, 1).signal(fence, 2);
                    try (var second = device.queue().submit(rec)) {
                        assertTrue(fence.await(2, WAIT)); assertTrue(second.await(WAIT));
                    }
                    try (var read = device.encoder()) {
                        var original = read.download(c); var edited = read.download(dst);
                        try (var done = device.queue().submit(read)) { assertTrue(done.await(WAIT)); }
                        assertArrayEquals(new byte[Math.toIntExact(c.bytes())], original.bytes());
                        var out = ByteBuffer.wrap(edited.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
                        // the replayed grid is one group: the columns one group of the recorded kernel computes (the one-row
                        // entry in llama.cpp's geometry 4, the 256-thread entry 16, the generic SKINNY its mapping's)
                        var path = policy.path(a, w, replacement, dst, shape, ep, ones);
                        int columns = path == QuantizedGemm.Path.SKINNY1G ? QuantizedGemm.SKINNY1G_COLUMNS
                                : path == QuantizedGemm.Path.SKINNY1 ? QuantizedGemm.SKINNY1_COLUMNS
                                : QuantizedGemm.skinnyColumns(QuantizedGemm.threadsFor(device.capabilities()));
                        for (int i = 0; i < w.rows(); i++)
                            assertEquals(i < columns ? expected[0] : (short) 0xc200, out.get(i), path + ": column " + i);
                    }
                }
            }
        }
    }

    /** In every thread mapping the device has. */
    @Test void fixedProjectionRecordingValidatesRangesAndIgnoresOversizedGroupCoordinates() { forEachMapping(this::fixedProjectionRecordingValidatesRangesAndIgnoresOversizedGroupCoordinatesInMapping); }

    private void fixedProjectionRecordingValidatesRangesAndIgnoresOversizedGroupCoordinatesInMapping() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && device.adapter().coreCount() == 40);
        var shape = GemmF16.Shape.ofTransposedB(1, 4096, 14336, 1, 0);
        var w = new QuantizedMatrix(QuantizedMatrix.Format.Q6K, 256, shape.n(), shape.k());
        long bytes = 2L * w.rows();
        try (var policy = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
             var a = buffer(2L * w.cols()); var packed = buffer(w.bytes()); var r = buffer(bytes);
             var storage = buffer(bytes + 16); var out = storage.slice(0, bytes); var shortView = buffer(4)) {
            try (var setup = device.encoder()) {
                setup.fill(a,0).fill(packed,0).fill(r,0x3c003c00).fill(storage,0x12341234);
                try (var done = device.queue().submit(setup)) { assertTrue(done.await(WAIT)); }
            }
            try (var e = device.encoder()) {
                policy.encode(e, a, w, packed, out, shape, GemmF16.Epilogue.NONE.withResidual(), null, null, r);
                try (var rec = e.record()) {
                    for (int slot = 0; slot < 5; slot++) {
                        int binding = slot;
                        assertThrows(org.dynamisengine.gpu.api.compute.ComputeException.class, () -> rec.bind(0, binding, shortView));
                    }
                    rec.groups(0, new org.dynamisengine.gpu.api.compute.Dimensions(shape.n() / 2 + 2, 2, 2));
                    try (var done = device.queue().submit(rec)) { assertTrue(done.await(WAIT)); }
                }
            }
            try (var read = device.encoder()) {
                var result = read.download(storage);
                try (var done = device.queue().submit(read)) { assertTrue(done.await(WAIT)); }
                var actual = ByteBuffer.wrap(result.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer();
                for (int i = 0; i < actual.limit(); i++)
                    assertEquals(i < shape.n() ? (short) 0x3c00 : (short) 0x1234, actual.get(i));
            }
        }
    }

    /**
     * Phase 3 item C, the strong check (FP32): every grouping of the fused up/gate kernel's outputs gives C2.1's FP32 sums
     * bit for bit. The fused kernel stores FP16 only, so each grouping runs as its test probe (src/test/slang/ug_sums_*:
     * gemm_q4k_fused_up_gate_body.slang storing each output's up and gate sums instead of the epilogue; ug_sums_256 is
     * the shipped grouping, 8 outputs per 256-thread group with the group-memory tree), against SKINNY with FP32 output
     * for each projection on the device (every one of the 14,336 rows) and the CPU twin (64 rows). Two trials: raw
     * random weights (every row distinct, so a misplaced output can't match) with decode-like activations (outliers,
     * signed zeros), and quantized weights with Gaussian activations. The FP16 outputs are compared with the shipped
     * kernel in QuantizedConformance.fusedFfnMatchesDependentSkinnyWithRoundedUp.
     */
    @Test void fusedUpGateGroupingsGiveTheC21SumsInFp32() {
        Assumptions.assumeTrue("Apple M4 Max".equals(device.adapter().name()) && QuantizedGemm.pairedFits(device.capabilities()));
        var w = QuantizedGemm.FUSED_FFN_WEIGHTS;
        var skinny = QuantizedGemm.Algorithm.SKINNY;
        var r = new SplittableRandom(30031);
        // base (the shipped grouping), then each other UPGATE_VARIANTS name
        List<String> probes = new java.util.ArrayList<>(List.of("ug_sums_256"));
        for (String v : QuantizedGemm.UPGATE_VARIANTS) if (!v.equals("base")) probes.add("ug_sums_" + v);
        int[] sample = new int[64];
        for (int i = 0; i < sample.length; i++) sample[i] = i < 32 ? i : r.nextInt(w.rows());
        for (int trial = 0; trial < 2; trial++) {
            byte[] up = trial == 0 ? rawWeights(w, r) : quantizedWeights(w, r);
            byte[] gate = trial == 0 ? rawWeights(w, r) : quantizedWeights(w, r);
            short[] a = trial == 0 ? C21Emulation.activations(w.cols(), r) : activations(GemmF16.Input.FP16, w.cols(), r);
            var shape = GemmF16.Shape.ofTransposedB(1, w.rows(), w.cols(), 1f, 0f);
            try (var g = QuantizedGemm.create(device, skinny, GemmF16.Input.FP16, Precision.FP32);
                 var ga = buffer(2L * a.length); var gu = buffer(up.length); var gg = buffer(gate.length);
                 var su = buffer(4L * w.rows()); var sg = buffer(4L * w.rows()); var e = device.encoder()) {
                e.upload(ga, halfBytes(a)).upload(gu, up).upload(gg, gate);
                g.encode(e, ga, w, gu, su, shape);
                g.encode(e, ga, w, gg, sg, shape);
                var upRead = e.download(su);
                var gateRead = e.download(sg);
                var outs = new java.util.ArrayList<org.dynamisengine.gpu.api.compute.GpuBuffer>();
                var pipelines = new java.util.ArrayList<org.dynamisengine.gpu.api.compute.GpuComputePipeline>();
                var reads = new java.util.ArrayList<org.dynamisengine.gpu.api.compute.GpuReadback>();
                try {
                    for (String probe : probes) {
                        var pipeline = sumsProbe(probe);
                        pipelines.add(pipeline);
                        var out = buffer(8L * w.rows());
                        outs.add(out);
                        e.fill(out, 0x7fc01234);   // a NaN pattern: an unwritten sum can't match
                        int outputsPerGroup = pipeline.descriptor().localSize().x() / QuantizedGemm.LANES;
                        e.dispatch(pipeline, java.util.Map.of(0, ga, 1, gu, 2, gg, 3, out), new byte[0],
                                new org.dynamisengine.gpu.api.compute.Dimensions(w.rows() / outputsPerGroup, 1, 1), probe);
                        reads.add(e.download(out));
                    }
                    try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                    var u = ByteBuffer.wrap(upRead.bytes()).order(ByteOrder.LITTLE_ENDIAN);
                    var gs = ByteBuffer.wrap(gateRead.bytes()).order(ByteOrder.LITTLE_ENDIAN);
                    for (int p = 0; p < probes.size(); p++) {
                        var s = ByteBuffer.wrap(reads.get(p).bytes()).order(ByteOrder.LITTLE_ENDIAN);
                        for (int j = 0; j < w.rows(); j++) {
                            assertEquals(u.getInt(4 * j), s.getInt(8 * j), probes.get(p) + " trial " + trial + ": the up sum of output " + j);
                            assertEquals(gs.getInt(4 * j), s.getInt(8 * j + 4), probes.get(p) + " trial " + trial + ": the gate sum of output " + j);
                        }
                    }
                    // SKINNY's sums against the CPU twin on the sampled rows (so the device reference is C2.1's)
                    var sub = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, sample.length, w.cols());
                    for (int m = 0; m < 2; m++) {
                        byte[] rows = q4kRows(w, m == 0 ? up : gate, sample);
                        float[] expect = new float[sample.length];
                        QuantizedGemm.reference(skinny, GemmF16.Elements.fp16(a), sub, rows, expect,
                                GemmF16.Shape.ofTransposedB(1, sample.length, w.cols(), 1f, 0f), GemmF16.Epilogue.NONE, null, null, null);
                        var got = m == 0 ? u : gs;
                        for (int i = 0; i < sample.length; i++)
                            assertEquals(Float.floatToRawIntBits(expect[i]), got.getInt(4 * sample[i]),
                                    (m == 0 ? "up" : "gate") + " trial " + trial + ": SKINNY against the CPU twin at row " + sample[i]);
                    }
                } finally {
                    outs.forEach(org.dynamisengine.gpu.api.compute.GpuBuffer::close);
                    pipelines.forEach(org.dynamisengine.gpu.api.compute.GpuComputePipeline::close);
                }
            }
        }
    }

    /** The pipeline of a ug_sums_* test probe (testkernels): the fused up/gate body storing both FP32 sums per output. */
    private org.dynamisengine.gpu.api.compute.GpuComputePipeline sumsProbe(String name) {
        var probe = Manifest.TEST;
        String entry = probe.getProperty(name + ".entry");
        assertNotNull(entry, "test kernel " + name + " missing from testkernels.properties (tools/build_gpu_shaders.py)");
        int[] local = java.util.Arrays.stream(probe.getProperty(name + ".local").split(",")).mapToInt(Integer::parseInt).toArray();
        byte[] metal;
        try (var in = MetalQuantizedTest.class.getResourceAsStream("testkernels/" + name + ".metal")) {
            assertNotNull(in, "testkernels/" + name + ".metal");
            metal = in.readAllBytes();
        } catch (java.io.IOException ex) {
            throw new java.io.UncheckedIOException(ex);
        }
        var executables = new java.util.EnumMap<org.dynamisengine.gpu.api.compute.Backend, org.dynamisengine.gpu.api.compute.KernelBundle.Executable>(
                org.dynamisengine.gpu.api.compute.Backend.class);
        executables.put(org.dynamisengine.gpu.api.compute.Backend.METAL,
                new org.dynamisengine.gpu.api.compute.KernelBundle.Executable(org.dynamisengine.gpu.api.compute.KernelBundle.Format.MSL_SOURCE, metal));
        var w = QuantizedGemm.FUSED_FFN_WEIGHTS;
        var layout = new org.dynamisengine.gpu.api.compute.BindingLayout(List.of(
                new org.dynamisengine.gpu.api.compute.BindingLayout.BufferBinding(0, org.dynamisengine.gpu.api.compute.Access.READ, 2L * w.cols()),
                new org.dynamisengine.gpu.api.compute.BindingLayout.BufferBinding(1, org.dynamisengine.gpu.api.compute.Access.READ, w.bytes()),
                new org.dynamisengine.gpu.api.compute.BindingLayout.BufferBinding(2, org.dynamisengine.gpu.api.compute.Access.READ, w.bytes()),
                new org.dynamisengine.gpu.api.compute.BindingLayout.BufferBinding(3, org.dynamisengine.gpu.api.compute.Access.WRITE, 8L * w.rows())), 0);
        return device.pipeline(new org.dynamisengine.gpu.api.compute.PipelineDescriptor(
                new org.dynamisengine.gpu.api.compute.KernelBundle("test." + name, "test", executables), entry, layout,
                new org.dynamisengine.gpu.api.compute.Dimensions(local[0], local[1], local[2]), java.util.Map.of(),
                java.util.Set.of(org.dynamisengine.gpu.api.compute.GpuCapabilities.FP32, org.dynamisengine.gpu.api.compute.GpuCapabilities.FP16),
                java.util.Set.of(org.dynamisengine.gpu.api.compute.GpuCapabilities.SUBGROUP_SHUFFLE)));
    }

    /** The packed Q4_K matrix of the given rows of {@code packed} (codes, then the 16-byte records). */
    static byte[] q4kRows(QuantizedMatrix w, byte[] packed, int[] rows) {
        int codes = w.cols() / 2, records = w.cols() / 256 * 16;
        var sub = new QuantizedMatrix(QuantizedMatrix.Format.Q4K, 256, rows.length, w.cols());
        byte[] out = new byte[Math.toIntExact(sub.bytes())];
        for (int i = 0; i < rows.length; i++) {
            System.arraycopy(packed, rows[i] * codes, out, i * codes, codes);
            System.arraycopy(packed, Math.toIntExact(w.parameterOffset()) + rows[i] * records, out,
                    Math.toIntExact(sub.parameterOffset()) + i * records, records);
        }
        return out;
    }
}
