#ifndef METAL_GLSL
#define METAL_GLSL
// Worked metal: brush strokes, soft clouds of tarnish and, on copper, as much verdigris as the colour of the sprite says. It lives in world space
// and has no borders of its own, so blocks grow into one piece. q: place on the surface, y up along walls. Steps of 1/128 repeat with the coordinates
#ifndef MZ
#define MZ(p, s) textureLod(noisetex, p, 0.0)
#endif
float wornF0 = 1.0;     // 1: metal, less: grown over
void wornMetal(int id, vec3 mean, vec2 q, float px, bool wall, out vec3 alb, out float brush, inout float smoothness) {
    float fine = 1.0 - smoothstep(0.007, 0.040, px), mid = 1.0 - smoothstep(0.050, 0.260, px);
    vec4 L = MZ(q * 0.109375, 0.11), M = MZ(q * 0.3828125, 0.38), F = vec4(0.5); vec2 w = (M.rg - 0.5) * vec2(0.10, 0.05); brush = 0.0;
    if (mid > 0.0) { F = MZ(q * 1.5, 1.5); brush = (MZ(vec2(q.x * 0.0625, q.y * 2.375) + w, 2.4).g - 0.52) * 0.45 * mid; }
    if (fine > 0.0) brush += ((MZ(vec2(q.x * 0.1484375 + 0.3, q.y * 6.5) + w, 6.5).r - 0.47) * 0.8 + (MZ(vec2(q.x * 0.3046875 + 0.6, q.y * 13.0), 13.0).a - 0.51) * 0.7) * 0.5 * fine;
    float cloud = L.r * 0.46 + M.r * 0.32 + M.a * 0.22, bright = smoothstep(0.24, 0.68, cloud); wornF0 = 1.0;
    if (id == ID_COPPER || id == ID_COPPER_PLAIN) {
        float age = sat(((mean.g - mean.r) / max(max(mean.r, mean.g), 0.02) + 0.72) / 1.48), old = smoothstep(0.35, 0.70, age);          // new 0, exposed 0.2, weathered 0.84, oxidized 1
        float runs = wall ? MZ(vec2(q.x * 0.6015625, q.y * 0.0625) + w * 1.6, 0.60).r : M.g, t = age < 0.20 ? mix(1.05, 0.74, age * 5.0) : age < 0.84 ? mix(0.74, 0.34, (age - 0.20) / 0.64) : mix(0.34, 0.12, (age - 0.84) / 0.16);
        float grown = cloud * 0.66 + runs * 0.26 + F.r * 0.20 * mid + 0.10 * (1.0 - mid), dust = fine > 0.0 ? (MZ(q * 3.0, 3.0).b - 0.5) * fine : 0.0;
        float cover = smoothstep(t - 0.17, t + 0.13, grown + dust * 0.05), dull = smoothstep(t - 0.34, t - 0.02, grown);         // bright metal turns brown before it turns green
        vec3 raw = mix(mean, vec3(0.235, 0.125, 0.075), old * 0.85) * mix(vec3(0.62, 0.50, 0.46), vec3(1.16, 1.12, 1.08), bright) * mix(vec3(1.0), vec3(0.66, 0.70, 0.72), dull * step(0.05, age)) * (1.0 + brush * 0.55);
        vec3 green = mix(mix(mean, vec3(0.13, 0.30, 0.215), 0.72), mean, old) * mix(vec3(0.38, 0.47, 0.55), vec3(1.06, 0.97, 0.88), smoothstep(0.20, 0.78, runs * 0.55 + M.a * 0.45)) * (1.0 + brush * 0.60) * (0.88 + 0.22 * F.g + dust * 0.10);
        alb = mix(raw, green, cover);
        smoothness = mix(0.82 - 0.16 * (1.0 - bright) - 0.14 * dull * step(0.05, age) + brush * 0.22, 0.66 - 0.16 * F.r + brush * 0.16, cover); wornF0 = age < 0.5 ? 1.0 : 0.10;          // one or the other for the whole block: a border between the two would show
    } else if (id == ID_GOLD) {
        alb = goldF0 * mix(vec3(0.74, 0.58, 0.42), vec3(1.04, 1.03, 1.0), bright) * (1.0 + brush * 0.45); smoothness = 0.86 - 0.14 * (1.0 - bright) + brush * 0.18;
    } else {
        bool dark = luma(mean) < 0.15; vec3 cold = dark ? vec3(0.66, 0.68, 0.82) : vec3(0.72, 0.745, 0.79), warm = dark ? vec3(1.62, 1.30, 1.10) : vec3(1.10, 1.075, 1.03);
        alb = mean * mix(cold, warm, bright) * (1.0 + brush * 0.50); smoothness = 0.80 - 0.18 * smoothstep(0.35, 0.72, M.a) + brush * 0.24;
    }
    alb = min(alb, vec3(1.0)); smoothness = clamp(smoothness, 0.36, 0.92);
}
#endif
