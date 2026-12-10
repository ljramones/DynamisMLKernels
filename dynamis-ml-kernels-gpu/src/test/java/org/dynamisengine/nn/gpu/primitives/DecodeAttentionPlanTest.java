package org.dynamisengine.nn.gpu.primitives;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.List;
import org.junit.jupiter.api.Test;

/**
 * C2.4's dispatch plan (no GPU): rows share a group only within one NSG class, every row is covered once, and the
 * Metal kernels' rows per group follow llama.cpp's tuned table.
 */
class DecodeAttentionPlanTest {
    /**
     * Every row once, in order; a group's rows have one NSG and attend exactly the same chunks (the first and last chunk
     * of their keys under the window). The two-row Metal kernel has no per-row chunk test and relies on this.
     */
    @Test void groupedRowsAttendTheSameChunks() {
        int paired = 0;
        for (int window : new int[] {0, 1, 31, 32, 33, 300, 1000}) {
            for (int rowsPerGroup : new int[] {1, 2}) {
                for (int queries = 1; queries <= 16; queries++) {
                    for (int keys = queries; keys <= 4200; keys++) {
                        int next = 0;
                        for (var s : DecodeAttention.plan(keys, queries, window, rowsPerGroup)) {
                            String what = "keys " + keys + " rows " + queries + " window " + window;
                            assertEquals(next, s.first(), "rows in order, " + what);
                            assertTrue(s.rowsPerGroup() == 1 || rowsPerGroup == 2, what);
                            for (int g = 0; g < s.groups(); g++) {
                                int first = s.first() + g * s.rowsPerGroup(), n0 = keys - queries + 1 + first;
                                int start0 = DecodeAttention.windowStart(n0, window);
                                for (int row = first; row < first + s.rowsPerGroup(); row++) {
                                    int n = keys - queries + 1 + row, start = DecodeAttention.windowStart(n, window);
                                    assertEquals(s.nsg(), DecodeAttention.subStreams(n), "NSG, " + what + " row " + row);
                                    assertEquals((n0 - 1) / 32, (n - 1) / 32, "last chunk, " + what + " row " + row);
                                    assertEquals(start0 / 32, start / 32, "first chunk, " + what + " row " + row);
                                }
                                if (s.rowsPerGroup() == 2) paired++;
                            }
                            next += s.groups() * s.rowsPerGroup();
                        }
                        assertEquals(queries, next, "every row once, keys " + keys + " rows " + queries + " window " + window);
                    }
                }
            }
        }
        assertTrue(paired > 0);
    }

    @Test void pairsSplitAtChunkBoundaries() {
        // n = 1085 .. 1100 under window 300: window starts 785 .. 800, so rows 14 (start 799) and 15 (start 800) differ
        assertEquals(List.of(new DecodeAttention.Dispatch(1, 2, 0, 7), new DecodeAttention.Dispatch(1, 1, 14, 2)),
                DecodeAttention.plan(1100, 16, 300, 2));
        // n = 1086 .. 1101: rows 2 (n = 1088, last key 1087) and 3 (n = 1089, last key 1088) end in different chunks
        assertEquals(List.of(new DecodeAttention.Dispatch(1, 2, 0, 1), new DecodeAttention.Dispatch(1, 1, 2, 1),
                new DecodeAttention.Dispatch(1, 2, 3, 6), new DecodeAttention.Dispatch(1, 1, 15, 1)), DecodeAttention.plan(1101, 16, 0, 2));
    }

    @Test void straddlingPassesSplitAtTheThreshold() {
        // n = 4094 .. 4109: rows 0-2 have NSG 2, rows 3-15 NSG 4; pairing in order would group rows 2 and 3
        assertEquals(List.of(new DecodeAttention.Dispatch(2, 2, 0, 1), new DecodeAttention.Dispatch(2, 1, 2, 1),
                new DecodeAttention.Dispatch(4, 2, 3, 6), new DecodeAttention.Dispatch(4, 1, 15, 1)), DecodeAttention.plan(4109, 16, 0, 2));
        assertEquals(List.of(new DecodeAttention.Dispatch(2, 1, 0, 3), new DecodeAttention.Dispatch(4, 1, 3, 13)), DecodeAttention.plan(4109, 16, 0, 1));
    }

    @Test void rowsPerGroupFollowsLlamaCppsTable() {
        // the spec fork's dispatches on M4 (D = 128): 4K uses 1 / 2 / 1 / 1 rows per group for 1 / 4 / 8 / 16 rows,
        // 32K 1 / 2 / 2 / 2
        int[] rows = {1, 4, 8, 16};
        int[] at4k = {1, 2, 1, 1}, at32k = {1, 2, 2, 2};
        for (int i = 0; i < rows.length; i++) {
            assertEquals(at4k[i], DecodeAttention.rowsPerGroup(128, 4096, rows[i]), "4K, " + rows[i] + " rows");
            assertEquals(at32k[i], DecodeAttention.rowsPerGroup(128, 32768, rows[i]), "32K, " + rows[i] + " rows");
        }
        assertEquals(1, DecodeAttention.rowsPerGroup(128, 1000, 4), "below 1,024 keys: llama.cpp's baseline");
        assertEquals(2, DecodeAttention.rowsPerGroup(128, 2000, 4), "D 128, [1K, 4K), 4 rows");
        assertEquals(1, DecodeAttention.rowsPerGroup(128, 2000, 3), "D 128, [1K, 4K), 3 rows");
        assertEquals(1, DecodeAttention.rowsPerGroup(64, 8000, 3), "D 64, [4K, 16K), 3 rows");
        assertEquals(2, DecodeAttention.rowsPerGroup(64, 20000, 3), "D 64, 16K+, 3 rows");
        assertEquals(1, DecodeAttention.rowsPerGroup(256, 2000, 8), "D 256, [1K, 4K), 5+ rows");
        assertEquals(2, DecodeAttention.rowsPerGroup(256, 8000, 8), "D 256, [4K, 16K), 5+ rows");
    }
}
