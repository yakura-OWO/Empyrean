#ifndef LIGHTING_GLSL
#define LIGHTING_GLSL
struct Surface {
    vec3 albedo, N;
    float roughness;    // perceptual^2
    vec3 F0; float metal;
    float emission, sss;
    vec2 lm;
};
float D_GGX(float nh, float a) { float a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0; return a2 / (PI * d * d); }
float V_Smith(float nv, float nl, float a) {
    float a2 = a * a;
    return 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 1e-4);
}
vec3 F_Schlick(float c, vec3 f0) { return f0 + (max(vec3(0.0), 1.0 - f0)) * pow5(1.0 - c); }
vec3 specGGX(vec3 N, vec3 V, vec3 L, vec3 f0, float a) {
    vec3 H = normalize(V + L);
    float nl = sat(dot(N, L)), nv = max(dot(N, V), 1e-3);
    return F_Schlick(sat(dot(V, H)), f0) * (D_GGX(sat(dot(N, H)), max(a, 0.004)) * V_Smith(nv, nl, a) * nl);
}
vec3 envBRDF(vec3 f0, float rough, float nv) {      // split-sum approximation (Karis)
    vec4 r = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a004 = min(r.x * r.x, exp2(-9.28 * nv)) * r.x + r.y;
    vec2 ab = vec2(-1.04, 1.04) * a004 + r.zw;
    return f0 * ab.x + ab.y;
}
float skyCurve(float l)   { return l * l * (0.35 + 0.65 * l); }
float blockCurve(float l) { float d = 15.0 * (1.0 - l); return (1.0 / (1.0 + 0.22 * d * d) - 0.0198) * 1.02 * smoothstep(0.0, 0.25, l); }

vec3 minAmbient() {
#if defined DIM_NETHER
    vec3 c = toLinear(fogColor) * 0.6 + vec3(0.420, 0.330, 0.295);
    return c * (0.6 + 0.4 * MIN_LIGHT);
#elif defined DIM_END
    return vec3(0.13, 0.10, 0.19) * (0.6 + 0.4 * MIN_LIGHT);
#else
    return vec3(0.0042, 0.0050, 0.0068) * MIN_LIGHT;
#endif
}
float handLight(vec3 scenePos, vec3 N) {
#ifdef HANDHELD_LIGHT
    float lv = float(max(heldBlockLightValue, heldBlockLightValue2));
    if (lv < 0.5) return 0.0;
    vec3 d = -relativeEyePosition - scenePos + vec3(0.0, -0.3, 0.0);
    float r2 = dot(d, d), reach = lv * 1.0;
    float att = sq(sat(1.0 - r2 / (reach * reach))) / (1.0 + 0.35 * r2);
    return att * (0.35 + 0.65 * sat(dot(N, d * inversesqrt(r2)))) * lv / 15.0;
#else
    return 0.0;
#endif
}
vec3 handHue() {
    int id = heldBlockLightValue >= heldBlockLightValue2 ? heldItemId : heldItemId2;
    vec3 c = id >= ID_EMISSIVE ? emitColor(id) : warmLight;
    return c / max(c.r, max(c.g, c.b));
}

// shadow: coloured visibility. thick: occluder depth for translucency. gi: bounced radiance, ao: visibility
vec3 shadeDiffuse(Surface s, vec3 scenePos, vec3 V, vec3 shadow, float thick, vec3 gi, float ao) {
    vec3 L = lightDirW, sun = lightCol;
    float ndl = dot(s.N, L);
    vec3 E = vec3(0.0);
#ifndef DIM_NETHER
    float diff = sat(ndl);
    // Against a low sun one sees the back of every leaf, and edge on, where the highlight turns into a mirror and a meadow into a white sheet: leaves are too rough for that
    float leaf = s.sss > 0.0 ? smoothstep(0.15, 0.35, s.roughness) * smoothstep(0.2, 0.9, dot(-V, L)) : 0.0;
    E += sun * diff * shadow * (1.0 - 0.4 * leaf);
    if (s.sss > 0.0) {
        float through = exp(-thick * (2.2 / (s.sss * max(SUBSURFACE, 0.01)))) * s.sss * SUBSURFACE;
        float fw = 0.35 + 2.4 * phaseHG(dot(-V, L), 0.55) * PI;
        E += sun * through * fw * 0.36 * (1.0 - 0.6 * diff);
    }
#endif
    float skyl = skyCurve(s.lm.y);
#if defined DIM_OW
    E += skyAmbient(s.N) * skyl * ao;
#elif defined DIM_END
    E += skyAmbient(s.N) * ao;
#endif
    E += minAmbient() * PI * (0.75 + 0.25 * s.N.y) * ao;
    E += nightVision * vec3(0.25, 0.28, 0.35) * ao;
    float bl = blockCurve(s.lm.x);
    float bao = mix(ao, 1.0, 0.35 * s.lm.x);
    if (bl > 0.0) E += blockLightHue(scenePos, s.N) * bl * 9.0 * BLOCKLIGHT_STRENGTH * bao;
    float hl = handLight(scenePos, s.N);
    if (hl > 0.0) E += handHue() * hl * 16.0 * BLOCKLIGHT_STRENGTH;
    E *= 1.0 - darknessLightFactor * 0.8;

    vec3 col = s.albedo * (E / PI + gi) * (1.0 - s.metal * (1.0 - METAL_DIFFUSE));
    col += s.albedo * s.emission * 9.0 * EMISSION_STRENGTH;
#ifndef DIM_NETHER
    if (ndl > 0.0) col += sun * shadow * specGGX(s.N, V, L, s.F0, s.roughness) * (1.0 - 0.93 * leaf);
#endif
    return col;
}
#endif
