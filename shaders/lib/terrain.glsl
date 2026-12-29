#ifndef TERRAIN_GLSL
#define TERRAIN_GLSL
// Realistic ground and building materials, drawn over the colours of whatever resource pack is loaded.
// Patterns live in world space, so they never repeat per block. Needs noisetex, gtexture and blocks.glsl.
#ifdef EDGE_BLEND
uniform usampler3D voxelSampler;
uniform sampler3D spriteTop, spriteSide;
#endif

#if defined INTERACTION && defined COLORED_LIGHT
#define PRINTS
// Tracks in loose ground around the camera, written by shadowcomp1: 16 texels per block, every texel belongs to the same spot
// of a 32 block pattern wherever the camera goes. r: 1 on the path, 0 at 0.75 blocks from it, g: height of the ground, b: how much is left.
// Read with a quadratic spline, plain bilinear filtering shows its texels as ribs on the slopes
uniform sampler2D printSampler;
vec2 trackAt(vec3 scene) {
    vec2 t = (mod(floor(cameraPosition.xz), 32.0) + fract(cameraPosition.xz) + scene.xz) * 16.0, f = fract(t) - 0.5; ivec2 i = ivec2(floor(t)); float y = scene.y + cameraPosition.y; vec3 d = vec3(0.0);
    vec2 w[3] = vec2[3](0.5 * (0.5 - f) * (0.5 - f), 0.75 - f * f, 0.5 * (0.5 + f) * (0.5 + f));
    for (int k = 0; k < 9; k++) { ivec2 o = ivec2(k % 3, k / 3); vec3 s = texelFetch(printSampler, (i + o - 1) & 511, 0).rgb; if (s.b > 0.0 && abs(s.g - y) < 0.4) d += vec3(s.r, s.b, 1.0) * w[o.x].x * w[o.y].y; }
    return vec2(d.x, d.y / max(d.z, 1e-3));
}
// flat floor, slopes as steep as loose ground holds, and what was pushed out of the way as a bank on both sides
#define TRACK_DEEP 0.12
float trackHeight(vec3 scene) {
    vec2 t = trackAt(scene); float d = (1.0 - t.x) * 0.75;
    return t.x < 0.005 ? 0.0 : (0.045 * smoothstep(0.30, 0.49, d) * (1.0 - smoothstep(0.50, 0.74, d)) - TRACK_DEEP * (1.0 - smoothstep(0.16, 0.46, d))) * t.y;
}
#endif
// World coordinates are wrapped every 128 blocks: far from the origin floats are too coarse for fine grain.
// Scales rounded to 1/128 keep the patterns seamless across the wrap.
#define WRAP 128.0
#define K(s) (floor((s) * WRAP + 0.5) / WRAP)
bool isGround(int id) { return isNatural(id) || id == ID_SAND || id == ID_SNOW; }
#ifdef CUTOUT_PASS      // none of these among grass, leaves and plants
bool isOre(int id) { return false; }
#else
bool isOre(int id) { return id >= ID_ORE && id <= 139 && id != 138; }
#endif
bool isMineral(int id) { return id == ID_LAPIS || id == ID_MINERAL || id == 102 || id == 138; }
// Size of a pixel on the surface. Leaning towards its short side keeps floors and side walls detailed when they are
// seen at an angle; the long side alone would treat them as if they were far away.
float footprint(vec2 q) { float a = length(dFdx(q)), b = length(dFdy(q)); return pow(max(min(a, b), 1e-5), 0.72) * pow(max(max(a, b), 1e-5), 0.28) * drawScale; }
// keeps every line of its sprite: smooth, without warping it
bool isDrawn(int id) {
#ifdef WORN_METAL
    if (id == ID_COPPER) return true;          // cut, chiselled: lines and pictures sunk into worn copper
#endif
    return (id >= ID_GLAZED && id <= ID_HAY) || id == ID_MARBLE_CUT || isGlowing(id);
}
#ifdef CUTOUT_PASS
bool isCrafted(int id) { return false; }
#else
bool isCrafted(int id) { return id == ID_LOG || id == ID_WOOD || id == ID_MASONRY || id == ID_PLASTER || id == ID_SANDSTONE || isSlab(id) || id == ID_TERRACOTTA || id == ID_STRIPPED || id == ID_WOOL || isDrawn(id) || isMineral(id); }
#endif
// Noise as large as a pixel sees it. s: repeats per block along the finer axis, gPx: size of the pixel in blocks.
// Detail averages out by itself this way and can stay until it really is too small to see: surfaces look the same from near and far
uniform sampler2D noiseLod;        // sizes 128 to 4, see tools/generate.py
float gPx = 0.001;
vec4 nzHalved(vec2 p, int k) {     // the noise halved k times, 1 to 6
    float n = float(256 >> k); vec2 o = k == 1 ? vec2(1.0) : vec2(131.0, 129.0 - 2.0 * n + 2.0 * float(k - 2));
    return textureLod(noiseLod, (fract(p) * n + o) / vec2(196.0, 134.0), 0.0);
}
vec4 nz(vec2 p, float s) { return gPx * s < 0.0064 ? textureLod(noisetex, p, 0.0) : nzHalved(p, int(min(log2(gPx * s * 256.0) + 0.3, 6.0))); }
float cellVis(float s) { return 1.0 - smoothstep(0.22, 0.70, gPx * s); }        // cells, s of them per block
#ifdef WORN_METAL
#define MZ(p, s) nz(p, s)
#include "/lib/metal.glsl"
#endif
float spriteLod(vec2 halfSize) { vec2 n = halfSize * vec2(textureSize(gtexture, 0)) * 2.0; return log2(max(min(n.x, n.y), 1.0)); }     // one texel covers the sprite

// Sprite without visible pixels: the colours of neighbouring texels meet in a band of the given width, wrapped at the border.
// q: position on the face in blocks. Narrow bands keep joints and boards crisp, wide ones hide the pixels of natural ground
vec3 smoothSprite(vec2 mid, vec2 halfSize, vec2 q, vec2 warp, float px, float band) {
    vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(halfSize * as * 2.0 + 0.5), 1.0), t = fract(q + warp / n) * n - 0.5;
    float lod = log2(max(px * n.x, 1e-4));
    if (lod > 0.5) {        // stay clear of the neighbouring sprites, which bleed in at lower resolutions
        lod = min(lod, 4.0); vec2 lim = max(1.0 - exp2(ceil(lod)) / n, vec2(0.0));
        return toLinear(textureLod(gtexture, mid + clamp(fract(q) * 2.0 - 1.0, -lim, lim) * halfSize, lod).rgb);
    }
    ivec2 b = ivec2(floor((mid - halfSize) * as + 0.5)), i = ivec2(floor(t)), m = ivec2(n);
    vec2 f = smoothstep(0.5 - band, 0.5 + band, t - vec2(i));
    ivec2 i0 = (i + m) % m, i1 = (i + 1) % m;
    vec3 c = mix(mix(texelFetch(gtexture, b + i0, 0).rgb, texelFetch(gtexture, b + ivec2(i1.x, i0.y), 0).rgb, f.x),
                 mix(texelFetch(gtexture, b + ivec2(i0.x, i1.y), 0).rgb, texelFetch(gtexture, b + i1, 0).rgb, f.x), f.y);
    return toLinear(c);
}
vec4 detail(vec2 p, float w, float s) { return w > 0.0 ? mix(vec4(0.5), nz(p, s), w) : vec4(0.5); }
vec2 grassUV(vec2 q, float a, vec2 s) { float c = cos(a), n = sin(a); return vec2(dot(q, vec2(K(c * s.x), K(-n * s.x))), dot(q, vec2(K(n * s.y), K(c * s.y)))); }
// cells of pebbles / cobbles. x: distance to the gap, y: random value of the stone
vec3 stones(vec2 p, float period) {
    vec2 c = floor(p), id = c; float d1 = 81.0, d2 = 81.0;         // compared as squares: two roots instead of nine
    for (int i = 0; i < 9; i++) {
        vec2 k = c + vec2(i % 3 - 1, i / 3 - 1), w = cellOf(k, vec2(period)), r = k + 0.12 + 0.76 * vec2(hash12(w + 3.7), hash12(w + 41.3)) - p;
        float l = dot(r, r);
        if (l < d1) { d2 = d1; d1 = l; id = w; } else d2 = min(d2, l);
    }
    d1 = sqrt(d1); return vec3(sqrt(d2) - d1, hash12(id + 17.3), d1);
}
// Random bits for the cell i and the ones to its right, above, and both, all at once. n: cells before it all comes back
uvec4 corners(vec2 i, vec2 n) {
    uvec2 a = uvec2(cellOf(i, n) + 0.5), b = uvec2(cellOf(i + 1.0, n) + 0.5); uvec4 h = uvec4(a.x, b.x, a.x, b.x) * 1597334677u ^ uvec4(a.yy, b.yy) * 3812015801u ^ uint(n.x * 8.0 + n.y * 1024.0);
    h = (h ^ (h >> 15)) * 2246822519u; h = (h ^ (h >> 13)) * 3266489917u; return h ^ (h >> 16);
}
// Soft noise in two layers, s cells per block. Pictures of noise come back after a block or two, and along a border the eye sees that at once. This one does not before WRAP
vec2 wild(vec2 q, vec2 s) {
    vec2 p = q * s, i = floor(p), f = p - i, w = WRAP * s; f = f * f * (3.0 - 2.0 * f);
    uvec4 h = corners(i, w);
    vec4 m = vec4((1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y);
    return vec2(dot(vec4(h & 65535u), m), dot(vec4(h >> 16), m)) / 65535.0;
}
// Broken rock: plates with straight edges, each tilted its own way. x: distance to the crack, y: random value of the plate, z: height of its face, 0..1
vec3 plates(vec2 p, vec2 n) {
    vec2 c = floor(p - 0.5), f = p - c; uvec4 h = corners(c, n);        // the middle of a plate stays near the middle of its cell, so four cells are enough
    vec4 x = vec4(0.22, 1.22, 0.22, 1.22) - f.x + vec4(h & 255u) * (0.56 / 255.0), y = vec4(0.22, 0.22, 1.22, 1.22) - f.y + vec4((h >> 8) & 255u) * (0.56 / 255.0), d = x * x + y * y;
    vec2 lo = min(d.xz, d.yw), hi = max(d.xz, d.yw); float d1 = min(lo.x, lo.y), d2 = min(max(lo.x, lo.y), min(hi.x, hi.y));
    vec4 a = vec4(equal(d, vec4(d1))), b = vec4(equal(d, vec4(d2))); vec2 r = vec2(dot(x, a), dot(y, a));      // the nearest and the next
    float v = dot(vec4(h >> 24), a) / 255.0; vec2 tilt = vec2(dot(vec4((h >> 16) & 15u), a), dot(vec4((h >> 20) & 15u), a)) / 15.0 - 0.5;
    return vec3((d2 - d1) * 0.5 / max(length(vec2(dot(x, b), dot(y, b)) - r), 1e-3), v, sat(0.5 + (v - 0.5) * 0.60 - dot(r, tilt) * 1.5));
}
// Netherrack: a cracked crust, on the walls in beds that rise and fall. M: broad noise. x: crack 0..1, y: random value of the plate, z: height of its face. Cracks gape in some places and are closed in others
vec2 crustBend = vec2(0.0);        // the same for all points of a pixel, set once from where it meets the face
vec2 bendAt(vec2 q) { return nzHalved(q * K(1.0 / 13.0), 5).ra - 0.5; }
vec3 crust(vec2 q, bool top, vec4 M) {
    vec2 W = crustBend, s = top ? vec2(K(0.82), K(0.92)) : vec2(K(0.55), K(0.80));
    vec3 a = plates(q * s + (M.ra - 0.5) * 0.19 + W * (top ? vec2(2.2) : vec2(2.0, 3.6)), s * WRAP); float wide = smoothstep(-0.16, 0.20, W.y - W.x * 0.6 + (a.y - 0.5) * 0.6);
    return vec3(mix(1.0, smoothstep(0.006, 0.035 + 0.060 * wide, a.x), 0.16 + 0.84 * wide), a.yz);
}
// Hollows left by impacts: a round floor, a steep side and a raised rim. -1 at the bottom, above 0 on the rim. few: how many are left out, 0..1
float craters(vec2 p, vec2 n, float few) {
    vec2 c = floor(p - 0.5), f = p - c; uvec4 h = corners(c, n);
    vec4 g = max((vec4(h >> 24) / 255.0 - few) / (1.0 - few), 0.0), r = 0.10 + 0.30 * g * g, k = (0.5 - r) * 0.8;
    vec4 x = vec4(0.5, 1.5, 0.5, 1.5) - f.x + k * (vec4(h & 255u) / 127.5 - 1.0), y = vec4(0.5, 0.5, 1.5, 1.5) - f.y + k * (vec4((h >> 8) & 255u) / 127.5 - 1.0);
    vec4 d = sqrt(x * x + y * y) / r, a = smoothstep(0.45, 1.0, d) - 1.0 + 0.34 * smoothstep(0.80, 1.0, d) * (1.0 - smoothstep(1.0, 1.55, d));
    return dot(a * min(r * 3.2, 1.0), vec4(greaterThan(g, vec4(0.0))));
}
// End stone, 0..1: swells and craters, on the sides split rock. M: broad noise
float moonRock(vec2 q, bool top, vec4 M) {
    if (top) return sat(0.68 + (M.r - 0.5) * 0.30 + 0.50 * craters(q * K(0.55) + (M.ga - 0.5) * 0.10, vec2(K(0.55) * WRAP), 0.35));
    vec2 s = vec2(K(0.39), K(0.70)); vec3 b = plates(q * s + (M.ra - 0.5) * 0.30 + crustBend * vec2(1.4, 2.4), s * WRAP);
    return sat(0.70 + (M.r - 0.5) * 0.45 + (b.z - 0.5) * 0.55 - 0.60 * smoothstep(0.055, 0.0, b.x) * smoothstep(-0.10, 0.10, crustBend.x));
}
// Sponge: round holes of two sizes in a flat skin, steep at the rim. 1: outside, 0: at the bottom of the largest. M: broad noise
float spongePores(vec2 q, vec2 M) {
    vec2 w = (M - 0.5) * 0.34; vec3 a = stones(q * K(2.9) + w, K(2.9) * WRAP), b = stones(q * K(7.4) + w * 1.6, K(7.4) * WRAP);
    float ra = a.y < 0.22 ? 0.0 : 0.13 + 0.27 * a.y, rb = b.y < 0.30 ? 0.0 : 0.17 + 0.24 * b.y;
    return min(smoothstep(0.50, 1.0, a.z / max(ra, 1e-3)), 0.35 + 0.65 * smoothstep(0.42, 1.0, b.z / max(rb, 1e-3)));
}
// tex: smoothed sprite, mean: its average. h: height in blocks for the normal
void terrainMaterial(int id, vec3 tex, vec3 mean, vec2 q, bool top, float px, inout vec3 alb, out float h, inout float smoothness) {
    float fine = 1.0 - smoothstep(0.016, 0.080, px), mid = 1.0 - smoothstep(0.060, 0.240, px);
    // detail smaller than a pixel is not even looked up
    vec4 L = nz(q * K(1.0 / 13.0), 0.08), M = detail(q * K(1.0 / 1.9), mid, 0.53), F = detail(q * K(1.9), fine, 1.9);
    float grain = fine > 0.0 ? (nz(q * K(3.1), 3.10).b - 0.5) * fine : 0.0;
    vec3 rel = clamp(tex / max(mean, vec3(0.01)), 0.3, 2.2);
    float rl = luma(rel);
    h = 0.0;
    if (id == ID_STONE) {        // rock: worn faces, fissures, mineral stains
        float body = M.r * 0.55 + M.a * 0.20 + F.r * 0.25;
        float crack = mix(1.0, smoothstep(0.0, 0.07, abs(M.a - 0.5 + (F.r - 0.5) * 0.30)), mid * smoothstep(0.52, 0.72, L.r) * 0.8);
        float fiss = mix(1.0, smoothstep(0.0, 0.05, abs(M.r - 0.42 + (F.a - 0.5) * 0.30)), mid * smoothstep(0.50, 0.75, L.g) * 0.6);
        alb = mean * mix(vec3(1.0), rel, 0.38) * (0.52 + 0.96 * body) * (0.90 + 0.20 * nz(vec2(q.x * K(0.11), q.y * K(0.9) + M.r * 0.15), 0.90).r) * mix(0.60, 1.0, crack * fiss) * (1.0 + grain * 0.16);
        alb *= mix(vec3(1.06, 1.0, 0.93), vec3(0.93, 0.98, 1.05), L.a) * (0.88 + 0.24 * L.g);
        h = body * 0.055 + min(crack, fiss) * 0.016 + grain * 0.002;
        smoothness = 0.16 + 0.16 * F.r;
    } else if (id == ID_GRANITE) {                  // interlocking crystals: pale feldspar, clear quartz, dark mica
        float gs = mean.r > mean.g * 1.3 ? K(8.0) : luma(mean) > 0.36 ? K(13.0) : K(21.0), v = cellVis(gs);       // coarse granite, speckled diorite, dense andesite
        vec3 s = v > 0.0 ? stones(q * gs + (F.rg - 0.5) * 0.6, gs * WRAP) : vec3(0.5);
        float mica = step(s.y, 0.17), pale = step(0.70, s.y), body = M.r * 0.6 + F.r * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.30) * mix(1.0, 0.80 + 0.30 * fract(s.y * 9.7) + pale * 0.42 - mica * 0.50, v) * (0.80 + 0.40 * body) * (0.92 + 0.16 * L.r) * (1.0 + grain * 0.10);
        alb = mix(alb, vec3(luma(alb)), pale * v * 0.45);
        h = body * 0.034 + smoothstep(0.0, 0.12, s.x) * 0.003 * v;
        smoothness = 0.24 + (0.30 * mica + 0.16 * pale) * v;
    } else if (id == ID_SLATE) {                    // thin layers that break off in steps
        float bend = (L.r - 0.5) * 1.5 + (M.r - 0.5) * 0.20, y = top ? bend * 2.0 + dot(q, vec2(0.25, 0.5)) : q.y + bend * 0.35;
        float a = nz(vec2(q.x * K(0.11) + y * 0.1875, y * 0.75), 0.75).r, b = nz(vec2(q.x * K(0.33), y * 2.3125), 2.30).a;
        float step1 = mix(0.5, smoothstep(0.40, 0.47, a) * 0.5 + smoothstep(0.54, 0.61, a) * 0.5, mid), lay = mix(0.5, b, fine);
        alb = mean * mix(vec3(1.0), rel, 0.30) * (0.62 + 0.34 * step1 + 0.30 * lay + 0.22 * M.r) * (0.90 + 0.20 * L.g) * (1.0 + grain * 0.10);
        h = step1 * 0.046 + lay * 0.007 + M.r * 0.010;
        smoothness = 0.26 + 0.20 * lay;
    } else if (id == ID_PORE) {                     // full of holes
        float big = smoothstep(0.52, 0.66, M.g) * mid, small = smoothstep(0.60, 0.74, F.g) * fine, body = M.r * 0.6 + F.r * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.35) * (0.74 + 0.50 * body) * (1.0 - 0.46 * big) * (1.0 - 0.36 * small) * (0.92 + 0.16 * L.r) * (1.0 + grain * 0.14);
        h = body * 0.022 - big * 0.040 - small * 0.007;
        smoothness = 0.14 + 0.10 * F.r;
    } else if (id == ID_END_STONE) {                // end stone: pale rock beaten by impacts, dust in the hollows, hairline cracks
        float a = mix(0.5, moonRock(q, top, M), mid), v = fine * cellVis(K(2.3)), b = v > 0.0 ? craters(q * K(2.3) + (F.rg - 0.5) * 0.10, vec2(K(2.3) * WRAP), top ? 0.55 : 0.75) * v : 0.0;
        float crack = mix(1.0, smoothstep(0.0, 0.035, abs(M.a - 0.5 + (F.r - 0.5) * 0.22)), mid * smoothstep(0.50, 0.66, L.g) * 0.7), low = smoothstep(0.55, 0.10, a);
        alb = mix(mean, luma(mean) * vec3(1.07, 1.0, 0.84), 0.60) * mix(vec3(1.0), rel, 0.15) * (0.76 + 0.34 * a) * (1.0 + 0.30 * b) * (0.88 + 0.24 * (M.g * 0.5 + F.r * 0.5)) * (0.80 + 0.32 * L.b) * mix(0.62, 1.0, crack) * (1.0 + grain * 0.16);
        alb *= mix(vec3(1.0), vec3(0.84, 0.82, 0.96), max(low * 0.8, smoothstep(0.50, 0.70, L.r) * 0.6));
        h = a * 0.060 + b * 0.012 + crack * 0.005 + F.r * 0.004 + grain * 0.0012; smoothness = 0.12 + 0.08 * F.a;
    } else if (id == ID_NETHER || (id == ID_NYLIUM && !top)) {      // netherrack: a dry crust of dark volcanic rock, broken into angular plates, dusted with ash
        float v = mid * cellVis(1.3), v2 = fine * cellVis(K(3.1)); vec3 a = v > 0.0 ? crust(q, top, M) : vec3(0.5), b = v2 > 0.0 ? plates(q * K(3.1) + (F.ra - 0.5) * 0.24, vec2(K(3.1) * WRAP)) : vec3(0.5);
        float gap = mix(1.0, a.x, v), chip = mix(1.0, smoothstep(0.0, 0.05, b.x), v2 * smoothstep(0.42, 0.62, L.g)), ash = smoothstep(0.46, 0.66, L.r * 0.55 + M.a * 0.45) * (top ? 0.60 : 0.25);
        alb = mix(mean, luma(mean) * vec3(1.36, 0.92, 0.70), 0.62) * mix(vec3(1.0), rel, 0.22) * (0.80 + 0.40 * mix(0.5, a.y, v)) * (0.86 + 0.28 * mix(0.5, b.y, v2)) * (0.72 + 0.56 * (M.r * 0.5 + F.r * 0.5)) * (1.0 + grain * 0.26);
        alb = mix(alb, luma(mean) * vec3(0.66, 0.60, 0.52) * (0.70 + 0.60 * F.r), ash) * mix(0.28, 1.0, gap) * mix(0.66, 1.0, chip);
        h = mix(0.5, a.z, v) * 0.040 + gap * 0.020 + b.z * v2 * 0.007 + chip * 0.003 + F.r * 0.006 + grain * 0.0015; smoothness = 0.10 + 0.06 * F.a;
    } else if (id == ID_SOULSAND) {                 // loose sand sinking into hollows; the faces of the sprite stay visible
        float pit = smoothstep(0.30, 0.62, M.r * 0.7 + F.r * 0.3), rim = smoothstep(0.10, 0.0, abs(M.r * 0.7 + F.r * 0.3 - 0.46)) * mid, flow = mix(0.5, 0.5 + 0.5 * sin((M.r * 9.0 + L.r * 14.0) * TAU * 0.5), mid);
        alb = mean * mix(vec3(1.0), rel, 0.75) * (0.55 + 0.50 * pit + 0.12 * flow) * (1.0 + 0.22 * rim) * (1.0 + grain * 0.40);
        h = pit * 0.050 + flow * 0.006 + grain * 0.002; smoothness = 0.12 + 0.20 * step(0.46, grain);
    } else if (id == ID_SOULSOIL) {                 // dried mud: curled plates between wide cracks
        vec3 s = (mid = min(mid, cellVis(K(2.3)))) > 0.0 ? stones(q * K(2.3) + (M.rg - 0.5) * 0.30, K(2.3) * WRAP) : vec3(0.5);
        float plate = mix(1.0, smoothstep(0.015, 0.085, s.x), mid), fine2 = mix(1.0, smoothstep(0.0, 0.05, abs(F.a - 0.5)), fine * 0.5);
        alb = mean * mix(vec3(1.0), rel, 0.22) * mix(1.0, 0.80 + 0.40 * s.y, mid) * mix(0.34, 1.0, plate) * mix(0.75, 1.0, fine2) * (0.84 + 0.32 * F.r) * (1.0 + grain * 0.18);
        h = plate * (0.034 + 0.016 * s.z * mid) + fine2 * 0.003 + F.r * 0.004; smoothness = 0.16 + 0.10 * plate;
    } else if (id == ID_BASALT) {                   // columns: ribs on the sides, polygons on top
        float rib, y = 0.5, tone;
        if (top) { vec3 s = (mid = min(mid, cellVis(K(3.5)))) > 0.0 ? stones(q * K(3.5), K(3.5) * WRAP) : vec3(0.5); rib = smoothstep(0.02, 0.14, s.x); tone = s.y; }
        else {
            float x = q.x * K(3.5) + (nz(vec2(q.x * K(0.25), q.y * K(0.12)), 0.25).r - 0.5) * 0.5, c = fract(x); tone = hash12(vec2(cellOf(floor(x), K(3.5) * WRAP), 7.0));
            rib = sqrt(sat(4.0 * c * (1.0 - c))); y = smoothstep(0.0, 0.06, abs(fract(q.y * K(0.7) + tone * 7.0 + (M.r - 0.5) * 0.12) - 0.5));       // cross joints
        }
        rib = mix(0.75, rib, mid); y = mix(1.0, y, mid * 0.6);
        alb = mean * mix(vec3(1.0), rel, 0.25) * (0.36 + 0.66 * rib) * mix(0.55, 1.0, y) * (0.86 + 0.28 * mix(0.5, tone, mid)) * (0.84 + 0.32 * F.r) * (1.0 + grain * 0.12);
        h = rib * 0.070 + y * 0.010 + F.r * 0.006; smoothness = 0.24 + 0.14 * F.r;
    } else if (id == ID_BASALT_FLAT) {              // dense and even, with small gas bubbles
        float bub = smoothstep(0.84, 0.95, F.g) * fine, cloud = M.r * 0.6 + L.g * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.12) * (0.78 + 0.42 * cloud) * (1.0 - 0.55 * bub) * (1.0 + grain * 0.24);
        h = M.r * 0.012 - bub * 0.010 + grain * 0.0008; smoothness = 0.46 + 0.10 * M.a - 0.2 * bub;
    } else if (id == ID_BLACKSTONE) {               // broken glassy rock: tilted facets with sharp edges
        vec3 s = (mid = min(mid, cellVis(K(1.9)))) > 0.0 ? stones(q * K(1.9) + (M.ra - 0.5) * 0.55, K(1.9) * WRAP) : vec3(0.5);
        float cut = mix(1.0, smoothstep(0.0, 0.035, s.x), mid), shell = mix(0.5, 0.5 + 0.5 * sin(s.z * 34.0 + M.r * 8.0), fine), ti = mix(0.5, s.y, mid), gold = smoothstep(0.10, 0.30, (tex.r - tex.b) - (mean.r - mean.b) - 0.06);
        alb = mean * mix(vec3(1.0), rel, 0.25) * (0.58 + 0.75 * ti) * mix(0.45, 1.0, cut) * (0.90 + 0.12 * shell) * (0.84 + 0.32 * F.r);
        alb = mix(alb, tex, gold);      // gilded
        h = ti * 0.036 + cut * 0.012 + shell * 0.0016 + gold * 0.012; smoothness = 0.46 + 0.20 * ti + 0.14 * gold;
    } else if (id == ID_MOSS) {                     // cushions of tiny leaves
        vec3 s = (mid = min(mid, cellVis(K(2.9)))) > 0.0 ? stones(q * K(2.9) + (M.rg - 0.5) * 0.9, K(2.9) * WRAP) : vec3(0.5, 0.5, 0.4);
        float dome = mix(0.6, 1.0 - sq(min(s.z * 1.15, 1.0)), mid), leaf = F.g * 0.6 + F.r * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.18) * (0.34 + 0.50 * dome + 0.62 * leaf) * mix(vec3(1.0), vec3(1.16, 1.04, 0.72), smoothstep(0.45, 0.8, s.y) * mid * 0.6) * (0.90 + 0.20 * L.r);
        h = dome * 0.060 + leaf * 0.014; smoothness = 0.14 + 0.08 * leaf;
    } else if ((id == ID_LITTER || id == ID_NYLIUM) && top) {       // needles and threads lying across each other
        vec2 w = (M.rg - 0.5) * 0.3; float a = 0.5, b = 0.5, c = 0.5;
        if (fine > 0.0) { a = nz(grassUV(q + w, 0.3, vec2(6.2, 0.9)), 6.20).r; b = nz(grassUV(q - w, -0.9, vec2(6.6, 1.0)) + 0.37, 6.60).r; c = nz(grassUV(q + w.yx, 1.5, vec2(5.4, 0.8)) + 0.71, 5.40).r; }
        float f1 = mix(0.5, smoothstep(0.50, 0.66, a), fine), f2 = mix(0.5, smoothstep(0.50, 0.66, b), fine), f3 = mix(0.5, smoothstep(0.52, 0.68, c), fine), lay = max(max(f1 * 0.7, f2 * 0.85), f3);
        alb = mean * mix(vec3(1.0), rel, 0.45) * (0.46 + 0.62 * lay + 0.40 * M.r) * mix(vec3(1.08, 1.0, 0.86), vec3(0.94, 1.0, 1.10), f2) * (0.90 + 0.20 * L.r);
        h = lay * 0.014 + M.r * 0.026; smoothness = 0.16 + 0.12 * lay;
    } else if (id == ID_CLAY) {                     // damp and smooth, dented and smeared
        float smear = nz(vec2(q.x * K(0.30) + M.r * 0.2, q.y * K(0.11)), 0.30).r, dent = smoothstep(0.62, 0.80, M.g) * mid;
        alb = mean * mix(vec3(1.0), rel, 0.20) * (0.82 + 0.24 * smear + 0.12 * L.g) * (1.0 - 0.22 * dent) * (1.0 + grain * 0.05);
        h = smear * 0.016 * mid - dent * 0.016; smoothness = 0.50 + 0.16 * M.a;
    } else if (id == ID_CALCITE) {                  // pale crystal sheets crossed by thin veins
        float v1 = smoothstep(0.030, 0.0, abs(nz(vec2(dot(q, vec2(K(0.40), K(0.16))), dot(q, vec2(K(-0.13), K(0.60)))), 0.60).r - 0.5)) * mid, v2 = smoothstep(0.022, 0.0, abs(M.a - 0.5)) * mid * 0.6;
        float sheet = mix(0.5, 0.5 + 0.5 * sin(M.r * 9.0 + L.r * 8.0 + F.r * 0.5), mid);
        alb = mean * mix(vec3(1.0), rel, 0.25) * (0.86 + 0.20 * sheet + 0.06 * F.r) * mix(vec3(1.0), vec3(0.62, 0.60, 0.58), max(v1, v2 * 0.7)) * (0.94 + 0.12 * L.r);
        h = sheet * 0.012 + F.r * 0.003 - max(v1, v2) * 0.010; smoothness = 0.40 + 0.22 * sheet;
    } else if (id == ID_TUFF) {                     // ash with angular fragments baked in
        vec3 s = (mid = min(mid, cellVis(K(5.2)))) > 0.0 ? stones(q * K(5.2) + (F.ra - 0.5) * 0.35, K(5.2) * WRAP) : vec3(0.5);
        float frag = smoothstep(0.62, 0.66, s.y) * smoothstep(0.10, 0.20, s.x) * mid, tone = fract(s.y * 23.0);
        alb = mean * mix(vec3(1.0), rel, 0.25) * (0.74 + 0.30 * M.r + 0.20 * F.r) * mix(1.0, 0.62 + 0.85 * tone, frag) * (0.92 + 0.16 * L.r) * (1.0 + grain * 0.24);
        h = frag * 0.018 + M.r * 0.018 + F.r * 0.006; smoothness = 0.16 + 0.14 * frag;
    } else if (id == ID_DRIP) {                     // flowstone: draped folds
        float x = q.x + (nz(vec2(q.x * K(0.30), q.y * K(0.08)), 0.30).r - 0.5) * 0.5, fold = nz(vec2(x * K(0.85), q.y * K(0.06)), 0.85).r, band = mix(0.5, 0.5 + 0.5 * sin(q.y * TAU * 3.0 + (M.r - 0.5) * 6.0 + fold * 5.0), mid * 0.6);
        fold = mix(0.5, smoothstep(0.25, 0.75, fold), mid);
        alb = mean * mix(vec3(1.0), rel, 0.25) * (0.50 + 0.68 * fold) * (0.90 + 0.18 * band) * (0.88 + 0.24 * F.r) * mix(vec3(1.0), vec3(1.10, 0.98, 0.86), band);
        h = fold * 0.056 + band * 0.005 + F.r * 0.003; smoothness = 0.36 + 0.16 * fold;
    } else if (id == ID_BEDROCK) {                  // big jagged blocks, black gaps
        vec3 s = (mid = min(mid, cellVis(K(1.5)))) > 0.0 ? stones(q * K(1.5) + (M.rg - 0.5) * 0.9 + (F.rg - 0.5) * 0.15, K(1.5) * WRAP) : vec3(0.5);
        float gap = mix(0.8, smoothstep(0.01, 0.12, s.x), mid);
        alb = mean * mix(vec3(1.0), rel, 0.55) * mix(0.16, 1.0, gap) * (0.55 + 0.90 * s.y) * (0.70 + 0.60 * F.r);
        h = gap * 0.060 + s.y * 0.030 + F.r * 0.014; smoothness = 0.20 + 0.14 * F.r;
    } else if (id == ID_GRASS && top) {             // blades in tufts, drier patches
        vec2 w = (M.rg - 0.5) * 0.5;
        float a = 0.59, b = 0.59;
        if (fine > 0.0) { a = nz(grassUV(q + w * 0.22, 0.5, vec2(11.0, 2.3)), 11.00).r; b = nz(grassUV(q - w * 0.22, -0.7, vec2(9.4, 2.1)) + 0.37, 9.40).r; }
        float bl = mix(0.5, max(a, b) * 0.85, fine);
        float tuft = M.r * 0.6 + M.g * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.22) * (0.30 + 0.80 * bl + 0.46 * tuft);
        alb = mix(vec3(luma(alb)), alb, 0.80) * vec3(1.06, 0.94, 0.95);
        alb *= mix(vec3(0.90, 1.0, 0.86), vec3(1.42, 1.04, 0.70), smoothstep(0.36, 0.78, L.r * 0.7 + M.a * 0.3));
        h = bl * 0.009 + tuft * 0.028;
        smoothness = 0.14 + 0.12 * bl;
    } else if (id == ID_DIRT || id == ID_GRASS || id == ID_LITTER) {   // crumbs with a few pebbles
        float crumb = M.g * 0.5 + F.r * 0.3 + M.r * 0.2, peb = smoothstep(0.62, 0.84, F.g) * fine;
        alb = mean * mix(vec3(1.0), rel, 0.45) * (0.50 + 0.98 * crumb) * (0.90 + 0.20 * L.r) * (1.0 + grain * 0.22);
        alb = mix(vec3(luma(alb)), alb, 0.78);
        alb = mix(alb, vec3(luma(mean)) * vec3(1.35, 1.28, 1.18), peb * 0.45);
        h = crumb * 0.050 + peb * 0.006;
        smoothness = 0.10 + 0.10 * peb;
    } else if (id == ID_SAND) {                     // wind ripples and single grains
        vec2 d = floor(vec2(13.94, 9.69) / TAU * WRAP) * TAU / WRAP;
        float s = dot(q, d) + (M.r - 0.5) * 7.0 + (L.r - 0.5) * 24.0, r = top ? (0.5 + 0.5 * sin(s)) * mid * smoothstep(0.30, 0.62, L.a) : 0.0;
        alb = mean * vec3(0.80, 0.775, 0.735) * mix(vec3(1.0), rel, 0.22) * (0.88 + 0.09 * r + 0.16 * (M.r - 0.5) + 0.10 * L.g) * (1.0 + grain * 0.34);
        h = r * 0.012 + M.r * 0.026 + grain * 0.0016;
        smoothness = 0.16 + 0.22 * step(0.46, grain);
    } else if (id == ID_SNOW) {
        alb = mean * (0.94 + 0.08 * M.r) * (1.0 + grain * 0.05);
        h = M.r * 0.035 + L.r * 0.10 + grain * 0.0012;
        smoothness = 0.30 + 0.45 * step(0.475, grain);
    } else if (id == ID_GRAVEL || id == ID_COBBLE) {
        bool big = id == ID_COBBLE;
        float v = cellVis(big ? 2.7 : 7.5);
        vec3 s = v > 0.0 ? stones(q * (big ? K(2.7) : K(7.5)) + (M.rg - 0.5) * (big ? 0.35 : 0.2), (big ? K(2.7) : K(7.5)) * WRAP) : vec3(0.5);
        float gap = mix(1.0, smoothstep(0.02, big ? 0.16 : 0.22, s.x), v);
        vec3 hue = mix(vec3(1.10, 1.0, 0.90), vec3(0.92, 0.98, 1.06), fract(s.y * 7.3));
        alb = mean * mix(vec3(1.0), rel, 0.18) * mix(1.0, 0.68 + 0.62 * s.y, v) * mix(vec3(1.0), hue, v) * mix(0.30, 1.04, gap) * (0.80 + 0.40 * F.r) * (1.0 + grain * 0.12);
        h = sqrt(gap) * (big ? 0.085 : 0.034) * v + F.r * 0.010 + M.r * 0.012;
        smoothness = 0.14 + 0.18 * gap * s.y;
    }
    if (id == ID_STONE || id == ID_SLATE || id == ID_COBBLE) {      // colour on grey rock means something: moss, or the marks packs put on infested blocks
        float hi = max(tex.r, max(tex.g, tex.b)), mhi = max(mean.r, max(mean.g, mean.b));
        alb = mix(alb, tex * (0.75 + 0.5 * F.r), smoothstep(0.30, 0.60, (hi - min(tex.r, min(tex.g, tex.b))) / max(hi, 1e-3) - (mhi - min(mean.r, min(mean.g, mean.b))) / max(mhi, 1e-3)) * 0.9);
    }
}
// Share of mineral in an ore sprite. host: colour of the rock around it (sRGB), w: kind of sprite, see oreSprite in solid.glsl
#define RIM (1.0 / 16.0)         // coloured outline of the ores in redstone and x-ray style packs
// mineral: colour of the texels that count, without the grey of the rock beside them
float oreMask(vec4 rect, vec2 fq, vec4 host, out vec3 mineral) {
    vec2 as = vec2(textureSize(gtexture, 0)), t = (rect.xy + (fract(fq) * 2.0 - 1.0) * rect.zw) * as - 0.5, i = clamp(floor(t), floor((rect.xy - rect.zw) * as + 0.5), floor((rect.xy + rect.zw) * as + 0.5) - 2.0), p = (i + 1.0) / as, f = smoothstep(0.15, 0.85, t - i);
    vec4 R = textureGather(gtexture, p, 0), G = textureGather(gtexture, p, 1), B = textureGather(gtexture, p, 2), r = R - host.r, g = G - host.g, b = B - host.b, l = r * 0.21 + g * 0.72 + b * 0.07, sat1 = max(R, max(G, B)) - min(R, min(G, B)), h;
    if (host.w < 0.5) {         // The rock of the game is anything but even, deepslate goes from 0.19 to 0.47. Grey rock: mineral is what has a colour, what is much brighter, or as dark as only coal is
        float H = dot(host.rgb, vec3(0.21, 0.72, 0.07));
        if (max(host.r, max(host.g, host.b)) - min(host.r, min(host.g, host.b)) < 0.08) {
            float k = mix(0.50, 0.35, smoothstep(0.38, 0.46, H)); h = max(max(smoothstep(0.045, 0.11, sat1), smoothstep(0.20, 0.32, l)), smoothstep(k - 0.03, k + 0.03, -l / max(H, 0.05)) * smoothstep(0.24, 0.30, H));
        } else { vec4 e = l / max(H, 0.05); r -= e * host.r; g -= e * host.g; b -= e * host.b; h = max(smoothstep(0.12, 0.15, l), smoothstep(0.10, 0.18, sqrt(r * r + g * g + b * b))); }
    }
    else if (host.w < 1.5) h = max(smoothstep(0.10, 0.19, sat1), smoothstep(0.24, 0.36, l));      // noisy grey rock: the mineral is what has a colour
    else if (host.w < 2.5) h = smoothstep(0.12, 0.25, l);                                   // netherrack: what is bright
    else h = smoothstep(-0.36, -0.52, l / max(dot(host.rgb, vec3(0.21, 0.72, 0.07)), 0.05));         // coal: what is dark
    h *= vec4((1.0 - f.x) * f.y, f.x * f.y, f.x * (1.0 - f.y), (1.0 - f.x) * (1.0 - f.y)); float m = dot(h, vec4(1.0));
    mineral = vec3(dot(R, h), dot(G, h), dot(B, h)) / max(m, 1e-3); return m;
}
// a nugget or crystal in an ore: broken top that falls off towards the rock
float oreBulge(float m, vec3 s) { return smoothstep(0.25, 0.80, m) * (0.62 + 0.38 * s.y) * mix(0.72, 1.0, smoothstep(0.0, 0.10, s.x)); }
// Gems keep their colour up to the edge. The game draws the border of them nearly grey, which would glow white in the dark
vec3 gemColour(vec3 c) { float hi = max(c.r, max(c.g, c.b)), s = (hi - min(c.r, min(c.g, c.b))) / max(hi, 1e-3); return hi - (hi - c) * clamp(0.75 / max(s, 1e-3), 1.0, 8.0); }
// Ores: the rock around them continues the neighbouring stone, the mineral stands out of it.
// m: share of mineral, s: cells of its crystals. Gems let the rock behind them shine through, see solid.glsl
vec3 oreMaterial(int id, vec3 tex, vec3 host, float m, vec2 q, float px, inout vec3 alb, out float h, inout float smoothness, inout float f0, inout float emission) {
    vec3 rock; float rs = 0.2, rh;
    terrainMaterial(id == 139 || host.r > host.g * 1.8 ? ID_NETHER : luma(host) < 0.13 ? ID_SLATE : ID_STONE, host, host, q, false, px, rock, rh, rs);
    float mid = cellVis(6.0);
    vec3 s = m > 0.0 && (mid = min(mid, cellVis(K(6.0)))) > 0.0 ? stones(q * K(6.0), K(6.0) * WRAP) : vec3(0.5);          // only where there is ore
    float cut = mix(1.0, smoothstep(0.0, 0.08, s.x), mid), tilt = mix(0.5, s.y, mid), in1 = smoothstep(0.40, 0.62, m);
    vec3 ore = tex * (0.62 + 0.75 * tilt) * mix(0.50, 1.0, cut);
    bool metal = id == 134 || id == 135 || id == 136, gem = id <= 133 || id == 139, coal = id == 137;
    if (coal) ore *= 0.55;
    alb = mix(rock * mix(1.0, 0.45, smoothstep(0.02, 0.45, m)), ore, in1);      // the rock darkens where it meets the mineral
    h = rh * 0.6 + oreBulge(m, s) * 0.050;
    smoothness = mix(rs, gem ? 0.84 + 0.12 * tilt : metal ? 0.60 + 0.16 * tilt : 0.52 + 0.24 * tilt, in1);
    f0 = m > 0.5 ? (metal && id != 136 ? 1.0 : gem ? 0.10 : 0.06) : 0.035;
    emission = 0.0;
#ifdef ORE_GLOW
    float glow = id == 130 ? 0.34 : id == 131 ? 0.17 : id == 132 ? 0.18 : id == 133 ? 0.16 : id == 134 ? 0.10 : id == 135 ? 0.06 : id == 139 ? 0.05 : id == 136 ? 0.03 : 0.0;
    emission = glow * in1 * (0.35 + 0.90 * tilt) * mix(0.55, 1.0, cut);
#endif
    return rock;
}
// The four texels around a point of the sprite, continued across its border or not. f: position between them
void spriteQuad(vec4 rect, vec2 fq, bool wrap, out vec2 f, out vec3 a, out vec3 b, out vec3 c, out vec3 d) {
    vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(rect.zw * as * 2.0 + 0.5), 1.0), t = fract(fq) * n - 0.5; ivec2 o = ivec2(floor((rect.xy - rect.zw) * as + 0.5)), i = ivec2(floor(t)), m = ivec2(n);
    f = t - vec2(i); ivec2 p = wrap ? (i + m) % m : max(i, ivec2(0)), q = wrap ? (i + 1) % m : min(i + 1, m - 1);
    a = texelFetch(gtexture, o + p, 0).rgb; b = texelFetch(gtexture, o + ivec2(q.x, p.y), 0).rgb; c = texelFetch(gtexture, o + ivec2(p.x, q.y), 0).rgb; d = texelFetch(gtexture, o + q, 0).rgb;
}
// Brightness of the sprite around its mean, 0..1, without visible pixels
float spriteLevel(vec4 rect, vec2 fq, vec3 mean) {
    const vec3 w = vec3(0.30, 0.55, 0.15); vec2 f; vec3 a, b, c, d; spriteQuad(rect, fq, true, f, a, b, c, d); f = smoothstep(0.18, 0.82, f);
    vec4 l = (vec4(dot(a, w), dot(b, w), dot(c, w), dot(d, w)) - dot(mean, w)) * 1.5; l *= smoothstep(0.02, 0.14, abs(l));          // the noise of a plain area is no relief
    return sat(0.5 + mix(mix(l.x, l.y, f.x), mix(l.z, l.w, f.x), f.y));
}
// Joint between two colours of the sprite, 0..1
float spriteSeam(vec4 rect, vec2 fq, float w) {
    vec2 f; vec3 a, b, c, d; spriteQuad(rect, fq, false, f, a, b, c, d); const vec3 o = vec3(1.0);
    vec2 s = 1.0 - smoothstep(vec2(0.0), vec2(w), abs(f - 0.5)), e = smoothstep(0.10, 0.34, vec2(f.y < 0.5 ? dot(abs(a - b), o) : dot(abs(c - d), o), f.x < 0.5 ? dot(abs(a - c), o) : dot(abs(b - d), o)));
    return max(e.x * s.x, e.y * s.y);
}
// Stocking stitch. x: height of the yarn, y: across it, -1..1, z: along it
#define KNIT K(9.0)
vec3 knit(vec2 q) {
    float x = fract(q.x * KNIT) - 0.5, a = abs(x) * 4.0 - 1.0;         // two strands side by side lean towards each other
    float v = q.y * KNIT * 1.25 - abs(x) * 1.7, k = fract(v) * 2.0 - 1.0;
    return vec3(sqrt(sat(1.0 - a * a * 0.94)) * (0.62 + 0.38 * sqrt(sat(1.0 - k * k * k * k))), a, v);
}
// Polished marble: pale, clouded stone crossed by veins that run on from block to block. vein: 0..1
vec3 marble(vec3 base, vec2 q, vec4 M, vec4 F, float px, out float vein) {
#if QUARTZ_STYLE == 1         // quartz: milky white, clouds inside and a few bright grains, no veins
    float cloud = nz(q * K(1.0 / 5.0), 0.20).r * 0.5 + M.r * 0.35 + M.a * 0.15, grain = smoothstep(0.70, 0.86, F.a) * (1.0 - smoothstep(0.004, 0.020, px)); vein = 0.0;
    return base * (0.92 + 0.14 * smoothstep(0.30, 0.70, cloud)) * mix(vec3(1.0, 0.985, 0.965), vec3(0.965, 0.985, 1.0), smoothstep(0.35, 0.65, M.g)) * (1.0 + 0.10 * grain);
#endif
    vec4 W = nz(q * K(1.0 / 7.0), 0.15);
    // long slanting cracks, bent by the noise: distance to the next one, in blocks
    float t = dot(q, vec2(K(0.34), K(0.50))) + (W.r - 0.5) * 1.3 + (M.r - 0.5) * 0.20 + (F.r - 0.5) * 0.020, u = dot(q, vec2(K(0.70), K(-0.38))) + (W.a - 0.5) * 1.5 + (M.a - 0.5) * 0.22 + (F.a - 0.5) * 0.020;
    float a = abs(fract(t) - 0.5) * 1.5, b = abs(fract(u) - 0.5) * 1.2, c1 = abs(M.g - 0.46 + (F.g - 0.5) * 0.10), wide = 0.024 + 0.13 * W.g * W.g * (0.4 + M.g);
    float v1 = smoothstep(max(wide, px * 1.6), 0.0, a) * (0.65 + 0.35 * smoothstep(0.25, 0.55, M.a)), halo = smoothstep(0.34, 0.0, a), v2 = smoothstep(max(0.026, px * 1.6), 0.0, b) * smoothstep(0.28, 0.50, M.r * 0.5 + W.r * 0.5);
    float v3 = smoothstep(0.030, 0.0, c1) * smoothstep(0.45, 0.62, W.a) * (1.0 - smoothstep(0.01, 0.05, px));
    vein = max(max(v1, v2 * 0.75), v3 * 0.35);
    vec3 c = base * (0.90 + 0.12 * M.r + 0.06 * W.r) * mix(vec3(1.0), vec3(0.70, 0.73, 0.79), halo * (0.45 + 0.55 * W.g));
    return mix(c, base * mix(vec3(0.16, 0.17, 0.20), vec3(0.44, 0.32, 0.18), smoothstep(0.55, 0.75, W.b * 0.2 + M.g * 0.8)), vein * 0.88);
}
// Wood and masonry keep their own layout and gain fibres, pores and relief. q.x runs along the sprite's u axis
void craftedMaterial(int id, vec3 tex, vec3 mean, vec4 rect, vec2 q, vec2 f, bool ends, float px, inout vec3 alb, out float h, inout float smoothness) {
    float fine = 1.0 - smoothstep(0.016, 0.080, px), mid = 1.0 - smoothstep(0.060, 0.240, px);
    vec4 M = detail(q * K(1.0 / 1.9), mid, 0.53), F = detail(q * K(1.9), fine, 1.9);
    float L = nz(q * K(1.0 / 11.0), 0.09).r, rl = luma(tex) / max(luma(mean), 0.01);
    alb = tex;
    if (id == ID_LOG && !ends && luma(mean) > 0.40) {       // birch: smooth pale skin that peels sideways, dark marks from the sprite
        float a = nz(vec2(q.x * K(0.14), q.y * K(1.6) + M.r * 0.1), 1.60).r, peel = smoothstep(0.60, 0.68, a) * mid, mark = 1.0 - smoothstep(0.45, 0.80, rl);
        alb = tex * (0.84 + 0.20 * F.r + 0.10 * M.r) * mix(vec3(1.0), vec3(1.05, 0.93, 0.80), peel);
        h = peel * 0.010 - mark * 0.026 + F.r * 0.003; smoothness = 0.30 + 0.12 * peel;
    } else if (id == ID_STRIPPED && !ends) {        // bare wood: long fibres and drying cracks
        float a = nz(vec2(q.x * K(2.1) + (M.r - 0.5) * 0.08, q.y * K(0.11)), 2.10).r, b = nz(vec2(q.x * K(5.7), q.y * K(0.4)), 5.70).a, c = nz(vec2(q.x * K(0.75) + (M.a - 0.5) * 0.05, q.y * K(0.10)), 0.75).a;
        float fib = mix(0.5, a * 0.6 + b * 0.4, mid), crk = smoothstep(0.028, 0.0, abs(c - 0.5)) * smoothstep(0.45, 0.65, L) * mid;
        alb = mix(mean, tex, 0.65) * (0.72 + 0.56 * fib) * (0.90 + 0.20 * L) * (1.0 - 0.60 * crk);
        h = fib * 0.008 - crk * 0.028; smoothness = 0.32 + 0.16 * fib;
    } else if (id == ID_WOOL) {             // knitted: strands of twisted yarn with loose fibres
        float v = 1.0 - smoothstep(0.020, 0.055, px), ply = mix(0.5, 0.5 + 0.5 * sin((knit(q).z * 2.0 + knit(q).y * 0.55) * TAU), 1.0 - smoothstep(0.006, 0.016, px)), fuzz = F.r * 0.6 + F.a * 0.4, hair = mix(0.5, nz(vec2(dot(q, vec2(K(3.1), K(1.3))), dot(q, vec2(K(-0.5), K(1.9)))) + (M.rg - 0.5) * 0.5, 3.10).r, fine);
        float yarn = mix(0.72, knit(q + (F.ra - 0.5) * 0.010).x, v);
        alb = mix(mean, tex, 0.30) * (0.42 + 0.66 * yarn) * (0.84 + 0.26 * ply * yarn) * (0.70 + 0.32 * fuzz + 0.28 * hair) * (0.94 + 0.12 * M.r);
        h = yarn * 0.008 + ply * yarn * 0.0016 + fuzz * 0.003 + hair * 0.002; smoothness = 0.06;
    } else if (id == ID_TERRACOTTA) {       // fired clay: matt, powdery, with shallow drag marks and grog
        float drag = nz(vec2(q.x * K(0.07), q.y * K(1.7) + (M.r - 0.5) * 0.05), 1.70).r, grog = smoothstep(0.74, 0.86, F.g) * fine;
        alb = mix(mean, tex, 0.30) * (0.88 + 0.07 * drag + 0.16 * M.r) * (0.86 + 0.28 * F.r) * mix(vec3(1.0), vec3(1.30, 1.20, 1.08), grog * 0.5);
        h = drag * 0.004 * mid + M.r * 0.016 + F.r * 0.005; smoothness = 0.14 + 0.08 * drag;
    } else if (id == ID_LOG && !ends) {            // bark: deep vertical furrows
        float a = nz(vec2(q.x * K(1.10) + (M.r - 0.5) * 0.16, q.y * K(0.16)), 1.10).r, b = nz(vec2(q.x * K(3.1), q.y * K(0.42)), 3.10).a;
        float fur = mix(0.7, smoothstep(0.02, 0.22, abs(a - 0.5)), mid) * 0.75 + mix(0.5, b, fine) * 0.25;
        alb = mix(mean, tex, 0.60) * (0.42 + 0.80 * fur) * (0.88 + 0.24 * L);
        h = fur * 0.060 + rl * 0.008;
        smoothness = 0.12 + 0.08 * fur;
    } else if (id == ID_LOG || id == ID_STRIPPED) {         // end grain: rings with a few drying cracks, bark around them
        vec2 d = f * 2.0 - 1.0; float r = length(d + (M.rg - 0.5) * 0.16), ang = atan(d.y, d.x);
        float ring = mix(0.5, 0.5 + 0.5 * sin(r * 44.0 + (M.a - 0.5) * 5.0), mid), rim = smoothstep(0.80, 0.90, max(abs(d.x), abs(d.y)));
        float crk = mid * smoothstep(0.05, 0.0, abs(fract(ang * 1.1141 + (M.r - 0.5) * 0.5) - 0.5) * r) * smoothstep(0.25, 0.7, r) * smoothstep(0.45, 0.6, F.r + 0.1);
        alb = mix(mix(mean, tex, 0.55) * (0.74 + 0.40 * ring) * (0.88 + 0.24 * F.r) * (1.0 - 0.55 * crk), tex * 0.80, rim);
        h = ring * 0.006 - crk * 0.02 + F.r * 0.004 + rim * 0.012;
        smoothness = 0.22 + 0.10 * ring;
    } else if (id == ID_WOOD) {
        vec2 g = ends ? q.yx : q;
        float a = nz(vec2(g.x * K(0.14), g.y * K(2.1) + (M.r - 0.5) * 0.06), 2.10).r, b = nz(vec2(g.x * K(0.5), g.y * K(5.7)), 5.70).a;
        float fib = mix(0.5, a * 0.6 + b * 0.4, mid);
        alb = mix(mean, tex, 0.85) * (0.72 + 0.56 * fib) * (0.90 + 0.20 * L);
        h = fib * 0.006 + min(rl, 1.1) * 0.022;
        smoothness = 0.30 + 0.16 * fib;
    } else if (id == ID_CRYSTALLINE) {      // polished granite: the crystals are cut flat and shine
        float gs = mean.r > mean.g * 1.3 ? K(8.0) : luma(mean) > 0.36 ? K(13.0) : K(21.0), v = cellVis(gs);
        vec3 s = v > 0.0 ? stones(q * gs + (F.rg - 0.5) * 0.5, gs * WRAP) : vec3(0.5);
        float mica = step(s.y, 0.17), pale = step(0.70, s.y);
        alb = mix(mean, tex, 0.30) * mix(1.0, 0.82 + 0.28 * fract(s.y * 9.7) + pale * 0.40 - mica * 0.50, v) * (0.90 + 0.20 * M.r); alb = mix(alb, vec3(luma(alb)), pale * v * 0.4);
        h = 0.0; smoothness = 0.86 - 0.12 * mica * v;
    } else if (id == ID_SMOOTH) {           // smooth stone: cast slabs, see solid.glsl for the outline
        alb = tex * (0.90 + 0.14 * M.r + 0.08 * F.a);
        h = F.r * 0.0008; smoothness = 0.60;
    } else if (id == ID_MARBLE) {
        float v; alb = marble(mix(mean, tex, 0.20), q, M, F, px, v); h = F.r * 0.0003 - v * 0.0006; smoothness = 0.91 - 0.10 * v;
    } else if (id == ID_FRAMED) {           // polished stone: speckles and soft veins under a flat, glossy face
        float vein = smoothstep(0.05, 0.0, abs(M.a - 0.5 + (F.r - 0.5) * 0.12)) * smoothstep(0.40, 0.65, L) * mid;
        alb = mix(mean, tex, 0.65) * (0.86 + 0.20 * M.r + 0.10 * F.a) * (1.0 + (F.g - 0.5) * 0.22) * (1.0 + 0.16 * vein);
        h = F.r * 0.0006;
        smoothness = 0.84 + 0.06 * M.r;
    } else if (id == ID_PLASTER) {          // cast or trowelled: long shallow strokes, a few pinholes
        float a = nz(vec2(dot(q, vec2(K(0.21), K(0.09))), dot(q, vec2(K(-0.5), K(1.2)))) + (M.rg - 0.5) * 0.12, 1.20).r, pin = smoothstep(0.88, 0.96, F.g) * smoothstep(0.50, 0.62, M.g) * fine;
        alb = mix(mean, tex, 0.25) * (0.90 + 0.10 * a + 0.10 * L) * (0.95 + 0.10 * F.r) * (1.0 - 0.45 * pin);
        h = a * 0.008 * mid + F.r * 0.0016 - pin * 0.005;
        smoothness = 0.30 + 0.12 * a;
    } else if (id == ID_SANDSTONE) {        // beds of sand, some harder than others
        float y = (ends ? dot(q, vec2(0.375, 0.25)) : q.y) + (M.r - 0.5) * 0.10 + (L - 0.5) * 0.30;
        float bed = nz(vec2(q.x * K(0.06), y * 0.625), 0.62).r, lam = mix(0.5, nz(vec2(q.x * K(0.16), y * 2.625), 2.60).a, mid), grain = (nz(q * K(3.1), 3.10).b - 0.5) * fine;
        float hard = mix(0.5, smoothstep(0.40, 0.56, bed), mid);
        alb = mix(mean, tex, 0.60) * (0.74 + 0.22 * hard + 0.28 * lam) * mix(vec3(1.05, 0.97, 0.88), vec3(1.0), hard) * (1.0 + grain * 0.22);
        h = hard * 0.020 + lam * 0.006 + min(rl, 1.15) * 0.016 + grain * 0.0012;
        smoothness = 0.15 + 0.10 * F.r;
    } else if (id == ID_LAPIS) {            // polished stone: deep blue clouds, white veins, flecks of pyrite
        float vein = smoothstep(0.045, 0.0, abs(M.a - 0.5 + (F.r - 0.5) * 0.16)) * smoothstep(0.35, 0.62, L) * mid, gold = smoothstep(0.80, 0.90, F.a) * smoothstep(0.52, 0.66, M.g) * fine;
        alb = mix(mean, tex, 0.45) * (0.50 + 0.85 * M.r) * (0.86 + 0.28 * F.r);
        alb = mix(alb, vec3(luma(mean)) * vec3(2.6, 3.0, 3.6), vein * 0.55); alb = mix(alb, vec3(0.62, 0.44, 0.14), gold * 0.65);
        h = F.r * 0.0008; smoothness = 0.82 - 0.14 * vein;
    } else if (id == ID_MINERAL && luma(mean) > 0.05) {        // raw metal: smooth lumps grown together
        vec3 s = (mid = min(mid, cellVis(K(4.5)))) > 0.0 ? stones(q * K(4.5) + (M.rg - 0.5) * 0.7, K(4.5) * WRAP) : vec3(0.5, 0.5, 0.3);
        float lump = mix(0.6, 1.0 - sq(min(s.z * 1.25, 1.0)), mid), glint = smoothstep(0.58, 0.74, F.r) * fine;
        alb = mix(mean, tex, 0.55) * (0.48 + 0.66 * lump) * (0.84 + 0.32 * s.y) * (0.84 + 0.32 * F.a) * (1.0 + 0.7 * glint);
        h = lump * 0.050 + F.r * 0.005;
        smoothness = 0.34 + 0.30 * glint + 0.10 * lump;
    } else if (isMineral(id)) {             // coal, redstone, debris: fractured chunks
        vec3 s = (mid = min(mid, cellVis(K(3.6)))) > 0.0 ? stones(q * K(3.6) + (M.rg - 0.5) * 0.5, K(3.6) * WRAP) : vec3(0.5);
        float cut = mix(1.0, smoothstep(0.0, 0.07, s.x), mid), t = mix(0.5, s.y, mid), coal = 1.0 - smoothstep(0.02, 0.06, luma(mean));
        alb = mix(mean, tex, 0.60) * (0.70 + 0.55 * t) * mix(0.50, 1.0, cut) * (0.82 + 0.36 * F.r);
        h = cut * 0.020 + t * 0.030 + F.r * 0.008;
        smoothness = (mix(0.28, 0.50, coal) + 0.14 * t) * (0.3 + 0.7 * cut);
    } else if (isDrawn(id)) {
        float lv = spriteLevel(rect, f, toSrgb(mean)), n = rect.z * float(textureSize(gtexture, 0).x) * 2.0, vis = 1.0 - smoothstep(0.40, 1.30, px * n);
        vec2 g = vec2(q.x, q.y);
        if (id == ID_GLAZED) {              // enamel poured into raised outlines: every colour is a cushion of glaze, crackled with age
            float seam = spriteSeam(rect, f, 0.17 + px * n) * vis, crz = smoothstep(0.016, 0.0, abs(M.a - 0.5 + (F.r - 0.5) * 0.06)) * fine * smoothstep(0.40, 0.60, L);
            alb = tex * (0.90 + 0.12 * M.r + 0.08 * F.a) * mix(1.0, 0.42, seam) * (1.0 - 0.22 * crz);
            h = lv * 0.030 - seam * 0.012; smoothness = 0.88 - 0.40 * seam - 0.10 * crz;
#ifdef WORN_METAL
        } else if (id == ID_COPPER) {
            float seam = spriteSeam(rect, f, 0.15 + px * n) * vis, b, s1 = 0.0; vec3 a; wornMetal(id, mean, q, px, !ends, a, b, s1);
            alb = a * mix(0.52, 1.18, smoothstep(0.10, 0.72, lv)) * mix(1.0, 0.72, seam); h = lv * 0.034 - seam * 0.004 + b * 0.0016; smoothness = s1 - 0.22 * seam - 0.12 * smoothstep(0.45, 0.10, lv);
#endif
        } else if (id == ID_MARBLE_CUT) {
            float seam = spriteSeam(rect, f, 0.14 + px * n) * vis, v;
            alb = marble(mix(mean, tex, 0.75), q, M, F, px, v) * mix(1.0, 0.80, seam); h = lv * 0.034 - seam * 0.005; smoothness = 0.86 - 0.08 * v - 0.28 * seam;
        } else if (id == ID_CARVED) {       // cut with a chisel: worn edges, fine veins
            float seam = spriteSeam(rect, f, 0.14 + px * n) * vis, vein = smoothstep(0.045, 0.0, abs(M.a - 0.5 + (F.r - 0.5) * 0.12)) * mid;
            alb = tex * (0.86 + 0.16 * M.r + 0.12 * F.r) * mix(1.0, 0.80, seam) * (1.0 - 0.08 * vein);
            h = lv * 0.034 - seam * 0.005 + F.r * 0.0008; smoothness = 0.74 + 0.08 * M.r - 0.25 * seam;
        } else if (id == ID_GOURD || id == ID_LANTERN) {        // waxy rind: ribs of the sprite, pores and a few scars
            float net = smoothstep(0.035, 0.0, abs(F.a - 0.5)) * smoothstep(0.50, 0.70, M.g) * fine, streak = nz(vec2(g.x * K(1.6), g.y * K(0.18) + M.r * 0.1), 1.60).r;
            alb = tex * (0.80 + 0.22 * streak + 0.16 * F.r) * mix(vec3(1.0), vec3(1.35, 1.25, 1.10), net * 0.5);
            h = lv * 0.036 + streak * 0.005 * mid + F.r * 0.002 + net * 0.002; smoothness = 0.52 + 0.12 * streak - 0.2 * net;
        } else if (id == ID_SPONGE) {       // open pores of all sizes
            float sharp = 1.0 - smoothstep(0.25, 0.60, gPx * 6.5), up = sharp > 0.0 ? mix(0.72, spongePores(q, nz(q * K(1.0 / 1.9), 0.53).rg), sharp) : 0.72, pit = smoothstep(0.44, 0.72, F.g) * fine, tuft = nz(q * K(7.3), 7.30).r - 0.5;
            alb = mix(mean, tex, 0.45) * mix(vec3(0.30, 0.22, 0.13), vec3(1.0), smoothstep(-0.05, 0.85, up)) * (0.86 + 0.30 * smoothstep(0.80, 1.0, up)) * (0.88 + 0.20 * M.r) * (1.0 - 0.34 * pit * up) * (1.0 + 0.22 * tuft * fine);          // little light gets to the bottom
            h = up * 0.030 - pit * 0.008 + tuft * 0.006 * fine; smoothness = 0.10 + 0.4 * smoothstep(0.30, 0.15, mean.r - mean.b) * step(mean.b, 0.2) * 0.3;
        } else if (id == ID_COMB) {         // six-sided wax cells, some filled with honey
            vec2 p = q * K(7.0), s = vec2(1.0, 896.0 / 517.0), a = mod(p, s) - s * 0.5, b = mod(p - s * 0.5, s) - s * 0.5, c = dot(a, a) < dot(b, b) ? a : b, id2 = cellOf(floor(p - c + 0.25), vec2(K(7.0) * WRAP)); c = abs(c);
            float e = 0.5 - max(c.x, c.x * 0.5 + c.y * 0.8660254), v = 1.0 - smoothstep(0.018, 0.050, px), wall = mix(0.4, 1.0 - smoothstep(0.05, 0.13, e), v), full = step(0.55, hash12(id2 + 3.0));
            alb = mix(mean, tex, 0.60) * mix(mix(0.46, 0.92, full), 1.22, wall) * mix(vec3(1.0), vec3(1.10, 0.86, 0.55), full * (1.0 - wall) * v) * (0.86 + 0.28 * F.r);
            h = wall * 0.030 + full * (1.0 - wall) * 0.016 + F.r * 0.002; smoothness = mix(0.36, 0.82, full * (1.0 - wall) * v);
        } else if (id == ID_WART) {         // canopy of the great fungi: dry tufts, dark between them
            vec3 a = (mid = min(mid, cellVis(K(2.9)))) > 0.0 ? stones(q * K(2.9) + (M.rg - 0.5) * 0.9, K(2.9) * WRAP) : vec3(0.5, 0.5, 0.4);
            float dome = mix(0.6, 1.0 - sq(min(a.z * 1.15, 1.0)), mid), leaf = F.g * 0.6 + F.r * 0.4; vec3 c = mix(mean, tex, 0.30);
            alb = mix(vec3(luma(c)), c, 0.70) * (0.24 + 0.46 * dome + 0.60 * leaf) * (0.86 + 0.28 * a.y);
            h = dome * 0.050 + leaf * 0.016; smoothness = 0.10 + 0.08 * leaf;
        } else if (id == 108) {             // shroomlight: swollen nodules grown together
            vec3 a = (mid = min(mid, cellVis(K(6.0)))) > 0.0 ? stones(q * K(6.0) + (M.rg - 0.5) * 0.8, K(6.0) * WRAP) : vec3(0.5, 0.5, 0.4);
            float dome = mix(0.6, 1.0 - sq(min(a.z * 1.25, 1.0)), mid);
            alb = tex * (0.46 + 0.66 * dome) * (0.82 + 0.36 * a.y) * (0.84 + 0.32 * F.r);
            h = dome * 0.046 + lv * 0.010 + F.r * 0.003; smoothness = 0.30 + 0.22 * dome;
        } else if (id == ID_BONE) {         // dense fibres along the bone, marrow on the cut
            float a = nz(vec2(q.x * K(2.3) + (M.r - 0.5) * 0.06, q.y * K(0.14)), 2.30).r, pit = ends ? smoothstep(0.62, 0.76, F.g) * fine : 0.0;
            float fib = ends ? F.r : mix(0.5, a, mid);
            alb = tex * (0.80 + 0.32 * fib) * (0.92 + 0.12 * L) * (1.0 - 0.40 * pit);
            h = lv * 0.016 + fib * 0.006 - pit * 0.008; smoothness = 0.36 + 0.14 * fib;
        } else if (id == ID_HAY) {          // stalks side by side, cut ends on top
            float s1, d1;
            if (ends) { vec3 a = (fine = min(fine, cellVis(17.0))) > 0.0 ? stones(q * K(17.0), K(17.0) * WRAP) : vec3(0.5, 0.5, 0.4); s1 = mix(0.6, smoothstep(0.02, 0.20, a.x) * (0.55 + 0.45 * smoothstep(0.06, 0.26, a.z)), fine); d1 = mix(0.5, a.y, fine); }
            else {
                float x = q.x * K(20.0) + (nz(vec2(q.x * K(0.9), q.y * K(0.33)), 0.90).r - 0.5) * 3.2, c = fract(x), row = cellOf(floor(x), K(20.0) * WRAP), v = 1.0 - smoothstep(0.014, 0.036, px);
                s1 = mix(0.6, sqrt(sat(4.0 * c * (1.0 - c))), v); d1 = mix(0.5, hash12(vec2(row, cellOf(floor(q.y * 1.5 + hash12(vec2(row, 3.0)) * 9.0), 192.0))), v);
            }
            alb = mix(mean, tex, 0.85) * (0.42 + 0.62 * s1) * (0.72 + 0.56 * d1) * (0.88 + 0.24 * F.r);
            h = s1 * 0.014 + d1 * 0.012 + lv * 0.010; smoothness = 0.26 + 0.16 * d1;
        } else if (id == ID_GLOWSTONE) {    // clumps of crystal: cloudy outside, bright at the core
            vec3 a = (mid = min(mid, cellVis(K(4.6)))) > 0.0 ? stones(q * K(4.6) + (M.rg - 0.5) * 0.5, K(4.6) * WRAP) : vec3(0.5);
            float cut = mix(1.0, smoothstep(0.0, 0.09, a.x), mid), t = mix(0.5, a.y, mid);
            alb = tex * (0.66 + 0.60 * t) * mix(0.46, 1.0, cut) * (0.86 + 0.28 * F.r);
            h = cut * 0.018 + t * 0.026 + lv * 0.012; smoothness = 0.58 + 0.20 * t * cut;
        } else if (id == 104) {             // sea lantern: ground glass between ridges
            float seam = spriteSeam(rect, f, 0.15 + px * n) * vis;
            alb = tex * (0.88 + 0.16 * M.r + 0.08 * F.r) * mix(1.0, 0.70, seam); h = lv * 0.024 - seam * 0.006 + F.r * 0.001; smoothness = 0.74 - 0.3 * seam;
        } else if (id == 106) {             // magma: cooled plates, the melt shines through the cracks
            mid = min(mid, cellVis(K(1.9))); vec3 a = mid > 0.0 ? plates(q * K(1.9) + (M.rg - 0.5) * 0.45, vec2(K(1.9) * WRAP)) : vec3(0.3, 0.5, 0.5);
            float w = 0.025 + 0.085 * M.b, hot = mix(0.22, smoothstep(w, w * 0.25, a.x), mid), warm = smoothstep(w * 3.5, w, a.x) * mid;
            alb = mix(luma(mean) * vec3(0.52, 0.36, 0.31) * (0.70 + 0.60 * F.r) * (0.75 + 0.5 * a.y) + vec3(0.10, 0.012, 0.0) * warm, vec3(1.0, 0.30, 0.045) * (0.65 + 0.35 * lv + 0.25 * F.g), hot);
            h = (1.0 - hot) * (0.028 + 0.016 * a.z) + F.r * 0.006; smoothness = 0.16 + 0.12 * F.r;
        } else if (id == ID_SCULK) {        // soft, creased tissue
            float fold = smoothstep(0.0, 0.16, abs(M.r - 0.5 + (F.r - 0.5) * 0.18));
            alb = tex * (0.60 + 0.50 * mix(0.7, fold, mid)) * (0.84 + 0.32 * F.g); h = fold * 0.024 * mid + F.g * 0.006 + lv * 0.010; smoothness = 0.46 + 0.14 * fold;
        } else if (id == ID_CRYING) {       // obsidian shards with tears in the cracks
            vec3 a = (mid = min(mid, cellVis(K(2.4)))) > 0.0 ? stones(q * K(2.4) + (M.ra - 0.5) * 0.4, K(2.4) * WRAP) : vec3(0.5);
            float cut = mix(1.0, smoothstep(0.0, 0.04, a.x), mid);
            alb = tex * (0.70 + 0.55 * a.y) * mix(1.5, 1.0, cut) * (0.90 + 0.20 * F.r); h = a.y * 0.022 + cut * 0.006 + sin(a.z * 40.0) * 0.0006 * fine; smoothness = 0.80 - 0.2 * (1.0 - cut);
        } else if (id >= 109 && id <= 111) {      // froglight: smooth resin with soft layers
            float lay = nz(vec2(q.x * K(0.22) + M.r * 0.1, q.y * K(1.3)), 1.30).r;
            alb = tex * (0.62 + 0.62 * mix(0.5, lay, mid) + 0.12 * F.r); h = lv * 0.016 + lay * 0.006 * mid; smoothness = 0.62 + 0.10 * lay;
        } else {                            // kelp, bee nest: folded layers of the sprite
            float a = nz(vec2(q.x * K(0.35) + M.r * 0.2, q.y * K(1.9)), 1.90).r;
            alb = tex * (0.70 + 0.36 * mix(0.5, a, mid) + 0.22 * F.r); h = lv * 0.036 + a * 0.010 * mid + F.r * 0.004; smoothness = 0.26 + 0.16 * a;
        }
    } else {                                // bricks, dressed stone, concrete
        float pore = smoothstep(0.22, 0.12, F.g) * smoothstep(0.50, 0.38, M.g);
        alb = mix(mean, tex, 0.92) * (0.78 + 0.26 * M.r + 0.18 * F.r) * (0.90 + 0.20 * L) * (1.0 - 0.35 * pore);
        h = min(rl, 1.15) * 0.030 + F.r * 0.006 + M.r * 0.010 - pore * 0.006;
        smoothness = 0.22 + 0.14 * F.r;
    }
}
// ---- Relief: the surface is sunk below the face of the block and looked up along the line of sight ----
// Depth in blocks between the highest and the lowest point
float reliefDepth(int id) {
    if (isDrawn(id) || id == ID_WOOL) return RELIEF_DEPTH * (id == ID_SPONGE ? 0.090 : id == ID_GLOWSTONE || id == ID_WART || id == 108 || id == 106 ? 0.050 : id == ID_WOOL ? 0.018 : id == ID_HAY ? 0.026 : id == ID_COMB || id == ID_GOURD || id == ID_LANTERN || id == ID_EMBOSS ? 0.040 : id == ID_GLAZED || id == ID_CARVED || id == ID_MARBLE_CUT || id == 104 || id == ID_COPPER ? 0.030 : 0.0);
    return RELIEF_DEPTH * (id == ID_COBBLE || id == ID_BASALT ? 0.085 : id == ID_LOG ? 0.070 : id == ID_STONE || id == ID_NETHER || id == ID_NYLIUM || id == ID_SLATE || id == ID_DRIP || id == ID_BEDROCK || id == ID_MOSS || isOre(id) ? 0.065 : id == ID_DIRT || id == ID_GRASS || id == ID_LITTER || id == ID_MASONRY || id == ID_SOULSAND || id == ID_SOULSOIL || id == ID_BLACKSTONE ? 0.050
         : id == ID_END_STONE ? 0.075 : id == ID_PORE ? 0.045 : id == ID_WOOD || id == ID_GRAVEL || id == ID_TUFF ? 0.035 : id == ID_SANDSTONE ? 0.030 : id == ID_MINERAL || id == 102 || id == 138 ? 0.050 : 0.0);
}
// Joints of boards and bricks, read from the sprite: dark lines, and mortar that is greyer than the stones. 1: surface, 0: joint
float spriteRelief(vec4 rect, vec2 fq, vec3 mean) {
    vec2 as = vec2(textureSize(gtexture, 0)), p = rect.xy + (fract(fq) * 2.0 - 1.0) * rect.zw, f = fract(p * as - 0.5);
    f = smoothstep(0.22, 0.78, f);
    p = clamp(p, rect.xy - rect.zw + 1.0 / as, rect.xy + rect.zw - 1.0 / as);
    vec4 r = textureGather(gtexture, p, 0), b = textureGather(gtexture, p, 2);
    vec4 h = smoothstep(0.64, 0.90, r / max(mean.r, 0.02)) * (1.0 - smoothstep(1.22, 1.50, b / max(r, 0.02) * mean.r / max(mean.b, 0.02)));
    return mix(mix(h.w, h.z, f.x), mix(h.x, h.y, f.x), f.y);
}
// Height of the surface, 0..1. This runs many times per pixel. Most kinds are cells of some sort: they only pick a size and a shape here and share one call of stones(),
// as every copy of that loop makes the program longer and all of it slower
float reliefHeight(int id, bool ends, vec2 q, vec2 fq, vec4 rect, vec4 host) {
    vec3 mean = host.rgb; bool ore = isOre(id);
    if (id == ID_MASONRY || id == ID_WOOD) return spriteRelief(rect, fq, mean);
    if (id == ID_WOOL) return knit(q).x;
    vec4 M = nz(q * K(1.0 / 1.9), 0.53); vec2 w = M.rg - 0.5;
    // s: cells per block, bent: how much the noise bends them. Either flat stones with gaps from lo to hi wide, uneven by tilt, or round ones: the wider, the lower round is
    float s = 0.0, bent = 0.0, lo = 0.0, hi = 0.1, tilt = 0.0, ball = 0.0, m = 0.0, rim = 0.0;
    if (ore) {
        if (host.w > 0.5) { vec2 d = 0.5 - abs(fq - 0.5); rim = 1.0 - smoothstep(RIM, RIM + 0.022, min(d.x, d.y)); if (rim >= 1.0) return 1.0; fq = clamp(fq, 1.5 * RIM, 1.0 - 1.5 * RIM); }
        vec3 c; m = oreMask(rect, fq, host, c); rim = max(M.r * 0.50, rim); if (m <= 0.2) return rim;
        s = K(6.0);
    }
    else if (id == ID_NETHER || id == ID_NYLIUM) { vec3 a = crust(q, ends, M); return (0.60 + 0.40 * a.z) * (0.18 + 0.82 * a.x); }
    else if (id == ID_END_STONE) return moonRock(q, ends, M);
    else if (id == ID_COBBLE) { s = K(2.7); bent = 0.35; lo = 0.02; hi = 0.16; }
    else if (id == ID_GRAVEL) { s = K(7.5); bent = 0.20; lo = 0.02; hi = 0.22; }
    else if (id == ID_MINERAL && luma(toLinear(mean)) > 0.05) { s = K(4.5); bent = 0.7; ball = 1.25; }
    else if (id == ID_MINERAL || id == 102 || id == 138) { s = K(3.6); bent = 0.5; }
    else if (id == ID_SOULSOIL) { s = K(2.3); bent = 0.30; lo = 0.015; hi = 0.085; }
    else if (id == ID_BLACKSTONE) { s = K(1.9); bent = 0.55; hi = 0.035; tilt = 0.65; w = M.ra - 0.5; }
    else if (id == ID_BEDROCK) { s = K(1.5); bent = 0.9; lo = 0.01; hi = 0.12; tilt = 0.55; }
    else if (id == ID_MOSS) { s = K(2.9); bent = 0.9; ball = 1.15; }
    else if (id == ID_TUFF) { s = K(5.2); bent = 0.35; w = nz(q * K(1.9), 1.90).ra - 0.5; }
    else if (id == ID_BASALT) {
        if (!ends) { float c = fract(q.x * K(3.5) + (nz(vec2(q.x * K(0.25), q.y * K(0.12)), 0.25).r - 0.5) * 0.5); return sqrt(sat(4.0 * c * (1.0 - c))); }
        s = K(3.5); lo = 0.02; hi = 0.14;
    }
    else if (isDrawn(id)) {
        if (id == ID_WART) { s = K(2.9); bent = 0.9; ball = 1.15; } else if (id == 108) { s = K(6.0); bent = 0.8; ball = 1.25; } else if (id == ID_GLOWSTONE) { s = K(4.6); bent = 0.5; hi = 0.09; tilt = 0.6; }       // as in craftedMaterial
        else if (id == ID_SPONGE) return spongePores(q, M.rg);
        else if (id == 106) { vec3 a = plates(q * K(1.9) + w * 0.45, vec2(K(1.9) * WRAP)); float g = 0.025 + 0.085 * M.b; return smoothstep(g * 0.25, g, a.x) * (0.65 + 0.35 * a.z); }
        else if (id == ID_HAY) {
            if (ends) return 1.0;
            float c = fract(q.x * K(20.0) + (nz(vec2(q.x * K(0.9), q.y * K(0.33)), 0.90).r - 0.5) * 3.2); return sqrt(sat(4.0 * c * (1.0 - c)));
        }
        else if (id == ID_COMB) {
            vec2 p = q * K(7.0), n = vec2(1.0, 896.0 / 517.0), a = mod(p, n) - n * 0.5, b = mod(p - n * 0.5, n) - n * 0.5, d = dot(a, a) < dot(b, b) ? a : b, c = abs(d), id2 = cellOf(floor(p - d + 0.25), vec2(K(7.0) * WRAP));
            return mix(0.62, max(1.0 - smoothstep(0.05, 0.13, 0.5 - max(c.x, c.x * 0.5 + c.y * 0.8660254)), step(0.55, hash12(id2 + 3.0)) * 0.55), 1.0 - smoothstep(0.018, 0.050, gPx));
        }
        else return spriteLevel(rect, fq, mean);
    }
    if (s > 0.0) {
        vec3 a = stones(q * s + w * bent, s * WRAP);
        if (ore) return max(rim, oreBulge(m, a));
        if (id == ID_TUFF) return 0.5 * M.r + 0.5 * smoothstep(0.62, 0.66, a.y) * smoothstep(0.10, 0.20, a.x);
        if (ball > 0.0) return 1.0 - sq(min(a.z * ball, 1.0));
        float h = smoothstep(lo, hi, a.x) * (1.0 - tilt + tilt * a.y); return id == ID_COBBLE || id == ID_GRAVEL ? sqrt(h) : h;
    }
    if (id == ID_LOG) return ends ? 1.0 : smoothstep(0.02, 0.22, abs(nz(vec2(q.x * K(1.10) + w.x * 0.16, q.y * K(0.16)), 1.10).r - 0.5));
    if (id == ID_SLATE && !ends) {
        float L = nz(q * K(1.0 / 13.0), 0.08).r, y = q.y + ((L - 0.5) * 1.5 + w.x * 0.20) * 0.35, a = nz(vec2(q.x * K(0.11) + y * 0.1875, y * 0.75), 0.75).r;
        return smoothstep(0.40, 0.47, a) * 0.5 + smoothstep(0.54, 0.61, a) * 0.5;
    }
    if (id == ID_DRIP) return smoothstep(0.25, 0.75, nz(vec2((q.x + (nz(vec2(q.x * K(0.30), q.y * K(0.08)), 0.30).r - 0.5) * 0.5) * K(0.85), q.y * K(0.06)), 0.85).r);
    if (id == ID_PORE) return 1.0 - smoothstep(0.52, 0.66, M.g);
    vec4 F = nz(q * K(1.9), 1.90);
    return smoothstep(0.25, 0.75, id == ID_SOULSAND ? M.r * 0.7 + F.r * 0.3 : id == ID_DIRT || id == ID_GRASS || id == ID_LITTER ? M.g * 0.5 + F.r * 0.3 + M.r * 0.2 : M.r * 0.55 + M.a * 0.20 + F.r * 0.25);
}
// V, L: directions in the frame of the face, z along its normal. scale: from blocks to fq. Returns the shift in blocks.
// close: 1 near by, where the shift is seen, 0 where only the shading is left: one look at the height, one towards the sun. seen: 0 once the pattern is too small as well
// height: 0..1 at the visible point, shade: share of the sun that reaches it
// All looks at the height share one loop: the code of reliefHeight is long, and every further copy of it slows down all of them
vec2 reliefShift(int id, bool ends, vec2 q, vec2 fq, vec2 scale, vec4 rect, vec4 mean, vec3 V, vec3 L, float full, float close, float seen, float dither, float px, out float height, out float shade) {
    float depth = full * close, hN = 1.0, sN = 1.0, hF = 1.0, sF = 1.0; vec2 ray = -V.xy / max(V.z, 0.22) * depth, sun = L.xy / max(L.z, 0.25), o = vec2(0.0), at = o;
    if (close > 0.0 || seen > 0.0) {
        // as many steps as the way along the surface needs, not one for less than two pixels: seen from the front a third of what a flat angle takes. No whole number, it would jump while the view turns
        float dt = 1.0 / (min(1.5 + length(ray) / max(0.020, px * 2.0), mix(14.0, 7.0, sat(V.z))) * (id == ID_SPONGE ? 2.0 : 1.0)), t = 0.0, t0 = 0.0, h0 = 1.0, k = 0.0, n = 0.0, m = 0.0; int stage = close > 0.0 ? 0 : 2;
        gPx = stage == 0 ? 0.0 : px;         // many steps: straight from the full noise
        for (int i = 0; i < 40; i++) {
            float h = reliefHeight(id, ends, q + at, fq + at * scale, rect, mean);
            if (stage == 0) {           // down along the line of sight
                if (1.0 - t > h) { t0 = t; h0 = h; t = min(t + dt, 1.0); at = ray * t; continue; }
                float a = (1.0 - t0) - h0, b = h - (1.0 - t); t = mix(t0, t, a + b > 1e-4 ? sat(a / (a + b)) : 0.0); o = ray * t; hN = 1.0 - t;          // crossing between the last two looks
                if (L.z > 0.05 && hN < 0.95) { n = floor(clamp(length(sun) * depth * t / max(0.030, px * 2.0) + 1.5, 2.0, 4.0)); k = (0.4 + 0.6 * dither) / n * t; at = o + sun * depth * k; stage = 1; continue; }
            } else if (stage == 1) {            // from there towards the sun
                sN = min(sN, 1.0 - sat((h - hN - k) * 4.0)); m += 1.0;
                if (m < n) { k = (m + 0.4 + 0.6 * dither) / n * (1.0 - hN); at = o + sun * depth * k; continue; }
            } else if (stage == 2) {
                hF = h; if (L.z <= 0.05 || h >= 0.95) break;
                at = sun * full * 0.45 * (1.0 - h); stage = 3; continue;
            } else { sF = 1.0 - sat((h - hF - 0.45 * (1.0 - hF)) * 4.0); break; }
            if (close >= 1.0 || seen <= 0.0) break;
            stage = 2; gPx = px; at = vec2(0.0);
        }
        gPx = px;
    }
    height = mix(mix(0.80, hF, seen * 0.85), hN, close); shade = mix(mix(0.92, sF, seen), sN, close); return o;
}
#ifdef EDGE_BLEND
// soil, sand, snow: what water carries. The rest is rock
bool isLoose(int id) { return isSoft(id) || id == ID_DIRT || id == ID_GRASS || id == ID_SOULSOIL || id == ID_MOSS || id == ID_LITTER || id == ID_CLAY || id == ID_MUD || id == ID_NYLIUM; }
// Ground at a place next to this one, 0: none, or covered by another block: that border is a corner, not a transition
int groundAt(ivec3 p, ivec3 n) {
    int id = int(texelFetch(voxelSampler, p, 0).r); id = id == VX_SAND ? ID_SAND : id == VX_SNOW ? ID_SNOW : id;
    if (!isGround(id) || drawnAs(id) != id || keepsSprite(id)) return 0;
    int above = int(texelFetch(voxelSampler, p + n, 0).r); return above == 0 || above == ID_PARTIAL || above == ID_WATER ? id : 0;
}
// Which block shows at this point. Beds of rock reach into each other sideways and hardly up or down. Loose ground spreads over the rock next to it and
// runs down the rock below it, up to two blocks, but no rock gets into loose ground. Both sides of a border evaluate the same field, so the seam matches
// without knowing about each other. False if the point stays with its own block. wash: colour and strength of what is stained beyond the seam
// over: how far a helper pixel lies beyond the edge of its face, in blocks
bool blendBlock(int me, vec3 scene, vec3 N, vec2 q, vec2 over, vec3 T, vec3 B, out int id, out vec4 spr, out vec4 wash) {
    id = 0; spr = wash = vec4(0.0); float k = 1.0 - smoothstep(50.0, 62.0, length(scene)); vec3 v = sceneToVoxel(scene) - N * 0.1;
    if (k <= 0.0 || !inVoxel(v) || keepsSprite(me)) return false;
    bool wall = abs(N.y) < 0.5, loose = isLoose(me); vec3 own = v - T * over.x - B * over.y; ivec3 p = ivec3(floor(own)), n = ivec3(round(N)), t = ivec3(round(T)), b = ivec3(round(B));
    vec2 f = fract(vec2(dot(own, T), dot(own, B))) + over; float d = 1.0, down = 0.0; ivec3 at = p; int g = 0, h[12]; bool other = false;
    for (int i = 0; i < 12; i++) h[i] = int(texelFetch(voxelSampler, p + t * (i % 3 - 1) + b * (i / 3 - 2), 0).r);         // two blocks above, one above, this one and one below. All at once: asking one by one takes longer
    for (int i = 3; i < 12; i++) other = other || (h[i] != h[7] && h[i] != 0);
    bool above = h[0] != h[7] || h[1] != h[7] || h[2] != h[7]; if (!other && (loose || !wall || !above)) return false;          // most of the ground: the same block all around
    if (!loose) for (int i = wall ? 0 : 3; i < 12; i++) {
        if (h[i] == h[7] || (h[i] != VX_SAND && h[i] != VX_SNOW && !isLoose(h[i]))) continue;
        ivec2 o = ivec2(i % 3 - 1, i / 3 - 2); vec2 gap = max(max(vec2(o) - f, f - vec2(o) - 1.0), 0.0), u = wall ? vec2(gap.x / 0.80, gap.y / (o.y < 0 ? 1.75 : 0.30)) : gap / 0.92; float l = length(u);        // 1: as far as it ever gets
        if (l >= d) continue;
        ivec3 a1 = p + t * o.x + b * o.y; int id1 = groundAt(a1, n); if (id1 == 0 || (o.y == -2 && groundAt(a1 + b, n) == 0)) continue;
        d = l; g = id1; at = a1; down = wall && o.y < 0 ? u.y / max(u.x + u.y, 1e-3) : 0.0;         // the nearest loose ground
    }
    vec2 w1 = wild(q, vec2(K(0.55), K(0.47))), c = nz(q * K(1.7) + w1 * 0.6, 1.70).ra - 0.5;           // the fine grain of the picture, shifted about so it does not come back either
    if (g != 0) {
        vec4 s = wall ? texelFetch(spriteSide, at, 0) : texelFetch(spriteTop, at, 0); vec2 far1 = wild(q, vec2(K(0.19), K(0.15))), mid1 = nz(q * K(1.0 / 1.3) + w1 * 0.7 + 0.31, 0.77).ra;
        // most of it stays close, here and there it gets far. From above it runs down in streaks
        float r = 0.20 + 0.36 * smoothstep(0.25, 0.80, far1.x) + 0.34 * smoothstep(0.35, 0.85, w1.y) + 0.55 * (smoothstep(0.34, 0.68, mid1.y * 0.6 + mid1.x * 0.4) - 0.40);
        if (down > 0.0) { vec2 run = wild(q, vec2(K(1.30), K(0.16))), thin = wild(q, vec2(K(3.4), K(0.42))); r += down * (1.70 * smoothstep(0.52, 0.92, run.x) * (0.3 + far1.y) + 0.36 * (thin.x - 0.5) - 0.14); }
        r = max(r, 0.10 + 0.30 * mid1.x); if (r > 0.5) r = 1.0 - 0.25 / r;         // runs out slowly, a hard limit would draw a straight line
        float e = d / (k * r) + c.x * 0.55 * (1.0 - d);
        if (s.x + s.y > 0.0) {
            if (e < 0.74) { id = g; spr = s; return true; }
            vec2 tb = unpack8(s.w); vec3 dye = textureLod(gtexture, s.xy, spriteLod(vec2(tb.y * 255.0) / vec2(textureSize(gtexture, 0)))).rgb * vec3(unpack8(s.z), tb.x);
            wash = vec4(toLinear(dye), 0.90 * smoothstep(1.12, 0.76, e + (mid1.x - 0.5) * 0.7 + c.y * 0.3) * smoothstep(1.0, 0.75, d));
        }
    }
    if (!other) return false;
    vec2 w;
    vec2 mid2 = nz(q * K(1.0 / 1.3) + w1.yx * 0.7, 0.77).ar - 0.5;
    if (wall && !loose) {           // beds: far to the side, in thin tongues, and little up or down
        vec2 bed = wild(q, vec2(K(0.13), K(0.80))), leaf = wild(q, vec2(K(0.40), K(2.3))), wave = wild(q, vec2(K(0.33), K(0.20)));
        w = vec2((smoothstep(0.15, 0.85, bed.x) - 0.5) * 1.25 + (smoothstep(0.15, 0.85, leaf.x) - 0.5) * 0.62 + mid2.x * 0.55 + c.x * 0.20, (wave.x - 0.5) * 0.70 + (w1.y - 0.5) * 0.42 + mid2.y * 0.62 + c.y * 0.22);
    } else w = (smoothstep(0.15, 0.85, wild(q, vec2(K(0.27), K(0.24)))) - 0.5) * 1.35 + (smoothstep(0.15, 0.85, w1) - 0.5) * 0.95 + mid2 * 1.15 + c * 0.30;
    vec2 most = wall ? vec2(loose ? 0.60 : 0.95, 0.55) : vec2(0.70); w *= k; w /= sqrt(1.0 + w * w / (most * most));          // never past the next block, and never cut off straight
    for (int i = 0; i < 3; i++) {         // where a third block is in the way the seam goes on straight at it
        ivec3 at = ivec3(floor(v + (i == 2 ? vec3(0.0) : T * w.x) + (i == 1 ? vec3(0.0) : B * w.y))); if (at == p) { if (i == 0) return false; continue; }
        id = groundAt(at, n); if (id == 0 || isLoose(id) != loose) continue;
        spr = wall ? texelFetch(spriteSide, at, 0) : texelFetch(spriteTop, at, 0); return spr.x + spr.y > 0.0;
    }
    return false;
}
#endif
#endif
