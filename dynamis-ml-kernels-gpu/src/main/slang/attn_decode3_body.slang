// Contract v2 C2.4 decode attention, the stream kernel (Phase 2a W2). DecodeAttention.reference is the specification
// and its CPU twin; this computes the same arithmetic site by site (the structure follows llama.cpp's
// kernel_flash_attn_ext_vec, MIT, commit 1579b025, at NE = 2). One group per (workgroup g, query head, row), NSG SIMD
// groups: SIMD group s is stream t = g NSG + s, taking chunks c = t, t + 32 NSG, .. (32 keys at absolute positions):
//   - scores: lane (h, x) (h = lane / 16) takes keys 2 cc + h; per key, lane x runs one fma chain over its 4-dimension
//     blocks i 16 + x, then the 16-lane tree at strides 8, 4, 2, 1; s = fma(qk, scale, 0), -inf where not attended;
//   - softmax per chunk (lane j on key j): M' = max, ms = exp(M - M'), p = exp(s - M'), S = fl(S ms) + T32(p),
//     O = fl(O ms);
//   - values: lane (h, x) chains fma(v, p, a) over keys 2 cc + h, then the halves add (h = 0 holds O), O = fl(O + a);
//   - level 1 over the NSG streams in group memory: rounds r = NSG/2 .. 1, s with s + r (rescale merges).
// Streams start at M = -FLT_MAX/2, S = 0, O = 0. exp is 0 below -70 (the denormal policy). The entry file defines DMAX
// (64, 128 or 256), NSG (1, 2 or 4) and ENTRY. Needs 32-wide subgroups.
#include "attn_decode2_common.slang"

[[vk::binding(0, 0)]] RWStructuredBuffer<uint2> q;         // [heads][queries][headDim] FP16, 4 per word pair
[[vk::binding(1, 0)]] RWStructuredBuffer<uint2> k;         // paged pools, 4 halves per uint2
[[vk::binding(2, 0)]] RWStructuredBuffer<uint2> v;
[[vk::binding(3, 0)]] RWStructuredBuffer<float> partials;  // per (row, head, workgroup): M, S, then O
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::push_constant]] ConstantBuffer<Decode2Params> p;

static const uint C = 32, NWG = 32;
static const uint D4 = DMAX / 4;                // 4-dimension blocks per row
static const uint BPL = D4 / 16;                // blocks per lane

groupshared float sM[NSG], sS[NSG];
groupshared float sO[NSG][DMAX];

float4 h4(uint2 w) { return float4(attnLo(w.x), attnHi(w.x), attnLo(w.y), attnHi(w.y)); }
uint row4(uint kvHead, uint key) { return ((table[key / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + key % p.pageSize) * D4; }
float decodeExp(float x) { return x < -70.0f ? 0.0f : attentionExp(x); }
float bfly32(float x, uint lane)
{
    x = x + WaveReadLaneAt(x, lane ^ 16u);
    x = x + WaveReadLaneAt(x, lane ^ 8u);
    x = x + WaveReadLaneAt(x, lane ^ 4u);
    x = x + WaveReadLaneAt(x, lane ^ 2u);
    x = x + WaveReadLaneAt(x, lane ^ 1u);
    return x;
}

[shader("compute")]
[numthreads(32 * NSG, 1, 1)]
void ENTRY(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint tid = local.x, lane = tid % 32, sg = tid / 32, iwg = group.x, head = group.y, row = p.rowFirst + group.z;
    uint kvHead = head / (p.heads / p.kvHeads);
    uint n = decode2Keys(p, row), ws = decode2WindowStart(p, n);
    uint h = lane / 16, x = lane % 16;
    float negInf = asfloat(0xFF800000u);

    float4 qb[BPL];
    [ForceUnroll] for (uint i = 0; i < BPL; i++) qb[i] = h4(q[(head * p.queries + row) * D4 + i * 16 + x]);
    float M = asfloat(0xFEFFFFFFu), S = 0.0f;   // -FLT_MAX/2, exactly (the twin's start)
    float4 O[BPL];
    [ForceUnroll] for (uint i = 0; i < BPL; i++) O[i] = float4(0.0f, 0.0f, 0.0f, 0.0f);

    uint total = NWG * NSG, chunks = (n + C - 1) / C;
    for (uint c = iwg * NSG + sg; c < chunks; c += total)
    {
        uint base = c * C, lo = max(base, ws), hi = min(base + C, n);
        if (lo >= hi) continue;                         // uniform: nothing of this chunk attended
        // a chunk lies in one page (pages hold a multiple of 32 keys): its rows start at chunkRow, key j at + j D4
        uint chunkRow = ((table[base / p.pageSize] * p.kvHeads + kvHead) * p.pageSize + base % p.pageSize) * D4;
        uint lastKey = n - 1 - base;                    // keys past n read key n - 1's row (their score is -inf)
        // scores: key 2 cc + h on lane (h, x); lane j collects key j's
        float sj = negInf;
        [ForceUnroll]
        for (uint cc = 0; cc < C / 2; cc++)
        {
            uint r4 = chunkRow + min(2 * cc + h, lastKey) * D4;
            float a = 0.0f;
            [ForceUnroll]
            for (uint i = 0; i < BPL; i++)
            {
                float4 kb = h4(k[r4 + i * 16 + x]);
                a = fma(kb.x, qb[i].x, a); a = fma(kb.y, qb[i].y, a); a = fma(kb.z, qb[i].z, a); a = fma(kb.w, qb[i].w, a);
            }
            a = a + WaveReadLaneAt(a, (lane + 8u) & 31u);
            a = a + WaveReadLaneAt(a, (lane + 4u) & 31u);
            a = a + WaveReadLaneAt(a, (lane + 2u) & 31u);
            a = a + WaveReadLaneAt(a, (lane + 1u) & 31u);
            float even = WaveReadLaneAt(a, 0u), odd = WaveReadLaneAt(a, 16u);   // keys 2 cc and 2 cc + 1
            if (lane == 2 * cc) sj = even;
            if (lane == 2 * cc + 1) sj = odd;
        }
        uint kj = base + lane;
        float s = kj >= lo && kj < hi ? fma(sj, p.scale, 0.0f) : negInf;
        float m1 = WaveActiveMax(max(M, s));
        float ms = decodeExp(M - m1), pj = decodeExp(s - m1);
        S = S * ms + bfly32(pj, lane);
        [ForceUnroll] for (uint i = 0; i < BPL; i++) O[i] = O[i] * ms;
        // values: lane (h, x) over keys 2 cc + h, then the halves add
        float4 acc[BPL];
        [ForceUnroll] for (uint i = 0; i < BPL; i++) acc[i] = float4(0.0f, 0.0f, 0.0f, 0.0f);
        [ForceUnroll]
        for (uint cc = 0; cc < C / 2; cc++)
        {
            uint key = base + 2 * cc + h;
            float pk = WaveReadLaneAt(pj, 2 * cc + h);
            if (key < n)   // a key past n adds nothing (the twin's value 0), and its page may not exist
            {
                uint r4 = chunkRow + (2 * cc + h) * D4;
                [ForceUnroll] for (uint i = 0; i < BPL; i++) acc[i] = fma(h4(v[r4 + i * 16 + x]), float4(pk, pk, pk, pk), acc[i]);
            }
        }
        [ForceUnroll]
        for (uint i = 0; i < BPL; i++)
        {
            float4 other = float4(WaveReadLaneAt(acc[i].x, (lane + 16u) & 31u), WaveReadLaneAt(acc[i].y, (lane + 16u) & 31u),
                                  WaveReadLaneAt(acc[i].z, (lane + 16u) & 31u), WaveReadLaneAt(acc[i].w, (lane + 16u) & 31u));
            O[i] = O[i] + (acc[i] + other);
        }
        M = m1;
    }

    // level 1 over the group's NSG streams
    if (lane == 0) { sM[sg] = M; sS[sg] = S; }
    if (h == 0) [ForceUnroll] for (uint i = 0; i < BPL; i++) { uint d = 4 * (i * 16 + x); sO[sg][d] = O[i].x; sO[sg][d + 1] = O[i].y; sO[sg][d + 2] = O[i].z; sO[sg][d + 3] = O[i].w; }
    GroupMemoryBarrierWithGroupSync();
    for (uint r = NSG / 2; r > 0; r /= 2)
    {
        float m0 = 0.0f, s0 = 0.0f, e0 = 0.0f, e1 = 0.0f;
        if (sg < r)
        {
            float a0 = sM[sg], a1 = sM[sg + r], mx = max(a0, a1);
            e0 = decodeExp(a0 - mx); e1 = decodeExp(a1 - mx);
            m0 = mx; s0 = sS[sg] * e0 + sS[sg + r] * e1;
            for (uint d = lane; d < DMAX; d += 32) sO[sg][d] = sO[sg][d] * e0 + sO[sg + r][d] * e1;
        }
        GroupMemoryBarrierWithGroupSync();
        if (sg < r && lane == 0) { sM[sg] = m0; sS[sg] = s0; }
        GroupMemoryBarrierWithGroupSync();
    }
    if (sg == 0)
    {
        uint pi = (row * p.heads + head) * NWG + iwg, accBase = 2u * p.queries * p.heads * NWG;
        if (lane == 0) { partials[2 * pi] = sM[0]; partials[2 * pi + 1] = sS[0]; }
        for (uint d = lane; d < DMAX; d += 32) partials[accBase + pi * DMAX + d] = sO[0][d];
    }
}
