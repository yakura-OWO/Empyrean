#ifndef LEAVES_GLSL
#define LEAVES_GLSL
// Lush leaves. The geometry shader scatters small cards over the open faces of leaf blocks; each is cut into a sprig here.
// p: position on the card, -1..1. Returns false outside of the leaves. n: slope on the card, tone: random, -1 for wood
#define SPRIG_BRANCH 3      // ends inside the block
#define SPRIG_LEAF 5         // a single leaf, flower head, petal, firefly
#define SPRIG_FLOWER 6
#define SPRIG_PETAL 7
#define SPRIG_SPARK 8
#define SPRIG_LIMB 9
#define SPRIG_SPRAY 10       // thin twigs of a bare crown
#define SPRIG_LINK 4        // goes on in the next block
// Bark from the line a..b that gets thinner towards its end. Returns the slope across it, 9 outside
float twig(vec2 p, vec2 a, vec2 b, float w0, float w1) { vec2 l = b - a; float t = sat(dot(p - a, l) / dot(l, l)), s = (l.x * (p.y - a.y) - l.y * (p.x - a.x)) / length(l), w = mix(w0, w1, t); return length(p - a - l * t) < w ? s / w : 9.0; }
// Card along the branch: x from its root, -1, to its end, 1. The bend is zero at both ends, so that the pieces meet
bool branchShape(vec2 p, bool link, float seed, out vec2 n, out float tone, out float rib) {
    float a = hash12(vec2(seed, 1.3)), bend = (a - 0.5) * 0.36, t = p.x * 0.5 + 0.5, w = link ? 0.085 : mix(0.085, 0.022, t), s = (p.y - bend * (1.0 - p.x * p.x)) / w;
    n = vec2(0.0); tone = -1.0; rib = 0.0;
    if (abs(s) > 1.0) {
        if (link) return false;
        s = 9.0;
        for (int i = 0; i < 3 && s > 1.5; i++) { float c = hash12(vec2(seed, float(i) + 20.0)), x = -0.35 + 0.42 * float(i) + 0.2 * c; vec2 o = vec2(x, bend * (1.0 - x * x)); s = twig(p, o, o + vec2(0.22 + 0.14 * c, ((i & 1) == 0 ? 1.0 : -1.0) * (0.20 + 0.12 * c)), 0.034, 0.012); }
        if (s > 1.5) return false;
    }
    n = vec2(0.0, s * 0.9); rib = s; return true;
}
// Spray of twigs, from its root at x -1: a crooked stem, twigs on both sides, each of them forked once more
bool sprayShape(vec2 p, float seed, out vec2 n, out float tone, out float rib) {
    float a = hash12(vec2(seed, 1.3)), bend = (a - 0.5) * 0.30, s = (p.y - bend * (1.0 - p.x * p.x) - 0.025 * sin(p.x * 9.0 + a * 20.0) * (1.0 - p.x * p.x)) / mix(0.026, 0.009, p.x * 0.5 + 0.5);
    n = vec2(0.0); tone = -1.0; rib = 0.0; if (abs(p.x) > 1.0) return false;
    if (abs(s) > 1.0) {
        s = 9.0;
        for (int i = 0; i < 6 && s > 1.5; i++) {
            float c = hash12(vec2(seed, float(i) + 20.0)), x = -0.70 + 0.25 * float(i) + 0.12 * c, sd = (i & 1) == 0 ? 1.0 : -1.0, l = (0.42 - 0.045 * float(i)) * (0.7 + 0.6 * c); vec2 o = vec2(x, bend * (1.0 - x * x)), e = o + l * vec2(0.80, sd * (0.65 + 0.25 * c));
            s = min(twig(p, o, e, 0.017, 0.006), twig(p, mix(o, e, 0.45), mix(o, e, 0.45) + l * 0.55 * vec2(0.95, sd * (c - 0.45)), 0.010, 0.005));
        }
        if (s > 1.5) return false;
    }
    n = vec2(0.0, s * 0.9); rib = s; return true;
}
bool sprigShape(vec2 p, int kind, float seed, out vec2 n, out float tone, out float rib) {
    n = vec2(0.0); tone = 0.5; rib = 0.0;
    if (dot(p, p) > 1.0) return false;
    if (kind == SPRIG_SPRAY) return sprayShape(p, seed, n, tone, rib);
    if (kind >= SPRIG_LEAF) {
        float r = length(p), th = atan(p.y, p.x); tone = hash12(vec2(seed, 2.9));
        if (kind == SPRIG_FLOWER) { float pt = abs(cos(th * 2.5 + seed)); rib = smoothstep(0.34, 0.26, r) * -1.0; n = p * 0.9; return r < 0.55 + 0.40 * sqrt(pt); }
        if (kind == SPRIG_PETAL) { n = p * 0.6; return length(vec2(p.x * 1.15, p.y * 1.75)) < 1.0 && !(p.x > 0.66 && abs(p.y) < (p.x - 0.66) * 0.9); }
        if (kind == SPRIG_SPARK) return true;
        float w = 0.46 * (1.0 - p.x * p.x) * (1.0 - 0.35 * p.x); rib = max(smoothstep(0.07, 0.02, abs(p.y)), smoothstep(0.16, 0.04, abs(fract(p.x * 2.5 - abs(p.y) * 3.0) - 0.5)) * 0.4); n = vec2(p.x * 0.3, sign(p.y) * 0.3); return abs(p.y) < w;
    }
    if (kind >= SPRIG_BRANCH) return branchShape(p, kind == SPRIG_LINK, seed, n, tone, rib);
    float turn = hash12(vec2(seed, 3.7)) * TAU; vec2 dir = vec2(cos(turn), sin(turn));
    for (int i = 8; i >= 0; i--) {          // the first hit lies on top
        float ca = dir.x, sa = dir.y; dir = vec2(-0.7373688 * ca - 0.6754903 * sa, 0.6754903 * ca - 0.7373688 * sa);        // golden angle
        if (kind != 2 && (dot(p, vec2(ca, sa)) < -0.30 || abs(ca * p.y - sa * p.x) > 0.62)) continue;         // far from this leaf
        float a = hash12(vec2(seed, float(i) + 0.5)), b = fract(a * 91.7 + 0.13);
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
    float s = twig(p, vec2(-cos(turn), -sin(turn)) * 0.34, vec2(0.0), 0.018, 0.014);         // the stalk that carries them
    if (s < 1.5) { tone = -1.0; rib = s; return true; }
    return false;
}
#endif
