// Fireworks: adds up all stars and sparks in the air in fireImg, three times as high as the screen: red, green, blue. composite2 puts them into the
// finished picture: what TAA saw of such small and fast points would be lost or smeared
#define FULL_SIZE
#include "/lib/common.glsl"
layout(local_size_x = 128) in;
const ivec3 workGroups = ivec3(2112, 1, 1);         // STAR_GROUPS + FLIGHTS * FLIGHT_GROUPS
layout(r32ui) uniform uimage2D fireImg;
uniform sampler2D colortex3, colortex14;
#include "/lib/depth.glsl"
#include "/lib/stars.glsl"
#define FIRE_ONE 1024.0
// A soft round spot. What is smaller than a pixel gets as much fainter as it covers less of it
void splat(vec3 scene, float size, vec3 c) {
    vec3 v = sceneToView(scene); float z = -v.z; if (z < 0.3) return;
    vec2 at = (projDiv(gbufferProjection, v).xy * 0.5 + 0.5) * outSize; if (any(lessThan(at, vec2(-8.0))) || any(greaterThan(at, outSize + 8.0))) return;
    float r = size * gbufferProjection[1][1] * 0.5 * outSize.y / z, least = 0.60 * outSize.y / 1080.0; c *= clamp(sq(r / least), 0.16, 1.0) * smoothstep(0.3, 3.0, z); r = clamp(r, least, 6.5);
    // is anything in front of it? Panes let it through, water does not
    ivec2 q = ivec2(clamp(at / outSize, 0.0, 0.9999) * renderSize); float d = depth1(q); if (d < SKY_D && linDepth(d) < z) return;
    float dw = abs(texelFetch(colortex14, q, 0).r); if (texelFetch(colortex3, q, 0).a > 0.5 && dw < d && linDepth(dw) < z) return;
    int n = int(ceil(r * 1.7)); ivec2 m = ivec2(floor(at));
    for (int y = -n; y <= n; y++) for (int x = -n; x <= n; x++) {
        ivec2 p = m + ivec2(x, y); if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, ivec2(outSize)))) continue;
        vec2 o = vec2(p) + 0.5 - at; float w = exp(-dot(o, o) / (r * r)); if (w < 0.03) continue; uvec3 u = uvec3(min(c * w, 400.0) * FIRE_ONE + 0.5);
        for (int k = 0; k < 3; k++) if (u[k] > 0u) imageAtomicAdd(fireImg, ivec2(p.x, p.y + k * int(outSize.y)), u[k]);
    }
}
void main() {
    int g = int(gl_WorkGroupID.x), i = int(gl_LocalInvocationID.x); ivec4 n = showCount(); if (n.x + n.y == 0 || isEyeInWater > 0) return;
    vec3 p, c; float size;
    if (g >= STAR_GROUPS) {
        g -= STAR_GROUPS; int k = g / FLIGHT_GROUPS; if (k >= n.y || showTexel(ivec2(k, FLIGHT_ROW + 2)).w > 0.5) return;
        Flight f = flightAt(k); if (f.t - f.end > 1.4) return; if (rocketSpark(f, k, i + g % FLIGHT_GROUPS * 128, p, size, c)) splat(p, size, c); return;
    }
    if (g >= n.z) return;
    for (int k = 0; k < n.x; k++) {
        int first = int(showTexel(ivec2(k, SHELL_ROW + 4)).w + 0.5), many = int(showTexel(ivec2(k, SHELL_ROW + 5)).w + 0.5); if (g < first || g >= first + many) continue;
        Shell s = shellAt(k); Star o = starOf(s, g - first); if (starSpark(s, o, i, 1, p, size, c)) splat(p, size, c); return;
    }
}
