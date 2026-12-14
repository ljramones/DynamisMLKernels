package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.Set;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.kit.DeviceFingerprint;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * The shared KV read's routing preconditions (the maintainer's routing rule, 2026-12-14 12:40: a fast route runs only
 * where its conformance test runs, and falls back to the current C2.4 kernels otherwise). One test per precondition of
 * {@link DecodeAttention#sharedKvRefusal}, on device fingerprints (no device needed): the route is refused when that
 * precondition fails and everything else holds. The bits of either route are checked on Metal by
 * {@code DecodeAttentionConformance} (every mapping, and {@code sharedKvReadEqualsTheCurrentKernelsAndTheTwin}).
 */
class DecodeAttentionSharedKvRouteTest {
    static final Set<String> FEATURES = Set.of(GpuCapabilities.FUSED_FMA, GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC);
    /** The 40-core M4 Max under native Metal, as DeviceFingerprint.of reports it. */
    static final DeviceFingerprint M4_MAX = new DeviceFingerprint(Backend.METAL, 40, 32, 32, 1024, 32768, FEATURES);
    static final DecodeAttention.Kernels METAL = DecodeAttention.Kernels.METAL;

    boolean shared0;
    int rows0;

    @BeforeEach void save() { shared0 = DecodeAttention.sharedKv; rows0 = DecodeAttention.rowsOverride; DecodeAttention.sharedKv = true; DecodeAttention.rowsOverride = 0; }
    @AfterEach void restore() { DecodeAttention.sharedKv = shared0; DecodeAttention.rowsOverride = rows0; }

    static String refusal(DeviceFingerprint fp, DecodeAttention.Kernels kernels, int heads, int kvHeads, int headDim, int pageSize) {
        return DecodeAttention.sharedKvRefusal(fp, kernels, heads, kvHeads, headDim, pageSize);
    }

    static void refused(String reason, String expected) {
        assertNotNull(reason, "refused: " + expected);
        assertTrue(reason.contains(expected), reason + " (expected: " + expected + ")");
    }

    @Test void appliesWhereEveryPreconditionHolds() {
        assertNull(refusal(M4_MAX, METAL, 32, 8, 128, 64), "Llama 3.1 8B on the M4 Max");
        assertNull(refusal(M4_MAX, METAL, 8, 2, 64, 32), "D 64, 32-key pages");
        assertNull(refusal(M4_MAX, METAL, 4, 1, 128, 256), "one KV head");
        assertEquals(13_312, DecodeAttention.sharedKvGroupBytes(128, 4), "the kv4 kernel's group memory at D 128, NSG 4");
        assertEquals(13_312, DecodeAttention.sharedKvGroupBytes(64, 4), "D 64 pads to 128");
        assertTrue(DecodeAttention.sharedKvGroupBytes(128, 4) <= 32768 / 2, "at most half the limit: created under shader validation");
    }

    @Test void refusedWhenSwitchedOff() {
        DecodeAttention.sharedKv = false;
        refused(refusal(M4_MAX, METAL, 32, 8, 128, 64), "switched off");
    }

    /** Off by default (measured slower, 2026-12-14): the property must be exactly true to opt in. */
    @Test void offUnlessThePropertyIsTrue() {
        String key = "dynamismlkernels.attention.sharedKv", before = System.getProperty(key);
        try {
            System.clearProperty(key);
            assertTrue(!"true".equalsIgnoreCase(System.getProperty(key, "false")), "the default reads as off");
            if (before == null) assertTrue(!shared0, "the class default is off when the property is unset");
        } finally {
            if (before != null) System.setProperty(key, before);
        }
    }

    @Test void refusedWhenRowsPerGroupAreForced() {
        DecodeAttention.rowsOverride = 2;
        refused(refusal(M4_MAX, METAL, 32, 8, 128, 64), "rows per group forced");
    }

    @Test void refusedOffNativeMetal() {
        var moltenVk = new DeviceFingerprint(Backend.VULKAN, 0, 4, 32, 1024, 32768, FEATURES);
        refused(refusal(moltenVk, DecodeAttention.Kernels.PORTABLE, 32, 8, 128, 64), "not native Metal");
        var vulkan32 = new DeviceFingerprint(Backend.VULKAN, 0, 32, 32, 1024, 32768, FEATURES);
        refused(refusal(vulkan32, DecodeAttention.Kernels.SLANG, 32, 8, 128, 64), "not native Metal");
        refused(refusal(vulkan32, METAL, 32, 8, 128, 64), "not native Metal");   // a Metal implementation can't run off Metal
        refused(refusal(M4_MAX, DecodeAttention.Kernels.SLANG, 32, 8, 128, 64), "not native Metal");   // Metal device, Slang kernels forced
        refused(refusal(M4_MAX, DecodeAttention.Kernels.PORTABLE, 32, 8, 128, 64), "not native Metal");
    }

    @Test void refusedUnlessTheSimdWidthIs32() {
        refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 4, 32, 1024, 32768, FEATURES), METAL, 32, 8, 128, 64), "SIMD width not 32");
        refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 64, 64, 1024, 32768, FEATURES), METAL, 32, 8, 128, 64), "SIMD width not 32");
        refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 16, 16, 1024, 32768, FEATURES), METAL, 32, 8, 128, 64), "SIMD width not 32");
    }

    @Test void refusedForOtherGqaFactors() {
        refused(refusal(M4_MAX, METAL, 32, 32, 128, 64), "GQA factor");   // multi-head attention
        refused(refusal(M4_MAX, METAL, 32, 16, 128, 64), "GQA factor");   // 2
        refused(refusal(M4_MAX, METAL, 64, 8, 128, 64), "GQA factor");    // 8 (Llama 3.1 70B)
        refused(refusal(M4_MAX, METAL, 32, 0, 128, 64), "GQA factor");
    }

    @Test void refusedForOtherShapes() {
        refused(refusal(M4_MAX, METAL, 32, 8, 256, 64), "head dimension");
        refused(refusal(M4_MAX, METAL, 32, 8, 96, 64), "head dimension");
        refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 32, 32, 64, 32768, FEATURES), METAL, 32, 8, 128, 64), "group size or memory");
        refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 32, 32, 1024, 13_311, FEATURES), METAL, 32, 8, 128, 64), "group size or memory");
    }

    @Test void refusedForPagesNotAlignedToTheChunk() {
        refused(refusal(M4_MAX, METAL, 32, 8, 128, 48), "page size");
        refused(refusal(M4_MAX, METAL, 32, 8, 128, 16), "page size");
        refused(refusal(M4_MAX, METAL, 32, 8, 128, 0), "page size");
    }
}
