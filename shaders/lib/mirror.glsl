#ifndef MIRROR_GLSL
#define MIRROR_GLSL
// What composite1 and the trace before it, reflections.glsl, have to agree on. Needs skymap.glsl and lighting.glsl
vec3 skyReflect(vec3 d) {
#ifdef DIM_OW
    vec3 sky = skyCloudy(vec3(d.x, max(d.y, 0.005), d.z));
    // rays that leave the screen downwards see lit terrain, not more sky
    if (d.y > 0.014) return sky;
    vec4 g = texelFetch(colortex4, ivec2(8, 1027), 0);
    vec3 ground = g.rgb * (skyData(0) * sat(lightDirW.y) * 0.55 + skyData(4) * 0.8) / PI;
    if (g.a > 0.01) ground = mix(ground, skyCloudy(vec3(d.x, max(-d.y, 0.005), d.z)), g.a);
    return mix(ground, sky, smoothstep(-0.10, 0.015, d.y));
#else
    return skyCloudy(d);
#endif
}
#ifdef SHOW_MIRROR
#include "/lib/show.glsl"
uniform sampler2D tileSampler;
// Fireworks in a mirror at p, looking along d: where the ray meets the picture that tiles.glsl has made of them. wide: how far apart the rays of a rough surface go
vec3 showMirror(vec3 p, vec3 d, float wide) {
    int n = showCount().x; vec3 c = vec3(0.0);
    for (int i = 0; i < n; i++) {
        vec4 x = showTexel(ivec2(i, SHELL_ROW + 3)); if (x.z > 0.5 || x.w < 3.5) continue; Shell s = shellAt(i);
        Tile t = tileOf(s); float dn = dot(d, t.z); if (dn > -0.05) continue; float far1 = dot(t.c - p, t.z) / dn; if (far1 < 1.0) continue;
        vec3 q = p + d * far1 - t.c; vec2 u = vec2(dot(q, t.x), dot(q, t.y)) / t.size; if (max(abs(u.x), abs(u.y)) > 0.97) continue;
        float l = clamp(log2(max(wide * far1 / (2.0 * t.size / float(TILE_N)), 0.5)), 0.0, 2.0); vec2 at = vec2(s.tile & 3, s.tile >> 2) + u * 0.5 + 0.5; vec3 a = vec3(0.0);
        if (l < 1.0) a += textureLod(tileSampler, at * 128.0 / vec2(768.0, 512.0), 0.0).rgb * (1.0 - l);
        if (l > 0.0) a += textureLod(tileSampler, (at * 64.0 + vec2(512.0, 0.0)) / vec2(768.0, 512.0), 0.0).rgb * (1.0 - abs(l - 1.0));
        if (l > 1.0) a += textureLod(tileSampler, (at * 32.0 + vec2(512.0, 256.0)) / vec2(768.0, 512.0), 0.0).rgb * (l - 1.0);
        c += a;
    }
    return c;
}
#endif
// share of the light a water surface mirrors, from above or (all of it at a flat angle) from below
float waterFresnel(float nv, bool under) {
    if (!under) return 0.02 + 0.98 * pow5(1.0 - nv);
    float s2 = 1.333 * 1.333 * (1.0 - nv * nv);
    return s2 >= 1.0 ? 1.0 : 0.02 + 0.98 * pow5(1.0 - sqrt(1.0 - s2));
}
vec3 waterMirror(vec3 V, vec3 N) {
    vec3 R = reflect(-V, N);
    if (isEyeInWater != 1 && abs(N.y) > 0.5) R.y = abs(R.y);
    return normalize(R);
}
// the same for solid surfaces. b0: smoothness and f0 as stored
vec3 solidMirror(vec2 b0, float metal, vec3 F0, float a, float nv) {
    vec3 f = floor(b0.y * 255.0 + 0.5) == 77.0 ? vec3(mix(0.50, 0.98, sq(1.0 - nv))) : envBRDF(F0, a, nv);
    return min(f * REFLECTION_STRENGTH, vec3(1.0)) * (1.0 - metal * METAL_DIFFUSE * 0.7);
}
#endif
