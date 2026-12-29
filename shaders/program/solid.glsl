// Opaque geometry -> G-buffer.  Variants: GB_TERRAIN GB_BLOCK GB_ENTITY GB_HAND GB_PARTICLE GB_BASIC GB_LINE
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#if defined GB_TERRAIN || defined GB_BLOCK || defined GB_ENTITY || defined GB_HAND
#define HAS_TANGENT
#endif

#ifdef GB_TERRAIN
#include "/lib/terrainpack.glsl"
#endif

#ifdef VSH
#if defined GB_TERRAIN || defined GB_SHEET       // the geometry stages, terrain_gs.glsl and particle_gs.glsl, hand these on
#define uv v_uv
#define lm v_lm
#define tint v_tint
#define nrm v_nrm
#define scenePos v_scenePos
#define bid v_bid
#define sprite v_sprite
#define tangent v_tangent
#define oreHost v_oreHost
#endif
out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int bid;
flat out vec4 sprite;      // centre and half size in the atlas
out vec4 tangent;
#ifdef HAS_TANGENT
in vec4 mc_midTexCoord;
#endif
#ifdef GB_TERRAIN
in vec4 mc_Entity;
in vec4 at_midBlock;
#endif
#if defined GB_PARTICLE && defined IRIS_PARTICLE_PROPERTIES_SUPPORT
in vec4 mc_Entity;         // see particle.properties
#endif
#ifdef HAS_TANGENT
in vec4 at_tangent;
#endif
uniform int blockEntityId;
uniform int renderStage;
#if defined GB_HAND || defined GB_ENTITY
uniform int currentRenderedItemId;        // block.properties id of block items
#endif
#ifdef GB_ENTITY
uniform int entityId;           // see entity.properties
layout(r32i) uniform iimage2D burstImg;
#include "/lib/show.glsl"
// A rocket adds up its corners in the cell it is in, for shadowcomp2, and is drawn as high as its tail
void rocketFlies(inout vec3 scene) {
    vec3 w = showWorld(scene); ivec3 c = ivec3(floor(w * 0.5)); int k = c.x + c.z * 11 + c.y * 37 & 255; ivec2 p = ivec2(k & 63, 8 + (k >> 6) * 4); ivec3 s = ivec3(w * 64.0);
    for (int i = 0; i < 3; i++) imageAtomicAdd(burstImg, p + ivec2(0, i), s[i]); imageAtomicAdd(burstImg, p + ivec2(0, 3), 1); scene += flightLift(scene);
}
#endif
#include "/lib/waving.glsl"
#ifdef GB_TERRAIN
flat out vec4 oreHost;
uniform sampler2D noisetex;
#include "/lib/season.glsl"
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
uniform sampler2D gtexture;
// Reads an ore sprite once per vertex. rgb: colour of the rock, on average over its first row and column, w: 0 plain sprite. Some packs outline every ore in its colour;
// there the rock has to be found inside: 1 coloured mineral in grey rock, 2 in netherrack, 3 coal
vec4 oreSprite() {
    vec2 as = vec2(textureSize(gtexture, 0)); ivec2 lo = ivec2(floor((sprite.xy - sprite.zw) * as + 0.5)), n = ivec2(floor(sprite.zw * as * 2.0 + 0.5));
#define ORE_TEXEL(x, y) texelFetch(gtexture, lo + (ivec2(x, y) * 2 + 1) * n / 32, 0).rgb
    vec3 t = ORE_TEXEL(7, 0), l = ORE_TEXEL(0, 7), grey = vec3(0.0), red = vec3(0.0), sum = vec3(0.0); float ng = 0.0, nr = 0.0, off = 0.0, na = 0.0;
    vec3 c0 = ORE_TEXEL(0, 0); bool dull = max(c0.r, max(c0.g, c0.b)) - min(c0.r, min(c0.g, c0.b)) < 0.08;
    for (int i = 0; i < 16; i++) {
        vec3 a = ORE_TEXEL(i, 0), b = ORE_TEXEL(0, i); if (i > 0 && i < 15) off = max(off, max(distance(a, t), distance(b, l)));
        vec2 k = vec2(max(a.r, max(a.g, a.b)) - min(a.r, min(a.g, a.b)), max(b.r, max(b.g, b.b)) - min(b.r, min(b.g, b.b))); k = dull ? step(k, vec2(0.08)) : vec2(1.0); sum += a * k.x + b * k.y; na += k.x + k.y;         // mineral that reaches the edge is no rock
    }
    if (off < 0.05 && min(n.x, n.y) >= 16) {
        for (int i = 0; i < 49; i++) {
            vec3 c = ORE_TEXEL(2 + i % 7 * 2, 2 + i / 7 * 2); float hi = max(c.r, max(c.g, c.b)), y = luma(c);
            if (hi - min(c.r, min(c.g, c.b)) < 0.08 && y > 0.17) { grey += c; ng++; }
            else if (c.r > c.g * 1.4 && y < 0.35) { red += c; nr++; }
        }
        bool nether = bid == 139 || (bid == 134 && nr > ng);
        vec3 rock = nether ? red / max(nr, 1.0) : grey / max(ng, 1.0);
        if ((nether ? nr : ng) > 5.0 && max(distance(rock, t), distance(rock, l)) > 0.12) return vec4(rock, nether ? 2.0 : bid == 137 ? 3.0 : 1.0);
    }
    return vec4(sum / max(na, 1.0), 0.0);
}
// 1: lava drawn in one even tone, so that what is darker is a sign: the arrows of packs for redstone, which show where it runs to
float lavaSigns() {
    vec2 as = vec2(textureSize(gtexture, 0)); ivec2 lo = ivec2(floor((sprite.xy - sprite.zw) * as + 0.5)), n = ivec2(floor(sprite.zw * as * 2.0 + 0.5)); float y[64], hi = 0.0, even = 0.0;
    for (int i = 0; i < 64; i++) { y[i] = ORE_TEXEL(i % 8 * 2, i / 8 * 2).g; hi = max(hi, y[i]); }
    for (int i = 0; i < 64; i++) even += step(hi * 0.8, y[i]);          // close to the brightest: at most 41 % of the game's own lava, in any frame, but 77 % and more of such packs
    return even > 64.0 * 0.6 ? 1.0 : 0.0;
}
#endif
#if defined GB_ENTITY && defined INTERACTION && defined COLORED_LIGHT
#define STIR
uniform usampler3D voxelSampler;
layout(r32ui) writeonly uniform uimage2D stirImg;
// Entities leave their mark where they touch water or the ground; shadowcomp1 picks it up in the next frame
void stir(vec3 scene) {
    vec2 c = scene.xz * IA_S + fract(cameraPosition.xz * IA_S) + float(IA_N / 2); vec3 v = scene + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 p = ivec3(floor(v));
    if (any(lessThan(c, vec2(0.0))) || any(greaterThanEqual(c, vec2(IA_N))) || any(lessThan(p, ivec3(1))) || any(greaterThanEqual(p, VOXEL_DIM - 1))) return;
    uint here = texelFetch(voxelSampler, p, 0).r, up = texelFetch(voxelSampler, p + ivec3(0, 1, 0), 0).r, below = texelFetch(voxelSampler, ivec3(floor(v - vec3(0.0, 0.4, 0.0))), 0).r;
    bool water = here == uint(ID_WATER) && up != uint(ID_WATER) || here == 0u && below == uint(ID_WATER);
    if (water || here == 0u && below != 0u) imageStore(stirImg, ivec2(c), uvec4(uint(frameCounter) & 65535u | uint(clamp((scene.y + cameraPosition.y + 512.0) * 16.0, 0.0, 65535.0)) << 16));
}
#endif

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = sat(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667);
    tint = gl_Color;
    bid = 0;
    sprite = vec4(0.0);
    tangent = vec4(1.0, 0.0, 0.0, 1.0);
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    nrm = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
#ifdef HAS_TANGENT
    tangent = vec4(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * at_tangent.xyz + 1e-9), at_tangent.w);
#endif
    scenePos = viewToScene(view);
#ifdef GB_TERRAIN
    bid = drawnAs(int(max(mc_Entity.x, 0.0) + 0.5));
#ifdef MEADOW
    int tuft = bid - ID_TUFT; if (tuft >= 0 && tuft < 3) bid = ID_PLANT + tuft; else tuft = -1; vec3 block = scenePos + at_midBlock.xyz / 64.0;
#endif
    sprite = vec4(mc_midTexCoord.xy, abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy));
    oreHost = vec4(0.0);
#ifdef REALISTIC_MATERIALS
    oreHost = bid >= ID_ORE && bid <= 139 && bid != 138 ? oreSprite() : vec4(bid == 105 ? lavaSigns() : 0.0, 0.0, 0.0, 0.0);
    // thin strips on blocks that are otherwise plain cubes: edges drawn by a resource pack
    if (bid == 138 || bid == ID_AMETHYST || bid == ID_SAND || bid == ID_GRAVEL || bid == ID_SNOW) {
        vec2 n = sprite.zw * vec2(textureSize(gtexture, 0)) * 2.0;
        if (min(n.x, n.y) < 2.6 && max(n.x, n.y) > 1.4 && !(bid == ID_SNOW && n.x > 12.6)) bid = ID_HIGHLIGHT;
    }
#endif
    scenePos += wavingOffset(scenePos + cameraPosition, bid, gl_MultiTexCoord0.y < mc_midTexCoord.y, lm.y, at_midBlock.xyz / 64.0);
    if (isPlant(bid)) nrm = vec3(0.0, 1.0, 0.0);
    if (bid == ID_GRASS || isPlant(bid) || isLeaves(bid)) { vec2 w = floor(scenePos.xz + at_midBlock.xz / 64.0 + cameraPosition.xz); if (isLeaves(bid)) oreHost = vec4(bid == ID_NEEDLES ? 1.0 : mix(1.0, leafAmount(), bid == ID_BLOSSOM ? 1.0 : seasonPlace(tint.rgb) * float(isTinted(tint.rgb))), 0.0, 0.0, 0.0);
        tint.rgb = seasonPlant(tint.rgb, bid, sat(textureLod(noisetex, w / 41.0, 0.0).r * 1.5 - 0.25)); }
#ifdef COMBED
    if (tuft >= 0) { bid = ID_TUFT; oreHost = vec4(block, tuft); }          // blades grow instead of the sprites, see terrain_ts.glsl
#endif
#endif
#ifdef GB_BLOCK
    bid = max(blockEntityId, 0);
#endif
#if defined GB_PARTICLE && defined IRIS_PARTICLE_PROPERTIES_SUPPORT
    bid = int(max(mc_Entity.x, 0.0) + 0.5);
#endif
#if defined GB_HAND || defined GB_ENTITY
    bid = currentRenderedItemId > 0 && currentRenderedItemId < 256 ? drawnAs(currentRenderedItemId) : 0;
    sprite = vec4(mc_midTexCoord.xy, abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy));
#endif
#ifdef STIR
    stir(scenePos);
#endif
#ifdef GB_ENTITY
    if (entityId == 1) rocketFlies(scenePos);
#endif
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scenePos), 1.0);
#ifdef GB_LINE
    // Block outlines, hitboxes. A pack with a line program of its own has to widen them: both ends come twice, the normal is the direction
    lm = vec2(0.0, 1.0);
    const float near1 = 1.0 - 1.0 / 256.0;      // in front of the block they surround
    vec4 a = gl_ProjectionMatrix * vec4(view * near1, 1.0), b = gl_ProjectionMatrix * vec4((gl_ModelViewMatrix * (gl_Vertex + vec4(gl_Normal, 0.0))).xyz * near1, 1.0);
    vec2 dir = normalize((b.xy / b.w - a.xy / a.w) * outSize + 1e-6), off = vec2(-dir.y, dir.x) * max(2.5, viewWidth / 1920.0 * 2.5) / outSize;
    if (off.x < 0.0) off = -off;
    gl_Position = a; gl_Position.xy += (gl_VertexID % 2 == 0 ? off : -off) * a.w;
#endif
    gl_Position = jittered(gl_Position);
#if !defined GB_TERRAIN && !defined GB_SHEET         // there the geometry stage does it
    gl_Position = toPart(gl_Position);
#endif
}
#endif

#ifdef FSH
#ifdef GB_TERRAIN
in vec4 g0;
in vec4 g1;
in vec2 g2;
flat in uvec4 g3;
flat in uvec2 g4;
vec2 uv, lm; vec4 tint, sprite, tangent, oreHost; vec3 nrm, scenePos; int bid; bool grown;
void unpackTerrain() {
    uv = g2; lm = vec2(g0.w, g1.w); tint = vec4(g1.rgb, 1.0); scenePos = g0.xyz; bid = int(g3.x & 255u); grown = (g3.x & 256u) != 0u;
    nrm = octDecode(unpackUnorm2x16(g3.y)); tangent = vec4(octDecode(unpackUnorm2x16(g3.z)), (g3.x & 512u) != 0u ? -1.0 : 1.0);
    oreHost = vec4(unpackUnorm4x8(g3.w).rgb, float(g3.x >> 10 & 3u)); sprite = vec4(unpackUnorm2x16(g4.x), unpackUnorm2x16(g4.y));
}
#else
in vec2 uv;
in vec2 lm;
in vec4 tint;
in vec3 nrm;
in vec3 scenePos;
flat in int bid;
flat in vec4 sprite;
in vec4 tangent;
#ifdef GB_SHEET
in vec3 corner;
#endif
#endif
uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
#ifdef LATE
#include "/lib/late.glsl"
#else
uniform sampler2D noisetex;
#endif
#if defined GB_TERRAIN || defined GB_PARTICLE
#include "/lib/season.glsl"
#endif
uniform vec4 entityColor;
uniform float alphaTestRef;
#include "/lib/water.glsl"
#ifdef BLADES
#include "/lib/grass.glsl"
#endif
#ifdef SPRIGS
#include "/lib/leaves.glsl"
#endif
#if !(defined GB_TERRAIN && defined REALISTIC_MATERIALS && defined COLORED_LIGHT && defined VOXEL_REFLECTIONS)
#undef EDGE_BLEND
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
#include "/lib/voxel.glsl"
#include "/lib/terrain.glsl"
#else
float footprint(vec2 q) { return max(length(dFdx(q)), length(dFdy(q))) * drawScale; }
#endif
#if defined GB_TERRAIN && defined CONNECTED_BLOCKS && defined COLORED_LIGHT
#define SEAMLESS
#include "/lib/voxel.glsl"
#include "/lib/connected.glsl"
#endif

#if defined LATE && defined GB_SHEET
/* RENDERTARGETS: 0,1,2,3,12 */
layout(location = 3) out vec4 outWater;     // wipes the marks of water and glass: these come after both, and always stand in front of them
layout(location = 4) out vec4 outGlass;
#else
/* RENDERTARGETS: 0,1,2 */
#endif
layout(location = 0) out vec4 outEmit;
layout(location = 1) out vec4 outA;
layout(location = 2) out vec4 outB;

#ifdef GB_TERRAIN
#ifdef COLORED_LIGHT
#include "/lib/voxel.glsl"
#endif
float outdoors = 1.0;           // how much rain and snow comes down here, see underRoof()
float texelHeight(vec2 p, vec2 as) { return luma(textureLod(gtexture, clamp(p, sprite.xy - sprite.zw + 0.5 / as, sprite.xy + sprite.zw - 0.5 / as), 0.0).rgb); }
#endif
#if defined GB_BLOCK && END_PORTAL_STYLE == 1 && defined COLORED_LIGHT
#define GATE
#define GATE_END
#ifdef DIM_END
#define GATE_OVERWORLD
#endif
#include "/lib/voxel.glsl"
uniform usampler3D voxelSampler;
#include "/lib/gate.glsl"
int gateRun(ivec3 p, ivec3 s) { int n = 0; for (; n < 3; n++) { p += s; if (texelFetch(voxelSampler, clamp(p, ivec3(0), VOXEL_DIM - 1), 0).r != 0u) break; } return n; }
#ifdef DIM_END
// Next to stone the portal keeps the starry skin it has in the game, or the pillar in the middle of the exit portal would end in mid-air. 1: only stars, 0: clear
float gateSkin(vec3 v, vec2 w) {
    float d = 1.0; vec2 f = fract(v.xz);
    for (int i = 0; i < 9; i++) {
        ivec2 o = ivec2(i % 3, i / 3) - 1; vec3 at = v + vec3(o.x, 0.0, o.y); if (i == 4 || !inVoxel(at) || !stopsRay(int(texelFetch(voxelSampler, ivec3(floor(at)), 0).r))) continue;
        d = min(d, length(max(vec2(o) - f, f - vec2(o) - 1.0) * vec2(notEqual(o, ivec2(0)))));
    }
    float t = frameTimeCounter * 0.004, n = textureLod(noisetex, w / 9.0 + t, 0.0).r * 0.6 + textureLod(noisetex, w / 3.1 - t * 1.7, 0.0).a * 0.4;
    return smoothstep(0.44, 0.14, d + (n - 0.5) * 0.70);
}
#endif
// Down through an end portal, or into a gateway: out to the islands around
vec3 gateWindow(vec3 d) {
    vec3 v = sceneToVoxel(scenePos), b = floor(v), w = v - vec3(VOXEL_DIM) * 0.5 + floor(cameraPosition); bool pool = abs(nrm.y) > 0.5 && abs(fract(v.y) - 0.5) < 0.4;
#ifdef DIM_END
    return gateView(pool ? vec3(w.x, 46.0, w.z) : v - b + vec3(0.0, 9.0, 0.0), d, pool ? PLACE_OVERWORLD : PLACE_ISLETS, pool ? vec2(0.0) : mod(floor(w.xz), 1024.0)) * gateGain();
#else
    // the frame around the portal tells where its middle is; without one, a grid does
    ivec3 p = ivec3(b); int x0 = gateRun(p, ivec3(-1, 0, 0)), x1 = gateRun(p, ivec3(1, 0, 0)), z0 = gateRun(p, ivec3(0, 0, -1)), z1 = gateRun(p, ivec3(0, 0, 1)); vec2 m = x0 + x1 == 2 && z0 + z1 == 2 ? b.xz + 0.5 * vec2(x1 - x0, z1 - z0) + 0.5 : v.xz - mod(w.xz, 16.0) + 8.0;
    return gateView(vec3(v.x - m.x, 47.0, v.z - m.y), d, PLACE_ISLAND, vec2(0.0)) * gateGain();
#endif
}
#endif
#ifdef GB_BLOCK
// End portal / gateway: parallax star tunnel
vec3 portalStars(vec3 V) {
    vec3 col = vec3(0.004, 0.010, 0.022);
    for (int i = 1; i <= 9; i++) {
        float z = float(i) * 0.9;
        vec2 p = (scenePos.xz + cameraPosition.xz) + V.xz / max(abs(V.y), 0.12) * z;
        p = rot(float(i) * 1.7) * p * (0.5 + float(i) * 0.12) + frameTimeCounter * 0.018 * float(i);
        vec2 c = floor(p * 4.0), f = fract(p * 4.0) - 0.5;
        float h = hash12(c + float(i) * 13.7);
        vec3 tintS = mix(vec3(0.10, 0.75, 0.65), vec3(0.55, 0.30, 1.0), hash12(c * 1.7));
        col += tintS * smoothstep(0.86, 1.0, h) * smoothstep(0.32, 0.0, length(f)) * 1.6 / (1.0 + z * 0.4);
        col += tintS * textureLod(noisetex, p * 0.03, 0.0).r * 0.018;
    }
    return col;
}
#endif

#if (defined GB_TERRAIN || defined GB_HAND || defined GB_ENTITY) && defined CONNECTED_BLOCKS
#define MATERIALS
// One cell of a fractured solid around p. Returns its random direction. o: from p to its centre, edge: distance to the next cell
// s: cells per block, off: shift of the whole pattern. It repeats every 128 blocks, like the coordinates
vec3 shard(vec3 p, vec3 s, vec3 off, out vec3 o, out float edge) {
    s = floor(s * 128.0 + 0.5) / 128.0; p = p * s + off; vec3 b = floor(p - 0.5), id = b; float d1 = 9.0, d2 = 9.0;
    for (int i = 0; i < 8; i++) {
        vec3 c = b + vec3(i & 1, (i >> 1) & 1, i >> 2), w = cellOf(c, s * 128.0), d = c + 0.2 + hash33(w + 17.0) * 0.6 - p;
        float l = length(d);
        if (l < d1) { d2 = d1; d1 = l; id = w; o = d; } else d2 = min(d2, l);
    }
    edge = d2 - d1;
    return normalize(hash33(id + 5.0) - 0.5);
}
float facet(vec3 p, vec3 s, float off, vec3 V, vec3 L, out float spark) {
    vec3 o; float e; vec3 n = shard(p, s, vec3(off), o, e);
    spark = pow(abs(dot(n, normalize(V + L))), 24.0);
    return abs(dot(n, V)) * 0.6 + abs(dot(n, L)) * 0.4;
}
// Cut crystal: broken surface planes, then facets flashing at three depths inside
#ifdef GB_TERRAIN
#define GEM_CUT 0.40       // facets two blocks wide
#else
#define GEM_CUT 1.0        // held in the hand it is one block, not a wall
#endif
void crystalMaterial(vec3 mean, vec3 wp, vec3 size, vec3 gN, vec3 V, vec3 r, vec3 L, float near1, float tilt, inout vec3 alb, inout vec3 N, inout float smoothness) {
    vec3 o; float e, s, sp = 0.0, b = 0.5;
    vec3 n = shard(wp, size * 1.35, vec3(0.0), o, e), deep = pow(mean, vec3(1.45));
    N = normalize(gN + (n - gN * dot(n, gN)) * tilt);
    if (near1 > 0.0) {
        b  = facet(wp + r * 0.10, size * 2.3, 0.0, V, L, s) * 0.46;        sp += s;
        b += facet(wp + r * 0.45, size * 2.9, 9.0, V, L, s) * 0.32;  sp += s * 0.7;
        b += facet(wp + r * 0.95, size * 3.7, 31.0, V, L, s) * 0.22; sp += s * 0.4;
        b = mix(0.5, b, near1);
    }
    vec3 fire = 0.6 + 0.4 * cos(TAU * (n.x * 1.3 + vec3(0.0, 0.33, 0.67)));       // colours split by the cut
    alb = deep * (0.20 + 1.55 * b * b * 1.6) + (mean * 0.4 + 0.6 * fire) * sp * 0.22 * near1;
    alb += (mean * 0.5 + 0.3) * smoothstep(0.030 * min(size.x, 1.0), 0.0, e) * 0.10 * near1;
    smoothness = 0.95;
}
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS && !defined SPRIGS && !defined SOLID_PASS && defined MAT_LEAVES
// Single leaves in front of a block of foliage. f: position on the sprite, cell: which block. Returns the visible leaf
struct Leaf { bool hit; vec2 n; float tone, rib, deep; vec2 at; };
Leaf foliage(vec2 p, bool needles, float grow) {
    Leaf r = Leaf(false, vec2(0.0), 0.5, 0.0, 1.0, vec2(0.0));
    for (int l = 0; l < 2 && !r.hit; l++) {         // the second layer only shows through gaps of the first
        float s = needles ? 4.0 : 5.0, top = -1.0; vec2 o = vec2(0.37, 0.71) * float(l), P = p * s + o, b = floor(P);
        for (int i = 0; i < 9; i++) {
            vec2 c = b + vec2(i % 3 - 1, i / 3 - 1), w = cellOf(c, vec2(s * WRAP)) + float(l) * 57.0; float h1 = hash12(w + 1.7), h2 = hash12(w + 23.1), h3 = hash12(w + 51.9);
            vec2 ctr = c + 0.5 + (vec2(h1, h2) - 0.5) * 0.75, d = P - ctr; float a = (h3 - 0.5) * 4.6, ca = cos(a), sa = sin(a);
            d = vec2(ca * d.x + sa * d.y, ca * d.y - sa * d.x) / (0.82 + 0.36 * h2); float z = fract(h1 * 7.3 + h3);
            float u = d.y / (needles ? 1.05 : 0.78), av = abs(d.x);
            if (abs(u) > 1.0 || z < top) continue;
            float wd = (needles ? 0.30 * sqrt(1.0 - u * u) * (1.0 - 0.45 * u) : 0.40 * (1.0 - u * u) * (1.0 - 0.38 * u)) * grow, comb = needles ? abs(fract(u * 10.0 - av * 9.0 + sin(u * 9.0 + h1 * 40.0) * 0.35) - 0.5) * 2.0 : 0.0;
            if (av > wd || (needles && comb > 0.70 && av > 0.03)) continue;
            top = z; r.hit = true; r.tone = h2; r.deep = float(l); r.at = (ctr - o) / s;
            float mid1 = smoothstep(0.045, 0.012, av), side = needles ? 1.0 - comb : smoothstep(0.16, 0.04, abs(fract(u * 4.0 - av * 2.2) - 0.5)) * 0.45;
            r.rib = needles ? side * 0.6 : max(mid1, side);
            vec2 t = vec2(sign(d.x) * (needles ? 0.25 : 0.34) * smoothstep(0.0, 0.06, av), u * 0.30) + (vec2(h1, h3) - 0.5) * 0.9;
            r.n = vec2(ca * t.x - sa * t.y, sa * t.x + ca * t.y);
        }
    }
    return r;
}
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
#define NZ(p, s) nz(p, s)
#else
#define NZ(p, s) textureLod(noisetex, p, 0.0)
#endif
#ifdef MATERIALS
#if defined WORN_METAL && !defined METAL_GLSL
#include "/lib/metal.glsl"
#endif
// Continuous material under a toned down sprite. mean: average colour of the sprite, tex: this texel
void seamlessMaterial(int id, vec3 mean, vec3 tex, vec3 wp, vec3 gN, vec3 V, vec3 L, float dist, mat2x3 tb, inout vec3 alb, inout vec3 N, inout float smoothness) {
    vec3 T = tb[0], B = tb[1];
    vec2 q = vec2(dot(wp, T), dot(wp, B));
    float near1 = 1.0 - smoothstep(40.0, 140.0, dist);
    vec3 r = refract(-V, gN, 1.0 / (id == ID_ICE ? 1.31 : 1.9));        // view ray inside the block
    if (id == ID_ICE) {         // dense ice: pale veins and haze at several depths below the mirror
        float haze = NZ(q * 0.03125, 0.03).r, veins = 0.0;
        vec2 rq = vec2(dot(r, T), dot(r, B)) / max(-dot(r, gN), 0.3);
        for (int i = 0; i < 3 && near1 > 0.0; i++) {
            float z = 0.08 + 0.30 * float(i);
            vec2 p = q + rq * z + float(i) * 7.3;
            float n = NZ(p * 0.0625, 0.06).g * 0.75 + NZ(p * 0.203125, 0.2).a * 0.25;
            veins += smoothstep(0.035, 0.0, abs(n - 0.5)) * exp(-z * 2.2);
        }
        alb = mean * mix(0.55, 0.85, haze) + vec3(0.30, 0.36, 0.40) * veins * 0.28 * near1;
        alb *= spriteGrain(tex, mean, 0.5);
        smoothness = 1.0;
        return;
    }
    vec4 n = NZ(q * 0.046875, 0.05);
    if (id == ID_OBSIDIAN) {    // volcanic glass: black, broken into curved shards with shell-like ripples
        vec3 o; float e; vec3 c = shard(wp, vec3(1.9), (n.rga - 0.5) * 0.5, o, e), tl = c - gN * dot(c, gN), cv = o - gN * dot(o, gN);
        float d = length(cv), rip = sin(d * 46.0 + n.r * 9.0) * smoothstep(0.15, 0.5, d) * near1;
        N = normalize(gN + tl * 0.30 + cv * 0.34 + cv / max(d, 1e-3) * rip * 0.035);
        float edge = smoothstep(0.045, 0.0, e) * near1;
        alb = mean * spriteGrain(tex, mean, 0.15) * (0.30 + 0.55 * abs(c.x)) + vec3(0.020, 0.006, 0.038) * smoothstep(0.45, 0.95, abs(c.y)) + edge * 0.030;
        smoothness = 0.78 - 0.14 * abs(c.z) - 0.25 * edge;         // glossy, but no mirror
    } else if (isGem(id)) {
        bool ame = id == ID_AMETHYST;         // amethyst grows in upright columns with cloudy, pale zones
        float milk = ame ? smoothstep(0.42, 0.78, n.r * 0.55 + NZ(vec2(q.x * 0.3515625, q.y * 0.1015625), 0.35).a * 0.45) : 0.0;
        crystalMaterial(ame ? mix(mean * vec3(0.80, 0.62, 1.0), vec3(0.80, 0.77, 0.90), milk * 0.75) : mean, wp, (ame ? vec3(1.75, 0.62, 1.75) : vec3(1.0)) * GEM_CUT, gN, V, r, L, near1, ame ? 0.26 : 0.20, alb, N, smoothness);
#ifdef WORN_METAL
    } else {
        float b; wornMetal(id, mean, q, footprint(q), abs(gN.y) < 0.5, alb, b, smoothness); vec2 tn = (n.rg - 0.5) * 0.010 + vec2(0.0, b * 0.12); alb *= spriteGrain(tex, mean, 0.06);
        N = normalize(gN + (T * tn.x + B * tn.y) * SURFACE_BUMP);
    }
#else
    } else {                    // brushed metal: long fine grooves that smear reflections across the grain
        vec3 g = spriteGrain(tex, mean, METAL_GRAIN);
        float vis = 1.0 - smoothstep(0.060, 0.300, footprint(q));
        float a = NZ(vec2(q.x * 0.046875, q.y * 1.375), 1.375).g, b = NZ(vec2(q.x * 0.1015625 + 0.3, q.y * 3.1015625), 3.1).r;
        float f = (a - 0.5) * 0.6 + (b - 0.47) * 0.6;
        vec2 tn = (n.rg - 0.5) * 0.006 + vec2(0.0, f * 0.12 * vis);
        alb = min((id == ID_GOLD ? goldF0 : mean) * g * (1.0 + f * 0.30 * vis), vec3(1.0));
        smoothness = clamp(0.81 + f * 0.10, 0.68, 0.93);
        N = normalize(gN + (T * tn.x + B * tn.y) * SURFACE_BUMP);
    }
#endif
}
#endif

#if (defined GB_HAND || defined GB_ENTITY) && defined REALISTIC_MATERIALS && defined MATERIALS
#define GEAR
// Armour and tools keep their texture, pixel for pixel; only a reflecting coat is added, stronger on its bright pixels
void gearMaterial(vec3 gN, vec3 tex, inout vec3 alb, inout vec3 N, inout float smoothness, inout float f0, inout float sss) {
    int kind = (bid - ID_GEAR) % 10; bool tool = bid >= ID_GEAR + 10;
    float l = luma(tex); sss = 0.0;
    if (kind == GEAR_WOOD || tool && tex.r > tex.b * 1.6 && max(tex.r, tex.g) < 0.60) { smoothness = 0.35; f0 = 0.035; return; }        // handles, also on metal tools
    if (kind == GEAR_STONE) { smoothness = 0.25; f0 = 0.035; return; }
    if (kind == GEAR_LEATHER) { smoothness = 0.48; f0 = 0.04; return; }
    smoothness = kind == GEAR_NETHERITE ? 0.72 : kind == GEAR_DIAMOND ? 0.86 : 0.80;
    // below the marker of ice, 77/255
    f0 = kind == GEAR_SCUTE ? 0.06 : kind == GEAR_NETHERITE ? 0.06 + 0.14 * l : kind == GEAR_DIAMOND ? 0.08 + 0.14 * l : 0.10 + 0.16 * l;
    alb = max(mix(vec3(luma(alb)), alb, 1.0 + 1.6 * f0), 0.0);     // the reflected sky is pale: keeps gold yellow under it
    // every pixel leans a little by the shading painted around it, so the plates catch the light one after another
    vec2 as = vec2(textureSize(gtexture, 0)); ivec2 lo = ivec2(floor((sprite.xy - sprite.zw) * as + 0.5)), hi = max(ivec2(floor((sprite.xy + sprite.zw) * as + 0.5)) - 1, lo), c = clamp(ivec2(floor(uv * as)), lo, hi);
    vec4 a = texelFetch(gtexture, min(c + ivec2(1, 0), hi), 0), b = texelFetch(gtexture, min(c + ivec2(0, 1), hi), 0);
    vec2 tilt = (l - vec2(a.a < 0.1 ? l : luma(a.rgb), b.a < 0.1 ? l : luma(b.rgb))) * 0.30 * (1.0 - smoothstep(0.03, 0.12, footprint(uv * as / 16.0)));
    vec3 T = normalize(tangent.xyz - gN * dot(gN, tangent.xyz) + 1e-5), B = cross(T, gN) * (tangent.w < 0.0 ? -1.0 : 1.0);
    N = normalize(gN + (T * tilt.x + B * tilt.y) * SURFACE_BUMP);
}
#endif

void writeSurface(vec3 alb, vec3 N, vec3 gN, float smoothness, float f0, float emission, float sss, float ao) {
    float flagMat = sss * 0.94;
#ifdef GB_HAND
    flagMat = 1.0;                      // hand marker
#endif
    vec3 enc = toSrgb(alb);
    float dth = (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    outA = vec4(pack8(enc.rg + dth), pack8(vec2(enc.b + dth, emission)), pack8(lm + dth * 0.5), pack8(vec2(flagMat, ao)));
    outB = vec4(octEncode(N), pack8(vec2(smoothness, f0)), pack8(octEncode(gN)));
#ifdef LATE
#ifdef GB_SHEET
    outWater = outGlass = vec4(0.0);
#endif
    if (isLate()) outEmit.rgb += lightNow(alb, N, gN, smoothness, f0, emission, sss, ao);
#endif
}
#ifdef BLADES
#ifdef COMBED
#include "/lib/meadow.glsl"
// Blades of the combed meadow, see meadow_gs.glsl: each one a body of its own. Neighbours look nearly alike: the light changes from patch to patch, not from blade to blade
void bladeSurface() {
    vec2 lean = unpackSnorm2x16(g3.y) * REED_LEAN; vec4 r = unpackUnorm4x8(g3.z); float l = float(g3.w & 65535u) / 65535.0 * REED_LONG, side = uv.x, k = uv.y, id = r.x, snow = r.w, dist = length(scenePos), far1 = smoothstep(8.0, 30.0, dist), bent = length(lean), lies = float(g3.w >> 24) / 255.0; int kind = int(g3.w >> 16 & 255u);
    vec3 up = vec3(0.0, 1.0, 0.0), d = vec3(lean.x, 0.0, lean.y) / max(bent, 1e-3), across = normalize(vec3(-d.z, 0.0, d.x) + d * (r.y - 0.5) * 1.6 + 1e-4), L = lightDirW, V = normalize(eyeOffset() - scenePos); float high = stem(bent * k).y * k * l, near1 = 1.0 - smoothstep(0.25, 0.9, fwidth(side));
    float id2 = fract(id * 17.3), a = bent * k; vec3 T = up * cos(a) + d * sin(a); vec2 made = unpackHalf2x16(g4.x);
    if (made.y > 0.0) {          // cut out of its ribbon: between two corners that is straight, the blade is an arc. made: pieces, half its width in blocks
        float from = unpackHalf2x16(g4.y).x, h = (1.0 - from) / made.x, t = fract((k - from) / h), px = dist * 0.7 / (gbufferProjection[1][1] * viewHeight);
        side = (side * made.y + 0.5 * t * (1.0 - t) * h * h * l * bent * dot(d * cos(a) - up * sin(a), normalize(cross(T, V)))) / max(made.y * reedWide(k, kind == 3), px); if (abs(side) > 1.0) discard;
    }
    vec3 alb = tint.rgb; float lum = luma(alb); alb = meadowTone(alb, sat(0.42 * r.z + 0.56 * lies + 0.10 * k + (id - 0.5) * 0.10));
    alb *= 1.0 + near1 * (0.16 * smoothstep(0.24, 0.06, abs(side)) - 0.14 * side * side);          // a rib along the middle
    alb = mix(alb, lum * vec3(2.10, 1.75, 0.80), smoothstep(0.80, 1.0, k) * smoothstep(0.70, 0.95, id2) * 0.25);          // some tips have dried out
    if (kind == 3) alb = mix(alb, lum * mix(vec3(1.55, 1.95, 0.70), vec3(2.10, 2.05, 0.75), id2), smoothstep(0.80, 0.90, k));          // ears
    float deep = max(smoothstep(0.0, 0.60, high / MEADOW_HEIGHT), smoothstep(0.3, 1.0, k) * 0.7);
    alb *= (0.90 + 0.20 * fract(id * 5.1)) * mix(mix(mix(0.34, 0.60, snow), 0.80, max(far1, smoothstep(3.0, 9.0, dist) * 0.65)), mix(1.15, 1.30, far1), deep) * mix(1.0, smoothstep(-0.06, 0.16, high / MEADOW_HEIGHT), 0.6 * (1.0 - far1));
    alb = mix(alb, snowCol * 0.9, snow * mix(smoothstep(0.35, 0.95, k + (id2 - 0.5) * 0.5) * 0.80, 0.85, far1));          // hoar frost
    vec3 N = normalize(meadowNormal(T, V, L, up, 0.5) * 0.8 + up * 0.55 + across * (side * 0.45 * near1 + (id - 0.5) * 0.12));
    writeSurface(alb, N, up, mix(0.12, 0.32, lies) + 0.04 * id2, mix(0.024, 0.036, far1) * mix(0.25, 1.0, lies), 0.0, 0.62, mix(0.45, 1.0, deep));
}
#else
void bladeSurface() {
    float side, k, id;
    if (!bladeShape(uv, oreHost.r * 91.0, mix(1.0, 1.5, oreHost.g), ditherT(gl_FragCoord.xy), side, k, id)) discard;
    vec2 q = scenePos.xz + fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), WRAP); float dry = textureLod(noisetex, q * K(1.0 / 13.0), 0.0).r;
    float near1 = 1.0 - smoothstep(0.25, 0.9, fwidth(uv.x) * BLADES_PER_CARD), id2 = fract(id * 17.3), patch1 = textureLod(noisetex, q * K(1.0 / 2.6), 0.0).r;
    vec3 up = vec3(0.0, 1.0, 0.0), alb = toLinear(textureLod(gtexture, sprite.xy, spriteLod(sprite.zw)).rgb) * toLinear(tint.rgb);
    float l = luma(alb), fib = mix(0.5, textureLod(noisetex, vec2(side * 0.11 + id * 5.0, k * 0.035 + id2), 0.0).r, near1);       // fibres run along the blade
    // no two blades share a tone: young green, older olive, some straw, and tips that dried out
    vec3 young = mix(alb, vec3(l), -0.12) * vec3(1.18, 1.10, 0.62), old = mix(alb, vec3(l), 0.10) * vec3(1.62, 1.14, 0.60), straw = l * vec3(2.30, 1.72, 0.80);
    alb = mix(young, old, smoothstep(0.20, 0.85, id * 0.55 + dry * 0.30 + patch1 * 0.25));
    alb = mix(alb, straw, max(smoothstep(0.94, 0.98, id2 + dry * 0.03) * 0.70, smoothstep(0.70, 1.0, k) * smoothstep(0.55, 0.85, id2) * 0.50));
    float rib = smoothstep(0.16, 0.02, abs(side)) * near1;
    alb *= (0.72 + 0.62 * fract(id * 5.1)) * (0.70 + 0.60 * fib) * (1.0 + 0.22 * rib);
    alb *= mix(0.34, 2.05, smoothstep(0.0, 0.80, uv.y)) * (0.80 + 0.40 * patch1);       // little light reaches the roots, less where the sward is dense
    // folded along the rib, rising at the root and arching over towards the tip
    vec3 face = nrm.y < 0.0 ? -nrm : nrm;
    alb = mix(alb, snowCol * 0.9, oreHost.b * smoothstep(0.35, 0.95, uv.y + (id2 - 0.5) * 0.5) * 0.80);          // hoar frost
    vec3 N = normalize(up * (0.30 + 0.55 * k) + face * (0.85 - 0.45 * k) + tangent.xyz * ((side < 0.0 ? -0.42 : 0.42) * near1 + (id - 0.5) * 0.7));
    writeSurface(alb, N, up, 0.10 + 0.14 * fib, 0.025, 0.0, 0.72, mix(0.38, 1.0, smoothstep(0.0, 0.7, uv.y)));
}
#endif
#ifdef COMBED
// The ground of the meadow: seen through the blades close by, and all there is of it where none grow any more. Strands that follow the same lines
void meadowGround(vec2 q, vec3 mean, float white, inout vec3 alb, inout vec3 N, inout float smoothness, inout float f0, inout float ao) {
    float d = length(scenePos), far1 = smoothstep(0.15, 0.80, d / MEADOW_DISTANCE), px = footprint(q), fine = 1.0 - smoothstep(0.02, 0.06, px), mid = 1.0 - smoothstep(0.15, 0.5, px); vec3 f = meadowFlow(q), V = normalize(eyeOffset() - scenePos), up = vec3(0.0, 1.0, 0.0); float g = meadowGust(q) * smoothstep(0.1, 0.8, lm.y);
    float s = fine > 0.0 ? mix(0.5, sat(0.5 + (meadowStrands(q, f.xy, vec2(0.7, 9.0)) - 0.5) * 1.5), fine) : 0.5, c = mid > 0.0 ? mix(0.5, meadowStrands(q, f.xy, vec2(0.16, 1.7)), mid) : 0.5;
    float lies = g * min(MEADOW_WIND, 1.25), light1 = sat(0.10 + 0.40 * f.z + 0.52 * lies + (c - 0.5) * 0.3), a = mix(0.75 + 0.3 * f.z, 1.45, lies); vec3 T = up * cos(a) + vec3(f.x, 0.0, f.y) * sin(a);
    vec3 m = meadowTone(mean, light1) * mix(0.40 + 0.75 * s + 0.35 * c, 0.10 + 2.0 * s * s + 0.8 * c * c, far1) * mix(0.34, 0.95, far1) * (1.0 - 0.28 * smoothstep(0.08, 0.35, V.y)); float k = 1.0 - max(white, 0.0);
    alb = mix(alb, m, k) * mix(1.0, 0.70 + 0.5 * s, (1.0 - k) * fine * (1.0 - far1)); N = normalize(mix(N, normalize(meadowNormal(T, V, lightDirW, up, 0.5) + up * 0.6), k * mix(0.4, 0.8, far1))); smoothness = mix(smoothness, mix(0.12, 0.26, lies) * far1, k); f0 = mix(f0, 0.022 * far1 * mix(0.25, 1.0, lies), k); ao *= mix(mix(0.6, 1.0, far1), 1.0, max(white, 0.0));
}
#endif
#endif

// Chunks that give way to LODs. Last of all: pixels next to a discarded one lose their derivatives, and relief built from those
// drew a dark ring around the chunks
#if defined DISTANT_HORIZONS && defined GB_TERRAIN
#define DISSOLVE if (lodDissolve(scenePos, gl_FragCoord.xy)) discard;
#else
#define DISSOLVE
#endif
#ifdef PRINTS
#define TROD smoothstep(0.10, 0.55, trod)
#else
#define TROD 0.0
#endif
#ifdef SPRIGS
void sprigSurface() {
    vec2 slope; float tone, rib; int kind = int(oreHost.b * 16.0 + 0.5);
    if (kind == SPRIG_LIMB) {           // bough, thick towards the trunk. oreHost: radius at its end and at its root, * 4. tint: how far it bends, half the width of the card
        float r0 = oreHost.g * 0.25, r1 = oreHost.r * 0.25, R = mix(r0, r1, uv.y), x = (uv.x * tint.g - tint.r * 4.0 * uv.y * (1.0 - uv.y)) / R; if (abs(x) > 1.0) discard;
        float g = textureLod(noisetex, vec2(x * 0.06 + r1 * 37.0, uv.y * 0.22 + r0 * 11.0), 0.0).r, f2 = textureLod(noisetex, vec2(x * 0.22 + r1 * 51.0, uv.y * 0.45), 0.0).a; vec3 N = normalize(nrm * sqrt(max(1.0 - x * x, 0.02)) - cross(nrm, tangent.xyz) * x + (g - 0.5) * 0.35), al = vec3(0.135, 0.088, 0.054) * (0.45 + 0.75 * g + 0.35 * f2);
        al = mix(al, snowCol, snowAmount() * outdoors * smoothstep(0.80, 0.95, lm.y) * smoothstep(0.10, 0.55, N.y + (f2 - 0.5) * 0.5) * 0.95); writeSurface(al, N, nrm, 0.10, 0.025, 0.0, 0.0, 0.85); return;
    }
    if (!sprigShape(uv, kind, floor(oreHost.r * 255.0 + 0.5), slope, tone, rib)) discard;
    if (kind == SPRIG_SPARK) {          // firefly: glows up and fades again
        float r = length(uv), id = oreHost.r * 37.0, on = smoothstep(0.55, 0.95, sin(frameTimeCounter * 1.7 + id) * 0.5 + 0.5), e = (exp(-r * r * 60.0) + exp(-r * 5.0) * 0.18) * on; if (e * 2.2 <= ditherT(gl_FragCoord.xy)) discard;
        outEmit.rgb = vec3(0.62, 1.0, 0.10) * (0.8 + 14.0 * e); writeSurface(vec3(0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0, 1.0); return;
    }
    float near1 = 1.0 - smoothstep(0.03, 0.12, fwidth(uv.x)); vec3 T = tangent.xyz, alb = toLinear(tint.rgb);
    if (tone < 0.0) { float g = textureLod(noisetex, uv * vec2(0.23, 0.9) + oreHost.r, 0.0).r; alb = vec3(0.115, 0.072, 0.042) * (0.5 + 1.0 * g) * (1.0 - 0.35 * rib * rib); }
    else if (kind == SPRIG_FLOWER) alb = mix(alb * (0.85 + 0.3 * tone), vec3(0.62, 0.36, 0.03), sat(-rib));
    else if (kind == 2) alb = mix(alb, alb * vec3(0.85, 0.38, 0.46), sat(-rib) * 0.8) * (0.72 + 0.56 * tone);
    else alb *= (0.66 + 0.60 * tone) * (1.0 + 0.35 * rib * near1);
    alb *= mix(0.30, 1.15, oreHost.g);          // little light reaches the inside of the crown
    vec3 N = normalize(nrm + (T * slope.x + cross(nrm, T) * slope.y) * 0.55 * mix(0.4, 1.0, near1));
    alb = mix(alb, snowCol, snowAmount() * outdoors * smoothstep(0.80, 0.95, lm.y) * (tone < 0.0 ? smoothstep(-0.05, 0.45, N.y) : smoothstep(0.25, 0.70, N.y) * smoothstep(0.30, 0.75, oreHost.g)) * 0.92);
    writeSurface(alb, N, nrm, 0.10 + 0.08 * max(tone, 0.0), 0.016, 0.0, tone < 0.0 ? 0.0 : 0.80, mix(0.40, 1.0, oreHost.g));
}
#endif

#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
#include "/lib/crystal.glsl"
#if defined SPIKES || defined BUILT
// Crystals of amethyst, ice, diamond and emerald. tint: place on the crystal, or on the rectangle in front of a small one, which is looked up here.
// oreHost.r: 0 diamond, 1/3 ice, 2/3 amethyst, 1 emerald, g: size of the bunch / 4. nrm: out of the ground they grow on
void crystalSurface() {
    vec2 a = unpackHalf2x16(g4.x), b = unpackHalf2x16(g4.y); Crystal c = Crystal(a.x, a.y, b.x, b.y); int kind = int(oreHost.r * 3.0 + 0.5); mat3 X = crystalFrame(tangent.xyz);
    vec3 eye = eyeOffset(), rw = normalize(scenePos - eye), rd = rw * X, p = tint.rgb; vec4 P[12]; for (int k = 0; k < 12; k++) P[k] = crystalPlane(c, k);
    if (bid == ID_SPIKE) {
        float t0 = -1e9, t1 = 1e9; for (int k = 0; k < 12; k++) { float s = dot(rd, P[k].xyz), t = (P[k].w - dot(p, P[k].xyz)) / s; if (s < 0.0) t0 = max(t0, t); else t1 = min(t1, t); }
        if (t0 >= t1) discard; p += rd * t0; if (dot(X * p, nrm) < 0.0) discard;
    }
    float s1 = -1e9, s2 = -1e9; int f = 0; for (int k = 0; k < 12; k++) { float s = dot(p, P[k].xyz) - P[k].w; if (s > s1) { s2 = s1; s1 = s; f = k; } else s2 = max(s2, s); }
    float px = length(scenePos) * 1.4 / viewHeight, near1 = 1.0 - smoothstep(0.15, 0.60, px / c.R), y = p.y / c.H, sd = c.seed * 7.0; vec3 n = P[f].xyz, N = X * n;
    // through the crystal: how thick it is here, and which face lies behind
    vec3 r = refract(rd, n, 1.0 / 1.55); float t1 = 1e9, t2 = 1e9; int g = 0; for (int k = 0; k < 12; k++) { float s = dot(r, P[k].xyz); if (s <= 0.0) continue; float t = (P[k].w - dot(p, P[k].xyz)) / s; if (t < t1) { t2 = t1; t1 = t; g = k; } else t2 = min(t2, t); }
    t1 = clamp(t1, 0.0, c.R * 5.0); vec3 q = p + r * t1 * 0.5; float thick = t1 / (c.R * 2.0), edge = smoothstep(0.030 * c.R + px, 0.0, s1 - s2) * near1, rib = smoothstep(0.10 * c.R, 0.0, t2 - t1) * near1, L1 = abs(dot(N, lightDirW)), L2 = abs(dot(X * P[g].xyz, lightDirW));
    float veil = textureLod(noisetex, vec2(q.x + q.z * 0.6, q.y * 0.45 - q.z * 0.4) * 0.55 + sd, 0.0).r, wisp = textureLod(noisetex, vec2(q.x * 0.8 - q.z, q.y * 0.7 + q.z * 0.5) * 1.3 + sd * 1.7, 0.0).a;
    float full = sat(y * mix(1.0, 1.35, step(0.5, oreHost.r)) + (veil - 0.5) * 0.8); vec3 pale, deep;
    if (kind == 2) { pale = vec3(0.76, 0.72, 0.86); deep = vec3(0.175, 0.055, 0.42); full = smoothstep(0.12, 0.95, full); }         // milky root, violet point
    else if (kind == 1) { pale = vec3(0.80, 0.87, 0.92); deep = vec3(0.30, 0.54, 0.80); full = smoothstep(0.10, 0.95, full); }
    else if (kind == 0) { pale = vec3(0.36, 0.68, 0.76); deep = vec3(0.42, 0.88, 0.94); }
    else { pale = vec3(0.12, 0.46, 0.24); deep = vec3(0.035, 0.52, 0.17); }
    vec3 body = mix(pale, deep, full), alb = body * mix(vec3(1.30), body + 0.25, sat(thick)) * (0.48 + 0.34 * L1 + 0.42 * L2 * near1);
    alb = mix(alb, pale * 1.15 + 0.04, smoothstep(0.56, 0.80, wisp) * 0.42 * (1.0 - 0.5 * full) * near1);         // healed cracks
    alb = mix(alb, pale * 1.2 + 0.06, rib * 0.20 + edge * 0.34);
    if (f < 6) n.y += (textureLod(noisetex, vec2(float(f) * 0.37 + sd, p.y * 1.9), 0.0).r - 0.5) * 0.16 * near1;         // the sides grew in steps
    N = normalize(X * n); vec3 gN = X * P[f].xyz; float nv = dot(N, -rw); if (nv < 0.05) N = normalize(N - rw * (0.05 - nv));
#ifdef ORE_GLOW
    float glow = kind == 0 || kind == 3 ? 0.10 * (0.4 + 0.8 * y) : 0.012;
#else
    float glow = kind == 0 || kind == 3 ? 0.0 : 0.012;
#endif
    writeSurface(alb, N, gN, 0.94, kind == 1 ? 0.030 : (GEM_F0 + (kind == 0 ? 0.0 : kind == 3 ? 1.0 : 3.0)) / 255.0, glow, kind == 1 ? 0.70 : GEM_SSS, mix(0.50, 1.0, smoothstep(0.0, 0.35, y)));
}
#endif
#if defined BUILT
// Pointed dripstone, icicles, spikes of sulfur. tint: place, seen from the middle of the lower side of the block, oreHost: three radii, kind
#define SPIRE_NOISE(p, s) nz(p, s)
#include "/lib/spire.glsl"
void spireSurface() {
    vec4 own = unpackUnorm4x8(g4.x); vec3 r = oreHost.rgb, p = tint.rgb, up = vec3(0.0, 1.0, 0.0), V = normalize(eyeOffset() - scenePos); int kind = int(oreHost.w + 0.5); float s = own.a, y = sat(p.y), wy = scenePos.y + fract(cameraPosition.y) + mod(floor(cameraPosition.y), WRAP);
    gPx = length(scenePos) * 1.4 / viewHeight; float ph = atan(p.z, p.x) / TAU, core = spireCore(r, y), slope = spireSlope(r, y), thin = 1.0 - smoothstep(0.03, 0.17, core); vec3 er = vec3(cos(ph * TAU), 0.0, sin(ph * TAU)), et = vec3(-er.z, 0.0, er.x), gN = normalize(er - up * slope), N;
    vec3 hue = toLinear(own.rgb); hue /= max(luma(hue), 0.02);           // the pieces of one spike differ in brightness, not in tone
    if (kind == SPIRE_SULFUR) {
        vec2 d, f = spireFacet(ph, wy, s, d); vec3 h = hash33(vec3(f, s * 53.0)) - 0.5; float a = (f.x + 0.5) / SPIRE_SIDES - s, near1 = 1.0 - smoothstep(0.01, 0.05, gPx), edge = max(smoothstep(0.07, 0.0, d.x), smoothstep(0.10, 0.0, d.y)) * near1;
        N = normalize(vec3(cos(a * TAU), 0.0, sin(a * TAU)) + et * h.x * 0.55 + up * (h.y * 0.75 - slope)); float veil = nz(vec2(ph * 2.0 + h.z, wy * 0.3984375), 1.0).r, fine = nz(vec2(ph * 3.0 + h.x, wy * 0.8984375), 1.8).a, L = abs(dot(N, lightDirW));
        vec3 clear1 = hue * vec3(1.12, 1.0, 0.42) * 0.50, dull = hue * vec3(1.02, 1.0, 0.75) * 0.36, alb = mix(dull, clear1, smoothstep(0.30, 0.65, veil + 0.25 * thin)) * (0.66 + 0.42 * L + 0.30 * h.z) * (0.88 + 0.24 * fine); alb = mix(alb, hue * 0.72, edge * 0.45) * mix(0.62, 1.0, smoothstep(0.0, 0.30, d.y));
        float nv = dot(N, V); if (nv < 0.32) N = normalize(N + V * (0.32 - nv)); writeSurface(alb, N, gN, 0.60 + 0.16 * veil, 0.045, 0.0, 0.45, mix(0.6, 1.0, smoothstep(0.0, 0.25, d.y))); return;
    }
    float R = max(spireRadius(kind, r, ph, y, wy, s), 0.004), e = max(0.006, gPx * 0.7 / (TAU * R)), e2 = max(0.010, gPx * 0.7); e = min(e, 0.06);
    float dp = (spireRadius(kind, r, ph + e, y, wy, s) - spireRadius(kind, r, ph - e, y, wy, s)) / (2.0 * e * TAU * R), dy = (spireRadius(kind, r, ph, y, wy + e2, s) - spireRadius(kind, r, ph, y, wy - e2, s)) / (2.0 * e2);
    N = normalize(er - et * clamp(dp, -1.6, 1.6) - up * (slope + clamp(dy, -1.2, 1.2))); float deep = smoothstep(-0.10, 0.10, R / max(core, 0.01) - 0.86), nv = dot(N, V);
    vec4 a = nz(vec2(ph * 2.0 + s * 7.0, wy * 0.1015625), 1.0), b = nz(vec2(ph * 2.0 + s, wy * 1.1953125), 1.5), c = nz(vec2(ph + s * 2.0, wy * 1.8984375), 1.6);
    if (kind == SPIRE_ICE) {
        // clear at the skin, a white heart of bubbles, brighter where the ripples stand out
        float in1 = sqrt(max(1.0 - nv * nv, 0.0)), heart = smoothstep(0.75, 0.10, in1 + (a.r - 0.5) * 0.9) * (1.0 - thin); vec3 alb = mix(vec3(0.40, 0.60, 0.78), vec3(0.54, 0.73, 0.88), smoothstep(0.30, 0.70, a.a)) * (0.92 + 0.16 * b.r); alb = mix(alb, vec3(0.84, 0.92, 0.97), max(heart * 0.50, in1 * in1 * 0.55)) * (0.90 + 0.14 * deep);
        if (nv < 0.05) N = normalize(N + V * (0.05 - nv)); writeSurface(alb, N, gN, 0.94, 0.020, 0.0, 0.70, mix(0.8, 1.0, deep)); return;
    }
    // stone that water laid down: tan and cream, streaked where it ran, dark in the folds, wet and pale at the point
    float run = smoothstep(0.32, 0.68, a.r), rust = smoothstep(0.50, 0.75, a.a), band = smoothstep(0.30, 0.70, c.r); vec3 alb = hue * mix(0.165, 0.245, run) * (0.90 + 0.18 * band) * (0.90 + 0.20 * b.a);
    alb = mix(alb, alb * vec3(1.16, 0.95, 0.76), rust * 0.6); alb = mix(alb, mix(hue, vec3(1.0), 0.45) * 0.36, max(thin * 0.50, run * band * 0.22)); alb *= mix(0.62, 1.0, deep);
    if (nv < 0.05) N = normalize(N + V * (0.05 - nv)); writeSurface(alb, N, gN, 0.34 + 0.20 * run + 0.26 * thin, 0.035, 0.0, 0.0, mix(0.55, 1.0, deep));
}
#endif
#endif

#if defined GB_TERRAIN && defined REALISTIC_MATERIALS && !defined CUTOUT_PASS && defined MAT_LAVA
#define LAVA
// Molten rock: broad hot and dull patches, drawn out into streaks by the current. It creeps on level ground, runs down slopes and falls along
// walls. Two pictures of the current take turns, so it never gets stretched out of shape. y of p: the way it runs
float lavaHeat(vec2 p, float t, out float skin) {
    vec2 a = nz(p * vec2(K(1.0 / 17.0), K(1.0 / 25.0)) + vec2(t * 0.0013, 0.0), 0.06).ra - 0.5, b = nz(p * vec2(K(1.0 / 6.0), K(1.0 / 9.0)) + a.yx * 0.4 - vec2(0.0, t * 0.0028), 0.17).ga - 0.5;
    float broad = nz(p * vec2(K(1.0 / 10.0), K(1.0 / 15.0)) + a * 0.70 + b * 0.14, 0.12).r, streak = nz(p * vec2(K(1.0 / 3.4), K(1.0 / 8.0)) + a * 1.6 + b * 0.34, 0.40).r, thin = nz(p * vec2(K(1.0 / 1.3), K(1.0 / 3.6)) + a * 2.8 + b * 0.9, 1.1).a;
    skin = streak * 0.55 + thin * 0.45; return broad * 0.54 + streak * 0.32 + thin * 0.14;
}
void lavaSurface() {
    vec3 dx = dFdx(scenePos), dy = dFdy(scenePos), g = normalize(cross(dx, dy)), V = normalize(eyeOffset() - scenePos), w = scenePos + fract(cameraPosition) + mod(floor(cameraPosition), WRAP); if (dot(g, V) < 0.0) g = -g;
    bool fall = abs(g.y) < 0.5; vec2 q = fall ? vec2(w.x + w.z, w.y) : w.xz, run = fall ? vec2(0.0, -1.0) : g.y > 0.0 ? g.xz * min(3.0, 0.5 / max(length(g.xz), 1e-4)) : vec2(0.0); gPx = footprint(q);
    float t = frameTimeCounter, f = t * 0.11, s0, s1, s2; vec2 k = fract(vec2(f, f + 0.5)); float h;
    if (fall) { float h1 = lavaHeat(q - run * (k.x - 0.5) * 6.0 + floor(f) * 3.0, t, s1), h2 = lavaHeat(q - run * (k.y - 0.5) * 6.0 + floor(f + 0.5) * 3.0 + 17.0, t, s2), m = abs(k.x * 2.0 - 1.0); h = mix(h1, h2, m); s0 = mix(s1, s2, m); h = (h - 0.48) / sqrt(1.0 - 2.0 * m * (1.0 - m)) + 0.48; }          // two pictures at once would be flatter than one
    else if (run == vec2(0.0)) h = lavaHeat(q, t * 4.0, s0);
    else {          // Every triangle has a slope of its own. The same picture twice, a little ahead and a little behind: on average it is where it lies on level lava, so no line shows where two slopes meet
        k = fract(vec2(0.0, 0.5) + t * 0.30 + nz(q * K(0.0625), 0.5).r * 3.0); float m = abs(k.x * 2.0 - 1.0); h = mix(lavaHeat(q - run * (k.x - 0.5), t * 4.0, s1), lavaHeat(q - run * (k.y - 0.5), t * 4.0, s2), m); s0 = mix(s1, s2, m);
    }
    if (oreHost.r > 0.5) {          // signs of the resource pack stay readable: cooler
        vec2 as = vec2(textureSize(gtexture, 0)); float mean = max(textureLod(gtexture, sprite.xy, spriteLod(sprite.zw)).g, 0.05), y = textureLod(gtexture, uv, 0.0).g / mean; h = mix(h, h * 0.45, smoothstep(0.88, 0.60, y) * (1.0 - smoothstep(0.4, 1.2, length(fwidth(uv * as)))));
    }
    float heat = smoothstep(0.16, 0.80, h); vec3 c = mix(mix(vec3(0.20, 0.010, 0.001), vec3(1.10, 0.085, 0.004), smoothstep(0.0, 0.36, heat)), mix(vec3(2.1, 0.26, 0.012), vec3(2.7, 0.60, 0.035), smoothstep(0.62, 1.0, heat)), smoothstep(0.26, 0.74, heat)) * lavaGlow(lm.y);
    float hgt = s0 * 0.05 * (1.0 - 0.6 * heat); vec3 r1 = cross(dy, g), r2 = cross(g, dx); float det = dot(dx, r1), lim = gPx * 0.7; vec3 N = normalize(abs(det) * g - sign(det) * (clamp(dFdx(hgt), -lim, lim) * r1 + clamp(dFdy(hgt), -lim, lim) * r2));
    if (!fall && g.y > 0.0) N = normalize(vec3(N.xz - g.xz, 1.0).xzy);           // light sees no edges between the slopes either
    float nv = dot(N, V); if (nv < 0.05) N = normalize(N + V * (0.05 - nv));
    outEmit = vec4(c, 1.0); writeSurface(vec3(0.050, 0.030, 0.024) * (1.0 - 0.6 * heat), N, g, 0.55 - 0.25 * heat, 0.035, 0.0, 0.0, 1.0);
}
#endif

#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
// Dragon egg: black scales that overlap like shingles. What sleeps inside shines through the gaps between them and faintly through the shell, and it has a heartbeat
void eggSurface() {
    vec3 gN = normalize(nrm), V = normalize(eyeOffset() - scenePos), p = fract(scenePos + fract(cameraPosition) - gN * 0.004) - vec3(0.5, 0.0, 0.5); float r = length(p.xz), px = length(scenePos) * 1.4 / viewHeight, vis = 1.0 - smoothstep(0.012, 0.045, px);
    vec2 q = vec2((atan(p.z, p.x) / TAU + 0.5) * 11.0, (p.y * 0.85 - r * 0.5 + 1.0) * 8.0); float row = floor(q.y) + 1.0, x = q.x - 0.5 * mod(row, 2.0), t = q.y - row, w = 0.5 * sqrt(max(1.0 - sq(t / 0.66), 0.0)), e = abs(fract(x) - 0.5) - w, seam;
    if (e < 0.0) seam = smoothstep(-0.085, 0.0, e); else { seam = smoothstep(0.24, 0.0, e); row -= 1.0; x = q.x - 0.5 * mod(row, 2.0); t += 1.0; }          // on the tip of the upper scale, or beside it on the lower one
    float own = hash12(vec2(mod(floor(x), 11.0), row) + 3.0), f = fract(x) - 0.5, k = fract(frameTimeCounter * 0.52 - p.y * 0.20 - own * 0.05), beat = exp(-sq((k - 0.12) * 12.0)) + 0.65 * exp(-sq((k - 0.33) * 12.0));
    float drift = textureLod(noisetex, vec2(p.x + p.z * 0.7, p.y + p.z * 0.3) * 0.16 - vec2(0.0, frameTimeCounter * 0.012), 0.0).r; vec3 c = p - vec3(0.0, 0.42, 0.0); float s = dot(c, V), core = exp(-(dot(c, c) - s * s) * 26.0);
    vec3 side = normalize(vec3(-p.z, 1e-4, p.x)), N = normalize(mix(gN, normalize(vec3(p.x, (p.y - 0.42) * 0.7, p.z)), 0.65) + (side * f * 0.75 - vec3(0.0, 0.30 * t, 0.0)) * vis); float nv = dot(N, V); if (nv < 0.05) { N = normalize(N + V * (0.05 - nv)); nv = 0.05; }
    seam = mix(0.22, seam, vis) * smoothstep(0.15, 0.62, drift + 0.18 * beat); vec3 hue = mix(vec3(0.30, 0.02, 1.0), vec3(1.0, 0.24, 0.90), sat(beat * 0.8 + drift - 0.45));
    outEmit = vec4((hue * (seam * (0.40 + 2.3 * beat) + core * (0.05 + 0.34 * beat)) + vec3(0.10, 0.03, 0.22) * pow4(1.0 - nv)) * lavaGlow(lm.y), 1.0);
    writeSurface(vec3(0.011, 0.007, 0.016) * (0.5 + 1.0 * own), N, gN, 0.70 - 0.16 * own, 0.018, 0.0, 0.0, 1.0);
}
void emberSurface() { vec3 n = normalize(nrm); outEmit = vec4(mix(vec3(0.42, 0.05, 1.0), vec3(1.0, 0.35, 0.95), oreHost.g) * oreHost.r * 4.5 * lavaGlow(lm.y), 1.0); writeSurface(vec3(0.0), n, n, 0.0, 0.0, 0.0, 0.0, 1.0); }
#ifdef CAMP
#ifdef BUILT
// Campfire: seven tongues of flame that rise between the logs, bend, tear off and cool from yellow over orange to red. The card is a window in
// front of them, the view goes through in steps: from every side they are where they were. tint: place, y up from the middle of the hearth
const float TALL = 1.38;           // how much higher the fire burns than the shape below was drawn
void flameSurface() {
    vec3 rd = normalize(scenePos - eyeOffset()) * crystalFrame(vec3(0.0, 1.0, 0.0)), p = tint.rgb; float t = frameTimeCounter, sd = oreHost.g * 9.0, a = max(dot(rd.xz, rd.xz), 1e-5), b = dot(p.xz, rd.xz), h = b * b - a * (dot(p.xz, p.xz) - 0.1764);
    if (h <= 0.0) discard; h = sqrt(h); vec2 y = (vec2(0.02, 1.38 * TALL) - p.y) / rd.y; float t0 = max(max((-b - h) / a, min(y.x, y.y)), 0.05 - length(scenePos)), t1 = min((-b + h) / a, max(y.x, y.y)); if (t1 <= t0) discard;
    vec4 T[7]; for (int i = 0; i < 7; i++) {          // where it stands, how high it reaches now, how wide it is
        float k = float(i), an = k * TAU / 6.0 + sd, up = textureLod(noisetex, vec2(t * 0.060 + k * 0.31, sd + k * 0.17), 0.0).r, o = (i & 1) == 0 ? 0.10 : 0.19; T[i] = i == 0 ? vec4(0.0, 0.0, 0.70 + 0.90 * min(up, 0.65), 0.125) : vec4(cos(an) * o, sin(an) * o, ((i & 1) == 0 ? 0.42 : 0.22) + 0.85 * up, 0.088);
    }
    const int N = 22; float ds = (t1 - t0) / float(N), clear = 1.0, x = t0 + ds * (0.25 + 0.5 * ditherT(gl_FragCoord.xy + 31.0)); vec3 sum = vec3(0.0); bool soul = oreHost.w > 0.5;
    for (int s = 0; s < N; s++, x += ds) {
        vec3 q = p + rd * x; vec2 n = textureLod(noisetex, vec2(q.x + q.z * 0.45, q.y * 0.55 - t * 0.55) * 0.42 + sd, 0.0).rg + textureLod(noisetex, vec2(q.z - q.x * 0.45, q.y * 0.50 - t * 1.00) * 0.72 - sd, 0.0).ga * 0.7 - 0.85; q.y /= TALL; q.xz += n * 0.34 * smoothstep(0.05, 0.80, q.y);
        float d = 0.0; for (int i = 0; i < 7; i++) { float u = q.y / T[i].z; if (u < 1.0) d = max(d, 1.0 - length(q.xz - T[i].xy * (1.0 - 0.70 * u)) / (T[i].w * pow(1.0 - u, 0.65) * (0.80 + 1.5 * u * (1.0 - u)))); }
        d -= max(n.x - n.y * 0.5, 0.0) * 1.6 * smoothstep(0.20, 0.9, q.y) + 0.10 * q.y; if (d <= 0.0) continue;
        float heat = sat(d * 1.05 + 0.30 - 0.42 * q.y), pass = exp(-smoothstep(0.0, 0.50, d) * ds * mix(15.0, 42.0, heat) * smoothstep(0.0, 0.16, q.y));
        vec3 c = soul ? mix(mix(vec3(0.01, 0.16, 0.42), vec3(0.04, 0.50, 0.80), smoothstep(0.05, 0.45, heat)), vec3(0.30, 0.92, 1.0), smoothstep(0.50, 1.0, heat)) : mix(mix(vec3(0.72, 0.040, 0.002), vec3(1.0, 0.17, 0.006), smoothstep(0.05, 0.45, heat)), vec3(1.0, 0.50, 0.085), smoothstep(0.45, 0.95, heat));
        sum += c * mix(0.9, 5.2, heat * heat) * clear * (1.0 - pass); clear *= pass; if (clear < 0.02) break;
    }
    float alpha = 1.0 - clear, ember = 0.0, px = length(scenePos) * 1.4 / viewHeight;
    for (int i = 0; i < 6; i++) {           // sparks that rise and fade
        float k = float(i), v = t * (0.21 + 0.04 * k) + k * 0.37 + sd, f = fract(v), an = k * 2.4 + floor(v) * 2.3 + f * 3.0; vec3 e = vec3(cos(an) * (0.06 + 0.20 * f), 0.15 + f * 1.20 * TALL, sin(an) * (0.06 + 0.20 * f)) - p; float r = 0.0045 + px * 0.6;
        ember = max(ember, smoothstep(r * 1.5, r * 0.6, length(e - rd * dot(e, rd))) * (1.0 - f) * min(0.0045 / px * 2.0, 1.0));
    }
    vec3 c = sum / max(alpha, 1e-3); if (max(alpha, ember) <= ditherT(gl_FragCoord.xy)) discard;
    outEmit = vec4(mix(c, (soul ? vec3(0.10, 0.75, 1.0) : vec3(1.0, 0.24, 0.02)) * 9.0, ember), 1.0); writeSurface(vec3(0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0, 1.0);
}
#endif
// Round log, cut off at both ends, traced inside a half tube that just covers it: that way logs that cross hide each other as they should. oreHost: radius * 4, half length, seed
void billetSurface() {
    vec3 ax = tangent.xyz, s = normalize(cross(ax, nrm)), eye = eyeOffset(), rd = normalize(scenePos - eye); float R = oreHost.r * 0.25, H = oreHost.g; s *= sign(dot(dFdx(scenePos) * sign(dFdx(uv.x)), s) + 1e-9);
    float ux = abs(uv.x), out1 = ux < 0.70710678 ? mix(1.0, 0.70710678, ux / 0.70710678) : mix(0.70710678, 0.0, (ux - 0.70710678) / 0.29289322);
    vec3 m = eye - (scenePos - (s * uv.x + normalize(nrm) * out1) * R * 1.10 - ax * (uv.y * 2.0 - 1.0) * (H + R)); float da = dot(rd, ax), ma = dot(m, ax), a = 1.0 - da * da, b = dot(m, rd) - ma * da, h = b * b - a * (dot(m, m) - ma * ma - R * R); if (h <= 0.0) discard;
    h = sqrt(h); float t = (-b - h) / max(a, 1e-5), y = ma + t * da; bool cut = abs(y) > H; float sg = y < 0.0 ? -1.0 : 1.0; if (cut) { t = (sg * H - ma) / da; if (abs(b + a * t) >= h) discard; y = sg * H; }
    vec3 q = m + rd * t - ax * y, N = cut ? ax * sg : q / R, r1 = normalize(cross(ax, abs(ax.y) > 0.8 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0))), r2 = cross(ax, r1); float an = atan(dot(q, r2), dot(q, r1)) / TAU, rad = length(q) / R, yn = y / H, alb1, rough = 0.12;
    vec2 on = cut ? vec2(dot(q, r1), dot(q, r2)) * 1.7 : vec2(an, y * 0.35); vec4 F = textureLod(noisetex, on + oreHost.b, 0.0), M = textureLod(noisetex, (cut ? on * 2.3 : vec2(an * 3.0, y * 0.75)) + oreHost.b * 3.0, 0.0); float fur = smoothstep(0.02, 0.24, abs(M.r - 0.5 + (F.r - 0.5) * 0.3)), cold = float(oreHost.w > 1.5), burnt = smoothstep(-0.35 - 0.45 * cold, 0.75 - 0.55 * cold, yn + (F.a - 0.5) * 0.9), crack = smoothstep(0.085, 0.0, abs(M.a - 0.5 + (F.g - 0.5) * 0.25)), breath = 0.45 + 0.8 * textureLod(noisetex, vec2(an, y) * 0.4 + frameTimeCounter * 0.011, 0.0).r;
    vec3 alb; if (cut) { float ring = 0.5 + 0.5 * sin((rad + (F.r - 0.5) * 0.25) * 34.0); alb = mix(vec3(0.46, 0.26, 0.115), vec3(0.30, 0.15, 0.060), ring * 0.6) * mix(1.0, 0.35, smoothstep(0.86, 0.95, rad)); } else { alb = mix(vec3(0.055, 0.030, 0.017), vec3(0.245, 0.130, 0.062), fur) * (0.7 + 0.6 * F.g); N = normalize(N + (r2 * cos(an * TAU) - r1 * sin(an * TAU)) * (F.r - 0.5) * 1.1 + ax * (M.r - 0.5) * 0.35); }
    alb = mix(alb, vec3(0.018, 0.015, 0.013) * (0.6 + 0.9 * fur), burnt * 0.94); alb = mix(alb, vec3(0.40, 0.39, 0.38), smoothstep(0.62 - 0.12 * cold, 0.85, M.g) * burnt * mix(0.35, 0.75, cold * smoothstep(-0.3, 0.6, N.y)));          // charred, ash on top
    outEmit = vec4((oreHost.w < 0.5 ? vec3(1.0, 0.15, 0.010) : oreHost.w < 1.5 ? vec3(0.05, 0.50, 0.80) : vec3(0.0)) * crack * burnt * burnt * breath * 6.5, 1.0); float nv = dot(N, -rd); if (nv < 0.05) N = normalize(N - rd * (0.05 - nv));
    writeSurface(alb, N, normalize(nrm), cut ? 0.22 : 0.12, 0.03, 0.0, 0.0, mix(0.55, 1.0, fur));
}
// Ring of stones (oreHost.r 1) and the bed of ash below the fire (0)
void hearthSurface() {
    float r = length(uv); vec4 F = textureLod(noisetex, uv * 0.11 + oreHost.b * 3.1, 0.0), M = textureLod(noisetex, uv * 0.31 + oreHost.g * 2.3, 0.0);
    if (oreHost.r > 0.5) {
        // the card only makes room: the stone itself, a ball with a few sides knocked off, lies still and is looked up along the line of sight
        float R = 0.072 + 0.030 * oreHost.b, sd = oreHost.b * 91.0, a = sd * 2.7; vec3 T = tangent.xyz, c = scenePos - normalize(nrm) * R * 0.5 - (T * uv.x + cross(normalize(nrm), T) * uv.y) * R * 1.75, eye = eyeOffset(), rd = normalize(scenePos - eye);
        mat3 X = mat3(cos(a), 0.0, sin(a), 0.0, 1.0, 0.0, -sin(a), 0.0, cos(a)); vec3 size = R * vec3(1.32, 0.82 + 0.25 * fract(sd * 1.7), 0.98), m = (eye - c) * X / size, d = rd * X / size;
        float dd = dot(d, d), b = dot(m, d) / dd, h = b * b - (dot(m, m) - 1.0) / dd; if (h <= 0.0) discard;
        float t0 = -b - sqrt(h), t1 = -b + sqrt(h); vec3 n = m + d * t0;
        for (int i = 0; i < 9; i++) {
            vec3 k = normalize(hash33(vec3(sd, float(i) * 3.0 + 1.0, 7.0)) - 0.5); float dn = dot(d, k), e = (0.62 + 0.26 * hash12(vec2(sd, float(i) + 9.0)) - dot(m, k)) / dn;
            if (dn < 0.0) { if (e > t0) { t0 = e; n = k; } } else t1 = min(t1, e);
        }
        vec3 o = m + d * t0, w = eye + rd * t0; if (t0 >= t1 || w.y < c.y - R * 0.42) discard;          // the rest of it is in the ground
        vec3 na = abs(n); vec2 on = na.x > max(na.y, na.z) ? o.yz : na.y > na.z ? o.zx : o.xy; F = textureLod(noisetex, on * 0.09 + sd, 0.0); M = textureLod(noisetex, on * 0.26 + sd * 1.3, 0.0);
        vec3 N = normalize(X * (normalize(mix(n, o, 0.30) + (M.rga - 0.5) * 0.75) / size)); float soot = smoothstep(0.35, 0.85, F.a);
        writeSurface(vec3(0.185, 0.178, 0.168) * (0.55 + 0.75 * M.r) * (0.65 + 0.7 * fract(sd * 0.7)) * mix(1.0, 0.40, soot), N, N, 0.18, 0.035, 0.0, 0.0, mix(0.35, 1.0, smoothstep(-0.42, 0.35, (w.y - c.y) / R)));
    } else {
        if (smoothstep(0.94, 0.78, r + (F.r - 0.5) * 0.7) <= ditherT(gl_FragCoord.xy)) discard;
        float coal = smoothstep(0.10, 0.0, abs(M.r - 0.5)) * smoothstep(0.75, 0.15, r), breath = 0.4 + 0.9 * textureLod(noisetex, uv * 0.2 + frameTimeCounter * 0.013, 0.0).r;
        outEmit = vec4((oreHost.w < 0.5 ? vec3(1.0, 0.16, 0.010) : oreHost.w < 1.5 ? vec3(0.05, 0.50, 0.80) : vec3(0.0)) * coal * breath * 4.0, 1.0); writeSurface(mix(vec3(0.030, 0.027, 0.025), vec3(0.25, 0.24, 0.235), smoothstep(0.45, 0.80, M.g) * 0.8), vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.08, 0.03, 0.0, 0.0, 0.8);
    }
}
#endif
#endif

void main() {
    outEmit = vec4(0.0, 0.0, 0.0, 1.0);
#ifdef GB_TERRAIN
    unpackTerrain();
#ifdef COLORED_LIGHT
    // only where it is used further down: blades of grass overlap many times, and get their snow from terrain_gs.glsl
    if (lm.y > 0.80 && bid != ID_BLADE && (snowAmount() > 0.01 || (wetness > 0.01 && bid != ID_SPRIG && !isPlant(bid) && !isLeaves(bid)))) {
        float under = underRoof(scenePos, nrm); vec2 q = scenePos.xz + cameraPosition.xz;          // it ends in patches, not along the edge of the roof
        if (under > 0.0) outdoors = openSky(under + sat(under) * ((textureLod(noisetex, q / 11.0, 0.0).r - 0.5) * 2.6 + (textureLod(noisetex, q / 3.1, 0.0).a - 0.5) * 1.1));
    }
#endif
#ifdef REALISTIC_MATERIALS
#ifdef SPIKES
    if (bid == ID_SPIKE) { crystalSurface(); DISSOLVE return; }
#endif
#ifdef BUILT
    if (bid == ID_SPIKE || bid == ID_CLUSTER || bid == ID_FROST) { crystalSurface(); DISSOLVE return; }
    if (bid == ID_DRIPCONE || bid == ID_ICICLE) { spireSurface(); DISSOLVE return; }
    if (bid == ID_FLAME) { flameSurface(); DISSOLVE return; }
#endif
    if (bid == ID_EGG) { eggSurface(); DISSOLVE return; }
    if (bid == ID_EMBER) { emberSurface(); DISSOLVE return; }
#ifdef CAMP
    if (bid == ID_BILLET) { billetSurface(); DISSOLVE return; }
    if (bid == ID_HEARTH) { hearthSurface(); DISSOLVE return; }
#endif
#endif
#ifdef BLADES
    if (bid == ID_BLADE) { bladeSurface(); DISSOLVE return; }
#endif
#ifdef SPRIGS
    if (bid == ID_SPRIG) { sprigSurface(); DISSOLVE return; }
#endif
#endif
    vec4 c = tint;
    vec2 tuv = uv;
#ifndef GB_LINE
#ifndef GB_BASIC
#ifdef MATERIALS
    if (isSeamless(bid) && sprite.z > 0.0) {        // mirror the bevel of the sprite inwards
        vec2 l = (uv - sprite.xy) / sprite.zw;
        l = mix(l, sign(l) * 1.5 - l, step(0.75, abs(l)));
        tuv = sprite.xy + l * sprite.zw;
    }
#endif
#ifdef SEAMLESS
    vec2 gx = dFdx(uv) * drawScale, gy = dFdy(uv) * drawScale;
    if (isFramed(bid) && !keepsSprite(bid)) tuv = connectedUV(uv, scenePos, normalize(nrm), bid, false, sprite.xy);
    c = textureGrad(gtexture, tuv, gx, gy);
#else
    c = textureGrad(gtexture, tuv, dFdx(uv) * drawScale, dFdy(uv) * drawScale);
#endif
#ifdef GB_PARTICLE
    // vanilla draws water in flat blue
#ifdef IRIS_PARTICLE_PROPERTIES_SUPPORT
    bool splash = bid == 2, drop = splash || bid == 3;
#else       // splashes: white vertex colour (block fragments are grey), drips: tinted (0.2, 0.3, 1)
    bool splash = min(tint.r, min(tint.g, tint.b)) > 0.97 && c.b > c.r * 1.5 && c.b > c.g * 1.12 && lm.x < 0.97;
    bool drop = splash || all(lessThan(abs(tint.rgb - vec3(0.2, 0.3, 1.0)), vec3(0.02)));
#endif
    if (splash && snowAmount() > 0.5) discard;
    if (splash) { vec2 f = fract(uv * vec2(textureSize(gtexture, 0))) - 0.5; if (dot(f, f) > 0.16) discard; }
#endif
    float cut = max(alphaTestRef, 0.1);
#ifdef GB_SHEET
    // particles have an atlas of their own, much smaller than the one of the blocks. Their transparency becomes a fine dither that TAA resolves
    bool sheet = textureSize(gtexture, 0).x <= 512 && !drop, spark = corner.z > 0.5; float dth = ditherT(gl_FragCoord.xy);
    if (spark) {            // fireworks and the like: burning metal salts, white hot at first, glittering while they die
        float id = sprite.x, life = sat(tint.a), tw = life > 0.80 ? 1.0 : 0.35 + 1.4 * step(0.45, hash12(vec2(id * 1.7, floor(frameTimeCounter * 20.0 + id)))), e, hot; vec2 p = corner.xy;
        if (corner.z > 1.5) {       // streak
            float y = p.y, w = mix(0.10, 0.55, y * y), x = abs(p.x), grain = 0.55 + 0.9 * textureLod(noisetex, vec2(id * 0.37, y * 0.55 - frameTimeCounter * 0.10), 0.0).b;
            float line = smoothstep(w, w * 0.25, x), glow = exp(-x * 3.2) * 0.16, along = smoothstep(0.0, 0.25, y) * mix(0.35, 1.0, y) * mix(grain, 1.0, life); hot = smoothstep(0.93, 0.985, y) * line * smoothstep(1.0, 0.985, y);
            e = (line * along + glow * along * (1.0 - smoothstep(0.7, 1.0, x))) * mix(0.35, 1.0, life) + hot;
            if (corner.z > 2.5) {        // charcoal and titanium: countless golden sparks that go on glimmering in the tail
                float g = hash12(vec2(floor(p.x * 2.5) + id * 7.0, floor(y * 46.0 + id * 9.0 - frameTimeCounter * 5.0))), on = step(0.62, fract(g * 7.0 + frameTimeCounter * (2.0 + 5.0 * g)));
                e = max(e * 0.55, (exp(-x * x * 5.0) * (0.10 + 0.95 * on * smoothstep(1.0, 0.3, x))) * smoothstep(0.0, 0.35, y) * mix(0.55, 1.0, life)) + hot;
            }
        } else { float r = length(p); hot = exp(-r * r * 60.0); e = (hot + exp(-r * 5.0) * 0.20) * smoothstep(1.0, 0.6, r); }
        e *= (1.0 - smoothstep(0.55 + 0.25 * fract(id * 5.3), 0.97, (1.0 - life) * 2.0)) * smoothstep(1.5, 6.0, length(scenePos));
        if (e * 3.0 <= dth) discard;
        vec3 hue = toLinear(tint.rgb / max(max(tint.r, max(tint.g, tint.b)), 0.01)); if (corner.z > 2.5) hue = mix(vec3(1.0, 0.42, 0.10), hue, max(smoothstep(0.35, 0.9, p.y) * 0.9, min(sprite.w * 1.2, 0.8)));          // among others a star keeps more of its own colour
        if (sprite.y > 0.5) { float on = step(0.72, hash12(vec2(id * 3.1, floor(frameTimeCounter * 14.0)))); hue = mix(hue, vec3(1.0), on * 0.8); hot += on * 0.5 * e; e *= 0.45 + 1.6 * on; }          // strobe
        hue *= mix(vec3(1.0), hue, 0.6);            // deeper: whatever is this bright turns pale
        outEmit.rgb = mix(hue, vec3(1.0, 0.92, 0.78), max(0.65 * (1.0 - 0.9 * sprite.z) * smoothstep(0.80, 1.0, life) * (corner.z > 1.5 ? 1.0 - 0.6 * p.y : 1.0), hot * 0.7)) * (1.6 + 13.0 * e + 80.0 * hot * tw) * (0.25 + 0.75 * life) * (1.0 - 0.72 * sprite.z) * (1.0 - sprite.w);
        writeSurface(vec3(0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.0, 0.0, 0.0, 0.0, 1.0); return;
    }
    if (sheet) {
        cut = max(dth, 0.01); float grey = 1.0 - smoothstep(0.04, 0.16, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)));
        float hue1 = max(tint.r, max(tint.g, tint.b)) - min(tint.r, min(tint.g, tint.b));
        if (grey > 0.5 && tint.b - tint.r > 0.2 && abs(tint.r - tint.g) < 0.03) {          // what drifts in water: motes, not the blue squares of the game
            float r = length(corner.xy) * 2.6; if (exp(-r * r * 1.6) * 0.55 <= dth) discard;
            c = vec4(0.50, 0.55, 0.50, 1.0);
        } else if (grey > 0.5 && hue1 < 0.06 && sprite.x >= 0.0 && length(fwidth(corner.xy)) < 0.25) {       // smoke: the sprite only lends its colour and strength, the shape is a soft ball torn by the wind
            vec2 q = corner.xy * 0.16 + sprite.x * 0.173; float n = textureLod(noisetex, q - vec2(0.0, frameTimeCounter * 0.020), 0.0).r * 0.62 + textureLod(noisetex, q * 2.7 - vec2(0.0, frameTimeCounter * 0.045), 0.0).a * 0.38;
            c.a = tint.a * smoothstep(1.05, 0.10, length(corner.xy) + (n - 0.5) * 1.5) * 0.62; c.rgb = vec3(0.60, 0.58, 0.56);
        }
    }
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
    // a discard would also end the helper pixels beyond the edge, and with them the derivatives used further down
    int matId = keepsSprite(bid) ? 0 : materialOf(bid); gPx = length(scenePos) * 1.4 / viewHeight;
    bool solidGround = (isGround(matId) || isCrafted(matId) || isOre(matId)) && !(bid == ID_GRASS && isTinted(tint.rgb) && abs(nrm.y) < 0.5);
#ifdef CROWNS
    // the inside of the crown: dark, a plain backdrop for the sprigs of terrain_gs.glsl
    float crown = isLeaves(bid) ? 1.0 - smoothstep(0.55, 0.95, length(scenePos) / LEAF_DISTANCE) : 0.0;
    if (crown > 0.0) {
        float cn = mix(CROWN_NEAR, LEAF_DISTANCE * 0.95, smoothstep(0.35, 0.85, 1.0 - oreHost.r)); if (smoothstep(cn * 0.8, cn, length(scenePos)) <= ditherT(gl_FragCoord.xy)) discard;         // nothing solid inside
        vec4 in1 = textureLod(gtexture, sprite.xy, spriteLod(sprite.zw));
        c = vec4(mix(c.rgb, in1.rgb / max(in1.a, 0.3) * mix(0.08, 0.34, textureLod(noisetex, (uv - sprite.xy) / sprite.zw * 0.22 + floor(scenePos.xz + cameraPosition.xz) * 0.37, 0.0).g), crown), crown > ditherT(gl_FragCoord.xy) ? 1.0 : c.a);
    }
#elif !defined SOLID_PASS && defined MAT_LEAVES
    Leaf leaf = Leaf(false, vec2(0.0), 0.5, 0.0, 1.0, vec2(0.0)); float leafy = 0.0; vec3 lT = vec3(1.0, 0.0, 0.0), lB = vec3(0.0, 1.0, 0.0);
    if (isLeaves(bid) && sprite.z > 0.0) {
        leafy = 1.0 - smoothstep(0.010, 0.026, length(scenePos) * 1.4 / viewHeight);
        vec3 n = normalize(nrm); lT = normalize(tangent.xyz - n * dot(n, tangent.xyz)); lB = cross(lT, n); vec3 w = scenePos + fract(cameraPosition) + mod(floor(cameraPosition), WRAP);
            vec2 q = vec2(dot(w, lT), dot(w, lB)), f = (uv - sprite.xy) / sprite.zw * 0.5 + 0.5; float sv = dFdx(q.y) * dFdx(f.y) + dFdy(q.y) * dFdy(f.y) < 0.0 ? -1.0 : 1.0;
        if (leafy > 0.0) {
            vec2 g = vec2(f.x, sv < 0.0 ? 1.0 - f.y : f.y), cell = floor(q - g + 0.5);          // the pattern sways with the block
            leaf = foliage(cell + g, bid == ID_NEEDLES, c.a < cut ? leafy : 1.0);
            if (leaf.hit) {
                vec2 as = vec2(textureSize(gtexture, 0)), a = fract(leaf.at); if (sv < 0.0) a.y = 1.0 - a.y;
                vec4 own = texelFetch(gtexture, ivec2(floor((sprite.xy + (a * 2.0 - 1.0) * sprite.zw) * as)), 0); vec4 sum = vec4(0.0);      // every leaf has the colour of one pixel
                for (int i = 0; i < 8; i++) { vec4 t = texelFetch(gtexture, ivec2(floor((sprite.xy + (vec2(float(i) + 0.5, float(i * 5 & 7) + 0.5) / 4.0 - 1.0) * sprite.zw) * as)), 0); sum += vec4(t.rgb, 1.0) * step(cut, t.a); }
                vec3 avg = sum.a > 0.0 ? sum.rgb / sum.a : own.rgb, lc = mix(avg, own.a < cut ? avg : own.rgb, 0.55) * (0.80 + 0.40 * leaf.tone) * (1.0 - 0.45 * leaf.deep) * (1.0 + 0.28 * leaf.rib);
                c = vec4(mix(c.a < cut ? avg : c.rgb, lc, leafy), 1.0);
            } else if (c.a >= cut) c.rgb *= mix(1.0, 0.32, leafy);          // dark inside of the crown
        }
    }
#endif
    if (isLeaves(bid) && oreHost.r < 0.97) {          // crowns thin out, texel by texel
        vec3 bl = floor(mod(scenePos - nrm * 0.5 + fract(cameraPosition) + mod(floor(cameraPosition), WRAP), WRAP)); if (hash12(floor((uv - sprite.xy) / sprite.zw * 8.0 + 8.0) + bl.xz * 17.0 + bl.y * 5.3) > mix(0.20, 1.0, oreHost.r)) discard;
    }
    bool molten = false;
#ifdef LAVA
    if (bid == 105) { vec3 m = textureLod(gtexture, sprite.xy, spriteLod(sprite.zw)).rgb; molten = m.r > m.b * 1.6 + 0.12; }          // a cauldron holds some too, its iron is grey
#endif
    if (c.a < cut && !(solidGround || molten || isSeamless(bid))) discard;
#else
    if (c.a < cut) discard;
#endif
    c.rgb *= tint.rgb;
#endif
#endif
#ifdef GB_PARTICLE
    if (drop) c.rgb = vec3(0.80, 0.84, 0.88);
#endif
#ifdef GB_ENTITY
    c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);
#endif

#ifdef LAVA
    if (molten) { lavaSurface(); DISSOLVE return; }
#endif
    vec3 gN = normalize(nrm);
#if defined GB_PARTICLE || defined GB_BASIC || defined GB_LINE
    gN = vec3(0.0, 1.0, 0.0);
#endif
#ifdef GB_CRACK
    gN = normalize(cross(dFdx(scenePos), dFdy(scenePos))); if (dot(gN, eyeOffset() - scenePos) < 0.0) gN = -gN;
#endif
    vec3 N = gN;
    vec3 alb = toLinear(c.rgb);
    float smoothness = 0.10, f0 = 0.028, emission = 0.0, sss = 0.0, ao = 1.0;
#if defined GB_HAND || defined GB_ENTITY
    if (bid > 0) builtinMaterial(bid, c.rgb, smoothness, f0, emission, sss);
#endif
#if defined GB_TERRAIN || defined GB_BLOCK
    builtinMaterial(bid, c.rgb, smoothness, f0, emission, sss);
    if (bid == 0) smoothness = 0.06 + 0.20 * luma(c.rgb);
    if (bid == ID_HIGHLIGHT) { smoothness = 0.4; emission = 0.12; }
    if (bid == 105) {           // lava: slow glowing veins under a dark crust
        vec2 q = (scenePos.xz + cameraPosition.xz) / 38.0 + frameTimeCounter * 0.0016;
        float w = textureLod(noisetex, q * 0.6, 0.0).a;
        float v = textureLod(noisetex, q + w * 0.22, 0.0).g * 0.6 + textureLod(noisetex, q * 2.7 - w * 0.2, 0.0).g * 0.4;
        emission *= 0.10 + 1.1 * smoothstep(0.30, 0.78, 1.0 - v + 0.12 * luma(c.rgb));
        alb *= vec3(1.0, 0.62, 0.40);
    }
#endif
#ifdef GB_ENTITY
    sss = max(sss, 0.12);
#endif
#ifdef GB_PARTICLE
    emission = lm.x > 0.95 ? smoothstep(0.35, 0.9, luma(c.rgb)) * 0.6 : 0.0; sss = drop ? 0.9 : 0.6;
#endif
#ifdef GB_CRACK
    emission = sss = 0.0;
#endif

#ifdef LABPBR
#ifdef HAS_TANGENT
    vec4 sp = texture(specular, tuv);
    if (sp.r + sp.g + sp.b > 0.001) {
        smoothness = sp.r;
        f0 = sp.g;
        if (sp.b > 0.2549) sss = max(sss, (sp.b - 0.2549) / 0.7451);
        if (sp.a < 0.9981) emission = max(emission, sp.a);
    }
    vec3 nt = texture(normals, tuv).rgb;
    if (nt.r + nt.g > 0.01 && !isPlant(bid)) {
        vec2 nxy = (nt.rg * 2.0 - 1.00392) * NORMAL_STRENGTH;
        if (dot(nxy, nxy) > 1e-4) {
            vec3 T = normalize(tangent.xyz - gN * dot(gN, tangent.xyz));
            vec3 B = cross(T, gN) * -sign(tangent.w);
            N = normalize(mat3(T, -B, gN) * vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.05))));
        }
        ao = nt.b > 0.0 ? nt.b : 1.0;
    }
#endif
#endif

    bool seamless = false;
#ifdef MATERIALS
    seamless = isSeamless(bid) || bid == ID_ICE;
#ifdef LABPBR
    seamless = seamless && sp.r + sp.g + sp.b <= 0.001;       // resource packs with materials keep theirs
#endif
    if (seamless) {
        vec3 e = eyeOffset() - scenePos; float dist = length(e);
#ifdef GB_TERRAIN
        vec3 mT = normalize(cross(abs(gN.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), gN)), mB = cross(gN, mT), mp = scenePos + fract(cameraPosition) + mod(floor(cameraPosition), 128.0);
#else       // items: pattern fixed to the face, which spans one block. Worked out in the axes of the face, or every turn of the head would cut the crystals anew
        vec3 mT = normalize(tangent.xyz - gN * dot(gN, tangent.xyz) + 1e-5), mB = cross(gN, mT);
        vec2 l = (uv - sprite.xy) / max(sprite.zw, vec2(1e-6)) * 0.5;
        mat3 face = mat3(mT, mB, gN);
#endif
        vec3 mean = toLinear(textureLod(gtexture, sprite.xy, 4.0).rgb), tex = toLinear(c.rgb / max(tint.rgb, 0.05));
#ifdef GB_TERRAIN
        seamlessMaterial(bid, mean, tex, mp, gN, e / dist, lightDirW, dist, mat2x3(mT, mB), alb, N, smoothness);
#else
        vec3 n = vec3(0.0, 0.0, 1.0); seamlessMaterial(bid, mean, tex, vec3(l, 0.0), n, e / dist * face, lightDirW * face, dist, mat2x3(1.0), alb, n, smoothness); N = normalize(face * n);
#endif
#ifdef WORN_METAL
        if (isMetal(bid)) f0 = wornF0;
#endif
    }
#endif
#ifdef GEAR
    if (bid >= ID_GEAR
#ifdef LABPBR
        && sp.r + sp.g + sp.b <= 0.001
#endif
    ) {
        if (dot(gN, eyeOffset() - scenePos) < 0.0) gN = -gN;         // armour is drawn from both sides
        N = gN; gearMaterial(gN, c.rgb / max(tint.rgb, 0.05), alb, N, smoothness, f0, sss);
    }
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
    bool crafted = isCrafted(matId), ore = isOre(matId);
    if ((crafted || ore || isGround(matId)) && sprite.z > 0.0
#ifdef LABPBR
        && sp.r + sp.g + sp.b <= 0.001
#endif
    ) {
        bool top = abs(gN.y) > 0.5, soft = top && gN.y > 0.0, fringe = bid == ID_GRASS && !top && isTinted(tint.rgb);
        vec3 wp = scenePos + fract(cameraPosition) + mod(floor(cameraPosition), WRAP);
        vec3 mT = crafted ? normalize(tangent.xyz) : abs(gN.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
        vec3 mB = crafted ? cross(mT, gN) : top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, -1.0, 0.0);
        vec2 q = vec2(dot(wp, mT), dot(wp, mB));
        float px = solidGround ? footprint(q) : length(scenePos) * 1.4 / viewHeight, hgt = 0.0; gPx = px;
        int id = matId; vec2 sm = sprite.xy, sh = sprite.zw; vec3 tn = tint.rgb;
#ifdef EDGE_BLEND
        int nid = 0; vec4 spr = vec4(0.0), wash = vec4(0.0);
        vec2 f0q = (uv - sprite.xy) / sprite.zw, over = f0q - clamp(f0q, -0.998, 0.998); mat2 Jf = mat2(dFdx(f0q), dFdy(f0q)), Jq = mat2(dFdx(q), dFdy(q));
        if (over != vec2(0.0)) over = abs(determinant(Jf)) > 1e-12 ? clamp(Jq * (inverse(Jf) * over), -0.3, 0.3) : vec2(0.0);
        if (!crafted && !ore && !fringe && !isPart(bid) && blendBlock(id, scenePos, gN, q, over, mT, mB, nid, spr, wash)) {
            vec2 tb = unpack8(spr.w); float own = max(tint.r, max(tint.g, tint.b));
            float shade = isTinted(tint.rgb) ? min(own / 0.72, 1.0) : own;        // keep the baked occlusion
            id = nid; sm = spr.xy; sh = vec2(tb.y * 255.0) / vec2(textureSize(gtexture, 0)); tn = vec3(unpack8(spr.z), tb.x) * shade;
            if (nid == ID_GRASS && !top) { id = ID_DIRT; sm.y += sh.y * 0.35; sh *= 0.60; }          // its side without the green edge
        }
#endif
#ifdef COMBED
        if (id == ID_GRASS && soft && isTinted(tn) && snowAmount() <= 0.0) {          // the meadow hides all that the rest of this would work out
            seamless = true; N = gN; f0 = 0.035; sss = 0.18; meadowGround(q, toLinear(textureLod(gtexture, sm, spriteLod(sh)).rgb) * toLinear(tn), 0.0, alb, N, smoothness, f0, ao);
        } else {
#endif
#ifdef PRINTS
        float trod = 0.0, sunk = 1.0; vec2 tilt = vec2(0.0);
        if (soft && (isSoft(id) || bid == ID_MUD || (isNatural(id) && lm.y > 0.80 && snowAmount() * outdoors > 0.6)) && length(scenePos) < 15.5) {           // the track is a real hollow: looked up along the line of sight
            vec3 e0 = normalize(eyeOffset() - scenePos), at = scenePos + vec3(nz(q * K(0.085), 0.085).r - 0.5, 0.0, nz(q * K(0.27), 0.27).r - 0.5) * 0.10, sh = -vec3(e0.x, 0.0, e0.z) / max(e0.y, 0.22) * TRACK_DEEP;      // sand slides: no edge stays straight
            if (trackAt(at).x + trackAt(at + sh * 0.5).x + trackAt(at + sh).x > 0.01) {
                float t = 0.0, t0 = 0.0, h = trackHeight(at), h0 = h, away = 1.0 - smoothstep(12.0, 15.5, length(scenePos));
                for (int n = 1; n <= 8 && h < -TRACK_DEEP * t; n++) { t0 = t; h0 = h; t = float(n) / 8.0; h = trackHeight(at + sh * t); }
                float a = -TRACK_DEEP * t0 - h0, b = h + TRACK_DEEP * t; t = mix(t0, t, a + b > 1e-5 ? sat(a / (a + b)) : 0.0) * away;
                at += sh * t; h = trackHeight(at) * away; tilt = vec2(trackHeight(at + vec3(0.03, 0.0, 0.0)) * away - h, trackHeight(at + vec3(0.0, 0.0, 0.03)) * away - h) / 0.03;
                vec3 L = lightDirW; float over = 0.0; if (L.y > 0.05) for (int n = 1; n <= 4; n++) { float z = float(n) * 0.038; over = max(over, trackHeight(at + vec3(L.x, 0.0, L.z) / max(L.y, 0.15) * z) * away - h - z); }
                sunk = 1.0 - smoothstep(0.0, 0.022, over); trod = sat(-h / TRACK_DEEP); q += sh.xz * t;
            }
        }
#endif
        if (ore || isNatural(id)) crustBend = bendAt(q);
        vec2 wr = (textureLod(noisetex, q * K(0.9), 0.0).ra - 0.5) * (crafted ? (id == ID_LOG || isMineral(id) ? 1.6 : 0.35) : 2.4);      // bends the pixel grid
        vec2 fq = (uv - sprite.xy) / sprite.zw;
        if (id == ID_SMOOTH) wr = vec2(0.0);
        if (crafted && ((isSlab(id) && id != ID_SMOOTH) || isMineral(id))) fq = mix(fq, sign(fq) * 1.5 - fq, step(0.75, abs(fq)));       // no bevelled frame
        fq = crafted || ore ? fq * 0.5 + 0.5 : q;
        if (isDrawn(id)) { if (id != ID_GLAZED && id != ID_CARVED && id != ID_MARBLE_CUT && id != ID_COPPER && id != 104) fq += wr * (id == ID_GOURD || id == ID_LANTERN || id == ID_HAY || id == ID_BONE || id == ID_EMBOSS ? 1.0 : 4.0) / max(sh * 2.0 * vec2(textureSize(gtexture, 0)), vec2(1.0)); wr = vec2(0.0); }
        vec3 lt = toLinear(tn), mean = toLinear(textureLod(gtexture, sm, spriteLod(sh)).rgb), m = mean, tx; float cav = 1.0, sunIn = 1.0;
        bool ends = crafted && (((bid == ID_LOG || bid == ID_STRIPPED || bid == ID_BONE || bid == ID_HAY) && top) || ((bid == ID_LOG_X || bid == ID_STRIPPED + 1 || bid == ID_BONE + 1 || bid == ID_HAY + 1) && abs(gN.x) > 0.5) || ((bid == ID_LOG_Z || bid == ID_STRIPPED + 2 || bid == ID_BONE + 2 || bid == ID_HAY + 2) && abs(gN.z) > 0.5));
        vec3 host = oreHost.rgb, e = normalize(eyeOffset() - scenePos);
        bool rimmed = ore && oreHost.w > 0.5;
#ifdef PARALLAX
        float full = reliefDepth(id) * (1.0 - TROD), close = 1.0 - smoothstep(10.0, 18.0, length(scenePos));
        if (solidGround && full > 0.001 && px < 0.30 && !(id == ID_GRASS && top)) {
            vec2 qx = dFdx(q), qy = dFdy(q), fx = dFdx(fq), fy = dFdy(fq), sc = crafted || ore ? (qx * fx + qy * fy) / max(qx * qx + qy * qy, vec2(1e-12)) : vec2(1.0);
            vec3 L = lightDirW; mat3 F = mat3(mT, mB, gN);
            vec2 fw = fq + (crafted ? wr * 0.5 / max(sh * 2.0 * vec2(textureSize(gtexture, 0)), vec2(1.0)) : vec2(0.0)); vec4 rect = vec4(sm, sh), mh = ore ? oreHost : vec4(textureLod(gtexture, sm, spriteLod(sh)).rgb, 0.0); vec3 Lf = L * F;
            vec2 o = reliefShift(id, crafted ? ends : top, q, fw, sc, rect, mh, e * F, Lf, full, close, 1.0 - smoothstep(0.06, 0.16, px), ditherT(gl_FragCoord.xy), px, cav, sunIn); q += o; fq += o * sc;
            cav = mix(1.0, cav, sat(full / 0.03));
        }
#endif
        if (isPart(bid) && crafted) fq = clamp(fq, vec2(0.0), vec2(0.9999));
        vec2 fr = fq;
        if (rimmed) { fq = clamp(fq + wr * 0.5 / max(sh * 2.0 * vec2(textureSize(gtexture, 0)), vec2(1.0)), 1.5 * RIM, 1.0 - 1.5 * RIM); wr = vec2(0.0); }      // stay off the outline
        tx = smoothSprite(sm, sh, fq, wr, px, !crafted ? 0.5 : id == ID_WOOD || id == ID_SMOOTH ? 0.22 : id == ID_GLAZED || id == ID_CARVED || id == ID_MARBLE_CUT || id == ID_COPPER ? 0.14 : 0.36);
        float edge1 = 0.0;
        if (id == ID_SMOOTH) {          // one clean band in the mean colour of the sprite's border: its uneven pixels looked like a chain once they had depth
            vec2 qx = dFdx(q), qy = dFdy(q), fx = dFdx(fq), fy = dFdy(fq), sc = max(abs(qx * fx + qy * fy) / max(qx * qx + qy * qy, vec2(1e-12)), vec2(1e-3)), d = (0.5 - abs(fq - 0.5)) / sc, as = vec2(textureSize(gtexture, 0)), in1 = min(sc * 1.6 / 16.0, vec2(0.45));
            float w = max(px * 0.6, 0.003); edge1 = 1.0 - smoothstep(1.0 / 16.0 - w, 1.0 / 16.0 + w, min(d.x, d.y));
            vec3 band = vec3(0.0); for (int i = 0; i < 4; i++) band += toLinear(textureLod(gtexture, sm + sh * vec2(-1.0 + sc.x / 16.0, float(i) * 0.4 - 0.6), 0.0).rgb) * 0.25;
            tx = mix(smoothSprite(sm, sh, clamp(fq, in1, 1.0 - in1), vec2(0.0), px, 0.36), band, edge1);
        }
        if (crafted) craftedMaterial(id, tx, mean, vec4(sm, sh), q, fq, ends || (id == ID_SANDSTONE && top), px, m, hgt, smoothness);
        else if (!ore) terrainMaterial(id, tx, mean, q, top && gN.y > 0.0, px, m, hgt, smoothness);
#ifdef EDGE_BLEND
        if (wash.a > 0.0) { m = mix(m, wash.rgb * clamp(luma(m) / max(luma(mean), 0.02), 0.45, 1.5), wash.a); smoothness *= 1.0 - 0.4 * wash.a; }
#endif
        if (isSlab(id) && id != ID_SMOOTH && isPart(bid)) {         // worn edges: steps stay readable
            vec2 b = (0.5 - abs(fq - 0.5)) * sh * 2.0 * vec2(textureSize(gtexture, 0)) / 16.0;         // blocks to the nearest edge
            float e = min(b.x, b.y), line = smoothstep(max(0.030, px * 2.5), 0.0, e) * (1.0 - smoothstep(0.05, 0.20, px));
            m *= 1.0 + 0.22 * smoothstep(0.35, 0.8, line) - 0.30 * smoothstep(0.35, 0.0, abs(line - 0.3)); hgt -= line * 0.010; smoothness -= 0.20 * line;
        }
        hgt -= edge1 * 0.006; smoothness -= edge1 * 0.20;
        if (!isSlab(id)) f0 = id == ID_GLAZED || id == ID_CARVED || id == ID_MARBLE_CUT ? 0.07 : 0.035;
#ifdef WORN_METAL
        if (id == ID_COPPER) f0 = wornF0;
#endif
        vec3 oreN = vec3(0.0);
        if (ore) {
            vec2 n = max(sh * 2.0 * vec2(textureSize(gtexture, 0)), vec2(1.0)); vec3 gem; float om = oreMask(vec4(sm, sh), fq + wr * 0.25 / n, oreHost, gem);
            gem = mix(om > 0.01 ? toLinear(gem) : tx, tx, smoothstep(0.7, 1.4, px * n.x)); if (id <= 133) gem = gemColour(gem);
            vec3 rock = oreMaterial(id, gem, toLinear(host), om, q, px, m, hgt, smoothness, f0, emission);
#ifdef MATERIALS
            float near1 = 1.0 - smoothstep(24.0, 80.0, length(scenePos));
            if ((id <= 133 || id == 139) && om > 0.45 && near1 > 0.0) {      // clear crystal: facets inside, the tinted rock at its back
                vec3 r = refract(-e, gN, 0.60), cr = gem, cn = gN; float cs = 0.9;
                crystalMaterial(gem / max(max(gem.r, max(gem.g, gem.b)), 0.05) * max(luma(gem), 0.30), wp, vec3(3.2), gN, e, r, lightDirW, near1, 0.34, cr, cn, cs);
                vec2 bq = q + vec2(dot(r, mT), dot(r, mB)) / max(-dot(r, gN), 0.4) * 0.16;
                vec3 hue = gem / max(max(gem.r, max(gem.g, gem.b)), 0.05), back = toLinear(host) * (0.35 + 1.1 * textureLod(noisetex, bq * K(1.0 / 1.9), 0.0).r) * (0.25 + hue * 1.2);
                float in1 = smoothstep(0.45, 0.62, om) * near1; m = mix(m, back * 0.95 + cr * (id == 130 ? 0.70 : 0.45), in1 * 0.92);
                oreN = (cn - gN) * in1; smoothness = mix(smoothness, 0.94, in1); emission *= mix(1.0, 0.55 + 1.6 * luma(cr) / max(luma(gem), 0.15), in1);
            }
#endif
        }
        if (rimmed) {       // the outline of the pack: a raised band in its own colours
            vec2 d = 0.5 - abs(fr - 0.5); float w = max(px * 0.6, 0.002), rim = 1.0 - smoothstep(RIM - w, RIM + w, min(d.x, d.y));
            vec2 as = vec2(textureSize(gtexture, 0)), el = clamp(fr, 0.002, 0.998);
            vec2 near = vec2(d.x < d.y ? (el.x < 0.5 ? 0.5 * RIM : 1.0 - 0.5 * RIM) : el.x, d.x < d.y ? el.y : (el.y < 0.5 ? 0.5 * RIM : 1.0 - 0.5 * RIM));
            vec3 rc = toLinear(texelFetch(gtexture, ivec2(floor((sm + (near * 2.0 - 1.0) * sh) * as)), 0).rgb);
            m = mix(m, rc, rim); hgt = mix(hgt, 0.045, rim); smoothness = mix(smoothness, 0.55, rim); f0 = rim > 0.5 ? 0.04 : f0; oreN *= 1.0 - rim;
#ifdef ORE_GLOW
            emission = mix(emission, 0.07, rim);
#else
            emission *= 1.0 - rim;
#endif
        }
        if (isGlowing(id)) { float a0 = 0.0, b0 = 0.0, c0 = 0.0; emission = 0.0; builtinMaterial(bid, toSrgb(mix(tx, m, id == 106 ? 1.0 : 0.5)), a0, b0, emission, c0); }       // follows the new surface
        float white = 0.0;
        if (soft && isGround(id) && lm.y > 0.80) {          // snow settles on natural ground under the open sky, in patches at first
            float sn = snowAmount() * outdoors * smoothstep(0.80, 0.95, lm.y);
            if (sn > 0.0) { vec4 M1 = nz(q * K(1.0 / 2.6), 0.385), F1 = nz(q * K(1.4), 1.4); white = smoothstep(0.0, 0.16, sn * 1.35 - M1.r * 0.8 - F1.r * 0.25); m = mix(m, snowCol * (0.92 + 0.10 * M1.a), white); hgt = mix(hgt, M1.r * 0.050 + F1.r * 0.006, white); smoothness = mix(smoothness, 0.30, white); lt = mix(lt, vec3(min(max(lt.r, max(lt.g, lt.b)) / 0.50, 1.0)), white); emission *= 1.0 - white; }
        }
#ifdef PRINTS
        if (trod > 0.0) {           // trodden: stones pressed into the fine stuff between them, ripples wiped out
            float c = smoothstep(0.10, 0.55, trod); vec4 F1 = nz(q * K(2.6), 2.6), F2 = nz(q * K(6.3), 6.3); float grit = F1.r * 0.35 + F2.a * 0.40 + F2.r * 0.25;
            if (id == ID_GRAVEL) { m = mix(m, mix(mean * (0.20 + 1.10 * grit) * vec3(1.03, 1.0, 0.95), m, white), c * 0.92); hgt = mix(hgt, grit * 0.022, c); } else { m *= 1.0 - 0.10 * c; hgt = mix(hgt, hgt * 0.35 + grit * 0.010, c); }
            ao *= 1.0 - 0.32 * trod;
        }
        m *= mix(0.42, 1.0, sunk);
#endif
        if (fringe) { float sn = snowAmount() * outdoors * smoothstep(0.80, 0.95, lm.y); m = mix(m, snowCol, sn); lt = mix(lt, vec3(1.0), sn); }
        if (id == 102) emission = 0.16 * smoothstep(0.10, 0.45, tx.r);       // glow without the pixels of the sprite
        ao *= mix(0.38, 1.0, cav); m *= mix(0.52, 1.0, sunIn);
        alb = m * lt; sss = id == ID_SNOW ? 0.45 : (id == ID_GRASS && top) || id == ID_MOSS || id == ID_WOOL ? 0.18 : 0.0;
        // bump from screen-space derivatives of the height
        vec3 sx = dFdx(scenePos), sy = dFdy(scenePos), r1 = cross(sy, gN), r2 = cross(gN, sx);
        float det = dot(sx, r1);
        float lim = 0.65 * px;        // steep steps are drawn by the relief, their slope only sparkles
        vec3 g = sign(det) * (clamp(dFdx(hgt), -lim, lim) * r1 + clamp(dFdy(hgt), -lim, lim) * r2);
        vec3 bn = normalize(abs(det) * gN - g * SURFACE_BUMP * mix(1.0, 0.65, smoothstep(0.010, 0.050, px)));         // slopes average out with distance
        N = !solidGround ? gN : dot(bn, gN) > 0.2 ? bn : normalize(bn + gN);
        N = normalize(N + oreN);
#ifdef PRINTS
        N = normalize(N - vec3(tilt.x, 0.0, tilt.y));
#endif
        seamless = true;
#ifdef COMBED
        if (id == ID_GRASS && soft && isTinted(tn)) meadowGround(q, mean * lt, white, alb, N, smoothness, f0, ao);
        }
#elif defined BLADES
        if (id == ID_GRASS && top && isTinted(tn)) alb *= mix(vec3(0.46, 0.36, 0.30), vec3(1.0), max(white, 0.0) + (1.0 - white) * smoothstep(0.30, 0.95, length(scenePos) / GRASS_DISTANCE));       // shaded by the blades
#endif
    }
#endif
#if defined GB_TERRAIN && defined CROWNS
    if (crown > 0.0) { smoothness = mix(smoothness, 0.08, crown); f0 = mix(f0, 0.010, crown); ao *= mix(1.0, 0.6, crown); sss *= 1.0 - 0.7 * crown; }
#elif defined GB_TERRAIN && defined REALISTIC_MATERIALS && !defined SOLID_PASS && defined MAT_LEAVES
    if (leaf.hit) {
        N = normalize(gN + (lT * leaf.n.x + lB * leaf.n.y) * leafy * min(SURFACE_BUMP, 1.5));
        smoothness = mix(smoothness, 0.14 + 0.08 * leaf.tone, leafy); f0 = mix(f0, 0.016, leafy); ao *= mix(1.0, 0.70, leaf.deep * leafy);
    }
#endif
#ifdef GB_TERRAIN
    // relief derived from the texture itself, so reflections break up along the texels
    if (SURFACE_BUMP > 0.0 && (!seamless || isMetal(bid)) && N == gN && !isPlant(bid) && !isLeaves(bid) && bid != ID_ICE && bid != 105) {
        vec2 as = vec2(textureSize(gtexture, 0)), tp = tuv * as;
        float vis = 1.0 - smoothstep(0.25, 1.1, length(fwidth(uv * as)));
        if (vis > 0.0) {
            vec2 cuv = (floor(tp) + 0.5) / as, e = 1.0 / as;
            vec2 g = vec2(texelHeight(cuv + vec2(e.x, 0.0), as) - texelHeight(cuv - vec2(e.x, 0.0), as),
                          texelHeight(cuv + vec2(0.0, e.y), as) - texelHeight(cuv - vec2(0.0, e.y), as));
            float k = mix(0.70, 0.045, smoothstep(0.35, 0.75, smoothness)) * SURFACE_BUMP * vis;
            vec3 T = normalize(tangent.xyz - gN * dot(gN, tangent.xyz)), B = cross(T, gN) * sign(tangent.w);
            N = normalize(gN - (T * g.x + B * g.y) * k);
        }
    }
    float coat = snowAmount() * outdoors * smoothstep(0.80, 0.95, lm.y);
    if (isLeaves(bid)) alb = mix(alb, snowCol, coat * (gN.y > 0.5 ? 0.85 : 0.18));
    else if (isPlant(bid) && coat > 0.0 && sprite.w > 0.0) {          // faded by the cold, with a little snow on every edge that faces up
        vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(sprite.zw * as * 2.0 + 0.5), 1.0), o = (sprite.xy - sprite.zw) * as, t = (uv * as - o) / n * 16.0; float soft = smoothstep(0.5, 0.12, length(fwidth(t)));
        float up = t.y < 1.0 ? bid == ID_PLANT_LOW ? 1.0 : 0.0 : texelFetch(gtexture, ivec2(o + (vec2(floor(t.x), floor(t.y) - 1.0) + 0.5) * n / 16.0), 0).a, w = textureLod(noisetex, vec2(t.x * 0.045 + floor(t.y) * 0.37, floor(t.y) * 0.21), 0.0).r;
        float cap = up < 0.1 ? mix(0.42, smoothstep(0.10, -0.10, fract(t.y) - 0.18 - 0.55 * w), soft) : 0.0;
        alb = mix(alb, luma(alb) * vec3(1.05, 0.98, 0.86), 0.32 * coat) * mix(1.0, 0.86, coat); alb = mix(alb, snowCol, coat * cap * 0.92);
    }
#ifdef RAIN_PUDDLES          // in all worlds, though it only rains in one: this is by far the largest shader of the pack, and the driver needs seconds for it. As long as every world has the very same text, that happens once and not again behind each portal
    float wet = wetness * outdoors * smoothstep(0.86, 0.97, lm.y) * (1.0 - snowyBiome) * (1.0 - snowAmount());
    if (wet > 0.01 && !isLeaves(bid) && !isPlant(bid)) {
        vec3 wp = scenePos + cameraPosition;
        float n = textureLod(noisetex, wp.xz / 46.0, 0.0).r * 0.7 + textureLod(noisetex, wp.xz / 13.0, 0.0).a * 0.3;
        float pud = smoothstep(0.50, 0.62 + 0.22 * (1.0 - outdoors), n + wet * 0.12 - 0.04 - 0.12 * (1.0 - outdoors)) * smoothstep(0.85, 0.99, gN.y) * wet;
        alb *= mix(1.0, 0.62, wet * 0.8);
        // reflections begin at 0.42: towards the inside of a roof the shine takes the whole way down to there, and not only its first quarter
        float shine = wet / max(outdoors, 1e-3) * (0.50 + 0.12 * luma(c.rgb)); shine = min(shine, mix(0.41, shine, outdoors)) * smoothstep(0.0, 0.12, outdoors);
        smoothness = mix(max(smoothness, shine), 0.97, pud);
        f0 = f0 < 0.9 ? mix(f0, 0.028, pud) : f0;
        vec3 rip = rainRipple(wp.xz) * rainStrength * 0.10 * smoothstep(40.0, 8.0, length(scenePos));
        N = normalize(mix(N, gN, 0.65 * wet * smoothstep(0.5, 0.9, gN.y)));     // water settles in the grooves first
        N = normalize(mix(N, gN + rip, smoothstep(0.0, 0.35, pud)));
    }
#endif
#endif
#ifdef GB_BLOCK
    if (bid == ID_END_PORTAL) {
#ifdef GATE
        vec3 through = normalize(scenePos - eyeOffset()); alb = vec3(0.0); smoothness = f0 = 0.0;
        outEmit.rgb = gateWindow(through);
#ifdef DIM_END
        if (gN.y > 0.5) { vec3 v = sceneToVoxel(scenePos); outEmit.rgb = mix(outEmit.rgb, portalStars(through) * 1.5, gateSkin(v, v.xz - vec2(VOXEL_DIM.xz) * 0.5 + floor(cameraPosition.xz))); }
#endif
#else
        alb = vec3(0.0);
        outEmit.rgb = portalStars(normalize(scenePos - eyeOffset())) * 6.0; smoothness = 0.9;
#endif
        emission = 0.0;
    }
#endif
    // keep shading normals facing the viewer so grazing speculars do not go black
    vec3 V = normalize(eyeOffset() - scenePos);
    float nv = dot(N, V);
    if (nv < 0.02 && !isPlant(bid)) N = normalize(N + V * (0.02 - nv));

    DISSOLVE
    writeSurface(alb, N, gN, smoothness, f0, emission, sss, ao);
}
#endif
