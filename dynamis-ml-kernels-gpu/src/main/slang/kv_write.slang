// PagedKvCache.write (1.11.0): new keys and values of one layer into the cache's pages. Thread per word (pair of
// halves) of the new tokens: token t of KV head h goes to slot (position + t) % pageSize of page
// table[(position + t) / pageSize], whose KV head h holds [pageSize][headDim]. The sources' strides (in halves, even)
// take head-major ([kvHeads][tokens][headDim]) and token-major ([tokens][kvHeads][headDim]) layouts alike.
// Every new half is checked (Phase 2a, C2.4): a NaN or infinity in a key reports DG_ERROR_NONFINITE | KV_NONFINITE_KEY,
// in a value DG_ERROR_NONFINITE | KV_NONFINITE_VALUE, with the token's position as the index, so the submission fails
// (KERNEL_ERROR) and the report names the first position. The words are stored either way.
#include "dynamis/kit.slang"

static const uint KV_NONFINITE_KEY = 0x10u;    // PagedKvCache.NONFINITE_KEY, with DG_ERROR_NONFINITE
static const uint KV_NONFINITE_VALUE = 0x20u;  // PagedKvCache.NONFINITE_VALUE, with DG_ERROR_NONFINITE

// Whether either half of a word is a NaN or an infinity (exponent all ones).
bool kv_nonfinite(uint w)
{
    return (w & 0x7C00u) == 0x7C00u || (w & 0x7C000000u) == 0x7C000000u;
}

struct KvWriteParams
{
    uint kvHeads;
    uint headDim;
    uint tokens;
    uint position;      // the first new token's position in the sequence
    uint pageSize;
    uint headStride;    // halves between KV heads of the sources
    uint tokenStride;   // halves between tokens of the sources
    uint gridX;
    uint reservedTokens; // logical sequence extent, excluding padding in the page table
};

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> kSrc;
[[vk::binding(1, 0)]] RWStructuredBuffer<uint> vSrc;
[[vk::binding(2, 0)]] RWStructuredBuffer<uint> kPool;
[[vk::binding(3, 0)]] RWStructuredBuffer<uint> vPool;
[[vk::binding(4, 0)]] RWStructuredBuffer<uint> table;
[[vk::binding(5, 0)]] RWStructuredBuffer<uint> errors;
[[vk::push_constant]] ConstantBuffer<KvWriteParams> p;

[shader("compute")]
[numthreads(256, 1, 1)]
void kv_write(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    if (p.position > p.reservedTokens || p.tokens > p.reservedTokens - p.position) return;
    uint d2 = p.headDim / 2;
    uint id = dg_linear_group(group, p.gridX) * 256 + local.x;
    if (id >= p.tokens * p.kvHeads * d2) return;
    uint pr = id % d2, h = (id / d2) % p.kvHeads, t = id / (d2 * p.kvHeads);
    uint src = (h * p.headStride + t * p.tokenStride) / 2 + pr;
    uint pos = p.position + t;
    uint dst = ((table[pos / p.pageSize] * p.kvHeads + h) * p.pageSize + pos % p.pageSize) * d2 + pr;
    uint kw = kSrc[src], vw = vSrc[src];
    kPool[dst] = kw;
    vPool[dst] = vw;
    uint code = (kv_nonfinite(kw) ? KV_NONFINITE_KEY : 0u) | (kv_nonfinite(vw) ? KV_NONFINITE_VALUE : 0u);
    if (code != 0u) dg_report_error(errors, DG_ERROR_NONFINITE | code, pos);
}
