package org.dynamisengine.nn.gpu.primitives;

import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.ComputeException;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuSubmission;
import org.dynamisengine.gpu.api.compute.Placement;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/**
 * The sampler's ring reuses a slot only once DynamisGPU has retired the submission that last used it (the sampler race,
 * phase3/sampler-race-2026-12-14.md, T1). The slot's fence passing is not enough: DynamisGPU retires a submission when
 * the backend reports its command buffer complete, after the fence signal is visible, and until then refuses to map the
 * slot's draws buffer ("Buffer has recorded/in-flight GPU work"). {@link HeldRetirementDevice} holds that window open:
 * deterministic, no GPU, no timing.
 */
class SamplerRetirementTest {
    static final int VOCAB = 1000;
    static final Sampler.Shape SHAPE = Sampler.Shape.of(1, VOCAB);
    static final List<Sampler.Draw> DRAW = List.of(new Sampler.Draw(Sampler.Settings.greedy(), 7));

    final HeldRetirementDevice.Driver driver = new HeldRetirementDevice.Driver();
    final List<GpuSubmission> submissions = new ArrayList<>();
    GpuDevice device;

    @BeforeEach void open() { device = HeldRetirementDevice.open(driver); }

    @AfterEach void close() {
        retire();
        device.close();
    }

    /** Every held submission completes, and DynamisGPU retires it. */
    void retire() {
        driver.retireAll();
        for (var s : submissions) s.close();
        submissions.clear();
    }

    GpuBuffer buffer(long bytes) {
        return device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE, BufferUsage.TRANSFER_SOURCE,
                BufferUsage.TRANSFER_DESTINATION), Placement.PRIVATE));
    }

    /** Encodes one draw and submits it. */
    GpuSubmission draw(Sampler sampler, GpuBuffer logits, GpuBuffer tokens) {
        var e = device.encoder();
        try {
            sampler.encode(e, logits, tokens, SHAPE, DRAW);
        } catch (RuntimeException | Error failure) {
            e.close();
            throw failure;
        }
        var s = device.queue().submit(e);
        submissions.add(s);
        return s;
    }

    @Test void aSlotPastItsFenceIsNotReusedBeforeTheRuntimeRetiresItsSubmission() {
        try (var sampler = Sampler.create(device); var logits = buffer(4L * VOCAB); var tokens = buffer(16)) {
            driver.hold = true;
            var first = draw(sampler, logits, tokens);
            assertEquals(1, driver.signals, "the first draw's fence signal landed when it was submitted");
            assertEquals(GpuSubmission.Status.PENDING, first.status(), "and DynamisGPU has not retired it");
            assertEquals(1, sampler.ringStats().slots());
            // Before the fix the ring takes slot 0 here (its fence has passed) and its draws map throws INVALID_ARGUMENT,
            // "Buffer has recorded/in-flight GPU work or an active mapping".
            assertDoesNotThrow(() -> draw(sampler, logits, tokens), "a draw while the first is past its fence but not retired");
            var stats = sampler.ringStats();
            assertEquals(2, stats.slots(), "the unretired slot was not reused: a second slot");
            assertEquals(0, stats.fallbacks());
            assertEquals(1, stats.skipped(), "one slot passed over: past its fence, not yet retired");
            assertEquals(driver.maps, driver.unmaps, "no mapping left open");
            retire();
        }
    }

    @Test void heldSubmissionsFillTheRingThenTheFallbackAndRetiredSlotsAreReused() {
        try (var sampler = Sampler.create(device); var logits = buffer(4L * VOCAB); var tokens = buffer(16)) {
            driver.hold = true;
            for (int i = 0; i < Sampler.RING_SLOTS; i++) {
                int slots = i;
                assertDoesNotThrow(() -> draw(sampler, logits, tokens), "a draw with " + slots + " slots past their fences, unretired");
                assertEquals(i + 1, sampler.ringStats().slots(), "each held slot is passed over: a new slot");
                assertEquals(0, sampler.ringStats().fallbacks());
                assertEquals((long) i * (i + 1) / 2, sampler.ringStats().skipped(), "draw " + i + " passes over the " + i + " held slots");
            }
            assertEquals(Sampler.RING_SLOTS, driver.heldSubmissions());
            // every slot past its fence and unretired: the draw takes buffers of its own (the fallback), no exception
            assertDoesNotThrow(() -> draw(sampler, logits, tokens));
            var full = sampler.ringStats();
            assertEquals(Sampler.RING_SLOTS, full.slots());
            assertEquals(1, full.fallbacks(), "a full ring of unretired slots falls back");
            long n = Sampler.RING_SLOTS;
            assertEquals(n * (n - 1) / 2 + n, full.skipped(), "the fallback draw passed over every slot");
            retire();
            // retired: decode's pattern (one draw at a time, each retired) reuses the slots and allocates nothing
            for (int step = 0; step < 3; step++) {
                draw(sampler, logits, tokens);
                retire();
            }
            var after = sampler.ringStats();
            assertEquals(full.slots(), after.slots());
            assertEquals(full.allocations(), after.allocations(), "retired slots are reused: no allocation");
            assertEquals(full.fallbacks(), after.fallbacks(), "no fallback once retired");
            assertEquals(full.skipped(), after.skipped(), "nothing passed over once retired");
            assertEquals(driver.maps, driver.unmaps, "no mapping left open");
        }
    }

    /**
     * Guards fail closed: only DynamisGPU's unretired refusal ({@link Sampler#UNRETIRED}) reads as "not yet released". Any
     * other failure of the probe's map propagates, as an INVALID_ARGUMENT with another message or another code, and
     * the slot is neither skipped nor lost.
     */
    @Test void anyOtherMapFailurePropagates() {
        try (var sampler = Sampler.create(device); var logits = buffer(4L * VOCAB); var tokens = buffer(16)) {
            draw(sampler, logits, tokens);
            retire();
            var before = sampler.ringStats();
            for (var injected : List.of(new ComputeException(ComputeException.Code.INVALID_ARGUMENT, "injected: not the unretired refusal"),
                    new ComputeException(ComputeException.Code.NATIVE_ERROR, "injected native failure"))) {
                driver.failNextMap = injected;
                var thrown = assertThrows(ComputeException.class, () -> draw(sampler, logits, tokens));
                assertSame(injected, thrown, "the probe's other failure propagates unchanged");
                var stats = sampler.ringStats();
                assertEquals(before.skipped(), stats.skipped(), "not read as unretired");
                assertEquals(before.slots(), stats.slots());
                assertEquals(before.fallbacks(), stats.fallbacks());
            }
            // the slot is still usable: the next draw takes it
            assertDoesNotThrow(() -> draw(sampler, logits, tokens));
            retire();
            assertEquals(before.slots(), sampler.ringStats().slots());
            assertEquals(before.allocations(), sampler.ringStats().allocations());
            assertEquals(driver.maps, driver.unmaps, "no mapping left open");
        }
    }
}
