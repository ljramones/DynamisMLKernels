// Contract v2 C2.4 decode attention (Phase 2a W2), shared by attn_decode2_body.slang and attn_decode2_combine_body.slang.
// DecodeAttention.java holds the contract and its CPU twin; every kernel equals the twin bit for bit with the software
// exp (REPRODUCIBLE_MATH = 1).
#pragma once
#include "attention_math.slang"
#include "attn_common.slang"

struct Decode2Params
{
    uint heads;       // query heads
    uint kvHeads;     // KV heads; each serves heads / kvHeads query heads
    uint queries;     // rows of the pass: row r attends keys 0 .. keys - queries + r (causal)
    uint keys;        // keys after the pass
    uint headDim;     // DMAX
    float scale;
    uint pageSize;    // key j is slot j % pageSize of page table[j / pageSize]; a page holds [kvHeads][pageSize][headDim]
    uint window;      // 0: none; else row r attends its last `window` keys
    uint rowFirst;    // this dispatch's rows: rowFirst .. rowFirst + rowCount - 1, all in one key-count range
    uint rowCount;
    uint partSize;    // S of that range
    uint partStride;  // partials per (row, query head): the pass's largest partition count
    uint partShift;   // the size table's shift: S = max(32, 2^(k - partShift)); C2.4 is 4 (a measurement knob for D3)
};

// Row r's keys n (it attends keys 0 .. n - 1) and its first key under the window
uint decode2Keys(Decode2Params p, uint row) { return p.keys - p.queries + 1 + row; }
uint decode2WindowStart(Decode2Params p, uint n) { return p.window == 0 || n <= p.window ? 0u : n - p.window; }

// C2.4's partition size: max(32, 2^(k - 4)) for n in [2^k, 2^(k+1))
uint decode2PartSize(Decode2Params p, uint n)
{
    uint k = firstbithigh(n);
    return k >= 5 + p.partShift ? 1u << (k - p.partShift) : 32u;
}

// D1's lane tree over 32 lane sums: strides 16, 8, 4, 2, 1, lane t taking lane t + w
float decode2Tree32(float lane[32])
{
    [ForceUnroll] for (uint t = 0; t < 16; t++) lane[t] = lane[t] + lane[t + 16];
    [ForceUnroll] for (uint t = 0; t < 8; t++) lane[t] = lane[t] + lane[t + 8];
    [ForceUnroll] for (uint t = 0; t < 4; t++) lane[t] = lane[t] + lane[t + 4];
    [ForceUnroll] for (uint t = 0; t < 2; t++) lane[t] = lane[t] + lane[t + 2];
    return lane[0] + lane[1];
}

// Partials, FP32: (m, l) of partial i at 2 i, its accumulators at 2 * total + i * headDim, with
// i = (row * heads + head) * partStride + partition and total = queries * heads * partStride
uint decode2Partial(Decode2Params p, uint row, uint head, uint part) { return (row * p.heads + head) * p.partStride + part; }
uint decode2AccBase(Decode2Params p) { return 2u * p.queries * p.heads * p.partStride; }

// Fixed-pattern subgroup exchanges: Metal's simd_shuffle_xor / simd_shuffle_down (no index arithmetic), else the
// equivalent WaveReadLaneAt. Only lanes whose source exists are used.
float shuffleXor(float x, uint m)
{
    __target_switch
    {
    case metal: __intrinsic_asm "simd_shuffle_xor($0, ushort($1))";
    default: return WaveReadLaneAt(x, WaveGetLaneIndex() ^ m);
    }
}
float shuffleDown(float x, uint d)
{
    __target_switch
    {
    case metal: __intrinsic_asm "simd_shuffle_down($0, ushort($1))";
    default: return WaveReadLaneAt(x, (WaveGetLaneIndex() + d) & 31u);
    }
}
