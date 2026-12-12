package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BindingLayout;
import org.dynamisengine.gpu.api.compute.ComputeException;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.KernelBundle;
import org.dynamisengine.gpu.api.compute.KernelLibrary;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Every kernel this project ships fits the device's threadgroup memory (Larry's W3 review, 2026-12-10): each pipeline
 * of the Slang-generated library and of the hand-written Metal library (C2.4 decode, C2.5 prefill) is created on native
 * Metal, and the threadgroup memory it declares must not exceed {@code maxGroupSharedBytes}. Metal runs an over-budget
 * kernel anyway unless the API validation layer is on, so this check doesn't rely on it.
 * <p>
 * Under shader validation ({@code MTL_SHADER_VALIDATION=1}) Metal instruments each kernel and reports, and enforces with
 * the API layer, twice its threadgroup memory. There the limit isn't asserted (the figures are the instrumented ones);
 * the report lists the kernels over half the limit, which can't be dispatched under shader validation. Since DynamisGPU
 * 2.1.0 such a pipeline is refused at creation ({@code RESOURCE_EXHAUSTED}); the test counts a refusal as over the limit.
 * {@code -Dphase2a.extraMetal=FILE,...} adds stand-alone Metal sources (the entry named after the file), to measure a
 * kernel outside the libraries.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
class MetalThreadgroupMemoryTest {

    @Test void everyKernelFitsTheDevicesThreadgroupMemory() throws Exception {
        try (GpuDevice device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open()) {
            var caps = device.capabilities();
            long max = caps.maxGroupSharedBytes();
            record Row(String name, long bytes) {}
            List<Row> rows = new ArrayList<>();
            List<String> skipped = new ArrayList<>(), over = new ArrayList<>(), refused = new ArrayList<>();
            for (KernelLibrary library : List.of(GemmF16.KERNELS, DecodeAttention.METAL_KERNELS)) {
                for (String name : new java.util.TreeSet<>(library.kernels())) {
                    var accesses = Collections.nCopies(Math.max(1, library.buffers(name).size()), Access.READ_WRITE);
                    try (var p = device.pipeline(library.pipeline(name, accesses, caps.dataTypes(), caps.shaderFeatures()))) {
                        rows.add(new Row(name, p.limits().groupSharedBytes()));
                    } catch (ComputeException e) {
                        // DynamisGPU 2.1.0 refuses an over-budget pipeline at creation (RESOURCE_EXHAUSTED): over the limit.
                        if (e.code() == ComputeException.Code.RESOURCE_EXHAUSTED) { refused.add(name + " (refused at creation)"); continue; }
                        if (e.code() != ComputeException.Code.UNSUPPORTED) throw e;
                        skipped.add(name + " (" + e.getMessage() + ")");
                    }
                }
            }
            String extra = System.getProperty("phase2a.extraMetal", "");
            for (String file : extra.isEmpty() ? new String[0] : extra.split(",")) {
                String entry = Path.of(file).getFileName().toString().replace(".metal", "");
                var ex = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
                ex.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, Files.readAllBytes(Path.of(file))));
                var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ_WRITE, 4)), 0);
                try (var p = device.pipeline(new PipelineDescriptor(new KernelBundle("extra." + entry, "test", ex), entry, layout,
                        new Dimensions(32, 1, 1), Map.of(), Set.of("FP32", "FP16"), Set.of()))) {
                    rows.add(new Row("extra:" + entry, p.limits().groupSharedBytes()));
                }
            }
            rows.sort((a, b) -> Long.compare(b.bytes(), a.bytes()));
            var report = new StringBuilder(String.format(Locale.ROOT, "THREADGROUP-MEMORY device max %d bytes; %d kernels; largest:%n", max, rows.size()));
            for (int i = 0; i < Math.min(12, rows.size()); i++) report.append(String.format(Locale.ROOT, "  %-48s %6d%n", rows.get(i).name(), rows.get(i).bytes()));
            boolean shaderValidation = "1".equals(System.getenv("MTL_SHADER_VALIDATION"));
            for (Row r : rows) if (r.bytes() > max) over.add(r.name() + " " + r.bytes());
            over.addAll(refused);
            report.append(shaderValidation ? "under shader validation (instrumented, doubled sizes), not dispatchable here: " : "over the limit: ")
                    .append(over).append("\nskipped (unsupported here): ").append(skipped.size()).append('\n');
            System.out.println(report);
            if (!shaderValidation) assertTrue(over.isEmpty() || !extra.isEmpty(), "kernels over the device's threadgroup memory: " + over);
        }
    }
}
