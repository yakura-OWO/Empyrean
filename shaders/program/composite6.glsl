// Exposure, bloom, lens effects, tone mapping and grading -> display-referred colour
#include "/lib/common.glsl"
#include "/lib/bloomtiles.glsl"
#include "/lib/tonemap.glsl"
uniform sampler2D colortex0, colortex9;
#include "/lib/depth.glsl"
#ifdef VSH
out vec2 texcoord;
flat out float expo;
flat out vec3 sunUV;      // xy screen, z visibility
flat out vec3 flareCol;
#include "/lib/skymap.glsl"
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    expo = texelFetch(colortex9, ivec2(1), 0).a * EXPOSURE;
    sunUV = vec3(0.0); flareCol = vec3(0.0);
#if defined LENS_FLARE && defined DIM_OW
    vec3 sv = normalize(sunPosition);
    if (sv.z < -0.1 && isEyeInWater == 0) {
        vec4 c = gbufferProjection * vec4(sv * 100.0, 1.0);
        sunUV.xy = c.xy / c.w * 0.5 + 0.5;
        float vis = 0.0;
        for (int i = 0; i < 16; i++) {
            float a = float(i) * 2.3999632, r = sqrt(float(i) / 16.0) * 0.012;
            vec2 q = sunUV.xy + vec2(cos(a) / aspectRatio, sin(a)) * r;
            if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0))))
                vis += step(SKY_D, depth1(q)) * step(60.0, luma(textureLod(colortex0, q, 0.0).rgb) * 3.0);
        }
        sunUV.z = vis / 16.0 * (1.0 - rainStrength);
        flareCol = skyData(1) / sunlightScale;
    }
#endif
}
#endif
#ifdef FSH
in vec2 texcoord;
flat in float expo;
flat in vec3 sunUV;
flat in vec3 flareCol;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;

vec3 tileFetch(int l, vec2 uv) {        // bicubic B-spline
    vec4 t = bloomTile(l);
    vec2 res = viewSize * t.zw, p = uv * res - 0.5, i = floor(p), f = p - i;
    vec2 f2 = f * f, f3 = f2 * f;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, w2 = 1.0 - w0 - w1 - w3;
    vec2 g0 = w0 + w1, g1 = w2 + w3, h0 = i - 0.5 + w1 / g0, h1 = i + 1.5 + w3 / g1;
    vec2 lo = vec2(1.0), hi = res - 1.0;
    h0 = clamp(h0 + 0.0, lo, hi); h1 = clamp(h1 + 0.0, lo, hi);
    vec2 b = t.xy, k = texelSize;
    return (textureLod(colortex9, b + vec2(h0.x, h0.y) * k, 0.0).rgb * g0.x + textureLod(colortex9, b + vec2(h1.x, h0.y) * k, 0.0).rgb * g1.x) * g0.y
         + (textureLod(colortex9, b + vec2(h0.x, h1.y) * k, 0.0).rgb * g0.x + textureLod(colortex9, b + vec2(h1.x, h1.y) * k, 0.0).rgb * g1.x) * g1.y;
}
vec3 lensFlare(vec2 uv) {
    vec3 acc = vec3(0.0);
    vec2 asp = vec2(aspectRatio, 1.0), c = (uv - 0.5) * asp, s = (sunUV.xy - 0.5) * asp;
    for (int i = 0; i < 6; i++) {
        float k = float[6](-0.35, -0.62, -0.95, 0.38, -1.35, 0.68)[i], r = float[6](0.045, 0.075, 0.12, 0.030, 0.20, 0.055)[i];
        vec3 t = vec3[6](vec3(0.4, 0.8, 1.0), vec3(1.0, 0.6, 0.3), vec3(0.4, 1.0, 0.6), vec3(1.0, 0.8, 0.4), vec3(0.6, 0.5, 1.0), vec3(0.5, 0.9, 1.0))[i];
        float d = length(c - s * k) / r;
        acc += t * smoothstep(1.0, 0.80, d) * (0.25 + 0.75 * d * d) * 0.0055;
    }
    vec2 q = c - s; float l = length(q);
    acc += vec3(1.0, 0.75, 0.5) * exp(-abs(q.y) * 170.0) * exp(-abs(q.x) * 2.4) * 0.045;             // anamorphic streak
    vec3 halo = exp(-sq((vec3(0.385, 0.395, 0.405) - l) * 60.0)) * 0.008;
    acc += halo;
    return acc * flareCol * sunUV.z;
}
#ifdef WET_LENS
uniform float wetLens;          // 1 under water, runs down to 0 after surfacing
uniform sampler2D noisetex;
// film of water that runs off the lens
vec2 lensWater(vec2 uv, float k) {
    vec2 p = uv * vec2(aspectRatio, 1.0), o = vec2(0.0); float t = frameTimeCounter;
    vec2 e = vec2(0.004, 0.0), q = p * vec2(0.36, 0.045) + vec2(0.0, t * 0.17 + k * 0.5);
    float h = textureLod(noisetex, q, 0.0).r;
    o += vec2(textureLod(noisetex, q + e.xy, 0.0).r - h, textureLod(noisetex, q + e.yx, 0.0).r - h) * vec2(0.20, 0.05) * smoothstep(0.25, 0.9, k);
    for (int i = 0; i < 2; i++) {       // drops that stay behind a little longer
        vec2 g = p * (9.0 + 7.0 * float(i)), c = floor(g); float a = hash12(c + 3.0 + float(i) * 17.0), b = hash12(c + 41.0);
        vec2 d = fract(g) - 0.5 - (vec2(b, fract(a * 9.0)) - 0.5) * 0.5; float r = (0.10 + 0.20 * b) * step(0.72, a) * smoothstep(0.0, 0.5, k - 0.25 * fract(b * 5.0)), l = length(d);
        if (l < r) o -= d * (1.0 - l / r) * 0.10;
    }
    return o;
}
#endif
void main() {
    vec3 c = texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb;
#ifdef WET_LENS
    float wetK = isEyeInWater == 0 ? wetLens : 0.0;
    if (wetK > 0.01) c = textureLod(colortex0, clamp(texcoord + lensWater(texcoord, wetK), 0.002, 0.998), 0.0).rgb;
#endif
    if (BLOOM > 0.0) {
        vec3 b = vec3(0.0); float ws = 0.0;
        for (int l = 1; l <= BLOOM_TILES; l++) {
            float w = exp2(-float(l - 1) * 0.35);
            b += tileFetch(l, texcoord) * w; ws += w;
        }
        float amt = 0.055 * BLOOM * (1.0 + rainStrength * 0.8 + (isEyeInWater == 1 ? 1.5 : 0.0));
        c = mix(c, b / ws, sat(amt));
    }
    c *= expo;
#if defined LENS_FLARE && defined DIM_OW
    if (sunUV.z > 0.0) c += lensFlare(texcoord);
#endif
    vec2 vq = (texcoord - 0.5) * vec2(mix(1.0, aspectRatio, 0.5), 1.0);
    c *= mix(1.0, 1.0 / sq(1.0 + dot(vq, vq) * 0.75), VIGNETTE);
    // rod vision: dim scenes lose colour and drift to blue
    float lum = luma(c) / max(expo, 1e-4);
    float scot = smoothstep(0.035, 0.0005, lum) * 0.50;
#ifndef DIM_OW
    scot = 0.0;
#endif
    c = mix(c, luma(c) * vec3(0.74, 0.95, 1.40), scot);
    c = tonemapDisplay(c);
    c = mix(vec3(luma(c)), c, SATURATION);
    c = (c - 0.45) * CONTRAST + 0.45;
    outCol = vec4(sat(c), 1.0);
}
#endif
