// The quantized skinny GEMM (1.9.0), the decode step with quantized weights: C = epilogue(alpha A W^T + beta C), A
// (m x k, m <= 16) FP16 or BF16 activations, W a packed QuantizedMatrix (n x k). Built per input and output type by
// gemm_q_skinny[_bf16][_h].slang; specialized per format, block size and rows (QROWS: 1, 4 or 16, the most rows of A
// it computes, so a decode step holds one row of accumulators, not sixteen).
//
// The order is fixed (contract v2 C2.1; QuantizedGemm.reference with SKINNY): the units of a row of W (blocks; 32
// elements of a K format) go to 16 accumulators (unit u to accumulator u % 16); each accumulator takes its units in
// order, each unit's s = sum a q in order of k, and adds its term (gemm_q_common.slang); then the accumulators combine
// in a fixed tree (accumulator a takes a + w, w = 8, 4, 2, 1).
// The thread mapping is not part of the order: QTPC threads serve one column set, thread t holding accumulators t and,
// with QTPC = 8, t + 8 (combined first, which is the tree's stride-8 step). A group of 256 threads computes
// 256 / QTPC * 2 columns, each thread 2 columns, so one read of A serves both.
#include "gemm_q_common.slang"

[vk::constant_id(3)] const uint QROWS = 16;
// Threads per column set: 16 (one accumulator each) or 8 (two each). Result-preserving; chosen by speed.
[vk::constant_id(4)] const uint QTPC = 16;

static const uint THREADS = 256;
static const uint MAXM = 16;
static const uint CPT = 2;
static const uint ACCUMULATORS = 16;

groupshared float red[CPT][THREADS];

[shader("compute")]
[numthreads(256, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint lid = local.x;
    GemmProblem pr = gemmBatchProblem(group.z);
    uint m = min(p.m, QROWS), lane = lid % QTPC;
    uint col0 = group.x * (THREADS / QTPC * CPT) + lid / QTPC * CPT;
    // acc holds accumulator `lane`, acc8 (QTPC = 8 only) accumulator lane + 8: separate arrays, never indexed at run time
    float acc[MAXM][CPT], acc8[MAXM][CPT];
    [ForceUnroll]
    for (uint i = 0; i < MAXM; i++)
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++)
        {
            acc[i][cc] = 0.0f;
            acc8[i][cc] = 0.0f;
        }

    if (col0 < p.n)
    {
        uint units = p.k / QUNIT;
        uint rows[CPT];
        [ForceUnroll] for (uint cc = 0; cc < CPT; cc++) rows[cc] = min(col0 + cc, p.n - 1);
        for (uint bl = lane; bl < units; bl += QTPC)
        {
            bool high = (bl % ACCUMULATORS) >= QTPC;   // accumulator lane + 8 (QTPC = 8 only)
            float2 sc[CPT];
            [ForceUnroll]
            for (uint cc = 0; cc < CPT; cc++) sc[cc] = unitScale(rows[cc], bl);
            // s over the unit (Q6K: its first 16 elements, s2 the second 16)
            float s[MAXM][CPT], s2[MAXM][CPT], sumA[MAXM];
            [ForceUnroll]
            for (uint i = 0; i < MAXM; i++) { sumA[i] = 0.0f; [ForceUnroll] for (uint cc = 0; cc < CPT; cc++) { s[i][cc] = 0.0f; s2[i][cc] = 0.0f; } }
            for (uint c8 = 0; c8 < QUNIT; c8 += 8)
            {
                uint q0 = bl * QUNIT + c8;
                bool second = QFORMAT == QF_Q6K && c8 >= 16;
                // this run's codes for both columns, decoded once for every row of A
                float q[CPT][8];
                [ForceUnroll]
                for (uint cc = 0; cc < CPT; cc++) load8Codes(rows[cc], q0, q[cc]);
                [ForceUnroll]
                for (uint i = 0; i < MAXM; i++)
                {
                    if (i >= m) break;
                    float av[8];
                    load8A(pr.baseA + i * p.lda + q0, av);
                    [ForceUnroll]
                    for (uint t = 0; t < 8; t++)
                    {
                        if (QMIN) sumA[i] = sumA[i] + av[t];
                        [ForceUnroll]
                        for (uint cc = 0; cc < CPT; cc++)
                        {
                            if (second) s2[i][cc] = fma(av[t], q[cc][t], s2[i][cc]);
                            else s[i][cc] = fma(av[t], q[cc][t], s[i][cc]);
                        }
                    }
                }
            }
            [ForceUnroll]
            for (uint i = 0; i < MAXM; i++)
            {
                if (i >= m) break;
                [ForceUnroll]
                for (uint cc = 0; cc < CPT; cc++)
                {
                    if (high) acc8[i][cc] = addTerms(acc8[i][cc], s[i][cc], s2[i][cc], sumA[i], sc[cc]);
                    else acc[i][cc] = addTerms(acc[i][cc], s[i][cc], s2[i][cc], sumA[i], sc[cc]);
                }
            }
        }
    }

    for (uint i = 0; i < m; i++)
    {
        // The tree's stride-8 step: within the thread when QTPC = 8, else across threads below
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++) red[cc][lid] = QTPC == 8 ? acc[i][cc] + acc8[i][cc] : acc[i][cc];
        for (uint w = QTPC / 2; w > 0; w /= 2)
        {
            GroupMemoryBarrierWithGroupSync();
            if (lane < w)
            {
                [ForceUnroll]
                for (uint cc = 0; cc < CPT; cc++) red[cc][lid] = red[cc][lid] + red[cc][lid + w];
            }
        }
        GroupMemoryBarrierWithGroupSync();
        if (lane == 0)
        {
            [ForceUnroll]
            for (uint cc = 0; cc < CPT; cc++)
                if (col0 + cc < p.n) gemmStore(pr, i, col0 + cc, red[cc][lid]);
        }
        GroupMemoryBarrierWithGroupSync();
    }
}
