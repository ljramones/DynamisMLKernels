package org.dynamisengine.nn.gpu.primitives;

/** SCRATCH ONLY (NNJava exact-tier ablation, 2026-12-12): -Ddmk.ablate=norms,routing,attn-floor,attn-norm reverts C2.8 pieces. */
final class Ablation {
    private static final java.util.Set<String> ON = java.util.Set.of(System.getProperty("dmk.ablate", "").split(","));
    static boolean has(String k) { return ON.contains(k); }
    static int attentionMask() { return (has("attn-floor") ? 1 : 0) | (has("attn-norm") ? 2 : 0); }
    static boolean patched(String kernel) { return kernel.matches("attn_(flash_(64|128|256)(_f32)?(_fast)?|combine(_f32)?)"); }
    static java.util.Map<String, Object> flash(String kernel, java.util.Map<String, Object> math) {
        if (math.isEmpty() || attentionMask() == 0 || !patched(kernel)) return math;
        var m = new java.util.HashMap<>(math); m.put("ABLATE", attentionMask()); return m;
    }
    static { if (!ON.equals(java.util.Set.of(""))) System.err.println("DMK-ABLATE " + ON); }
}
