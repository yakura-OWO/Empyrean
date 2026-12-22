// Bloom tile atlas (six octaves) in colortex9; alpha carries the adapted exposure.
// BLOOM_H: down-sample + horizontal blur from scene mips.  otherwise: vertical blur of the atlas
#define FULL_SIZE
#include "/lib/common.glsl"
#include "/lib/bloomtiles.glsl"
uniform sampler2D colortex0, colortex9;
#ifdef BLOOM_H
const bool colortex0MipmapEnabled = true;
#endif
#ifdef VSH
out vec2 texcoord;
flat out float expo;
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    expo = 1.0;
#ifdef BLOOM_H
#ifdef AUTO_EXPOSURE
    float lod = log2(max(viewWidth, viewHeight) / 12.0);
    float acc = 0.0, ws = 0.0;
    for (int y = 0; y < 9; y++) for (int x = 0; x < 12; x++) {
        vec2 p = (vec2(x, y) + 0.5) / vec2(12.0, 9.0);
        float w = exp(-dot((p - 0.5) * 2.0, (p - 0.5) * 2.0) * 1.1);
        acc += log2(max(luma(textureLod(colortex0, p, lod - 1.0).rgb), 1e-4)) * w; ws += w;
    }
    float avg = exp2(acc / ws);
    float target = clamp(0.285 / pow(avg + 0.004, 0.80), 0.055, 2.9);
    float prev = texelFetch(colortex9, ivec2(1), 0).a;
    if (!(prev > 0.0) || prev > 1.0e3 || frameCounter < 8) prev = target;
    float spd = target < prev ? 2.2 : 0.9;         // eyes adapt faster to bright light
    expo = exp2(mix(log2(prev), log2(target), 1.0 - exp(-max(frameTime, 0.001) * spd)));
#else
    expo = 0.16;
#endif
#endif
}
#endif
#ifdef FSH
in vec2 texcoord;
flat in float expo;
/* RENDERTARGETS: 9 */
layout(location = 0) out vec4 outBloom;
void main() {
    const float w[4] = float[4](0.26, 0.21, 0.11, 0.05);
#ifdef BLOOM_H
    vec3 acc = vec3(0.0);
    for (int l = 1; l <= BLOOM_TILES; l++) {
        vec4 t = bloomTile(l);
        vec2 uv = (texcoord - t.xy) / t.zw;
        if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) continue;
        float st = exp2(float(l)) / viewWidth;
        for (int i = -3; i <= 3; i++) {
            vec2 q = clamp(uv + vec2(float(i) * st, 0.0), vec2(0.0), vec2(1.0));
            acc += min(textureLod(colortex0, q, float(l)).rgb, vec3(120.0)) * w[abs(i)];
        }
    }
    outBloom = vec4(sanitize(acc), expo);
#else
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec4 c0 = texelFetch(colortex9, px, 0);
    vec3 acc = vec3(0.0);
    for (int l = 1; l <= BLOOM_TILES; l++) {
        vec4 t = bloomTile(l);
        vec2 uv = (texcoord - t.xy) / t.zw;
        if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) continue;
        vec2 lo = t.xy * viewSize, hi = (t.xy + t.zw) * viewSize - 1.0;
        for (int i = -3; i <= 3; i++)
            acc += texelFetch(colortex9, ivec2(px.x, clamp(px.y + i, int(ceil(lo.y)), int(hi.y))), 0).rgb * w[abs(i)];
    }
    outBloom = vec4(sanitize(acc), c0.a);
#endif
}
#endif
