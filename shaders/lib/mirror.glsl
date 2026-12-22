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
