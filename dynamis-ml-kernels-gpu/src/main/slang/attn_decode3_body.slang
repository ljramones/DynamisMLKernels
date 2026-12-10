// Derived contract v2 C2.4 decode attention (Phase 2a W2; DecodeAttention.java holds the contract and its twin), the
// stream kernel. One group per (stream group g, query head, row) with NSG SIMD groups: SIMD group s is stream
// t = g NSG + s and takes chunks c = t, t + 32 NSG, .. (32 keys at absolute positions) in key order:
//   - scores, 8 keys at a time, 4 lanes per key: lane x of a key holds D1's chains x, x + 4, .., x + 28 (each its D/32
//     consecutive dimensions, an fma chain); the lane tree's strides 16, 8, 4 add within the lane, 2 and 1 across the
//     key's lanes (xor), so every pair is D1's;
//   - D2 per chunk: the max, the rescale, the weights, then l and acc in key order (lane l holds acc's chain l);
//   - D4 level 1 in group memory: M_g = max over non-empty streams, weights exp(m_s - M_g), the pairwise tree over s
//     (empty streams are identities). The group's partial goes to memory for attn_decode3_merge (level 2).
// The entry file defines DMAX (64, 128 or 256), NSG (1, 2 or 4) and ENTRY. Needs 32-wide subgroups.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> q;          // [heads][queries][headDim] FP16
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> k;          // paged pools
[[vk::binding(2, 0)]] RWStructuredBuffer<uint> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;  // per (row, head, group): m, l, then acc
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint CHUNK = 32, GROUPS = 32;
static const uint DPL = DMAX / 32;          // dimensions per D1 chain
static const uint WPC = DPL / 2;            // words (dimension pairs) per chain
static const uint D2 = DMAX / 2;

groupshared float sm[NSG], sl[NSG];
groupshared float sacc[NSG][DMAX];

uint kvRow(uint kvHead, uint key) { return ((table[key / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + key % p.pageSize) * D2; }
float half16(uint w, uint i) { return (i & 1) != 0 ? attnHi(w) : attnLo(w); }

[shader("compute")]
[numthreads(32 * NSG, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint tid = local.x, lane = tid % 32, s = tid / 32, g = group.x, head = group.y, row = p.rowFirst + group.z;
    uint kvHead = head / (p.heads / p.kvHeads);
    uint n = decode2Keys(p, row), ws = decode2WindowStart(p, n);
    uint total = GROUPS * NSG, stream = g * NSG + s, chunks = (n + CHUNK - 1) / CHUNK;
    float negInf = asfloat(0xFF800000u);
    uint x = lane % 4, slot = lane / 4;             // score stage: key slot (8 per pass) and its lane x

    // the query's dimensions of chains x, x + 4, .. (score stage)
    float qc[8][DPL];
    uint qBase = (head * p.queries + row) * DMAX;
    [ForceUnroll]
    for (uint i = 0; i < 8; i++)
        [ForceUnroll]
        for (uint e = 0; e < DPL; e++)
        {
            uint dim = (x + 4 * i) * DPL + e;
            qc[i][e] = half16(q[(qBase + dim) / 2], dim);
        }
    float m = negInf, l = 0.0f, acc[DPL];
    [ForceUnroll] for (uint e = 0; e < DPL; e++) acc[e] = 0.0f;

    for (uint c = stream; c < chunks; c += total)
    {
        uint b = c * CHUNK, lo = max(b, ws), hi = min(b + CHUNK, n);
        if (lo >= hi) continue;                      // uniform: nothing of this chunk attended
        // scores, 8 keys per pass; lane j collects key j's score (from lane 4 (j % 8) of pass j / 8)
        float sj = negInf;
        [ForceUnroll]
        for (uint pass = 0; pass < 4; pass++)
        {
            uint j = pass * 8 + slot, key = b + j;
            float ch[8];
            [ForceUnroll] for (uint i = 0; i < 8; i++) ch[i] = 0.0f;
            if (key < hi && key >= lo)
            {
                uint rowWord = kvRow(kvHead, key);
                [ForceUnroll]
                for (uint i = 0; i < 8; i++)
                {
                    uint kw[WPC];
                    [ForceUnroll] for (uint e = 0; e < WPC; e++) kw[e] = k[rowWord + (x + 4 * i) * WPC + e];
                    [ForceUnroll]
                    for (uint e = 0; e < WPC; e++)
                    {
                        ch[i] = fma(qc[i][2 * e], attnLo(kw[e]), ch[i]);
                        ch[i] = fma(qc[i][2 * e + 1], attnHi(kw[e]), ch[i]);
                    }
                }
            }
            // D1's tree: strides 16, 8, 4 within the lane (chains x + 4 i), then 2 and 1 across the key's lanes
            [ForceUnroll] for (uint i = 0; i < 4; i++) ch[i] = ch[i] + ch[i + 4];
            [ForceUnroll] for (uint i = 0; i < 2; i++) ch[i] = ch[i] + ch[i + 2];
            float a = ch[0] + ch[1];
            a = a + WaveReadLaneAt(a, lane ^ 2u);
            a = a + WaveReadLaneAt(a, lane ^ 1u);
            float scored = key < hi && key >= lo ? p.scale * a : negInf;
            float mine = WaveReadLaneAt(scored, 4 * (lane % 8));
            if (lane / 8 == pass) sj = mine;
        }
        // D2: lane j on key j
        float m1 = max(m, WaveActiveMax(sj));
        float alpha = m == negInf ? 0.0f : attentionExp(m - m1);
        float pw = sj == negInf ? 0.0f : attentionExp(sj - m1);
        l = l * alpha;
        [ForceUnroll] for (uint e = 0; e < DPL; e++) acc[e] = acc[e] * alpha;
        // l and acc in key order; V words of 8 keys are loaded ahead of their fmas
        for (uint j0 = lo - b; j0 < hi - b; j0 += 8)
        {
            uint vw[8][WPC];
            [ForceUnroll]
            for (uint u = 0; u < 8; u++)
            {
                uint j = min(j0 + u, hi - b - 1), rowWord = kvRow(kvHead, b + j);
                [ForceUnroll] for (uint e = 0; e < WPC; e++) vw[u][e] = v[rowWord + lane * WPC + e];
            }
            [ForceUnroll]
            for (uint u = 0; u < 8; u++)
            {
                uint j = j0 + u;
                float pj = WaveReadLaneAt(pw, min(j, 31u));
                if (j >= hi - b) continue;   // uniform
                l = l + pj;
                [ForceUnroll]
                for (uint e = 0; e < WPC; e++)
                {
                    acc[2 * e] = fma(pj, attnLo(vw[u][e]), acc[2 * e]);
                    acc[2 * e + 1] = fma(pj, attnHi(vw[u][e]), acc[2 * e + 1]);
                }
            }
        }
        m = m1;
    }

    // D4 level 1 over this group's streams s = 0 .. NSG - 1 (empty streams are identities)
    if (lane == 0) { sm[s] = m; sl[s] = l; }
    [ForceUnroll] for (uint e = 0; e < DPL; e++) sacc[s][lane * DPL + e] = acc[e];
    GroupMemoryBarrierWithGroupSync();
    float top = negInf;
    [ForceUnroll] for (uint i = 0; i < NSG; i++) top = max(top, sm[i]);
    uint pi = (row * p.heads + head) * GROUPS + g, accBase = 2u * p.queries * p.heads * GROUPS;
    if (tid == 0) partials[2 * pi] = top;
    if (top == negInf)
    {
        if (tid == 0) partials[2 * pi + 1] = 0.0f;
        return;
    }
    float w[NSG];
    bool live[NSG];
    [ForceUnroll] for (uint i = 0; i < NSG; i++) { live[i] = sm[i] != negInf; w[i] = live[i] ? attentionExp(sm[i] - top) : 0.0f; }
    // the pairwise tree over s, term i = fl(x_i w_i), identities where empty; NSG <= 4: (0,1), (2,3), then the pair
    for (uint dimIndex = tid; dimIndex <= DMAX; dimIndex += 32 * NSG)
    {
        float t[NSG];
        bool tl[NSG];
        [ForceUnroll] for (uint i = 0; i < NSG; i++) { tl[i] = live[i]; t[i] = live[i] ? (dimIndex == DMAX ? sl[i] : sacc[i][dimIndex]) * w[i] : 0.0f; }
        float r;
        if (NSG == 1) r = t[0];
        else
        {
            float a01 = tl[0] && tl[1] ? t[0] + t[1] : (tl[0] ? t[0] : t[1]);
            bool l01 = tl[0] || tl[1];
            if (NSG == 2) r = a01;
            else
            {
                float a23 = tl[2] && tl[3] ? t[2] + t[3] : (tl[2] ? t[2] : t[3]);
                bool l23 = tl[2] || tl[3];
                r = l01 && l23 ? a01 + a23 : (l01 ? a01 : a23);
            }
        }
        if (dimIndex == DMAX) partials[2 * pi + 1] = r;
        else partials[accBase + pi * DMAX + dimIndex] = r;
    }
}
