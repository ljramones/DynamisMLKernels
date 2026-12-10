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
    uint partShift;   // the size table: S = max(32, 2^(k - partShift)) (C2.4: 4)
};

// Row r's keys n (it attends keys 0 .. n - 1) and its first key under the window
uint decode2Keys(Decode2Params p, uint row) { return p.keys - p.queries + 1 + row; }
uint decode2WindowStart(Decode2Params p, uint n) { return p.window == 0 || n <= p.window ? 0u : n - p.window; }

// C2.4's partition size: max(32, 2^(k - 4)) for n in [2^k, 2^(k+1))
uint decode2PartSize(Decode2Params p, uint n)
{
    uint k = firstbithigh(n), shift = p.partShift;
    return k >= 5 + shift ? 1u << (k - shift) : 32u;
}

// Partials, FP32: (m, l) of partial i at 2 i, its accumulators at 2 * total + i * headDim, with
// i = (row * heads + head) * partStride + partition and total = queries * heads * partStride
uint decode2Partial(Decode2Params p, uint row, uint head, uint part) { return (row * p.heads + head) * p.partStride + part; }
uint decode2AccBase(Decode2Params p) { return 2u * p.queries * p.heads * p.partStride; }
