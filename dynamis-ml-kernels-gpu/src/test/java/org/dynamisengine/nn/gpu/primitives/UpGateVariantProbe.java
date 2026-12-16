package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.SplittableRandom;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuReadback;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 item C (the maintainer, 2026-12-14 10:00), opt-in: the fused up/gate kernel's groupings of its outputs
 * ({@link QuantizedGemm#upgateVariant}) against the shipped kernel, at the engine's shape (2 x 14336 x 4096 Q4_K, one
 * FP16 token), through the engine's constructor ({@link QuantizedGemm#createForFixedDispatches}) and call.
 * <ul>
 *   <li>Arms: the shipped kernel (base, twice: an A/A pair for the noise), then every other {@link QuantizedGemm#UPGATE_VARIANTS}
 *       name; each arm is its own instance, created with the field set.
 *   <li>Equality first: each arm's output for one call against the shipped kernel's, bit for bit.
 *   <li>Timing: one submission per arm per round, holding one call per weight copy: {@code copies} distinct (up, gate)
 *       buffer pairs (default 32, a token's 32 layers: 2.11 GB, so every call reads cold weights). GPU time from the
 *       command buffer's timestamps ({@code GpuSubmission.gpuTime}), unprofiled. Every round runs every arm, in an order
 *       rotated by one each round, one submission in flight at a time, each holding {@code passes} passes over the
 *       copies (default 4: ~18 ms, so the GPU idles only between submissions); the first {@code warmup} rounds are
 *       discarded.
 *   <li>Report: per arm the median microseconds per call with p10, p90, min, max and n, GB/s at the median (66,060,288
 *       bytes per call), and the per-round ratio to the first shipped arm (median, p10, p90): the gain is 1 - ratio.
 * </ul>
 * Properties: {@code phase3.upgate=true} (required), {@code phase3.upgate.rounds} (default 300), {@code .warmup}
 * (default 10), {@code .copies} (default 32), {@code .passes} (default 4), {@code .arms} (comma list of {@link QuantizedGemm#UPGATE_VARIANTS} names; default all),
 * {@code .out} (a directory for the report), {@code .smoke} (true: run everything but report no timing, a functional check
 * outside a timing window). Run under the GPU lock with the display off:
 * {@code -Dcompute.metal.required=true -Dphase3.upgate=true -Dtest=UpGateVariantProbe}.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.upgate", matches = "true")
class UpGateVariantProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final QuantizedMatrix W = QuantizedGemm.FUSED_FFN_WEIGHTS;
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    record Arm(String name, String variant, QuantizedGemm gemm, GpuBuffer out, List<Double> us) {}

    /** The arms' variants: the shipped kernel twice (the A/A pair), then the other requested names. */
    static List<String> armVariants() {
        String spec = System.getProperty("phase3.upgate.arms", "");
        var requested = new ArrayList<String>();
        if (spec.isBlank()) requested.addAll(QuantizedGemm.UPGATE_VARIANTS);
        else for (String s : spec.split(",")) requested.add(s.trim());
        var list = new ArrayList<>(List.of("base", "base"));
        for (String v : requested) {
            if (!QuantizedGemm.UPGATE_VARIANTS.contains(v)) throw new IllegalArgumentException("phase3.upgate.arms: unknown variant " + v);
            if (!v.equals("base") && !list.contains(v)) list.add(v);
        }
        return list;
    }

    @Test void ab() throws IOException {
        int rounds = Integer.getInteger("phase3.upgate.rounds", 300);
        int warmup = Integer.getInteger("phase3.upgate.warmup", 10);
        int copies = Integer.getInteger("phase3.upgate.copies", 32);
        int passes = Integer.getInteger("phase3.upgate.passes", 4);
        // a functional check outside a timing window: everything runs, but no timing is reported (the lead, 14:00)
        boolean smoke = Boolean.getBoolean("phase3.upgate.smoke");
        String outDir = System.getProperty("phase3.upgate.out", "");
        long bytes = 2 * W.bytes();
        if ((long) copies * bytes < 256L << 20) throw new IllegalArgumentException("phase3.upgate.copies: at least 256 MiB of weights must cycle");
        var report = new StringBuilder();
        report.append(String.format(Locale.ROOT, "UPGATE-AB device %s; %d rounds (+%d discarded), %d weight copies (%.2f GB, cold), one submission per arm per "
                + "round of %d passes over them (%d calls), one in flight, order rotated per round, unprofiled, command-buffer timestamps%n",
                device.adapter().name(), rounds, warmup, copies, copies * bytes / 1e9, passes, copies * passes));
        String saved = QuantizedGemm.upgateVariant;
        var arms = new ArrayList<Arm>();
        var ups = new ArrayList<GpuBuffer>();
        var gates = new ArrayList<GpuBuffer>();
        try (var ga = buffer(2L * W.cols())) {
            var variants = armVariants();
            int aa = 0;
            for (String v : variants) {
                QuantizedGemm.upgateVariant = v;
                var g = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
                assertTrue(g.supportsFusedQ4kUpGate(), "the fused route (native M4 Max Metal)");
                assertEquals(v, g.upgateRoute(), "the instance runs the grouping it was created with");
                String name = v.equals("base") ? (aa++ == 0 ? "shipped" : "shipped-again") : v;
                arms.add(new Arm(name, v, g, buffer(2L * W.rows()), new ArrayList<>()));
            }
            QuantizedGemm.upgateVariant = saved;
            var r = new SplittableRandom(4242);
            short[] a = new short[W.cols()];
            for (int i = 0; i < a.length; i++) a[i] = Float.floatToFloat16((float) r.nextGaussian());
            byte[] up = CacheBoundaryProbe.tiled(W, 7), gate = CacheBoundaryProbe.tiled(W, 8);
            for (int c = 0; c < copies; c++) {
                var u = buffer(W.bytes());
                var g = buffer(W.bytes());
                ups.add(u);
                gates.add(g);
                try (var e = device.encoder()) {
                    if (c == 0) e.upload(ga, QuantizedConformance.halfBytes(a));
                    e.upload(u, up).upload(g, gate);
                    try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
                }
            }
            // equality: one call per arm on copy 0, against the first shipped arm
            var reads = new ArrayList<GpuReadback>();
            try (var e = device.encoder()) {
                for (var arm : arms) {
                    e.fill(arm.out(), 0x7e017e01);
                    arm.gemm().encodeFusedQ4kUpGate(e, ga, W, ups.get(0), W, gates.get(0), arm.out());
                    reads.add(e.download(arm.out()));
                }
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            for (int i = 0; i < arms.size(); i++) {
                byte[] x = reads.get(i).bytes(), ref = reads.get(0).bytes();
                int differ = 0;
                for (int j = 0; j < x.length; j += 2) if (x[j] != ref[j] || x[j + 1] != ref[j + 1]) differ++;
                report.append(String.format(Locale.ROOT, "UPGATE-AB bits %-14s %s (%d of %d outputs differ)%n", arms.get(i).name(),
                        differ == 0 ? "identical to shipped" : "DIFFERENT", differ, W.rows()));
                assertArrayEquals(ref, x, arms.get(i).name() + ": output against the shipped kernel");
            }
            // timing
            int n = arms.size();
            double[][] perRound = new double[n][rounds];
            // One submission in flight at a time: submissions queued back to back overlap on the GPU, so their spans are
            // not their own times (the harness's b-r60c-INVALID). Each submission holds `passes` passes over the copies
            // (~18 ms at 4), so the GPU idles only between submissions and stays at load clocks.
            for (int round = -warmup; round < rounds; round++) {
                for (int j = 0; j < n; j++) {
                    int k = Math.floorMod(j + round, n);
                    var arm = arms.get(k);
                    try (var e = device.encoder()) {
                        for (int pass = 0; pass < passes; pass++)
                            for (int c = 0; c < copies; c++) arm.gemm().encodeFusedQ4kUpGate(e, ga, W, ups.get(c), W, gates.get(c), arm.out());
                        try (var s = device.queue().submit(e)) {
                            assertTrue(s.await(WAIT));
                            var t = s.gpuTime().orElseThrow(() -> new IllegalStateException("no GPU timestamps on this submission"));
                            double us = t.toNanos() / 1e3 / (copies * passes);
                            if (round >= 0) {
                                arm.us().add(us);
                                perRound[k][round] = us;
                            }
                        }
                    }
                }
            }
            if (smoke) report.append(String.format(Locale.ROOT, "UPGATE-AB smoke run (phase3.upgate.smoke): %d rounds ran, timing discarded%n", rounds));
            else report.append(String.format(Locale.ROOT, "%nUPGATE-AB %-14s | %9s | %9s %9s | %9s %9s | %4s | %7s | %s%n", "arm", "median us",
                    "p10", "p90", "min", "max", "n", "GB/s", "ratio to shipped per round: median (p10 - p90); gain = 1 - ratio"));
            for (int k = 0; k < n && !smoke; k++) {
                var arm = arms.get(k);
                double[] v = arm.us().stream().mapToDouble(Double::doubleValue).sorted().toArray();
                double[] ratio = new double[rounds];
                for (int i = 0; i < rounds; i++) ratio[i] = perRound[k][i] / perRound[0][i];
                Arrays.sort(ratio);
                double med = median(v);
                report.append(String.format(Locale.ROOT, "UPGATE-AB %-14s | %9.2f | %9.2f %9.2f | %9.2f %9.2f | %4d | %7.1f | %.4f (%.4f - %.4f); gain %+.2f%%%n",
                        arm.name(), med, v[v.length / 10], v[v.length * 9 / 10], v[0], v[v.length - 1], v.length, bytes / med / 1e3,
                        median(ratio), ratio[rounds / 10], ratio[rounds * 9 / 10], (1 - median(ratio)) * 100));
            }
        } finally {
            QuantizedGemm.upgateVariant = saved;
            for (var arm : arms) { arm.gemm().close(); arm.out().close(); }
            ups.forEach(GpuBuffer::close);
            gates.forEach(GpuBuffer::close);
        }
        System.out.println(report);
        if (!outDir.isEmpty()) {
            try {
                Files.createDirectories(Path.of(outDir));
                Files.writeString(Path.of(outDir, "upgate-ab.txt"), report.toString());
            } catch (IOException e) {
                throw new UncheckedIOException(e);
            }
        }
    }

    static double median(double[] sorted) {
        int n = sorted.length;
        return n % 2 == 1 ? sorted[n / 2] : 0.5 * (sorted[n / 2 - 1] + sorted[n / 2]);
    }
}
