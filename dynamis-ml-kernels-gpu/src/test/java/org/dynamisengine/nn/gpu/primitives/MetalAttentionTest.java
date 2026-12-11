package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.junit.jupiter.api.Test;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.SplittableRandom;
import static org.junit.jupiter.api.Assertions.*;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
class MetalAttentionTest extends AttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    /**
     * Lists, for the job log, which staged attention variants this run actually compiles (Larry's review, 2026-12-11: a run
     * that substitutes the kernel it was asked to run says so). With staging forced, each kernel role, head dimension and
     * output precision prints the bundle selected, its threadgroup memory, and whether the compact kernel stood in for
     * the staged {@code _fast} one: under shader validation, which about doubles a kernel's threadgroup memory, the
     * variants over half the device's limit are replaced. gpu-conformance.sh echoes these lines in both CI jobs. Also
     * prints DynamisGPU's own record of substitutions ({@code KernelVariants.creationFallbacks}).
     */
    @Test void listsTheStagedVariantsThisRunCompiles() {
        boolean validation = "1".equals(System.getenv("MTL_SHADER_VALIDATION"));
        String mode = validation ? "validation" : "fidelity";
        var lines = new java.util.ArrayList<String>();
        var substitutedKernels = new java.util.TreeSet<String>();
        int substituted = 0;
        for (var precision : new Precision[] {Precision.FP16, Precision.FP32}) {
            try (var a = AttentionF16.create(device, precision)) {
                a.stagingForTest(AttentionF16.Staging.STAGED);
                for (int d : new int[] {64, 128, 256}) {
                    var roles = new java.util.LinkedHashMap<String, java.util.function.Supplier<GpuComputePipeline>>();
                    roles.put("forward", () -> a.fusedPipelines(d).get(0));
                    if (a.matrixPath(d)) roles.put("forward.simdgroup", () -> a.fusedPipelines(d).get(2));
                    roles.put("backward.kv", () -> a.backwardPipelines(d, 2048).get(1));
                    roles.put("backward.q", () -> a.backwardPipelines(d, 2048).get(2));
                    if (a.matrixPath(d)) {
                        roles.put("backward.kv.simdgroup", () -> a.matrixBackwardKV(d, 2048));
                        roles.put("backward.q.simdgroup", () -> a.matrixBackwardQ(d, 2048));
                    }
                    for (var role : roles.entrySet()) {
                        String line;
                        try {
                            var p = role.getValue().get();
                            String bundle = p.descriptor().kernel().name().replace("dynamisgpu.primitives.", "");
                            boolean fast = bundle.endsWith("_fast");
                            if (!fast) {
                                substituted++;
                                substitutedKernels.add(bundle + "_fast/" + p.descriptor().entryPoint());
                            }
                            line = String.format(java.util.Locale.ROOT, "STAGING-VARIANTS|%s|%s|D %d|%s|%s|%s/%s|%d bytes", mode, role.getKey(), d,
                                    precision, fast ? "staged" : "COMPACT (substituted)", bundle, p.descriptor().entryPoint(), p.limits().groupSharedBytes());
                        } catch (RuntimeException e) {
                            line = String.format(java.util.Locale.ROOT, "STAGING-VARIANTS|%s|%s|D %d|%s|not available (%s)", mode, role.getKey(), d, precision, e.getMessage());
                        }
                        lines.add(line);
                    }
                }
            }
        }
        lines.add(String.format(java.util.Locale.ROOT, "STAGING-VARIANTS|%s|summary|%d compact kernels stood in for staged ones|DynamisGPU record: %s",
                mode, substituted, org.dynamisengine.gpu.api.compute.kit.KernelVariants.creationFallbacks(device)));
        System.out.println("Staged attention variants (one line each, so a line-anchored grep finds the first):");
        lines.forEach(System.out::println);
        if (!validation) assertEquals(0, substituted, "outside shader validation every staged variant fits: " + lines);
        else assertEquals(EXCLUDED_UNDER_VALIDATION, substitutedKernels,
                "the staged kernels shader validation replaces must match the record in docs/primitives.md: " + lines);
    }

    /**
     * The staged kernels the Metal validation job can't run, recorded with the reason in docs/primitives.md ("Kernels the
     * shader-validation job doesn't run", Larry's decision 2026-12-11): each is over half the 32,768-byte threadgroup
     * limit, which shader validation about doubles. Staged bundle / entry point.
     */
    private static final java.util.SortedSet<String> EXCLUDED_UNDER_VALIDATION = new java.util.TreeSet<>(List.of(
            "attn_flash_128_fast/attn_flash_128", "attn_flash_128_f32_fast/attn_flash_128_f32",
            "attn_flash_256_fast/attn_flash_256", "attn_flash_256_f32_fast/attn_flash_256_f32",
            "attn_flash_simdgroup_fast/attn_flash_128_simdgroup", "attn_flash_simdgroup_fast/attn_flash_128_f32_simdgroup",
            "attn_bwd_kv_128_fast/attn_bwd_kv_128", "attn_bwd_q_128_fast/attn_bwd_q_128",
            "attn_bwd_kv_256_fast/attn_bwd_kv_256", "attn_bwd_q_256_fast/attn_bwd_q_256",
            "attn_bwd_simdgroup_fast/attn_bwd_kv_64_simdgroup", "attn_bwd_simdgroup_fast/attn_bwd_q_64_simdgroup",
            "attn_bwd_simdgroup_fast/attn_bwd_kv_128_simdgroup", "attn_bwd_simdgroup_fast/attn_bwd_q_128_simdgroup"));

    @Test void matrixPipelinesFitTheDeviceBeforeDispatch() {
        org.junit.jupiter.api.Assumptions.assumeTrue(device.capabilities().shaderFeatures()
                .contains(GpuCapabilities.SUBGROUP_MATRIX_F16));
        for (var precision : Precision.values()) {
            try (var attention = attention(precision)) {
                for (int dim : new int[] {64, 128}) {
                    assertAll(
                            () -> assertFits(attention.fusedPipelines(dim).get(2)),
                            () -> assertFits(attention.matrixBackwardQ(dim, 2048)),
                            () -> assertFits(attention.matrixBackwardKV(dim, 2048)));
                }
            }
        }
    }

    @Test void portableAttentionPipelinesFitTheDeviceBeforeDispatch() {
        for (var precision : Precision.values()) {
            try (var attention = attention(precision)) {
                for (int dim : new int[] {64, 128, 256}) {
                    assertAll(
                            () -> assertFits(attention.fusedPipelines(dim).get(0)),
                            () -> assertFits(attention.backwardPipelines(dim, 2048).get(1)),
                            () -> assertFits(attention.backwardPipelines(dim, 2048).get(2)));
                }
            }
        }
    }

    private void assertFits(GpuComputePipeline pipeline) {
        long bytes = pipeline.limits().groupSharedBytes();
        long limit = device.capabilities().maxGroupSharedBytes();
        assertTrue(bytes >= 0 && bytes <= limit,
                () -> pipeline.descriptor().entryPoint() + " needs " + bytes + " bytes, device limit " + limit);
    }

    /** The recording keeps its pipeline even when the caller changes the split or the visible rows. */
    @Test void mutatedFullPartitionRecordingMatchesOrdinaryDecode() {
        if (!"Apple M4 Max".equals(device.adapter().name()) || device.adapter().coreCount() != 40) {
            org.junit.jupiter.api.Assumptions.abort("requires the qualified 40-core M4 Max");
        }
        var kernels = GemmF16.KERNELS;
        String stock = "attn_decode_wave_128", full = stock + "_full256";
        var accesses = List.of(Access.READ, Access.READ, Access.READ, Access.WRITE, Access.READ_WRITE, Access.READ, Access.READ);
        var types = Set.of(GpuCapabilities.FP32);
        var features = Set.of(GpuCapabilities.SUBGROUP_ARITHMETIC);
        var constants = Map.<String, Object>of("ROW_TIER", 4, "USE_LENGTHS", 0);
        var layout = ParameterLayout.of(kernels, stock);
        var rng = new SplittableRandom(0x3256aL);
        int rows = 32, dim = 128, memoryKeys = 576, kv = 8, pageSize = 64;
        int maxSplits = 5, partBytes = 4 * rows * (2 + dim) * maxSplits;
        try (var ordinary = device.pipeline(kernels.pipeline(stock, accesses, types, features, constants));
             var candidate = device.pipeline(kernels.pipeline(full, accesses, types, features, constants));
             var q = buffer(2 * rows * dim); var k = buffer(2L * kv * memoryKeys * dim); var v = buffer(k.bytes());
             var o = buffer(q.bytes()); var pp = buffer(partBytes); var ref = buffer(partBytes);
             var table = buffer(4L * (memoryKeys / pageSize)); var init = device.encoder()) {
            var pages = ByteBuffer.allocate((int) table.bytes()).order(ByteOrder.nativeOrder());
            for (int i = 0; i < memoryKeys / pageSize; i++) pages.putInt(memoryKeys / pageSize - 1 - i);
            init.upload(q, bytes(halves(q.bytes() / 2, 1, rng))).upload(k, bytes(halves(k.bytes() / 2, 1, rng)))
                .upload(v, bytes(halves(v.bytes() / 2, 1, rng))).upload(table, pages.array());
            try (var sub = device.queue().submit(init)) { assertTrue(sub.await(WAIT)); }
            var bindings = Map.of(0, q, 1, k, 2, v, 3, o, 4, pp, 5, table, 6, table);
            var control = Map.of(0, q, 1, k, 2, v, 3, o, 4, ref, 5, table, 6, table);
            try (var encoder = device.encoder()) {
                byte[] initial = splitParams(layout, 513, 256, 32, 1, pageSize, true);
                encoder.dispatch(candidate, bindings, initial, new Dimensions(1, kv, 3));
                try (var command = encoder.record()) {
                    // Each changed parameter block is also a valid fresh generic dispatch into the same sized buffers.
                    int[][] cases = {{513,256,32,1,64,1},{513,128,32,1,64,1},{513,512,32,1,64,1},
                            {513,256,16,2,64,1},{257,128,32,1,0,1},{257,128,32,1,64,0}};
                    for (int[] c : cases) {
                        byte[] p = splitParams(layout, c[0], c[1], c[2], c[3], c[4], c[5] != 0);
                        int splits = Math.ceilDiv(c[0], c[1]);
                        var grid = new Dimensions(1, kv, splits);
                        command.parameters(0, p).groups(0, grid);
                        try (var sub = device.queue().submit(command)) { assertTrue(sub.await(WAIT)); }
                        try (var e = device.encoder()) {
                            e.dispatch(ordinary, control, p, grid);
                            var got = e.download(pp); var expected = e.download(ref);
                            try (var sub = device.queue().submit(e)) { assertTrue(sub.await(WAIT)); }
                            int n = splits * rows * (dim + 2) * Float.BYTES;
                            byte[] reference = Arrays.copyOf(expected.bytes(), n);
                            var fp32 = ByteBuffer.wrap(reference).order(ByteOrder.nativeOrder());
                            assertTrue(Float.isFinite(fp32.getFloat(0)) && fp32.getFloat(4) > 1, "nontrivial first split");
                            assertArrayEquals(reference, Arrays.copyOf(got.bytes(), n), Arrays.toString(c));
                        }
                    }
                }
            }
        }
    }

    private static byte[] splitParams(ParameterLayout layout, int keys, int width, int heads, int queries, int page, boolean causal) {
        return layout.block().u32("heads",heads).u32("kvHeads",8).u32("queries",queries).u32("keys",keys)
                .u32("headDim",128).u32("cacheKeys",576).f32("scale",(float)(1 / Math.sqrt(128))).u32("causal",causal ? 1 : 0)
                .u32("splits",Math.ceilDiv(keys,width)).u32("splitKeys",width).u32("rowBlocks",32).u32("pageSize",page)
                .u32("batch",0).u32("writeLse",0).u32("lengthGroup",0).bytes();
    }
}
