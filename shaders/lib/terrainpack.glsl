#ifndef TERRAINPACK_GLSL
#define TERRAINPACK_GLSL
// What the terrain geometry stage hands to the fragment shader: 20 components per vertex, so that enough of them fit.
// g0: scene position, block light. g1: tint, sky light. g2: uv. g3: id and flags, normal, tangent, ore. g4: sprite rectangle
// The triangle around a card, in halves of its width and in its height. Most pixels of a card show no blade and still cost time, so it is no larger than need be:
// the blades at its border are shorter and bend inwards, which nobody sees among so many
#define TUFT_BASE 1.35
#define TUFT_TOP 1.65
#ifdef COMBED
// Meadow. Every blade is a body of its own: terrain_ts.glsl cuts the top of a grass block into small triangles and meadow_gs.glsl grows a few blades on each. Further away they get
// fewer, wider and simpler. That costs less than cards with several blades on them, most of whose pixels show nothing
#define REED_LONG 2.4          // no blade is longer, in blocks
#define REED_LEAN 3.2          // nor bent further, in radians
// The tip of a stem of length 1 whose top leans by the angle a: it bends evenly, its length stays. x: aside, y: up
vec2 stem(float a) { float h = max(a, 1e-3) * 0.5, s = sin(h); return vec2(s, cos(h)) * s / h; }
// How wide a blade is at the height s, of its widest part. ear: a stalk that carries seeds
float reedWide(float s, bool ear) { float x = sat((s - 0.78) / 0.22); return ear ? max(0.30 * (1.0 - x), sin(PI * pow(x, 0.7))) : (1.0 - 0.20 * s - 0.80 * s * s * s) * (0.65 + 0.35 * smoothstep(0.0, 0.28, s)); }
// How many times closer everything seems: whoever looks through a spyglass sees blades as they are nearby. Running and drawing a bow change nothing
float reedZoom() { return max(gbufferProjection[1][1] / 2.1, 1.0); }
// id, turn: random values of a blade, 0..1. ridge: see meadow.glsl. kind: see meadow_gs.glsl
uvec3 packReed(vec2 lean, float id, float turn, float ridge, float snow, float l, int kind, float gust) { return uvec3(packSnorm2x16(lean / REED_LEAN), packUnorm4x8(vec4(id, turn, ridge, snow)), uint(sat(l / REED_LONG) * 65535.0) | uint(kind) << 16 | uint(sat(gust) * 255.0 + 0.5) << 24); }
#if MEADOW_DENSITY == 1          // blades along the side of a block next to the camera
#define REED_GRID 16
#elif MEADOW_DENSITY == 2
#define REED_GRID 19
#else
#define REED_GRID 22
#endif
float reedShare(float d) { return 1.1 / (1.0 + d * d / 60.0); }          // which part of them is left at the distance d
// How finely the top of a grass block is cut up there: a piece has room for 24 corners
float reedCuts(float d) { return ceil(sqrt(float(REED_GRID * REED_GRID) * min(reedShare(d), 1.0) / (d < 3.5 ? 2.2 : d < 6.0 ? 3.2 : d < 14.0 ? 4.6 : 7.0))); }
// Short and tall grass, see tuftSetup: closer than this every triangle of the sprites is cut into six pieces with a blade each, further away it grows up to three
#define TUFT_NEAR 8.0
float tuftBlades(float d) { return max(6.0 / (1.0 + d * d / (TUFT_NEAR * TUFT_NEAR)), 1.0); }
#endif
#if defined REALISTIC_MATERIALS && defined COLORED_LIGHT
// Sodium draws faces whose sprite has no holes in the solid pass: the top of the grass block, the logs of a campfire. Other renderers and some
// graphics cards leave them in the cut-out pass, so both have to know grass
#if defined LUSH_GRASS || defined COMBED
#define BLADES
#endif
#ifdef COMBED
#define SWARD_END MEADOW_DISTANCE         // how far blades grow
#else
#define SWARD_END GRASS_DISTANCE
#endif
#if defined GEM_SPIKES && !defined CUTOUT_PASS
#define SPIKES
#endif
#if defined LUSH_LEAVES && defined MAT_LEAVES
#define SPRIGS
#ifndef SOLID_PASS
#define CROWNS      // leaf blocks
#endif
#define CROWN_NEAR min(LEAF_DISTANCE * 0.5, 18.0)        // closer than this leaf blocks are hollow: only sprigs and branches
#endif
#endif
#ifdef REALISTIC_MATERIALS
#define CAMP        // campfires, built anew. The logs of the model have no holes
#ifndef SOLID_PASS
#define BUILT       // so are flames, amethyst clusters and pointed dripstone
#endif
#endif
uvec4 packFlat(int id, uint grown, vec3 n, vec4 t, vec4 ore) {
    return uvec4(uint(id) | grown << 8 | (t.w < 0.0 ? 512u : 0u) | uint(ore.w + 0.5) << 10, packUnorm2x16(octEncode(n)), packUnorm2x16(octEncode(normalize(t.xyz + 1e-6))), packUnorm4x8(vec4(ore.rgb, 0.0)));
}
uvec2 packSprite(vec4 s) { return uvec2(packUnorm2x16(s.xy), packUnorm2x16(s.zw)); }
#endif
