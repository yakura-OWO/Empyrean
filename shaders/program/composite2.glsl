// Temporal anti-aliasing (variance clipping, Catmull-Rom history)
#define FULL_SIZE
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex5;
#include "/lib/depth.glsl"
#include "/lib/show.glsl"
layout(r32ui) uniform uimage2D fireImg;
/* RENDERTARGETS: 0,5 */
layout(location = 0) out vec4 outCol;
layout(location = 1) out vec4 outHist;

vec3 tm(vec3 c)  { return c / (1.0 + luma(c)); }
vec3 itm(vec3 c) { return c / max(1.0 - luma(c), 1e-4); }
vec3 toY(vec3 c) { return vec3(dot(c, vec3(0.25, 0.5, 0.25)), dot(c, vec3(0.5, 0.0, -0.5)), dot(c, vec3(-0.25, 0.5, -0.25))); }
vec3 fromY(vec3 c) { return vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z); }

vec3 historyCR(vec2 uv) {
    vec2 p = uv * viewSize, c = floor(p - 0.5) + 0.5, f = p - c;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w12 = w1 + w2, t0 = (c - 1.0) * texelSize, t3 = (c + 2.0) * texelSize, t12 = (c + w2 / w12) * texelSize;
    vec3 r = textureLod(colortex5, vec2(t12.x, t0.y), 0.0).rgb * w12.x * w0.y
           + textureLod(colortex5, vec2(t0.x, t12.y), 0.0).rgb * w0.x * w12.y
           + textureLod(colortex5, t12, 0.0).rgb * w12.x * w12.y
           + textureLod(colortex5, vec2(t3.x, t12.y), 0.0).rgb * w3.x * w12.y
           + textureLod(colortex5, vec2(t12.x, t3.y), 0.0).rgb * w12.x * w3.y;
    float w = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
    return max(r / w, 0.0);
}
// Fireworks come on top of the finished picture and never enter the history. Every pixel empties its place for the next frame
vec3 fireworks() {
    ivec4 n = showCount(); if (n.x + n.y == 0) return vec3(0.0);
    vec3 c; ivec2 p = ivec2(gl_FragCoord.xy); for (int k = 0; k < 3; k++) { ivec2 q = ivec2(p.x, p.y + k * int(outSize.y)); uint v = imageLoad(fireImg, q).r; c[k] = float(v) / 1024.0; if (v != 0u) imageStore(fireImg, q, uvec4(0u)); }
    if (isEyeInWater == 0) for (int i = 0; i < n.x; i++) {          // the flash of the burst
        vec4 a = showTexel(ivec2(i, SHELL_ROW)); float age = frameTimeCounter - a.w; if (age > 0.45) continue;
        vec3 v = sceneToView(showScene(a.xyz)); if (v.z > -1.0) continue;
        Shell s = shellAt(i); vec2 d = (texcoord * 2.0 - 1.0 - projDiv(gbufferProjection, v).xy) * v.z / vec2(gbufferProjection[0][0], gbufferProjection[1][1]); float r = length(d) / (0.55 + 5.0 * age);
        if (linDepth(depth1(texcoord)) > -v.z * 0.98 || depth1(texcoord) >= SKY_D) c += mix(s.hue, vec3(1.0, 0.90, 0.76), 0.75) / float(s.n) * (exp(-age * 16.0) * (22.0 * exp(-r * r * 2.0) + 0.9 / (1.0 + r * r * r)));
    }
    return c;
}
void main() {
#if defined UPSCALER
    vec3 cur = sanitize(texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb);         // the mod has just put the finished picture there
#elif defined TAA
    // the pixel of this frame that covers the place, and how far from it that one was drawn. Without upscaling it is just the same pixel
    vec2 at = drawScale < 1.0 ? (texcoord + taaJitter(frameCounter)) * renderSize : gl_FragCoord.xy;
    ivec2 mx = ivec2(renderSize) - 1, px = clamp(ivec2(at), ivec2(0), mx);
    vec3 cur = texelFetch(colortex0, px, 0).rgb; float near1 = 1.0;
    float dmin = SKY_D; ivec2 dp = px;
    vec3 m1 = vec3(0.0), m2 = vec3(0.0); vec4 sharp = vec4(0.0), smooth1 = vec4(0.0);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        ivec2 q = clamp(px + ivec2(x, y), ivec2(0), mx);
        float d = depth0(q);
        if (d < dmin) { dmin = d; dp = q; }
        vec3 c = toY(tm(texelFetch(colortex0, q, 0).rgb));
        m1 += c; m2 += c * c;
        if (drawScale < 1.0) {
            vec2 o = vec2(q) + 0.5 - at; float r2 = dot(o, o); sharp += vec4(c, 1.0) * exp(-r2 * 2.3 / (drawScale * drawScale)); smooth1 += vec4(c, 1.0) * exp(-r2 * 2.3);
        }
    }
    m1 /= 9.0;
    vec3 sd = sqrt(max(m2 / 9.0 - m1 * m1, 0.0));
    vec2 vel = moved((vec2(dp) + 0.5) / renderSize + taaJitter(frameCounter), dmin);
    vec2 puv = texcoord - vel;
    if (drawScale < 1.0) { near1 = min(sharp.a, 1.0); cur = itm(max(fromY(smooth1.rgb / smooth1.a), 0.0)); }         // near1: how much this frame knows about this very place
    vec3 res = cur;
    // The history also counts how many frames it goes back, below zero where the hand was. Where the hand comes or goes nothing of it is of use, and grass would let its shape through
    bool hand = dmin < 0.56; float age = 0.0;
    if (all(greaterThan(puv, vec2(0.0))) && all(lessThan(puv, vec2(1.0))) && frameCounter > 1) {
        float was = texelFetch(colortex5, ivec2(puv * viewSize), 0).a;
        if (!hand && was < 0.0) for (int i = 0; i < 8; i++) { ivec2 o = ivec2(i % 3 - 1, i / 3 - 1); if (i == 4) o = ivec2(1); if (depth0(clamp(px + o * 3, ivec2(0), mx)) < 0.56) hand = true; }          // the edge of a hand at rest: the jitter alone moves it
        if (hand == was < 0.0) age = abs(was);
        vec3 h = toY(tm(sanitize(historyCR(puv))));
        float spd = length(vel * viewSize);
        vec3 e = sd * mix(2.2, 1.35, sat(spd * 0.25)) + 1e-4, dlt = h - m1;       // more patience while the view rests: fine detail would flicker
        vec3 a = abs(dlt / e);
        float k = max(a.x, max(a.y, a.z));
        if (k > 1.0) h = m1 + dlt / k;
        float w = mix(0.06, 0.14, sat(spd * 0.06));
        if (hand) w = mix(0.10, 0.35, smoothstep(0.5, 1.2, k));         // the hand moves in ways nobody tells: trust the new picture where the old one no longer fits
        w = max(w, 1.0 / (age + 1.0));
        if (age < 1.0) res = cur;
        else if (drawScale < 1.0) res = itm(max(fromY(mix(h, sharp.rgb / max(sharp.a, 1e-5), min(w * near1 * 1.6, 1.0))), 0.0));
        else res = itm(max(fromY(mix(h, toY(tm(cur)), w)), 0.0));
    }
    cur = sanitize(res); float mark = min(age + 1.0, 32.0) * (hand ? -1.0 : 1.0);
#else
    vec3 cur = textureLod(colortex0, inPart(texcoord), 0.0).rgb;
#endif
#if defined UPSCALER || !defined TAA
    float mark = 1.0;
#endif
    outCol = vec4(cur + fireworks(), 1.0);
    outHist = vec4(cur, mark);
}
#endif
