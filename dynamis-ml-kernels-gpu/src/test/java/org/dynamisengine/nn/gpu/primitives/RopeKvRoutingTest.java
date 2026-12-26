package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.junit.jupiter.api.Test;
import java.util.Set;
import static org.junit.jupiter.api.Assertions.*;

/**
 * The routing rule (the maintainer, 2026-12-14) for the RoPE + KV-write fold's device preconditions, from the device
 * fingerprint (QuantizedGemm.ropeKvDeviceFits): native Metal with 32-wide SIMD groups and shuffle, which is where its
 * conformance test runs; each precondition, failing, refuses the fold. No GPU needed: synthetic fingerprints.
 * RopeKvConformance#foldIsRefusedWhereAPreconditionFails checks the same on each real device, with the shape, format,
 * alignment and operand preconditions.
 */
class RopeKvRoutingTest {
    static GpuCapabilities caps(int minSubgroup, int maxSubgroup, boolean shuffle) {
        return new GpuCapabilities(1L << 28, 1L << 28, 16, 31, 4096, new Dimensions(1024, 1024, 1024), 1024,
                new Dimensions(65535, 65535, 65535), Set.of(GpuCapabilities.FP16, GpuCapabilities.FP32),
                shuffle ? Set.of(GpuCapabilities.SUBGROUP_SHUFFLE) : Set.of(), true, minSubgroup, maxSubgroup, 32768);
    }

    @Test void theFoldsDevicePreconditions() {
        // the M4 Max fingerprint: native Metal, 32 wide, shuffle (whatever the one-row entry's own switch says)
        assertTrue(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(32, 32, true), "true"));
        assertTrue(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(32, 32, true), "false"));
        // not native Metal: MoltenVK's reported range (4 to 32), a Vulkan device exactly 32 wide, lavapipe-like 8
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(4, 32, true), "true"), "MoltenVK");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(32, 32, true), "true"), "Vulkan, 32 wide");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(8, 8, true), "true"), "Vulkan, 8 wide");
        // native Metal without 32-wide SIMD groups and shuffle
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(16, 16, true), "true"), "16 wide");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(32, 64, true), "true"), "32 to 64");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(4, 32, true), "true"), "4 to 32");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.METAL, caps(32, 32, false), "true"), "no shuffle");
        // the forced test mode (dynamismlkernels.skinny1=force): the conformance run on MoltenVK, whose range includes 32
        assertTrue(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(4, 32, true), "force"), "forced, MoltenVK");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(4, 16, true), "force"), "forced, no 32");
        assertFalse(QuantizedGemm.ropeKvDeviceFits(Backend.VULKAN, caps(4, 32, false), "force"), "forced, no shuffle");
    }
}
