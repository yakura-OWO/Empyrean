#ifndef CRYSTAL_GLSL
#define CRYSTAL_GLSL
// Grown crystals: a six-sided column with a six-sided point, no two of its faces alike. The geometry stage builds the big ones of amethyst from
// triangles and only makes room for the small ones on ore; the fragment shader knows the same twelve planes and looks through the inside.
// Coordinates of the crystal: y along its axis, the middle of the root at 0
struct Crystal { float R, H, cap, seed; };          // radius, height, where the point begins, 0..1 in steps of 1/256
mat3 crystalFrame(vec3 ax) { vec3 a = normalize(cross(ax, abs(ax.y) > 0.8 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0))); return mat3(a, ax, cross(a, ax)); }
vec2 crystalSide(int k) { float a = float(k) * TAU / 6.0; return vec2(cos(a), sin(a)); }
float crystalWide(Crystal c, int k) { return c.R * (0.70 + 0.30 * hash12(vec2(c.seed * 256.0 + 3.0, float(k) * 1.7 + 0.3))); }
vec3 crystalPoint(Crystal c) { vec2 o = vec2(hash12(vec2(c.seed * 256.0, 31.0)), hash12(vec2(c.seed * 256.0, 47.0))) - 0.5; return vec3(o.x * c.R * 0.7, c.H, o.y * c.R * 0.7); }
// where the sides k and k + 1 meet
vec2 crystalCorner(Crystal c, int k) { vec2 a = crystalSide(k), b = crystalSide(k + 1); return (crystalWide(c, k) * vec2(b.y, -b.x) + crystalWide(c, k + 1) * vec2(-a.y, a.x)) / 0.8660254; }
// 0..5 the sides, 6..11 the faces of the point above them. xyz: outwards, w: distance from the middle of the root
vec4 crystalPlane(Crystal c, int k) {
    vec2 n = crystalSide(k % 6); float d = crystalWide(c, k % 6); if (k < 6) return vec4(n.x, 0.0, n.y, d);
    vec3 t = crystalPoint(c); float up = c.H - c.cap, in1 = d - dot(n, t.xz); vec4 p = vec4(n.x * up, in1, n.y * up, d * up + c.cap * in1); return p / length(p.xyz);
}
#endif
