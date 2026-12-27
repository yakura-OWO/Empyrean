// The combed meadow, included by terrain_gs.glsl in place of the usual grass. A, B, C: a piece of the top of a grass block, see terrain_ts.glsl. All pieces of a block share its
// blades: each has its number and its place in the block, whichever way that is cut up, so that nothing jumps when the cut changes
#include "/lib/meadow.glsl"
int picks[8]; float snow, gust, share, trod; vec2 wrap, gc, corner, lean0; vec3 centre, flow, sward; vec4 brink; bool cRound; float cFrom, seen, wide;
bool within(vec2 p) {
    vec2 a = A.xz - corner, b = B.xz - corner, c = C.xz - corner; vec3 e = vec3((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x), (c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x), (a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x));
    return all(greaterThan(e, vec3(-1e-6))) || all(lessThan(e, vec3(1e-6)));
}
// Blade n of the block stands somewhere in its own cell of a grid. The last ones to go with the distance have the lowest rank: the golden ratio spreads those evenly, noise keeps them out of rows
vec3 bladeHash(int n) { return hash33(vec3(gc + 0.5, float(n) + 3.0)); }
vec2 place(int n, vec3 h) { return (vec2(n % REED_GRID, n / REED_GRID) + 0.04 + 0.92 * fract(h.zx * 13.7)) / float(REED_GRID); }
float rank(int n) { vec2 c = vec2(n % REED_GRID, n / REED_GRID) + gc * float(REED_GRID); return fract(dot(c, vec2(0.7548777, 0.5698403)) + 0.55 * fract(sin(dot(mod(c, 97.0), vec2(12.9898, 78.233))) * 437.5453)); }
vec3 ground(vec2 at) { return vec3(corner.x + at.x, A.y - 0.02, corner.y + at.y); }
vec3 sprigHash(int n) { return hash33(vec3(gc.yx + float(n % 3) * 7.0, float(n / 3) * 5.0 + 23.0)); }
// Close by the fragment shader cuts every blade out of a slightly wider ribbon, so that it is round however few pieces that has. Further out it would be too thin for that
void reedSetup(int count, int room, float broad) {
    seen = dist / reedZoom(); wide = broad; cRound = seen < 7.0; cRows = clamp(int(sqrt((length(lean0) + 0.35) * 70.0 / max(seen, cRound ? 3.0 : 0.0)) + 0.5), 1, max(min(room / count / 2 - 1, 7), 1)); if (!cRound) cRows = min(cRows, (room / count - 1) / 2);
    cFrom = dot(brink, vec4(1.0)) == 0.0 ? 0.34 * smoothstep(5.0, 10.0, seen) : 0.0;          // further away the grass in front hides where they grow from
}
int grassSetup() {
    wrap = fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0); gc = mod(floor(centre.xz + wrap), 128.0); corner = centre.xz - 0.5; int side = int(v_host[0].x) - 1, n = 0, room = 24;
    brink = vec4(ivec4(side, side >> 1, side >> 2, side >> 3) & 1); snow = v_host[0].y; vec4 f = (v_comb[0] + v_comb[1] + v_comb[2]) / 3.0; flow = vec3(normalize(f.xy + 1e-5), f.z); gust = f.w;
    vec3 push = v_host[0].z > 0.5 ? iaPush(mid + vec3(0.0, 0.5, 0.0)) : vec3(0.0); trod = smoothstep(0.05, 0.45, length(push)); lean0 = meadowLean(mid.xz + wrap, flow, gust, push);
#ifdef SPRIGS
    int sown = int(v_host[0].w); if (sown != 0) for (int i = 0; i < 6 && n < 3; i++) if ((sown >> (i * 2) & 3) != 0 && within(sprigHash(i).xy)) { picks[n++] = 1000 + i; room -= 3; }
#endif
    // they get fewer with the distance, and wider. The last ones grow out of the ground, so none of them appears at once
    seen = dist / reedZoom(); share = reedShare(seen); int few = n, most = min(room / (seen < 3.5 ? 9 : seen < 6.0 ? 7 : seen < 14.0 ? 5 : 3), 8 - n); ivec2 a = ivec2(floor((min(A.xz, min(B.xz, C.xz)) - corner) * float(REED_GRID) + 1e-3)), b = min(ivec2(floor((max(A.xz, max(B.xz, C.xz)) - corner) * float(REED_GRID) - 1e-3)), REED_GRID - 1);
    for (int y = max(a.y, 0); y <= b.y; y++) for (int x = max(a.x, 0); x <= b.x; x++) { int i = y * REED_GRID + x; if (n - few < most && rank(i) < share && within(place(i, bladeHash(i)))) picks[n++] = i; }
    reedSetup(max(n - few, 1), room, pow(1.1 / share, 0.55));
    vec2 ts = v_sprite[0].zw * vec2(textureSize(gtexture, 0)) * 2.0; sward = toLinear(textureLod(gtexture, v_sprite[0].xy, log2(max(min(ts.x, ts.y), 1.0))).rgb) * toLinear(v_tint[0].rgb);
    return n;
}
// A tuft in place of the sprites of short or tall grass. v_host.w: which of its eight triangles this is, v_uv: the place on that
int tuftSetup() {
    wrap = fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0); gc = mod(floor(centre.xz + wrap), 128.0); brink = vec4(1.0); snow = v_host[0].y; flow = vec3(normalize(v_comb[0].xy + 1e-5), v_comb[0].z); gust = v_comb[0].w;
    vec3 push = v_host[0].z > 0.5 ? iaPush(centre + vec3(0.0, 0.5, 0.0)) : vec3(0.0), b; trod = smoothstep(0.05, 0.45, length(push)); lean0 = meadowLean(centre.xz + wrap, flow, gust, push);
    share = tuftBlades(dist / reedZoom()); int part = int(v_host[0].w) * 6, n = 0; b.xy = (v_uv[0] + v_uv[1] + v_uv[2]) / 3.0; b.z = 1.0 - b.x - b.y;
    if (dist < TUFT_NEAR * reedZoom()) { int i = b.x > b.y && b.x > b.z ? 0 : b.y > b.z ? 1 : 2; picks[n++] = 2000 + part + i * 2 + (b[(i + 1) % 3] > b[(i + 2) % 3] ? 1 : 0); }          // the six pieces differ in the order of these
    else for (int i = 0; i < 3 && float(i) < share; i++) picks[n++] = 2000 + part + i;
    reedSetup(n, 24, pow(6.0 / share, 0.55));
    vec2 as = vec2(textureSize(gtexture, 0)); vec4 sum = vec4(0.0); for (int i = 0; i < 16; i++) { vec4 t = texelFetch(gtexture, ivec2((v_sprite[0].xy + (vec2(float(i) + 0.5, float(i * 5 & 15) + 0.5) / 8.0 - 1.0) * v_sprite[0].zw) * as), 0); sum += vec4(toLinear(t.rgb), 1.0) * step(0.1, t.a); }
    sward = sum.rgb / max(luma(sum.rgb), 1e-3) * 0.29 * toLinear(v_tint[0].rgb); return n;          // the hue of the sprite, as bright as the ground
}
void grassItem(int j) {
    int n = picks[j] % 1000; float t = frameTimeCounter; vec3 h, k;
#ifdef SPRIGS
    if (picks[j] > 999 && picks[j] < 2000) {
        int what = int(v_host[0].w) >> (n * 2) & 3; k = sprigHash(n); vec3 p = ground(k.xy) + vec3(0.0, 0.02, 0.0), f = normalize(vec3(k.z - 0.5, 1.4, k.x - 0.5)), col = vec3(1.0); float size = 0.16;
        if (what == 1) { p.y += 0.06 + 0.20 * k.z * MEADOW_HEIGHT; col = fallColour(k.z); size = 0.095; }
        else if (what == 2) {           // carried by a stem of its own, as high as the grass around it
            size = 0.050 + 0.025 * fract(k.x * 7.3); vec2 w = lean0 * 0.62 + 0.05 * vec2(sin(t * 2.1 + k.x * TAU), cos(t * 1.7 + k.y * TAU)); float a = length(w); vec2 o = stem(a) * MEADOW_HEIGHT * (0.95 + 0.30 * k.z);
            p += vec3(w.x / max(a, 1e-3) * o.x, o.y, w.y / max(a, 1e-3) * o.x); f = normalize(f + vec3(w.x, 0.0, w.y)); col = k.y < 0.4 ? vec3(0.97, 0.96, 0.92) : k.y < 0.65 ? vec3(0.98, 0.84, 0.22) : k.y < 0.85 ? vec3(0.66, 0.52, 0.94) : vec3(0.95, 0.52, 0.66);
        } else { p += vec3(sin(t * 0.55 + k.x * 30.0) * 0.9 + sin(t * 1.3 + k.y * 20.0) * 0.25, 0.55 + 0.75 * k.z + 0.35 * sin(t * 0.8 + k.z * 25.0), cos(t * 0.47 + k.y * 30.0) * 0.9); f = normalize(-p); }
        leafCard(p, f, normalize(cross(f, vec3(k.x - 0.5, 0.1, k.y - 0.5) + 1e-3)), size * (0.8 + 0.4 * k.y), col, vec3(k.x, 1.0, what == 1 ? 0.3125 : what == 2 ? 0.375 : 0.5), vec3(0.0)); return;
    }
#endif
    // Kinds that grow together: 0 most of them, 1 short and broad, 2 the longest, 3 a few thin stalks that carry seeds and hardly give way
    h = bladeHash(n); k = hash33(vec3(gc.yx + 11.5, float(n) + 57.0)); vec2 at = place(n, h); vec3 p = ground(at); int kind = h.y < 0.62 ? 0 : h.y < 0.80 ? 1 : h.y < 0.988 ? 2 : 3;
    float l = MEADOW_HEIGHT * (kind == 1 ? 0.72 : kind == 2 ? 1.45 : kind == 3 ? 1.35 : 1.18) * (0.70 + 0.55 * k.x) * (0.80 + 0.40 * flow.z) * (1.0 - snow * mix(0.35, 0.95, smoothstep(0.25, 0.85, dist / MEADOW_DISTANCE)))          // further away it sinks into the snow
        * sat((share - rank(n)) * 9.0 / share) * (1.0 - smoothstep(0.82, 1.0, dist / MEADOW_DISTANCE));
    // neighbours lean alike and gather in locks, and no two sway together
    vec4 z = textureLod(noisetex, (p.xz + wrap) / 8.0, 0.0); vec2 w = lean0 * (kind == 3 ? 0.45 : kind == 1 ? 0.80 : 0.78 + 0.44 * h.z) + (z.ga - 0.5) * 0.9 + (k.yz - 0.5) * (0.45 + 1.7 * trod);          // trodden down they lie this way and that
    w += (0.05 + 0.10 * gust) * vec2(sin(t * (2.6 + 2.4 * h.x) + k.y * TAU), cos(t * (2.2 + 2.6 * k.x) + k.z * TAU));
    if (picks[j] > 1999) {          // of a tuft: they spread from its middle, and stand higher than the meadow
        h = hash33(vec3(gc + 0.5, float(n) + 701.0)); k = hash33(vec3(gc.yx + 11.5, float(n) + 757.0)); bool tall = v_oreHost[0].w > 0.5; float r = sqrt(h.z); vec2 o = vec2(cos(h.x * TAU), sin(h.x * TAU)) * r; kind = h.y < (tall ? 0.86 : 0.95) ? 2 : 3; p = centre + vec3(o.x * 0.36, -0.02, o.y * 0.36);
        l = MEADOW_HEIGHT * (tall ? 2.75 : 1.75) * (0.62 + 0.50 * k.x) * (1.0 - 0.30 * r) * (1.0 - snow * 0.35) * sat(share - float(n % 6)) * (1.0 - smoothstep(0.82, 1.0, dist / MEADOW_DISTANCE));
        w = lean0 * (kind == 3 ? 0.45 : 0.85) + o * (kind == 3 ? 0.25 : 0.75) + (k.yz - 0.5) * (0.55 + 1.7 * trod) + (0.05 + 0.10 * gust) * vec2(sin(t * (2.0 + 2.0 * h.x) + k.y * TAU), cos(t * (1.8 + 2.0 * k.x) + k.z * TAU));
    } else {
    vec4 o4 = brink * (1.0 - smoothstep(0.03, 0.30, vec4(1.0 - at.x, at.x, 1.0 - at.y, at.y))); vec2 out1 = o4.xz - o4.yw; w += (normalize(out1 + 1e-5) * (2.2 + 0.6 * h.x) - w * 0.7) * min(length(out1), 1.0) * (kind == 3 ? 0.4 : 1.0);          // at the edge of a step it hangs down over the side
    }
    float a = length(w); if (a > REED_LEAN * 0.95) { w *= REED_LEAN * 0.95 / a; a = REED_LEAN * 0.95; } l = min(l, REED_LONG); vec3 d = vec3(w.x, 0.0, w.y) / max(a, 1e-3);
    cCol = sward; cId = ID_BLADE; cShape = REED; cP = p; cN = vec3(0.0, 1.0, 0.0); cT = d; cReed = packReed(w, h.x, k.y, flow.z, snow, l, kind, gust); cX = normalize(vec3(-d.z, 0.0, d.x) + d * (k.y - 0.5) * 1.6 + 1e-4);
    cY = vec3(l, a, (kind == 3 ? 0.0028 : (kind == 1 ? 0.0098 : 0.0074) * (0.75 + 0.5 * k.z)) * wide); cBack = kind == 3;
    vec3 c = p + (d * sin(a * 0.4) + vec3(0.0, cos(a * 0.4), 0.0)) * l * 0.5; cY.z *= 0.35 + 0.65 * abs(dot(normalize(cross(d * sin(a * 0.6) + vec3(0.0, cos(a * 0.6), 0.0), eyeOffset() - c) + 1e-5), cX));
}
// Corner i of a blade, k: its place on it, across in units of its half width. Its flat side turns a little towards the eye wherever it bends: a ribbon seen from its edge would vanish
vec3 reedVertex(int i, out vec2 k) {
    int r = i >> 1; float h = (1.0 - cFrom) / float(cRows), f = float(r) / float(cRows), s = cFrom + h * float(r); if (!cRound && cBack && r < cRows) s = r == cRows - 1 ? 0.90 : 0.80 * float(r) / float(max(cRows - 2, 1));
    float a = cY.y * s; vec2 o = stem(a) * cY.x * s; vec3 c = cP + cT * o.x + vec3(0.0, o.y, 0.0), e = normalize(eyeOffset() - c), u = normalize(cross(cT * sin(a) + vec3(0.0, cos(a), 0.0), e) + 1e-5); float side = (i & 1) == 0 ? -1.0 : 1.0, px = length(c) * 0.7 / (gbufferProjection[1][1] * viewHeight), w;
    if (cRound) {          // room for the blade, and on one side for how far its arc bulges out between two corners
        float out1 = -dot(cT * cos(a) - vec3(0.0, sin(a), 0.0), u), bulge = 0.0625 * h * h * cY.x * cY.y * min(abs(out1) + h * cY.y, 1.0), shift = bulge * clamp(out1 * 4.0, -1.0, 1.0);
        w = max(cY.z * (cBack ? (s > 0.77 - h ? 1.0 : 0.30) : 1.0 - 0.20 * s - 0.80 * s * s * s + 0.6 * h * h), px) + 2.0 * bulge - abs(shift);
        side = side * w + shift; k = vec2(side / cY.z, s); return c + u * side;
    }
    w = max(cY.z * (cBack ? (r == cRows - 1 ? 1.0 : 0.35) : cRows > 1 ? reedWide(s, false) : 0.95), px); k = vec2(r == cRows ? 0.0 : side, s); return c + u * (k.x * w);
}
