#ifndef GRASS_GLSL
#define GRASS_GLSL
// Lush grass. The geometry shader plants small leaning cards on the top of grass blocks; the fragment shader cuts each card
// into a few pointed, bent blades. They are real geometry: they overhang edges and have their own outline.
#define BLADES_PER_CARD 9.0
// p: position on the card, y from root to tip. side: -1..1 across the blade, k: 0 root, 1 tip, id: random value of the blade
bool bladeShape(vec2 p, float seed, float wide, float dither, out float side, out float k, out float id) {
    side = 0.0; k = 0.0; id = 0.0;
    if (p.y > 1.02 || abs(p.x - 0.5) > 0.5) return false;
    float x = p.x * BLADES_PER_CARD, aa = fwidth(x) * 0.5, best = 0.0, out1 = min((TUFT_BASE * (1.0 - p.y / TUFT_TOP) - 1.0) * 0.5 * BLADES_PER_CARD, 0.0);         // how far the triangle reaches beyond the card at this height
    for (int i = -1; i <= 1; i++) {
        float c = floor(x) + float(i); if (c < 0.0 || c >= BLADES_PER_CARD) continue;
        float a = hash12(vec2(seed, c + 0.5)), b = hash12(vec2(c + 7.3, seed + 3.1)), e = (c + 0.5) * 2.0 / BLADES_PER_CARD - 1.0, t = p.y / ((0.50 + 0.54 * a) * (1.0 - 0.38 * e * e));
        if (t >= 1.0) continue;
        float mid = c + 0.5 + (b - 0.5) * 0.5 + (fract(a * 7.7 + b) - 0.5) * 2.6 * t * t * (0.5 + 0.5 * t), w = (0.15 + 0.23 * b * b) * wide * sqrt(1.0 - t) * (1.0 - 0.40 * t);
        mid = clamp(mid, w - out1, BLADES_PER_CARD - w + out1);
        float d = (x - mid) / w, cover = sat((w - abs(x - mid)) / max(aa, 1e-4) + 0.5);
        if (cover > best) { best = cover; side = clamp(d, -1.0, 1.0); k = t; id = fract(a * 3.1 + b * 5.7); }
    }
    return best > mix(0.5, dither, 0.8);
}
#endif
