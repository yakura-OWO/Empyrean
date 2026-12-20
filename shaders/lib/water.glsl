#ifndef WATER_GLSL
#define WATER_GLSL
#define WIND 0.62
// short wind ripples, stretched across the wind; gives a gradient
vec2 windRipples(vec2 p) {
    vec2 q = rot(-WIND) * p; float t = frameTimeCounter;
    vec2 a = textureLod(noisetex, q * vec2(0.055, 0.115) + vec2(0.006, 0.026) * t, 0.0).rg;
    vec2 b = textureLod(noisetex, (rot(0.5) * q) * vec2(0.13, 0.25) + vec2(-0.012, 0.041) * t, 0.0).gr;
    vec2 g = (a - vec2(0.47, 0.52)) + (b - vec2(0.52, 0.47)) * 0.75;
    return rot(WIND) * (g * vec2(0.55, 1.0));
}
// Directional sharpened waves with domain drag; returns height (x) and gradient (yz)
vec3 waterWaves(vec2 p, int octaves) {
    float t = frameTimeCounter * 1.15;
    float a = WIND, k = 0.5, w = 1.0, f = 0.62, sp = 1.40, h = 0.0, ws = 0.0;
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
        k = fract(k + 0.61803399);              // wave trains fan out around the wind instead of crossing evenly
        a = WIND + (k - 0.5) * 2.5; w *= 0.80; f *= 1.31; sp *= 1.12;
    }
    return vec3(h, g) / ws;
}
vec3 waterNormal(vec2 p, float dist) {
    float big = textureLod(noisetex, p / 190.0 + frameTimeCounter * 0.002, 0.0).r;
    float amp = WAVE_HEIGHT * (0.24 + 0.50 * big) * (1.0 + rainStrength * 0.8);
    vec3 w = waterWaves(p, dist < 24.0 ? 9 : (dist < 64.0 ? 7 : 5));
    w.yz += windRipples(p) * 0.40 * smoothstep(160.0, 20.0, dist);
    float fade = 1.0 / (1.0 + dist * 0.012);
    return normalize(vec3(-w.y * amp * fade, 1.0, -w.z * amp * fade));
}
// Crests hide the troughs behind them: shift towards the point of the wave that is really seen
vec2 waveParallax(vec2 p, vec3 V, float dist) {
    float k = WAVE_HEIGHT * (1.0 - smoothstep(24.0, 48.0, dist));
    if (k <= 0.0) return vec2(0.0);
    k *= 0.24 + 0.50 * textureLod(noisetex, p / 190.0 + frameTimeCounter * 0.002, 0.0).r;
    vec2 d = V.xz / max(abs(V.y), 0.20) * k, o = vec2(0.0);
    for (int i = 0; i < 3; i++) o = d * (waterWaves(p + o, 4).x - 0.5);
    return o;
}
// fixed octave count, no distance fade: caustics
vec3 waterNormal(vec2 p, int octaves) {
    float big = textureLod(noisetex, p / 190.0 + frameTimeCounter * 0.002, 0.0).r;
    float amp = WAVE_HEIGHT * (0.24 + 0.50 * big) * (1.0 + rainStrength * 0.8);
    vec3 w = waterWaves(p, octaves);
    return normalize(vec3(-w.y * amp, 1.0, -w.z * amp));
}
const vec3 waterAbsorb = vec3(0.165, 0.072, 0.050) / WATER_CLARITY;
const vec3 waterScatter = vec3(0.0022, 0.0068, 0.0098) / WATER_CLARITY;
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
