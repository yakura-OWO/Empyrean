#ifndef LEAVES_GLSL
#define LEAVES_GLSL
// Lush leaves. The geometry shader scatters small cards over the open faces of leaf blocks; each is cut into a sprig here.
// p: position on the card, -1..1. Returns false outside of the leaves. n: slope on the card, deep: 0 front, 1 back
bool sprigShape(vec2 p, int kind, float seed, out vec2 n, out float tone, out float rib) {
    n = vec2(0.0); tone = 0.5; rib = 0.0;
    if (dot(p, p) > 1.0) return false;
    float turn = hash12(vec2(seed, 3.7)) * TAU; vec2 dir = vec2(cos(turn), sin(turn));
    for (int i = 8; i >= 0; i--) {          // the first hit lies on top
        float a = hash12(vec2(seed, float(i) + 0.5)), b = fract(a * 91.7 + 0.13), ca = dir.x, sa = dir.y; dir = vec2(-0.7373688 * ca - 0.6754903 * sa, 0.6754903 * ca - 0.7373688 * sa);        // golden angle
        if (kind == 2) {        // blossom: five petals around a darker heart
            vec2 d = p - vec2(ca, sa) * (i == 8 ? 0.08 : 0.36 + 0.34 * b); float r = length(d) / (0.24 + 0.07 * a), th = atan(d.y, d.x) + b * 6.0, pt = abs(cos(th * 2.5));
            if (r > 0.62 + 0.38 * sqrt(pt)) continue;
            tone = b; rib = smoothstep(0.30, 0.10, r) * -1.0 + smoothstep(0.25, 0.05, pt) * -0.35; n = d * 2.2 + (vec2(a, b) - 0.5) * 0.8; return true;
        } else {                // leaves and twigs point away from the middle
            vec2 d = vec2(ca * p.x + sa * p.y, ca * p.y - sa * p.x); d.y += d.x * (a - 0.5) * 1.1; float off = i == 8 ? -0.25 : kind == 1 ? 0.02 + 0.10 * b : 0.42 * b * b, len = kind == 1 ? 0.88 - off : 0.48 + 0.20 * a;
            float u = (d.x - off) / len * 2.0 - 1.0, v = d.y + 0.10 * (b - 0.5) * u, av = abs(v);
            if (abs(u) > 1.0) continue;
            if (kind == 1) {
                float c = abs(fract(u * 8.0 - av * 13.0 + b) - 0.5) * 2.0;
                if (av > 0.17 * sqrt(1.0 - u * u) || c > 0.62 && av > 0.018) continue;
                rib = (1.0 - c) * 0.5;
            } else {
                if (av > 0.17 * (1.0 - u * u) * (1.0 - 0.40 * u)) continue;
                rib = max(smoothstep(0.035, 0.010, av), smoothstep(0.16, 0.04, abs(fract(u * 3.0 - av * 6.0) - 0.5)) * 0.45);
            }
            tone = a; vec2 t = vec2(u * 0.35, sign(v) * 0.34 * smoothstep(0.0, 0.04, av)) + (vec2(a, b) - 0.5) * 0.7; n = vec2(ca * t.x - sa * t.y, sa * t.x + ca * t.y); return true;
        }
    }
    return false;
}
#endif
