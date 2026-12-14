package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.SplittableRandom;
import java.util.function.Consumer;
import java.util.stream.IntStream;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BindingLayout;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.GpuCommandEncoder;
import org.dynamisengine.gpu.api.compute.GpuComputePipeline;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuSubmission;
import org.dynamisengine.gpu.api.compute.KernelBundle;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.dynamisengine.gpu.api.compute.kit.KernelDispatch;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Phase 3 item A (the maintainer, 2026-12-14 10:00), opt-in: the price of C2.4's software exp on the Metal kernels the
 * engine runs ({@code attn_decode_metal_*}), and why the contract keeps it. One query row of the Llama 3.1 8B shape (32
 * query heads, 8 KV heads, D = 128, FP16 KV, 64-token pages) at 4,352 and 33,024 keys, the middle of the engine's 4K and
 * 32K decode windows (NSG 4 at both, the engine's plan: {@link DecodeAttention#plan}).
 * <ul>
 *   <li><b>Arms</b> (the stream kernel and the level-2 reduce, both with the arm's exp): {@code software} the shipped
 *       pipelines (arm 1); {@code software-recompiled} the shipped MSL unchanged, compiled through this probe's path (a
 *       control: the same bits, and its time difference from arm 1 is the harness's noise floor); {@code hw-exp2-fast}
 *       {@code fa_exp} as {@code x < -70 ? 0 : fast::exp2(x log2 e)} (arm 2, the hardware exp2 bound; llama.cpp's
 *       fast-math exp); {@code hw-exp2-precise} the same with {@code precise::exp2}; {@code exp-free} {@code 1 + x}, no exp
 *       at all (a timing floor for any exp; wrong values). The variant arms exist only here, compiled from the shipped text
 *       with that one line replaced: test-only, never routed.
 *   <li><b>Cases:</b> decode (1 row, one row per group: the engine's plan) and a 2-row pass with two rows per group (the
 *       shipped {@code attn_decode_metal_*_2} kernels, whose K/V loads serve both rows): twice the exp work per group and
 *       byte, a proxy for the shared-KV-read restructure (a group serving its KV head's query heads).
 *   <li>{@link #check} (no timing): the probe's own dispatch of each software arm equals {@link DecodeAttention#encode}
 *       bit for bit, and encode equals the CPU twin ({@link DecodeAttention#reference}); the hardware arms' FP16 outputs
 *       are compared with encode's (elements differing, max ulp).
 *   <li>{@link #speed} (a timing window): rounds; in each, encoders of 32 calls (one token's layers) of one arm each, the
 *       arms interleaved encoder by encoder (order reversed in odd rounds) until each arm has {@code phase3.c24Exp.seconds}
 *       of GPU work, all recorded first and submitted back to back, the KV cold (one rotation through copies totalling at
 *       least 256 MiB, shared by the arms). {@code -Dphase3.c24Exp.mode=cells} times one cell per arm per round instead
 *       (the first campaign's mode). Times are the command buffers' GPU time ({@link GpuSubmission#gpuTime}), unprofiled,
 *       per call (and the median encoder's, by encoder). The bound is software minus hw-exp2-fast, paired within each
 *       round, times 32 layers. Before any timing, the software arms are checked against encode as in {@link #check}.
 *   <li>{@link #divergence} (no timing): the hardware exp against the contract's software exp over every FP32 input C2.4's
 *       exp can see ([-70, 0]; below -70 every arm gives 0): Metal's {@code fast::}/{@code precise::} {@code exp2} and
 *       {@code exp} (hand MSL, DynamisGPU's compile options), the test-only Slang probe {@code exp_probe} on Metal and,
 *       with {@code -Ddynamisgpu.vk.loader}, on Vulkan (MoltenVK here), and the CPU (correctly rounded up to a double
 *       rounding). Each against the contract and the backends against each other: elements differing and max ulp.
 * </ul>
 * Properties: {@code phase3.c24Exp=true} (required), {@code phase3.c24Exp.out} (a directory for reports and JSON lines),
 * {@code phase3.c24Exp.tag} (default {@code run}), {@code phase3.c24Exp.rounds} (default 15), {@code phase3.c24Exp.seconds}
 * (GPU seconds per arm per round, or per cell; default 0.4), {@code phase3.c24Exp.mode} ({@code encoders}, the default, or {@code cells}), {@code phase3.c24Exp.keys} (default {@code 4352,33024}), {@code phase3.c24Exp.rows} (default {@code 1,2}),
 * {@code phase3.c24Exp.arms} (arm labels, the first the reference; default {@code software,software-recompiled,hw-exp2-fast,
 * hw-exp2-precise,exp-free}; the shared-KV-read arms {@code shared-software}, {@code shared-software-recompiled},
 * {@code shared-hw-exp2-fast}, {@code shared-exp-free} run one row per group, so only in 1-row cases),
 * {@code phase3.c24Exp.stride} (divergence: 1, every input, the default). Run with
 * {@code -Dcompute.metal.required=true -Dphase3.c24Exp=true -Dtest=C24ExpProbe#check} (or {@code #speed},
 * {@code #divergence}).
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
@EnabledIfSystemProperty(named = "phase3.c24Exp", matches = "true")
class C24ExpProbe {
    static final Duration WAIT = Duration.ofSeconds(120);
    static final int HEADS = 32, KV_HEADS = 8, D = 128, PAGE = 64, LAYERS = 32, CALLS_PER_ENCODER = 32;
    static final float SCALE = (float) (1 / Math.sqrt(D));
    static final long COLD_BYTES = 256L << 20;
    /** An FP16 NaN pattern no kernel writes: an output a kernel left unwritten can't match. */
    static final int UNWRITTEN = 0x7C017C01;
    /** The shipped definition the hardware arms replace (attn_decode_metal.metal); it must occur exactly once. */
    static final String FA_EXP = "static inline float fa_exp(float x) { return x < -70.0f ? 0.0f : fa_repro_exp(x); }";
    GpuDevice device;

    @BeforeEach void open() { device = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open(); }
    @AfterEach void close() { if (device != null) device.close(); }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(Math.max(4, (bytes + 3) & ~3L),
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    static int[] keys() { return ints("phase3.c24Exp.keys", "4352,33024"); }

    /** Query rows per pass: 1 (decode; one row per group) and 2 (two rows per group, sharing each K/V load). */
    static int[] rows() { return ints("phase3.c24Exp.rows", "1,2"); }

    static int[] ints(String property, String fallback) {
        return Arrays.stream(System.getProperty(property, fallback).split(",")).map(String::trim)
                .filter(s -> !s.isEmpty()).mapToInt(Integer::parseInt).toArray();
    }

    // --- the arms ----------------------------------------------------------------------------------------------------

    /** The C2.4 mapping an arm runs. */
    private static final class R {
        static final DecodeAttention.SharedKv OFF = DecodeAttention.SharedKv.OFF, ROWS = DecodeAttention.SharedKv.ROWS,
                GROUPS = DecodeAttention.SharedKv.GROUPS;
    }

    enum Arm {
        SOFTWARE("software", R.OFF, true, null,
                "the shipped pipelines (DecodeAttention.metalStream / metalReduce, a group per query head): the kit's software exp (arm 1)"),
        RECOMPILED("software-recompiled", R.OFF, false, null,
                "the shipped MSL unchanged, compiled through the probe's path (control: same bits; its difference from arm 1 is the noise floor)"),
        HW_FAST("hw-exp2-fast", R.OFF, false, "fast::exp2(x * 1.442695040888963f)",
                "fa_exp = x < -70 ? 0 : fast::exp2(x log2 e): the hardware exp2, llama.cpp's fast-math exp (arm 2; bits differ)"),
        HW_PRECISE("hw-exp2-precise", R.OFF, false, "precise::exp2(x * 1.442695040888963f)", "fa_exp = x < -70 ? 0 : precise::exp2(x log2 e) (bits differ)"),
        EXP_FREE("exp-free", R.OFF, false, "1.0f + x",
                "fa_exp = x < -70 ? 0 : 1 + x: no exp at all (a timing floor for any exp; wrong values, no data-dependent branch in the kernel)"),
        SHARED("shared-software", R.ROWS, true, null,
                "the shipped shared-KV-read pipelines (DecodeAttention.metalShared, a group per KV head serving its 4 query heads): the software exp"),
        SHARED_RECOMPILED("shared-software-recompiled", R.ROWS, false, null, "the shipped shared-KV MSL unchanged, compiled by the probe (control)"),
        SHARED_HW_FAST("shared-hw-exp2-fast", R.ROWS, false, "fast::exp2(x * 1.442695040888963f)", "the shared-KV kernel with the hardware exp2 (bits differ)"),
        SHARED_EXP_FREE("shared-exp-free", R.ROWS, false, "1.0f + x", "the shared-KV kernel with no exp at all (timing floor; wrong values)"),
        SHARED_V2("shared-v2-software", R.GROUPS, true, null,
                "the shipped shared-KV-read pipelines in MLX's shape (DecodeAttention.metalShared GROUPS: 4 heads x NSG SIMD groups per KV head): the software exp"),
        SHARED_V2_RECOMPILED("shared-v2-software-recompiled", R.GROUPS, false, null, "the shipped kvg4 MSL unchanged, compiled by the probe (control)"),
        SHARED_V2_HW_FAST("shared-v2-hw-exp2-fast", R.GROUPS, false, "fast::exp2(x * 1.442695040888963f)", "the kvg4 kernel with the hardware exp2 (bits differ)"),
        SHARED_V2_EXP_FREE("shared-v2-exp-free", R.GROUPS, false, "1.0f + x", "the kvg4 kernel with no exp at all (timing floor; wrong values)"),
        SHARED_EXP3("shared-exp3", R.ROWS, false, "fa_exp3(x)", EXP3, EXP3_LINE,
                "the shared-KV kernel with the candidate bit-identical exp (arm 3, test-only: one exponent add, k from the magic sum's bits; "
                        + "the same bits as the kit's exp on [-70, 0], NaN and below -70; exp3Identity)");

        final String label, body, what, prelude, line;
        /** The mapping: one group per query head (OFF) or a shared KV read (ROWS: kv4; GROUPS: kvg4). */
        final DecodeAttention.SharedKv route;
        /** Whether the dispatch is one group per KV head (both shared reads). */
        final boolean shared;
        final boolean shipped;

        Arm(String label, DecodeAttention.SharedKv route, boolean shipped, String body, String what) {
            this(label, route, shipped, body, null, null, what);
        }

        Arm(String label, DecodeAttention.SharedKv route, boolean shipped, String body, String prelude, String line, String what) {
            this.label = label;
            this.route = route;
            this.shared = route != R.OFF;
            this.shipped = shipped;
            this.body = body;
            this.prelude = prelude;
            this.line = line;
            this.what = what;
        }

        /** Whether the arm must give the shipped kernels' bits (the software arms and the bit-identical exp). */
        boolean identical() { return body == null || prelude != null; }

        boolean software() { return body == null; }

        static Arm of(String label) {
            for (Arm a : values()) if (a.label.equals(label)) return a;
            throw new IllegalArgumentException("no arm " + label);
        }
    }

    /** The arms of a run ({@code phase3.c24Exp.arms}, labels; default the exp study's five on the current kernels); the first is the reference. */
    static List<Arm> arms() {
        String v = System.getProperty("phase3.c24Exp.arms", "");
        if (v.isBlank()) return List.of(Arm.SOFTWARE, Arm.RECOMPILED, Arm.HW_FAST, Arm.HW_PRECISE, Arm.EXP_FREE);
        return Arrays.stream(v.split(",")).map(String::trim).filter(x -> !x.isEmpty()).map(Arm::of).toList();
    }

    /** A route's pipelines; {@code shared}: a group per KV head (grid y = KV heads), else per query head. */
    record Pipes(GpuComputePipeline stream, GpuComputePipeline reduce, boolean shared) {}

    static String text(GpuComputePipeline p) {
        var ex = p.descriptor().kernel().executable(Backend.METAL);
        if (ex.format() != KernelBundle.Format.MSL_SOURCE) throw new IllegalStateException("not MSL source: " + p.descriptor().entryPoint());
        return new String(ex.bytes(), StandardCharsets.UTF_8);
    }

    /**
     * Arm 3's candidate (Phase 3, 2026-12-14; test-only until the maintainer's threshold is crossed): the kit's exp on
     * C2.4's live domain [-70, 0] with the same bits and fewer operations. k is the magic sum's low bits (|x log2 e| <= 101,
     * far below 2^22, so y = 1.5 2^23 + k exactly and int(y - ROUND) = bits(y) - bits(ROUND)); the clamp is dropped (x is
     * in [-70, 0]); and 2^k is applied as one exponent add, exact because t is in about [0.7, 1.42] and k >= -101 keeps
     * t 2^k normal, where the shipped exp's two exact power-of-two multiplies give the same value. The reduction, the
     * polynomial and its Horner order are the shipped ones.
     */
    static final String EXP3 = """
            static inline float fa_exp3(float x) {
                const float LOG2E = 1.442695040888963f, LN2_HI = 0.693359375f, LN2_LO = -2.12194440e-4f, ROUND = 12582912.0f;
                const float y = x * LOG2E + ROUND;
                const float kf = y - ROUND;
                float r = fma(kf, -LN2_HI, x);
                r = fma(kf, -LN2_LO, r);
                const float q = fma(fma(fma(fma(fma(1.984127e-4f, r, 0.0013888889f), r, 0.008333334f), r, 0.041666668f), r, 0.16666667f), r, 0.5f);
                const float t = fma(q, r * r, r) + 1.0f;
                const int k = as_type<int>(y) - as_type<int>(ROUND);
                return as_type<float>(as_type<int>(t) + (k << 23));
            }
            """;
    /** fa_exp with arm 3: 0 below -70 and for NaN (the shipped exp's +0 after the flush), else fa_exp3. */
    static final String EXP3_LINE = "static inline float fa_exp(float x) { return !(x >= -70.0f) ? 0.0f : fa_exp3(x); }";

    /** The shipped text with fa_exp's definition replaced by the arm's (software arms: unchanged). */
    static String variant(String shipped, Arm arm) {
        int at = shipped.indexOf(FA_EXP);
        if (at < 0 || shipped.indexOf(FA_EXP, at + 1) >= 0) throw new IllegalStateException("fa_exp's definition does not occur exactly once");
        if (arm.software()) return shipped;
        String line = arm.line != null ? arm.line : "static inline float fa_exp(float x) { return x < -70.0f ? 0.0f : " + arm.body + "; }";
        return shipped.substring(0, at) + (arm.prelude == null ? "" : arm.prelude) + line + shipped.substring(at + FA_EXP.length());
    }

    /** The arm's pipeline for a shipped one: the same descriptor (entry, bindings, group size, features), the arm's text. */
    GpuComputePipeline compile(GpuComputePipeline shipped, Arm arm, List<GpuComputePipeline> owned) {
        var d = shipped.descriptor();
        var ex = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
        ex.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, variant(text(shipped), arm).getBytes(StandardCharsets.UTF_8)));
        var bundle = new KernelBundle("phase3.c24exp." + arm.label + "." + d.entryPoint(), "test", ex);
        var p = device.pipeline(new PipelineDescriptor(bundle, d.entryPoint(), d.layout(), d.localSize(), d.specialization(),
                d.requiredDataTypes(), d.requiredFeatures(), d.replayBounds()));
        owned.add(p);
        return p;
    }

    Map<Arm, Pipes> pipes(DecodeAttention a, int nsg, int rowsPerGroup, List<Arm> arms, List<GpuComputePipeline> owned) {
        var reduce = a.metalReduce(D);
        var out = new EnumMap<Arm, Pipes>(Arm.class);
        for (Arm arm : arms) {
            if (arm.shared && rowsPerGroup != 1) throw new IllegalArgumentException(arm.label + ": the shared KV read runs one row per group");
            var stream = arm.shared ? a.metalShared(D, nsg, arm.route) : a.metalStream(D, nsg, rowsPerGroup);
            out.put(arm, arm.shipped ? new Pipes(stream, reduce, arm.shared)
                    : new Pipes(compile(stream, arm, owned), compile(reduce, arm, owned), arm.shared));
        }
        return out;
    }

    // --- the data ----------------------------------------------------------------------------------------------------

    /** A cache holding one sequence of {@code keys} tokens; K and V kept as arrays only for the twin. */
    record Copy(PagedKvCache cache, PagedKvCache.Sequence sequence, short[][][] k, short[][][] v) implements AutoCloseable {
        DecodeAttention.KeyValues of(int kvHead) {
            return new DecodeAttention.KeyValues() {
                @Override public short key(int position, int dim) { return k[kvHead][position][dim]; }
                @Override public short value(int position, int dim) { return v[kvHead][position][dim]; }
            };
        }
        @Override public void close() { sequence.close(); cache.close(); }
    }

    /** DecodeAttentionConformance's data: K and V uniform in [-1, 1), every 37th key (j % 37 == 5) scaled by 6. */
    Copy fill(int keys, SplittableRandom r, boolean keep) {
        var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, KV_HEADS, D, PAGE, Math.ceilDiv(keys, PAGE) + 2));
        short[][][] k = keep ? new short[KV_HEADS][keys][D] : null, v = keep ? new short[KV_HEADS][keys][D] : null;
        var kb = ByteBuffer.allocate(2 * KV_HEADS * keys * D).order(ByteOrder.LITTLE_ENDIAN);
        var vb = ByteBuffer.allocate(2 * KV_HEADS * keys * D).order(ByteOrder.LITTLE_ENDIAN);
        for (int h = 0; h < KV_HEADS; h++)
            for (int j = 0; j < keys; j++) {
                float scale = j % 37 == 5 ? 6f : 1f;
                for (int i = 0; i < D; i++) {
                    short ks = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1) * scale), vs = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
                    kb.putShort(ks);
                    vb.putShort(vs);
                    if (keep) { k[h][j][i] = ks; v[h][j][i] = vs; }
                }
            }
        var sequence = cache.newSequence();
        try (var gk = buffer(kb.capacity()); var gv = buffer(vb.capacity()); var e = device.encoder()) {
            e.upload(gk, kb.array()).upload(gv, vb.array());
            cache.reserve(e, sequence, keys);
            cache.write(e, 0, sequence, 0, gk, gv, keys, keys * D, D);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
        }
        return new Copy(cache, sequence, k, v);
    }

    /** {@code rows} query rows per head, [heads][rows][D], uniform in [-1, 1). */
    static short[][][] query(int rows, SplittableRandom r) {
        short[][][] q = new short[HEADS][rows][D];
        for (short[][] h : q) for (short[] row : h) for (int i = 0; i < D; i++) row[i] = Float.floatToFloat16((float) (r.nextDouble() * 2 - 1));
        return q;
    }

    static byte[] halfBytes(short[][][] q) {
        var b = ByteBuffer.allocate(2 * HEADS * q[0].length * D).order(ByteOrder.LITTLE_ENDIAN);
        for (short[][] h : q) for (short[] row : h) for (short x : row) b.putShort(x);
        return b.array();
    }

    /**
     * The case of one depth and row count (a pass of {@code rows} rows ending at {@code keys} keys, as the engine's plan
     * records it: one dispatch of one group of {@code rows} rows): the copies, Q, O, the partials and the parameter blocks.
     */
    final class Depth implements AutoCloseable {
        final int keys, rows, nsg;
        final List<Copy> copies = new ArrayList<>();
        final short[][][] q;
        final GpuBuffer gq, go, partials;
        final byte[] streamParams, reduceParams;

        Depth(DecodeAttention a, int keys, int rows, SplittableRandom r, boolean keepFirst) {
            this.keys = keys;
            this.rows = rows;
            var plan = DecodeAttention.plan(keys, rows, 0, DecodeAttention.rowsPerGroup(D, keys, rows));
            if (plan.size() != 1 || plan.getFirst().rowsPerGroup() != rows || plan.getFirst().groups() != 1)
                throw new IllegalStateException("one dispatch of one group of " + rows + " rows expected: " + plan);
            this.nsg = plan.getFirst().nsg();
            long kvBytes = 2L * KV_HEADS * keys * D * 2;
            int n = (int) Math.max(2, Math.ceilDiv(COLD_BYTES, kvBytes));
            for (int c = 0; c < n; c++) copies.add(fill(keys, r.split(), keepFirst && c == 0));
            this.q = query(rows, r.split());
            this.gq = buffer(2L * HEADS * rows * D);
            this.go = buffer(2L * HEADS * rows * D);
            this.partials = buffer(a.partialsBytes(HEADS, rows, D));
            try (var e = device.encoder()) {
                e.upload(gq, halfBytes(q));
                try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            }
            this.streamParams = params("attn_decode_metal_" + D + "_1_1", keys, rows);
            this.reduceParams = params("attn_decode_metal_reduce_" + D, keys, rows);
        }

        String name() { return keys + " keys, " + rows + (rows == 1 ? " row" : " rows"); }

        long kvBytes() { return 2L * KV_HEADS * keys * D * 2; }

        /** The stream kernel and the reduce over copy c, as DecodeAttention.encode records a single-row pass. */
        void call(GpuCommandEncoder e, Pipes p, Copy c) {
            try (var table = c.cache().table(c.sequence())) {
                e.dispatch(p.stream(), Map.of(0, gq, 1, c.cache().keys(0), 2, c.cache().values(0), 3, partials, 4, table), streamParams,
                        new Dimensions(1, p.shared() ? KV_HEADS : HEADS, DecodeAttention.GROUPS), "attention.decode.v2");
            }
            e.dispatch(p.reduce(), Map.of(0, partials, 1, go), reduceParams, new Dimensions(HEADS, rows, 1), "attention.combine.v2");
        }

        @Override public void close() {
            copies.forEach(Copy::close);
            gq.close();
            go.close();
            partials.close();
        }
    }

    static byte[] params(String kernel, int keys, int rows) {
        return ParameterLayout.of(DecodeAttention.METAL_KERNELS, kernel).block().u32("heads", HEADS).u32("kvHeads", KV_HEADS).u32("queries", rows)
                .u32("keys", keys).f32("scale", SCALE).u32("pageSize", PAGE).u32("window", 0).u32("rowFirst", 0).bytes();
    }

    /** O after {@code body}, the output filled with a pattern no kernel writes first. */
    short[] run(Consumer<GpuCommandEncoder> body, GpuBuffer o) {
        try (var e = device.encoder()) {
            e.fill(o, UNWRITTEN);
            body.accept(e);
            var r = e.download(o);
            try (var s = device.queue().submit(e)) { assertTrue(s.await(WAIT)); }
            short[] out = new short[(int) (o.descriptor().bytes() / 2)];
            ByteBuffer.wrap(r.bytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(out);
            return out;
        }
    }

    /** FP16 bits as an ordered integer (sign-magnitude to two's complement), for ulp distances. */
    static int ordered(short h) { int m = h & 0x7FFF; return (h & 0x8000) != 0 ? -m : m; }

    record Diff(int count, int maxUlp, String first) {}

    /** O as [heads][rows][D] FP16. */
    static Diff diff(short[] want, short[] got, int rows) {
        int count = 0, max = 0;
        String first = "-";
        for (int i = 0; i < want.length; i++) {
            if (want[i] == got[i]) continue;
            max = Math.max(max, Math.abs(ordered(want[i]) - ordered(got[i])));
            if (count++ == 0) first = String.format(Locale.ROOT, "head %d row %d dim %d: %04x (%s) vs %04x (%s)", i / (rows * D), i / D % rows, i % D, want[i] & 0xFFFF,
                    Float.float16ToFloat(want[i]), got[i] & 0xFFFF, Float.float16ToFloat(got[i]));
        }
        return new Diff(count, max, first);
    }

    /**
     * Every arm's output against encode's, on copy 0. Software arms must match bit for bit (failures listed); the hardware
     * arms' differences are reported. With {@code twin}, encode against the CPU twin too (copy 0 keeps its K and V).
     */
    void checkBits(DecodeAttention a, Depth dp, Map<Arm, Pipes> pipes, boolean twin, StringBuilder report, List<String> failures) {
        var c0 = dp.copies.getFirst();
        int rows = dp.rows;
        short[] viaEncode = run(e -> a.encode(e, dp.gq, c0.cache(), 0, c0.sequence(), dp.go, HEADS, rows, 0, SCALE, dp.partials), dp.go);
        if (twin) {
            short[] want = new short[HEADS * rows * D];
            IntStream.range(0, HEADS * rows).parallel().forEach(hr -> {
                int h = hr / rows, row = hr % rows, n = dp.keys - rows + 1 + row;
                float[] o = DecodeAttention.reference(dp.q[h][row], c0.of(h / (HEADS / KV_HEADS)), n, 0, SCALE);
                for (int i = 0; i < D; i++) want[hr * D + i] = Float.floatToFloat16(o[i]);
            });
            var d = diff(want, viaEncode, rows);
            report.append(String.format(Locale.ROOT, "C24-EXP-CHECK %s | encode vs the CPU twin | %d of %d differ (max %d ulp)%s%n", dp.name(),
                    d.count(), want.length, d.maxUlp(), d.count() > 0 ? " [" + d.first() + "]" : ""));
            if (d.count() != 0) failures.add(dp.name() + ": encode differs from the twin: " + d.first());
        }
        for (var en : pipes.entrySet()) {
            Arm arm = en.getKey();
            short[] got = run(e -> dp.call(e, en.getValue(), c0), dp.go);
            var d = diff(viaEncode, got, rows);
            report.append(String.format(Locale.ROOT, "C24-EXP-CHECK %s | %-26s vs encode | %d of %d FP16 outputs differ (max %d ulp)%s%n", dp.name(),
                    arm.label, d.count(), got.length, d.maxUlp(), d.count() > 0 ? " [" + d.first() + "]" : ""));
            if (arm.identical() && d.count() != 0) failures.add(dp.name() + ": " + arm.label + " differs from encode: " + d.first());
            if (!arm.identical() && d.count() == 0) report.append("  (note: this arm gave encode's bits on this data)\n");
        }
    }

    /**
     * C2.4's exp evaluations per layer for a pass of {@code rows} rows ending at {@code keys} keys (every row's chunks;
     * rows of one group attend the same chunks), in SIMD-group-wide evaluations, lane evaluations and distinct values.
     * Per row and chunk: ms and p, both by all 32 lanes (ms is the same on every lane); level 1: NSG - 1 merges per
     * workgroup, 2 exps each; level 2 (the reduce): one exp per SIMD group, 32 SIMD groups per row.
     */
    static long[] expCount(int keys, int rows, int nsg) {
        long chunks = Math.ceilDiv(keys, DecodeAttention.CHUNK);
        long merges = (long) (nsg - 1) * DecodeAttention.GROUPS;
        long simd = (long) HEADS * rows * (2 * chunks + 2 * merges + DecodeAttention.GROUPS);
        long distinct = (long) HEADS * rows * (chunks * (DecodeAttention.CHUNK + 1) + 2 * merges + DecodeAttention.GROUPS);
        return new long[] {simd, simd * 32, distinct};
    }

    // --- check (no timing) -------------------------------------------------------------------------------------------

    @Test void check() {
        var report = new StringBuilder("C24-EXP-CHECK case | arm | result\n");
        var failures = new ArrayList<String>();
        var owned = new ArrayList<GpuComputePipeline>();
        var r = new SplittableRandom(2414);
        try (var a = DecodeAttention.create(device)) {
            Assumptions.assumeTrue(a.kernels() == DecodeAttention.Kernels.METAL, "the Metal kernels");
            for (int keys : keys()) {
                for (int rows : rows()) {
                    try (var dp = new Depth(a, keys, rows, r.split(), true)) {
                        var pipes = pipes(a, dp.nsg, rows, arms().stream().filter(x -> rows == 1 || !x.shared).toList(), owned);
                        report.append(String.format(Locale.ROOT, "C24-EXP-CHECK %s | NSG %d, %d KV copies (%.1f MiB) | stream %s, local %s%n", dp.name(), dp.nsg,
                                dp.copies.size(), dp.copies.size() * dp.kvBytes() / 1048576.0,
                                pipes.values().stream().map(x -> x.stream().descriptor().entryPoint()).distinct().toList(),
                                pipes.values().iterator().next().stream().descriptor().localSize()));
                        for (var en : pipes.entrySet()) {
                            var l = en.getValue().stream().limits();
                            report.append(String.format(Locale.ROOT, "C24-EXP-CHECK %s | %-26s pipeline | stream: %d threads, width %d, group memory %d%n",
                                    dp.name(), en.getKey().label, l.maxThreads(), l.executionWidth(), l.groupSharedBytes()));
                        }
                        checkBits(a, dp, pipes, true, report, failures);
                    }
                }
            }
        } finally {
            owned.forEach(GpuComputePipeline::close);
        }
        report.append(failures.isEmpty() ? "C24-EXP-CHECK verdict: PASS (software arms bit-identical to encode; encode equals the twin)\n"
                : "C24-EXP-CHECK verdict: FAIL\n" + String.join("\n", failures) + "\n");
        publish(report.toString(), "c24-exp-check.txt");
        assertTrue(failures.isEmpty(), String.join("; ", failures));
    }

    // --- speed (timing window) ---------------------------------------------------------------------------------------

    record Cell(double gpuUs, double wallUs, int encoders) {}

    /** Encoders of {@code CALLS_PER_ENCODER} calls, recorded first, submitted back to back: GPU and wall microseconds per call. */
    Cell cell(Consumer<GpuCommandEncoder> call, double estimateUs, double seconds) {
        int encoders = (int) Math.max(4, Math.ceil(seconds * 1e6 / (Math.max(1, estimateUs) * CALLS_PER_ENCODER)));
        var recorded = new ArrayList<GpuCommandEncoder>(encoders);
        for (int i = 0; i < encoders; i++) {
            var e = device.encoder();
            for (int c = 0; c < CALLS_PER_ENCODER; c++) call.accept(e);
            recorded.add(e);
        }
        var subs = new ArrayList<GpuSubmission>(encoders);
        long t = System.nanoTime();
        for (var e : recorded) subs.add(device.queue().submit(e));
        for (var s : subs) assertTrue(s.await(WAIT));
        double calls = (double) encoders * CALLS_PER_ENCODER;
        double wall = (System.nanoTime() - t) / 1e3 / calls;
        double g = 0;
        boolean all = true;
        for (var s : subs) {
            var d = s.gpuTime();
            if (d.isPresent()) g += d.get().toNanos() / 1e3;
            else all = false;
        }
        subs.forEach(GpuSubmission::close);
        recorded.forEach(GpuCommandEncoder::close);
        return new Cell(all ? g / calls : Double.NaN, wall, encoders);
    }

    /**
     * One round with the arms interleaved encoder by encoder: encoders of {@code CALLS_PER_ENCODER} calls of one arm each,
     * in the order {@code order}, repeated until each arm has about {@code seconds} of GPU work; one copy rotation shared
     * by all arms (the KV stays cold); recorded first, then submitted back to back. Per arm: GPU microseconds per call (the
     * arm's command-buffer GPU times summed, over its calls) and the median encoder's GPU microseconds per call.
     */
    Map<Arm, double[]> interleavedRound(Depth dp, Map<Arm, Pipes> pipes, List<Arm> order, double estimateUs, double seconds) {
        int perArm = (int) Math.max(4, Math.min(384 / order.size(), Math.ceil(seconds * 1e6 / (Math.max(1, estimateUs) * CALLS_PER_ENCODER))));
        int[] next = {0};
        var recorded = new ArrayList<GpuCommandEncoder>(perArm * order.size());
        var owner = new ArrayList<Arm>(perArm * order.size());
        for (int i = 0; i < perArm; i++)
            for (Arm arm : order) {
                var e = device.encoder();
                for (int c = 0; c < CALLS_PER_ENCODER; c++) {
                    dp.call(e, pipes.get(arm), dp.copies.get(next[0]));
                    next[0] = (next[0] + 1) % dp.copies.size();
                }
                recorded.add(e);
                owner.add(arm);
            }
        var subs = new ArrayList<GpuSubmission>(recorded.size());
        for (var e : recorded) subs.add(device.queue().submit(e));
        for (var sub : subs) assertTrue(sub.await(WAIT));
        var times = new EnumMap<Arm, List<Double>>(Arm.class);
        for (Arm arm : order) times.put(arm, new ArrayList<>());
        for (int i = 0; i < subs.size(); i++) {
            var d = subs.get(i).gpuTime();
            times.get(owner.get(i)).add(d.isPresent() ? d.get().toNanos() / 1e3 / CALLS_PER_ENCODER : Double.NaN);
        }
        subs.forEach(GpuSubmission::close);
        recorded.forEach(GpuCommandEncoder::close);
        var out = new EnumMap<Arm, double[]>(Arm.class);
        for (var en : times.entrySet()) {
            var v = en.getValue();
            out.put(en.getKey(), new double[] {v.stream().mapToDouble(Double::doubleValue).average().orElse(Double.NaN), summary(v)[0], v.size()});
        }
        return out;
    }

    /** A call cycling through the depth's copies. */
    static Consumer<GpuCommandEncoder> cycling(Depth dp, Pipes p) {
        int[] next = {0};
        return e -> {
            dp.call(e, p, dp.copies.get(next[0]));
            next[0] = (next[0] + 1) % dp.copies.size();
        };
    }

    static double quantile(double[] sorted, double f) {
        double at = f * (sorted.length - 1);
        int lo = (int) Math.floor(at), hi = (int) Math.ceil(at);
        return sorted[lo] + (sorted[hi] - sorted[lo]) * (at - lo);
    }

    /** median, min, max, q1, q3 */
    static double[] summary(List<Double> v) {
        double[] s = v.stream().mapToDouble(Double::doubleValue).sorted().toArray();
        return new double[] {quantile(s, 0.5), s[0], s[s.length - 1], quantile(s, 0.25), quantile(s, 0.75)};
    }

    static String num(double v) { return Double.isNaN(v) ? "null" : String.format(Locale.ROOT, "%.4f", v); }

    @Test void speed() {
        String tag = System.getProperty("phase3.c24Exp.tag", "run");
        int rounds = Integer.getInteger("phase3.c24Exp.rounds", 15);
        double seconds = Double.parseDouble(System.getProperty("phase3.c24Exp.seconds", "0.4"));
        boolean byEncoder = !"cells".equals(System.getProperty("phase3.c24Exp.mode", "encoders"));
        var allArms = arms();
        Arm ref = allArms.getFirst();
        var text = new StringBuilder("C24-EXP " + tag + ": GPU (command-buffer) microseconds per call (stream + reduce: one layer's C2.4), "
                + rounds + " rounds, " + (byEncoder ? "arms interleaved encoder by encoder within each round (" + seconds + " s of GPU work per arm per round)"
                : "one cell per arm per round (" + seconds + " s each), arms in forward order in even rounds and reversed in odd")
                + ", " + CALLS_PER_ENCODER + " calls per encoder; second column: " + (byEncoder ? "the median encoder's GPU us per call" : "wall us per call") + "\n");
        var json = new StringBuilder();
        var failures = new ArrayList<String>();
        var owned = new ArrayList<GpuComputePipeline>();
        var r = new SplittableRandom(2414);
        boolean firstCell = true;
        try (var a = DecodeAttention.create(device)) {
            Assumptions.assumeTrue(a.kernels() == DecodeAttention.Kernels.METAL, "the Metal kernels");
            cases:
            for (int keys : keys()) {
                for (int rows : rows()) {
                    var arms = allArms.stream().filter(x -> rows == 1 || !x.shared).toList();
                    if (!arms.contains(ref)) continue;
                    try (var dp = new Depth(a, keys, rows, r.split(), false)) {
                        var pipes = pipes(a, dp.nsg, rows, arms, owned);
                        var checks = new StringBuilder();
                        checkBits(a, dp, pipes, false, checks, failures);
                        text.append(checks);
                        if (!failures.isEmpty()) break cases;
                        String id = String.format(Locale.ROOT, "%5d keys %d row%s", keys, rows, rows == 1 ? " " : "s");
                        long[] ec = expCount(keys, rows, dp.nsg);
                        text.append(String.format(Locale.ROOT, "C24-EXP %s %s: NSG %d, %d row(s) per group, %d KV copies (%.1f MiB cycled); exp per layer: %d SIMD-group-wide "
                                        + "evaluations (%d lane evaluations, %d distinct values); per token (x%d): %d (%d, %d)%n", tag, id, dp.nsg, rows,
                                dp.copies.size(), dp.copies.size() * dp.kvBytes() / 1048576.0, ec[0], ec[1], ec[2], LAYERS, ec[0] * LAYERS, ec[1] * LAYERS,
                                ec[2] * LAYERS));
                        json.append(String.format(Locale.ROOT, "{\"tag\":\"%s\",\"header\":true,\"keys\":%d,\"rows\":%d,\"nsg\":%d,\"copies\":%d,\"kv_bytes\":%d,"
                                        + "\"exp_simd_per_layer\":%d,\"exp_lanes_per_layer\":%d,\"exp_distinct_per_layer\":%d,\"rounds\":%d,\"seconds\":%s}%n",
                                tag, keys, rows, dp.nsg, dp.copies.size(), dp.kvBytes(), ec[0], ec[1], ec[2], rounds, seconds));
                        // every pipeline run before any timing; a size estimate per arm
                        var estimate = new EnumMap<Arm, Double>(Arm.class);
                        for (Arm arm : arms) estimate.put(arm, cell(cycling(dp, pipes.get(arm)), 50.0 * keys / 4352, 0.05).wallUs());
                        if (firstCell) {   // the process's first timed cells, discarded
                            for (Arm arm : arms) {
                                var c = cell(cycling(dp, pipes.get(arm)), estimate.get(arm), seconds);
                                text.append(String.format(Locale.ROOT, "(discarded) %s | %-26s | gpu %8.3f | wall %8.3f | %d encoders%n", id, arm.label,
                                        c.gpuUs(), c.wallUs(), c.encoders()));
                            }
                            firstCell = false;
                        }
                        var gpu = new EnumMap<Arm, List<Double>>(Arm.class);
                        var wall = new EnumMap<Arm, List<Double>>(Arm.class);
                        for (Arm arm : arms) { gpu.put(arm, new ArrayList<>()); wall.put(arm, new ArrayList<>()); }
                        for (int round = 0; round < rounds; round++) {
                            var order = new ArrayList<>(arms);
                            if (round % 2 == 1) java.util.Collections.reverse(order);
                            if (byEncoder) {
                                var res = interleavedRound(dp, pipes, order, estimate.get(ref), seconds);
                                for (Arm arm : order) {
                                    double[] v = res.get(arm);
                                    gpu.get(arm).add(v[0]);
                                    wall.get(arm).add(v[1]);
                                    json.append(String.format(Locale.ROOT, "{\"tag\":\"%s\",\"mode\":\"encoders\",\"keys\":%d,\"rows\":%d,\"round\":%d,\"arm\":\"%s\","
                                                    + "\"gpu_us\":%s,\"gpu_median_encoder_us\":%s,\"encoders\":%d}%n",
                                            tag, keys, rows, round, arm.label, num(v[0]), num(v[1]), (int) v[2]));
                                }
                            } else {
                                for (Arm arm : order) {
                                    var c = cell(cycling(dp, pipes.get(arm)), estimate.get(arm), seconds);
                                    gpu.get(arm).add(c.gpuUs());
                                    wall.get(arm).add(c.wallUs());
                                    json.append(String.format(Locale.ROOT, "{\"tag\":\"%s\",\"mode\":\"cells\",\"keys\":%d,\"rows\":%d,\"round\":%d,\"arm\":\"%s\",\"gpu_us\":%s,\"wall_us\":%s,\"encoders\":%d}%n",
                                            tag, keys, rows, round, arm.label, num(c.gpuUs()), num(c.wallUs()), c.encoders()));
                                }
                            }
                        }
                        text.append(String.format(Locale.ROOT, "C24-EXP %s %s | arm | GPU us per call: median [min, max] (IQR) | %s: median [min, max] | n%n", tag, id,
                                byEncoder ? "median-encoder GPU us per call" : "wall us per call"));
                        for (Arm arm : arms) {
                            double[] g = summary(gpu.get(arm)), w = summary(wall.get(arm));
                            text.append(String.format(Locale.ROOT, "C24-EXP %s %s | %-26s | %8.3f [%8.3f, %8.3f] (%8.3f-%8.3f) | %8.3f [%8.3f, %8.3f] | %d | KV %.1f GB/s%n",
                                    tag, id, arm.label, g[0], g[1], g[2], g[3], g[4], w[0], w[1], w[2], gpu.get(arm).size(), dp.kvBytes() / g[0] / 1e3));
                        }
                        text.append(String.format(Locale.ROOT, "C24-EXP %s %s | " + ref.label + " minus arm, paired per round | GPU us per call: median [min, max] (IQR) "
                                + "| ms per token (x%d): median [min, max] | %% of software | n%n", tag, id, LAYERS));
                        for (Arm arm : arms) {
                            if (arm == ref) continue;
                            var d = new ArrayList<Double>();
                            for (int i = 0; i < rounds; i++) d.add(gpu.get(ref).get(i) - gpu.get(arm).get(i));
                            double[] s = summary(d);
                            double sw = summary(gpu.get(ref))[0];
                            text.append(String.format(Locale.ROOT, "C24-EXP %s %s | " + ref.label + " - %-26s | %+7.3f [%+7.3f, %+7.3f] (%+7.3f..%+7.3f) | %+7.4f [%+7.4f, %+7.4f] | %+5.2f%% | %d%n",
                                    tag, id, arm.label, s[0], s[1], s[2], s[3], s[4], s[0] * LAYERS / 1e3, s[1] * LAYERS / 1e3, s[2] * LAYERS / 1e3,
                                    100 * s[0] / sw, d.size()));
                            if (byEncoder) {
                                var dm = new ArrayList<Double>();
                                for (int i = 0; i < rounds; i++) dm.add(wall.get(ref).get(i) - wall.get(arm).get(i));
                                double[] sm = summary(dm);
                                text.append(String.format(Locale.ROOT, "C24-EXP %s %s | " + ref.label + " - %-26s | (median-encoder measure) %+7.3f [%+7.3f, %+7.3f] (%+7.3f..%+7.3f) | %+7.4f ms per token%n",
                                        tag, id, arm.label, sm[0], sm[1], sm[2], sm[3], sm[4], sm[0] * LAYERS / 1e3));
                            }
                            json.append(String.format(Locale.ROOT, "{\"tag\":\"%s\",\"keys\":%d,\"rows\":%d,\"diff\":\"" + ref.label + "-%s\",\"median_us\":%s,\"min_us\":%s,\"max_us\":%s,"
                                            + "\"q1_us\":%s,\"q3_us\":%s,\"median_ms_per_token\":%s,\"n\":%d}%n", tag, keys, rows, arm.label, num(s[0]), num(s[1]), num(s[2]),
                                    num(s[3]), num(s[4]), num(s[0] * LAYERS / 1e3), d.size()));
                        }
                    }
                }
            }
        } finally {
            owned.forEach(GpuComputePipeline::close);
        }
        text.append("C24-EXP arms:\n");
        for (Arm arm : allArms) text.append("  ").append(arm.label).append(": ").append(arm.what).append('\n');
        text.append("C24-EXP cases: 1 row is decode (one row per group, the engine's plan); 2 rows is a two-row pass with two rows per group "
                + "(attn_decode_metal_*_2: each K/V load serves both rows, so a group's exp work per byte doubles), a proxy for a group serving "
                + "several query heads; its ms per token are x32 layers per pass of 2 rows\n");
        if (!failures.isEmpty()) text.append("C24-EXP NOT TIMED: ").append(String.join("; ", failures)).append('\n');
        publish(text.toString(), "c24-exp-" + tag + ".txt");
        publishQuiet(json.toString(), "c24-exp-" + tag + ".jsonl");
        assertTrue(failures.isEmpty(), String.join("; ", failures));
    }

    // --- divergence (no timing) --------------------------------------------------------------------------------------

    /** The hand Metal probe: the shipped fa_exp (its text from the shipped kernel) and Metal's own exp2 and exp. */
    static String handSource(String shipped) {
        int from = shipped.indexOf("// the kit's software exp");
        int at = shipped.indexOf(FA_EXP);
        if (from < 0 || at < from) throw new IllegalStateException("fa_repro_exp / fa_exp not found in the shipped kernel");
        String fns = shipped.substring(from, shipped.indexOf('\n', at) + 1);
        return "#include <metal_stdlib>\nusing namespace metal;\n\n" + fns + """

                struct ExpProbeParams { uint fn; uint base; uint stride; uint count; uint gridX; };

                kernel void c24_exp_probe(device uint * out [[buffer(0)]], constant ExpProbeParams & p [[buffer(1)]],
                        uint3 group [[threadgroup_position_in_grid]], uint3 local [[thread_position_in_threadgroup]]) {
                    const uint i = (group.y * p.gridX + group.x) * 64 + local.x;
                    if (i >= p.count) return;
                    const float x = as_type<float>(p.base + i * p.stride);
                    float y;
                    switch (p.fn) {
                        case 0: y = fa_exp(x); break;
                        case 1: y = fast::exp2(x * 1.442695040888963f); break;
                        case 2: y = precise::exp2(x * 1.442695040888963f); break;
                        case 3: y = fast::exp(x); break;
                        case 4: y = precise::exp(x); break;
                        default: y = as_type<float>(0x7FC00000u); break;
                    }
                    out[i] = as_type<uint>(y);
                }
                """;
    }

    static byte[] testKernel(String name) {
        try (InputStream in = C24ExpProbe.class.getResourceAsStream("testkernels/" + name)) {
            if (in == null) throw new IllegalStateException("test kernel missing: " + name + " (tools/build_gpu_shaders.py)");
            return in.readAllBytes();
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    static PipelineDescriptor probeDescriptor(KernelBundle bundle, String entry) {
        var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.WRITE, 4)), 20);
        return new PipelineDescriptor(bundle, entry, layout, new Dimensions(64, 1, 1), Map.of(), Set.of(GpuCapabilities.FP32, GpuCapabilities.INT32), Set.of());
    }

    /** One evaluated function: a device, its pipeline and the probe's function number. */
    record Source(String name, GpuDevice device, GpuComputePipeline pipeline, int fn, GpuBuffer out) {}

    /** ulp distance accumulators: inputs, differing, max ulp, a histogram (1, 2, 3-4, 5-8, 9-16, >16) and the worst input. */
    static final class Stat {
        long n, differ;
        long max;
        int worstX, worstA, worstB;
        final long[] hist = new long[6];

        void add(int x, int a, int b) {
            n++;
            if (a == b) return;
            differ++;
            long d = Math.abs((long) ordered32(a) - ordered32(b));
            hist[d <= 1 ? 0 : d <= 2 ? 1 : d <= 4 ? 2 : d <= 8 ? 3 : d <= 16 ? 4 : 5]++;
            if (d > max) { max = d; worstX = x; worstA = a; worstB = b; }
        }

        synchronized void merge(Stat o) {
            n += o.n;
            differ += o.differ;
            for (int i = 0; i < hist.length; i++) hist[i] += o.hist[i];
            if (o.max > max) { max = o.max; worstX = o.worstX; worstA = o.worstA; worstB = o.worstB; }
        }
    }

    static int ordered32(int bits) { return bits < 0 ? Integer.MIN_VALUE - bits : bits; }

    @Test void divergence() {
        long stride = Long.getLong("phase3.c24Exp.stride", 1);
        long firstBits = 0x80000000L, lastBits = Float.floatToRawIntBits(-70f) & 0xFFFFFFFFL;   // -0 .. -70 (and +0 below)
        long total = (lastBits - firstBits) / stride + 1;
        int chunk = 1 << 23;
        var report = new StringBuilder(String.format(Locale.ROOT, "C24-EXP-DIVERGENCE inputs: every %sFP32 value in [-70, -0] (bits 0x%08x .. 0x%08x), "
                + "%d inputs, and +0%n", stride == 1 ? "" : stride + "th ", firstBits, lastBits, total));
        GpuDevice vk = null;
        var owned = new ArrayList<GpuComputePipeline>();
        var buffers = new ArrayList<GpuBuffer>();
        try (var a = DecodeAttention.create(device)) {
            String loader = System.getProperty("dynamisgpu.vk.loader", "");
            if (!loader.isEmpty()) {
                var adapters = new org.dynamisengine.gpu.vulkan.compute.VulkanProvider().adapters();
                if (!adapters.isEmpty()) vk = adapters.getFirst().open();
            }
            report.append("C24-EXP-DIVERGENCE metal: ").append(device.adapter().name()).append(" | ").append(device.capabilities().shaderFeatures()).append('\n');
            report.append("C24-EXP-DIVERGENCE vulkan: ").append(vk == null ? "not run (no -Ddynamisgpu.vk.loader or no adapter)"
                    : vk.adapter().name() + " | " + vk.capabilities().shaderFeatures()).append('\n');
            // the Metal hand probe, built from the shipped stream kernel's own fa_exp
            String shipped = text(a.metalStream(D, 4, 1));
            var hand = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
            hand.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, handSource(shipped).getBytes(StandardCharsets.UTF_8)));
            var handPipe = device.pipeline(probeDescriptor(new KernelBundle("phase3.c24exp.hand", "test", hand), "c24_exp_probe"));
            owned.add(handPipe);
            var slang = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
            slang.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, testKernel("exp_probe.metal")));
            slang.put(Backend.VULKAN, new KernelBundle.Executable(KernelBundle.Format.SPIRV, testKernel("exp_probe.spv")));
            var slangBundle = new KernelBundle("phase3.c24exp.exp_probe", "test", slang);
            var slangMetal = device.pipeline(probeDescriptor(slangBundle, "expProbe"));
            owned.add(slangMetal);
            var sources = new ArrayList<Source>();
            String[] handNames = {"metal fa_exp (shipped)", "metal fast::exp2(x log2e)", "metal precise::exp2(x log2e)", "metal fast::exp", "metal precise::exp"};
            for (int f = 0; f < handNames.length; f++) {
                var b = Devices.buffer(device, chunk);
                buffers.add(b);
                sources.add(new Source(handNames[f], device, handPipe, f, b));
            }
            String[] slangNames = {"slang reproducibleExp", "slang exp2(x log2e)", "slang exp"};
            for (int f = 0; f < slangNames.length; f++) {
                var b = Devices.buffer(device, chunk);
                buffers.add(b);
                sources.add(new Source("metal " + slangNames[f], device, slangMetal, f, b));
            }
            if (vk != null) {
                var slangVk = vk.pipeline(probeDescriptor(slangBundle, "expProbe"));
                owned.add(slangVk);
                for (int f = 0; f < slangNames.length; f++) {
                    var b = Devices.buffer(vk, chunk);
                    buffers.add(b);
                    sources.add(new Source("vulkan " + slangNames[f], vk, slangVk, f, b));
                }
            }
            // comparisons: every source and the CPU against the contract, then pairs across backends
            String contract = "contract (DecodeAttention.exp)", cpuExp2 = "cpu exp2(x log2e) (fdlibm pow in double, to float)",
                    cpuExp = "cpu exp (fdlibm exp in double, to float)";
            var pairs = new ArrayList<String[]>();
            for (var s : sources) pairs.add(new String[] {s.name(), contract});
            pairs.add(new String[] {cpuExp2, contract});
            pairs.add(new String[] {cpuExp, contract});
            pairs.add(new String[] {"metal fast::exp2(x log2e)", "metal precise::exp2(x log2e)"});
            pairs.add(new String[] {"metal fast::exp2(x log2e)", cpuExp2});
            pairs.add(new String[] {"metal precise::exp2(x log2e)", cpuExp2});
            pairs.add(new String[] {"metal slang exp2(x log2e)", "metal precise::exp2(x log2e)"});
            if (vk != null) {
                pairs.add(new String[] {"metal fast::exp2(x log2e)", "vulkan slang exp2(x log2e)"});
                pairs.add(new String[] {"metal precise::exp2(x log2e)", "vulkan slang exp2(x log2e)"});
                pairs.add(new String[] {"vulkan slang exp2(x log2e)", cpuExp2});
                pairs.add(new String[] {"metal fast::exp", "vulkan slang exp"});
                pairs.add(new String[] {"metal precise::exp", "vulkan slang exp"});
            }
            var stats = new LinkedHashMap<String, Stat>();
            for (var p : pairs) stats.put(p[0] + " | " + p[1], new Stat());
            var ranges = new ArrayList<long[]>();   // {first bits, count}: the chunks of [-70, -0], then +0 alone
            for (long done = 0; done < total; done += chunk) ranges.add(new long[] {firstBits + done * stride, Math.min(chunk, total - done)});
            ranges.add(new long[] {0, 1});
            long t0 = System.nanoTime();
            for (long[] range : ranges) {
                long base = range[0];
                int count = (int) range[1];
                var values = new LinkedHashMap<String, int[]>();
                int[] xs = new int[count];
                for (int i = 0; i < count; i++) xs[i] = (int) (base + i * stride);
                int[] want = new int[count], e2 = new int[count], e1 = new int[count];
                IntStream.range(0, count).parallel().forEach(i -> {
                    float x = Float.intBitsToFloat(xs[i]);
                    want[i] = Float.floatToRawIntBits(DecodeAttention.exp(x));
                    e2[i] = Float.floatToRawIntBits((float) StrictMath.pow(2.0, x * 1.442695040888963f));
                    e1[i] = Float.floatToRawIntBits((float) StrictMath.exp(x));
                });
                values.put(contract, want);
                values.put(cpuExp2, e2);
                values.put(cpuExp, e1);
                for (var s : sources) {
                    var grid = KernelDispatch.grid(s.device().capabilities(), (count + 63) / 64);
                    byte[] prm = new KernelDispatch.Params(5).u32(s.fn()).u32(base).u32(stride).u32(count).u32(grid.x()).bytes();
                    try (var enc = s.device().encoder()) {
                        enc.dispatch(s.pipeline(), Map.of(0, s.out()), prm, grid);
                        var read = enc.download(s.out());
                        Devices.run(s.device(), enc);
                        values.put(s.name(), Devices.ints(read, count));
                    }
                }
                for (var p : pairs) {
                    int[] va = values.get(p[0]), vb = values.get(p[1]);
                    var st = stats.get(p[0] + " | " + p[1]);
                    int blocks = 256, per = Math.ceilDiv(count, blocks);
                    IntStream.range(0, blocks).parallel().forEach(blk -> {
                        var local = new Stat();
                        for (int i = blk * per, end = Math.min(count, i + per); i < end; i++) local.add(xs[i], va[i], vb[i]);
                        st.merge(local);
                    });
                }
            }
            report.append(String.format(Locale.ROOT, "C24-EXP-DIVERGENCE swept in %.1f s%n", (System.nanoTime() - t0) / 1e9));
            report.append("C24-EXP-DIVERGENCE a | b | inputs | differ | fraction | max ulp | ulp histogram (1, 2, 3-4, 5-8, 9-16, >16) | worst input\n");
            for (var en : stats.entrySet()) {
                var s = en.getValue();
                report.append(String.format(Locale.ROOT, "C24-EXP-DIVERGENCE %s | %d | %d | %.6f | %d | %s | %s%n", en.getKey(), s.n, s.differ,
                        (double) s.differ / s.n, s.max, Arrays.toString(s.hist), s.differ == 0 ? "-"
                                : String.format(Locale.ROOT, "x = %s (0x%08x): %s vs %s", Float.intBitsToFloat(s.worstX), s.worstX,
                                Float.intBitsToFloat(s.worstA), Float.intBitsToFloat(s.worstB))));
            }
            var shippedStat = stats.get("metal fa_exp (shipped) | " + contract);
            boolean ok = shippedStat.differ == 0;
            var slangSw = stats.get("metal slang reproducibleExp | " + contract);
            ok &= slangSw.differ == 0;
            if (vk != null) ok &= stats.get("vulkan slang reproducibleExp | " + contract).differ == 0;
            report.append(ok ? "C24-EXP-DIVERGENCE verdict: the software exp equals the contract on every input and backend swept\n"
                    : "C24-EXP-DIVERGENCE verdict: FAIL (a software exp differs from the contract)\n");
            publish(report.toString(), "c24-exp-divergence.txt");
            assertTrue(ok, "a software exp differs from the contract");
        } finally {
            owned.forEach(GpuComputePipeline::close);
            buffers.forEach(GpuBuffer::close);
            if (vk != null) vk.close();
        }
    }

    // --- arm 3's identity (no timing) ----------------------------------------------------------------------------------

    /** Arm 3's exp as Java float arithmetic (every operation rounded once, fma fused): the CPU half of the proof. */
    static float exp3(float x) {
        if (!(x >= -70f)) return 0f;
        final float LOG2E = 1.442695040888963f, LN2_HI = 0.693359375f, LN2_LO = -2.12194440e-4f, ROUND = 12582912.0f;
        float y = x * LOG2E + ROUND, kf = y - ROUND;
        float r = Math.fma(kf, -LN2_HI, x);
        r = Math.fma(kf, -LN2_LO, r);
        float q = Math.fma(Math.fma(Math.fma(Math.fma(Math.fma(1.984127e-4f, r, 0.0013888889f), r, 0.008333334f), r, 0.041666668f), r, 0.16666667f), r, 0.5f);
        float t = Math.fma(q, r * r, r) + 1.0f;
        int k = Float.floatToRawIntBits(y) - Float.floatToRawIntBits(ROUND);
        return Float.intBitsToFloat(Float.floatToRawIntBits(t) + (k << 23));
    }

    /** The shipped fa_exp (fn 0) and arm 3's (fn 1), both from the shipped stream kernel's text, as one probe kernel. */
    static String exp3Source(String shipped) {
        int from = shipped.indexOf("// the kit's software exp"), at = shipped.indexOf(FA_EXP);
        if (from < 0 || at < from) throw new IllegalStateException("fa_repro_exp / fa_exp not found in the shipped kernel");
        String fns = shipped.substring(from, shipped.indexOf('\n', at) + 1);
        return "#include <metal_stdlib>\nusing namespace metal;\n\n" + fns + EXP3 + EXP3_LINE.replace("fa_exp(", "fa_exp_arm3(") + """

                struct ExpProbeParams { uint fn; uint base; uint stride; uint count; uint gridX; };

                kernel void c24_exp3_probe(device uint * out [[buffer(0)]], constant ExpProbeParams & p [[buffer(1)]],
                        uint3 group [[threadgroup_position_in_grid]], uint3 local [[thread_position_in_threadgroup]]) {
                    const uint i = (group.y * p.gridX + group.x) * 64 + local.x;
                    if (i >= p.count) return;
                    const float x = as_type<float>(p.base + i * p.stride);
                    out[i] = as_type<uint>(p.fn == 0 ? fa_exp(x) : fa_exp_arm3(x));
                }
                """;
    }

    /**
     * Arm 3's bit identity, exhaustively: on the GPU (Metal, DynamisGPU's compile options), the shipped fa_exp against arm
     * 3's over every FP32 value in [-70, -0] and +0 (the live domain), every value below -70 down to -inf (the floor), and
     * NaNs (every 4099th pattern of both signs); on the CPU, arm 3 in Java float arithmetic against the contract
     * (DecodeAttention.exp) over [-70, 0]. Both must differ nowhere.
     */
    @Test void exp3Identity() {
        long minus0 = 0x80000000L, minus70 = Float.floatToRawIntBits(-70f) & 0xFFFFFFFFL, minusInf = 0xFF800000L;
        record Range(String name, long first, long count, long stride) {}
        var ranges = new ArrayList<Range>();
        ranges.add(new Range("[-70, -0]", minus0, minus70 - minus0 + 1, 1));
        ranges.add(new Range("+0", 0, 1, 1));
        ranges.add(new Range("(-inf, -70) and -inf", minus70 + 1, minusInf - minus70, 1));
        ranges.add(new Range("NaN, positive sign", 0x7F800001L, (0x7FFFFFFFL - 0x7F800001L) / 4099 + 1, 4099));
        ranges.add(new Range("NaN, negative sign", 0xFF800001L, (0xFFFFFFFFL - 0xFF800001L) / 4099 + 1, 4099));
        var report = new StringBuilder("C24-EXP3 arm 3's exp against the shipped fa_exp (GPU, Metal) and the contract (CPU)\n");
        var failures = new ArrayList<String>();
        int chunk = 1 << 23;
        var owned = new ArrayList<GpuComputePipeline>();
        try (var a = DecodeAttention.create(device); var b0 = Devices.buffer(device, chunk); var b1 = Devices.buffer(device, chunk)) {
            var ex = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
            ex.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, exp3Source(text(a.metalShared(D, 4, DecodeAttention.SharedKv.ROWS))).getBytes(StandardCharsets.UTF_8)));
            var pipe = device.pipeline(probeDescriptor(new KernelBundle("phase3.c24exp.exp3", "test", ex), "c24_exp3_probe"));
            owned.add(pipe);
            for (var rg : ranges) {
                long gpuDiffer = 0, cpuDiffer = 0, n = 0;
                String firstGpu = "-", firstCpu = "-";
                for (long done = 0; done < rg.count(); done += chunk) {
                    int count = (int) Math.min(chunk, rg.count() - done);
                    long base = rg.first() + done * rg.stride();
                    int[][] got = new int[2][];
                    for (int fn = 0; fn < 2; fn++) {
                        var grid = KernelDispatch.grid(device.capabilities(), (count + 63) / 64);
                        byte[] prm = new KernelDispatch.Params(5).u32(fn).u32(base).u32(rg.stride()).u32(count).u32(grid.x()).bytes();
                        var out = fn == 0 ? b0 : b1;
                        try (var enc = device.encoder()) {
                            enc.dispatch(pipe, Map.of(0, out), prm, grid);
                            var read = enc.download(out);
                            Devices.run(device, enc);
                            got[fn] = Devices.ints(read, count);
                        }
                    }
                    boolean live = rg.name().startsWith("[-70") || rg.name().equals("+0");
                    long[] counts = new long[2];
                    int[] firsts = {-1, -1};
                    IntStream.range(0, count).parallel().forEach(i -> {
                        int bits = (int) (base + (long) i * rg.stride());
                        if (got[0][i] != got[1][i]) synchronized (counts) { counts[0]++; if (firsts[0] < 0) firsts[0] = i; }
                        if (live) {
                            float x = Float.intBitsToFloat(bits);
                            if (Float.floatToRawIntBits(exp3(x)) != Float.floatToRawIntBits(DecodeAttention.exp(x)))
                                synchronized (counts) { counts[1]++; if (firsts[1] < 0) firsts[1] = i; }
                        }
                    });
                    gpuDiffer += counts[0];
                    cpuDiffer += counts[1];
                    n += count;
                    if (firsts[0] >= 0 && firstGpu.equals("-")) {
                        int bits = (int) (base + (long) firsts[0] * rg.stride());
                        firstGpu = String.format(Locale.ROOT, "x 0x%08x: shipped 0x%08x, arm 3 0x%08x", bits, got[0][firsts[0]], got[1][firsts[0]]);
                    }
                    if (firsts[1] >= 0 && firstCpu.equals("-")) {
                        float x = Float.intBitsToFloat((int) (base + (long) firsts[1] * rg.stride()));
                        firstCpu = "x " + x + ": arm 3 " + exp3(x) + ", contract " + DecodeAttention.exp(x);
                    }
                }
                boolean live = rg.name().startsWith("[-70") || rg.name().equals("+0");
                report.append(String.format(Locale.ROOT, "C24-EXP3 %-22s | %,14d inputs | GPU shipped vs arm 3: %d differ%s | CPU arm 3 vs contract: %s%n",
                        rg.name(), n, gpuDiffer, gpuDiffer > 0 ? " [" + firstGpu + "]" : "", live ? cpuDiffer + " differ" + (cpuDiffer > 0 ? " [" + firstCpu + "]" : "") : "n/a"));
                if (gpuDiffer != 0) failures.add(rg.name() + ": GPU " + gpuDiffer + " differ " + firstGpu);
                if (live && cpuDiffer != 0) failures.add(rg.name() + ": CPU " + cpuDiffer + " differ " + firstCpu);
                if (n == 0) failures.add(rg.name() + ": no inputs swept");
            }
        } finally {
            owned.forEach(GpuComputePipeline::close);
        }
        report.append(failures.isEmpty() ? "C24-EXP3 verdict: IDENTICAL (every input swept)\n" : "C24-EXP3 verdict: NOT IDENTICAL\n" + String.join("\n", failures) + "\n");
        publish(report.toString(), "c24-exp3-identity.txt");
        assertTrue(failures.isEmpty(), String.join("; ", failures));
    }

    // --- residency (no timing) ---------------------------------------------------------------------------------------

    /** A residency probe: each group counts itself in on entry (keeping the running maximum), stays a while, counts out. */
    static String residencySource(int threads, int bytes) {
        return """
                #include <metal_stdlib>
                using namespace metal;
                #define TG_FLOATS %d
                struct ResidencyParams { uint spin; };
                kernel void residency(device atomic_uint * c [[buffer(0)]], constant ResidencyParams & p [[buffer(1)]],
                        uint tid [[thread_index_in_threadgroup]]) {
                    threadgroup float mem[TG_FLOATS];
                    if (tid == 0) {
                        const uint now = atomic_fetch_add_explicit(&c[0], 1u, memory_order_relaxed) + 1u;
                        atomic_fetch_max_explicit(&c[1], now, memory_order_relaxed);
                    }
                    for (uint i = tid; i < TG_FLOATS; i += %d) mem[i] = float(i);
                    threadgroup_barrier(mem_flags::mem_threadgroup);
                    float acc = mem[(tid * 7u) %% TG_FLOATS];
                    for (uint i = 0; i < p.spin; i++) acc = fma(acc, 1.0000001f, 0.5f);
                    threadgroup_barrier(mem_flags::mem_threadgroup);
                    if (tid == 0) atomic_fetch_sub_explicit(&c[0], 1u, memory_order_relaxed);
                    if (acc == 1.25f) atomic_store_explicit(&c[2], as_type<uint>(acc), memory_order_relaxed);
                }
                """.formatted(bytes / 4, threads);
    }

    /**
     * How many groups of each C2.4 mapping's size are resident on the GPU at once (no timing): a probe kernel with the
     * mapping's threads per group and group memory (the stream kernels' own figures) counts the groups in flight with
     * device atomics while each stays long enough to fill the GPU. It measures the occupancy that threads and group memory
     * allow; the real kernels' registers may lower it further. 4,096 groups per configuration.
     */
    @Test void residency() {
        record Shape(String name, int threads, int bytes, int groupsPerLayer) {}
        var shapes = List.of(
                new Shape("current NSG 4 (attn_decode_metal_128_4_1)", 128, 4096, 32 * 32),
                new Shape("kv4 NSG 4 (attn_decode_metal_128_4_kv4)", 128, 13312, 8 * 32),
                new Shape("kvg4 NSG 4 (attn_decode_metal_128_4_kvg4)", 512, 13312, 8 * 32),
                new Shape("current NSG 1 (attn_decode_metal_128_1_1)", 32, 1024, 32 * 32),
                new Shape("kv4 NSG 1 (attn_decode_metal_128_1_kv4)", 32, 4096, 8 * 32),
                new Shape("kvg4 NSG 1 (attn_decode_metal_128_1_kvg4)", 128, 4096, 8 * 32));
        var report = new StringBuilder("C24-RESIDENCY mapping | threads per group | group memory | groups per layer (decode) | max groups resident | "
                + "SIMD groups resident | SIMD groups per layer\n");
        var owned = new ArrayList<GpuComputePipeline>();
        try (var counters = Devices.buffer(device, 4)) {
            for (var sh : shapes) {
                var ex = new EnumMap<Backend, KernelBundle.Executable>(Backend.class);
                ex.put(Backend.METAL, new KernelBundle.Executable(KernelBundle.Format.MSL_SOURCE, residencySource(sh.threads(), sh.bytes()).getBytes(StandardCharsets.UTF_8)));
                var layout = new BindingLayout(List.of(new BindingLayout.BufferBinding(0, Access.READ_WRITE, 16)), 4);
                var pipe = device.pipeline(new PipelineDescriptor(new KernelBundle("phase3.c24.residency." + sh.threads() + "." + sh.bytes(), "test", ex),
                        "residency", layout, new Dimensions(sh.threads(), 1, 1), Map.of(), Set.of(GpuCapabilities.FP32, GpuCapabilities.INT32), Set.of()));
                owned.add(pipe);
                long best = 0;
                for (int trial = 0; trial < 3; trial++) {
                    try (var e = device.encoder()) {
                        e.fill(counters, 0);
                        e.dispatch(pipe, Map.of(0, counters), ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(20_000).array(),
                                new Dimensions(4096, 1, 1));
                        var read = e.download(counters);
                        Devices.run(device, e);
                        int[] c = Devices.ints(read, 4);
                        assertTrue(c[0] == 0, "every group counted out: " + c[0]);
                        best = Math.max(best, c[1] & 0xFFFFFFFFL);
                    }
                }
                int simdPerGroup = sh.threads() / 32;
                report.append(String.format(Locale.ROOT, "C24-RESIDENCY %-44s | %4d | %6d | %5d | %5d | %5d | %5d%n", sh.name(), sh.threads(), sh.bytes(),
                        sh.groupsPerLayer(), best, best * simdPerGroup, sh.groupsPerLayer() * simdPerGroup));
                assertTrue(best > 0, sh.name() + ": no group counted");
            }
        } finally {
            owned.forEach(GpuComputePipeline::close);
        }
        publish(report.toString(), "c24-residency.txt");
    }

    // --- output ------------------------------------------------------------------------------------------------------

    void publish(String text, String file) {
        System.out.println(text);
        publishQuiet(text, file);
    }

    void publishQuiet(String text, String file) {
        String out = System.getProperty("phase3.c24Exp.out", "");
        if (out.isEmpty()) return;
        try {
            Files.createDirectories(Path.of(out));
            Files.writeString(Path.of(out, file), text);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
