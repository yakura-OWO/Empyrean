// The combed meadow, included by terrain_gs.glsl in place of the usual grass. A, B, C: a piece of the top of a grass block, see terrain_tc.glsl. All pieces of a block share its
// blades: each has its number and its place in the block, whichever way that is cut up, so that nothing jumps when the cut changes
#include "/lib/meadow.glsl"
int picks[8]; float snow, gust, reeds; vec2 wrap, gc, corner; vec3 centre, flow; vec4 brink;
bool within(vec2 p) {
    vec2 a = A.xz - corner, b = B.xz - corner, c = C.xz - corner; vec3 e = vec3((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x), (c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x), (a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x));
    return all(greaterThan(e, vec3(-1e-6))) || all(lessThan(e, vec3(1e-6)));
}
vec2 place(vec2 seed, int n) { return fract(seed + float(n + 1) * vec2(0.7548777, 0.5698403)); }          // the golden ratio spreads them evenly, however many there are
vec3 ground(vec2 at) { return vec3(corner.x + at.x, A.y - 0.02, corner.y + at.y); }
vec2 leanAt(vec3 p) { return meadowLean(p.xz + wrap, flow, gust, dist < 14.0 ? iaPush(p + vec3(0.0, 0.5, 0.0)) : vec3(0.0)); }
#ifdef SPRIGS
// The small things of a season: 5 a fallen leaf, 6 a flower, 8 a firefly, 0 nothing. n: number in the block, k: random, xy its place
int find(int n, out vec3 k) {
    float h = float(n / 3); int j = n % 3, what = 0, extra = 1; vec3 s = hash33(vec3(gc, h * 3.0 + 9.0)); vec4 w = seasonWeights() * seasonal; k = hash33(vec3(gc.yx + float(j) * 7.0, h * 5.0 + 23.0)); if (!within(k.xy)) return 0;
    if (w.z > 0.15) {          // below trees
        ivec3 v = ivec3(floor(centre + vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5)), d = ivec3(sign(s.x - 0.5), 0, sign(s.y - 0.5)); for (int i = 2; i < 11 && what == 0; i++) if (voxelAt(v + d * (i & 1) + ivec3(0, i, 0)) == ID_LEAVES) what = 5;
        extra = w.z > 0.6 ? 3 : 2;
    } else if (w.x > 0.4 && s.x < 0.13) what = 6;
    else if (w.y > 0.4 && s.x < 0.070 && h > 0.5 && sunDirW.y < -0.04) what = 8;
    return j < extra ? what : 0;
}
#endif
int grassSetup() {
    wrap = fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0); gc = mod(floor(centre.xz + wrap), 128.0); corner = centre.xz - 0.5; vec2 seed = hash33(vec3(gc, 9.0)).xy; vec3 k; int n = 0, room = 24; brink = vec4(0.0);
    if (dist < MEADOW_DISTANCE * 0.8) { ivec3 v = ivec3(floor(centre - vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5)); if (voxelAt(v) != 0) brink = 1.0 - min(vec4(voxelAt(v + ivec3(1, 0, 0)), voxelAt(v - ivec3(1, 0, 0)), voxelAt(v + ivec3(0, 0, 1)), voxelAt(v - ivec3(0, 0, 1))), 1.0); }          // sides on which the ground falls away
    snow = snowAmount() * smoothstep(0.80, 0.95, v_lm[0].y); if (snow > 0.0) snow *= openSky(underRoof(centre, N0));
    vec2 q = mid.xz + wrap; flow = meadowFlow(q); gust = meadowGust(q) * smoothstep(0.1, 0.8, v_lm[0].y) * MEADOW_WIND;
#ifdef SPRIGS
    if (dist < 26.0) for (int i = 0; i < 6 && n < 3; i++) if (find(i, k) != 0) { picks[n++] = 1000 + i; room -= 3; }
#endif
    // they get fewer with the distance, and wider. The last ones grow out of the ground, so none of them appears at once
    cRows = dist < 3.2 ? 4 : dist < 6.0 ? 3 : dist < 14.0 ? 2 : 1; reeds = REEDS / reedsAt(dist);
    for (int i = 0; i < int(ceil(reeds)) && room > cRows * 2; i++) if (within(place(seed, i))) { picks[n++] = i; room -= cRows * 2 + 1; }
    return n;
}
void grassItem(int j) {
    int n = picks[j] % 1000; float t = frameTimeCounter; vec3 h, k;
#ifdef SPRIGS
    if (picks[j] > 999) {
        int what = find(n, k); vec3 p = ground(k.xy) + vec3(0.0, 0.02, 0.0), f = normalize(vec3(k.z - 0.5, 1.4, k.x - 0.5)), col = vec3(1.0); float size = 0.16;
        if (what == 5) { p.y += 0.06 + 0.20 * k.z * MEADOW_HEIGHT; col = fallColour(k.z); size = 0.095; }
        else if (what == 6) {           // carried by a stem of its own, as high as the grass around it
            size = 0.050 + 0.025 * fract(k.x * 7.3); vec2 w = leanAt(p) * 0.62 + 0.05 * vec2(sin(t * 2.1 + k.x * TAU), cos(t * 1.7 + k.y * TAU)); float a = length(w); vec2 o = stem(a) * MEADOW_HEIGHT * (0.95 + 0.30 * k.z);
            p += vec3(w.x / max(a, 1e-3) * o.x, o.y, w.y / max(a, 1e-3) * o.x); f = normalize(f + vec3(w.x, 0.0, w.y)); col = k.y < 0.4 ? vec3(0.97, 0.96, 0.92) : k.y < 0.65 ? vec3(0.98, 0.84, 0.22) : k.y < 0.85 ? vec3(0.66, 0.52, 0.94) : vec3(0.95, 0.52, 0.66);
        } else { p += vec3(sin(t * 0.55 + k.x * 30.0) * 0.9 + sin(t * 1.3 + k.y * 20.0) * 0.25, 0.55 + 0.75 * k.z + 0.35 * sin(t * 0.8 + k.z * 25.0), cos(t * 0.47 + k.y * 30.0) * 0.9); f = normalize(-p); }
        leafCard(p, f, normalize(cross(f, vec3(k.x - 0.5, 0.1, k.y - 0.5) + 1e-3)), size * (0.8 + 0.4 * k.y), col, vec3(k.x, 1.0, float(what) / 16.0), vec3(0.0)); return;
    }
#endif
    // Kinds that grow together: 0 most of them, 1 short and broad, 2 the longest, 3 a few thin stalks that carry seeds and hardly give way
    h = hash33(vec3(gc + 0.5, float(n) + 3.0)); k = hash33(vec3(gc.yx + 11.5, float(n) + 57.0)); vec2 at = place(hash33(vec3(gc, 9.0)).xy, n); vec3 p = ground(at); int kind = h.z < 0.60 ? 0 : h.z < 0.84 ? 1 : h.z < 0.975 ? 2 : 3;
    float l = MEADOW_HEIGHT * (kind == 1 ? 0.72 : kind == 2 ? 1.45 : kind == 3 ? 1.35 : 1.18) * (0.70 + 0.55 * k.x) * (0.80 + 0.40 * flow.z) * (1.0 - snow * mix(0.35, 0.95, smoothstep(0.25, 0.85, dist / MEADOW_DISTANCE)))          // further away it sinks into the snow
        * sat((reeds - float(n)) / (1.0 + reeds * 0.1)) * (1.0 - smoothstep(0.82, 1.0, dist / MEADOW_DISTANCE));
    // neighbours lean alike and gather in locks, and no two sway together
    vec4 z = textureLod(noisetex, (p.xz + wrap) / 8.0, 0.0); vec2 w = leanAt(p) * (kind == 3 ? 0.45 : kind == 1 ? 0.80 : 0.78 + 0.44 * h.y) + (z.ga - 0.5) * 1.5 + (k.yz - 0.5) * 0.75;
    w += (0.05 + 0.10 * gust) * vec2(sin(t * (2.6 + 2.4 * h.x) + k.y * TAU), cos(t * (2.2 + 2.6 * k.x) + k.z * TAU));
    vec4 o4 = brink * (1.0 - smoothstep(0.03, 0.30, vec4(1.0 - at.x, at.x, 1.0 - at.y, at.y))); vec2 out1 = o4.xz - o4.yw; w += (normalize(out1 + 1e-5) * (2.2 + 0.6 * h.x) - w * 0.7) * min(length(out1), 1.0) * (kind == 3 ? 0.4 : 1.0);          // at the edge of a step it hangs down over the side
    float a = length(w); if (a > REED_LEAN * 0.95) { w *= REED_LEAN * 0.95 / a; a = REED_LEAN * 0.95; } l = min(l, REED_LONG); vec3 d = vec3(w.x, 0.0, w.y) / max(a, 1e-3);
    vec2 ts = v_sprite[0].zw * vec2(textureSize(gtexture, 0)) * 2.0; cCol = toLinear(textureLod(gtexture, v_sprite[0].xy, log2(max(min(ts.x, ts.y), 1.0))).rgb) * toLinear(v_tint[0].rgb);
    cId = ID_BLADE; cShape = REED; cP = p; cN = vec3(0.0, 1.0, 0.0); cT = d; cReed = packReed(w, h.x, k.y, flow.z, snow, l, kind); cX = normalize(vec3(-d.z, 0.0, d.x) + d * (k.y - 0.5) * 1.6 + 1e-4);
    cY = vec3(l, a, (kind == 3 ? 0.007 : (kind == 1 ? 0.017 : 0.012) * (0.75 + 0.5 * k.z)) * pow(reedsAt(dist), 0.58)); cBack = kind == 3;
}
// Corner i of a blade, k: its place on it. Its flat side turns a little towards the eye wherever it bends: a ribbon seen from its edge would vanish
vec3 reedVertex(int i, out vec2 k) {
    int r = i >> 1; float f = float(r) / float(cRows), s = cBack ? r == 0 ? 0.0 : 1.0 - 0.10 * float(cRows - r) : f, a; if (r == 0 && dot(brink, vec4(1.0)) == 0.0) s = 0.34 * smoothstep(5.0, 10.0, dist);          // further away the grass in front hides where they grow from
    a = cY.y * s; vec2 o = stem(a) * cY.x * s; vec3 c = cP + cT * o.x + vec3(0.0, o.y, 0.0), e = normalize(eyeOffset() - c), u = normalize(cross(cT * sin(a) + vec3(0.0, cos(a), 0.0), e) + 1e-5);
    float w = max(cY.z * (cBack ? (r == cRows - 1 ? 1.0 : 0.35) : (cRows > 1 ? 0.78 + 1.05 * f - 1.35 * f * f : 0.95) * (0.35 + 0.65 * abs(dot(u, cX)))), length(c) * 0.7 / (gbufferProjection[1][1] * viewHeight)); k = vec2(r == cRows ? 0.0 : (i & 1) == 0 ? -1.0 : 1.0, s); return c + u * (k.x * w);
}
