package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.AccuracyContract;
import org.dynamisengine.gpu.api.compute.kit.Checks;
import org.dynamisengine.gpu.api.compute.kit.Grid;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.gpu.api.compute.kit.PipelineSet;
import org.dynamisengine.vectrix.core.ReproducibleMath;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Token sampling on the GPU: a token from each row of FP32 logits into a uint32 buffer, greedy or with temperature,
 * top-k ({@code k <= 1024}) and top-p. The logits never leave the GPU, and the token buffer feeds the next step's
 * {@link Embedding} directly; reading it back is optional.
 * <p>
 * <b>Contract v2, C2.7</b> (0.2.0): Gumbel-max with counter-based noise keyed on (seed, absolute position, token id).
 * Each row brings its own {@link Draw}: settings and the absolute position of the token it draws, so a row's token
 * depends only on its own logits, settings and position, never on the other rows of the dispatch.
 * {@link #reference} is the CPU twin: every backend gives its token bit for bit.
 * <ul>
 * <li>NaN counts as -infinity and -0 as +0;</li>
 * <li>greedy (temperature 0, or k = 1): the first index of the largest logit;</li>
 * <li>{@code s_i = fl(l_i r)}, {@code r = fl(1 / T)} from the host; noise {@code g = -log(-log u)} with the kit's
 * software log, {@code u = (2 (h >> 9) + 1) 2^-24} from a hash h of (seed, position, token) ({@link #gumbel});
 * {@code key_i = fl(s_i + g_i)};</li>
 * <li>without top-k and top-p: the largest key over the whole vocabulary, ties to the lowest token id;</li>
 * <li>with them: the K largest logits (K = k, or 1024 with top-p alone), sorted by logit then index;
 * {@code w_j = exp(fl(s_j - s_0))} with the kit's software exp (0 below -70); their total and running sum left to
 * right; the cut at the first j whose running sum reaches {@code fl(p W)}; then the largest key among positions
 * 0..cut, ties to the lowest token id.</li>
 * </ul>
 * Stage 1 writes each chunk of 1024 logits' max and first index; with top-k or top-p it sorts the chunk into runs of
 * 256, and merge rounds between the stages each merge up to 2048 candidates of a power of two of runs in a group (a
 * pairwise merge tree, one binary search per level) and keep the first K, until a row has one sorted list. With at
 * least 64 chunks and K up to 64, the sampler can prefilter each chunk against a row-wide lower bound, sort all
 * survivors and emit at most K candidates instead. Rows drawn over the whole vocabulary take each chunk's largest key
 * (sample_gumbel). Stage 2, one group per row, makes the draw.
 */
public final class Sampler implements AutoCloseable {
    /** The most candidates top-k and top-p consider. */
    public static final int MAX_K = 1024;
    static final int THREADS = 1024;

    /**
     * How to sample.
     *
     * @param temperature 0 for greedy
     * @param topK 0 for none, else 1 .. {@link #MAX_K}
     * @param topP 1 for none, else (0, 1); with top-p but no top-k, top-p is computed over the 1,024 most likely tokens.
     *     The cap binds when their mass is below p: on coherent text on at most 1% of steps at T <= 1.0 and p <= 0.95, often
     *     at p = 0.99 or T >= 1.2 (docs/primitives.md, Sampler)
     * @param seed the generator's seed; the noise is keyed on (seed, absolute position, token id)
     */
    public record Settings(float temperature, int topK, float topP, long seed) {
        public Settings {
            if (!(temperature >= 0) || Float.isInfinite(temperature)) throw new IllegalArgumentException("temperature must be finite and not negative");
            if (temperature > 0 && Float.isInfinite(1f / temperature)) throw new IllegalArgumentException("1 / temperature overflows: " + temperature);
            if (topK < 0 || topK > MAX_K) throw new IllegalArgumentException("topK must be 0 .. " + MAX_K + ": " + topK);
            if (!(topP > 0) || topP > 1) throw new IllegalArgumentException("topP must be in (0, 1]: " + topP);
        }
        /** Greedy decoding. */
        public static Settings greedy() { return new Settings(0f, 0, 1f, 0); }
        boolean isGreedy() { return temperature == 0f || topK == 1; }
        float invT() { return temperature == 0f ? 0f : 1f / temperature; }
    }

    /**
     * One row's draw: its settings and the absolute position of the token it draws (C2.7), so the same row draws the
     * same token alone, in any batch, in a verify pass or as a coupled drafter's row.
     */
    public record Draw(Settings settings, int position) {
        public Draw {
            Checks.notNull(settings, "settings");
            if (position < 0) throw new IllegalArgumentException("position must not be negative: " + position);
        }
        /** sample_common.slang's mode: greedy, over the whole vocabulary, or over the k largest. */
        int mode() { return settings.isGreedy() ? 0 : settings.topK() == 0 && settings.topP() >= 1f ? 1 : 2; }
        /** The candidates a restricted row draws among. */
        int candidates(int vocab) { return settings.topK() == 0 ? Math.min(vocab, MAX_K) : Math.min(settings.topK(), vocab); }
    }

    /** The largest vocabulary: 1024 chunks of 1024. */
    public static final int MAX_VOCAB = 1 << 20;

    /** {@code rows} rows of {@code vocab} logits, row r at {@code r * ldl}. */
    public record Shape(int rows, int vocab, int ldl) {
        public Shape {
            if (rows <= 0 || vocab <= 0) throw new IllegalArgumentException("dimensions must be positive");
            if (vocab > MAX_VOCAB || rows > 65535) throw new IllegalArgumentException("at most " + MAX_VOCAB + " logits and 65535 rows");
            if (ldl < vocab) throw new IllegalArgumentException("ldl smaller than a row");
        }
        public static Shape of(int rows, int vocab) { return new Shape(rows, vocab, vocab); }
    }

    private static final int MIN_OPTIMIZED_CHUNKS = 64;
    private static final int MAX_FILTER_K = 64;

    private final GpuDevice device;
    private final PipelineSet pipelines, prefilter, shuffle;
    private final ParameterLayout layout;

    private Sampler(GpuDevice device, PipelineSet pipelines, PipelineSet prefilter, PipelineSet shuffle) {
        this.device = device;
        this.pipelines = pipelines;
        this.prefilter = prefilter;
        this.shuffle = shuffle;
        this.layout = ParameterLayout.of(GemmF16.KERNELS, "sample_final");
    }

    /** Compiles the sampler; {@code UNSUPPORTED} where the device runs fewer than 1024 threads per group. */
    public static Sampler create(GpuDevice device) {
        Checks.notNull(device, "device");
        var types = Set.of(GpuCapabilities.FP32);
        var chunkAccess = List.of(Access.READ, Access.READ_WRITE, Access.READ_WRITE, Access.READ_WRITE);
        var kernels = GemmF16.KERNELS;
        var core = PipelineSet.compile(device, List.of(
                kernels.pipeline("sample_chunks", chunkAccess, types, Set.of()),
                kernels.pipeline("sample_final", List.of(Access.READ, Access.READ, Access.READ, Access.READ_WRITE, Access.READ, Access.READ), types, Set.of()),
                kernels.pipeline("sample_merge", List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ_WRITE), types, Set.of()),
                kernels.pipeline("sample_gumbel", List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ_WRITE), types, Set.of())));
        PipelineSet prefilter = null, shuffle = null;
        try {
            if (!canRunGroups(core)) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "the sampler needs groups of " + THREADS + " threads");
            prefilter = optional(device, List.of(
                    kernels.pipeline("sample_filter", List.of(Access.READ, Access.READ_WRITE, Access.READ_WRITE, Access.READ), types, Set.of()),
                    kernels.pipeline("sample_bounds", List.of(Access.READ, Access.READ_WRITE), types, Set.of())));
            var features = Set.of(GpuCapabilities.SUBGROUP_SHUFFLE, GpuCapabilities.SUBGROUP_ARITHMETIC);
            if (device.capabilities().shaderFeatures().containsAll(features))
                shuffle = optional(device, List.of(kernels.pipeline("sample_shuffle", chunkAccess, types, features)));
            return new Sampler(device, core, prefilter, shuffle);
        } catch (RuntimeException e) {
            try { PipelineSet.closeAll(shuffle, prefilter, core); }
            catch (RuntimeException suppressed) { e.addSuppressed(suppressed); }
            throw e;
        }
    }

    private static boolean canRunGroups(PipelineSet set) {
        for (int i = 0; i < set.size(); i++) if (set.get(i).limits().maxThreads() < THREADS) return false;
        return true;
    }

    // Some devices reject the compiled local size at pipeline creation; others report it in limits().
    private static PipelineSet optional(GpuDevice device, List<PipelineDescriptor> descriptors) {
        PipelineSet set;
        try {
            set = PipelineSet.compile(device, descriptors);
        } catch (ComputeException e) {
            if (e.code() == ComputeException.Code.UNSUPPORTED) return null;
            throw e;
        }
        boolean usable = false;
        try {
            usable = canRunGroups(set);
            return usable ? set : null;
        } finally {
            if (!usable) set.close();
        }
    }

    private GpuBuffer scratch(long bytes, String label) {
        return device.allocate(new BufferDescriptor(Math.max(16, bytes), java.util.EnumSet.of(BufferUsage.STORAGE), Placement.PRIVATE).withLabel(label));
    }

    /**
     * Records a draw for each row of {@code logits} into {@code tokens} (uint32 per row), all rows with
     * {@code settings}, row r drawing the token at absolute position {@code positions[r]}.
     */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer logits, GpuBuffer tokens, Shape s, Settings settings, int... positions) {
        Checks.notNull(s, "shape"); Checks.notNull(settings, "settings"); Checks.notNull(positions, "positions");
        if (positions.length != s.rows()) throw new IllegalArgumentException("one position per row: " + positions.length + " for " + s.rows());
        var draws = new Draw[s.rows()];
        for (int r = 0; r < draws.length; r++) draws[r] = new Draw(settings, positions[r]);
        return encode(encoder, logits, tokens, s, List.of(draws));
    }

    /** Records a draw for each row of {@code logits} into {@code tokens} (uint32 per row), row r by {@code draws.get(r)}. */
    public GpuCommandEncoder encode(GpuCommandEncoder encoder, GpuBuffer logits, GpuBuffer tokens, Shape s, List<Draw> draws) {
        Checks.notNull(s, "shape"); Checks.notNull(draws, "draws");
        if (draws.size() != s.rows()) throw new IllegalArgumentException("one draw per row: " + draws.size() + " for " + s.rows());
        Checks.range(logits, 0, (long) (s.rows() - 1) * s.ldl() + s.vocab(), 4, "logits");
        Checks.range(tokens, 0, s.rows(), 4, "tokens");
        int chunks = Math.ceilDiv(s.vocab(), CHUNK);
        boolean restricted = false, gumbel = false;
        int k = 1;   // the restricted rows' candidates: the largest of their K
        var words = java.nio.ByteBuffer.allocate(32 * s.rows()).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        for (var d : draws) {
            int mode = d.mode();
            if (mode == 1) gumbel = true;
            if (mode == 2) { restricted = true; k = Math.max(k, d.candidates(s.vocab())); }
            var st = d.settings();
            words.putInt((int) st.seed()).putInt((int) (st.seed() >>> 32)).putInt(d.position()).putFloat(st.invT())
                    .putInt(mode).putInt(st.topK()).putFloat(st.topP()).putInt(0);
        }
        boolean filter = prefilter != null && restricted && k <= MAX_FILTER_K && chunks >= MIN_OPTIMIZED_CHUNKS;
        long sorted = restricted ? 4L * s.rows() * chunks * (filter ? k : CHUNK) : 16;
        long chunkInfo = 16L * s.rows() * chunks, bestKeys = gumbel ? 8L * s.rows() * chunks : 16;
        var slot = acquire();
        if (slot != null) {
            try {
                // signal first: from here on the slot counts as in flight until the runtime retires this submission
                encoder.signal(slot.fence, ++slot.issued);
                slot.ensure(sorted, chunkInfo, bestKeys, words.capacity());
                slot.writeDraws(words.array());
                return stages(encoder, logits, tokens, s, chunks, restricted, gumbel, k, filter,
                        slot.av, slot.ai, slot.bv, slot.bi, slot.info, slot.draws, slot.best);
            } finally {
                release(slot);
            }
        }
        // no free slot (or no fences): buffers of its own; closing the handles keeps them alive for the recorded commands
        try (var av = scratch(sorted, "sampler-values"); var ai = scratch(sorted, "sampler-indices");
             var bv = scratch(sorted, "sampler-merged-values");
             var bi = scratch(sorted, "sampler-merged-indices");
             var info = scratch(chunkInfo, "sampler-chunks");
             var rows = draws(words.array());
             var best = scratch(bestKeys, "sampler-best-keys")) {
            return stages(encoder, logits, tokens, s, chunks, restricted, gumbel, k, filter, av, ai, bv, bi, info, rows, best);
        }
    }

    private GpuCommandEncoder stages(GpuCommandEncoder encoder, GpuBuffer logits, GpuBuffer tokens, Shape s, int chunks,
            boolean restricted, boolean gumbel, int k, boolean filter, GpuBuffer av, GpuBuffer ai, GpuBuffer bv, GpuBuffer bi,
            GpuBuffer info, GpuBuffer rows, GpuBuffer best) {
        {
            if (filter) {
                encoder.dispatch(prefilter.get(1), Map.of(0, logits, 1, info),
                        params(s, chunks, true, chunks, CHUNK, k, 1),
                        new Dimensions(chunks, s.rows(), 1), "sample.bounds");
            }
            if (restricted) {
                var chunkPipeline = pipelines.get(0);
                if (filter) chunkPipeline = prefilter.get(0);
                else if (shuffle != null && chunks >= MIN_OPTIMIZED_CHUNKS) chunkPipeline = shuffle.get(0);
                encoder.dispatch(chunkPipeline, Map.of(0, logits, 1, av, 2, ai, 3, info),
                        params(s, chunks, true, chunks, CHUNK, k, 1),
                        new Dimensions(chunks, s.rows(), 1), filter ? "sample.filter" : "sample.chunks");
            }
            // without restricted rows this is the only stage 1: it also writes the chunks' maxima
            if (gumbel || !restricted) {
                encoder.dispatch(pipelines.get(3), Map.of(0, logits, 1, rows, 2, best, 3, info), params(s, chunks, restricted, chunks, CHUNK, k, 1),
                        new Dimensions(chunks, s.rows(), 1), "sample.gumbel");
            }
            // merge rounds: each group keeps the first k of up to 2048 candidates, until one list a row remains
            GpuBuffer curV = av, curI = ai, nextV = bv, nextI = bi;
            int lists = filter ? chunks : chunks * (CHUNK / RUN), stride = filter ? k : RUN;   // stage 1's sorted runs
            // rounds until the final stage can merge the rest in its 1024 slots
            while (restricted && Integer.highestOneBit(lists * 2 - 1) * Math.min(k, stride) > CHUNK) {
                // a power of two of lists whose first min(k, stride) entries fit the group's 2048 slots
                int perGroup = Integer.highestOneBit(Math.max(2, MERGE_SLOTS / Math.min(k, stride))), out = Math.ceilDiv(lists, perGroup);
                encoder.dispatch(pipelines.get(2), Map.of(0, curV, 1, curI, 2, nextV, 3, nextI), params(s, chunks, true, lists, stride, k, perGroup),
                        new Dimensions(out, s.rows(), 1), "sample.merge");
                lists = out; stride = k;
                var tv = curV; curV = nextV; nextV = tv;
                var ti = curI; curI = nextI; nextI = ti;
            }
            encoder.dispatch(pipelines.get(1), Map.of(0, curV, 1, curI, 2, info, 3, tokens, 4, rows, 5, best),
                    params(s, chunks, restricted, lists, stride, k, 1), new Dimensions(s.rows(), 1, 1), "sample.final");
        }
        return encoder;
    }

    // --- Per-encode buffers without allocation (Phase 2b, decided 2026-12-12) --------------------------------------
    // Each slot holds one encode's buffers: the rows' draws (host-written) and the private scratch. A slot is reused only
    // once the runtime has released the submission that last used it, so a host write never races the GPU and no two
    // submissions in flight share a buffer, whatever the backend orders between submissions. Its fence reaching the
    // value that submission signals is necessary but not enough (2026-12-14, phase3/sampler-race-2026-12-14.md):
    // DynamisGPU keeps a submission's buffers recorded until it retires the submission, when the backend reports its
    // command buffer complete, which comes after the fence signal is visible (Metal: MTLSharedEvent's signaledValue,
    // then MTLCommandBufferStatusCompleted), and it refuses to map a recorded buffer. So acquire takes a slot only when
    // its fence has passed and the runtime maps its draws buffer; a slot past its fence but not yet released is
    // skipped (skipped() counts it), never reused. The draws buffer stands for the slot: every encode that uses the slot
    // binds it, and the runtime releases a submission's buffers together and retires a queue's submissions in order.
    // Each slot has its own fence, so its values rise in the order its encodes are submitted. An encoder that is never
    // submitted keeps its slot; past RING_SLOTS, encode allocates buffers of its own as before 2b, and fallbacks()
    // counts it. For one-shot submissions: a recording would replay the slot's fence value and its draws (Phase 3's
    // replay).

    /** Slots in the ring; past them an encode allocates its own buffers. */
    static final int RING_SLOTS = 4;

    /**
     * How DynamisGPU's refusal to map a buffer that an unretired submission still has recorded begins (2.1.0,
     * {@code ComputeDevice}, an {@code INVALID_ARGUMENT}): the one failure the ring reads as "not yet released". Should
     * the runtime word it differently, the refusal propagates instead, and SamplerRetirementTest fails: never a reuse.
     */
    static final String UNRETIRED = "Buffer has recorded/in-flight GPU work";

    private final Object ringLock = new Object();
    private final java.util.ArrayList<Slot> ring = new java.util.ArrayList<>();
    private boolean fencesUnsupported;
    private long allocations, fallbacks, skipped;

    /**
     * The ring's counters: its slots, the buffers its slots have allocated (a steady state allocates none), the encodes
     * that found no free slot and allocated buffers of their own, and the slots passed over because their fence had
     * passed but the runtime had not yet released their last submission (each one counted every time it is passed over).
     */
    public record RingStats(int slots, long allocations, long fallbacks, long skipped) { }

    public RingStats ringStats() {
        synchronized (ringLock) { return new RingStats(ring.size(), allocations, fallbacks, skipped); }
    }

    private Slot acquire() {
        synchronized (ringLock) {
            for (var slot : ring) {
                if (slot.busy || slot.fence.value() < slot.issued) continue;   // its last submission is still running
                if (!slot.released()) { skipped++; continue; }                   // past its fence, not yet retired: not free
                slot.busy = true;
                return slot;
            }
            if (fencesUnsupported || ring.size() >= RING_SLOTS) { fallbacks++; return null; }
            GpuFence fence;
            try {
                fence = device.fence();
            } catch (ComputeException e) {
                if (e.code() != ComputeException.Code.UNSUPPORTED) throw e;
                fencesUnsupported = true;
                fallbacks++;
                return null;
            }
            var slot = new Slot(fence);
            slot.busy = true;
            ring.add(slot);
            return slot;
        }
    }

    private void release(Slot slot) {
        synchronized (ringLock) { slot.busy = false; }
    }

    private final class Slot implements AutoCloseable {
        final GpuFence fence;
        long issued;      // the value this slot's last encode signals; free once the fence reaches it
        boolean busy;     // between acquire and the end of encode
        GpuBuffer draws, av, ai, bv, bi, info, best;

        Slot(GpuFence fence) { this.fence = fence; }

        void ensure(long sorted, long chunkInfo, long bestKeys, long drawBytes) {
            av = fit(av, sorted, "sampler-values");
            ai = fit(ai, sorted, "sampler-indices");
            bv = fit(bv, sorted, "sampler-merged-values");
            bi = fit(bi, sorted, "sampler-merged-indices");
            info = fit(info, chunkInfo, "sampler-chunks");
            best = fit(best, bestKeys, "sampler-best-keys");
            if (draws == null || draws.descriptor().bytes() < drawBytes) {
                if (draws != null) draws.close();
                draws = device.allocate(new BufferDescriptor(Math.max(32, drawBytes), java.util.EnumSet.of(BufferUsage.STORAGE,
                        BufferUsage.MAP_WRITE), Placement.SHARED).withLabel("sampler-draws"));
                synchronized (ringLock) { allocations++; }
            }
        }

        private GpuBuffer fit(GpuBuffer buffer, long bytes, String label) {
            if (buffer != null && buffer.descriptor().bytes() >= Math.max(16, bytes)) return buffer;
            if (buffer != null) buffer.close();
            synchronized (ringLock) { allocations++; }
            return scratch(bytes, label);
        }

        void writeDraws(byte[] words) {
            try (var mapping = draws.map(Access.WRITE)) {
                mapping.bytes().put(words);
            }
        }

        /**
         * Whether the runtime has released this slot's last submission: DynamisGPU maps a buffer only when no
         * unretired submission has it recorded, so this asks it to map the draws buffer and unmaps at once. Only that
         * refusal ({@link #UNRETIRED}) means "not yet"; any other failure propagates (guards fail closed). A slot whose
         * draws buffer was never allocated has never been bound by a submission.
         */
        boolean released() {
            if (draws == null) return true;
            // TODO(DynamisGPU, next release): GpuBuffer.idle(), map's precondition without throwing, and javadoc on
            // GpuBuffer.map stating this refusal; then ask idle() here and drop the exception probe and UNRETIRED.
            GpuMapping probe;
            try {
                probe = draws.map(Access.WRITE);
            } catch (ComputeException e) {
                if (e.code() == ComputeException.Code.INVALID_ARGUMENT && e.getMessage() != null && e.getMessage().startsWith(UNRETIRED))
                    return false;
                throw e;
            }
            probe.close();
            return true;
        }

        @Override public void close() {
            for (var b : new GpuBuffer[] {draws, av, ai, bv, bi, info, best}) if (b != null) b.close();
            fence.close();
        }
    }

    /** The rows' draws in a host-visible buffer, written directly: no copy command in the encoder. */
    private GpuBuffer draws(byte[] words) {
        var buffer = device.allocate(new BufferDescriptor(words.length, java.util.EnumSet.of(BufferUsage.STORAGE, BufferUsage.MAP_WRITE),
                Placement.SHARED).withLabel("sampler-draws"));
        try (var mapping = buffer.map(Access.WRITE)) {
            mapping.bytes().put(words);
        } catch (RuntimeException | Error failure) {
            buffer.close();
            throw failure;
        }
        return buffer;
    }

    /** The candidate slots a merge group sorts. */
    static final int MERGE_SLOTS = 2048;

    private byte[] params(Shape s, int chunks, boolean restricted, int lists, int stride, int head, int perGroup) {
        return layout.block().u32("rows", s.rows()).u32("vocab", s.vocab()).u32("ldl", s.ldl()).u32("chunks", chunks)
                .bool("restricted", restricted).u32("lists", lists).u32("stride", stride).u32("head", head)
                .u32("perGroup", perGroup).bytes();
    }

    static final int CHUNK = 1024, RUN = 256;

    // --- the CPU reference -----------------------------------------------------------------------------------------

    static int fmix(int h) { h ^= h >>> 16; h *= 0x85EBCA6B; h ^= h >>> 13; h *= 0xC2B2AE35; h ^= h >>> 16; return h; }

    /**
     * The Gumbel noise for (seed, position, token), as every device computes it: {@code u = (2 (h >> 9) + 1) 2^-24},
     * exact and in (0, 1), and {@code -log(-log u)} with the kit's software log.
     */
    public static float gumbel(long seed, int position, int token) {
        int h = fmix((int) seed ^ fmix((int) (seed >>> 32) ^ fmix(position * 0x9E3779B9 ^ fmix(token + 0x632BE5AB))));
        float u = (((h >>> 9) << 1) | 1) * 0x1p-24f;
        return -ReproducibleMath.log(-ReproducibleMath.log(u));
    }

    /** NaN as -infinity, -0 as +0, as the kernels sanitize logits. */
    static float sanitize(float l) { return Float.isNaN(l) ? Float.NEGATIVE_INFINITY : l == 0f ? 0f : l; }

    /** A restricted row's weight for {@code x = s_j - s_0}: 0 below -70 (and for NaN), else the kit's software exp. */
    static float weight(float x) { return x >= -70f ? ReproducibleMath.exp(x) : 0f; }

    /** The CPU twin (C2.7): the token every backend draws for this row of {@code logits}, bit for bit. */
    public static int reference(float[] logits, int offset, int vocab, Draw draw) {
        Checks.notNull(draw, "draw");
        var st = draw.settings();
        float[] v = new float[vocab];
        for (int j = 0; j < vocab; j++) v[j] = sanitize(logits[offset + j]);
        int argmax = 0; float mx = v[0];
        for (int j = 1; j < vocab; j++) if (v[j] > mx) { mx = v[j]; argmax = j; }
        if (st.isGreedy() || mx == Float.NEGATIVE_INFINITY) return argmax;
        float r = st.invT();
        long seed = st.seed();
        int position = draw.position();
        if (draw.mode() == 1) {
            int best = -1; float bestKey = Float.NEGATIVE_INFINITY;
            for (int j = 0; j < vocab; j++) {
                float key = v[j] * r + gumbel(seed, position, j);
                if (best < 0 || key > bestKey) { best = j; bestKey = key; }
            }
            return best;
        }
        int kr = draw.candidates(vocab);
        Integer[] order = new Integer[vocab];
        for (int j = 0; j < vocab; j++) order[j] = j;
        Arrays.sort(order, (x, y) -> v[x] > v[y] ? -1 : v[x] < v[y] ? 1 : Integer.compare(x, y));
        float[] sc = new float[kr], w = new float[kr];
        for (int i = 0; i < kr; i++) sc[i] = v[order[i]] * r;
        for (int i = 0; i < kr; i++) w[i] = weight(sc[i] - sc[0]);
        int cut = kr - 1;
        if (st.topP() < 1f) {
            float total = 0f;
            for (int i = 0; i < kr; i++) total = total + w[i];
            float target = st.topP() * total, run = 0f;
            for (int i = 0; i < kr; i++) { run = run + w[i]; if (run >= target) { cut = i; break; } }
        }
        int best = -1; float bestKey = Float.NEGATIVE_INFINITY;
        for (int i = 0; i <= cut; i++) {
            int token = order[i];
            float key = sc[i] + gumbel(seed, position, token);
            if (best < 0 || key > bestKey || (key == bestKey && token < best)) { best = token; bestKey = key; }
        }
        return best;
    }

    /** The contract: C2.7, the same token on every backend as {@link #reference}. */
    public static AccuracyContract contract() {
        return new AccuracyContract("Sampler", List.of("FP32 logits"), "Gumbel-max keyed on (seed, absolute position, token id); "
                + "software exp and log; sums left to right over the sorted candidates", "uint32 token",
                AccuracyContract.Order.FIXED, AccuracyContract.Bound.exact(), "Sampler.reference");
    }

    @Override public void close() {
        RuntimeException failure = null;
        synchronized (ringLock) {
            for (var slot : ring) {
                try { slot.close(); } catch (RuntimeException e) { if (failure == null) failure = e; else failure.addSuppressed(e); }
            }
            ring.clear();
        }
        try { PipelineSet.closeAll(shuffle, prefilter, pipelines); }
        catch (RuntimeException e) { if (failure == null) failure = e; else failure.addSuppressed(e); }
        if (failure != null) throw failure;
    }
}
