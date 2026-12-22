// Exposure, bloom, lens effects, tone mapping and grading -> display-referred colour
#define FULL_SIZE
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
// The sheet of water that is left on the eyes: it bends the whole picture in rolling waves and calms down within about a second. k runs from 1 to 0
vec3 lensWater(vec2 uv, float k) {
    float t = frameTimeCounter, a = k * k * (3.0 - 2.0 * k); vec2 p = uv * vec2(aspectRatio, 1.0) + vec2(0.0, t * 0.22);         // it runs down
    vec4 n0 = textureLod(noisetex, p * vec2(0.110, 0.060) + t * 0.010, 0.0), n1 = textureLod(noisetex, p * vec2(0.235, 0.120) - t * 0.017, 0.0);
    float w = sin(p.x * 17.0 + n0.r * 16.0 + t * 3.1) * 0.55 + sin(p.x * 31.0 - n1.r * 19.0 - t * 4.3 + p.y * 9.0) * 0.30 + (n1.g - 0.5) * 1.2, v = sin(p.y * 13.0 + n0.g * 17.0 - t * 2.3) * 0.5 + (n1.r - 0.5);
    vec2 o = vec2(v * 0.010, w * 0.024) * a, at = clamp(uv + o * smoothstep(vec2(0.0), vec2(0.06), uv) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - uv), 0.002, 0.998), d = vec2(0.0022, 0.0040) * a;
    return (textureLod(colortex0, at, 0.0).rgb * 2.0 + textureLod(colortex0, clamp(at + d, 0.002, 0.998), 0.0).rgb + textureLod(colortex0, clamp(at - d, 0.002, 0.998), 0.0).rgb) * 0.25;
}
#endif
void main() {
    vec3 c = texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb;
#ifdef WET_LENS
    float wetK = isEyeInWater == 0 ? wetLens : 0.0;
    if (wetK > 0.01) c = lensWater(texcoord, wetK);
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
