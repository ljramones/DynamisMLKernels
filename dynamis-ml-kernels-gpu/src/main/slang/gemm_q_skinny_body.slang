// The quantized skinny GEMM (1.9.0), the decode step with quantized weights: C = epilogue(alpha A W^T + beta C), A
// (m x k, m <= 16) FP16 or BF16 activations, W a packed QuantizedMatrix (n x k). Built per input and output type by
// gemm_q_skinny[_bf16][_h].slang; specialized per format, block size and rows (QROWS: 1, 4 or 16, the most rows of A
// a group computes, so a decode step holds one row of accumulators, not sixteen). Row groups (Phase 2a, rows per weight
// load R): group y takes rows [y * QROWS, y * QROWS + QROWS) of A; each row's sum is unchanged (thread mapping only).
//
// The order is fixed (contract v2 C2.1; QuantizedGemm.reference with SKINNY): the units of a row of W (blocks; 32
// elements of a K format) go to 16 accumulators (unit u to accumulator u % 16); each accumulator takes its units in
// order, each unit's s = sum a q in order of k, and adds its term (gemm_q_common.slang); then the accumulators combine
// in a fixed tree (accumulator a takes a + w, w = 8, 4, 2, 1).
// The thread mapping is not part of the order (it gives the same bits): QTPC threads serve one column set, each thread
// 2 columns, so one read of A serves both; a group of 256 threads computes 256 / QTPC * 2 columns.
// - QTPC = 32, paired (the default on devices with 32-wide subgroups): thread t < 16 holds accumulator t. Threads t
//   and t + 16 compute the terms of units b + t and b + t + 16 of each step of 32 units, and thread t adds both in
//   unit order, taking t + 16's term by a subgroup shuffle. The loads are those of 0.1.x's 32-lane kernel.
// - QTPC = 16 (elsewhere): thread t holds accumulator t.
#include "gemm_q_common.slang"

// Phase 2a SKINNY variants (prototype, overnight 2026-12-11): thread mapping only, each row's C2.1 sum unchanged. With
// none defined the preprocessed source is today's kernel.
//   SKINNY_CPT 4 / 8      columns per thread (one A load and one unit-term shuffle serve more columns);
//   SKINNY_SHUFFLE_TREE   the fixed 16-accumulator tree as subgroup shuffles (QTPC = 32: a column set is one subgroup),
//                         the same adds in the same order, no group barriers;
//   SKINNY_STAGE_A        each step's A rows (at most 8, K formats: QUNIT = 32) staged once per group in group memory,
//                         read through the same aLo/aHi conversions as load8A.
#ifndef SKINNY_CPT
#define SKINNY_CPT 2
#endif
#ifndef SKINNY_SHUFFLE_TREE
#define SKINNY_SHUFFLE_TREE 0
#endif
#ifndef SKINNY_STAGE_A
#define SKINNY_STAGE_A 0
#endif

[vk::constant_id(3)] const uint QROWS = 16;
// Threads per column set: 32 (paired) or 16. Result-preserving.
[vk::constant_id(4)] const uint QTPC = 16;

static const uint THREADS = 256;
static const uint MAXM = 16;
static const uint CPT = SKINNY_CPT;

groupshared float red[CPT][THREADS];

#if SKINNY_STAGE_A
static const uint STAGE_ROWS = 8;
static const uint STAGE_WORDS = 32 * 32 / 2;   // QTPC <= 32 units of QUNIT = 32 elements, two FP16 per word
groupshared uint aStage[STAGE_ROWS * STAGE_WORDS];

// load8A's even path over the staged words: element e (even) of staged row `row`
void load8AStaged(uint row, uint e, out float v[8])
{
    uint base = row * STAGE_WORDS + (e >> 1);
    [ForceUnroll] for (uint t = 0; t < 4; t++) { uint w = aStage[base + t]; v[2 * t] = aLo(w); v[2 * t + 1] = aHi(w); }
}
#endif

[shader("compute")]
[numthreads(256, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint lid = local.x;
    GemmProblem pr = gemmBatchProblem(group.z);
    // One-row pipelines (QROWS = 1) have one row group: rowBase folds to 0 and their code is the 1.x kernel's (W5's
    // paired check: the runtime group.y * lda offset cost one-row decode 17% in this kernel).
    uint rowBase = QROWS > 1 ? group.y * QROWS : 0;
    uint m = min(p.m - rowBase, QROWS), lane = lid % QTPC;
    uint col0 = group.x * (THREADS / QTPC * CPT) + lid / QTPC * CPT;
    // Accumulator `lane` (QTPC = 32: thread lane < 16 only)
    float acc[MAXM][CPT];
    [ForceUnroll]
    for (uint i = 0; i < MAXM; i++)
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++)
            acc[i][cc] = 0.0f;

#if SKINNY_STAGE_A
    bool active = col0 < p.n;   // every thread takes every step: the staging barriers are group-wide
    {
#else
    if (col0 < p.n)
    {
#endif
        uint units = p.k / QUNIT;
        uint rows[CPT];
        [ForceUnroll] for (uint cc = 0; cc < CPT; cc++) rows[cc] = min(col0 + cc, p.n - 1);
        // Every thread of a column set takes each step together (QTPC = 32 shuffles); a unit past the end is computed
        // from the last unit and never added
        for (uint b0 = 0; b0 < units; b0 += QTPC)
        {
#if SKINNY_STAGE_A
            {
                uint span = (min(b0 + QTPC, units) - b0) * QUNIT / 2;   // words of each row this step
                for (uint w = lid; w < m * STAGE_WORDS; w += THREADS)
                {
                    uint r = w / STAGE_WORDS, c = w - r * STAGE_WORDS;
                    if (c < span) aStage[w] = a[((pr.baseA + (rowBase + r) * p.lda + b0 * QUNIT) >> 1) + c];
                }
                GroupMemoryBarrierWithGroupSync();
            }
            if (active)
            {
#endif
            uint bl = b0 + lane;
            bool valid = bl < units;
            bl = min(bl, units - 1);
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
#if SKINNY_STAGE_A
                    load8AStaged(i, (bl - b0) * QUNIT + c8, av);
#else
                    load8A(pr.baseA + (rowBase + i) * p.lda + q0, av);
#endif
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
                    if (QTPC == 32)
                    {
                        uint partner = (lane + 16) & 31;
                        float o0 = WaveReadLaneAt(t0, partner), o1 = WaveReadLaneAt(t1, partner);
                        if (lane < 16)
                        {
                            if (valid) acc[i][cc] = addUnitTerms(acc[i][cc], t0, t1);
                            if (b0 + lane + 16 < units) acc[i][cc] = addUnitTerms(acc[i][cc], o0, o1);
                        }
                    }
                    else if (valid) acc[i][cc] = addUnitTerms(acc[i][cc], t0, t1);
                }
            }
#if SKINNY_STAGE_A
            }   // active
            GroupMemoryBarrierWithGroupSync();
#endif
        }
    }

#if SKINNY_SHUFFLE_TREE
    // The fixed tree as subgroup shuffles: lane < w takes lane + w at w = 8, 4, 2, 1, as below (the same adds)
    uint simdLane = WaveGetLaneIndex();
    for (uint i = 0; i < m; i++)
    {
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++)
        {
            float v = acc[i][cc];
            [ForceUnroll]
            for (uint w = 8; w > 0; w /= 2)
            {
                float o = WaveReadLaneAt(v, min(simdLane + w, 31u));
                if (lane < w) v = v + o;
            }
            if (lane == 0 && col0 + cc < p.n) gemmStore(pr, rowBase + i, col0 + cc, v);
        }
    }
#else
    // The fixed tree over the 16 accumulators (threads lane < 16 of the column set)
    for (uint i = 0; i < m; i++)
    {
        [ForceUnroll]
        for (uint cc = 0; cc < CPT; cc++) red[cc][lid] = acc[i][cc];
        for (uint w = 8; w > 0; w /= 2)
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
                if (col0 + cc < p.n) gemmStore(pr, rowBase + i, col0 + cc, red[cc][lid]);
        }
        GroupMemoryBarrierWithGroupSync();
    }
#endif
}
