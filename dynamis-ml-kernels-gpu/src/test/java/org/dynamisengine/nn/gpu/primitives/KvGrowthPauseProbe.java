package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Duration;
import java.util.Arrays;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.GpuProvider;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 2b pause report, amendment C (Larry, 2026-12-12): how long {@link PagedKvCache#grow} stalls decode when a
 * sequence outgrows its pools, at Llama 3.1 8B's KV shape (32 layers, 8 KV heads, D = 128, 64-token pages), doubling
 * (geometric growth) from 32K and from 128K tokens. Every old pool is written first so its pages are resident, as a
 * serving cache's are. Reported, not gated; run it on a quiet machine (no CI jobs, no other GPU work).
 * Run: {@code -Dcompute.metal.required=true -Dphase2b.growthPause=true -Dtest=KvGrowthPauseProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase2b.growthPause", matches = "true")
class KvGrowthPauseProbe extends DecodeAttentionConformance {
    @Override protected GpuProvider provider() { return new org.dynamisengine.gpu.metal.MetalProvider(); }

    static final int LAYERS = 32, KV_HEADS = 8, D = 128, PAGE_TOKENS = 64, REPEATS = 3;
    static final long STAGING = 64L << 20;

    @Test void pause() {
        var report = new StringBuilder("kv growth pause (Llama 3.1 8B KV, FP16, " + device.adapter().name() + "): from -> to tokens | "
                + "bytes copied | pause ms per repeat | median ms | copied GB/s at the median\n");
        byte[] noise = new byte[(int) STAGING];
        new SplittableRandom(2026).nextBytes(noise);
        try (var staging = buffer(STAGING)) {
            try (var e = device.encoder()) {
                e.upload(staging, noise);
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            for (int tokens : new int[] {32768, 131072}) {
                int pages = tokens / PAGE_TOKENS, grown = 2 * pages;
                double[] ms = new double[REPEATS];
                long copied = 0;
                for (int rep = 0; rep < REPEATS; rep++) {
                    try (var cache = PagedKvCache.create(device, new PagedKvCache.Config(LAYERS, KV_HEADS, D, PAGE_TOKENS, pages))) {
                        long pool = cache.config().poolBytes();
                        copied = 2L * LAYERS * pool;
                        for (int l = 0; l < LAYERS; l++) {   // make every old pool resident, as a filled cache's is
                            try (var e = device.encoder()) {
                                for (var target : new org.dynamisengine.gpu.api.compute.GpuBuffer[] {cache.keys(l), cache.values(l)})
                                    for (long at = 0; at < pool; at += STAGING) {
                                        long n = Math.min(STAGING, pool - at);
                                        try (var src = staging.slice(0, n); var dst = target.slice(at, n)) { e.copy(src, dst); }
                                    }
                                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                            }
                        }
                        Duration pause = cache.grow(grown);
                        assertEquals(grown, cache.config().pages());
                        ms[rep] = pause.toNanos() / 1e6;
                    }
                }
                double[] sorted = ms.clone();
                Arrays.sort(sorted);
                double median = sorted[REPEATS / 2];
                report.append(String.format(java.util.Locale.ROOT, "%d -> %d | %.2f GiB | %s | %.1f | %.0f%n", tokens, 2 * tokens,
                        copied / (double) (1L << 30), Arrays.toString(Arrays.stream(ms).map(v -> Math.round(v * 10) / 10.0).toArray()),
                        median, copied / (median / 1e3) / 1e9));
            }
        }
        System.out.print(report);
    }
}
