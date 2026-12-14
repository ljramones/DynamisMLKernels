// The quantized SKINNY GEMV at one row (Phase 3, 2026-12-14): C = epilogue(alpha a W^T + beta C) for one FP16 row a
// (k) and a packed Q4_K or Q6_K QuantizedMatrix W (n x k), C FP16 or FP32. Built per format and output type by
// gemm_q_skinny1_{q4k,q6k}[_h].slang, and with SKINNY1_GEOMETRY 1 (Phase 3 item 4, llama.cpp's launch geometry) by
// gemm_q_skinny1g_{q4k,q6k}[_h].slang. QuantizedGemm takes it for m = 1 where it fits (n % 16 == 0, k % 1024 == 0, every
// bound region on 16 bytes, the paired mapping, no bias, activation or gate) and runs gemm_q_skinny_body.slang otherwise.
//
// The same bits as generic SKINNY at QROWS 1, QTPC 32 and its group-memory tree (contract v2 C2.1; the CPU twin is
// QuantizedGemm.reference with SKINNY):
//  - the order: unit u of a row of W (32 elements) to accumulator u % 16; each unit's s = sum a q by fma in order of k
//    from 0.0f (Q6_K: s over its first 16 elements, s2 over the second 16), Q4_K's sum a by adds in order of k from
//    0.0f; the unit's terms fl(fl(D s) - fl(M sum a)) (Q4_K) or fl(D0 s), fl(D1 s2) (Q6_K), added in turn; then the
//    fixed tree at strides 8, 4, 2, 1;
//  - the paired mapping: 256-thread groups, 32 threads per column set, 2 columns per thread (16 columns per group);
//    thread t < 16 adds its own unit b0 + t, then thread t + 16's unit b0 + t + 16 taken by a subgroup shuffle;
//  - the tree in group memory with generic SKINNY's six barriers (four in the tree, one before the store, and the
//    trailing one of its rows loop). SKINNY1_GEOMETRY: 64-thread groups (2 column sets of 2 columns: n / 4 groups, the
//    grid of llama.cpp's mul_mv with nr0 = 2, nsg = 2), and the same tree as subgroup shuffles (a column set is one
//    subgroup): lane t < w adds lane t + w's value at w = 8, 4, 2, 1, the adds of the group-memory tree, with no group
//    memory and no barriers;
//  - the store: gemmStore's arithmetic, fl(alpha acc) (+ fl(beta c)), then the residual (+ fl(r + residual)), rounded
//    once to OUT_T.
// What differs is the code only:
//  - A and W through StructuredBuffer<uint4> views: per thread per step one uint4 of codes and one 16-byte read of the
//    parameters per row (Q4_K's super-block record; Q6_K two record words, and one uint4 holding its high bits), and
//    four uint4 of activations shared by both rows, against generic SKINNY's scalar words;
//  - the scale decode from the record in registers (the fused up/gate kernel's subblockScale);
//  - each unit straight-line ([ForceUnroll] loops without break, helpers that return values): no format switch, rows
//    arrays, row clamps, unit validity flags or parity path;
//  - the epilogue as specialization constants (RESIDUAL; BIAS and GATED stay 0 on QuantizedGemm's route), no activation.
// K stays a run-time value and the step loop stays rolled (the hand port's compile-time shape with the loop unrolled
// was slower). W keeps the generic kernels' six slots and parameter block, so a replay edits it as it does SKINNY.
// Preconditions (the host's): units = k / 32 a multiple of 32, so every thread of a column set has a unit at every step
// and a row's Q6_K records span whole uint4; n a multiple of 16, the grid n / 16 groups; A, W, C and the residual on 16
// bytes; the parameters (and Q6_K's high bits) on 16 bytes in W, as QuantizedMatrix lays them out.
//
// ROPE_KV (Phase 3, 2026-12-14; gemm_rope_kv1_{q4k,q6k}[_h].slang, QuantizedGemm.encodeRopeKv): the RoPE + KV-write fold.
// W's rows are q rows, then k rows, then v rows (p.qRows, p.kRows, p.vRows; any may be 0). Thread lane 0 of a column set
// holds the pair (col0, col0 + 1), which is RoPE pair i = (col0 % headDim) / 2 of its head under the interleaved layout,
// so the fold needs no exchange. From the store's value rounded to C's type, exactly as the separate kernels see it:
//  - q rows: rope_body's rotation into C (bound to the rotated-q buffer), the same table element, products and add;
//  - k rows: the rotation rounded to FP16, stored at kv_write's slot of the K pool;
//  - v rows: the value as FP16 (C's rounding), at kv_write's slot of the V pool;
// with rope's table check (DG_ERROR_INDEX, index 0; the pair is left unwritten) and kv_write's guard (nothing stored past
// the reservation) and finiteness check (DG_ERROR_NONFINITE | 0x10 or 0x20 per word, index = the position). No bias,
// gate or residual operands: C, then the fold's six buffers. The host requires beta = 0.
#ifndef SKINNY1_Q6K
#define SKINNY1_Q6K 0
#endif
#ifndef SKINNY1_GEOMETRY
#define SKINNY1_GEOMETRY 0
#endif
#if SKINNY1_GEOMETRY
#define SKINNY1_THREADS 64
#else
#define SKINNY1_THREADS 256
#endif
#define QUANT 1
// A and B come first: Slang numbers Metal buffers in declaration order (gemm_common.slang adds C and the epilogue's
// operands at 2 to 5, as every GEMM kernel has them).
[[vk::binding(0, 0)]] StructuredBuffer<uint4> a;
[[vk::binding(1, 0)]] StructuredBuffer<uint4> b;
#include "gemm_common.slang"
#include "quant_common.slang"
#ifdef ROPE_KV
#include "dynamis/errors.slang"
// The fold's operands after C (Metal numbers buffers in declaration order): rope's positions and table, kv_write's
// pools (as halves), page table and error report
[[vk::binding(3, 0)]] StructuredBuffer<uint> positions;
[[vk::binding(4, 0)]] StructuredBuffer<float2> ropeTable;
[[vk::binding(5, 0)]] RWStructuredBuffer<half> kPool;
[[vk::binding(6, 0)]] RWStructuredBuffer<half> vPool;
[[vk::binding(7, 0)]] StructuredBuffer<uint> pageTable;
[[vk::binding(8, 0)]] RWStructuredBuffer<uint> errors;
#endif
[[vk::push_constant]] ConstantBuffer<GemmParams> p;
// The epilogue (gemmEpilogue's, without the activation) as specialization constants. RESIDUAL 1: r + residual before
// the rounding (the engine's o and down projections). BIAS (1 per column, 2 per row) and GATED are never set by
// QuantizedGemm, whose route takes no bias or gate; they keep epBias and epGate referenced, so the Metal entry keeps the
// generic kernels' six buffer slots, and Metal folds them away when the pipeline is specialized.
#ifndef ROPE_KV
[vk::constant_id(5)] const uint RESIDUAL = 0;
[vk::constant_id(6)] const uint BIAS = 0;
[vk::constant_id(7)] const uint GATED = 0;
#endif

static const uint THREADS = SKINNY1_THREADS;
static const uint TPC = 32;   // threads per column set: the paired mapping
static const uint CPT = 2;    // columns per thread

#if !SKINNY1_GEOMETRY
groupshared float red[CPT][THREADS];
#endif

#if SKINNY1_Q6K
// Word w of W through its uint4 view, by selects (indexing a vector by a run-time component can spill it)
uint word(uint w)
{
    uint4 v = b[w >> 2];
    uint part = w & 3;
    return part == 0 ? v.x : (part == 1 ? v.y : (part == 2 ? v.z : v.w));
}

// The D of both 16-element sub-blocks of a unit: kScale6Pair, from its record's d word and the word holding its two
// int8 scales, shifted to the unit's pair
float2 unitScales6(uint dWord, uint scaleWord)
{
    float d = qF16ToF32(dWord);
    int s0 = int(scaleWord & 0xFFu), s1 = int((scaleWord >> 8) & 0xFFu);
    if (s0 >= 128) s0 -= 256;
    if (s1 >= 128) s1 -= 256;
    return float2(d * float(s0), d * float(s1));
}

// Eight elements (one uint4 of FP16 activations: load8A's aLo/aHi, the index unrolled) against both columns' code words
// (low nibbles lo, high bits hi at 2 bits per code), added to s in order of k (x: column 0, y: column 1): load8Codes's
// kCode
float2 run8(uint4 x, uint lo0, uint hi0, uint lo1, uint hi1, float2 s)
{
    [ForceUnroll]
    for (uint t = 0; t < 8; t++)
    {
        float v = f16tof32((x[t / 2] >> (16 * (t % 2))) & 0xFFFFu);
        int q0 = int(((lo0 >> (4 * t)) & 15u) | (((hi0 >> (2 * t)) & 3u) << 4)) - 32;
        int q1 = int(((lo1 >> (4 * t)) & 15u) | (((hi1 >> (2 * t)) & 3u) << 4)) - 32;
        s.x = fma(v, float(q0), s.x);
        s.y = fma(v, float(q1), s.y);
    }
    return s;
}
#else
// (D, M) of sub-block j of a Q4_K super-block record (x: d | dmin << 16; y, z, w: the 12 scale bytes): kScale's
// decode (llama.cpp's get_scale_min_k4), the fused up/gate kernel's subblockScale. Both products are exact in FP32.
float2 subblockScale(uint4 r, uint j)
{
    uint shift = 8 * (j & 3);
    uint x = r.y >> shift, y = r.z >> shift, z = r.w >> shift;
    uint sc = j < 4 ? x & 63 : (z & 15) | (((x >> 6) & 3) << 4);
    uint mn = j < 4 ? y & 63 : ((z >> 4) & 15) | (((y >> 6) & 3) << 4);
    return float2(qF16ToF32(r.x) * float(sc), qF16ToF32(r.x >> 16) * float(mn));
}

// Eight elements (one uint4 of FP16 activations: load8A's aLo/aHi, the index unrolled) against both columns' code
// words, added to s in order of k (x: column 0's sum, y: column 1's, z: sum a): SKINNY's t loop, sum a first, then each
// column's fma
float3 run8(uint4 x, uint c0, uint c1, float3 s)
{
    [ForceUnroll]
    for (uint t = 0; t < 8; t++)
    {
        float v = f16tof32((x[t / 2] >> (16 * (t % 2))) & 0xFFFFu);
        s.z = s.z + v;
        s.x = fma(v, float((c0 >> (4 * t)) & 15u), s.x);
        s.y = fma(v, float((c1 >> (4 * t)) & 15u), s.y);
    }
    return s;
}
#endif

#ifndef ROPE_KV
// C[j] = fl(alpha acc) (+ fl(beta C[j])), then the epilogue in gemmEpilogue's order (no activation), rounded once:
// gemmStore at row 0 of one matrix
void store(uint j, float acc)
{
    float r = p.beta == 0.0f ? p.alpha * acc : p.alpha * acc + p.beta * float(c[j]);
    if (BIAS == 1) r = r + float(epBias[j]);
    else if (BIAS == 2) r = r + float(epBias[0]);
    if (GATED != 0) r = r * float(epGate[j]);
    if (RESIDUAL != 0) r = r + float(epResidual[j]);
    c[j] = OUT_T(r);
}
#else
static const uint KV_NONFINITE_KEY = 0x10u;    // PagedKvCache.NONFINITE_KEY, with DG_ERROR_NONFINITE
static const uint KV_NONFINITE_VALUE = 0x20u;  // PagedKvCache.NONFINITE_VALUE, with DG_ERROR_NONFINITE

// Whether a half is a NaN or an infinity (the widening keeps both)
bool halfNonfinite(half h) { return !dg_is_finite(float(h)); }

// Element e of KV head h at the step's position, in halves: kv_write's word address times 2 (plus e's parity)
uint kvSlot(uint h, uint e)
{
    uint pos = p.position;
    return ((pageTable[pos / p.pageSize] * p.kvHeads + h) * p.pageSize + pos % p.pageSize) * p.headDim + e;
}

// The fold's operands that don't depend on the sums, read before the main loop so that their latency hides under it
// (Phase 3 timing: read after the tree they cost ~1 us per dispatch): rope's position and the table's (cos, sin) for the
// pair at row j, and the pair's KV slot (kv_write's address, in halves)
struct FoldOperands
{
    uint position;
    float2 cs;
    uint at;
};

FoldOperands foldOperands(uint j)
{
    FoldOperands o;
    uint kStart = p.qRows, vStart = p.qRows + p.kRows;
    o.position = positions[0];
    o.cs = float2(0.0f, 0.0f);
    o.at = 0;
    if (j < vStart && o.position < p.tablePositions)
    {
        uint e = j < kStart ? j % p.headDim : (j - kStart) % p.headDim;
        o.cs = ropeTable[o.position * (p.headDim / 2) + e / 2];
    }
    if (j >= kStart && p.position < p.reservedTokens)
    {
        uint r = j < vStart ? j - kStart : j - vStart;
        o.at = kvSlot(r / p.headDim, r % p.headDim);
    }
    return o;
}

// Rows j and j + 1 (j even) from their sums: the store's value (beta 0, no epilogue) rounded to C's type, then RoPE and
// the KV write as the separate kernels do them (header), with the operands foldOperands read
void foldPair(uint j, float acc0, float acc1, FoldOperands o)
{
    OUT_T h0 = OUT_T(p.alpha * acc0), h1 = OUT_T(p.alpha * acc1);
    uint kStart = p.qRows, vStart = p.qRows + p.kRows;
    if (j < vStart)
    {
        bool isQ = j < kStart;
        if (o.position >= p.tablePositions)
        {
            if (j == 0 || j == kStart) dg_report_error(errors, DG_ERROR_INDEX, 0u);
            return;
        }
        // rope_body: a and b as read back from C, the table's (cos, sin) of pair e / 2, two products and an unfused add each
        float a = float(h0), b = float(h1);
        float2 cs = o.cs;
        float sn = cs.y;
        float y0 = a * cs.x - b * sn;
        float y1 = a * sn + b * cs.x;
        if (isQ)
        {
            c[j] = OUT_T(y0);
            c[j + 1] = OUT_T(y1);
            return;
        }
        half k0 = half(y0), k1 = half(y1);
        if (p.position >= p.reservedTokens) return;
        uint at = o.at;
        kPool[at] = k0;
        kPool[at + 1] = k1;
        if (halfNonfinite(k0) || halfNonfinite(k1)) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_KEY, p.position);
    }
    else
    {
        half v0 = half(h0), v1 = half(h1);
        if (p.position >= p.reservedTokens) return;
        uint at = o.at;
        vPool[at] = v0;
        vPool[at + 1] = v1;
        if (halfNonfinite(v0) || halfNonfinite(v1)) dg_report_error(errors, DG_ERROR_NONFINITE | KV_NONFINITE_VALUE, p.position);
    }
}
#endif

[shader("compute")]
[numthreads(SKINNY1_THREADS, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint lid = local.x, lane = lid % TPC;
    uint col0 = group.x * (THREADS / TPC * CPT) + lid / TPC * CPT;
    uint units = p.k / 32;
#ifdef ROPE_KV
    FoldOperands fold = foldOperands(col0);
#endif
    // uint4 index of each column's unit 0: 32 nibble codes per uint4
    uint code0 = col0 * units, code1 = code0 + units;
#if SKINNY1_Q6K
    // Q6_K: each column's high bits from uint4 qhigh / 4 (8 bytes per unit), its 20-byte records from word qparams
    uint high = p.qhigh >> 2;
    uint record0 = p.qparams + col0 * (units / 8) * 5, record1 = record0 + (units / 8) * 5;
#else
    // Q4_K: each column's 16-byte records from uint4 qparams / 4, one per 8 units
    uint record0 = (p.qparams >> 2) + col0 * (units / 8), record1 = record0 + units / 8;
#endif
    uint partner = (lane + 16) & 31;
    // accumulator `lane` of each column (threads lane < 16)
    float acc0 = 0.0f, acc1 = 0.0f;
    for (uint b0 = 0; b0 < units; b0 += TPC)
    {
        uint bl = b0 + lane;   // this thread's unit
        uint4 q0 = b[code0 + bl], q1 = b[code1 + bl];
#if SKINNY1_Q6K
        // the unit's 64 high bits: half of a uint4 (units per row are even, so the half is the unit's parity)
        uint4 h0 = b[high + ((code0 + bl) >> 1)], h1 = b[high + ((code1 + bl) >> 1)];
        uint at0 = record0 + 5 * (bl / 8), at1 = record1 + 5 * (bl / 8);
        uint pair = 1 + (bl % 8) / 2, shift = 16 * (bl % 2);
        float2 d0 = unitScales6(word(at0), word(at0 + pair) >> shift);
        float2 d1 = unitScales6(word(at1), word(at1 + pair) >> shift);
#else
        uint4 r0 = b[record0 + bl / 8], r1 = b[record1 + bl / 8];
#endif
        uint4 x0 = a[4 * bl], x1 = a[4 * bl + 1], x2 = a[4 * bl + 2], x3 = a[4 * bl + 3];
#if SKINNY1_Q6K
        uint2 hb0 = (bl & 1) != 0 ? h0.zw : h0.xy, hb1 = (bl & 1) != 0 ? h1.zw : h1.xy;
        float2 s = run8(x0, q0.x, hb0.x, q1.x, hb1.x, float2(0.0f));
        s = run8(x1, q0.y, hb0.x >> 16, q1.y, hb1.x >> 16, s);
        float2 s2 = run8(x2, q0.z, hb0.y, q1.z, hb1.y, float2(0.0f));
        s2 = run8(x3, q0.w, hb0.y >> 16, q1.w, hb1.y >> 16, s2);
        // each column's two sub-block terms fl(D s), fl(D s2)
        float t00 = d0.x * s.x, t01 = d0.y * s2.x;
        float t10 = d1.x * s.y, t11 = d1.y * s2.y;
        float o00 = WaveReadLaneAt(t00, partner), o01 = WaveReadLaneAt(t01, partner);
        float o10 = WaveReadLaneAt(t10, partner), o11 = WaveReadLaneAt(t11, partner);
        if (lane < 16)
        {
            acc0 = (acc0 + t00) + t01;
            acc0 = (acc0 + o00) + o01;
            acc1 = (acc1 + t10) + t11;
            acc1 = (acc1 + o10) + o11;
        }
#else
        float2 sc0 = subblockScale(r0, bl % 8), sc1 = subblockScale(r1, bl % 8);
        float3 s = run8(x0, q0.x, q1.x, float3(0.0f));
        s = run8(x1, q0.y, q1.y, s);
        s = run8(x2, q0.z, q1.z, s);
        s = run8(x3, q0.w, q1.w, s);
        // each column's term: blockTerm's two products, each rounded, then the subtraction
        float t0 = sc0.x * s.x;
        t0 = t0 - sc0.y * s.z;
        float t1 = sc1.x * s.y;
        t1 = t1 - sc1.y * s.z;
        float o0 = WaveReadLaneAt(t0, partner), o1 = WaveReadLaneAt(t1, partner);
        if (lane < 16)
        {
            acc0 = acc0 + t0;
            acc0 = acc0 + o0;
            acc1 = acc1 + t1;
            acc1 = acc1 + o1;
        }
#endif
    }
#if SKINNY1_GEOMETRY
    // The fixed tree over the 16 accumulators as subgroup shuffles (a column set is one subgroup): lane < w takes lane + w
    // at w = 8, 4, 2, 1, the group-memory tree's adds (generic SKINNY's shuffle tree, variant "sh")
    [ForceUnroll]
    for (uint w = 8; w > 0; w /= 2)
    {
        uint from = min(lane + w, 31u);
        float o0 = WaveReadLaneAt(acc0, from), o1 = WaveReadLaneAt(acc1, from);
        if (lane < w)
        {
            acc0 = acc0 + o0;
            acc1 = acc1 + o1;
        }
    }
    if (lane == 0)
    {
        store(col0, acc0);
        store(col0 + 1, acc1);
    }
#else
    // The fixed tree over the 16 accumulators (threads lane < 16 of each column set)
    red[0][lid] = acc0;
    red[1][lid] = acc1;
    for (uint w = 8; w > 0; w /= 2)
    {
        GroupMemoryBarrierWithGroupSync();
        if (lane < w)
        {
            red[0][lid] = red[0][lid] + red[0][lid + w];
            red[1][lid] = red[1][lid] + red[1][lid + w];
        }
    }
    GroupMemoryBarrierWithGroupSync();
    if (lane == 0)
    {
#ifdef ROPE_KV
        foldPair(col0, red[0][lid], red[1][lid], fold);
#else
        store(col0, red[0][lid]);
        store(col0 + 1, red[1][lid]);
#endif
    }
    // generic SKINNY's rows loop ends every row with this barrier; kept so both kernels synchronize the same way
    GroupMemoryBarrierWithGroupSync();
#endif
}
