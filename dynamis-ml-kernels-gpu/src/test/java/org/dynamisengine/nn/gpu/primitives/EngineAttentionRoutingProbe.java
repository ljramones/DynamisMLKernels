package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Duration;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuReadback;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Larry's question on the validation-coverage gap (2026-12-11): does the engine's 17-48-row AttentionF16 routing dispatch
 * any of the eight threadgroup-staged {@code _fast} Slang kernels that exceed 16 KB (and so can't run under shader
 * validation)? If it does, bringing them below 16 KB is required.
 * <p>
 * The probe makes ExpressoInference MetalGraph.attend's exact AttentionF16 call for prefill-form segments of 17-48 rows
 * ({@code AttentionF16.create(device, FP16)}, the paged cache, {@code Shape(32, m, start + m, 128, 1/sqrt(128), causal, 8,
 * start + m)}) through a recording encoder, over 8K and 32K keys, and reports every pipeline dispatched with its
 * threadgroup memory as Metal reports it. For contrast it repeats the call with staging forced COMPACT and STAGED, and at
 * head dimension 64 (the M4 Max profile stages the D = 64 matrix forward). The matrix (simdgroup) kernels are Metal-source
 * bundles outside the two libraries that MetalThreadgroupMemoryTest sweeps, so their sizes come from here.
 * Run: {@code -Dcompute.metal.required=true -Dphase2a.engineRouting=true -Dtest=EngineAttentionRoutingProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2a.engineRouting", matches = "true")
class EngineAttentionRoutingProbe {
    static final Set<String> EIGHT = Set.of("attn_bwd_kv_256_fast", "attn_bwd_q_256_fast", "attn_flash_256_f32_fast",
            "attn_flash_256_fast", "attn_flash_128_f32_fast", "attn_flash_128_fast", "attn_bwd_kv_128_fast", "attn_bwd_q_128_fast");

    /** Records every dispatch (label, pipeline) in order; runs nothing. */
    static final class Recorder implements GpuCommandEncoder {
        final List<Map.Entry<String, GpuComputePipeline>> dispatched = new ArrayList<>();
        @Override public GpuCommandEncoder dispatch(GpuComputePipeline p, Map<Integer, ? extends GpuBuffer> b, byte[] params,
                Dimensions groups, String label) { dispatched.add(Map.entry(label, p)); return this; }
        @Override public GpuCommandEncoder dispatch(GpuComputePipeline p, Map<Integer, ? extends GpuBuffer> b, byte[] params,
                Dimensions groups) { dispatched.add(Map.entry("(unlabelled)", p)); return this; }
        @Override public GpuCommandEncoder upload(GpuBuffer dst, byte[] data) { throw new UnsupportedOperationException(); }
        @Override public GpuReadback download(GpuBuffer src) { throw new UnsupportedOperationException(); }
        @Override public GpuCommandEncoder copy(GpuBuffer src, GpuBuffer dst) { throw new UnsupportedOperationException(); }
        @Override public GpuCommandEncoder fill(GpuBuffer dst, int pattern) { throw new UnsupportedOperationException(); }
        @Override public void close() {}
    }

    @Test void route() {
        var report = new StringBuilder("ENGINE-ATTENTION-ROUTING (Metal; kernel bundle / entry: threadgroup bytes)\n");
        boolean engineHitsEight = false;
        long engineMax = 0;
        try (GpuDevice device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open()) {
            long limit = device.capabilities().maxGroupSharedBytes();
            report.append("device limit ").append(limit).append(" bytes; under shader validation a kernel needs at most ")
                    .append(limit / 2).append('\n');
            for (int d : new int[] {128, 64}) {
                for (var staging : new AttentionF16.Staging[] {AttentionF16.Staging.PROFILE, AttentionF16.Staging.COMPACT, AttentionF16.Staging.STAGED}) {
                    if (d == 64 && staging != AttentionF16.Staging.PROFILE && staging != AttentionF16.Staging.STAGED) continue;
                    int maxKeys = 32768 + 48;
                    var config = new PagedKvCache.Config(1, 8, d, 64, Math.ceilDiv(maxKeys, 64) + 2);
                    try (var attention = AttentionF16.create(device, Precision.FP16);
                         var cache = PagedKvCache.create(device, config);
                         var q = buffer(device, 2L * 32 * 48 * d); var o = buffer(device, 2L * 32 * 48 * d)) {
                        if (staging != AttentionF16.Staging.PROFILE) attention.stagingForTest(staging);
                        var seq = cache.newSequence();
                        try (var e = device.encoder()) {
                            cache.reserve(e, seq, maxKeys);
                            try (var s = device.queue().submit(e)) { assertTrue(s.await(Duration.ofSeconds(60))); }
                        }
                        var seen = new LinkedHashMap<String, Long>();
                        for (int start : new int[] {8192, 32768}) {
                            for (int m : new int[] {17, 24, 32, 40, 45, 48}) {
                                var shape = new AttentionF16.Shape(32, m, start + m, d, (float) (1 / Math.sqrt(d)), true, 8, start + m);
                                var rec = new Recorder();
                                attention.encode(rec, q, cache, 0, seq, o, shape);
                                for (var entry : rec.dispatched) {
                                    var p = entry.getValue();
                                    String bundle = p.descriptor().kernel().name().replace("dynamisgpu.primitives.", "");
                                    String key = entry.getKey() + " | " + bundle + " / " + p.descriptor().entryPoint();
                                    long bytes = p.limits().groupSharedBytes();
                                    seen.putIfAbsent(key, bytes);
                                    boolean eight = EIGHT.contains(bundle) || EIGHT.contains(p.descriptor().entryPoint());
                                    if (d == 128 && staging == AttentionF16.Staging.PROFILE) {
                                        engineHitsEight |= eight;
                                        engineMax = Math.max(engineMax, bytes);
                                    }
                                }
                            }
                        }
                        report.append(String.format(Locale.ROOT, "D %d, staging %s%s:%n", d, staging,
                                d == 128 && staging == AttentionF16.Staging.PROFILE ? " (the engine's path)" : " (contrast)"));
                        seen.forEach((k, v) -> report.append(String.format(Locale.ROOT, "  %-80s %6d%s%s%n", k, v,
                                v > limit / 2 ? "  over half the limit: not runnable under shader validation" : "",
                                EIGHT.stream().anyMatch(k::contains) ? "  ONE OF THE EIGHT" : "")));
                        seq.close();
                    }
                }
            }
            report.append(String.format(Locale.ROOT, "ENGINE 17-48-row AttentionF16 path dispatches one of the eight _fast kernels: %s; largest threadgroup memory it dispatches: %d bytes (%s under shader validation)%n",
                    engineHitsEight ? "YES" : "no", engineMax, engineMax <= limit / 2 ? "runnable" : "NOT runnable"));
        }
        System.out.println(report);
    }

    static GpuBuffer buffer(GpuDevice device, long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }
}
