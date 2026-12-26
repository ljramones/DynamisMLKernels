package org.dynamisengine.nn.gpu.primitives;

import org.dynamisengine.gpu.api.compute.*;
import org.dynamisengine.gpu.api.compute.kit.Checks;
import org.dynamisengine.gpu.api.compute.kit.Grid;
import org.dynamisengine.gpu.api.compute.kit.ParameterLayout;
import org.dynamisengine.gpu.api.compute.kit.PipelineSet;
import java.util.ArrayList;
import java.util.ArrayDeque;
import java.util.EnumSet;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * A paged KV cache (1.11.0): keys and values of many sequences in fixed-size pages of a pool, one K and one V pool per
 * layer, attended through each sequence's page table ({@link AttentionF16#encode(GpuCommandEncoder, GpuBuffer,
 * PagedKvCache, int, Sequence, GpuBuffer, AttentionF16.Shape)}).
 * <p>
 * <b>Pages.</b> A page holds {@code pageSize} tokens of every KV head: {@code [kvHeads][pageSize][headDim]} FP16, in
 * every layer's pools at the same index, so a sequence's page list serves all layers. {@code pageSize} is a multiple
 * of 32 (an attention key block never crosses a page).
 * <p>
 * <b>Sharing.</b> {@link #fork} gives a sequence that shares all of another's pages (reference counts), the mechanism
 * prefix caching needs; the prefix index itself (hashing token IDs, a radix tree) belongs to the serving layer. A
 * page is written only while its sequence holds it alone: {@link #reserve} copies a shared, partly filled last page
 * before appending. Overwriting a shared range with {@link #write} makes those pages private in all layers.
 * <p>
 * <b>Writing a step.</b> {@link #reserve} grows a sequence by n tokens (pages from the pool, copies recorded on the
 * encoder), then {@link #write} stores each layer's new keys and values at their positions.
 * <p>
 * <b>Only finite keys and values</b> (Phase 2a, C2.4). The write checks every new half: a NaN or an infinity fails the
 * submission with {@link ComputeException.Code#KERNEL_ERROR}, whose {@link KernelErrors} report carries
 * {@link #NONFINITE_KEY} and/or {@link #NONFINITE_VALUE} and, as its index, the first such token's position. Decode
 * attention's row invariance holds for finite keys and values; this check is how non-finite ones are caught. The
 * words are stored even so: after the error, truncate the sequence to before that position (or close it).
 * <p>
 * <b>Facts without a sync.</b> {@link #stats()} and a sequence's {@link Sequence#tokens()} and {@link Sequence#pages()}
 * are host-side bookkeeping, readable at any time without waiting for the GPU. Pages referenced by a pinned (active)
 * sequence are pinned; pages referenced only by unpinned ones (a serving layer's cached prefixes) are evictable,
 * reclaimed by {@link Sequence#close()}. What recomputing them would cost depends on the model and the hardware, so
 * the serving layer's cost model derives it from these facts.
 * <p>
 * <b>Growth</b> (Phase 2b, amendment C, 2026-12-12). {@link #grow} enlarges every layer's pools to more pages by
 * reallocating each pool and copying it, byte for byte, one pool at a time, so the extra memory at any moment is one
 * pool. Page indices, page tables and sequences are unchanged, and attention reads the same bytes at the same
 * addresses, so no kernel changes and the results keep their bits. The pools are new buffers afterwards:
 * {@link #poolGeneration()} counts growths, and anything that bound the old pools (a recorded step) is stale once it
 * changes. Growth policy (when, by how much) is the caller's; geometric growth keeps it rare.
 * <p>
 * Methods are thread-safe (synchronized); the GPU work they record must be submitted in the order recorded.
 */
public final class PagedKvCache implements AutoCloseable {
    /**
     * The code (a {@link KernelErrors} bit mask, including {@code DG_ERROR_NONFINITE}) that {@link #write} reports when
     * a new key holds a NaN or an infinity.
     */
    public static final int NONFINITE_KEY = 0x12;
    /** The code {@link #write} reports when a new value holds a NaN or an infinity. */
    public static final int NONFINITE_VALUE = 0x22;

    /**
     * The cache's dimensions.
     *
     * @param layers the layers, each with its own K and V pools
     * @param kvHeads the key and value heads
     * @param headDim the head dimension, even
     * @param pageSize tokens per page, a positive multiple of 32
     * @param pages the pool's pages
     */
    public record Config(int layers, int kvHeads, int headDim, int pageSize, int pages) {
        public Config {
            if (layers <= 0 || kvHeads <= 0 || headDim <= 0 || pages <= 0)
                throw new IllegalArgumentException("dimensions must be positive: " + this);
            if (headDim % 2 != 0) throw new IllegalArgumentException("headDim must be even: " + headDim);
            if (pageSize <= 0 || pageSize % 32 != 0) throw new IllegalArgumentException("pageSize must be a positive multiple of 32: " + pageSize);
        }
        /** Bytes of one page in one layer's K (or V) pool. */
        public long pageBytes() { return 2L * kvHeads * pageSize * headDim; }
        /** Bytes of one layer's K (or V) pool. */
        public long poolBytes() { return pageBytes() * pages; }
    }

    /**
     * The pool's state, host-side and current.
     *
     * @param pages the pool's pages
     * @param free pages no sequence references
     * @param pinned pages a pinned sequence references
     * @param evictable pages referenced only by unpinned sequences
     * @param shared pages more than one sequence references
     * @param sequences open sequences
     */
    public record Stats(int pages, int free, int pinned, int evictable, int shared, int sequences) { }

    /** A sequence: its tokens' pages, in order. Closing it releases its references. */
    public final class Sequence implements AutoCloseable {
        private final List<Integer> pages = new ArrayList<>();
        private int tokens;
        private boolean pinned = true, closed;

        private Sequence() { }

        /** Its tokens. */
        public int tokens() { synchronized (PagedKvCache.this) { return tokens; } }
        /** Its pages, in token order. */
        public int[] pages() { synchronized (PagedKvCache.this) { return pages.stream().mapToInt(Integer::intValue).toArray(); } }
        /** Whether it is pinned (active): new sequences are. */
        public boolean pinned() { synchronized (PagedKvCache.this) { return pinned; } }
        /** Pins or unpins it: an unpinned sequence's pages count as evictable unless a pinned one shares them. */
        public void pin(boolean pin) { synchronized (PagedKvCache.this) { live(this); pinned = pin; } }
        /** The cache it belongs to. */
        public PagedKvCache cache() { return PagedKvCache.this; }

        /** Releases its pages (a page shared with another sequence stays). */
        @Override public void close() {
            synchronized (PagedKvCache.this) {
                if (closed) return;
                closed = true;
                for (int page : pages) unref(page);
                if (tableSequence == this) tableSequence = null;
                version++;
                pages.clear();
                sequences.remove(this);
            }
        }
    }

    private final GpuDevice device;
    private Config config;
    private final GpuBuffer[] keys, values;
    private int[] refs;
    private long poolGeneration;
    private final ArrayDeque<Integer> freePages = new ArrayDeque<>();
    private final Map<Sequence, Boolean> sequences = new IdentityHashMap<>();
    private final PipelineSet pipelines;
    private final ParameterLayout layout;
    // A page list serves every layer. Only the GPU owner thread releases or replaces its buffer.
    private Sequence tableSequence;
    private GpuBuffer pageTable;
    /** The pages pageTable holds for tableSequence, in order. */
    private int[] tablePages = new int[0];
    // Batched decode (1.11.1): the last batch's table, valid while no sequence's tokens or pages have changed.
    private long version;
    private List<Sequence> batchSequences = List.of();
    private long batchVersion = -1;
    private GpuBuffer batchTable;
    private boolean closed;

    private PagedKvCache(GpuDevice device, Config config) {
        this.device = device;
        this.config = config;
        this.keys = new GpuBuffer[config.layers()];
        this.values = new GpuBuffer[config.layers()];
        this.refs = new int[config.pages()];
        for (int i = 0; i < config.pages(); i++) freePages.add(i);
        try {
            for (int l = 0; l < config.layers(); l++) {
                keys[l] = pool("kv-keys-" + l);
                values[l] = pool("kv-values-" + l);
            }
            this.pipelines = PipelineSet.compile(device, List.of(GemmF16.KERNELS.pipeline("kv_write",
                    List.of(Access.READ, Access.READ, Access.READ_WRITE, Access.READ_WRITE, Access.READ, Access.READ_WRITE),
                    Set.of(GpuCapabilities.FP32), Set.of())));
            this.layout = ParameterLayout.of(GemmF16.KERNELS, "kv_write");
        } catch (RuntimeException e) {
            for (var b : keys) if (b != null) b.close();
            for (var b : values) if (b != null) b.close();
            throw e;
        }
    }

    private GpuBuffer pool(String label) {
        return pool(config.poolBytes(), label);
    }

    private GpuBuffer pool(long bytes, String label) {
        return device.allocate(new BufferDescriptor(bytes,
                EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE, BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE).withLabel(label));
    }

    /** A cache of {@code config} on {@code device}: its pools are allocated now. */
    public static PagedKvCache create(GpuDevice device, Config config) {
        return new PagedKvCache(Checks.notNull(device, "device"), Checks.notNull(config, "config"));
    }

    /** Its dimensions; {@link Config#pages()} grows with {@link #grow}. */
    public synchronized Config config() { return config; }
    /** Layer {@code layer}'s K pool: {@code pages x [kvHeads][pageSize][headDim]} FP16. A new buffer after {@link #grow}. */
    public synchronized GpuBuffer keys(int layer) { return keys[layerIndex(layer)]; }
    /** Layer {@code layer}'s V pool. A new buffer after {@link #grow}. */
    public synchronized GpuBuffer values(int layer) { return values[layerIndex(layer)]; }

    /** How many times {@link #grow} has replaced the pools: work recorded against older pools is stale. */
    public synchronized long poolGeneration() { return poolGeneration; }

    /**
     * Refuses work recorded against older pools: throws {@link IllegalStateException} unless {@code generation}, the
     * {@link #poolGeneration()} read when the work was recorded, is the current one. A replayer calls it before every
     * replay and re-records when it throws, so a recording is never replayed against a pool that growth replaced.
     */
    public synchronized void requireCurrent(long generation) {
        if (generation != poolGeneration)
            throw new IllegalStateException("recorded against KV pool generation " + generation + ", but the pools have grown since (now "
                    + poolGeneration + "): re-record");
    }

    /**
     * Enlarges every layer's K and V pools to {@code pages} pages (amendment C): each pool is reallocated and its bytes
     * copied, then the old one released, one pool at a time, each copy submitted and awaited before the next pool is
     * allocated. So the extra memory at any moment is one pool, and the copies come after all GPU work submitted before.
     * Call it between steps, with this cache's recorded work submitted. Page indices and sequences don't change; the new
     * pages are free. Throws {@link ComputeException.Code#RESOURCE_EXHAUSTED} if a pool would exceed the device's buffer or
     * storage-binding limit, or an allocation fails; pools already grown stay grown and a later call finishes the rest.
     *
     * @return the time spent, for the caller's pause accounting
     */
    public synchronized java.time.Duration grow(int pages) {
        open();
        if (pages < config.pages()) throw new IllegalArgumentException("pages can only grow: " + pages + " < " + config.pages());
        long started = System.nanoTime();
        if (pages == config.pages()) return java.time.Duration.ZERO;
        var grown = new Config(config.layers(), config.kvHeads(), config.headDim(), config.pageSize(), pages);
        var caps = device.capabilities();
        long limit = Math.min(caps.maxBufferBytes(), caps.maxStorageRange());
        if (grown.poolBytes() > limit)
            throw new ComputeException(ComputeException.Code.RESOURCE_EXHAUSTED,
                    "a pool of " + pages + " pages is " + grown.poolBytes() + " bytes, above the device's limit of " + limit);
        long used = config.poolBytes();
        for (int l = 0; l < config.layers(); l++) {
            keys[l] = regrow(keys[l], used, grown.poolBytes(), "kv-keys-" + l);
            values[l] = regrow(values[l], used, grown.poolBytes(), "kv-values-" + l);
        }
        int before = config.pages();
        refs = java.util.Arrays.copyOf(refs, pages);
        for (int i = before; i < pages; i++) freePages.add(i);
        config = grown;
        poolGeneration++;
        version++;
        return java.time.Duration.ofNanos(System.nanoTime() - started);
    }

    /** One pool, at least {@code bytes}, holding {@code old}'s first {@code used} bytes; {@code old} itself if large enough. */
    private GpuBuffer regrow(GpuBuffer old, long used, long bytes, String label) {
        if (old.descriptor().bytes() >= bytes) return old;   // grown by an earlier, interrupted call
        var fresh = pool(bytes, label);
        try (var e = device.encoder()) {
            try (var src = old.slice(0, used); var dst = fresh.slice(0, used)) {
                e.copy(src, dst);
            }
            try (var submission = device.queue().submit(e)) {
                if (!submission.await(GROW_WAIT))
                    throw new ComputeException(ComputeException.Code.TIMEOUT, "copying a KV pool took over " + GROW_WAIT);
            }
        } catch (RuntimeException failure) {
            fresh.close();
            throw failure;
        }
        old.close();
        return fresh;
    }

    private static final java.time.Duration GROW_WAIT = java.time.Duration.ofSeconds(60);

    /** A new, empty, pinned sequence. */
    public synchronized Sequence newSequence() {
        open();
        var s = new Sequence();
        sequences.put(s, Boolean.TRUE);
        return s;
    }

    /** A new pinned sequence sharing all of {@code s}'s pages and tokens (a prefix to continue). */
    public synchronized Sequence fork(Sequence s) {
        live(s);
        var f = newSequence();
        // only the pages holding written positions: pages admitted past them stay s's (see admit)
        int written = Math.ceilDiv(s.tokens, config.pageSize());
        for (int i = 0; i < written; i++) { int page = s.pages.get(i); refs[page]++; f.pages.add(page); }
        f.tokens = s.tokens;
        return f;
    }

    /** Shortens {@code s} to {@code tokens} (a rejected speculation, say), releasing the pages past them. */
    public synchronized void truncate(Sequence s, int tokens) {
        live(s);
        if (tokens < 0 || tokens > s.tokens) throw new IllegalArgumentException("tokens must be in [0, " + s.tokens + "]: " + tokens);
        int keep = Math.ceilDiv(tokens, config.pageSize());
        if (s.pages.size() > keep && s == tableSequence) tableSequence = null;
        while (s.pages.size() > keep) unref(s.pages.removeLast());
        s.tokens = tokens;
        version++;
    }

    /**
     * Grows {@code s} by {@code tokens}, positions {@code s.tokens() ..} of the next {@link #write}s: pages from the
     * pool, and if its last page is shared and partly filled, a private copy of it in every layer, recorded on
     * {@code encoder}. Throws {@link ComputeException.Code#RESOURCE_EXHAUSTED} if the pool has too few free pages (nothing
     * changes then).
     */
    /**
     * How many free pages {@link #reserve}{@code (encoder, s, tokens)} would take now: new pages for the tokens, plus one
     * when the sequence's partial last page is shared (copied on write). A grower compares the sum over a pass's
     * sequences with {@link Stats#free()} before reserving (Phase 2b, amendment C).
     */
    public synchronized int pagesNeeded(Sequence s, int tokens) {
        live(s);
        if (tokens < 0) throw new IllegalArgumentException("tokens must not be negative: " + tokens);
        int ps = config.pageSize();
        boolean cow = s.tokens % ps != 0 && tokens > 0 && refs[s.pages.get(s.tokens / ps)] > 1;
        return Math.max(0, Math.ceilDiv(Math.addExact(s.tokens, tokens), ps) - s.pages.size()) + (cow ? 1 : 0);
    }

    /**
     * Admission (Phase 2b): gives {@code s} the pages for {@code tokens} more positions, without writing KV or advancing
     * {@link Sequence#tokens()}. Later {@link #reserve}s up to that length take no pages, so a serving layer can promise a
     * request its KV before running it. Throws {@link ComputeException.Code#RESOURCE_EXHAUSTED}, changing nothing, if
     * the pool has too few free pages. Admitted pages are released by {@link #truncate} and {@link Sequence#close()},
     * and are never shared by {@link #fork}.
     */
    public synchronized void admit(Sequence s, int tokens) {
        live(s);
        if (tokens < 0) throw new IllegalArgumentException("tokens must not be negative: " + tokens);
        int want = Math.ceilDiv(Math.addExact(s.tokens, tokens), config.pageSize());
        int need = want - s.pages.size();
        if (need <= 0) return;
        requireFreePages(need);
        while (s.pages.size() < want) {
            int page = freePages.poll();
            refs[page] = 1;
            s.pages.add(page);
        }
        version++;
    }

    public synchronized GpuCommandEncoder reserve(GpuCommandEncoder encoder, Sequence s, int tokens) {
        live(s);
        if (tokens < 0) throw new IllegalArgumentException("tokens must not be negative: " + tokens);
        int ps = config.pageSize();
        // the partly filled page by index: admitted pages may follow it (admit)
        int partial = s.tokens / ps;
        boolean cow = s.tokens % ps != 0 && tokens > 0 && refs[s.pages.get(partial)] > 1;
        int newTokens = Math.addExact(s.tokens, tokens);
        int need = Math.max(0, Math.ceilDiv(newTokens, ps) - s.pages.size()) + (cow ? 1 : 0);
        requireFreePages(need);
        if (cow) detachSharedPages(encoder, s, partial, partial + 1);
        // pages only appended: table() extends tableSequence's table in place (entries already written don't change)
        while (s.pages.size() < Math.ceilDiv(newTokens, ps)) {
            int page = freePages.poll();
            refs[page] = 1;
            s.pages.add(page);
        }
        s.tokens = newTokens;
        version++;
        return encoder;
    }

    private void requireFreePages(int count) {
        if (count > freePages.size())
            throw new ComputeException(ComputeException.Code.RESOURCE_EXHAUSTED,
                    "the KV cache needs " + count + " pages and has " + freePages.size() + " free");
    }

    /** Publish new page mappings only after all copies have been recorded. */
    private void detachSharedPages(GpuCommandEncoder encoder, Sequence s, int first, int end) {
        int shared = 0;
        for (int i = first; i < end; i++) if (refs[s.pages.get(i)] > 1) shared++;
        if (shared == 0) return;
        requireFreePages(shared);
        var available = freePages.iterator();
        long bytes = config.pageBytes();
        for (int i = first; i < end; i++) {
            int old = s.pages.get(i);
            if (refs[old] == 1) continue;
            int fresh = available.next();
            for (int layer = 0; layer < config.layers(); layer++) {
                try (var srcK = keys[layer].slice(old * bytes, bytes); var dstK = keys[layer].slice(fresh * bytes, bytes);
                     var srcV = values[layer].slice(old * bytes, bytes); var dstV = values[layer].slice(fresh * bytes, bytes)) {
                    encoder.copy(srcK, dstK);
                    encoder.copy(srcV, dstV);
                }
            }
        }
        for (int i = first; i < end; i++) {
            int old = s.pages.get(i);
            if (refs[old] == 1) continue;
            int fresh = freePages.removeFirst();
            refs[fresh] = 1;
            s.pages.set(i, fresh);
            unref(old);
        }
        if (s == tableSequence) tableSequence = null;
        version++;
    }

    /**
     * Records layer {@code layer}'s keys {@code k} and values {@code v} for {@code tokens} tokens at positions
     * {@code position ..} of {@code s} (already {@link #reserve reserved}), FP16. {@code headStride} and
     * {@code tokenStride} are the sources' strides in halves (even): {@code tokens * headDim} and {@code headDim} for
     * {@code [kvHeads][tokens][headDim]}, {@code headDim} and {@code kvHeads * headDim} for {@code [tokens][kvHeads][headDim]}.
     * A NaN or an infinity among them fails the submission ({@link ComputeException.Code#KERNEL_ERROR}, codes
     * {@link #NONFINITE_KEY} and {@link #NONFINITE_VALUE}). The check reads the report back, so this encoder can't become
     * a recording: use {@link #write(GpuCommandEncoder, int, Sequence, int, GpuBuffer, GpuBuffer, int, int, int, GpuBuffer)}
     * there.
     */
    public synchronized GpuCommandEncoder write(GpuCommandEncoder encoder, int layer, Sequence s, int position, GpuBuffer k, GpuBuffer v,
            int tokens, int headStride, int tokenStride) {
        return write(encoder, layer, s, position, k, v, tokens, headStride, tokenStride, null, null);
    }

    /** {@link #write} reporting into the next slot of this encoder's error batch, checked when it is submitted. */
    public synchronized GpuCommandEncoder write(GpuCommandEncoder encoder, int layer, Sequence s, int position, GpuBuffer k, GpuBuffer v,
            int tokens, int headStride, int tokenStride, GpuCommandEncoder.ErrorBatch errors) {
        return write(encoder, layer, s, position, k, v, tokens, headStride, tokenStride, Checks.notNull(errors, "errors"), null);
    }

    /**
     * {@link #write} reporting into {@code errors}, a {@link KernelErrors} buffer the caller resets
     * ({@link GpuCommandEncoder#resetErrors}) and checks ({@link GpuCommandEncoder#checkErrors}), possibly in another
     * submission: the form for a recording, whose replays then accumulate their reports there.
     */
    public synchronized GpuCommandEncoder write(GpuCommandEncoder encoder, int layer, Sequence s, int position, GpuBuffer k, GpuBuffer v,
            int tokens, int headStride, int tokenStride, GpuBuffer errors) {
        Checks.notNull(errors, "errors");
        if (errors.bytes() < KernelErrors.BYTES) throw new IllegalArgumentException("an error buffer needs " + KernelErrors.BYTES + " bytes");
        return write(encoder, layer, s, position, k, v, tokens, headStride, tokenStride, null, errors);
    }

    private GpuCommandEncoder write(GpuCommandEncoder encoder, int layer, Sequence s, int position, GpuBuffer k, GpuBuffer v,
            int tokens, int headStride, int tokenStride, GpuCommandEncoder.ErrorBatch batch, GpuBuffer errors) {
        live(s);
        layerIndex(layer);
        if (position < 0 || tokens < 0 || (long) position + tokens > s.tokens)
            throw new IllegalArgumentException("positions " + position + " + " + tokens + " are not reserved (" + s.tokens + " tokens)");
        if (headStride < 0 || tokenStride < 0 || headStride % 2 != 0 || tokenStride % 2 != 0)
            throw new IllegalArgumentException("strides must be even and non-negative: " + headStride + ", " + tokenStride);
        if (tokens == 0) return encoder;
        long last = (long) (config.kvHeads() - 1) * headStride + (long) (tokens - 1) * tokenStride + config.headDim();
        Checks.range(k, 0, last, 2, "k");
        Checks.range(v, 0, last, 2, "v");
        long words = (long) tokens * config.kvHeads() * (config.headDim() / 2);
        var grid = Grid.forThreads(device.capabilities(), words, 256);
        byte[] params = layout.block().u32("kvHeads", config.kvHeads()).u32("headDim", config.headDim()).u32("tokens", tokens)
                .u32("position", position).u32("pageSize", config.pageSize()).u32("headStride", headStride).u32("tokenStride", tokenStride)
                .u32("gridX", grid.gridX()).u32("reservedTokens", s.tokens).bytes();
        detachSharedPages(encoder, s, position / config.pageSize(), Math.ceilDiv(position + tokens, config.pageSize()));
        boolean own = batch == null && errors == null;
        try (var table = table(s);
             var slot = errors != null ? null : batch != null ? batch.next(encoder) : device.allocate(KernelErrors.descriptor().withLabel("kv-write-errors"))) {
            var report = errors != null ? errors : slot;
            if (own) encoder.resetErrors(report);
            encoder.dispatch(pipelines.get(0), Map.of(0, k, 1, v, 2, keys[layer], 3, values[layer], 4, table, 5, report), params, grid.groups(),
                    "kv.write");
            if (own) encoder.checkErrors(report);
        }
        return encoder;
    }

    /**
     * The operands of a KV write that another kernel performs (Phase 3, 2026-12-14: the RoPE + KV-write fold,
     * {@link QuantizedGemm#encodeRopeKv} and {@link RopeKv}): layer {@code layer}'s pools, a retained view of the
     * sequence's page table (closed by {@link #close}), the geometry, and the reservation {@code kv_write}'s guard uses.
     */
    record FusedWrite(GpuBuffer keys, GpuBuffer values, GpuBuffer table, int kvHeads, int headDim, int pageSize, int reservedTokens)
            implements AutoCloseable {
        @Override public void close() { table.close(); }
    }

    /**
     * {@link #write}'s checks and copy-on-write for {@code tokens} tokens at {@code position ..} of {@code s} (reserved),
     * recorded on {@code encoder}, without its dispatch: the caller binds the result in a kernel that stores the keys and
     * values as {@code kv_write} does, records that dispatch next, then closes the result.
     */
    synchronized FusedWrite fusedWrite(GpuCommandEncoder encoder, int layer, Sequence s, int position, int tokens) {
        live(s);
        layerIndex(layer);
        if (position < 0 || tokens <= 0 || (long) position + tokens > s.tokens)
            throw new IllegalArgumentException("positions " + position + " + " + tokens + " are not reserved (" + s.tokens + " tokens)");
        detachSharedPages(encoder, s, position / config.pageSize(), Math.ceilDiv(position + tokens, config.pageSize()));
        return new FusedWrite(keys[layer], values[layer], table(s), config.kvHeads(), config.headDim(), config.pageSize(), s.tokens);
    }

    /**
     * The table of a decode batch (1.11.1): a header of (tokens, page offset) per sequence, then every sequence's
     * pages. It is kept, immutable, while the batch and its sequences' tokens and pages are unchanged, so the layers of
     * a step share it; a retained view, as {@link #table(Sequence)}.
     */
    synchronized GpuBuffer batchTable(List<Sequence> batch) {
        open();
        if (batch.isEmpty()) throw new IllegalArgumentException("the batch is empty");
        for (var s : batch) live(s);
        boolean same = batchTable != null && batchVersion == version && batchSequences.size() == batch.size();
        for (int i = 0; same && i < batch.size(); i++) same = batchSequences.get(i) == batch.get(i);
        if (!same) {
            long words = 2L * batch.size();
            for (var s : batch) words += s.pages.size();
            var next = device.allocate(new BufferDescriptor(Math.max(16, 4 * words), EnumSet.of(BufferUsage.STORAGE, BufferUsage.MAP_WRITE),
                    Placement.SHARED).withLabel("kv-batch-table"));
            try (var mapping = next.map(Access.WRITE)) {
                var w = mapping.bytes().asIntBuffer();
                int offset = 0;
                for (var s : batch) { w.put(s.tokens); w.put(offset); offset += s.pages.size(); }
                for (var s : batch) for (int page : s.pages) w.put(page);
            } catch (RuntimeException | Error failure) {
                next.close();
                throw failure;
            }
            if (batchTable != null) batchTable.close();
            batchTable = next;
            batchSequences = List.copyOf(batch);
            batchVersion = version;
        }
        return batchTable.slice(0, batchTable.bytes());
    }

    /**
     * A retained view of the sequence's page table. Entries, once written, never change in a buffer: when pages are only
     * appended (decode), the new entries are written in place after the old ones, so a recorded binding still reads the
     * pages it was recorded with (it reads only as many as its token count covers), and steady-state decode allocates
     * nothing (Phase 2b). A changed entry (a copy-on-write detach, a truncation) or another sequence gets a new buffer,
     * sized for the pool's pages so later appends fit.
     */
    synchronized GpuBuffer table(Sequence s) {
        live(s);
        if (s == tableSequence && appendable(s)) {
            if (tablePages.length != s.pages.size()) {
                try (var mapping = pageTable.map(Access.WRITE)) {
                    var words = mapping.bytes().asIntBuffer();
                    for (int page : s.pages) words.put(page);   // the same values for the entries already there
                }
                tablePages = s.pages.stream().mapToInt(Integer::intValue).toArray();
            }
        } else {
            long bytes = Math.max(16, 4L * Math.max(s.pages.size(), config.pages()));
            var next = device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.MAP_WRITE),
                    Placement.SHARED).withLabel("kv-page-table"));
            try (var mapping = next.map(Access.WRITE)) {
                var words = mapping.bytes().asIntBuffer();
                for (int page : s.pages) words.put(page);
            } catch (RuntimeException | Error failure) {
                next.close();
                throw failure;
            }
            if (pageTable != null) pageTable.close();
            pageTable = next;
            tableSequence = s;
            tablePages = s.pages.stream().mapToInt(Integer::intValue).toArray();
        }
        return pageTable.slice(0, pageTable.bytes());
    }

    /** Whether tableSequence's table can take s's pages in place: its entries are a prefix of them, and they fit. */
    private boolean appendable(Sequence s) {
        if (pageTable == null || pageTable.bytes() < 4L * s.pages.size() || tablePages.length > s.pages.size()) return false;
        for (int i = 0; i < tablePages.length; i++) if (tablePages[i] != s.pages.get(i)) return false;
        return true;
    }

    /** The pool's state now (no GPU sync). */
    public synchronized Stats stats() {
        boolean[] pinned = new boolean[config.pages()];
        for (var s : sequences.keySet()) if (s.pinned) for (int page : s.pages) pinned[page] = true;
        int free = 0, pin = 0, evict = 0, shared = 0;
        for (int i = 0; i < config.pages(); i++) {
            if (refs[i] == 0) { free++; continue; }
            if (pinned[i]) pin++; else evict++;
            if (refs[i] > 1) shared++;
        }
        return new Stats(config.pages(), free, pin, evict, shared, sequences.size());
    }

    private int layerIndex(int layer) {
        if (layer < 0 || layer >= config.layers()) throw new IndexOutOfBoundsException("layer " + layer + " of " + config.layers());
        return layer;
    }

    private void unref(int page) {
        if (--refs[page] == 0) freePages.add(page);
    }

    private void open() { if (closed) throw new IllegalStateException("closed"); }

    private void live(Sequence s) {
        open();
        Checks.notNull(s, "sequence");
        if (s.cache() != this) throw new IllegalArgumentException("the sequence belongs to another cache");
        if (s.closed) throw new IllegalStateException("the sequence is closed");
    }

    /** Releases the pools; its sequences become unusable. */
    @Override public synchronized void close() {
        if (closed) return;
        closed = true;
        try { pipelines.close(); } finally {
            if (pageTable != null) pageTable.close();
            if (batchTable != null) batchTable.close();
            for (var b : keys) b.close();
            for (var b : values) b.close();
        }
    }
}
