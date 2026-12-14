package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.KitOptions;
import org.dynamisengine.gpu.api.compute.spi.ComputeDevice;
import org.dynamisengine.gpu.api.compute.spi.ComputeDriver;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Epilogue;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * The routing rule for fast routes (the maintainer, 2026-12-14 12:40): a fast route runs only on the backends where its
 * conformance test runs; it checks its preconditions (native Metal, SIMD width 32, shape and alignment) and falls back to
 * the generic kernel otherwise. One test per precondition of each fast route asserts the route is refused when that
 * precondition alone fails, and that the generic kernel is the one dispatched. Each starts from a positive control where
 * every precondition holds and the fast kernel is dispatched. The device is a recording driver behind a real
 * {@link ComputeDevice} with a chosen backend and fingerprint (no GPU), so these run in every build.
 * <ul>
 *   <li>Norms' fast RMS route ({@code norm_rms_fast_*}): native Metal, SIMD width 32 (minimum and maximum subgroup size),
 *       subgroup basic and shuffle, 256-thread groups; RMSNorm without a residual, n at most 4096; the switch.
 *   <li>QuantizedGemm's one-row SKINNY entry ({@code gemm_q_skinny1_*}): native Metal, SIMD width 32, subgroup shuffle,
 *       the paired mapping; FP16 activations; one row of one matrix, Q4_K or Q6_K, n % 16 == 0, k % 1024 == 0, no bias,
 *       activation or gate, A, W, C and the residual on 16 bytes, the group-memory tree; the switch.
 * </ul>
 */
class FastRouteRefusalTest {
    static final Set<String> FEATURES = Set.of(GpuCapabilities.ATOMIC_FLOAT32_ADD, GpuCapabilities.FUSED_FMA, GpuCapabilities.SUBGROUP_ARITHMETIC,
            GpuCapabilities.SUBGROUP_BALLOT, GpuCapabilities.SUBGROUP_BASIC, GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_VOTE);

    /** A fingerprint like the M4 Max's (storage offsets on 4 bytes, so misaligned regions can be bound and dispatched). */
    static GpuCapabilities caps(int minSubgroup, int maxSubgroup, Set<String> features, int groupThreads) {
        return new GpuCapabilities(1L << 30, 1L << 30, 4, 31, 4096, new Dimensions(groupThreads, groupThreads, 64), groupThreads,
                new Dimensions(65535, 65535, 65535), Set.of(GpuCapabilities.FP16, GpuCapabilities.FP32, GpuCapabilities.INT32, GpuCapabilities.BOOL),
                features, false, minSubgroup, maxSubgroup, 32768);
    }

    static GpuCapabilities apple() { return caps(32, 32, FEATURES, 1024); }

    static Set<String> without(String feature) {
        var s = new HashSet<>(FEATURES);
        s.remove(feature);
        return Set.copyOf(s);
    }

    String savedNorms, savedSkinny1, savedGeometry, savedVariant;
    int savedThreads;

    @BeforeEach void save() {
        savedNorms = Norms.fastMode; savedSkinny1 = QuantizedGemm.skinny1Mode; savedVariant = QuantizedGemm.skinnyVariant;
        savedGeometry = QuantizedGemm.skinny1GeometryMode;
        savedThreads = QuantizedGemm.threadsOverride;
        // the defaults, whatever this JVM's properties say
        Norms.fastMode = "true"; QuantizedGemm.skinny1Mode = "true"; QuantizedGemm.skinnyVariant = null; QuantizedGemm.threadsOverride = 0;
        QuantizedGemm.skinny1GeometryMode = "true";
    }

    @AfterEach void restore() {
        Norms.fastMode = savedNorms; QuantizedGemm.skinny1Mode = savedSkinny1; QuantizedGemm.skinnyVariant = savedVariant;
        QuantizedGemm.skinny1GeometryMode = savedGeometry;
        QuantizedGemm.threadsOverride = savedThreads;
    }

    // --- Norms' fast RMS route ---------------------------------------------------------------------------------------

    /** The kernel one norm dispatches on a device of this backend and fingerprint. */
    static String norm(Backend backend, GpuCapabilities caps, Norms.Kind kind, boolean residual, int n) {
        var driver = new RecordingDriver();
        try (var device = new FakeAdapter(driver, backend, caps).open(); var norms = Norms.create(device, Precision.FP16, Precision.FP16);
             var x = buf(device, 2L * n); var w = buf(device, 4L * n); var y = buf(device, 2L * n); var r = buf(device, 2L * n);
             var h = buf(device, 2L * n); var b = buf(device, 4L * n); var e = device.encoder()) {
            norms.encode(e, kind, x, residual ? r : null, residual ? h : null, w, kind == Norms.Kind.LAYER ? b : null, y, Norms.Shape.of(1, n, 1e-5f));
            try (var s = device.queue().submit(e)) { assertTrue(s.await(java.time.Duration.ofSeconds(5))); }
        }
        assertEquals(1, driver.dispatched.size(), "one norm dispatch: " + driver.dispatched);
        return driver.dispatched.getFirst();
    }

    static final String NORM_FAST = "norm_rms_fast_f16_h", NORM_GENERIC = "norm_f16_h";

    @Test void normFastRouteWhenEveryPreconditionHolds() {
        assertTrue(Norms.fastFits(Backend.METAL, apple()));
        assertEquals(NORM_FAST, norm(Backend.METAL, apple(), Norms.Kind.RMS, false, 4096));
        assertEquals(NORM_FAST, norm(Backend.METAL, apple(), Norms.Kind.RMS, false, 1));
    }

    @Test void normRefusedOffNativeMetal() {
        assertFalse(Norms.fastFits(Backend.VULKAN, apple()));
        assertEquals(NORM_GENERIC, norm(Backend.VULKAN, apple(), Norms.Kind.RMS, false, 4096), "Vulkan with an Apple fingerprint");
        assertEquals(NORM_GENERIC, norm(Backend.MOCK, apple(), Norms.Kind.RMS, false, 4096), "the mock backend");
    }

    @Test void normRefusedUnlessSimdWidth32() {
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(4, 32, FEATURES, 1024), Norms.Kind.RMS, false, 4096), "subgroups 4 to 32 (MoltenVK's report)");
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(32, 64, FEATURES, 1024), Norms.Kind.RMS, false, 4096), "subgroups 32 to 64");
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(16, 16, FEATURES, 1024), Norms.Kind.RMS, false, 4096), "16-wide subgroups");
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(64, 64, FEATURES, 1024), Norms.Kind.RMS, false, 4096), "64-wide subgroups");
    }

    @Test void normRefusedWithoutSubgroupShuffleOrBasic() {
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(32, 32, without(GpuCapabilities.SUBGROUP_SHUFFLE), 1024), Norms.Kind.RMS, false, 4096));
        assertEquals(NORM_GENERIC, norm(Backend.METAL, caps(32, 32, without(GpuCapabilities.SUBGROUP_BASIC), 1024), Norms.Kind.RMS, false, 4096));
    }

    @Test void normRefusedBelow256ThreadGroups() {
        // the generic kernel needs 256-thread groups too, so such a device runs no norm at all: the predicate is the check
        assertFalse(Norms.fastFits(Backend.METAL, caps(32, 32, FEATURES, 128)));
        assertTrue(Norms.fastFits(Backend.METAL, caps(32, 32, FEATURES, 256)));
    }

    @Test void normRefusedAbove4096() {
        assertEquals(NORM_GENERIC, norm(Backend.METAL, apple(), Norms.Kind.RMS, false, Norms.FAST_MAX_N + 1));
        assertEquals(NORM_GENERIC, norm(Backend.METAL, apple(), Norms.Kind.RMS, false, 8192));
    }

    @Test void normRefusedWithAResidual() {
        assertEquals(NORM_GENERIC, norm(Backend.METAL, apple(), Norms.Kind.RMS, true, 4096));
    }

    @Test void normRefusedForLayerNorm() {
        assertEquals(NORM_GENERIC, norm(Backend.METAL, apple(), Norms.Kind.LAYER, false, 4096));
    }

    @Test void normRefusedWhenSwitchedOff() {
        Norms.fastMode = "false";
        assertEquals(NORM_GENERIC, norm(Backend.METAL, apple(), Norms.Kind.RMS, false, 4096));
    }

    // --- QuantizedGemm's one-row SKINNY entry ----------------------------------------------------------------------

    /** One quantized GEMM call: its shape, format, epilogue, region offsets and activation type. */
    record Call(GemmF16.Input input, Format format, GemmF16.Shape shape, Epilogue epilogue, int aOffset, int wOffset, int cOffset, int rOffset) {
        static Call of(Format format, int m, int n, int k) { return new Call(GemmF16.Input.FP16, format, GemmF16.Shape.ofTransposedB(m, n, k, 1, 0), Epilogue.NONE, 0, 0, 0, 0); }
        Call with(Epilogue e) { return new Call(input, format, shape, e, aOffset, wOffset, cOffset, rOffset); }
        Call with(GemmF16.Shape s) { return new Call(input, format, s, epilogue, aOffset, wOffset, cOffset, rOffset); }
        Call with(GemmF16.Input in) { return new Call(in, format, shape, epilogue, aOffset, wOffset, cOffset, rOffset); }
        Call offsets(int a, int w, int c, int r) { return new Call(input, format, shape, epilogue, a, w, c, r); }
    }

    static final Call ROW = Call.of(Format.Q4K, 1, 64, 4096);

    /** The kernel one quantized GEMM call dispatches on a device of this backend and fingerprint (AUTO, FP16 output). */
    static String gemv(Backend backend, GpuCapabilities caps, Call call) {
        var driver = new RecordingDriver();
        var s = call.shape();
        var w = new QuantizedMatrix(call.format(), call.format().kQuant() ? 256 : 32, s.n(), s.k());
        try (var device = new FakeAdapter(driver, backend, caps).open(); var gemm = QuantizedGemm.create(device, call.input(), Precision.FP16);
             var a = buf(device, call.aOffset() + 2L * s.aElements() + 16); var wb = buf(device, call.wOffset() + w.bytes() + 16);
             var c = buf(device, call.cOffset() + 2L * s.cElements() + 16); var r = buf(device, call.rOffset() + 2L * s.cElements() + 16);
             var bias = buf(device, 2L * s.n() + 16); var gate = buf(device, 2L * s.cElements() + 16);
             var av = a.slice(call.aOffset(), 2L * s.aElements()); var wv = wb.slice(call.wOffset(), w.bytes());
             var cv = c.slice(call.cOffset(), (2L * s.cElements() + 3) & ~3L); var rv = r.slice(call.rOffset(), (2L * s.cElements() + 3) & ~3L);
             var e = device.encoder()) {
            var ep = call.epilogue();
            gemm.encode(e, av, w, wv, cv, s, ep, ep.bias() == Epilogue.Bias.NONE ? null : bias, ep.gated() ? gate : null, ep.residual() ? rv : null);
            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(java.time.Duration.ofSeconds(5))); }
        }
        assertEquals(1, driver.dispatched.size(), "one GEMM dispatch: " + driver.dispatched);
        return driver.dispatched.getFirst();
    }

    static boolean oneRow(String kernel) { return kernel.startsWith("gemm_q_skinny1"); }

    static void refused(Backend backend, GpuCapabilities caps, Call call, String what) {
        String k = gemv(backend, caps, call);
        assertFalse(oneRow(k), what + ": the one-row entry must be refused, got " + k);
        assertTrue(k.startsWith("gemm_q_skinny"), what + ": the generic SKINNY runs, got " + k);
    }

    @Test void skinny1WhenEveryPreconditionHolds() {
        assertTrue(QuantizedGemm.skinny1Fits(Backend.METAL, apple(), 32));
        // llama.cpp's launch geometry, the default (Phase 3 item 4)
        assertEquals("gemm_q_skinny1g_q4k_h", gemv(Backend.METAL, apple(), ROW));
        assertEquals("gemm_q_skinny1g_q6k_h", gemv(Backend.METAL, apple(), Call.of(Format.Q6K, 1, 64, 4096)));
        assertEquals("gemm_q_skinny1g_q4k_h", gemv(Backend.METAL, apple(), ROW.with(Epilogue.NONE.withResidual())), "the residual is kept");
        assertEquals("gemm_q_skinny1g_q4k_h", gemv(Backend.METAL, apple(), ROW.with(GemmF16.Shape.ofTransposedB(1, 64, 4096, 0.5f, 0.25f))), "alpha and beta are kept");
        assertEquals("gemm_q_skinny1g_q4k_h", gemv(Backend.METAL, apple(), ROW.offsets(16, 32, 48, 64)), "16-byte offsets");
        // and the 256-thread entry where the geometry is switched off
        QuantizedGemm.skinny1GeometryMode = "false";
        assertEquals("gemm_q_skinny1_q4k_h", gemv(Backend.METAL, apple(), ROW));
        assertEquals("gemm_q_skinny1_q6k_h", gemv(Backend.METAL, apple(), Call.of(Format.Q6K, 1, 64, 4096)));
    }

    @Test void skinny1RefusalsHoldInBothGeometries() {
        for (String geometry : new String[] {"true", "false"}) {
            QuantizedGemm.skinny1GeometryMode = geometry;
            refused(Backend.VULKAN, apple(), ROW, "geometry " + geometry + ", off native Metal");
            refused(Backend.METAL, caps(4, 32, FEATURES, 1024), ROW, "geometry " + geometry + ", SIMD width 4 to 32");
            refused(Backend.METAL, apple(), Call.of(Format.Q4K, 1, 40, 4096), "geometry " + geometry + ", n % 16 = 8");
            refused(Backend.METAL, apple(), ROW.offsets(4, 0, 0, 0), "geometry " + geometry + ", A on 4 bytes");
        }
    }

    @Test void skinny1RefusedOffNativeMetal() {
        assertFalse(QuantizedGemm.skinny1Fits(Backend.VULKAN, apple(), 32));
        refused(Backend.VULKAN, apple(), ROW, "Vulkan with an Apple fingerprint (fixed 32-wide subgroups)");
        refused(Backend.MOCK, apple(), ROW, "the mock backend");
    }

    @Test void skinny1RefusedUnlessSimdWidth32() {
        refused(Backend.METAL, caps(4, 32, FEATURES, 1024), ROW, "subgroups 4 to 32 (MoltenVK's report)");
        refused(Backend.METAL, caps(32, 64, FEATURES, 1024), ROW, "subgroups 32 to 64");
        refused(Backend.METAL, caps(16, 16, FEATURES, 1024), ROW, "16-wide subgroups");
        refused(Backend.METAL, caps(64, 64, FEATURES, 1024), ROW, "64-wide subgroups");
        assertFalse(QuantizedGemm.skinny1Fits(Backend.METAL, caps(32, 64, FEATURES, 1024), 32), "the fingerprint itself, whatever the mapping");
    }

    @Test void skinny1RefusedWithoutSubgroupShuffle() {
        refused(Backend.METAL, caps(32, 32, without(GpuCapabilities.SUBGROUP_SHUFFLE), 1024), ROW, "no subgroup shuffle");
    }

    @Test void skinny1RefusedOutsideThePairedMapping() {
        QuantizedGemm.threadsOverride = 16;
        refused(Backend.METAL, apple(), ROW, "the 16 x 1 mapping forced");
    }

    @Test void skinny1RefusedWhenSwitchedOff() {
        QuantizedGemm.skinny1Mode = "false";
        refused(Backend.METAL, apple(), ROW, "dynamismlkernels.skinny1=false");
    }

    @Test void skinny1RefusedForAForcedTreeVariant() {
        QuantizedGemm.skinnyVariant = "sh";
        refused(Backend.METAL, apple(), ROW, "the shuffle-tree variant forced");
    }

    @Test void skinny1RefusedForBf16Activations() {
        refused(Backend.METAL, apple(), ROW.with(GemmF16.Input.BF16), "BF16 activations");
    }

    @Test void skinny1RefusedForMoreThanOneRow() {
        refused(Backend.METAL, apple(), ROW.with(GemmF16.Shape.ofTransposedB(2, 64, 4096, 1, 0)), "two rows");
        refused(Backend.METAL, apple(), ROW.with(GemmF16.Shape.ofTransposedB(1, 64, 4096, 1, 0).withBatch(2, 4096, 0, 64)), "a batch of two");
    }

    @Test void skinny1RefusedOffTheShapeMultiples() {
        refused(Backend.METAL, apple(), Call.of(Format.Q4K, 1, 40, 4096), "n % 16 = 8");
        refused(Backend.METAL, apple(), Call.of(Format.Q6K, 1, 4095, 4096), "odd n");
        refused(Backend.METAL, apple(), Call.of(Format.Q4K, 1, 64, 4352), "k % 1024 = 256");
        refused(Backend.METAL, apple(), Call.of(Format.Q6K, 1, 64, 512), "k = 512");
    }

    @Test void skinny1RefusedForOtherFormats() {
        refused(Backend.METAL, apple(), Call.of(Format.Q5K, 1, 64, 4096), "Q5_K");
        refused(Backend.METAL, apple(), Call.of(Format.Q4, 1, 64, 4096), "Q4");
        refused(Backend.METAL, apple(), Call.of(Format.Q8, 1, 64, 4096), "Q8");
    }

    @Test void skinny1RefusedForABiasActivationOrGate() {
        refused(Backend.METAL, apple(), ROW.with(Epilogue.NONE.withBias(Epilogue.Bias.COLUMN)), "a bias");
        refused(Backend.METAL, apple(), ROW.with(Epilogue.NONE.withActivation(Epilogue.Activation.SILU)), "an activation");
        refused(Backend.METAL, apple(), ROW.with(Epilogue.NONE.withGate()), "a gate");
    }

    @Test void skinny1RefusedForRegionsOff16Bytes() {
        refused(Backend.METAL, apple(), ROW.offsets(4, 0, 0, 0), "A on 4 bytes");
        refused(Backend.METAL, apple(), ROW.offsets(0, 4, 0, 0), "W on 4 bytes");
        refused(Backend.METAL, apple(), ROW.offsets(0, 0, 4, 0), "C on 4 bytes");
        refused(Backend.METAL, apple(), ROW.with(Epilogue.NONE.withResidual()).offsets(0, 0, 0, 4), "the residual on 4 bytes");
    }

    @Test void skinny1RoutesTheSameInFastExactMode() {
        var exact = new KitOptions(true, false);
        assertEquals("gemm_q_skinny1g_q4k_h", exact.call(() -> gemv(Backend.METAL, apple(), ROW)));
        exact.run(() -> refused(Backend.VULKAN, apple(), ROW, "fast exact, off native Metal"));
    }

    // --- the fake device -------------------------------------------------------------------------------------------

    static GpuBuffer buf(GpuDevice device, long bytes) {
        return device.allocate(new BufferDescriptor((bytes + 3) & ~3L, Set.of(BufferUsage.STORAGE), Placement.PRIVATE));
    }

    record FakeAdapter(ComputeDriver driver, Backend backend, GpuCapabilities capabilities) implements GpuAdapter {
        public String id() { return "fake:" + backend; }
        public String name() { return "fake " + backend; }
        public GpuDevice open() { return new ComputeDevice(this, driver); }
    }

    /** Records each dispatch's entry point; pipeline creation and recording only. */
    static final class RecordingDriver implements ComputeDriver {
        final List<String> dispatched = new ArrayList<>();
        public Object pipeline(PipelineDescriptor d) { return new Object(); }
        @Override public PipelineLimits pipelineLimits(Object pipeline, PipelineDescriptor descriptor, GpuCapabilities caps) {
            return new PipelineLimits(caps.maxGroupThreads(), 32, 0, PipelineLimits.SharedMemorySource.COMPILED_PIPELINE);
        }
        public Object allocate(BufferDescriptor d) { return new Object(); }
        public void releaseBuffer(Object b) {}
        public void releasePipeline(Object p) {}
        public ByteBuffer map(Object b, long offset, long bytes, Access access) { return ByteBuffer.allocate(Math.toIntExact(bytes)); }
        public void unmap(Object b, Access access) {}
        public Job submit(List<Command> commands) {
            for (var command : commands) {
                // the device's own capability probe (fma_probe) runs once on first use; only the primitive's dispatches count
                if (command instanceof Dispatch d && !d.descriptor().entryPoint().equals("fma_probe")) dispatched.add(d.descriptor().entryPoint());
                if (command instanceof Download d) d.result().complete(new byte[Math.toIntExact(d.source().bytes())]);
            }
            return new Job() {
                public GpuSubmission.Status poll() { return GpuSubmission.Status.COMPLETE; }
                public void close() {}
            };
        }
        public void close() {}
    }

}
