// Terrain geometry stage: hands every triangle on in packed form and adds cards to some of them: grass, leaves and branches, the small
// things of a season, campfires, dripstone, crystals on ore. Each kind only fills in a card; a single loop in main() sends them out.
// Every further place that emits vertices would slow down the whole terrain, used or not.
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/terrainpack.glsl"
#include "/lib/season.glsl"
#include "/lib/crystal.glsl"
layout(triangles) in;
#if defined BLADES || defined SPRIGS || defined SPIKES
#define PLANTED
#define CARDS GRASS_DENSITY
// 3 + 3 * cards, at most 1024 components / 20. Every terrain triangle pays for the room reserved here: up to 27 it is cheap
#if GRASS_DENSITY <= 5 && !defined COMBED
layout(triangle_strip, max_vertices = 24) out;
#elif GRASS_DENSITY <= 8 || defined COMBED
layout(triangle_strip, max_vertices = 27) out;
#elif GRASS_DENSITY <= 12
layout(triangle_strip, max_vertices = 39) out;
#else
layout(triangle_strip, max_vertices = 51) out;
#endif
#elif defined REALISTIC_MATERIALS
layout(triangle_strip, max_vertices = 24) out;
#else
layout(triangle_strip, max_vertices = 3) out;
#endif
in vec2 v_uv[];
in vec2 v_lm[];
in vec4 v_tint[];
in vec3 v_nrm[];
in vec3 v_scenePos[];
flat in int v_bid[];
flat in vec4 v_sprite[];
in vec4 v_tangent[];
flat in vec4 v_oreHost[];
#ifdef COMBED
in vec4 v_comb[];          // see terrain_ts.glsl
flat in vec4 v_host[];
#endif
out vec4 g0;
out vec4 g1;
out vec2 g2;
flat out uvec4 g3;
flat out uvec2 g4;
#ifdef REALISTIC_MATERIALS
uniform sampler2D gtexture;
uniform sampler2D noisetex;
#ifdef PLANTED
uniform usampler3D voxelSampler;
#include "/lib/voxel.glsl"
#include "/lib/interact.glsl"
#endif
// ---- the card to send out next
#define ROUND 0             // triangle around a circle, uv -1..1
#define STICK 1             // upright card along Y, uv x -1..1, y 0..1
#define TWIG 2              // card along X, uv x -1..1, y -0.5..0.5
#define PLATE 3             // rectangle, uv -k..k
#define TUBE 5              // the side of a round log that faces the camera, 180 degrees of it in four flat strips. uv x -1..1, y 0..1
#define TUFT 4              // triangle around a card of grass, uv 0..1, Y up
#define HEX 6               // one part of a crystal: 0..2 a side and the face of the point above it, 3 the three faces of the point behind
#define SPIRE 8             // a part of a tapering body, 0.. rows from below
#define ROOM 7              // rectangle in front of a crystal that the fragment shader looks up
#define REED 9              // a single blade: a ribbon along a curve. uv x -1..1, y 0..1
int cId, cShape; vec3 cP, cX, cY, cN, cT, cData, cCol; bool cBack; float cK, cMode;
#ifdef COMBED
uvec3 cReed; int cRows;
#endif
Crystal cGem; int cSide, cPart;
// card that turns around its own axis towards the camera: what a round or many-sided stick looks like from here
void stick(vec3 p, vec3 ax, float wide, int id, vec3 col, vec3 data) {
    cP = p; cY = ax; cX = normalize(cross(ax, -p) + 1e-9) * wide; cN = normalize(cross(cX, ax)); if (dot(cN, p) > 0.0) { cX = -cX; cN = -cN; }
    cShape = STICK; cId = id; cCol = col; cData = data; cT = normalize(ax);
}
// round card with a fixed place in the world, drawn from whichever side is seen
void leafCard(vec3 p, vec3 f, vec3 s, float size, vec3 col, vec3 data, vec3 shade) {
    vec3 u = cross(f, s); cBack = dot(f, p) > 0.0; if (cBack) f = -f;
    cP = p; cX = s * size; cY = u * size; cN = shade == vec3(0.0) ? f : normalize(shade * 0.75 + f * 0.65); cT = s; cShape = ROUND; cId = ID_SPRIG; cCol = col; cData = data;
}
vec3 fallColour(float k) { return k < 0.45 ? mix(vec3(0.80, 0.56, 0.12), vec3(0.80, 0.37, 0.09), k / 0.45) : mix(vec3(0.80, 0.37, 0.09), vec3(0.58, 0.15, 0.08), (k - 0.45) / 0.55); }
vec3 A, B, C, N0, Nc, mid, base, own, cell; float dist, half1;
#ifdef PLANTED
int voxelAt(ivec3 v) { return any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, VOXEL_DIM)) ? 0 : int(texelFetch(voxelSampler, v, 0).r); }
#ifdef CROWNS
#ifdef VOXEL_REFLECTIONS
uniform sampler3D spriteSide;           // the middle of the sprite every block shows: tells one kind of leaves from the other
bool sameLeaves(ivec3 v) { if (voxelAt(v) != ID_LEAVES) return false; vec2 d = abs(texelFetch(spriteSide, v, 0).xy - v_sprite[0].xy); return max(d.x, d.y) < 0.001; }
#else
bool sameLeaves(ivec3 v) { return voxelAt(v) == ID_LEAVES; }
#endif
// Corner of a leaf block, moved to where the crown would end if it were round: inwards where few leaves of its kind are around it, a little
// outwards in a notch. It only depends on the place, so the sides of all blocks still meet. n: from the leaves outwards
vec3 roundCrown(vec3 p, inout vec3 n) {
    vec3 v = p + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 c = ivec3(floor(v + 0.5)); if (any(lessThan(c, ivec3(3))) || any(greaterThan(c, VOXEL_DIM - 3))) return p;
    float sum = 0.0, all1 = 0.0; vec3 g = vec3(0.0);
    for (int i = 0; i < 32; i++) {          // the eight blocks that meet here, and one more behind each of them along every axis
        ivec3 e = ivec3(i & 1, i >> 1 & 1, i >> 2 & 1), k = e - 1; int ax = i >> 3; if (ax > 0) k[ax - 1] += e[ax - 1] * 2 - 1;
        vec3 o = vec3(k) + 0.5; float w = ax > 0 ? 0.55 : 1.0; all1 += w; if (sameLeaves(c + k)) { sum += w; g += o * w; } }
    float l = length(g); if (l < 1e-3) return p;
    g /= l; n -= g; return p + g * clamp((0.5 - sum / all1) * 1.55, -0.15, 0.60) * (1.0 - smoothstep(LEAF_DISTANCE * 0.85, LEAF_DISTANCE * 1.1, length(p)));
}
#endif
bool isTrunk(int id) { return id >= ID_LOG && id <= ID_LOG_Z; }
vec3 limbNode(vec3 side) { return 0.5 + (hash33(side + 13.0) - 0.5) * 0.56; }
// One of the sides that look at the camera builds the bough of its block: the first that has no solid neighbour
bool limbSide(ivec3 c, vec3 o, vec3 n) {
    for (int i = 0; i < 6; i++) {
        vec3 d = vec3(i == 0 ? 1.0 : i == 1 ? -1.0 : 0.0, i == 2 ? 1.0 : i == 3 ? -1.0 : 0.0, i == 4 ? 1.0 : i == 5 ? -1.0 : 0.0).yxz; if (dot(d, o + 0.5 + d * 0.5) >= 0.0) continue;
        if (dot(d, n) > 0.5) return true;
        int id = voxelAt(c + ivec3(d)); if (id == 0 || id == ID_LEAVES || id == ID_PARTIAL) return false;
    }
    return false;
}
#endif
#ifdef CROWNS
// ---- leaf blocks: a bough, a twig, something that falls, then the sprigs
float amt, hollow, far1, fade, drop; bool inner; int kind, leafy; vec3 avg; vec4 sw;
int leafSetup() {
    if (dist > LEAF_DISTANCE) return 0;
    base = fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; int up = voxelAt(ivec3(floor(mid + N0 * 0.4 + base))); amt = v_oreHost[0].r; float near = mix(CROWN_NEAR, LEAF_DISTANCE * 0.95, smoothstep(0.35, 0.85, 1.0 - amt));          // the less leaves, the farther one sees the branches
    inner = up == ID_LEAVES && sameLeaves(ivec3(floor(mid + N0 * 0.4 + base)));           // side towards the next leaf block: only close by, where one can look into the crown
    if (inner ? dist > near * (amt < 0.5 ? 1.0 : 0.6) : up != 0 && up != ID_LEAVES && up != ID_PARTIAL && up < ID_EMISSIVE) return 0;
    own = floor(mid - N0 * 0.4 + base); vec3 d = mid - N0 * 0.4 + base - own - 0.5; cell = mod(own + floor(cameraPosition), 128.0) + N0 * vec3(0.21, 0.37, 0.43); half1 = step(0.0, dot(d - N0 * dot(N0, d), vec3(1.0, 0.41, 0.17))); cell += half1 * 0.17;
    far1 = smoothstep(0.20, 0.80, dist / LEAF_DISTANCE); fade = 1.0 - smoothstep(0.78, 1.0, dist / LEAF_DISTANCE); hollow = 1.0 - smoothstep(near * 0.7, near, dist); sw = seasonWeights();
    kind = v_bid[0] == ID_NEEDLES ? 1 : v_bid[0] == ID_BLOSSOM && sw.x > 0.5 ? 2 : 0; float full = inner ? 2.0 : mix(float(min(CARDS, 8)), 3.0, far1); int m = int(full * amt + (amt > 0.97 ? 0.5 : hash12(cell.xz + cell.y * 1.7))); leafy = m; if (kind != 1) m = max(m, int(min(full, 4.0) * smoothstep(0.60, 0.15, amt) + 0.5));          // a bare crown is a haze of thin twigs
    if (dot(N0, mid) > 0.35 * dist) m = 0;         // seen from behind leaves only hide themselves
    vec2 as = vec2(textureSize(gtexture, 0)); vec4 sum = vec4(0.0); for (int i = 0; i < 8; i++) { vec4 t = texelFetch(gtexture, ivec2(floor((v_sprite[0].xy + (vec2(float(i) + 0.5, float(i * 5 & 7) + 0.5) / 4.0 - 1.0) * v_sprite[0].zw) * as)), 0); sum += vec4(t.rgb, 1.0) * step(0.1, t.a); }
    avg = sum.rgb / max(sum.a, 1.0); return 3 + min(m, half1 < 0.5 && hollow > 0.0 ? 5 : 7);
}
// Boughs: every leaf block is joined to the neighbour that is nearest to the trunk. All of them together grow into a tree without any loop.
// One side per block builds it, so nothing comes and goes when one walks around: its first half the bough and a twig, its second half another twig
float boughSize(float d) { return 0.006 + 0.11 / (1.0 + 1.3 * d * d); }
bool bough(int j) {
    vec3 o = own - base, side = mod(own + floor(cameraPosition), 128.0), node = o + limbNode(side); ivec3 c = ivec3(own); if (!limbSide(c, o, N0)) return false;
    vec3 best = vec3(0.0), st = vec3(0.0); float len = 1e3;
    for (int i = 0; i < 486; i++) { vec3 k = vec3(i % 9 - 4, 1 - i / 81, i / 9 % 9 - 4); float l = length(k * vec3(1.0, 0.75, 1.0)); if (l < len && isTrunk(voxelAt(c + ivec3(k)))) { len = l; best = k; } }
    if (len > 100.0) return false;
    float d = length(best), near = d - 0.01; bool trunk = false, tip = true;
    for (int i = 0; i < 27; i++) { vec3 k = vec3(i % 3 - 1, i / 9 - 1, i / 3 % 3 - 1); float l = length(best - k); if (l > d + 0.60 && tip && voxelAt(c + ivec3(k)) == ID_LEAVES) tip = false; if (l < near) { int id = voxelAt(c + ivec3(k)); if (id == ID_LEAVES || isTrunk(id)) { near = l; st = k; trunk = isTrunk(id); } } }
    if (st == vec3(0.0)) return false;
    if (tip) node = mix(node, o + 0.5 + st * 0.5, 0.45);           // the crown is round: its outermost blocks are not filled to the corner
    vec3 h = hash33(side + half1 * 31.0 + 5.0) - 0.5, dn = best / d;
    if (j == 0 && half1 < 0.5) {
        vec3 to = o + st + (trunk ? vec3(0.5) : limbNode(mod(side + st, 128.0))), ax = (node - to) * 0.5, bend = h - dn * dot(h, dn); bend = (bend + vec3(0.0, -0.12, 0.0)) * length(ax) * 0.42;
        float r0 = boughSize(trunk ? 0.7 : near), wide = r0 * 1.12 + 0.01 + length(bend);
        stick((node + to) * 0.5, ax * 1.02, wide * hollow, ID_SPRIG, vec3(0.0), vec3((tip ? 0.007 : boughSize(d)) * 4.0, r0 * 4.0, 9.0 / 16.0)); cCol = vec3(dot(bend, normalize(cX)), wide, 0.0); return true;
    }
    vec3 ax = normalize(vec3(0.0, 0.40, 0.0) - dn * 0.75 + h * 1.9) * (0.30 + 0.14 * fract(h.x * 7.0)) * mix(1.0, tip ? 0.45 : 0.65, amt); float l = length(ax);
    cP = node + ax * 0.96; cX = ax; cY = normalize(cross(ax, -cP) + 1e-9) * l * 0.62 * hollow; cN = normalize(cross(ax, cY)); if (dot(cN, cP) > 0.0) { cY = -cY; cN = -cN; } cT = ax / l;
    cShape = TWIG; cId = ID_SPRIG; cCol = v_tint[0].rgb; cData = vec3(fract(dot(h, vec3(3.1, 7.7, 5.3))), 0.75, 3.0 / 16.0); return true;
}
bool leafItem(int j) {
    float t = frameTimeCounter;
    if (j < 2) return hollow > 0.0 && dot(N0, mid) < 0.0 && (j == 0 || half1 < 0.5) && bough(j);
    if (j == 2) {           // what falls from the tree: petals in spring, leaves in autumn. It sails down, lies for a while, and starts again
        if (N0.y > -0.5 || half1 < 0.5 || inner || dist > 28.0) return false;
        vec3 g = hash33(cell * 1.3 + 41.0); bool petal = v_bid[0] == ID_BLOSSOM && sw.x > 0.5; if (!petal && (v_bid[0] == ID_NEEDLES || g.x > sw.z * (amt < 0.97 ? 0.8 : 0.0))) return false;
        ivec3 v = ivec3(floor(mid + N0 * 0.4 + base)); drop = 10.0; for (int i = 1; i < 11; i++) { int id = voxelAt(v - ivec3(0, i - 1, 0)); if (id != 0 && id != ID_PARTIAL && id != ID_LEAVES) { drop = float(i) - 1.0; break; } }
        float f = fract(t / (7.0 + 5.0 * g.y) + g.z), fall = f * 13.0; bool lies = fall > drop; fall = min(fall, drop - 0.02);
        vec3 p = mid + vec3(sin(fall * 1.5 + g.x * 20.0) * 0.45 + fall * 0.10, -fall, cos(fall * 1.2 + g.y * 20.0) * 0.40 + fall * 0.06), f1 = lies ? normalize(vec3(g.x - 0.5, 4.0, g.y - 0.5)) : normalize(vec3(sin(t * 2.6 + g.x * 30.0), 0.8 + cos(t * 1.9 + g.y * 30.0), cos(t * 2.3 + g.z * 30.0)));
        leafCard(p, f1, normalize(cross(f1, vec3(g.z, 0.3, 0.7))), (petal ? 0.055 : 0.095) * (0.8 + 0.5 * g.y) * smoothstep(0.0, 0.04, f) * smoothstep(1.0, 0.94, f), petal ? vec3(0.96, 0.72, 0.80) : v_tint[0].rgb * 0.62, vec3(g.z, 1.0, (petal ? 7.0 : 5.0) / 16.0), vec3(0.0)); return true;
    }
    float i = float(j - 3), m = max(float(min(CARDS, 8)), 1.0); vec3 h = hash33(cell * 1.7 + i * 3.0 + 5.0), k = hash33(cell.zxy * 1.3 + i * 5.0 + 71.0);
    vec2 e = fract(hash33(cell * 2.3 + 9.0).xy + i * vec2(0.7548777, 0.5698403)); if (e.x + e.y > 1.0) e = 1.0 - e;        // evenly spread: chance alone leaves bald spots
    float o = inner ? -0.9 * h.z : mix(0.02 + 0.26 * h.z, 0.28 - 1.0 * pow((i + h.z) / min(m, 6.0), 1.4), hollow), wind = (0.10 + 0.16 * rainStrength) * smoothstep(0.1, 0.8, v_lm[0].y); vec3 p = A + (B - A) * e.x + (C - A) * e.y + N0 * max(o, -0.75);        // close by they fill the block
    if (j - 3 >= leafy) {           // bare: a spray of twigs that grows out of the block
        vec3 ax = normalize(N0 * 0.75 + vec3(0.0, 0.45, 0.0) + (k - 0.5) * 1.7) * (0.34 + 0.22 * h.x) * mix(1.0, 1.25, far1) * fade; float l = length(ax); if (l < 0.03) return false;
        cP = p + ax * 0.70; cX = ax; cY = normalize(cross(ax, -cP) + 1e-9) * l; cN = normalize(cross(ax, cY)); if (dot(cN, cP) > 0.0) { cY = -cY; cN = -cN; } cT = ax / l;
        cShape = TWIG; cId = ID_SPRIG; cCol = v_tint[0].rgb; cData = vec3(k.z, 0.80, 10.0 / 16.0); return true;
    }
    float size = (kind == 1 ? 0.41 : 0.39) * (0.75 + 0.5 * k.x) * mix(1.0, 1.55, far1) * fade * smoothstep(0.30, 1.30, length(p)); if (size < 0.02) return false;          // nothing right in front of the eyes
    vec3 f = normalize(N0 * 0.55 + (k - 0.5) * 2.1 + vec3(sin(t * 1.9 + k.x * 40.0), cos(t * 1.4 + k.y * 40.0), sin(t * 1.6 + k.z * 40.0)) * wind);
    vec4 tx = texelFetch(gtexture, ivec2(floor((v_sprite[0].xy + (floor(k.yx * 8.0) + 0.5) / 4.0 * v_sprite[0].zw - v_sprite[0].zw) * vec2(textureSize(gtexture, 0)))), 0);
    leafCard(p, f, normalize(cross(abs(f.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), f)), size, mix(avg, tx.a < 0.1 ? avg : tx.rgb, 0.45) * v_tint[0].rgb, vec3(k.z, sat(o + 0.72), float(kind) / 16.0), Nc); return true;
}
#endif
#ifdef BLADES
#ifdef COMBED
#include "/program/meadow_gs.glsl"
#else
// ---- grass: the small things of a season first, then the cards of blades
int extra, what; float snow; vec2 wrap, gc; vec3 centre, seed3;
int grassSetup() {
    wrap = fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0); gc = mod(floor(centre.xz + wrap), 128.0); half1 = mid.x - centre.x + (mid.z - centre.z) * 0.37 > 0.0 ? 1.0 : 0.0;
    float f1 = smoothstep(0.25, 0.85, dist / GRASS_DISTANCE); int n = int(mix(float(CARDS), max(float(CARDS) * 0.34, 3.0), f1) + 0.5); extra = 0; what = 0; snow = snowAmount() * smoothstep(0.80, 0.95, v_lm[0].y); if (snow > 0.0) snow *= openSky(underRoof(centre, N0)); seed3 = hash33(vec3(gc, half1 * 3.0 + 9.0));
#ifdef SPRIGS
    vec4 w = seasonWeights() * seasonal;
    if (dist < 26.0) {
        if (w.z > 0.15) {          // fallen leaves below trees
            ivec3 v = ivec3(floor(centre + vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5)), s = ivec3(sign(seed3.x - 0.5), 0, sign(seed3.y - 0.5)); bool tree = false; for (int i = 2; i < 11 && !tree; i++) tree = voxelAt(v + s * (i & 1) + ivec3(0, i, 0)) == ID_LEAVES;
            if (tree) { what = 5; extra = w.z > 0.6 ? 3 : 2; }
        } else if (w.x > 0.4 && seed3.x < 0.13) { what = 6; extra = 1; }          // a flower
        else if (w.y > 0.4 && seed3.x < 0.070 && half1 > 0.5 && sunDirW.y < -0.04) { what = 8; extra = 1; }           // a firefly
    }
#endif
    return extra + min(n, (CARDS <= 5 ? 7 : CARDS) - extra);
}
// How the sward leans at a place: wind, and what walks through it. y: how far it is pressed down
vec3 sway(vec3 p, float tall, float ang, vec3 push) {
    float t = frameTimeCounter, gust = 0.5 + 0.5 * sin(dot(p.xz + wrap, vec2(0.30, 0.21)) - t * 1.5);
    vec2 w = (vec2(0.16, 0.10) * (0.3 + gust) + vec2(sin(t * 2.3 + ang), cos(t * 1.9 + ang * 1.7)) * 0.035) * (1.0 + 1.8 * rainStrength); return vec3(w.x * tall + push.x * 0.8, sat(-push.y * 1.8), w.y * tall + push.z * 0.8);
}
void grassItem(int j) {
    float t = frameTimeCounter;
#ifdef SPRIGS
    if (j < extra) {
        vec3 k = hash33(vec3(gc.yx + float(j) * 7.0, half1 * 5.0 + 23.0)), p = vec3(centre.x - 0.5 + k.x, min(A.y, min(B.y, C.y)), centre.z - 0.5 + k.y), f = normalize(vec3(k.z - 0.5, 1.4, k.x - 0.5)), col = vec3(1.0); float size = 0.16;
        if (what == 5) { p.y += 0.06 + 0.20 * k.z * GRASS_HEIGHT; col = fallColour(k.z); size = 0.095; }
        else if (what == 6) { size = 0.050 + 0.025 * seed3.y; float tall = GRASS_HEIGHT * (0.55 + 0.35 * k.z); vec3 sw1 = sway(p, tall, k.y * TAU, dist < 14.0 ? iaPush(p + vec3(0.0, 0.5, 0.0)) : vec3(0.0)); p.xz += sw1.xz; p.y += sqrt(max(tall * tall - min(dot(sw1.xz, sw1.xz), tall * tall * 0.85), 0.0)) * (1.0 - 0.55 * sw1.y); f = normalize(f + vec3(sw1.x, 0.0, sw1.z) * 1.6); col = k.y < 0.4 ? vec3(0.97, 0.96, 0.92) : k.y < 0.65 ? vec3(0.98, 0.84, 0.22) : k.y < 0.85 ? vec3(0.66, 0.52, 0.94) : vec3(0.95, 0.52, 0.66); }
        else { p += vec3(sin(t * 0.55 + k.x * 30.0) * 0.9 + sin(t * 1.3 + k.y * 20.0) * 0.25, 0.55 + 0.75 * k.z + 0.35 * sin(t * 0.8 + k.z * 25.0), cos(t * 0.47 + k.y * 30.0) * 0.9); f = normalize(-p); }
        leafCard(p, f, normalize(cross(f, vec3(k.x - 0.5, 0.1, k.y - 0.5) + 1e-3)), size * (0.8 + 0.4 * k.y), col, vec3(k.x, 1.0, float(what) / 16.0), vec3(0.0)); return;
    }
#endif
    float i = float(j - extra), f1 = smoothstep(0.25, 0.85, dist / GRASS_DISTANCE), fd = 1.0 - smoothstep(0.80, 1.0, dist / GRASS_DISTANCE); vec3 h = hash33(vec3(gc + 0.5, i * 2.0 + half1 + 3.0)), k = hash33(vec3(gc.yx + 11.5, i * 2.0 + half1 + 57.0));
    float r = sqrt(h.x), ang = k.y * TAU; vec3 p = A * (1.0 - r) + B * (r * (1.0 - h.y)) + C * (r * h.y);
    vec4 nz = textureLod(noisetex, (p.xz + wrap) / 16.0, 0.0); vec3 push = dist < 14.0 ? iaPush(p + vec3(0.0, 0.5, 0.0)) : vec3(0.0);
    float tall = GRASS_HEIGHT * (0.62 + 0.62 * k.x) * (0.70 + 0.60 * nz.r) * fd * (1.0 - 0.55 * sat(-push.y * 1.8)) * (1.0 - 0.45 * snow), wide = (0.17 + 1.1 / float(CARDS)) * mix(1.0, 1.8, f1);
    vec3 s = vec3(cos(ang), 0.0, sin(ang)), f = vec3(-s.z, 0.0, s.x); vec2 lean = f.xz * (0.20 + 0.65 * k.z) + (nz.ga - 0.5) * 0.9 + sway(p, 1.0, ang, vec3(0.0)).xz;
    vec3 tip = vec3(lean.x * tall, tall, lean.y * tall) + vec3(push.x, 0.0, push.z) * 0.8; tip *= tall * 1.35 / max(length(tip), 1e-3) * step(1e-4, tall);       // blades bend, they do not stretch
    if (dot(cross(s, tip), -p) < 0.0) s = -s;       // towards the camera: terrain is drawn with back faces culled
    cP = p - vec3(0.0, 0.02, 0.0); cX = s * wide; cY = tip + vec3(0.0, 0.01, 0.0); cN = normalize(cross(s, tip) + 1e-5); cT = s; cShape = TUFT; cId = ID_BLADE; cCol = v_tint[0].rgb; cData = vec3(h.z, f1, snow);
}
#endif
#endif
#if defined CAMP || defined SPIKES
// room for a crystal that grows from p. n: out of the wall it stands on, what is behind that is left out
void crystalRoom(vec3 p, vec3 ax, vec3 n, float kind, float light1) {
    vec3 m = p + ax * cGem.H * 0.5, v = normalize(m); float al = dot(ax, v), r = cGem.R * 1.16; vec3 y = ax - v * al; float l = length(y); y = l < 1e-3 ? crystalFrame(v)[0] : y / l;
    cP = m - v * (cGem.H * 0.5 * abs(al) + r * l); cX = cross(v, y) * r; cY = y * (cGem.H * 0.5 * l + r * abs(al)); cT = ax; cN = n; cCol = p; cData = vec3(kind, light1, 0.0); cShape = ROOM; cId = ID_SPIKE;
}
#endif
#ifdef BUILT
// ---- amethyst clusters and buds: eight triangles of two crossed sprites, each of them becomes a crystal and a tiny one at its foot.
// They stay where they are, whichever way they grow. The sprite tells how far: its highest row
vec3 clusterAxis, clusterRoot; int clusterNo; float clusterTall; vec2 clusterSeed;
int clusterSetup() {
    vec2 e1 = v_uv[1] - v_uv[0], e2 = v_uv[2] - v_uv[0]; float det = e1.x * e2.y - e1.y * e2.x; if (abs(det) < 1e-12) return 0;
    vec3 dn = ((C - A) * e1.x - (B - A) * e2.x) / det, up = -normalize(dn), lo = min(A, min(B, C)), hi = max(A, max(B, C)), c0 = (lo + hi) * 0.5, u = abs(up.y) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), w = cross(up, u);
    vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(v_sprite[0].zw * as * 2.0 + 0.5), 1.0); ivec2 o = ivec2(floor((v_sprite[0].xy - v_sprite[0].zw) * as + 0.5)); int top = 160;
    for (int i = 0; i < 128; i++) if (texelFetch(gtexture, o + ivec2((vec2((i & 7) * 2 + (i >> 3 & 1), i >> 3) + 0.5) * n / 16.0), 0).a > 0.1) { top = i; break; }
    if (top == 160) return 0;
    vec3 cl = mod(floor(c0 + fract(cameraPosition)) + floor(cameraPosition), 128.0); clusterSeed = vec2(cl.x + cl.y * 3.1, cl.z + cl.y * 1.7); clusterAxis = up; clusterTall = float(16 - (top >> 3)) / 16.0; clusterRoot = c0 - up * 0.5;
    clusterNo = (dot(N0, u) > 0.0 ? 1 : 0) + (dot(N0, w) > 0.0 ? 2 : 0) + (dot(mid - c0, up) > 0.0 ? 4 : 0); if (clusterNo >= int(3.5 + 5.0 * clusterTall)) return 0;
    return dist < 24.0 ? 5 : 4;
}
void clusterItem(int j) {
    float no = float(clusterNo), big = clusterTall, k = j < 4 ? 0.0 : 40.0, h1 = hash12(clusterSeed + no * 7.3 + k), h2 = hash12(clusterSeed * 1.7 + no * 3.9 + k + 11.0), h3 = hash12(clusterSeed * 1.3 + no * 5.1 + k + 23.0), turn = hash12(clusterSeed + 5.0) * TAU;
    int ring = clusterNo == 0 ? 0 : clusterNo < 4 ? 1 : 2; float an = turn + (ring == 1 ? no * TAU / 3.0 : no * TAU / 4.0 + 0.7) + (h1 - 0.5) * 0.7, lean = ring == 0 ? 0.10 * h2 : ring == 1 ? 0.27 + 0.18 * h2 : 0.62 + 0.26 * h2, off = ring == 0 ? 0.02 : ring == 1 ? 0.115 : 0.17;
    float H = big * (ring == 0 ? 0.96 : ring == 1 ? 0.66 + 0.20 * h3 : 0.44 + 0.18 * h3), R = (0.034 + 0.082 * big) * (ring == 0 ? 1.0 : ring == 1 ? 0.86 : 0.66) * (0.90 + 0.2 * h1);
    if (j == 4) { an += 0.8; lean = 0.50 + 0.5 * h2; off = 0.21 + 0.08 * h3; H = big * (0.14 + 0.14 * h3); R = 0.022 + 0.024 * big * h1; }
    vec3 a = crystalFrame(clusterAxis)[0], b = cross(a, clusterAxis), d = a * cos(an) + b * sin(an); off *= 0.45 + 0.55 * big; float fr = v_bid[0] == ID_FROST ? 1.0 / 3.0 : 2.0 / 3.0;
    cGem = Crystal(R, H, max(H - R * (1.25 + 0.9 * h2), H * 0.45), floor(fract(h1 * 7.0 + h3) * 255.0) / 256.0); vec3 ax = normalize(clusterAxis * cos(lean) + d * sin(lean)), p = clusterRoot + d * off;
    if (j == 4) { crystalRoom(p, ax, clusterAxis, fr, big * 0.25); return; }
    vec3 e = -p * crystalFrame(ax); cSide = int(floor(atan(e.z, e.x) / (TAU / 6.0) + 6.5)); cPart = j; cT = ax; cN = clusterAxis; cCol = p; cData = vec3(fr, big * 0.25, 0.0); cShape = HEX; cId = v_bid[0];
}
// where vertex i of a part lies on the crystal. The root reaches into the ground, however much it leans
vec3 crystalVertex(int i) {
    if (cPart == 3 ? i == 2 : i == 4) return crystalPoint(cGem);
    if (cPart == 3) { vec2 c = crystalCorner(cGem, cSide + (i < 2 ? 4 - i : 5 - i)); return vec3(c.x, cGem.cap, c.y); }
    vec2 c = crystalCorner(cGem, cSide + cPart + 5 - (i & 1)); return vec3(c.x, i < 2 ? -cGem.R * 1.3 : cGem.cap, c.y);
}
#endif
#ifdef CAMP
// ---- a campfire built anew: logs that lean against each other over a bed of ash, a ring of stones, flames. All of it has its place in the
// world, cards that face the camera only make room for what the fragment shader looks up. Eight triangles build one part each: with a fire
// those of its two crossed sprites, drawn from both sides. Without one the upper sides of the four logs of the model, or from far below,
// where the game leaves those out, their lower sides. The rest of the model is dropped
int part; float sd; vec3 hearth;
int fireSetup(bool dead) {
    vec3 lo = min(A, min(B, C)), hi = max(A, max(B, C)), c0 = (lo + hi) * 0.5, cl = floor(mid - N0 * 0.03 + fract(cameraPosition));
    if (dead) {
        bool under = cameraPosition.y < floor((cl.y + floor(cameraPosition.y)) / 16.0) * 16.0; if (N0.y * (under ? -1.0 : 1.0) < 0.5) return 0;
        vec3 d = mid - (cl - fract(cameraPosition)) - 0.5; float h = (d.y + 0.5) * 16.0; bool x = abs(d.x) > abs(d.z); if (h < 2.0) return 0;        // the coal between them
        part = (h < (under ? 2.5 : 5.5) ? 0 : 4) + ((x ? d.x : d.z) > 0.0 ? 1 : 0) + ((x ? d.z : d.x) > 0.0 ? 2 : 0);
    } else {
        if (abs(N0.x) < 0.3 || abs(N0.z) < 0.3) return 0;
        cl = floor(c0 + fract(cameraPosition)); part = (N0.x > 0.0 ? 4 : 0) + (N0.z > 0.0 ? 2 : 0) + (mid.y > c0.y ? 1 : 0);
    }
    hearth = cl - fract(cameraPosition) + vec3(0.5, 0.0, 0.5); cl = mod(cl + floor(cameraPosition), 128.0); sd = hash12(cl.xz + cl.y); return part > 2 ? part == 7 && dead ? 1 : 2 : 4;
}
void fireItem(int j, bool dead) {
    bool log1 = part > 2; float k = float(log1 ? (part - 3) * 2 + j : part * 4 + j), h = fract(sd * 7.3 + k * 0.618), an = sd * TAU + k * TAU / (log1 ? 8.0 : 12.0) + (h - 0.5) * 0.30; vec3 d = vec3(cos(an), 0.0, sin(an)), o = hearth;
    cCol = vec3(1.0); cShape = PLATE; cId = ID_HEARTH; cMode = dead ? 2.0 : v_bid[0] == ID_SOULFIRE ? 1.0 : 0.0;
    if (part == 7 && j == 0) { cP = o + vec3(0.0, 0.012, 0.0); cX = vec3(0.0, 0.0, 0.50); cY = vec3(0.50, 0.0, 0.0); cN = vec3(0.0, 1.0, 0.0); cT = vec3(0.0, 0.0, 1.0); cData = vec3(0.0, 0.0, sd); cK = 1.0; }          // ash
    else if (part == 7) {       // flames, up to 1.9 blocks high, seen through a window in the middle of the fire
        cGem = Crystal(0.46, 1.92, 0.0, floor(sd * 255.0) / 256.0); crystalRoom(o, vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.0, sd); vec3 m = o + vec3(0.0, 0.96, 0.0); float D = max(length(m), 0.3), near = max(D - length(cP - m), 0.12); m -= m / D * 0.08; cP = m; cX *= D / near; cY *= D / near; cId = ID_FLAME;
    } else if (log1) {          // logs: feet on a circle, heads together above the middle. When the fire is out some have fallen
        bool fell = dead ? h > 0.62 : false; float R = 0.040 + 0.022 * h, foot = 0.335 - 0.05 * fract(h * 5.3), top = fell ? 0.13 : 0.47 + 0.17 * fract(h * 9.1); if (dead) an += (fract(h * 3.3) - 0.5) * 0.35;
        d = vec3(cos(an), 0.0, sin(an)); vec3 p = o + d * foot + vec3(0.0, R * 0.7, 0.0), e = o + vec3(-d.z, 0.0, d.x) * 0.035 - d * (fell ? 0.16 : 0.055) + vec3(0.0, top, 0.0); float H = distance(p, e) * 0.5;
        stick((p + e) * 0.5, (e - p) * 0.5 * (1.0 + R / H), R * 1.10, ID_BILLET, vec3(1.0), vec3(R * 4.0, H, fract(h * 3.7 + k * 0.21))); cShape = TUBE;
    } else { float R = 0.072 + 0.030 * h; cP = o + d * (0.425 + 0.02 * h) + vec3(0.0, R * 0.50, 0.0); cN = normalize(-cP); cT = normalize(cross(vec3(0.0, 1.0, 0.0), cN)); cY = cross(cN, cT) * R * 1.75; cX = cT * R * 1.75; cP += cN * R * 0.5; cData = vec3(1.0, fract(h * 5.1), h); }       // stones
}
#endif
#ifdef BUILT
// ---- pointed dripstone, sulfur spikes, icicles: eight triangles of two crossed sprites, each of them becomes an eighth of the body. See spire.glsl
#define SPIRE_NOISE(p, s) textureLod(noisetex, p, 2.0)
#include "/lib/spire.glsl"
vec3 spireRad, spireFoot; float spireSeed, spireY; int spirePart, spireKind;
int spireSetup() {
    vec3 lo = min(A, min(B, C)), hi = max(A, max(B, C)), c0 = (lo + hi) * 0.5; spirePart = (N0.x > 0.0 ? 4 : 0) + (N0.z > 0.0 ? 2 : 0) + (mid.y > c0.y ? 1 : 0);
    // radius at the top, in the middle and at the bottom: how many texels of those rows are stone
    vec2 as = vec2(textureSize(gtexture, 0)), n = max(floor(v_sprite[0].zw * as * 2.0 + 0.5), 1.0); ivec2 o = ivec2(floor((v_sprite[0].xy - v_sprite[0].zw) * as + 0.5)); vec4 sum = vec4(0.0); spireRad = vec3(0.0);
    for (int i = 0; i < 64; i++) { int r = i >> 4; vec4 t = texelFetch(gtexture, o + ivec2((vec2(i & 15, r == 0 ? 0 : r == 3 ? 15 : 6 + r) + 0.5) * n / 16.0), 0); if (t.a > 0.1) { spireRad += vec3(r == 0, (r == 1 || r == 2) ? 0.5 : 0.0, r == 3) / 32.0; sum += vec4(t.rgb, 1.0); } }
    if ((B.y - A.y) * (v_uv[1].y - v_uv[0].y) + (C.y - A.y) * (v_uv[2].y - v_uv[0].y) > 0.0) spireRad = spireRad.zyx;         // icicles that grow upwards are the same sprite upside down
    vec3 own1 = floor(c0 + fract(cameraPosition)), cl = mod(own1 + floor(cameraPosition), 128.0); spireFoot = vec3(c0.x, own1.y - fract(cameraPosition.y), c0.z); spireSeed = floor(hash12(cl.xz + 0.5) * 255.0) / 255.0; spireY = cl.y;
    cCol = v_tint[0].rgb * sum.rgb / max(sum.a, 1.0); spireKind = v_bid[0] == ID_ICICLE ? SPIRE_ICE : cCol.g - cCol.b > 0.16 ? SPIRE_SULFUR : SPIRE_STONE;
    if (spireKind == SPIRE_ICE) spireRad = floor(spireRad * 16.0 + 0.01) / 16.0;          // the root of an icicle is a texel wider than what hangs from it
    own = cCol; return dist < 28.0 ? 2 : 1;
}
bool spireItem(int j, int total) {
    float n = float(total) * 8.0, a = (float(spirePart * total + j) + 0.5) / n * TAU; vec2 e = -spireFoot.xz; if (dot(vec2(cos(a), sin(a)), e / max(length(e), 1e-3)) < -0.62 && length(e) > 0.6) return false;         // turned away
    cCol = own; cN = vec3(cos(a), 0.0, sin(a)); cT = vec3(0.0, 1.0, 0.0); cData = spireRad; cMode = float(spireKind); cShape = SPIRE; cId = v_bid[0]; cPart = spirePart * total + j; cSide = total * 8; return true;
}
// place of vertex i, seen from the middle of the lower side of the block
vec3 spireVertex(int i) {
    float ph = float(cPart + 1 - (i & 1)) / float(cSide), y = float(i >> 1) / (cSide > 8 ? 5.0 : 3.0), R = spireRadius(spireKind, spireRad, ph, y, spireY + y, spireSeed); return vec3(cos(ph * TAU) * R, y, sin(ph * TAU) * R);
}
#endif
#ifdef SPIKES
// ---- crystals on an open side of diamond and emerald ore. They sit where the sprite shows mineral; each half of the side looks at its own texels
#define SPIKE_DISTANCE 40.0
vec3 du, dv; int tried;
int spikeSetup() {
    if (dist > SPIKE_DISTANCE || dot(N0, mid) > 0.45 * dist) return 0;
    base = fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; int up = voxelAt(ivec3(floor(mid + N0 * 0.4 + base))); if (up != 0 && up != ID_PARTIAL && up < ID_EMISSIVE) return 0;
    vec2 e1 = v_uv[1] - v_uv[0], e2 = v_uv[2] - v_uv[0]; float det = e1.x * e2.y - e1.y * e2.x; if (abs(det) < 1e-12) return 0;          // from a place on the sprite to a place on the side of the block
    du = ((B - A) * e2.y - (C - A) * e1.y) / det; dv = ((C - A) * e1.x - (B - A) * e2.x) / det; cell = mod(floor(mid - N0 * 0.4 + base) + floor(cameraPosition), 128.0) + N0 * 0.31; half1 = e1.x + e2.x > 0.0 ? 1.0 : 0.0; tried = 0;
    return int(mix(6.0, 2.0, smoothstep(0.3, 0.8, dist / SPIKE_DISTANCE)) + 0.5);
}
bool spikeItem() {
    vec2 as = vec2(textureSize(gtexture, 0)); vec3 host = v_oreHost[0].rgb; bool outlined = v_oreHost[0].w > 0.5; float fd = 1.0 - smoothstep(0.75, 1.0, dist / SPIKE_DISTANCE);
    for (; tried < 36; tried++) {
        vec3 h = hash33(cell * 1.9 + float(tried) * 5.0 + half1 * 190.0 + 21.0); vec2 f = (floor(h.xy * 12.0) + 2.5) / 16.0 * 2.0 - 1.0, t = v_sprite[0].xy + f * v_sprite[0].zw;
        vec3 x = texelFetch(gtexture, ivec2(floor(t * as)), 0).rgb; float hi = max(x.r, max(x.g, x.b)), lo = min(x.r, min(x.g, x.b)); if (outlined ? hi - lo < 0.16 : distance(x, host) < 0.22 || hi - lo < 0.10) continue;
        vec3 k = hash33(cell * 2.7 + float(tried) * 11.0 + half1 * 90.0 + 3.0), root = A + du * (t.x - v_uv[0].x) + dv * (t.y - v_uv[0].y) + (du * v_sprite[0].z * (k.x - 0.5) + dv * v_sprite[0].w * (k.y - 0.5)) / 8.0;
        float tall = (0.07 + 0.17 * k.z * k.z + 0.05 * h.z) * fd, R = 0.016 + 0.13 * tall; vec3 ax = normalize(N0 + (k - 0.5) * 1.15 + normalize(du) * f.x * 0.22 + normalize(dv) * f.y * 0.22); if (dot(ax, N0) < 0.5) ax = normalize(ax + N0 * 0.6);
        if (tall < 0.012) return false;
        cGem = Crystal(R, tall, max(tall - R * (1.1 + 0.9 * h.z), tall * 0.40), floor(h.x * 255.0) / 256.0); crystalRoom(root, ax, N0, v_bid[0] == 131 ? 0.0 : 1.0, 0.0); tried++; return true;
    }
    return false;
}
#endif
#endif
#ifdef REALISTIC_MATERIALS
// ---- sparks that circle around a dragon egg and rise, one for each triangle of its model
void eggItem() {
    vec3 o = floor(mid - N0 * 0.03 + fract(cameraPosition)) - fract(cameraPosition), h = hash33(floor((mid - o) * 48.0 + 0.5) + N0 * 7.0); float t = fract(frameTimeCounter * (0.13 + 0.12 * h.y) + h.x), an = (h.z + t * (0.35 + 0.5 * h.x)) * TAU;
    cP = o + vec3(0.5, mix(0.03, 1.55, t), 0.5) + vec3(cos(an), 0.0, sin(an)) * mix(0.55 + 0.45 * h.y, 0.16, t * t); cN = normalize(-cP); vec3 a = normalize(cross(vec3(0.0, 1.0, 0.0), cN)), b = cross(cN, a);
    float s = (0.0045 + 0.0065 * h.z * h.z) * sqrt(sin(PI * t)), r = an * 2.0 + h.x * 9.0; vec3 c = a * cos(r) + b * sin(r), e = b * cos(r) - a * sin(r); cX = (c + e * 0.45) * s; cY = (e * 0.45 - c) * s;          // slivers that tumble
    cT = a; cCol = vec3(1.0); cData = vec3(0.35 + 0.65 * sin(PI * t), h.y, 0.0); cShape = PLATE; cId = ID_EMBER;
}
#endif
// Nothing within r blocks of this place can be seen: it is behind the camera or beside the picture
bool away(vec3 p, float r) { vec4 c = gl_ProjectionMatrix * vec4(sceneToView(p), 1.0); return any(greaterThan(abs(c.xy), vec2(c.w) + r * (1.1 + abs(vec2(gl_ProjectionMatrix[0][0], gl_ProjectionMatrix[1][1]))))); }
// The same for a triangle, or it shows its back
bool hidden() {
    vec4 a = gl_in[0].gl_Position, b = gl_in[1].gl_Position, c = gl_in[2].gl_Position; vec3 w = vec3(a.w, b.w, c.w), x = vec3(a.x, b.x, c.x), y = vec3(a.y, b.y, c.y);
    return determinant(mat3(x, y, w)) <= 0.0 || all(lessThan(x, -w)) || all(greaterThan(x, w)) || all(lessThan(y, -w)) || all(greaterThan(y, w));
}
void main() {
    uint grown = 0u; int id = v_bid[0], face = id, total = 0; bool keep = true;
#ifdef REALISTIC_MATERIALS
    A = v_scenePos[0]; B = v_scenePos[1]; C = v_scenePos[2]; mid = (A + B + C) / 3.0; dist = length(mid); N0 = normalize(v_nrm[0] + 1e-9);
    bool fringe = id == ID_ICICLE && min(abs(N0.x), abs(N0.z)) < 0.3; if (fringe) face = ID_PARTIAL;         // the ice around the root of an icicle keeps its sprites
#ifdef BLADES
#ifdef COMBED
    if (v_host[0].x > 0.0) { vec2 cam = fract(cameraPosition.xz); centre = vec3(floor(mid.x + cam.x) - cam.x + 0.5, A.y, floor(mid.z + cam.y) - cam.y + 0.5); if (id == ID_TUFT) { mid = centre = v_oreHost[0].xyz - vec3(0.0, 0.5, 0.0); } dist = length(centre); grown = 1u; }          // of the block: this is only a piece of its top
#else
    centre = min(A, min(B, C)) + vec3(0.5, 0.0, 0.5);
    if (id == ID_GRASS && v_nrm[0].y > 0.5 && isTinted(v_tint[0].rgb) && length(centre) < SWARD_END && !away(centre, 1.7)) {
        dist = length(centre); ivec3 v = ivec3(floor(centre + vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5));
        int up = any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, VOXEL_DIM)) ? 1 : voxelAt(v); if (up == 0 || (up >= ID_EMISSIVE && up < ID_ORE && up != VX_CAMPFIRE && up != VX_CAMPFIRE + 1 && up != VX_EGG)) grown = 1u;        // open above, or just a torch
    }
#endif
#endif
#ifdef BUILT
    bool drip = id == ID_DRIPCONE || id == ID_ICICLE && !fringe, grew = id == ID_CLUSTER || id == ID_FROST; keep = !drip && !grew;
#endif
#ifdef CAMP
    bool dead = id == ID_DEADFIRE, fire = dead || id == ID_CAMPFIRE || id == ID_SOULFIRE; if (fire) keep = false;
#endif
#ifdef COMBED
    if (id == ID_TUFT) keep = false;
#endif
    if (!keep && away(mid, 2.0)) return;
#endif
#ifdef CROWNS
    bool leaves = isLeaves(id), off = leaves && away(mid, 2.4), curved = leaves && !off && dist < LEAF_DISTANCE * 1.15 && dot(N0, mid) < 0.35 * dist; Nc = N0;
    if (curved && dist > CROWN_NEAR && v_oreHost[0].r > 0.97) curved = voxelAt(ivec3(floor(mid + N0 * 0.4 + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5))) != ID_LEAVES;          // deep in the crown nobody sees the shape
    if (curved) { Nc = N0 * 0.6; A = roundCrown(A, Nc); B = roundCrown(B, Nc); C = roundCrown(C, Nc); Nc = normalize(Nc + N0 * 1e-3); }
#endif
#ifdef CROWNS
    if (leaves ? off : hidden()) keep = false;
#else
    if (hidden()) keep = false;
#endif
#ifndef COMBED
#include "/program/terrain_own.glsl"
#endif
#ifdef REALISTIC_MATERIALS
#ifdef BUILT
    if (drip) total = spireSetup(); if (grew) total = clusterSetup();
#endif
#ifdef CAMP
    if (fire) total = fireSetup(dead);
#endif
#ifdef SPIKES
    bool gem = id == 131 || id == 132; if (gem && !away(mid, 1.5)) total = spikeSetup();
#endif
#ifdef CROWNS
    if (leaves && (!off || N0.y < -0.5)) total = leafSetup();
#endif
#ifdef BLADES
    #ifdef COMBED
    if (id == ID_TUFT) total = tuftSetup(); else
#endif
    if (grown != 0u) total = grassSetup();
#endif
    bool egg = id == ID_EGG; if (egg && dist < 32.0 && !away(mid, 1.8)) total = 1;
    for (int j = 0; j < total; j++) {
        bool ok = false; cBack = false; cK = 1.0; cMode = 0.0;
        if (egg) { eggItem(); ok = true; } else
#ifdef BLADES
        if (grown != 0u) { grassItem(j); ok = true; } else
#endif
#ifdef CROWNS
        if (leaves) ok = leafItem(j); else
#endif
#ifdef SPIKES
        if (gem) ok = spikeItem(); else
#endif
#ifdef CAMP
        if (fire) { fireItem(j, dead); ok = true; } else
#endif
#ifdef BUILT
        if (grew) { clusterItem(j); ok = true; } else if (drip) ok = spireItem(j, total);
#else
        {}
#endif
        if (!ok) continue;
        uvec4 f3 = packFlat(cId, 0u, cN, vec4(cT, 1.0), vec4(cData, cMode)); uvec2 f4 = packSprite(v_sprite[2]); int count = cShape == ROUND || cShape == TUFT ? 3 : cShape == TUBE ? 10 : cShape == HEX ? 5 : cShape == SPIRE ? cSide > 8 ? 12 : 8 : 4;
#if defined BLADES && defined COMBED
        if (cId == ID_BLADE) { f3.yzw = cReed; if (cShape == REED) { count = cRows * 2 + (cRound ? 2 : 1); f4 = uvec2(packHalf2x16(vec2(cRows, cRound ? cY.z : 0.0)), packHalf2x16(vec2(cFrom, 0.0))); } }
#endif
        bool gem1 = cShape == HEX || cShape == ROOM; mat3 X = mat3(1.0); vec3 root = cCol; if (gem1) { X = crystalFrame(cT); f4 = uvec2(packHalf2x16(vec2(cGem.R, cGem.H)), packHalf2x16(vec2(cGem.cap, cGem.seed))); }
#ifdef BUILT
        if (cShape == SPIRE) f4.x = packUnorm4x8(vec4(cCol, spireSeed));
#endif
        for (int i = 0; i < count; i++) {
            vec2 q = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0), k = q;
            if (cShape == ROUND) { q = i == 2 ? vec2(0.0, 2.0) : vec2((i == 0) != cBack ? -1.7320508 : 1.7320508, -1.0); k = q; } else if (cShape == TUFT) { q = i == 2 ? vec2(0.0, TUFT_TOP) : vec2(q.x * TUFT_BASE, 0.0); k = vec2(q.x * 0.5 + 0.5, q.y); }          // just encloses the card
            else if (cShape == TWIG) k.y = q.y *= 0.5; else if (cShape == STICK) k.y = q.y * 0.5 + 0.5; else k *= cK;
            vec3 w = cP + cX * q.x + cY * q.y;
#if defined BLADES && defined COMBED
            if (cShape == REED) w = reedVertex(i, k);
#endif
            if (cShape == TUBE) { float an = (float(i >> 1) * 0.25 - 0.5) * PI; q = vec2(sin(an), (i & 1) == 0 ? 1.0 : -1.0); k = vec2(q.x, q.y * 0.5 + 0.5); w = cP + cX * q.x + cN * length(cX) * cos(an) + cY * q.y; }
#ifdef BUILT
            if (cShape == HEX) w = root + X * crystalVertex(i); if (cShape == SPIRE) { cCol = spireVertex(i); w = spireFoot + cCol; }
#endif
            if (gem1) cCol = (w - root) * X;
            g0 = vec4(w, v_lm[0].x); g1 = vec4(cCol, v_lm[0].y); g2 = k; g3 = f3; g4 = f4;          // all of them for every vertex: EmitVertex() leaves the outputs undefined, and only OpenGL drivers happen to keep them
            gl_Position = gl_ProjectionMatrix * vec4(sceneToView(w), 1.0); gl_Position = toPart(jittered(gl_Position)); EmitVertex();
        }
        EndPrimitive();
    }
#endif
#ifdef COMBED
    // after the blades: ground that they cover does not need to be worked out
#include "/program/terrain_own.glsl"
#endif
}
