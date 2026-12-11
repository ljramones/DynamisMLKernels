// Phase 2a prototype (Larry's overnight review item 3, 2026-12-11): default-mode SKINNY on matrix units for 1-16 rows,
// Q4_K weights, FP16 activations and output, no epilogue. It combines two MIT-licensed sources (Larry's review of the W3
// report, 2026-12-11: both go into its THIRD-PARTY-NOTICES entry when it ships):
//
// 1. The kernel structure is MLX's affine_qmv_mma (https://github.com/ml-explore/mlx,
//    mlx/backend/metal/kernels/quantized.h at v0.32.5, commit cfc675e9e59cb6ee29a647cf8fe87ef844eff879), which MLX runs on
//    this GPU from 4 rows, used under the MIT License:
//
//   Copyright © 2023 Apple Inc.
//
//   Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
//   documentation files (the "Software"), to deal in the Software without restriction, including without limitation
//   the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
//   permit persons to whom the Software is furnished to do so, subject to the following conditions:
//
//   The above copyright notice and this permission notice shall be included in all copies or substantial portions of
//   the Software.
//
//   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
//   THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//   AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
//   TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//   SOFTWARE.
//
// 2. The Q4_K dequantization is llama.cpp's (https://github.com/ggml-org/llama.cpp, ggml/src/ggml-quants.c
//    dequantize_row_q4_K and get_scale_min_k4, as QuantizedMatrix's Q4K reproduces bit for bit), used under the MIT
//    License:
//
//   Copyright (c) 2023-2026 The ggml authors
//
//   Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
//   documentation files (the "Software"), to deal in the Software without restriction, including without limitation
//   the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
//   permit persons to whom the Software is furnished to do so, subject to the following conditions:
//
//   The above copyright notice and this permission notice shall be included in all copies or substantial portions of
//   the Software.
//
//   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
//   THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//   AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
//   TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//   SOFTWARE.
//
// MLX's affine dequantization is not taken: each lane dequantizes its Q4_K sub-block as llama.cpp does,
// x = fl(D q - M) = fma(q, D, -M), with D = d sc and M = dmin mn exact in FP32.
//
//   threadgroup: WK = 4 simdgroups splitting K (simdgroup s takes the 128-wide k blocks s, s + 4, ...), BN = 16 output
//                columns (two 8-column tiles); the grid is n / 16 threadgroups
//   lane:        weight row fm of each tile, its 32 values at k = block + 16 fn ... + 31 (one Q4_K sub-block, one 16-byte
//                load), and activation rows fn, fn + 1 (+ 8 for the second row tile) at k = block + 16 fm + f, f < 16
//   MMA f:       C[n][r] += sum over c < 8 of w[n][block + 16 c + f] x[r][block + 16 c + f], 16 per block
//   reduction:   simdgroups 1, 2, 3 add to simdgroup 0's tiles in that order through threadgroup memory
//
// Accumulation is FP32: the products and the C tiles are simdgroup_float8x8 (float fragments), the dequantized weights
// and the activations enter the MMA as float, and the cross-simdgroup sums are float; only the stored output is FP16.
// The _f32 entries store the same sums unrounded, for the probe's accumulation check.
//
// Rows past m read as zero, and a row's arithmetic never involves another row, so the row count (TM 1 for m <= 8, 2 for
// m <= 16) and a row's position should not change its bits; the probe checks that.
#include <metal_stdlib>
#include <metal_simdgroup_matrix>
using namespace metal;

struct Params {
    uint m;        // rows, 1-16
    uint n;        // output columns, a multiple of 16
    uint k;        // inputs, a multiple of 256
    uint params;   // byte offset of the block parameters in the weights buffer (QuantizedMatrix.parameterOffset)
};

constant constexpr int WK = 4;
constant constexpr int BN = 16;
constant constexpr int TN = BN / 8;
constant constexpr int BK = 128;

typedef vec<float, 2> frag_t;

static inline void mma(thread frag_t& c, frag_t a, frag_t b) {
    simdgroup_float8x8 am, bm, cm;
    reinterpret_cast<thread frag_t&>(am.thread_elements()) = a;
    reinterpret_cast<thread frag_t&>(bm.thread_elements()) = b;
    reinterpret_cast<thread frag_t&>(cm.thread_elements()) = c;
    simdgroup_multiply_accumulate(cm, am, bm, cm);
    c = reinterpret_cast<thread frag_t&>(cm.thread_elements());
}

// llama.cpp's get_scale_min_k4: sub-block j's 6-bit scale and min from the 12 packed bytes.
static inline uint2 scale_min(const device uchar* s, int j) {
    if (j < 4) return uint2(s[j] & 63, s[j + 4] & 63);
    return uint2((s[j + 4] & 0xF) | ((s[j - 4] >> 6) << 4), (s[j + 4] >> 4) | ((s[j] >> 6) << 4));
}

template <int TM, typename OutT>
static inline void gemv(const device half* x, const device uchar* w, device OutT* y, constant Params& p,
        uint tid, uint simd_gid, uint simd_lid, threadgroup float* partials) {
    const int K = int(p.k), N = int(p.n), M = int(p.m);
    const short qid = short(simd_lid / 4);
    const short fm = (qid & 4) + short((simd_lid / 2) % 4);
    const short fn = (qid & 2) * 2 + short(simd_lid % 2) * 2;
    const int y_col = int(tid) * BN;
    const int row_bytes = K / 2;
    const int row_blocks = K / 256;

    bool x_rows[TM][2];
    frag_t C[TN][TM];
    for (short mt = 0; mt < TM; mt++) {
        for (short j = 0; j < 2; j++) x_rows[mt][j] = 8 * mt + fn + j < M;
        for (short t = 0; t < TN; t++) C[t][mt] = frag_t(0);
    }
    const device half* xl = x + fn * K + 16 * fm;

    for (int k = int(simd_gid) * BK; k < K; k += WK * BK) {
        vec<half, 8> xs[TM][2][2];
        for (short mt = 0; mt < TM; mt++) {
            for (short j = 0; j < 2; j++) {
                const device half* xr = xl + (8 * mt + j) * K + k;
                for (short h = 0; h < 2; h++)
                    xs[mt][j][h] = x_rows[mt][j] ? *(const device vec<half, 8>*)(xr + 8 * h) : vec<half, 8>(0);
            }
        }
        const int k0 = k + 16 * fn;           // the lane's 32 values: one sub-block
        const int sb = k0 / 256, sub = (k0 % 256) / 32;
        uint ws[TN][4];
        float D[TN], Mn[TN];
        for (short t = 0; t < TN; t++) {
            const int row = y_col + fm + 8 * t;
            const uint4 v = *(const device uint4*)(w + row * row_bytes + k0 / 2);
            ws[t][0] = v.x; ws[t][1] = v.y; ws[t][2] = v.z; ws[t][3] = v.w;
            const device uchar* blk = w + p.params + (row * row_blocks + sb) * 16;
            const float d = float(*(const device half*)blk), dmin = float(*(const device half*)(blk + 2));
            const uint2 sm = scale_min(blk + 4, sub);
            D[t] = d * float(sm.x);
            Mn[t] = dmin * float(sm.y);
        }
        for (short g = 0; g < 4; g++) {
            frag_t b[4][TM];
            for (short i = 0; i < 4; i++) {
                const short f = 4 * g + i;
                for (short mt = 0; mt < TM; mt++)
                    b[i][mt] = frag_t(float(xs[mt][0][f / 8][f % 8]), float(xs[mt][1][f / 8][f % 8]));
            }
            for (short t = 0; t < TN; t++) {
                // p[i] holds the lane's values 4g + i and 16 + 4g + i; with 0x6400 set each half reads 1024 + q.
                const uint lo = ws[t][g / 2], hi = ws[t][2 + g / 2];
                const uint q = (g % 2) == 0 ? (lo & 0xffff) | (hi << 16) : (lo >> 16) | (hi & 0xffff0000);
                for (short i = 0; i < 4; i++) {
                    const half2 v = as_type<half2>(((q >> (4 * i)) & 0x000f000f) | 0x64006400) - half2(1024.0h);
                    const frag_t a(fma(float(v.x), D[t], -Mn[t]), fma(float(v.y), D[t], -Mn[t]));
                    for (short mt = 0; mt < TM; mt++) mma(C[t][mt], a, b[i][mt]);
                }
            }
        }
    }

    constexpr int tile = TN * TM * 2;
    if (simd_gid > 0) {
        threadgroup float* q = partials + (simd_gid - 1) * tile * 32 + simd_lid;
        for (short t = 0; t < TN; t++)
            for (short mt = 0; mt < TM; mt++)
                for (short j = 0; j < 2; j++) q[((t * TM + mt) * 2 + j) * 32] = C[t][mt][j];
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if (simd_gid == 0) {
        for (int s = 0; s < WK - 1; s++) {
            const threadgroup float* q = partials + s * tile * 32 + simd_lid;
            for (short t = 0; t < TN; t++)
                for (short mt = 0; mt < TM; mt++)
                    for (short j = 0; j < 2; j++) C[t][mt][j] += q[((t * TM + mt) * 2 + j) * 32];
        }
        for (short mt = 0; mt < TM; mt++)
            for (short j = 0; j < 2; j++)
                if (x_rows[mt][j]) {
                    device OutT* yr = y + (8 * mt + fn + j) * N + y_col + fm;
                    for (short t = 0; t < TN; t++) yr[8 * t] = OutT(C[t][mt][j]);
                }
    }
}

kernel void gemv_q4k_mma_tm1(const device half* x [[buffer(0)]], const device uchar* w [[buffer(1)]],
        device half* y [[buffer(2)]], constant Params& p [[buffer(3)]], uint tid [[threadgroup_position_in_grid]],
        uint simd_gid [[simdgroup_index_in_threadgroup]], uint simd_lid [[thread_index_in_simdgroup]]) {
    threadgroup float partials[(WK - 1) * TN * 1 * 2 * 32];
    gemv<1, half>(x, w, y, p, tid, simd_gid, simd_lid, partials);
}

kernel void gemv_q4k_mma_tm2(const device half* x [[buffer(0)]], const device uchar* w [[buffer(1)]],
        device half* y [[buffer(2)]], constant Params& p [[buffer(3)]], uint tid [[threadgroup_position_in_grid]],
        uint simd_gid [[simdgroup_index_in_threadgroup]], uint simd_lid [[thread_index_in_simdgroup]]) {
    threadgroup float partials[(WK - 1) * TN * 2 * 2 * 32];
    gemv<2, half>(x, w, y, p, tid, simd_gid, simd_lid, partials);
}

// FP32 output, for the probe's accumulation check only: the same arithmetic, the FP32 sums stored unrounded.
kernel void gemv_q4k_mma_tm1_f32(const device half* x [[buffer(0)]], const device uchar* w [[buffer(1)]],
        device float* y [[buffer(2)]], constant Params& p [[buffer(3)]], uint tid [[threadgroup_position_in_grid]],
        uint simd_gid [[simdgroup_index_in_threadgroup]], uint simd_lid [[thread_index_in_simdgroup]]) {
    threadgroup float partials[(WK - 1) * TN * 1 * 2 * 32];
    gemv<1, float>(x, w, y, p, tid, simd_gid, simd_lid, partials);
}

kernel void gemv_q4k_mma_tm2_f32(const device half* x [[buffer(0)]], const device uchar* w [[buffer(1)]],
        device float* y [[buffer(2)]], constant Params& p [[buffer(3)]], uint tid [[threadgroup_position_in_grid]],
        uint simd_gid [[simdgroup_index_in_threadgroup]], uint simd_lid [[thread_index_in_simdgroup]]) {
    threadgroup float partials[(WK - 1) * TN * 2 * 2 * 32];
    gemv<2, float>(x, w, y, p, tid, simd_gid, simd_lid, partials);
}
