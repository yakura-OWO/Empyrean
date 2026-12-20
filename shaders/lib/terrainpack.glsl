#ifndef TERRAINPACK_GLSL
#define TERRAINPACK_GLSL
// What the terrain geometry stage hands to the fragment shader: 20 components per vertex, so that enough of them fit.
// g0: scene position, block light. g1: tint, sky light. g2: uv. g3: id and flags, normal, tangent, ore. g4: sprite rectangle
#if defined REALISTIC_MATERIALS && defined COLORED_LIGHT
#ifdef LUSH_GRASS
#define BLADES
#endif
#ifdef LUSH_LEAVES
#define SPRIGS
#define CROWN_NEAR min(LEAF_DISTANCE * 0.5, 18.0)        // closer than this leaf blocks are hollow: only sprigs and branches
#endif
#endif
uvec4 packFlat(int id, uint grown, vec3 n, vec4 t, vec4 ore) {
    return uvec4(uint(id) | grown << 8 | (t.w < 0.0 ? 512u : 0u) | uint(ore.w + 0.5) << 10, packUnorm2x16(octEncode(n)), packUnorm2x16(octEncode(normalize(t.xyz + 1e-6))), packUnorm4x8(vec4(ore.rgb, 0.0)));
}
uvec2 packSprite(vec4 s) { return uvec2(packUnorm2x16(s.xy), packUnorm2x16(s.zw)); }
#endif
