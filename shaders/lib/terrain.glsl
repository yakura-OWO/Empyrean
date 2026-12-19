#ifndef TERRAIN_GLSL
#define TERRAIN_GLSL
// Realistic ground and building materials, drawn over the colours of whatever resource pack is loaded.
// Patterns live in world space, so they never repeat per block. Needs noisetex, gtexture and blocks.glsl.
#ifdef EDGE_BLEND
uniform usampler3D voxelSampler;
uniform sampler3D spriteTop, spriteSide;
#endif

// World coordinates are wrapped every 128 blocks: far from the origin floats are too coarse for fine grain.
// Scales rounded to 1/128 keep the patterns seamless across the wrap.
#define WRAP 128.0
#define K(s) (floor((s) * WRAP + 0.5) / WRAP)
bool isGround(int id) { return (id >= ID_STONE && id <= ID_NETHER) || id == ID_SAND || id == ID_SNOW; }
bool isOre(int id) { return id >= ID_ORE && id <= 139 && id != 138; }
bool isMineral(int id) { return id == ID_LAPIS || id == ID_MINERAL || id == 102 || id == 138; }
// Size of a pixel on the surface. Leaning towards its short side keeps floors and side walls detailed when they are
// seen at an angle; the long side alone would treat them as if they were far away.
float footprint(vec2 q) { float a = length(dFdx(q)), b = length(dFdy(q)); return pow(max(min(a, b), 1e-5), 0.72) * pow(max(max(a, b), 1e-5), 0.28); }
bool isCrafted(int id) { return id == ID_LOG || id == ID_WOOD || id == ID_MASONRY || id == ID_FRAMED || isMineral(id); }
float spriteLod(vec2 halfSize) { vec2 n = halfSize * vec2(textureSize(gtexture, 0)) * 2.0; return log2(max(min(n.x, n.y), 1.0)); }     // one texel covers the sprite

// Sprite without visible pixels: bilinear between texels, wrapped at the border. q: position on the face in blocks
vec3 smoothSprite(vec2 mid, vec2 halfSize, vec2 q, vec2 warp, float px) {
    vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(halfSize * as * 2.0 + 0.5), 1.0), t = fract(q + warp / n) * n - 0.5;
    float lod = log2(max(px * n.x, 1e-4));
    if (lod > 0.5) {        // stay clear of the neighbouring sprites, which bleed in at lower resolutions
        lod = min(lod, 4.0); vec2 lim = max(1.0 - exp2(ceil(lod)) / n, vec2(0.0));
        return toLinear(textureLod(gtexture, mid + clamp(fract(q) * 2.0 - 1.0, -lim, lim) * halfSize, lod).rgb);
    }
    ivec2 b = ivec2(floor((mid - halfSize) * as + 0.5)), i = ivec2(floor(t)), m = ivec2(n);
    vec2 f = t - vec2(i); f = f * f * (3.0 - 2.0 * f);
    ivec2 i0 = (i + m) % m, i1 = (i + 1) % m;
    vec3 c = mix(mix(texelFetch(gtexture, b + i0, 0).rgb, texelFetch(gtexture, b + ivec2(i1.x, i0.y), 0).rgb, f.x),
                 mix(texelFetch(gtexture, b + ivec2(i0.x, i1.y), 0).rgb, texelFetch(gtexture, b + i1, 0).rgb, f.x), f.y);
    return toLinear(c);
}
vec4 detail(vec2 p, float w) { return w > 0.0 ? mix(vec4(0.5), textureLod(noisetex, p, 0.0), w) : vec4(0.5); }
vec2 grassUV(vec2 q, float a, vec2 s) { float c = cos(a), n = sin(a); return vec2(dot(q, vec2(K(c * s.x), K(-n * s.x))), dot(q, vec2(K(n * s.y), K(c * s.y)))); }
// cells of pebbles / cobbles. x: distance to the gap, y: random value of the stone
vec3 stones(vec2 p, float period) {
    vec2 c = floor(p), id = c, o = vec2(0.0); float d1 = 9.0, d2 = 9.0;
    for (int i = 0; i < 9; i++) {
        vec2 k = c + vec2(i % 3 - 1, i / 3 - 1), w = mod(k, period), r = k + 0.12 + 0.76 * vec2(hash12(w + 3.7), hash12(w + 41.3)) - p;
        float l = length(r);
        if (l < d1) { d2 = d1; d1 = l; id = w; } else d2 = min(d2, l);
    }
    return vec3(d2 - d1, hash12(id + 17.3), d1);
}
// tex: smoothed sprite, mean: its average. h: height in blocks for the normal
void terrainMaterial(int id, vec3 tex, vec3 mean, vec2 q, bool top, float px, inout vec3 alb, out float h, inout float smoothness) {
    float fine = 1.0 - smoothstep(0.004, 0.022, px), mid = 1.0 - smoothstep(0.020, 0.110, px);
    // detail smaller than a pixel is not even looked up
    vec4 L = textureLod(noisetex, q * K(1.0 / 13.0), 0.0), M = detail(q * K(1.0 / 1.9), mid), F = detail(q * K(1.9), fine);
    float grain = fine > 0.0 ? (textureLod(noisetex, q * K(3.1), 0.0).b - 0.5) * fine : 0.0;
    vec3 rel = clamp(tex / max(mean, vec3(0.01)), 0.3, 2.2);
    float rl = luma(rel);
    h = 0.0;
    if (id == ID_STONE || id == ID_NETHER) {        // rock: worn faces, fissures, mineral stains
        float body = M.r * 0.55 + M.a * 0.20 + F.r * 0.25;
        float crack = mix(1.0, smoothstep(0.0, 0.07, abs(M.a - 0.5 + (F.r - 0.5) * 0.30)), mid * smoothstep(0.52, 0.72, L.r) * 0.8);
        float fiss = mix(1.0, smoothstep(0.0, 0.05, abs(M.r - 0.42 + (F.a - 0.5) * 0.30)), mid * smoothstep(0.50, 0.75, L.g) * 0.6);
        alb = mean * mix(vec3(1.0), rel, 0.38) * (0.52 + 0.96 * body) * (0.90 + 0.20 * textureLod(noisetex, vec2(q.x * K(0.11), q.y * K(0.9) + M.r * 0.15), 0.0).r) * mix(0.60, 1.0, crack * fiss) * (1.0 + grain * 0.16);
        alb *= mix(vec3(1.06, 1.0, 0.93), vec3(0.93, 0.98, 1.05), L.a) * (0.88 + 0.24 * L.g);
        h = body * 0.055 + min(crack, fiss) * 0.016 + grain * 0.002;
        smoothness = 0.16 + 0.16 * F.r;
    } else if (id == ID_GRASS && top) {             // blades in tufts, drier patches
        vec2 w = (M.rg - 0.5) * 0.5;
        float a = 0.59, b = 0.59;
        if (fine > 0.0) { a = textureLod(noisetex, grassUV(q + w * 0.22, 0.5, vec2(11.0, 2.3)), 0.0).r; b = textureLod(noisetex, grassUV(q - w * 0.22, -0.7, vec2(9.4, 2.1)) + 0.37, 0.0).r; }
        float bl = mix(0.5, max(a, b) * 0.85, fine);
        float tuft = M.r * 0.6 + M.g * 0.4;
        alb = mean * mix(vec3(1.0), rel, 0.22) * (0.30 + 0.80 * bl + 0.46 * tuft);
        alb = mix(vec3(luma(alb)), alb, 0.80) * vec3(1.06, 0.94, 0.95);
        alb *= mix(vec3(0.90, 1.0, 0.86), vec3(1.42, 1.04, 0.70), smoothstep(0.36, 0.78, L.r * 0.7 + M.a * 0.3));
        h = bl * 0.009 + tuft * 0.028;
        smoothness = 0.14 + 0.12 * bl;
    } else if (id == ID_DIRT || id == ID_GRASS) {   // crumbs with a few pebbles
        float crumb = M.g * 0.5 + F.r * 0.3 + M.r * 0.2, peb = smoothstep(0.62, 0.84, F.g) * fine;
        alb = mean * mix(vec3(1.0), rel, 0.45) * (0.50 + 0.98 * crumb) * (0.90 + 0.20 * L.r) * (1.0 + grain * 0.22);
        alb = mix(vec3(luma(alb)), alb, 0.78);
        alb = mix(alb, vec3(luma(mean)) * vec3(1.35, 1.28, 1.18), peb * 0.45);
        h = crumb * 0.050 + peb * 0.006;
        smoothness = 0.10 + 0.10 * peb;
    } else if (id == ID_SAND) {                     // wind ripples and single grains
        vec2 d = floor(vec2(13.94, 9.69) / TAU * WRAP) * TAU / WRAP;
        float s = dot(q, d) + (M.r - 0.5) * 7.0 + (L.r - 0.5) * 24.0, r = top ? (0.5 + 0.5 * sin(s)) * mid * smoothstep(0.30, 0.62, L.a) : 0.0;
        alb = mean * mix(vec3(1.0), rel, 0.22) * (0.88 + 0.09 * r + 0.16 * (M.r - 0.5) + 0.10 * L.g) * (1.0 + grain * 0.34);
        h = r * 0.012 + M.r * 0.026 + grain * 0.0016;
        smoothness = 0.16 + 0.22 * step(0.46, grain);
    } else if (id == ID_SNOW) {
        alb = mean * (0.94 + 0.08 * M.r) * (1.0 + grain * 0.05);
        h = M.r * 0.035 + L.r * 0.10 + grain * 0.0012;
        smoothness = 0.30 + 0.45 * step(0.475, grain);
    } else if (id == ID_GRAVEL || id == ID_COBBLE) {
        bool big = id == ID_COBBLE;
        float v = big ? mid : 1.0 - smoothstep(0.008, 0.030, px);
        vec3 s = v > 0.0 ? stones(q * (big ? K(2.7) : K(7.5)) + (M.rg - 0.5) * (big ? 0.35 : 0.2), (big ? K(2.7) : K(7.5)) * WRAP) : vec3(0.5);
        float gap = mix(1.0, smoothstep(0.02, big ? 0.16 : 0.22, s.x), v);
        vec3 hue = mix(vec3(1.10, 1.0, 0.90), vec3(0.92, 0.98, 1.06), fract(s.y * 7.3));
        alb = mean * mix(vec3(1.0), rel, 0.18) * mix(1.0, 0.68 + 0.62 * s.y, v) * mix(vec3(1.0), hue, v) * mix(0.30, 1.04, gap) * (0.80 + 0.40 * F.r) * (1.0 + grain * 0.12);
        h = sqrt(gap) * (big ? 0.085 : 0.034) * v + F.r * 0.010 + M.r * 0.012;
        smoothness = 0.14 + 0.18 * gap * s.y;
    }
}
// Ores: the rock around them continues the neighbouring stone, the mineral stands out of it as broken crystals
void oreMaterial(int id, vec3 tex, vec3 host, vec2 q, float px, inout vec3 alb, out float h, inout float smoothness, inout float f0, inout float emission) {
    vec3 rock; float rs = 0.2, rh;
    terrainMaterial(id == 139 || host.r > host.g * 1.8 ? ID_NETHER : ID_STONE, host, host, q, false, px, rock, rh, rs);
    vec3 a = toSrgb(tex), b = toSrgb(host);
    float m = smoothstep(0.10, 0.20, length(a - b) + abs(luma(a) - luma(b)) * 0.5), mid = 1.0 - smoothstep(0.012, 0.060, px);
    vec3 s = m > 0.0 && mid > 0.0 ? stones(q * K(8.5), K(8.5) * WRAP) : vec3(0.5);          // only where there is ore
    float cut = mix(1.0, smoothstep(0.0, 0.10, s.x), mid), tilt = mix(0.5, s.y, mid);
    vec3 ore = mix(tex, tex / max(luma(tex), 0.02) * luma(tex), 0.5) * (0.62 + 0.75 * tilt) * mix(0.55, 1.0, cut);
    bool metal = id == 134 || id == 135, gem = id <= 133, coal = id == 137;
    if (coal) ore *= 0.55;
    alb = mix(rock * mix(1.0, 0.62, smoothstep(0.02, 0.10, length(a - b)) * (1.0 - m)), ore, m);      // shaded rim where the rock ends
    h = mix(rh, rh + 0.030 + tilt * 0.020 * mid, m) + cut * 0.006 * m;
    smoothness = mix(rs, gem ? 0.80 + 0.14 * tilt : metal ? 0.62 + 0.14 * tilt : coal ? 0.46 + 0.20 * tilt : 0.40 + 0.12 * tilt, m);
    f0 = m > 0.5 ? (metal ? 1.0 : gem ? 0.10 : 0.05) : 0.035;
    emission *= m;
}
// Wood and masonry keep their own layout and gain fibres, pores and relief. q.x runs along the sprite's u axis
void craftedMaterial(int id, vec3 tex, vec3 mean, vec2 q, vec2 f, bool ends, float px, inout vec3 alb, out float h, inout float smoothness) {
    float fine = 1.0 - smoothstep(0.004, 0.022, px), mid = 1.0 - smoothstep(0.020, 0.110, px);
    vec4 M = detail(q * K(1.0 / 1.9), mid), F = detail(q * K(1.9), fine);
    float L = textureLod(noisetex, q * K(1.0 / 11.0), 0.0).r, rl = luma(tex) / max(luma(mean), 0.01);
    alb = tex;
    if (id == ID_LOG && !ends) {            // bark: deep vertical furrows
        float a = textureLod(noisetex, vec2(q.x * K(1.10) + (M.r - 0.5) * 0.16, q.y * K(0.16)), 0.0).r, b = textureLod(noisetex, vec2(q.x * K(3.1), q.y * K(0.42)), 0.0).a;
        float fur = mix(0.7, smoothstep(0.02, 0.22, abs(a - 0.5)), mid) * 0.75 + mix(0.5, b, fine) * 0.25;
        alb = mix(mean, tex, 0.60) * (0.42 + 0.80 * fur) * (0.88 + 0.24 * L);
        h = fur * 0.060 + rl * 0.008;
        smoothness = 0.12 + 0.08 * fur;
    } else if (id == ID_LOG) {              // end grain: rings with a few drying cracks, bark around them
        vec2 d = f * 2.0 - 1.0; float r = length(d + (M.rg - 0.5) * 0.16), ang = atan(d.y, d.x);
        float ring = mix(0.5, 0.5 + 0.5 * sin(r * 44.0 + (M.a - 0.5) * 5.0), mid), rim = smoothstep(0.80, 0.90, max(abs(d.x), abs(d.y)));
        float crk = mid * smoothstep(0.05, 0.0, abs(fract(ang * 1.1141 + (M.r - 0.5) * 0.5) - 0.5) * r) * smoothstep(0.25, 0.7, r) * smoothstep(0.45, 0.6, F.r + 0.1);
        alb = mix(mix(mean, tex, 0.55) * (0.74 + 0.40 * ring) * (0.88 + 0.24 * F.r) * (1.0 - 0.55 * crk), tex * 0.80, rim);
        h = ring * 0.006 - crk * 0.02 + F.r * 0.004 + rim * 0.012;
        smoothness = 0.22 + 0.10 * ring;
    } else if (id == ID_WOOD) {
        vec2 g = ends ? q.yx : q;
        float a = textureLod(noisetex, vec2(g.x * K(0.14), g.y * K(2.1) + (M.r - 0.5) * 0.06), 0.0).r, b = textureLod(noisetex, vec2(g.x * K(0.5), g.y * K(5.7)), 0.0).a;
        float fib = mix(0.5, a * 0.6 + b * 0.4, mid);
        alb = mix(mean, tex, 0.85) * (0.72 + 0.56 * fib) * (0.90 + 0.20 * L);
        h = fib * 0.006 + min(rl, 1.1) * 0.022;
        smoothness = 0.30 + 0.16 * fib;
    } else if (id == ID_FRAMED) {           // polished stone: speckles and soft veins under a flat, glossy face
        float vein = smoothstep(0.05, 0.0, abs(M.a - 0.5 + (F.r - 0.5) * 0.12)) * smoothstep(0.40, 0.65, L) * mid;
        alb = mix(mean, tex, 0.65) * (0.86 + 0.20 * M.r + 0.10 * F.a) * (1.0 + (F.g - 0.5) * 0.22) * (1.0 + 0.16 * vein);
        h = F.r * 0.0006;
        smoothness = 0.84 + 0.06 * M.r;
    } else if (isMineral(id)) {             // solid blocks of mineral: fractured chunks
        vec3 s = mid > 0.0 ? stones(q * K(3.6) + (M.rg - 0.5) * 0.5, K(3.6) * WRAP) : vec3(0.5);
        float cut = mix(1.0, smoothstep(0.0, 0.07, s.x), mid), t = mix(0.5, s.y, mid), coal = 1.0 - smoothstep(0.02, 0.06, luma(mean));
        alb = mix(mean, tex, 0.60) * (0.70 + 0.55 * t) * mix(0.50, 1.0, cut) * (0.82 + 0.36 * F.r);
        if (id == ID_LAPIS) alb = mix(alb, vec3(0.62, 0.44, 0.14), smoothstep(0.78, 0.90, F.a) * 0.55);       // pyrite
        h = cut * 0.020 + t * 0.030 + F.r * 0.008;
        smoothness = (mix(0.28, 0.50, coal) + 0.14 * t) * (0.3 + 0.7 * cut);
    } else {                                // bricks, dressed stone, concrete
        float pore = smoothstep(0.30, 0.20, F.g);
        alb = mix(mean, tex, 0.92) * (0.78 + 0.26 * M.r + 0.18 * F.r) * (0.90 + 0.20 * L) * (1.0 - 0.35 * pore);
        h = min(rl, 1.15) * 0.030 + F.r * 0.006 + M.r * 0.010 - pore * 0.006;
        smoothness = 0.22 + 0.14 * F.r;
    }
}
#ifdef EDGE_BLEND
// Which block owns this point once the borders are bent by noise. Both sides of a border evaluate the same field,
// so the seam matches without knowing about each other. Returns false if the point stays with its own block.
bool blendBlock(vec3 scene, vec3 N, vec2 q, vec3 T, vec3 B, float dither, float px, out int id, out vec4 spr) {
    float k = 1.0 - smoothstep(42.0, 60.0, length(scene));
    if (k <= 0.0) return false;
    vec2 a = textureLod(noisetex, q * K(1.0 / 4.3), 0.0).ra, b = textureLod(noisetex, q * K(1.0 / 1.3) + 0.31, 0.0).ar, c = textureLod(noisetex, q * K(1.7), 0.0).ra;
    vec2 w = ((a - 0.5) * 0.75 + (b - 0.5) * 0.55 + (c - 0.5) * 0.14) * k;
    w += (vec2(dither, fract(dither * 7.13)) - 0.5) * 0.05;
    vec3 v = sceneToVoxel(scene) - N * 0.1, v2 = v + T * clamp(w.x, -0.48, 0.48) + B * clamp(w.y, -0.48, 0.48);
    ivec3 p = ivec3(floor(v)), p2 = ivec3(floor(v2));
    if (p == p2 || !inVoxel(v)) return false;
    id = int(texelFetch(voxelSampler, p2, 0).r);
    id = id == VX_SAND ? ID_SAND : id == VX_SNOW ? ID_SNOW : id;
    if (!isGround(id)) return false;
    // covered by another block: that border is a corner, not a transition
    int above = int(texelFetch(voxelSampler, p2 + ivec3(round(N)), 0).r);
    if (above != 0 && above != ID_PARTIAL && above != ID_WATER) return false;
    spr = abs(N.y) > 0.5 ? texelFetch(spriteTop, p2, 0) : texelFetch(spriteSide, p2, 0);
    return spr.x + spr.y > 0.0;
}
#endif
#endif
