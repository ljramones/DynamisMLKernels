package org.dynamisengine.nn.gpu.primitives;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import org.dynamisengine.gpu.api.compute.BufferDescriptor;
import org.dynamisengine.gpu.api.compute.BufferUsage;
import org.dynamisengine.gpu.api.compute.GpuBuffer;
import org.dynamisengine.gpu.api.compute.GpuDevice;
import org.dynamisengine.gpu.api.compute.Placement;
import org.dynamisengine.gpu.api.compute.PipelineDescriptor;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Epilogue;
import org.dynamisengine.nn.gpu.primitives.GemmF16.Shape;
import org.dynamisengine.nn.gpu.primitives.QuantizedMatrix.Format;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Phase 3, eager pipelines: each {@code prepare} creates the pipeline its encode dispatches, so encoding the same call
 * afterwards creates none. Counted: every {@link GpuDevice#pipeline} through the device. The encodes are recorded and
 * never submitted (no GPU work), at the 8B engine's single-row decode shapes.
 */
@EnabledIfSystemProperty(named = "compute.metal.required", matches = "true")
class MetalEagerPipelinesTest {
    private GpuDevice real, device;
    private final List<String> created = new ArrayList<>();
    private final List<GpuBuffer> buffers = new ArrayList<>();

    @BeforeEach void open() {
        real = new org.dynamisengine.gpu.metal.MetalProvider().adapters().getFirst().open();
        device = (GpuDevice) Proxy.newProxyInstance(GpuDevice.class.getClassLoader(), new Class<?>[] {GpuDevice.class}, (proxy, method, args) -> {
            if (method.getName().equals("pipeline") && args != null && args.length == 1 && args[0] instanceof PipelineDescriptor d)
                created.add(d.entryPoint() + d.specialization());
            try {
                return method.invoke(real, args);
            } catch (InvocationTargetException e) {
                throw e.getCause();
            }
        });
    }

    @AfterEach void close() {
        for (var b : buffers.reversed()) b.close();
        real.close();
    }

    private GpuBuffer buffer(long bytes) {
        var b = device.allocate(new BufferDescriptor(bytes, EnumSet.of(BufferUsage.STORAGE), Placement.PRIVATE));
        buffers.add(b);
        return b;
    }

    private record Call(QuantizedMatrix w, Epilogue epilogue) {}

    @Test void quantizedGemmPreparesWhatEncodeDispatches() {
        var calls = List.of(
                new Call(new QuantizedMatrix(Format.Q4K, 256, 4096, 4096), Epilogue.NONE),                 // q: the one-row entry
                new Call(new QuantizedMatrix(Format.Q4K, 256, 4096, 4096), Epilogue.NONE.withResidual()),  // o, with the residual
                new Call(new QuantizedMatrix(Format.Q4K, 256, 6144, 4096), Epilogue.NONE),                 // stacked q|k|v
                new Call(new QuantizedMatrix(Format.Q4K, 256, 1024, 4096), Epilogue.NONE),                 // k: packed K/V
                new Call(new QuantizedMatrix(Format.Q6K, 256, 1024, 4096), Epilogue.NONE),                 // a Q6_K v
                new Call(new QuantizedMatrix(Format.Q4K, 256, 4096, 14336), Epilogue.NONE.withResidual()), // down: packed down
                new Call(new QuantizedMatrix(Format.Q6K, 256, 4096, 14336), Epilogue.NONE.withResidual()),
                new Call(new QuantizedMatrix(Format.Q4K, 256, 14336, 4096),
                        Epilogue.NONE.withActivation(Epilogue.Activation.SILU).withGate()));                // gate apart: the generic SKINNY
        try (var gemm = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16)) {
            var a = buffer(2L * 14336);
            var c = buffer(2L * 14336);
            var r = buffer(2L * 14336);
            var g = buffer(2L * 14336);
            for (var call : calls) {
                var w = call.w();
                var packed = buffer(w.bytes());
                var s = Shape.ofTransposedB(1, w.rows(), w.cols(), 1, 0);
                GpuBuffer residual = call.epilogue().residual() ? r : null, gate = call.epilogue().gated() ? g : null;
                int before = created.size();
                gemm.prepare(a, w, packed, c, s, call.epilogue(), residual);
                var prepared = List.copyOf(created.subList(before, created.size()));
                try (var e = device.encoder()) {
                    gemm.encode(e, a, w, packed, c, s, call.epilogue(), null, gate, residual);
                }
                assertEquals(before + prepared.size(), created.size(), w + " " + call.epilogue() + ": encode after prepare created "
                        + created.subList(before + prepared.size(), created.size()));
                gemm.prepare(a, w, packed, c, s, call.epilogue(), residual);
                assertEquals(before + prepared.size(), created.size(), "a second prepare creates nothing");
            }
            if (gemm.supportsFusedQ4kUpGate()) {
                var up = QuantizedGemm.FUSED_FFN_WEIGHTS;
                var upPacked = buffer(up.bytes());
                var gatePacked = buffer(up.bytes());
                int before = created.size();
                assertTrue(gemm.prepareFusedQ4kUpGate());
                assertEquals(before + 1, created.size(), "the fused up/gate pipeline");
                try (var e = device.encoder()) {
                    gemm.encodeFusedQ4kUpGate(e, a, up, upPacked, up, gatePacked, c);
                }
                assertEquals(before + 1, created.size(), "encodeFusedQ4kUpGate after prepare created " + created.subList(before + 1, created.size()));
            }
            System.out.println("eager pipelines, QuantizedGemm: " + created);
        }
    }

    @Test void ropeKvPreparesWhatEncodeDispatches() {
        int headDim = 128, kvHeads = 8, page = 64;
        try (var gemm = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16);
             var cache = PagedKvCache.create(device, new PagedKvCache.Config(1, kvHeads, headDim, page, 2));
             var seq = cache.newSequence()) {
            var table = RopeKvConformance.table(256, headDim);
            var positions = buffer(4L * 16);
            var tableBuffer = buffer(4L * table.positions() * table.rotaryDim());
            var queries = buffer(2L * 4096);
            var a = buffer(2L * 4096);
            var target = new RopeKv.Target(positions, table, tableBuffer, Rope.Layout.INTERLEAVED, queries, cache, 0, seq, 0);
            record Fold(QuantizedMatrix w, RopeKv.Rows rows) {}
            var folds = List.of(
                    new Fold(new QuantizedMatrix(Format.Q4K, 256, 6144, 4096), new RopeKv.Rows(4096, 1024, 1024)),
                    new Fold(new QuantizedMatrix(Format.Q4K, 256, 4096, 4096), new RopeKv.Rows(4096, 0, 0)),
                    new Fold(new QuantizedMatrix(Format.Q4K, 256, 1024, 4096), new RopeKv.Rows(0, 1024, 0)),
                    new Fold(new QuantizedMatrix(Format.Q6K, 256, 1024, 4096), new RopeKv.Rows(0, 0, 1024)));
            for (var f : folds) {
                var packed = buffer(f.w().bytes());
                if (!gemm.supportsRopeKv(a, f.w(), packed, f.rows(), target)) {
                    int before = created.size();
                    assertFalse(gemm.prepareRopeKv(a, f.w(), packed, f.rows(), target));
                    assertEquals(before, created.size(), "a refused fold creates nothing");
                    continue;
                }
                int before = created.size();
                assertTrue(gemm.prepareRopeKv(a, f.w(), packed, f.rows(), target));
                int prepared = created.size();
                // one pipeline, or none where an earlier call's route shares it (q alone and the stacked q|k|v: gemm_rope_kv1_q4k_h)
                assertTrue(prepared - before <= 1, f + ": at most one pipeline: " + created.subList(before, prepared));
                try (var e = device.encoder()) {
                    cache.reserve(e, seq, 1);
                    gemm.encodeRopeKv(e, a, f.w(), packed, f.rows(), target, null);
                }
                cache.truncate(seq, 0);
                assertEquals(prepared, created.size(), f + ": encodeRopeKv after prepare created " + created.subList(prepared, created.size()));
            }
            System.out.println("eager pipelines, the fold: " + created);
        }
    }

    @Test void packedQkvPreparesWhatEncodeDispatches() {
        try (var gemm = QuantizedGemm.createForFixedDispatches(device, GemmF16.Input.FP16, Precision.FP16)) {
            if (!gemm.supportsPackedQkv()) return;
            var q = QuantizedGemm.QKV_Q;
            var k = QuantizedGemm.QKV_K;
            for (var v : List.of(QuantizedGemm.QKV_K, new QuantizedMatrix(Format.Q6K, 256, 1024, 4096))) {
                var a = buffer(2L * 4096);
                var qp = buffer(q.bytes());
                var kp = buffer(k.bytes());
                var vp = buffer(v.bytes());
                var out = buffer(2L * 6144);
                var normWeights = buffer(4L * 4096);
                int before = created.size();
                gemm.preparePackedQkv(q, k, v);
                gemm.preparePackedQkvNorm(q, k, v);
                assertEquals(before + 2, created.size(), v + ": the q|k|v kernel and its norm prologue");
                try (var e = device.encoder()) {
                    gemm.encodePackedQkv(e, a, q, qp, k, kp, v, vp, out);
                    gemm.encodePackedQkvNorm(e, a, normWeights, 1e-5f, q, qp, k, kp, v, vp, out);
                }
                assertEquals(before + 2, created.size(), v + ": encode after prepare created " + created.subList(before + 2, created.size()));
            }
        }
    }

    /** Every key count's plan, at one row and at 2-16 rows, takes only prepared pipelines. */
    @Test void decodeAttentionPreparesEveryPlanVariant() {
        try (var attention = DecodeAttention.create(device)) {
            assertTrue(attention.supported(), "C2.4 on native Metal");
            int[] keyCounts = {16, 31, 32, 33, 1023, 1024, 1025, 2047, 2048, 2049, 2050, 4095, 4096, 4097, 4098, 4224, 8192, 16384,
                    32768, 32769, 32896, 131072};
            for (int queries : new int[] {1, 16}) {
                attention.prepare(128, queries);
                int prepared = created.size();
                for (int keys : keyCounts) {
                    for (int rows = 1; rows <= queries; rows++) {
                        for (var s : DecodeAttention.plan(keys, rows, 0, DecodeAttention.rowsPerGroup(128, keys, rows)))
                            attention.metalStream(128, s.nsg(), s.rowsPerGroup());
                    }
                }
                attention.metalReduce(128);
                assertEquals(prepared, created.size(), queries + " rows: the plan took a pipeline prepare didn't create: "
                        + created.subList(prepared, created.size()));
            }
            System.out.println("eager pipelines, C2.4: " + created);
        }
    }
}
