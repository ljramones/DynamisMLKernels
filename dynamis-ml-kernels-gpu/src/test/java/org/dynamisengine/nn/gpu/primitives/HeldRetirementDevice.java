package org.dynamisengine.nn.gpu.primitives;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.dynamisengine.gpu.api.compute.Access;
import org.dynamisengine.gpu.api.compute.Backend;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.ComputeException;
import org.dynamisengine.gpu.api.compute.Dimensions;
import org.dynamisengine.gpu.api.compute.GpuAdapter;
import org.dynamisengine.gpu.api.compute.GpuCapabilities;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.GpuReadback;
import org.dynamisengine.gpu.api.compute.GpuSubmission;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.dynamisengine.gpu.api.compute.spi.ComputeDevice;
import org.dynamisengine.gpu.api.compute.spi.ComputeDriver;

/**
 * A DynamisGPU device (the real {@link ComputeDevice} over a fake driver) whose submissions signal their fences when
 * they are submitted but report completion only when the test says so. That is Metal's order (MTLSharedEvent's
 * signaledValue, then MTLCommandBufferStatusCompleted) with the window between the two held open, so a test meets a
 * sampler slot whose fence has passed while DynamisGPU hasn't retired its submission, deterministically and without a
 * GPU (the sampler race, phase3/sampler-race-2026-12-14.md).
 * <p>
 * The adapter reports {@link Backend#METAL} so the sampler's kernels resolve; pipelines compile to nothing and dispatches
 * do nothing, so no token is computed here, only the buffers' reuse is checked. Uploads, fills, copies and downloads run
 * on heap buffers, so DynamisGPU's own work (its feature probe) completes.
 */
final class HeldRetirementDevice {
    private HeldRetirementDevice() { }

    static GpuDevice open(Driver driver) {
        return new ComputeDevice(new GpuAdapter() {
            @Override public Backend backend() { return Backend.METAL; }
            @Override public String id() { return "held-retirement:0"; }
            @Override public String name() { return "Held-retirement fake (fences signal at submit, completion on demand)"; }
            @Override public GpuCapabilities capabilities() {
                return new GpuCapabilities(1L << 30, 1L << 30, 16, 31, 4096, new Dimensions(1024, 1024, 1024), 1024,
                        new Dimensions(65535, 65535, 65535), Set.of(GpuCapabilities.FP32, GpuCapabilities.INT32, GpuCapabilities.BOOL),
                        Set.of(), false, 32, 32, 32768);
            }
            @Override public GpuDevice open() { return new ComputeDevice(this, driver); }
        }, driver);
    }

    static final class Driver implements ComputeDriver {
        /** While set, new submissions are held: their fence signals land at once, their completion waits for {@link #retireAll}. */
        boolean hold;
        /** Fence signals applied; host maps and unmaps (DynamisGPU's map, and its mapping's close). */
        int signals, maps, unmaps;
        /** If set, the next host map fails with it. */
        RuntimeException failNextMap;
        private final List<Job> held = new ArrayList<>();

        /** Lets every held submission complete: DynamisGPU retires them at its next poll. */
        void retireAll() {
            hold = false;
            held.clear();
        }

        int heldSubmissions() { return held.size(); }

        private static ByteBuffer region(Region r) {
            return ((ByteBuffer) r.allocation()).slice(Math.toIntExact(r.offset()), Math.toIntExact(r.bytes())).order(ByteOrder.LITTLE_ENDIAN);
        }

        @Override public Object allocate(BufferDescriptor d) { return ByteBuffer.allocate(Math.toIntExact(d.bytes())).order(ByteOrder.LITTLE_ENDIAN); }
        @Override public void releaseBuffer(Object b) { }
        @Override public ByteBuffer map(Object b, long offset, long bytes, Access a) {
            if (failNextMap != null) {
                var failure = failNextMap;
                failNextMap = null;
                throw failure;
            }
            maps++;
            return region(new Region(b, offset, bytes));
        }
        @Override public void unmap(Object b, Access a) { unmaps++; }
        @Override public Object pipeline(PipelineDescriptor d) { return d; }
        @Override public void releasePipeline(Object p) { }

        @Override public Object fence() { return new long[1]; }
        @Override public long fenceValue(Object fence) { return ((long[]) fence)[0]; }
        @Override public void signalFence(Object fence, long value) { ((long[]) fence)[0] = value; }
        @Override public boolean awaitFence(Object fence, long value, long nanos) { return ((long[]) fence)[0] >= value; }

        @Override public Job submit(List<Command> commands) { return submitOperations(0, commands, false, List.of(), List.of()); }

        /** Runs the transfers now and signals the fences; the job completes at once unless {@link #hold} is set. */
        @Override public Job submitOperations(int queue, List<? extends Operation> operations, boolean profile, List<FenceOp> waits,
                List<FenceOp> signals) {
            if (queue != 0) throw new ComputeException(ComputeException.Code.UNSUPPORTED, "one queue");
            for (var w : waits)
                if (((long[]) w.fence())[0] < w.value()) throw new IllegalStateException("the fake can't defer a submission's fence wait");
            Map<GpuReadback, byte[]> reads = new LinkedHashMap<>();
            for (var op : operations) {
                switch (op) {
                    case Upload u -> region(u.destination()).put(u.data());
                    case Fill f -> { var b = region(f.destination()); while (b.hasRemaining()) b.putInt(f.pattern()); }
                    case Copy c -> region(c.destination()).put(region(c.source()));
                    case Download d -> { byte[] out = new byte[Math.toIntExact(d.source().bytes())]; region(d.source()).get(out); reads.put(d.result(), out); }
                    case Dispatch d -> { }
                    default -> throw new ComputeException(ComputeException.Code.UNSUPPORTED, "no images: " + op);
                }
            }
            for (var s : signals) { var f = (long[]) s.fence(); f[0] = Math.max(f[0], s.value()); this.signals++; }
            var job = new Job() {
                boolean done;
                @Override public GpuSubmission.Status poll() {
                    if (held.contains(this)) return GpuSubmission.Status.PENDING;
                    if (!done) { done = true; reads.forEach(GpuReadback::complete); }
                    return GpuSubmission.Status.COMPLETE;
                }
                @Override public void close() { }
            };
            if (hold) held.add(job);
            return job;
        }

        @Override public void close() { }
    }
}
