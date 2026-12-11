package org.dynamisengine.nn.gpu.primitives;

import java.util.SplittableRandom;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/** Norms.fixedRsqrt (fast exact mode, contract v2 C2.8): within 2 ulp of the true reciprocal square root, special values exact. */
class FixedRsqrtTest {
    @Test void withinTwoUlpOverTheFloatRange() {
        var r = new SplittableRandom(31);
        int worst = 0;
        for (int i = 0; i < 2_000_000; i++) {
            float x = Float.intBitsToFloat(1 + r.nextInt(0x7F7FFFFF));   // every positive finite float, subnormals included
            float got = Norms.fixedRsqrt(x);
            double exact = 1.0 / Math.sqrt((double) x);
            float nearest = (float) exact;
            int ulps = Math.abs(Float.floatToRawIntBits(got) - Float.floatToRawIntBits(nearest));
            worst = Math.max(worst, ulps);
            assertTrue(ulps <= 2, "fixedRsqrt(" + x + ") = " + got + ", nearest " + nearest);
        }
        System.out.println("fixedRsqrt worst error over 2,000,000 floats: " + worst + " ulp");
        assertEquals(Float.POSITIVE_INFINITY, Norms.fixedRsqrt(0f));
        assertEquals(0f, Norms.fixedRsqrt(Float.POSITIVE_INFINITY));
        assertTrue(Float.isNaN(Norms.fixedRsqrt(-1f)));
        assertTrue(Float.isNaN(Norms.fixedRsqrt(Float.NaN)));
    }
}
