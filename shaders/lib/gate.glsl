#ifndef GATE_GLSL
#define GATE_GLSL
// Portals as windows. A shader only ever knows the world the player is in, so the place behind a portal is invented: columns of blocks made of
// noise, which one ray per pixel walks over. It starts on the surface of the portal, so the view shifts like that through a real window.
// Before including: GATE_NETHER, GATE_OVERWORLD, GATE_END: the places this program needs
#define PLACE_NETHER 0
#define PLACE_OVERWORLD 1
#define PLACE_ISLAND 2      // the End from above, laid out like the real one: ten towers in a ring of 42 blocks
#define PLACE_ISLETS 3      // small islands far out
#define GK_ROCK 1
#define GK_LAVA 2
#define GK_GLOW 3
#define GK_GRASS 4
#define GK_SAND 5
#define GK_STONE 6
#define GK_SNOW 7
#define GK_WATER 8
#define GK_LOG 9
#define GK_LEAF 10
#define GK_END 11
#define GK_OBSIDIAN 12
#define GK_BEDROCK 13
uniform sampler2D colortex9;            // the exposure of the last frame, see bloom.glsl
const float GATE_SEA = -4.0, GATE_LAVA = -11.0, GATE_RING = 42.0;
#define GN(p) textureLod(noisetex, (p) / 256.0, 0.0)
// Tower k of the ten. xy: where, z: how far it rises above the island, w: radius. The game gives them these heights and widths, only their order differs from world to world
vec4 gateTower(float k) { float q = mod(k * 7.0 + 3.0, 10.0), a = k * TAU / 10.0; return vec4(GATE_RING * vec2(cos(a), sin(a)), 15.0 + q * 3.0, 2.0 + floor(q / 3.0)); }

// One column: solid from below up to gTop, and once more from gLow to gHigh. w: its middle. The portal stands at 0
float gTop, gLow, gHigh; int gKind, gKind2;
void gateColumn(vec2 w, int place, vec2 seed) {
    float r = length(w); gTop = -1e3; gLow = gHigh = 1e3; gKind = gKind2 = GK_ROCK; vec2 s = w + seed;
#ifdef GATE_NETHER
    if (place == PLACE_NETHER) {
        vec4 a = GN(s * 0.85), e = GN(s * 3.7 + 40.0); float cap = 1.0 + max(r - 20.0, 0.0) * 0.22, h = mix(-22.0, (a.g - 0.4) * 9.0 + smoothstep(15.0, 60.0, r) * 8.0, smoothstep(0.56, 0.72, a.r));
        float open = smoothstep(0.60, 0.88, abs(w.y) / r); h = mix(h, min(h, (a.a - 0.5) * 24.0 - 13.5), open);          // straight ahead lies the sea of lava, the rock keeps to the sides
        h = mix(0.0, min(h, cap), smoothstep(3.0, 19.0, r + (a.g - 0.5) * 17.0 + (a.r - 0.5) * 9.0 + (e.g - 0.5) * 17.0));          // down to the sea over ledges, with notches every few blocks: slow noise alone draws straight edges
        h = min(h + (e.r - 0.47) * 5.0 * smoothstep(3.0, 8.0, r), cap);
        h = mix(h, 70.0, smoothstep(0.86, 0.94, a.r) * smoothstep(15.0, 20.0, r) * (1.0 - open));          // pillars that carry the roof
        gTop = floor(h + 0.5); if (r < 3.5) gTop = 0.0;
        float roof = 31.0 + (a.g - 0.5) * 12.0 - 21.0 * smoothstep(0.74, 0.96, a.a) * smoothstep(8.0, 20.0, r);
        if (a.g > 0.85 && r > 7.0) { roof -= 5.0 + 14.0 * (a.g - 0.85); gKind2 = GK_GLOW; }
        gLow = floor(max(roof, mix(25.0, 10.0, smoothstep(13.0, 24.0, r)))); if (gTop <= GATE_LAVA) { gTop = GATE_LAVA; gKind = GK_LAVA; }
        // lava that falls from the roof, two blocks wide. On a grid that also fits the larger steps far away
        vec2 c = floor(s / 36.0), at = c * 18.0 + 3.0 + 2.0 * floor(fract(hash12(c + 3.1) * vec2(1.0, 97.0)) * 6.0); if (r > 13.0 && floor(s * 0.5) == at) { gTop = 1e3; gKind = GK_LAVA; }
    }
#endif
#ifdef GATE_OVERWORLD
    if (place == PLACE_OVERWORLD) {
        vec2 c = floor(s / 7.0), at; float k = hash12(c + 11.0); at = c * 7.0 + 2.5 + floor(fract(vec2(k * 61.0, k * 173.0)) * 3.0); vec2 v = abs(s - at);
        bool tree = k < 0.42 && max(v.x, v.y) < 2.6 && length(at - seed) > 12.5; vec2 g = tree ? at : s; float rg = length(g - seed);         // everything of a tree stands on the ground of its trunk
        vec4 a = GN(g * 0.42); float h = (a.r - 0.42) * 22.0 + (a.a - 0.5) * 4.0; h = min(h, 1.0 + max(rg - 18.0, 0.0) * 0.20) + smoothstep(55.0, 130.0, rg) * sq(sat(a.g * 1.4 - 0.2)) * 46.0;
        h = floor(mix(h, 0.0, smoothstep(12.0, 6.0, rg)) + 0.5); gTop = h; gKind = h > 27.0 ? GK_SNOW : h > 17.0 ? GK_STONE : h <= GATE_SEA + 1.0 ? GK_SAND : GK_GRASS;
        if (tree && gKind == GK_GRASS) {
            float up = 4.0 + floor(k * 7.0), d = max(v.x, v.y), e = v.x + v.y; if (d < 0.6) { gTop = h + up; gKind = GK_LOG; }
            gKind2 = GK_LEAF; if (e < 3.6) { gLow = h + up - 1.0; gHigh = h + up + (e < 1.6 ? 3.0 : 1.0); if (d < 0.6) gLow = gTop; }
        }
        if (gTop <= GATE_SEA) { gTop = GATE_SEA; gKind = GK_WATER; }
    }
#endif
#ifdef GATE_END
    if (place == PLACE_ISLAND || place == PLACE_ISLETS) {
        vec4 a = GN(place == PLACE_ISLAND ? w * 0.9 : (w + seed) * 0.62); gKind2 = GK_END; float in1 = place == PLACE_ISLAND ? 1.0 - r / (92.0 + (a.r - 0.5) * 44.0) : 0.0, in2 = place == PLACE_ISLETS ? (a.r - 0.64) * 3.0 * smoothstep(12.0, 26.0, r) : 0.0;
        if (in1 > 0.0) {
            gHigh = floor(1.5 + (a.g - 0.5) * 5.0 * smoothstep(0.0, 0.3, in1) - 2.0 * smoothstep(0.12, 0.0, in1)); gLow = floor(-3.0 - 17.0 * sqrt(in1) - 7.0 * a.a);
            if (abs(r - GATE_RING) < 6.5) { vec4 v = gateTower(floor(atan(w.y, w.x) / TAU * 10.0 + 0.5)); if (length(w - floor(v.xy) - 0.5) < v.w + 0.4) { gHigh = v.z; gKind2 = GK_OBSIDIAN; } }
            if (r < 3.6) { gKind2 = GK_BEDROCK; gHigh = r < 0.8 ? 6.0 : r < 2.7 ? 2.0 : 3.0; }
        } else if (in2 > 0.0) { float y = floor((a.g - 0.45) * 46.0); gHigh = y + floor(a.g * 2.0); gLow = floor(y - 1.0 - 15.0 * in2 - 3.0 * a.a); }
        else gLow = gHigh = 1e3;
    }
#endif
}

// Round the whole sphere without a seam: a sky made of the faces of a cube shows their edges as straight lines
float gateMist(vec3 d, vec3 w, float k, float o, vec4 ch) { return w.x * dot(GN(d.yz * k + o), ch) + w.y * dot(GN(d.zx * k + o + 83.0), ch) + w.z * dot(GN(d.xy * k + o + 167.0), ch); }
vec3 gateStars(vec3 d) {
    vec3 w = d * d, col = vec3(0.010, 0.004, 0.020); w *= w; w /= w.x + w.y + w.z; float n = gateMist(d, w, 40.0, 0.0, vec4(1.0, 0.0, 0.0, 0.0)) * gateMist(d, w, 83.0, 50.0, vec4(0.0, 0.0, 0.0, 1.0));
    col += mix(vec3(0.10, 0.02, 0.20), vec3(0.03, 0.16, 0.20), gateMist(d, w, 27.0, 120.0, vec4(0.0, 1.0, 0.0, 0.0))) * smoothstep(0.10, 0.65, n) * 0.55;
    for (int i = 0; i < 3; i++) {
        float k = 15.0 + 12.0 * float(i), r = clamp(k * 2.4 / viewHeight, 0.03, 0.3); vec3 c = floor(d * k), h = hash33(c + 1.7 + float(i) * 5.0); if (h.x < 0.42) continue;
        vec3 s = normalize(c + 0.2 + 0.6 * hash33(c + 23.9)) * k, f = abs(s - c - 0.5); if (max(f.x, max(f.y, f.z)) > 0.5 - 1.5 * r) continue;          // it would be cut off at the edge of its cell
        s -= d * k; col += mix(vec3(0.45, 0.95, 0.90), vec3(0.85, 0.50, 1.0), h.y) * exp(-dot(s, s) / (r * r)) * sq((h.x - 0.42) / 0.58) * min(0.07 / r, 1.6);
    }
    return col;
}
vec3 gateSky(vec3 o, vec3 d, vec3 sun) {
    float y = max(d.y, 0.0), g = sat(dot(d, sun)); vec3 c = mix(vec3(0.55, 0.72, 0.92), vec3(0.10, 0.27, 0.68), 1.0 - exp(-y * 3.2)); c += vec3(1.0, 0.80, 0.50) * (0.16 * pow4(g) + 2.0 * smoothstep(0.9993, 0.9997, g));
    if (d.y > 0.02) { vec2 p = (o.xz + d.xz * (95.0 / d.y)) * 0.34 + frameTimeCounter * 0.35; float n = GN(p).r * 0.62 + GN(p * 3.1 + 40.0).g * 0.27 + GN(p * 7.7).a * 0.11, m = smoothstep(0.52, 0.74, n); c = mix(c, mix(vec3(1.0, 0.98, 0.95), vec3(0.62, 0.70, 0.82), smoothstep(0.62, 0.95, n)), m * smoothstep(0.02, 0.14, d.y)); }
    return c;
}

// What the ray from o along d meets, in the brightness it has on the screen. o: on the portal, y above its lower edge
vec3 gateView(vec3 o, vec3 d, int place, vec2 seed) {
    const vec3 sun = normalize(vec3(0.62, 0.66, 0.42)); float high = place == PLACE_NETHER ? 1e4 : place == PLACE_OVERWORLD ? 40.0 : 44.0, reach = place == PLACE_NETHER ? 95.0 : 190.0, fine1 = place == PLACE_NETHER ? 30.0 : place == PLACE_OVERWORLD ? 34.0 : place == PLACE_ISLETS ? 60.0 : 110.0;
    d += vec3(lessThan(abs(d), vec3(1e-4))) * 1e-4; vec3 from = o, dir = d, n = vec3(0.0), hitN = n; float t = 0.0, size = 1.0, T = 1e4, lit = 1.0, ao = 1.0, floor1 = -1e3, foot = 0.0; int kind = 0, stage = 0, left = 0;
    if (o.y > high) t = d.y < 0.0 ? (o.y - high) / -d.y : 1e4;
    else if (place <= PLACE_OVERWORLD && o.y > 1.0) {          // nothing but air around the portal: no need to walk there
        float R = place == PLACE_NETHER ? 12.0 : 8.0, A = dot(d.xz, d.xz), B = dot(o.xz, d.xz), C = dot(o.xz, o.xz) - R * R;
        if (C < 0.0) t = max(min((sqrt(B * B - A * C) - B) / A, d.y < 0.0 ? (o.y - 1.0) / -d.y : (24.0 - o.y) / d.y) - 0.01, 0.0);
    }
    vec3 p = o + d * t; vec2 c = floor(p.xz), go = sign(dir.xz), inv = 1.0 / abs(dir.xz), next = t + ((c + max(go, 0.0)) - p.xz) * go * inv;
    // one loop, one call of gateColumn: first the way to what is seen, then the way from there to the sun, then the four neighbours that shade a corner
    for (int i = 0; i < 190 && t < reach + float(stage) * 1e4; i++) {
        if (stage == 2) {
            vec2 e = left == 0 ? vec2(1.0, 0.0) : left == 1 ? vec2(-1.0, 0.0) : left == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0), f = fract(p.xz); gateColumn(c + 0.5 + e, place, seed); float near1 = e.x + e.y > 0.0 ? 1.0 - dot(f, e) : dot(f, -e);
            if (gTop > p.y + 0.5 || gLow < p.y + 0.5 && gHigh > p.y + 0.5) ao *= mix(0.42, 1.0, sqrt(sat(near1 / 0.85)));
            if (++left > 3) break; continue;
        }
        gateColumn((c + 0.5) * size, place, seed); float t1 = min(next.x, next.y), y0 = from.y + dir.y * t, y1 = from.y + dir.y * t1; int hit = 0; float at = t; vec3 m = n;
        if (gHigh > gLow) {
            if (y0 > gLow && y0 < gHigh) hit = gKind2;
            else if (y0 >= gHigh && y1 < gHigh) { hit = gKind2; at = (gHigh - from.y) / dir.y; m = vec3(0.0, 1.0, 0.0); }
            else if (y0 <= gLow && y1 > gLow) { hit = gKind2; at = (gLow - from.y) / dir.y; m = vec3(0.0, -1.0, 0.0); }
        }
        if (hit == 0) { if (y0 < gTop) hit = gKind; else if (y1 < gTop) { hit = gKind; at = (gTop - from.y) / dir.y; m = vec3(0.0, 1.0, 0.0); } }
        if (hit != 0) {
            if (stage == 1) { lit = 0.0; stage = 2; } else { kind = hit; T = at; hitN = m; foot = floor1; }
            if (stage == 0 && kind != GK_LAVA && kind != GK_WATER && T < 60.0) {
                p = o + d * T;
#ifdef GATE_OVERWORLD
                if (place == PLACE_OVERWORLD && dot(hitN, sun) > 0.0) { stage = 1; left = 13; from = p + hitN * 0.01; dir = sun; n = vec3(0.0); t = 0.0; size = 1.0; c = floor(from.xz); go = sign(dir.xz); inv = 1.0 / abs(dir.xz); next = ((c + max(go, 0.0)) - from.xz) * go * inv; continue; }
#endif
                stage = 2;
            }
            if (stage != 2 || hitN.y < 0.5) break;
            c = floor(p.xz); left = 0; continue;
        }
        if (stage == 1 && --left < 0) { if (hitN.y < 0.5) break; stage = 2; left = 0; c = floor(p.xz); continue; }
        floor1 = gTop; bool x = next.x < next.y; t = t1; if (stage == 0 && dir.y > 0.0 && from.y + dir.y * t > high) break;
        if (x) { next.x += inv.x * size; c.x += go.x; n = vec3(-go.x, 0.0, 0.0); } else { next.y += inv.y * size; c.y += go.y; n = vec3(0.0, 0.0, -go.y); }
        if (stage == 0 && size < (place == PLACE_NETHER ? 2.0 : 4.0) && t > fine1 * size && mod(x ? c.x - min(go.x, 0.0) : c.y - min(go.y, 0.0), 2.0) == 0.0) { size *= 2.0; vec2 q = from.xz + dir.xz * t - n.xz * 0.01; c = floor(q / size); next = t + ((c + max(go, 0.0)) * size - q) * go * inv; }         // far away in larger steps, from an edge that both grids share
    }
    if (place == PLACE_NETHER && kind == 0 && d.y < 0.0) { T = (o.y - GATE_LAVA) / -d.y; kind = GK_LAVA; hitN = vec3(0.0, 1.0, 0.0); }          // the sea has no end
    p = o + d * T; vec3 N = hitN, col = vec3(0.0); vec2 q = abs(N.y) > 0.5 ? p.xz : abs(N.x) > 0.5 ? p.zy : p.xy; vec3 cell = floor(p - N * 0.01); float px = T * 1.4 / viewHeight, near1 = 1.0 - smoothstep(0.02, 0.10, px), close = 1.0 - smoothstep(0.004, 0.020, px);
    vec4 a = GN(q * 9.0 + cell.y * 3.0), b = GN(q * 31.0); float own = hash12(cell.xz + cell.y * 17.0 + 5.0), tone = 0.84 + 0.32 * own * 0.5 + (a.g - 0.5) * 0.55 + (b.a - 0.5) * 0.45 * near1; tone *= 1.0 + (GN(q * 150.0 + cell.y * 5.0).g - 0.5) * 1.1 * close;
    if (N.y == 0.0 && kind != 0) ao *= mix(0.45, 1.0, sat((p.y - foot) / 0.9));
#ifdef GATE_NETHER
    if (place == PLACE_NETHER) {
        float y = p.y - GATE_LAVA; vec3 haze = mix(vec3(0.085, 0.026, 0.022), vec3(0.42, 0.135, 0.040), exp(-max(o.y + d.y * min(T, 55.0) - GATE_LAVA, 0.0) / 9.0));
        if (kind == GK_LAVA) {
            bool fall = N.y < 0.5; vec2 u = fall ? vec2(q.x * 26.0, q.y * 5.0 + frameTimeCounter * 9.0) : p.xz * 5.0 + frameTimeCounter * vec2(0.5, 0.3); float f = mix(GN(u).g * 0.65 + GN(u * 2.7 + 19.0).a * 0.35, 0.47, smoothstep(30.0, 110.0, T)); col = mix(vec3(1.60, 0.62, 0.10), vec3(0.42, 0.055, 0.010), smoothstep(0.42, 0.66, f) * (fall ? 0.6 : 1.0));
        } else if (kind == GK_GLOW) col = vec3(1.70, 0.92, 0.27) * (0.35 + 1.0 * a.g) * (0.55 + 0.9 * b.a);
        else if (kind != 0) {
            float crack = smoothstep(0.055, 0.0, abs(a.a - 0.5)) * near1; col = mix(vec3(0.250, 0.095, 0.078), vec3(0.160, 0.108, 0.100), a.r) * tone * (1.0 - 0.60 * crack);
            col *= (vec3(0.70, 0.50, 0.45) * (0.72 + 0.28 * N.y + 0.12 * N.x) + vec3(2.9, 1.15, 0.36) * exp(-max(y, 0.0) / 9.0) * (0.70 - 0.40 * N.y)) * ao;
        }
        return mix(haze, col, kind == 0 ? 0.0 : kind == GK_LAVA || kind == GK_GLOW ? exp(-T / 62.0) : exp(-T / 52.0) * (1.0 - smoothstep(58.0, 92.0, T)));
    }
#endif
#ifdef GATE_OVERWORLD
    if (place == PLACE_OVERWORLD) {
        vec3 sky = gateSky(o, d, sun); if (kind == 0) return sky; float fine = 1.0 + (b.g - 0.5) * 0.9 * near1, air = o.y > 20.0 ? 260.0 : 125.0;
        if (kind == GK_WATER) { vec2 w = (GN(p.xz * 13.0 + frameTimeCounter * 2.0).ga - 0.5) * 0.10 * near1; vec3 r = normalize(reflect(d, normalize(vec3(w.x, 1.0, w.y)))); col = mix(vec3(0.020, 0.105, 0.135), gateSky(p, r, sun), 0.04 + 0.90 * pow5(1.0 - sat(-d.y))); }
        else {
            vec3 grass = vec3(0.125, 0.265, 0.040) * mix(vec3(1.25, 1.02, 0.80), vec3(0.85, 1.0, 1.1), GN(p.xz * 2.0).r), soil = vec3(0.225, 0.135, 0.075);
            if (kind == GK_GRASS) col = N.y > 0.5 || fract(p.y) > 0.80 + 0.16 * (b.g - 0.5) && cell.y >= floor(p.y) && foot < cell.y + 0.5 && p.y > foot && fract(p.y) > 0.72 ? grass : soil;
            else if (kind == GK_SAND) col = vec3(0.66, 0.56, 0.36); else if (kind == GK_STONE) col = vec3(0.30, 0.30, 0.31); else if (kind == GK_SNOW) col = vec3(0.86, 0.90, 0.95);
            else if (kind == GK_LOG) col = vec3(0.165, 0.105, 0.058) * (0.7 + 0.8 * GN(vec2(q.x * 60.0, q.y * 7.0)).g); else col = mix(vec3(0.080, 0.195, 0.026), vec3(0.140, 0.240, 0.038), a.g) * mix(1.0, 0.25 + 1.45 * smoothstep(0.30, 0.70, GN(q * 95.0 + cell.y * 9.0).g * 0.7 + b.g * 0.3), near1);
            col *= tone * fine; col *= vec3(2.05, 1.80, 1.45) * lit * sat(dot(N, sun)) + vec3(0.34, 0.44, 0.60) * (0.70 + 0.30 * N.y) * ao;
        }
        return mix(sky, col, exp(-sq(T / air)) * (1.0 - smoothstep(150.0, 185.0, T)));
    }
#endif
#ifdef GATE_END
    vec3 sky = kind == 0 || place == PLACE_ISLETS ? gateStars(d) : vec3(0.0); col = sky;
    if (kind != 0) {
        vec3 al = kind == GK_OBSIDIAN ? vec3(0.030, 0.020, 0.050) * (0.6 + 0.8 * a.g) : kind == GK_BEDROCK ? vec3(0.09) * (0.4 + 1.2 * a.g) : vec3(0.66, 0.67, 0.40); float rim = pow4(1.0 - sat(-dot(d, N)));
        vec3 e = al * tone * (vec3(0.66, 0.62, 0.68) * (0.56 + 0.44 * N.y + 0.10 * N.x) + vec3(0.30, 0.10, 0.42) * sat(-N.y)) * ao + vec3(0.10, 0.05, 0.16) * rim * (kind == GK_OBSIDIAN ? 1.0 : 0.35); col = mix(vec3(0.055, 0.026, 0.085), e, exp(-T / 120.0)); if (place == PLACE_ISLETS) col = mix(sky, col, 1.0 - smoothstep(95.0, 180.0, T));
    }
    if (place == PLACE_ISLAND) for (int k = 0; k < 10; k++) {          // crystals on the towers
        vec4 w = gateTower(float(k)); vec3 v = vec3(w.x, w.z + 1.8 + 0.3 * sin(frameTimeCounter * 1.7 + float(k)), w.y) - o; float s = dot(v, d); if (s < 0.0 || s > T + 1.5) continue;
        float m = dot(v, v) - s * s; col += vec3(1.0, 0.42, 0.92) * (1.5 * exp(-m * 2.2) + 0.030 / (0.25 + m)) * exp(-s / 160.0);
    }
#endif
    return col;
}

// In the light of the scene: the same brightness on the screen whatever the eye is adapted to
float gateGain() { float e = texelFetch(colortex9, ivec2(1), 0).a * EXPOSURE; return 1.0 / clamp(e > 0.0 && e < 1e3 ? e : 1.0, 0.05, 4.0); }
#endif
