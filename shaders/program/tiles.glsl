// Pictures of the fireworks for whatever mirrors them, see showMirror() in mirror.glsl. Each burst gets a square of tileImg, seen from the side of the viewer and
// without perspective. TILE_STEP 0 adds up the stars in burstImg, 1 makes a picture of the sums, 2 two smaller, softer ones for rough water
#include "/lib/common.glsl"
#if TILE_STEP == 0
layout(local_size_x = 128) in;
const ivec3 workGroups = ivec3(2048, 1, 1);
layout(r32i) uniform iimage2D burstImg;
#include "/lib/stars.glsl"
void main() {
    int g = int(gl_WorkGroupID.x), i = int(gl_LocalInvocationID.x); ivec4 n = showCount(); if (g >= n.z || (i >= HEAD && i >= HEAD + 52)) return;
    for (int k = 0; k < n.x; k++) {
        int first = int(showTexel(ivec2(k, SHELL_ROW + 4)).w + 0.5), many = int(showTexel(ivec2(k, SHELL_ROW + 5)).w + 0.5); if (g < first || g >= first + many) continue;
        Shell s = shellAt(k); if (s.tile < 0) return; Star o = starOf(s, g - first); vec3 p, c; float size; if (!starSpark(s, o, i, 2, p, size, c)) return;
        Tile t = tileOf(s); vec2 at = (vec2(dot(p - t.c, t.x), dot(p - t.c, t.y)) / t.size * 0.5 + 0.5) * float(TILE_N) - 0.5; float texel = 2.0 * t.size / float(TILE_N), least = max(length(t.c), 8.0) * 0.00125;          // as large as it looks from here: see splat()
        c *= (i < HEAD ? 1.0 : 2.0) * PI * sq(max(size, least)) * clamp(sq(size / least), 0.16, 1.0) / sq(texel); ivec2 m = ivec2(floor(at)); vec2 f = at - vec2(m);
        for (int q = 0; q < 4; q++) {
            ivec2 e = ivec2(q & 1, q >> 1), h = m + e; if (any(lessThan(h, ivec2(1))) || any(greaterThanEqual(h, ivec2(TILE_N - 1)))) continue; float w = (e.x == 1 ? f.x : 1.0 - f.x) * (e.y == 1 ? f.y : 1.0 - f.y);
            ivec3 u = ivec3(min(c * w, 400.0) * 1024.0 + 0.5); h += ivec2(s.tile & 3, s.tile >> 2) * TILE_N; for (int j = 0; j < 3; j++) if (u[j] > 0) imageAtomicAdd(burstImg, ivec2(h.x, 64 + j * 512 + h.y), u[j]);
        }
        return;
    }
}
#elif TILE_STEP == 1
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(64, 64, 1);
layout(r32i) uniform iimage2D burstImg;
layout(rgba16f) writeonly uniform image2D tileImg;
#include "/lib/show.glsl"
void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy); if ((p.y >> 7) * 4 + (p.x >> 7) >= showCount().w) return;
    vec3 c; for (int k = 0; k < 3; k++) { ivec2 q = ivec2(p.x, 64 + k * 512 + p.y); int v = imageLoad(burstImg, q).r; c[k] = float(v) / 1024.0; if (v != 0) imageStore(burstImg, q, ivec4(0)); }
    imageStore(tileImg, p, vec4(min(c, 6.0e4), 0.0));
}
#else
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(32, 48, 1);
layout(rgba16f) uniform image2D tileImg;
#include "/lib/show.glsl"
void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy); bool half1 = p.y < 256; if (!half1) p.y -= 256; int n = half1 ? 64 : 32, step1 = TILE_N / n; if (p.x >= n * 4 || p.y >= n * 4) return;
    ivec2 t = p / n, q = p % n; if (t.y * 4 + t.x >= showCount().w) return;
    vec3 c = vec3(0.0); float sum = 0.0; vec2 mid = (vec2(q) + 0.5) * float(step1) - 0.5; int r = half1 ? 2 : 5;
    for (int y = -r; y <= r; y++) for (int x = -r; x <= r; x++) {
        ivec2 a = ivec2(floor(mid + 0.5)) + ivec2(x, y); vec2 o = vec2(a) - mid; float w = exp(-dot(o, o) / (half1 ? 2.2 : 10.0)); sum += w; if (any(lessThan(a, ivec2(0))) || any(greaterThanEqual(a, ivec2(TILE_N)))) continue;
        c += imageLoad(tileImg, t * TILE_N + a).rgb * w;
    }
    imageStore(tileImg, ivec2(512, half1 ? 0 : 256) + p, vec4(c / sum, 0.0));
}
#endif
