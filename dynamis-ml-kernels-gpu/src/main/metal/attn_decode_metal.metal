// Contract v2 C2.4 decode attention, the Metal implementation (Phase 2a W2).
//
// Derived from llama.cpp's kernel_flash_attn_ext_vec and kernel_flash_attn_ext_vec_reduce
// (https://github.com/ggml-org/llama.cpp, revision 1579b02545274244eb159d204218d8dfab37baf0, ggml/src/ggml-metal),
// under the MIT licence:
//
//   MIT License
//
//   Copyright (c) 2023-2026 The ggml authors
//
//   Permission is hereby granted, free of charge, to any person obtaining a copy
//   of this software and associated documentation files (the "Software"), to deal
//   in the Software without restriction, including without limitation the rights
//   to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//   copies of the Software, and to permit persons to whom the Software is
//   furnished to do so, subject to the following conditions:
//
//   The above copyright notice and this permission notice shall be included in all
//   copies or substantial portions of the Software.
//
//   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//   IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//   FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//   AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//   LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//   OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//   SOFTWARE.
//
// Changes from llama.cpp (DynamisMLKernels, 2026-12-09). DecodeAttention.reference is the specification; every output
// equals it bit for bit:
//   - the arithmetic fixed by C2.4: an fma chain per 4-dimension block of the score (dot4 in index order), fixed xor
//     trees (strides 16 .. 1) in place of simd_sum, fma in the value sums, the kit's software exp with exp = 0 below
//     -70, and DynamisGPU's compile settings (safe math, precise functions, no fp contraction);
//   - specialized to FP16 K and V, DK = DV, two keys per SIMD-group step (NE = 2) and 32 workgroups;
//   - paged K and V with one page lookup per 32-key chunk (a page holds a multiple of 32 keys);
//   - masking from each row's key count and window in place of a mask buffer; a group's rows attend the same chunks
//     (DecodeAttention.plan), and V loads past the group's last key read that key (weight 0);
//   - NSG and the rows per group (Q) fixed per entry; static group memory of llama.cpp's dynamic size;
//   - the reduce writes FP16 in DynamisMLKernels' [heads][rows][dim] layout;
//   - the shared KV read (Phase 3, 2026-12-14), two mappings, both a group per (token row, KV head); each query head's
//     arithmetic is that of the one-row kernel, so the bits are the same:
//       SHARED_KV: the group's Q rows are the KV head's Q query heads, so each K and V load of a SIMD group serves Q heads;
//       SHARED_V2 (MLX's sdpa_vector shape): SHARED_V2 heads x NSG SIMD groups, SIMD group s serving query head
//       kvHead SHARED_V2 + s / NSG and stream s % NSG with the one-row kernel's code and its own group memory; the heads'
//       identical K and V loads meet in the core's cache.
// tools/build_metal_kernels.py makes one file per entry, defining DK, NSG, Q and ENTRY (stream kernels: STREAM, and
// SHARED_KV or SHARED_V2 for the shared reads) or DK and ENTRY (reduce kernels: REDUCE).
#include <metal_stdlib>
using namespace metal;

struct DecodeParams {
    uint  heads;     // query heads
    uint  kvHeads;   // KV heads; each serves heads / kvHeads query heads
    uint  queries;   // rows of the pass: row r attends keys 0 .. keys - queries + r
    uint  keys;      // keys after the pass
    float scale;
    uint  pageSize;  // key j is slot j % pageSize of page table[j / pageSize]; a page holds [kvHeads][pageSize][DK]
    uint  window;    // 0: none; else row r attends its last `window` keys
    uint  rowFirst;  // the dispatch's first row; group x takes rows rowFirst + x Q .. + Q - 1
};

constant constexpr short C   = 32;  // keys per chunk
constant constexpr short NWG = 32;  // workgroups (stream groups)
constant constexpr short NE  = 2;   // keys per SIMD-group step
constant constexpr short NW  = 32;  // SIMD width
constant constexpr short NL  = NW/NE;

#define FOR_UNROLL(x) _Pragma("clang loop unroll(full)") for (x)

// a fixed reduction order in place of simd_sum (xor butterfly, strides 16 .. 1)
static inline float fa_fixed_sum(float x) {
    x += simd_shuffle_xor(x, 16); x += simd_shuffle_xor(x, 8); x += simd_shuffle_xor(x, 4); x += simd_shuffle_xor(x, 2); x += simd_shuffle_xor(x, 1);
    return x;
}
static inline float4 fa_fixed_sum(float4 x) {
    x += simd_shuffle_xor(x, 16); x += simd_shuffle_xor(x, 8); x += simd_shuffle_xor(x, 4); x += simd_shuffle_xor(x, 2); x += simd_shuffle_xor(x, 1);
    return x;
}

// the kit's software exp (DynamisGPU reproducibleExp), with exp(-inf) = 0 exactly
static inline float fa_repro_exp(float x) {
    const float LOG2E = 1.442695040888963f, LN2_HI = 0.693359375f, LN2_LO = -2.12194440e-4f, ROUND = 12582912.0f;
    float c = min(max(x, -104.0f), 89.0f);
    float kf = (c * LOG2E + ROUND) - ROUND;
    float r = fma(kf, -LN2_HI, c);
    r = fma(kf, -LN2_LO, r);
    float q = fma(fma(fma(fma(fma(1.984127e-4f, r, 0.0013888889f), r, 0.008333334f), r, 0.041666668f), r, 0.16666667f), r, 0.5f);
    float t = fma(q, r * r, r) + 1.0f;
    int k = int(kf), k1 = k >> 1;
    return t * as_type<float>(uint((k1 + 127) << 23)) * as_type<float>(uint((k - k1 + 127) << 23));
}
static inline float fa_exp(float x) { return x < -70.0f ? 0.0f : fa_repro_exp(x); }  // the denormal policy: 0 below -70

#if defined(STREAM)
constant constexpr short DV  = DK;
constant constexpr short DK4 = DK/4;
constant constexpr short DV4 = DV/4;
constant constexpr short PK  = (DK + 127)/128*128;
constant constexpr short PK4 = PK/4;
constant constexpr short PV  = (DV + 127)/128*128;
constant constexpr short PV4 = PV/4;
constant constexpr short SH  = 4*Q*C;                // group memory per SIMD group, in halves

// group memory in halves, as llama.cpp's fa_vec_smem: the query rows, per-SIMD-group scratch, per-SIMD-group results. The
// shared-KV-read kernels reserve only the Q query rows the group reads (every SIMD group writes the same rows), which keeps
// them at most half the device's 32 KiB, so they can be created under Metal shader validation
#if defined(SHARED_KV) || defined(SHARED_V2)
constant constexpr int SMEM_Q = Q*PK;
#else
constant constexpr int SMEM_Q = Q*NSG*PK;
#endif
constant constexpr int SMEM_S = NSG*SH;
constant constexpr int SMEM_O = 2*NSG*Q*PV;
constant constexpr int SMEM   = SMEM_Q + SMEM_S + SMEM_O;

static_assert(DK4 % NL == 0, "DK4 must be divisible by NL");

kernel void ENTRY(
        device const half4 * q        [[buffer(0)]],
        device const half4 * kpool    [[buffer(1)]],
        device const half4 * vpool    [[buffer(2)]],
        device       float * partials [[buffer(3)]],
        device const uint  * table    [[buffer(4)]],
        constant DecodeParams & p     [[buffer(5)]],
        uint3   tgpig[[threadgroup_position_in_grid]],
        ushort  tiisg[[thread_index_in_simdgroup]],
        ushort  sgitg[[simdgroup_index_in_threadgroup]]) {
#if defined(SHARED_V2)
    // SIMD group sgitg: query head slot sgitg / NSG, stream sg = sgitg % NSG; each head slot has the one-row kernel's memory
    threadgroup float4 shmem[SHARED_V2*SMEM/8];
    const ushort sg = sgitg % NSG;
    threadgroup half * shmem_f16 = (threadgroup half *) shmem + (sgitg/NSG)*SMEM;
#else
    threadgroup float4 shmem[SMEM/8];
    const ushort sg = sgitg;
    threadgroup half * shmem_f16 = (threadgroup half *) shmem;
#endif

    const short iwg  = tgpig[2];

    // the group's rows: query head, token row, key count n, first key under the window. One query head and Q consecutive
    // token rows of one NSG class; with SHARED_KV one token row and the KV head's Q query heads (heads = Q kvHeads)
    uint head[Q], row[Q], n[Q], ws[Q];
#if defined(SHARED_KV)
    const uint  kvHead = tgpig[1];
    FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
        head[qq] = kvHead*Q + qq;
        row[qq]  = p.rowFirst + tgpig[0];
#elif defined(SHARED_V2)
    const uint  kvHead = tgpig[1];
    FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
        head[qq] = kvHead*SHARED_V2 + sgitg/NSG;
        row[qq]  = p.rowFirst + tgpig[0]*Q + qq;
#else
    const uint  kvHead = tgpig[1]/(p.heads/p.kvHeads);
    FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
        head[qq] = tgpig[1];
        row[qq]  = p.rowFirst + tgpig[0]*Q + qq;
#endif
        n[qq]   = p.keys - p.queries + 1 + row[qq];
        ws[qq]  = p.window == 0 || n[qq] <= p.window ? 0 : n[qq] - p.window;
    }
    const uint nlast  = n[Q - 1];   // n grows with the row
    const uint nfirst = n[0];

    threadgroup half4  * sq4 = (threadgroup half4  *) shmem_f16;                                    // the query rows
    threadgroup float  * ss  = (threadgroup float  *) (shmem_f16 + SMEM_Q + sg*SH);                 // scores, then weights
    threadgroup float4 * ss4 = (threadgroup float4 *) (shmem_f16 + SMEM_Q + sg*SH);
    threadgroup float4 * so4 = (threadgroup float4 *) (shmem_f16 + SMEM_Q + SMEM_S + 2*sg*Q*PV);    // O per row

    so4 += tiisg;

    // load the Q query rows to shared memory
    for (short qq = 0; qq < Q; ++qq) {
        device const half4 * q4 = q + (head[qq]*p.queries + row[qq])*DK4;
        for (short i = tiisg; i < PK4; i += NW) {
            sq4[qq*PK4 + i] = i < DK4 ? q4[i] : half4(0.0h);
        }
    }

    // zero out so
    if ((DV4/NL % NW == 0) || tiisg < NL) {
        for (short qq = 0; qq < Q; ++qq) {
            for (short i = 0; i < DV4/NL; ++i) {
                so4[qq*DV4 + i*NL] = float4(0.0f);
            }
        }
    }

    // zero out the scratch
    for (short i = tiisg; i < SH/8; i += NW) {
        ss4[i] = float4(0.0f);
    }

    threadgroup_barrier(mem_flags::mem_threadgroup);

    {
        float S[Q];
        float M[Q];
        FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
            S[qq] = 0.0f;
            M[qq] = -FLT_MAX/2;
        }

        // thread indices inside the simdgroup
        const short tx = tiisg%NL;
        const short ty = tiisg/NL;

        // loop over the keys: SIMD group sg of workgroup iwg is stream iwg NSG + sg
        for (uint ic0 = iwg*NSG + sg; ; ic0 += NWG*NSG) {
            const uint ic = ic0*C;
            if (ic >= nlast) {
                break;
            }

            // a chunk with no attended key changes nothing; a group's rows attend the same chunks (DecodeAttention.plan), so
            // the test holds for every row of the group or for none
            bool any = false;
            FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                any = any || max(ic, ws[qq]) < min(ic + C, n[qq]);
            }
            if (!any) {
                continue;
            }

            // the chunk's rows: one page holds the whole chunk
            const uint base = (table[ic/p.pageSize]*p.kvHeads + kvHead)*p.pageSize + ic%p.pageSize;

            // Q*K^T
            {
                device const half4 * pk4 = kpool + base*DK4 + ty*DK4 + tx;

                float mqk[Q][C/NE];
                FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                    FOR_UNROLL (short cc = 0; cc < C/NE; ++cc) {
                        mqk[qq][cc] = 0.0f;
                    }
                }

                // each simdgroup processes Q queries and NE cache elements per step
                FOR_UNROLL (short cc = 0; cc < C/NE; ++cc) {
                    FOR_UNROLL (short ii = 0; ii < DK4/NL; ++ii) {
                        const half4 k_elem = pk4[cc*NE*DK4 + ii*NL];
                        FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                            const float4 kk = (float4) k_elem, qv = (float4) sq4[qq*PK4 + ii*NL + tx];
                            mqk[qq][cc] = fma(kk.w, qv.w, fma(kk.z, qv.z, fma(kk.y, qv.y, fma(kk.x, qv.x, mqk[qq][cc]))));
                        }
                    }

                    FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                        // simdgroup reduce (NE = 2): [0 .. 15] -> [0], [16 .. 31] -> [16]
                        mqk[qq][cc] += simd_shuffle_down(mqk[qq][cc], 8);
                        mqk[qq][cc] += simd_shuffle_down(mqk[qq][cc], 4);
                        mqk[qq][cc] += simd_shuffle_down(mqk[qq][cc], 2);
                        mqk[qq][cc] += simd_shuffle_down(mqk[qq][cc], 1);

                        // broadcast
                        mqk[qq][cc] = simd_shuffle(mqk[qq][cc], NL*ty);
                    }
                }

                // lane (tx, ty) writes key NE tx + ty: s = fma(qk, scale, 0), -inf where the row does not attend it (two forms,
                // the same values: one per group size, whichever the compiler schedules better)
                FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
#if Q == 1
                    const float s = fma(mqk[qq][tx], p.scale, 0.0f);
                    if (ic >= ws[qq] && ic + C <= n[qq]) {
                        ss[qq*C + NE*tx + ty] = s;   // the row attends every key of the chunk
                    } else {
                        const uint key = ic + NE*tx + ty;
                        ss[qq*C + NE*tx + ty] = key >= ws[qq] && key < n[qq] ? s : -INFINITY;
                    }
#else
                    const uint key = ic + NE*tx + ty;
                    ss[qq*C + NE*tx + ty] = key >= ws[qq] && key < n[qq] ? fma(mqk[qq][tx], p.scale, 0.0f) : -INFINITY;
#endif
                }
            }

            simdgroup_barrier(mem_flags::mem_threadgroup);

            // online softmax
            {
                FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                    const float m = M[qq];
                    const float s = ss[qq*C + tiisg];

                    M[qq] = simd_max(max(M[qq], s));

                    const float ms = fa_exp(m - M[qq]);
                    const float vs = fa_exp(s - M[qq]);

                    S[qq] = S[qq]*ms + fa_fixed_sum(vs);

                    // the P matrix from the paper (Q rows, C columns)
                    ss[qq*C + tiisg] = vs;

                    // O = diag(ms)*O
                    if ((DV4/NL % NW == 0) || ty == 0) {
                        FOR_UNROLL (short ii = 0; ii < DV4/NL; ++ii) {
                            so4[qq*DV4 + ii*NL] *= ms;
                        }
                    }
                }
            }

            simdgroup_barrier(mem_flags::mem_threadgroup);

            // O = O + (Q*K^T)*V
            {
                float4 lo[Q][DV4/NL];
                FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                    FOR_UNROLL (short ii = 0; ii < DV4/NL; ++ii) {
                        lo[qq][ii] = float4(0.0f);
                    }
                }

                device const half4 * pv4 = vpool + base*DV4 + ty*DV4 + tx;

                // V of key cc NE + ty; keys past the group's last key read that key instead (a token of the sequence; memory
                // past the sequence may hold anything). Every key a row does not attend has weight p = 0, and fma(v, 0, a) = a
                // for finite v: the twin's value 0 past the row's end gives the same bits (DecodeAttention.reference)
                const uint lastKey = nlast - 1 - ic;
                FOR_UNROLL (short cc = 0; cc < C/NE; ++cc) {
                    device const half4 * pv = vpool + (base + min(uint(cc*NE + ty), lastKey))*DV4 + tx;
                    FOR_UNROLL (short ii = 0; ii < DV4/NL; ++ii) {
                        const float4 v_elem = (float4) pv[ii*NL];
                        FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                            lo[qq][ii] = fma(v_elem, float4(ss[qq*C + cc*NE + ty]), lo[qq][ii]);
                        }
                    }
                }

                FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                    FOR_UNROLL (short ii = 0; ii < DV4/NL; ++ii) {
                        lo[qq][ii][0] += simd_shuffle_down(lo[qq][ii][0], 16);
                        lo[qq][ii][1] += simd_shuffle_down(lo[qq][ii][1], 16);
                        lo[qq][ii][2] += simd_shuffle_down(lo[qq][ii][2], 16);
                        lo[qq][ii][3] += simd_shuffle_down(lo[qq][ii][3], 16);
                    }
                }

                if ((DV4/NL % NW == 0) || ty == 0) {
                    FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                        FOR_UNROLL (short ii = 0; ii < DV4/NL; ++ii) {
                            so4[qq*DV4 + ii*NL] += lo[qq][ii];
                        }
                    }
                }
            }
        }

        // these are needed for reducing the results from the simdgroups (reuse the ss buffer)
        if (tiisg == 0) {
            FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                ss[2*qq + 0] = S[qq];
                ss[2*qq + 1] = M[qq];
            }
        }
    }

    so4 -= tiisg;

    threadgroup_barrier(mem_flags::mem_threadgroup);

    // parallel reduce (level 1)
    for (short r = NSG/2; r > 0; r >>= 1) {
        if (sg < r) {
            FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
                const float S0 = ss[           2*qq + 0];
                const float S1 = ss[r*(SH/2) + 2*qq + 0];

                const float M0 = ss[           2*qq + 1];
                const float M1 = ss[r*(SH/2) + 2*qq + 1];

                const float Mx  = max(M0, M1);

                const float ms0 = M0 == -INFINITY ? 0.0f : fa_exp(M0 - Mx);
                const float ms1 = M1 == -INFINITY ? 0.0f : fa_exp(M1 - Mx);

                const float Sx  = S0*ms0 + S1*ms1;

                if (tiisg == 0) {
                    ss[2*qq + 0] = Sx;
                    ss[2*qq + 1] = Mx;
                }

                // O_0 = diag(ms0)*O_0 + diag(ms1)*O_1
                for (short i = tiisg; i < DV4; i += NW) {
                    so4[qq*DV4 + i] = so4[qq*DV4 + i]*ms0 + so4[qq*DV4 + i + r*Q*PV4]*ms1;
                }
            }
        }

        threadgroup_barrier(mem_flags::mem_threadgroup);
    }

    // store the workgroup's partial: O interleaved by workgroup, then (S, M) after every row's O
    if (sg == 0) {
        const uint nrows = p.queries*p.heads;

        device float4 * dst4 = (device float4 *) partials;
        device float  * dst1 = partials + nrows*DV*NWG;

        FOR_UNROLL (short qq = 0; qq < Q; ++qq) {
            const uint rid = row[qq]*p.heads + head[qq];

            for (short i = tiisg; i < DV4; i += NW) {
                dst4[rid*DV4*NWG + NWG*i + iwg] = so4[qq*DV4 + i];
            }

            if (tiisg == 0) {
                dst1[rid*(2*NWG) + 2*iwg + 0] = ss[2*qq + 0];
                dst1[rid*(2*NWG) + 2*iwg + 1] = ss[2*qq + 1];
            }
        }
    }
}
#endif

#if defined(REDUCE)
// level 2, one group per (query head, row): SIMD group i takes the i-th float4 of O, lane iwg workgroup iwg
kernel void ENTRY(
        device const float * partials [[buffer(0)]],
        device       half4 * o        [[buffer(1)]],
        constant DecodeParams & p     [[buffer(2)]],
        uint3  tgpig[[threadgroup_position_in_grid]],
        ushort tiisg[[thread_index_in_simdgroup]],
        ushort sgitg[[simdgroup_index_in_threadgroup]]) {
    constexpr short DV  = DK;
    constexpr short DV4 = DV/4;

    const uint head = tgpig[0];
    const uint row  = tgpig[1];
    const uint rid  = row*p.heads + head;

    const short iwg = tiisg;

    device const float * ss = partials + p.queries*p.heads*DV*NWG;

    float S = ss[rid*(2*NWG) + 2*iwg + 0];
    float M = ss[rid*(2*NWG) + 2*iwg + 1];

    const float m  = simd_max(M);
    const float ms = fa_exp(M - m);

    S = fa_fixed_sum(S*ms);
    S = S == 0.0f ? 0.0f : 1.0f/S;

    device const float4 * htmp4 = (device const float4 *) partials + rid*DV4*NWG;
    device       half4  * dst4  = o + (head*p.queries + row)*DV4;

    for (short i = sgitg; i < DV4; i += NWG) {
        const float4 v = fa_fixed_sum(htmp4[i*NWG + iwg]*ms);

        if (iwg == 0) {
            dst4[i] = half4(v*S);
        }
    }
}
#endif
