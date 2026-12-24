#ifndef SPIRE_GLSL
#define SPIRE_GLSL
// Pointed dripstone, icicles and spikes of sulfur: bodies that taper off, with folds, rings and facets. The geometry stage builds them from the
// triangles of two crossed sprites, the fragment shader knows the same shape in full detail. They are fixed to their place, whoever walks around.
// r: radius at the top, in the middle and at the bottom of the block, y: 0..1 in the block, ph: 0..1 around the axis, wy: height in the world, s: seed
// Needs SPIRE_NOISE(p, pictures per block): the tiling noise at a fitting level
float spireCore(vec3 r, float y) { return max(r.z + y * (4.0 * r.y - 3.0 * r.z - r.x) + y * y * 2.0 * (r.x + r.z - 2.0 * r.y), 0.0); }
// how fast it grows wider upwards. Level where one block meets the next, the light would jump there
float spireSlope(vec3 r, float y) { return (spireCore(r, y + 0.02) - spireCore(r, y - 0.02)) / 0.04 * (r.z > 0.0 ? smoothstep(0.0, 0.25, y) : 1.0) * (r.x > 0.0 ? smoothstep(1.0, 0.75, y) : 1.0); }
#define SPIRE_STONE 0
#define SPIRE_ICE 1
#define SPIRE_SULFUR 2
#define SPIRE_SIDES 7.0
// One facet of sulfur: number of the side, number of the step along it. d: distance from the edges
vec2 spireFacet(float ph, float wy, float s, out vec2 d) {
    float a = (ph + s) * SPIRE_SIDES, k = mod(floor(a), SPIRE_SIDES), h = hash12(vec2(k, s * 91.0)), b = wy * (0.75 + 0.5 * floor(h * 3.0)) + h * 5.0 + (fract(a) - 0.5) * (fract(h * 17.0) - 0.5) * 2.4;           // cut off at a slant
    d = vec2(0.5 - abs(fract(a) - 0.5), fract(b)); return vec2(k, mod(floor(b), 32.0));
}
float spireRadius(int kind, vec3 r, float ph, float y, float wy, float s) {
    float R = spireCore(r, y), whole = smoothstep(0.0, 0.10, R);
    if (kind == SPIRE_SULFUR) {
        vec2 d, f = spireFacet(ph, wy, s, d); return R * (0.74 + 0.30 * hash12(f + s * 37.0)) * mix(1.0, 0.95 / cos((0.5 - d.x) * TAU / SPIRE_SIDES), 0.9);
    }
    vec4 a = SPIRE_NOISE(vec2(ph + s, wy * 0.1015625), 0.5), b = SPIRE_NOISE(vec2(ph * 2.0 + s * 3.0, wy * 0.0703125), 1.0), c = SPIRE_NOISE(vec2(ph + s * 5.0, wy * 1.1015625), 0.8);
    // water that freezes or leaves its stone behind builds rings, one below the other
    float ring = SPIRE_NOISE(vec2(ph + s * 9.0, wy * 0.2968750), 0.5).a * 2.0;
    if (kind == SPIRE_ICE) return R * (0.92 + ((a.r - 0.5) * 0.42 + (b.r - 0.5) * 0.10) * whole) + (sin((wy * 9.0 + ring) * TAU) * 0.0035 + (c.r - 0.5) * 0.015) * smoothstep(0.0, 0.04, R);
    return R * (0.88 + ((a.r - 0.5) * 0.70 + (b.r - 0.5) * 0.40) * whole) + (sin((wy * 5.0 + ring) * TAU) * 0.0060 + (c.r - 0.5) * 0.045) * smoothstep(0.0, 0.12, R);
}
#endif
