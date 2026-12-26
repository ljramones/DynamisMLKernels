package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/** The fold runs here where the one-row entry does (-Ddynamismlkernels.skinny1=force on MoltenVK); the fallback everywhere. */
@EnabledIfSystemProperty(named = "compute.vulkan.required", matches = "true")
class VulkanRopeKvTest extends RopeKvConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.vulkan.compute.VulkanProvider(); }
}
