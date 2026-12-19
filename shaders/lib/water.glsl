#ifndef WATER_GLSL
#define WATER_GLSL
// Directional sharpened waves with domain drag; returns height (x) and gradient (yz)
vec3 waterWaves(vec2 p, int octaves) {
    float t = frameTimeCounter * 1.15;
    float a = 0.0, w = 1.0, f = 0.85, sp = 1.40, h = 0.0, ws = 0.0;
    vec2 g = vec2(0.0), drag = vec2(0.0);
    for (int i = 0; i < octaves; i++) {
        vec2 d = vec2(sin(a), cos(a));
        float x = dot(d, p + drag) * f + t * sp;
        float e = 0.5 + 0.5 * sin(x);
        e = e * (0.55 + 0.45 * e);              // slightly peaked, no cusps
        float de = 0.5 * cos(x) * (0.55 + 0.45 * (1.0 + sin(x)));
        h += e * w; ws += w;
        g += d * (de * f * w);
        drag -= d * de * w * 0.14;
        a += 2.3999632; w *= 0.83; f *= 1.24; sp *= 1.09;
    }
    return vec3(h, g) / ws;
}
vec3 waterNormal(vec2 p, float dist) {
    float big = textureLod(noisetex, p / 190.0 + frameTimeCounter * 0.002, 0.0).r;
    float amp = WAVE_HEIGHT * (0.28 + 0.55 * big) * (1.0 + rainStrength * 0.8);
    vec3 w = waterWaves(p, dist < 24.0 ? 11 : (dist < 64.0 ? 8 : 5));
    float fade = 1.0 / (1.0 + dist * 0.012);
    return normalize(vec3(-w.y * amp * fade, 1.0, -w.z * amp * fade));
}
// fixed octave count, no distance fade: caustics
vec3 waterNormal(vec2 p, int octaves) {
    float big = textureLod(noisetex, p / 190.0 + frameTimeCounter * 0.002, 0.0).r;
    float amp = WAVE_HEIGHT * (0.28 + 0.55 * big) * (1.0 + rainStrength * 0.8);
    vec3 w = waterWaves(p, octaves);
    return normalize(vec3(-w.y * amp, 1.0, -w.z * amp));
}
const vec3 waterAbsorb = vec3(0.165, 0.086, 0.066) / WATER_CLARITY;
const vec3 waterScatter = vec3(0.0034, 0.0060, 0.0080) / WATER_CLARITY;
const vec3 waterExt = waterAbsorb + waterScatter;

vec3 rainRipple(vec2 p) {
    vec2 g = vec2(0.0);
    for (int k = 0; k < 2; k++) {
        vec2 q = p * (1.6 + float(k) * 0.9) + float(k) * 7.3, c = floor(q), f = fract(q) - 0.5;
        float h = hash12(c), t = fract(frameTimeCounter * 1.3 + h);
        vec2 o = (vec2(hash12(c + 3.1), hash12(c + 8.7)) - 0.5) * 0.5;
        vec2 d = f - o; float r = length(d);
        float ring = sin((r - t * 0.42) * 45.0) * smoothstep(0.07, 0.0, abs(r - t * 0.42)) * (1.0 - t);
        g += d / max(r, 1e-3) * ring;
    }
    return vec3(g.x, 0.0, g.y);
}
#endif
