// Test-only probe of C2.4's exp against the backends' own exp (Phase 3 item A, 2026-12-14): out[i] = f(x) for
// x = asfloat(base + i·stride), as math_probe. C24ExpProbe#divergence compares each value with the contract's software
// exp (DecodeAttention.exp) and the backends with each other, over the range C2.4's exp sees ([-70, 0]).
import fixed_math;

struct ProbeParams
{
    uint fn;
    uint base;
    uint stride;
    uint count;
    uint gridX;
};

[[vk::binding(0, 0)]] RWStructuredBuffer<uint> outBits;
[[vk::push_constant]] ConstantBuffer<ProbeParams> p;

float evaluate(uint fn, float x)
{
    switch (fn)
    {
    case 0: return x < -70.0f ? 0.0f : reproducibleExp(x); // C2.4's exp: the kit's software exp, 0 below -70
    case 1: return exp2(x * 1.442695040888963f);          // the backend's exp2, as a hardware-exp C2.4 would call it
    case 2: return exp(x);                                // the backend's exp
    default: return asfloat(0x7FC00000u);
    }
}

[shader("compute")]
[numthreads(64, 1, 1)]
void expProbe(uint3 group : SV_GroupID, uint3 local : SV_GroupThreadID)
{
    uint i = (group.y * p.gridX + group.x) * 64 + local.x;
    if (i >= p.count)
    {
        return;
    }
    outBits[i] = asuint(evaluate(p.fn, asfloat(p.base + i * p.stride)));
}
