// What the sampling kernels share: the parameters, the order-preserving key, the ordering of candidates, and (contract
// v2, C2.7) each row's draw: Gumbel-max with counter-based noise keyed on (seed, absolute position, token id).
// Logits are sanitized first: NaN counts as -infinity and -0 as +0, so the order by value, the order by key and the
// reference's sort all agree.
#include "dynamis/kit.slang"
#include "dynamis/reproducible.slang"

struct SampleParams
{
    uint rows;
    uint vocab;
    uint ldl;
    uint chunks;     // ceil(vocab / 1024)
    uint restricted; // some row draws among its k largest: stage 1 sorts
    uint lists;      // sample_merge: input lists per row; sample_final: 1
    uint stride;     // elements between lists (1024 for the chunks, head for merged lists)
    uint head;       // entries of a list that matter: the largest k among the restricted rows, at most 1024
    uint perGroup;   // sample_merge: lists one group merges
};

// Each row's draw, two uint4 (Sampler.encode): (seedLo, seedHi, position, bits of r = 1/T) and (mode, k, bits of p, 0).
// k is 0 for none; p >= 1 for none. Rows in one dispatch may differ in all of them.
static const uint MODE_GREEDY = 0;      // T = 0 or k = 1: the first largest logit
static const uint MODE_GUMBEL = 1;      // over the whole vocabulary
static const uint MODE_RESTRICTED = 2;  // over the k largest, cut at p

static const uint THREADS = 1024;
static const uint CHUNK = 1024;
static const uint RUN = 256;     // stage 1's sorted runs
static const uint NONE = 0xFFFFFFFFu;

float sanitize(float l) { return dg_is_nan(l) ? dg_negative_infinity() : (l == 0.0f ? 0.0f : l); }
// order-preserving key of a sanitized value
uint key(float v) { uint f = asuint(v); return (f & 0x80000000u) != 0 ? ~f : f | 0x80000000u; }
// (va, ia) before (vb, ib): larger value first, then lower index (NONE last)
bool before(float va, uint ia, float vb, uint ib) { return va > vb || (va == vb && ia < ib); }

uint fmix(uint h) { h ^= h >> 16; h *= 0x85EBCA6Bu; h ^= h >> 13; h *= 0xC2B2AE35u; h ^= h >> 16; return h; }
// Gumbel noise for (seed, position, token): u = (2 (h >> 9) + 1) 2^-24, exact and in (0, 1); g = -log(-log u) with the
// kit's software log, so every device computes the same bits (Sampler.gumbel).
float gumbel(uint seedLo, uint seedHi, uint position, uint token)
{
    uint h = fmix(seedLo ^ fmix(seedHi ^ fmix(position * 0x9E3779B9u ^ fmix(token + 0x632BE5ABu))));
    float u = float(((h >> 9) << 1) | 1u) * asfloat(0x33800000u);   // 2^-24
    return -reproducibleLog(-reproducibleLog(u));
}
// A token's key, fl(fl(l r) + g): the product is rounded before the add (ShaderBuild marks IEEE operations
// NoContraction). d0 is the row's first draw word.
float drawKey(float l, uint4 d0, uint token) { return l * asfloat(d0.w) + gumbel(d0.x, d0.y, d0.z, token); }
// A restricted row's weight for a scaled logit x = s_j - s_0: 0 below -70 (C2.4's denormal policy), else software exp.
float drawWeight(float x) { return x >= -70.0f ? reproducibleExp(x) : 0.0f; }
