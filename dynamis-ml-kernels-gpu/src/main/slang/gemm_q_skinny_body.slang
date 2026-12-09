// The quantized skinny GEMM (1.9.0), the decode step with quantized weights: C = epilogue(alpha A W^T + beta C), A
// (m x k, m <= 16) FP16 or BF16 activations, W a packed QuantizedMatrix (n x k). Built per input and output type by
// gemm_q_skinny[_bf16][_h].slang; specialized per format, block size and rows (QROWS: 1, 4 or 16, the most rows of A
// it computes, so a decode step holds one row of accumulators, not sixteen).
//
// The order is fixed (contract v2 C2.1; QuantizedGemm.reference with SKINNY): the units of a row of W (blocks; 32
// elements of a K format) go to 16 accumulators (unit u to accumulator u % 16); each accumulator takes its units in
// order, each unit's s = sum a q in order of k, and adds its term (gemm_q_common.slang); then the accumulators combine
// in a fixed tree (accumulator a takes a + w, w = 8, 4, 2, 1).
// The thread mapping is not part of the order: QTPC threads serve one column set, each thread 2 columns, so one read
// of A serves both; a group of 256 threads computes 256 / QTPC * 2 columns.
// - QTPC = 16: thread t holds accumulator t.
// - QTPC = 8: thread t holds accumulators t and t + 8, added first (the tree's stride-8 step).
// - QTPC = 32 (paired; needs 32-wide subgroups): thread t < 16 holds accumulator t. Threads t and t + 16 compute the
//   terms of units b + t and b + t + 16 of each step of 32 units, and thread t adds both in unit order, taking
//   t + 16's term by a subgroup shuffle. The loads are those of 0.1.x's 32-lane kernel.
//   QPIPE = 1 software-pipelines it: step j's terms are shuffled at the start of step j + 1 and thread t adds them
//   at its end (the same additions in the same order), so the shuffle's latency overlaps step j + 1's loads.
#include "gemm_q_common.slang"

[vk::constant_id(3)] const uint QROWS = 16;
// Threads per column set: 16, 8 or 32 (paired). Result-preserving; chosen by speed.
[vk::constant_id(4)] const uint QTPC = 16;
// QTPC = 32 only: 1 pipelines the shuffle a step behind the loads. Result-preserving; chosen by speed.
[vk::constant_id(5)] const uint QPIPE = 0;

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
    // QTPC = 32 adds a unit's terms in thread lane < 16; else every thread holds its accumulators
    uint holders = QTPC == 32 ? 16 : QTPC;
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

    // QPIPE: each thread's terms of the previous step (prev*), thread t + 16's received at this step's start (other*),
    // and whether thread t adds its own (prevValid) and t + 16's (prevHigh)
    bool pipelined = QTPC == 32 && QPIPE != 0;
    float prev0[MAXM][CPT], prev1[MAXM][CPT], other0[MAXM][CPT], other1[MAXM][CPT];
    bool prevValid = false, prevHigh = false;
    if (col0 < p.n)
    {
        uint units = p.k / QUNIT;
        uint rows[CPT];
        [ForceUnroll] for (uint cc = 0; cc < CPT; cc++) rows[cc] = min(col0 + cc, p.n - 1);
        // Every thread of a column set takes each step together (QTPC = 32 shuffles); a unit past the end is computed
        // from the last unit and never added
        for (uint b0 = 0; b0 < units; b0 += QTPC)
        {
            uint bl = b0 + lane;
            bool valid = bl < units, high = (bl % ACCUMULATORS) >= QTPC;   // high: accumulator lane + 8 (QTPC = 8 only)
            bl = min(bl, units - 1);
            if (pipelined && b0 > 0)
            {
                [ForceUnroll]
                for (uint i = 0; i < MAXM; i++)
                {
                    if (i >= m) break;
                    [ForceUnroll]
                    for (uint cc = 0; cc < CPT; cc++)
                    {
                        other0[i][cc] = WaveReadLaneAt(prev0[i][cc], (lane + 16) & 31);
                        other1[i][cc] = WaveReadLaneAt(prev1[i][cc], (lane + 16) & 31);
                    }
                }
            }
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
                    // The unit's terms, as addTerms adds them: t1 is Q6K's second sub-block (else unused)
                    float t0 = QFORMAT == QF_Q6K ? blockTerm(s[i][cc], 0.0f, sc[cc].x, 0.0f) : blockTerm(s[i][cc], sumA[i], sc[cc].x, sc[cc].y);
                    float t1 = QFORMAT == QF_Q6K ? blockTerm(s2[i][cc], 0.0f, sc[cc].y, 0.0f) : 0.0f;
                    if (pipelined)
                    {
                        // The previous step's terms, in unit order; then this step's wait for the next
                        if (lane < 16 && b0 > 0)
                        {
                            if (prevValid) acc[i][cc] = addUnitTerms(acc[i][cc], prev0[i][cc], prev1[i][cc]);
                            if (prevHigh) acc[i][cc] = addUnitTerms(acc[i][cc], other0[i][cc], other1[i][cc]);
                        }
                        prev0[i][cc] = t0;
                        prev1[i][cc] = t1;
                    }
                    else if (QTPC == 32)
                    {
                        uint partner = (lane + 16) & 31;
                        float o0 = WaveReadLaneAt(t0, partner), o1 = WaveReadLaneAt(t1, partner);
                        if (lane < 16)
                        {
                            if (valid) acc[i][cc] = addUnitTerms(acc[i][cc], t0, t1);
                            if (b0 + lane + 16 < units) acc[i][cc] = addUnitTerms(acc[i][cc], o0, o1);
                        }
                    }
                    else if (valid)
                    {
                        if (high) acc8[i][cc] = addUnitTerms(acc8[i][cc], t0, t1);
                        else acc[i][cc] = addUnitTerms(acc[i][cc], t0, t1);
                    }
                }
            }
            prevValid = valid;
            prevHigh = b0 + lane + 16 < units;
        }
        if (pipelined)
        {
            // The last step's terms
            [ForceUnroll]
            for (uint i = 0; i < MAXM; i++)
            {
                if (i >= m) break;
                [ForceUnroll]
                for (uint cc = 0; cc < CPT; cc++)
                {
                    float o0 = WaveReadLaneAt(prev0[i][cc], (lane + 16) & 31), o1 = WaveReadLaneAt(prev1[i][cc], (lane + 16) & 31);
                    if (lane < 16)
                    {
                        if (prevValid) acc[i][cc] = addUnitTerms(acc[i][cc], prev0[i][cc], prev1[i][cc]);
                        if (prevHigh) acc[i][cc] = addUnitTerms(acc[i][cc], o0, o1);
                    }
                }
            }
        }
    }

    for (uint i = 0; i < m; i++)
    {
        // The tree's stride-8 step: within the thread when QTPC = 8, else across threads below
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++) red[cc][lid] = QTPC == 8 ? acc[i][cc] + acc8[i][cc] : acc[i][cc];
        for (uint w = holders / 2; w > 0; w /= 2)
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
