// Contract v2 C2.4 decode attention, the portable kernels' shared definitions (Phase 2a W2): attn_decode3p (streams)
// and attn_decode3p_merge (levels 1 and 2). DecodeAttention.reference is the specification; no subgroup operations.
#pragma once
#include "dynamis/reproducible.slang"
#include "attn_common.slang"

struct DecodePParams
{
    uint heads;       // query heads
    uint kvHeads;     // KV heads; each serves heads / kvHeads query heads
    uint queries;     // rows of the pass: row r attends keys 0 .. keys - queries + r (causal)
    uint keys;        // keys after the pass
    float scale;
    uint pageSize;    // key j is slot j % pageSize of page table[j / pageSize]; a page holds [kvHeads][pageSize][headDim]
    uint window;      // 0: none; else row r attends its last `window` keys
    uint rowFirst;    // the dispatch's first row; group z is row rowFirst + z
    uint nsg;         // the dispatch's rows' NSG (stream kernel): streams t = 0 .. 32 NSG - 1
};

static const uint DECODEP_SLOTS = 128;        // stream slots per (row, head): 32 NSG streams, NSG <= 4

uint decodePKeys(DecodePParams p, uint row) { return p.keys - p.queries + 1 + row; }
uint decodePWindowStart(DecodePParams p, uint n) { return p.window == 0 || n <= p.window ? 0u : n - p.window; }

// NSG(n): 1, doubled while 2 * 32 * NSG * 32 < n, at most 4 (DecodeAttention.subStreams)
uint decodePSubStreams(uint n)
{
    uint nsg = 1;
    while (2u * 32u * nsg * 32u < n && nsg < 4u) nsg *= 2u;
    return nsg;
}

// The attention exp: 0 below -70 (the denormal policy), else the kit's software exp
float decodePExp(float x) { return x < -70.0f ? 0.0f : reproducibleExp(x); }

// The 32-term tree at strides 16, 8, 4, 2, 1 (term t takes t + w)
float decodePTree32(float v[32])
{
    [ForceUnroll] for (uint t = 0; t < 16; t++) v[t] = v[t] + v[t + 16];
    [ForceUnroll] for (uint t = 0; t < 8; t++) v[t] = v[t] + v[t + 8];
    [ForceUnroll] for (uint t = 0; t < 4; t++) v[t] = v[t] + v[t + 4];
    [ForceUnroll] for (uint t = 0; t < 2; t++) v[t] = v[t] + v[t + 2];
    return v[0] + v[1];
}

// Partials, FP32: (M, S) of stream slot i at 2 i, its O at 2 * total + i * headDim, i = (row * heads + head) * 128 + t
uint decodePSlot(DecodePParams p, uint row, uint head, uint t) { return (row * p.heads + head) * DECODEP_SLOTS + t; }
uint decodePAccBase(DecodePParams p) { return 2u * p.queries * p.heads * DECODEP_SLOTS; }
