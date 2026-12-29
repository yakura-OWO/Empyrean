#ifndef SHADOW_GLSL
#define SHADOW_GLSL
uniform sampler2D shadowtex0, shadowtex1, shadowcolor0;
uniform usampler2D glassSampler;

const float SHADOW_Z = 0.25;
bool ownHand = false;       // set for the hand in the first person: the body of the player, whose arms swing, throws no shadow on it
bool ownBody(vec2 uv) { return ownHand && abs(texelFetch(shadowcolor0, ivec2(uv * vec2(textureSize(shadowcolor0, 0))), 0).a - 0.75) < 0.1; }
float shadowDistort(vec2 p) { return length(p) * 0.90 + 0.10; }
vec3 shadowClip(vec3 scenePos) {    // undistorted shadow clip space
    return (shadowProjection * (shadowModelView * vec4(scenePos, 1.0))).xyz;
}
vec3 shadowUV(vec3 c) {
    c.xy /= shadowDistort(c.xy);
    c.z *= SHADOW_Z;
    return c * 0.5 + 0.5;
}
float shadowZBlocks() { return abs(2.0 / (shadowProjection[2][2] * SHADOW_Z)); } // depth-buffer delta -> blocks
float shadowFade(vec3 scenePos) { return smoothstep(0.80, 0.97, length(scenePos.xz) / shadowDistance); }

// tint of translucent occluder; water is stored with alpha 0 and caustic gain in r
vec3 shadowTint(vec2 uv, float depthBlocks) {
    vec4 c = textureLod(shadowcolor0, uv, 0.0);
    if (c.a < 0.5) return exp(-waterExt * max(depthBlocks, 0.0) * 1.2) * mix(0.9, min(c.r * 4.0, 2.6), 0.75);
    uint d = texelFetch(glassSampler, ivec2(uv * float(min(shadowMapResolution, 2048))), 0).r;     // all panes on the way
    return d != 0u ? exp2(-vec3(d & 1023u, (d >> 10) & 1023u, d >> 20) / 32.0) : c.rgb * c.rgb;
}
vec3 shadowHardClip(vec3 c) {       // one tap, used by fog and forward passes
    vec3 uv = shadowUV(c);
    if (any(greaterThan(abs(uv - 0.5), vec3(0.5)))) return vec3(1.0);
    if (ownBody(uv.xy)) return vec3(1.0);
    float z = uv.z - 0.00015;
#ifdef COLORED_SHADOWS
    float z0 = textureLod(shadowtex0, uv.xy, 0.0).r;            // water and glass included: what is lit here needs no second look
    if (z <= z0) return vec3(1.0);
    if (z > textureLod(shadowtex1, uv.xy, 0.0).r) return vec3(0.0);
    return shadowTint(uv.xy, (uv.z - z0) * shadowZBlocks());
#else
    return vec3(step(z, textureLod(shadowtex1, uv.xy, 0.0).r));
#endif
}
vec3 shadowHard(vec3 scenePos) { return shadowHardClip(shadowClip(scenePos)); }
// PCSS. out sssDepth = average occluder thickness in blocks (for translucency)
vec3 shadowSoft(vec3 scenePos, vec3 n, float ndl, vec2 noise, out float sssDepth) {
    float dist = length(scenePos);
    vec3 c = shadowClip(scenePos);
    float df = shadowDistort(c.xy);
    float texel = 2.0 * shadowDistance / float(shadowMapResolution) * df;    // blocks per texel
    float radial = texel * df / 0.10;        // the distortion stretches texels far more along the radius than across it
    vec3 p = scenePos + n * max(texel * (1.2 + 1.6 * (1.0 - sat(ndl))), min(radial * (0.25 + 0.75 * sqrt(1.0 - sq(sat(ndl)))), 0.9));
    c = shadowClip(p);
    float zb = shadowZBlocks(), zRef = c.z * SHADOW_Z * 0.5 + 0.5;
    float u2c = shadowProjection[0][0];             // blocks -> clip
    float bias = 0.02 / zb;
    sssDepth = 0.0;
    if (max(abs(c.x), abs(c.y)) > 1.0) return vec3(1.0);

    float a0 = noise.x * TAU, j0 = noise.y;
    const int BN = 6;
    float bsum = 0.0, bcnt = 0.0, ssum = 0.0;
    float search = 0.9 * SHADOW_SOFTNESS;
    for (int i = 0; i < BN; i++) {
        // the first one straight ahead: thin leaves slip through a ring, and single pixels in their shadow stayed lit
        float r = i == 0 ? 0.0 : sqrt((float(i) + j0) / float(BN)), a = a0 + float(i) * 2.3999632;
        vec2 o = vec2(cos(a), sin(a)) * r * search * u2c;
        vec2 uv = (c.xy + o) / shadowDistort(c.xy + o) * 0.5 + 0.5;
        float z = ownBody(uv) ? 1.0 : textureLod(shadowtex0, uv, 0.0).r;
        float d = (zRef - z) * zb;
        ssum += max(d, 0.0);
        if (zRef - bias > z) { bsum += d; bcnt += 1.0; }
    }
    sssDepth = ssum / float(BN);
    if (ndl <= 0.0) return vec3(0.0);        // facing away: only the depth was of interest
    if (bcnt < 0.5) return vec3(1.0);
    float pen = clamp(bsum / bcnt * 0.024 * SHADOW_SOFTNESS * (1.0 + rainStrength * 3.0), max(texel * 1.6, 0.03), search);

    vec3 sum = vec3(0.0);
    float a1 = a0 + 1.7, j1 = fract(j0 + 0.381966);
    int taps = bcnt > float(BN) - 0.5 ? max(SHADOW_SAMPLES / 2, 4) : SHADOW_SAMPLES;
    for (int i = 0; i < taps; i++) {
        float r = sqrt((float(i) + j1) / float(taps)), a = a1 + float(i) * 2.3999632;
        vec2 o = vec2(cos(a), sin(a)) * r * pen * u2c;
        vec2 uv = (c.xy + o) / shadowDistort(c.xy + o) * 0.5 + 0.5;
        float z = zRef - bias - r * pen * 0.35 / zb;
        if (ownBody(uv)) { sum += 1.0; continue; }         // nothing lies between the body and the sun, or that would be in the map
#ifdef COLORED_SHADOWS
        float z0 = textureLod(shadowtex0, uv, 0.0).r;
        if (z <= z0) sum += 1.0; else if (z <= textureLod(shadowtex1, uv, 0.0).r) sum += shadowTint(uv, (z - z0) * zb);
#else
        sum += step(z, textureLod(shadowtex1, uv, 0.0).r);
#endif
    }
    return sum / float(taps);
}
#endif
