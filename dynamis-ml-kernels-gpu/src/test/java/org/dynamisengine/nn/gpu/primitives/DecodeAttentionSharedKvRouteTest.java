package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.List;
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
 * {@link DecodeAttention#sharedKvRefusal}, for both mappings (kv4: heads as rows; kvg4: heads as SIMD groups), on device
 * fingerprints (no device needed): the route is refused when that precondition fails and everything else holds. The bits
 * of every mapping are checked on Metal by {@code DecodeAttentionConformance} (every mapping, and
 * {@code sharedKvReadEqualsTheCurrentKernelsAndTheTwin}).
 */
class DecodeAttentionSharedKvRouteTest {
    static final Set<String> FEATURES = Set.of(GpuCapabilities.FUSED_FMA, GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC);
    /** The 40-core M4 Max under native Metal, as DeviceFingerprint.of reports it. */
    static final DeviceFingerprint M4_MAX = new DeviceFingerprint(Backend.METAL, 40, 32, 32, 1024, 32768, FEATURES);
    static final DecodeAttention.Kernels METAL = DecodeAttention.Kernels.METAL;
    static final List<DecodeAttention.SharedKv> MODES = List.of(DecodeAttention.SharedKv.ROWS, DecodeAttention.SharedKv.GROUPS);

    DecodeAttention.SharedKv shared0;
    int rows0;

    @BeforeEach void save() { shared0 = DecodeAttention.sharedKv; rows0 = DecodeAttention.rowsOverride; DecodeAttention.rowsOverride = 0; }
    @AfterEach void restore() { DecodeAttention.sharedKv = shared0; DecodeAttention.rowsOverride = rows0; }

    static String refusal(DeviceFingerprint fp, DecodeAttention.Kernels kernels, DecodeAttention.SharedKv mode, int heads, int kvHeads,
            int headDim, int pageSize) {
        return DecodeAttention.sharedKvRefusal(fp, kernels, mode, heads, kvHeads, headDim, pageSize);
    }

    static void refused(String reason, String expected) {
        assertNotNull(reason, "refused: " + expected);
        assertTrue(reason.contains(expected), reason + " (expected: " + expected + ")");
    }

    @Test void appliesWhereEveryPreconditionHolds() {
        for (var m : MODES) {
            assertNull(refusal(M4_MAX, METAL, m, 32, 8, 128, 64), m + ": Llama 3.1 8B on the M4 Max");
            assertNull(refusal(M4_MAX, METAL, m, 8, 2, 64, 32), m + ": D 64, 32-key pages");
            assertNull(refusal(M4_MAX, METAL, m, 4, 1, 128, 256), m + ": one KV head");
        }
        assertEquals(13_312, DecodeAttention.sharedKvGroupBytes(128, 4), "the shared kernels' group memory at D 128, NSG 4");
        assertEquals(13_312, DecodeAttention.sharedKvGroupBytes(64, 4), "D 64 pads to 128");
        assertTrue(DecodeAttention.sharedKvGroupBytes(128, 4) <= 32768 / 2, "at most half the limit: created under shader validation");
        assertEquals(128, DecodeAttention.sharedKvGroupThreads(DecodeAttention.SharedKv.ROWS, 4));
        assertEquals(512, DecodeAttention.sharedKvGroupThreads(DecodeAttention.SharedKv.GROUPS, 4));
    }

    @Test void refusedWhenSwitchedOff() {
        refused(refusal(M4_MAX, METAL, DecodeAttention.SharedKv.OFF, 32, 8, 128, 64), "switched off");
        refused(refusal(M4_MAX, METAL, null, 32, 8, 128, 64), "switched off");
    }

    /** Off by default (not timed faster yet, 2026-12-14); the property's values. */
    @Test void offByDefaultAndTheSwitchValues() {
        String key = "dynamismlkernels.attention.sharedKv";
        if (System.getProperty(key) == null) assertEquals(DecodeAttention.SharedKv.OFF, shared0, "the class default is off when the property is unset");
        assertEquals(DecodeAttention.SharedKv.OFF, DecodeAttention.SharedKv.parse(null));
        assertEquals(DecodeAttention.SharedKv.OFF, DecodeAttention.SharedKv.parse("false"));
        assertEquals(DecodeAttention.SharedKv.OFF, DecodeAttention.SharedKv.parse("off"));
        assertEquals(DecodeAttention.SharedKv.ROWS, DecodeAttention.SharedKv.parse("rows"));
        assertEquals(DecodeAttention.SharedKv.GROUPS, DecodeAttention.SharedKv.parse("groups"));
        assertEquals(DecodeAttention.SharedKv.GROUPS, DecodeAttention.SharedKv.parse("TRUE"));
        assertThrows(IllegalArgumentException.class, () -> DecodeAttention.SharedKv.parse("yes"));
    }

    @Test void refusedWhenRowsPerGroupAreForced() {
        DecodeAttention.rowsOverride = 2;
        for (var m : MODES) refused(refusal(M4_MAX, METAL, m, 32, 8, 128, 64), "rows per group forced");
    }

    @Test void refusedOffNativeMetal() {
        var moltenVk = new DeviceFingerprint(Backend.VULKAN, 0, 4, 32, 1024, 32768, FEATURES);
        var vulkan32 = new DeviceFingerprint(Backend.VULKAN, 0, 32, 32, 1024, 32768, FEATURES);
        for (var m : MODES) {
            refused(refusal(moltenVk, DecodeAttention.Kernels.PORTABLE, m, 32, 8, 128, 64), "not native Metal");
            refused(refusal(vulkan32, DecodeAttention.Kernels.SLANG, m, 32, 8, 128, 64), "not native Metal");
            refused(refusal(vulkan32, METAL, m, 32, 8, 128, 64), "not native Metal");   // a Metal implementation can't run off Metal
            refused(refusal(M4_MAX, DecodeAttention.Kernels.SLANG, m, 32, 8, 128, 64), "not native Metal");   // Slang kernels forced
            refused(refusal(M4_MAX, DecodeAttention.Kernels.PORTABLE, m, 32, 8, 128, 64), "not native Metal");
        }
    }

    @Test void refusedUnlessTheSimdWidthIs32() {
        for (var m : MODES) {
            refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 4, 32, 1024, 32768, FEATURES), METAL, m, 32, 8, 128, 64), "SIMD width not 32");
            refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 64, 64, 1024, 32768, FEATURES), METAL, m, 32, 8, 128, 64), "SIMD width not 32");
            refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 16, 16, 1024, 32768, FEATURES), METAL, m, 32, 8, 128, 64), "SIMD width not 32");
        }
    }

    @Test void refusedForOtherGqaFactors() {
        for (var m : MODES) {
            refused(refusal(M4_MAX, METAL, m, 32, 32, 128, 64), "GQA factor");   // multi-head attention
            refused(refusal(M4_MAX, METAL, m, 32, 16, 128, 64), "GQA factor");   // 2
            refused(refusal(M4_MAX, METAL, m, 64, 8, 128, 64), "GQA factor");    // 8 (Llama 3.1 70B)
            refused(refusal(M4_MAX, METAL, m, 32, 0, 128, 64), "GQA factor");
        }
    }

    @Test void refusedForOtherShapes() {
        for (var m : MODES) {
            refused(refusal(M4_MAX, METAL, m, 32, 8, 256, 64), "head dimension");
            refused(refusal(M4_MAX, METAL, m, 32, 8, 96, 64), "head dimension");
            refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 32, 32, 64, 32768, FEATURES), METAL, m, 32, 8, 128, 64), "group size or memory");
            refused(refusal(new DeviceFingerprint(Backend.METAL, 40, 32, 32, 1024, 13_311, FEATURES), METAL, m, 32, 8, 128, 64), "group size or memory");
        }
        // the kvg4 kernel's 512 threads at NSG 4: a device taking 256 runs kv4 but not kvg4
        var threads256 = new DeviceFingerprint(Backend.METAL, 40, 32, 32, 256, 32768, FEATURES);
        assertNull(refusal(threads256, METAL, DecodeAttention.SharedKv.ROWS, 32, 8, 128, 64));
        refused(refusal(threads256, METAL, DecodeAttention.SharedKv.GROUPS, 32, 8, 128, 64), "group size or memory");
    }

    @Test void refusedForPagesNotAlignedToTheChunk() {
        for (var m : MODES) {
            refused(refusal(M4_MAX, METAL, m, 32, 8, 128, 48), "page size");
            refused(refusal(M4_MAX, METAL, m, 32, 8, 128, 16), "page size");
            refused(refusal(M4_MAX, METAL, m, 32, 8, 128, 0), "page size");
        }
    }
}
