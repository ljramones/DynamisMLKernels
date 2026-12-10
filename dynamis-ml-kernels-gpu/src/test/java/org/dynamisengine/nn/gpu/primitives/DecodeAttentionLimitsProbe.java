package org.dynamisengine.nn.gpu.primitives;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/** W2 measurement: what each C2.4 pipeline allows (Metal: max threads per group reflects registers; static group memory). */
@EnabledIfSystemProperty(named = "phase2a.attentionLimits", matches = "true")
class DecodeAttentionLimitsProbe {
    @Test void limits() {
        try (var device = Devices.openDevice("metal")) {
            for (boolean software : new boolean[] {false, true}) {
                try (var a = DecodeAttention.create(device, software)) {
                    for (int d : new int[] {64, 128, 256}) {
                        for (int nsg : new int[] {1, 2, 4}) {
                            System.out.println("LIMITS attn_decode3_" + d + "_" + nsg + " softwareExp=" + software + " " + a.stream(d, nsg).limits());
                        }
                        System.out.println("LIMITS attn_decode3_merge_" + d + " softwareExp=" + software + " " + a.merge(d).limits());
                    }
                }
            }
        }
    }
}
