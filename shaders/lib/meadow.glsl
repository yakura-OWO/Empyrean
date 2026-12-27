#ifndef MEADOW_GLSL
#define MEADOW_GLSL
// Combed meadow: long, thin grass that lies the way the wind has combed it, and gusts that roll over it. The blades close by, the ground further
// out and the LODs behind it all ask the same functions, so that a wave runs on to the horizon. Needs noisetex. q: place in the world, wrapped at 128
#define MK(s) (floor((s) * 128.0 + 0.5) / 128.0)
const vec2 meadowWind = vec2(0.809, 0.588);
float meadowTurn(vec2 q) {          // angle between the blades and the wind. Noise bent by noise that drifts: it swirls, and is never quite the same again
    vec2 w = (textureLod(noisetex, q * MK(1.0 / 32.0) + vec2(0.0035, -0.0026) * frameTimeCounter, 0.0).ra - 0.5) * 0.30; vec4 n = textureLod(noisetex, q * MK(1.0 / 21.4) + w, 0.0); return (n.r - 0.5) * 2.5 + (n.a - 0.5) * 0.9;
}
// xy: the way the blades lie. z: 1 where they lean towards each other and pile up to a ridge, 0 where they part and leave a dark seam
vec3 meadowFlow(vec2 q) {
    float a = meadowTurn(q), s = sin(a), c = cos(a); vec2 d = vec2(meadowWind.x * c - meadowWind.y * s, meadowWind.y * c + meadowWind.x * s), e = vec2(-d.y, d.x) * 0.55;
    return vec3(d, sat(0.5 - (meadowTurn(q + e) - meadowTurn(q - e)) * 0.62));
}
// The air above the grass. xy: how far it has come by now, in blocks. It slackens and picks up again and swings to both sides, so no gust takes the way of the one before.
// zw: the way it goes at the moment
vec4 meadowAir() {
    float t = frameTimeCounter; vec2 w = meadowWind, s = vec2(-w.y, w.x); vec4 a = vec4(0.23, 0.41, 0.11, 0.27) * t + vec4(0.0, 1.3, 0.0, 2.0), c = cos(a) * vec4(1.0, 1.0, 0.7, 0.7); a = sin(a) * vec4(4.3, 2.4, 6.4, 2.6);
    return vec4(w * (3.0 * t + a.x + a.y) + s * (a.z + a.w), normalize(w * (3.0 + c.x + c.y) + s * (c.z + c.w)));
}
// 0 calm, 1 a gust presses the grass down. Three layers that drift at different speeds: large and small patches that change their shape on the way, and now and then hardly any come.
// Only broad waves: finer ones, carried past at the speed of the wind, would shake the blades several times a second
float meadowGust(vec2 q) {
    float t = frameTimeCounter; vec2 d = meadowAir().xy; float b = textureLod(noisetex, q / 128.0 - d * 0.0047 + vec2(0.0016, -0.0024) * t, 0.0).r, w = (b - 0.5) * 0.16;
    return smoothstep(0.37, 0.63, textureLod(noisetex, q / 64.0 - d * 0.0125 + w, 0.0).r * 0.45 + textureLod(noisetex, q / 32.0 - d * 0.036 - w, 0.0).r * 0.33 + b * 0.34 - 0.065 + 0.045 * sin(t * 0.19) + 0.030 * sin(t * 0.33 + 1.0) + 0.08 * rainStrength);
}
// How far and which way the tips are bent over at q, in radians. rest: which way they lie by themselves, gust: 0..1, push: see interact.glsl.
// Wind and feet push the tips; the roots stay where they are. So a blade that leans the other way first rises and then goes over
vec2 meadowLean(vec2 q, vec3 rest, float gust, vec3 push) {
    float t = frameTimeCounter, l = length(push.xz), bend = rest.z * 6.0; const float u = TAU / 128.0;          // whole waves per 128 blocks, where q starts again. bend: their fronts are not straight
    vec2 to = normalize(meadowAir().zw + rest.xy * 0.45), b = rest.xy * (0.62 + 0.36 * rest.z) * (1.0 - 0.35 * gust) + to * (gust * 1.05 + (0.07 + 0.26 * gust) * (sin(dot(q, vec2(23.0, 17.0) * u) - t * 4.1 + bend) * 0.60 + sin(dot(q, vec2(29.0, -9.0) * u) - t * 5.3 - bend) * 0.40));
    b = mix(b, push.xz / max(l, 1e-3) * 1.55, 0.80 * smoothstep(0.02, 0.42, l)); float a = length(b), down = sat(-push.y * 2.4); return b * (mix(a, max(a, 1.6), down) / max(a, 1e-3));
}
// Fine strands that run along d. Noise stretched in a direction that turns from place to place would tear, so it lies in fixed directions a few degrees apart, blended.
// x, y: cells of the noise per block along and across
float meadowStrands(vec2 q, vec2 d, vec2 s) {
    float a = atan(d.y, d.x) / 0.2618, k = floor(a), r = 0.0; for (int i = 0; i < 2; i++) { float b = (k + float(i)) * 0.2618; vec2 u = vec2(cos(b), sin(b)); r += (i == 0 ? k + 1.0 - a : a - k) * textureLod(noisetex, vec2(dot(q, floor(u * s.x * 128.0 + 0.5)), dot(q, floor(vec2(-u.y, u.x) * s.y * 128.0 + 0.5))) / 128.0 + float(i) * 0.37, 0.0).r; }
    return r;
}
// Colour of the grass: dark and bluish where it stands, green in between, light and yellow where it lies. light1: 0..1
vec3 meadowTone(vec3 alb, float light1) { alb = mix(alb, vec3(luma(alb)), 0.06); return alb * (light1 < 0.5 ? mix(vec3(0.24, 0.42, 0.95), vec3(0.98, 1.12, 1.35), light1 * 2.0) : mix(vec3(0.98, 1.12, 1.35), vec3(3.10, 2.60, 1.70), light1 * 2.0 - 1.0)); }
// Normal that makes a thin round blade along T shine the way hair does (Kajiya and Kay): of all directions around it the one closest to the light and
// the eye, so that any highlight computed with it follows the angle between the blade and H. up: a share of the open sky
vec3 meadowNormal(vec3 T, vec3 V, vec3 L, vec3 up, float k) { vec3 h = normalize(normalize(V + L) + up * k); return normalize(h - T * dot(h, T) + 1e-4); }
#endif
