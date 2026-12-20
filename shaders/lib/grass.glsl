#ifndef GRASS_GLSL
#define GRASS_GLSL
// Lush grass. The top faces of grass blocks are raised by the height of the blades; the fragment shader then follows the
// view ray down through the blades and writes the depth of what it hits, so players and animals stand in the grass.
// Towards drops, paths and other ground the raised surface runs back to the height of the block, which keeps it closed.
#ifdef VSH
uniform usampler3D voxelSampler;
uniform sampler2D noisetex;
// scene: a corner of the top face. All blocks around a corner get the same value.
float grassLift(vec3 scene) {
    float fade = 1.0 - smoothstep(GRASS_DISTANCE * 0.65, GRASS_DISTANCE, length(scene));
    if (fade <= 0.0) return 0.0;
    vec3 v = scene + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 c = ivec3(floor(v.x + 0.5), floor(v.y - 0.5), floor(v.z + 0.5));
    if (any(lessThan(c, ivec3(2))) || any(greaterThan(c, VOXEL_DIM - 3))) return 0.0;
    for (int i = 0; i < 4; i++) {
        ivec3 p = c - ivec3(i & 1, 0, i >> 1);
        int up = int(texelFetch(voxelSampler, p + ivec3(0, 1, 0), 0).r), id = int(texelFetch(voxelSampler, p, 0).r);
        bool open = up == 0 || (up >= ID_EMISSIVE && up < ID_ORE);
        if (open ? id != ID_GRASS : up == ID_PARTIAL || up == ID_WATER || (up >= ID_STAINED && up <= ID_PORTAL)) return 0.0;
    }
    vec2 w = floor(scene.xz + fract(cameraPosition.xz) + 0.5) + mod(floor(cameraPosition.xz), 128.0);
    return GRASS_HEIGHT * fade * (0.70 + 0.60 * textureLod(noisetex, w / 16.0, 0.0).r);
}
#endif
#ifdef FSH
struct Blade { bool hit; vec3 pos; float k, seed, side; vec2 lean; };      // k: 0 at the root, 1 at the tip
// o: entry point on the raised surface, lift: height of that point above the ground, slope: change of lift per block
Blade traceGrass(vec3 o, vec3 d, float lift, vec2 slope, vec2 wrap, float dither, float px) {
    Blade r = Blade(false, o, 0.0, 0.5, 0.0, vec2(0.0));
    d.y = min(d.y, -0.06);
    float ground = o.y - lift, len = lift / -d.y, squash = 0.0; vec2 push = vec2(0.0);
#ifdef INTERACTION
    if (length(o) < 14.0) { vec3 p = iaPush(vec3(o.x, ground + 0.5, o.z)); push = p.xz * 1.1; squash = sat(-p.y * 1.5); }
#endif
    float t = frameTimeCounter, gust = 0.5 + 0.5 * sin(dot(o.xz + cameraPosition.xz, vec2(0.30, 0.21)) - t * 1.5);
    vec2 wind = vec2(0.10, 0.06) * (0.35 + gust) * (1.0 + 1.6 * rainStrength);
    float dist = length(o), far1 = smoothstep(5.0, 20.0, dist);
    int n = int(clamp(12.0 + length(d.xz) * len * 14.0, 12.0, float(GRASS_STEPS)) * mix(1.0, 0.55, far1));
    vec3 a = o; float ka = 1.0;
    for (int i = 1; i <= n; i++) {
        float x = (float(i) - dither * 0.6) / float(n);
        vec3 b = o + d * len * (i == n ? 1.0 : x * mix(1.0, x, 0.45));
        vec2 m = (a.xz + b.xz) * 0.5; float top = max((lift + dot(slope, m - o.xz)) * (1.0 - 0.7 * squash), 0.02), kb = (b.y - ground) / top;
        if (min(ka, kb) < 1.0) {
            vec4 nz = textureLod(noisetex, (m + wrap) / 8.0, 0.0);
            float best = 2.0;
            for (int j = 0; j < 4; j++) {       // four stands (a fixed number: the loop has to unroll) of blades leaning different ways
                float gs = float(j == 0 ? 7 : j == 1 ? 8 : j == 2 ? 6 : 9);
                vec2 ln = (nz.ra - 0.5) * 1.1, sp = j == 0 ? vec2(0.42, 0.16) : j == 1 ? vec2(-0.30, 0.34) : j == 2 ? vec2(0.06, -0.46) : vec2(-0.40, -0.14);
                ln = (ln + sp * (0.6 + 0.8 * nz.r)) * GRASS_HEIGHT * 1.25 + wind + push;
                float ea = max(ka, 0.0), eb = max(kb, 0.0); vec2 qa = (a.xz + wrap - ln * ea * sqrt(ea)) * gs, qb = (b.xz + wrap - ln * eb * sqrt(eb)) * gs, ab = qb - qa;
                vec2 c = floor((qa + qb) * 0.5), hc = mod(c, 128.0 * gs) + float(j) * 37.0;
                vec3 hq = fract(hc.xyx * vec3(0.1031, 0.1030, 0.0973)); hq += dot(hq, hq.yzx + 33.33); float h1 = fract((hq.x + hq.y) * hq.z), h2 = fract((hq.x + hq.z) * hq.y); vec2 root = c + 0.5 + (vec2(h1, h2) - 0.5) * 0.50 + (fract(vec2(h2, h1) * 13.7) - 0.5) * 0.85 * max(ka + kb, 0.0) * 0.5;       // every blade leans its own way
                float u = sat(dot(root - qa, ab) / max(dot(ab, ab), 1e-6)), hb = 0.50 + 0.50 * fract(h1 * 7.3 + h2), k = mix(ka, kb, u) / hb;
                vec2 off = qa + ab * u - root; float w = (0.135 + 0.065 * h2) * sat(1.12 * (1.0 - k)) + px * gs * 0.30;
                if (k < 1.0 && u < best && dot(off, off) < w * w) {
                    best = u; r.hit = true; r.pos = mix(a, b, u); r.k = sat(k); r.seed = fract(h1 * 3.1 + h2 * 5.7); r.lean = ln;
                    r.side = clamp(dot(off, vec2(-d.z, d.x)) / max(w * length(d.xz), 1e-4), -1.0, 1.0);
                }
            }
            if (r.hit) return r;
        }
        a = b; ka = kb;
    }
    r.pos = a;
    return r;
}
#endif
#endif
