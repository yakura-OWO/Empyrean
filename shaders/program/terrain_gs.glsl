// Terrain geometry stage: hands every triangle on in packed form, plants grass on grass blocks and lets leaf blocks sprout
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/terrainpack.glsl"
layout(triangles) in;
#if defined BLADES || defined SPRIGS
#define PLANTED
#define CARDS GRASS_DENSITY
// 3 + 3 * cards, at most 1024 components / 20. Every terrain triangle pays for the room reserved here: up to 27 it is cheap
#if GRASS_DENSITY <= 5
layout(triangle_strip, max_vertices = 18) out;
#elif GRASS_DENSITY <= 8
layout(triangle_strip, max_vertices = 27) out;
#elif GRASS_DENSITY <= 12
layout(triangle_strip, max_vertices = 39) out;
#else
layout(triangle_strip, max_vertices = 51) out;
#endif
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
out vec4 g0;
out vec4 g1;
out vec2 g2;
flat out uvec4 g3;
flat out uvec2 g4;
#ifdef PLANTED
uniform usampler3D voxelSampler;
uniform sampler2D noisetex;
#include "/lib/interact.glsl"
#ifdef SPRIGS
uniform sampler2D gtexture;
// Sprigs on one half of an open side of a leaf block
void sprout(vec3 a, vec3 b, vec3 c) {
    vec3 n = normalize(v_nrm[0]), mid = (a + b + c) / 3.0, base = fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; float dist = length(mid);
    if (dist > LEAF_DISTANCE) return;
    ivec3 v = ivec3(floor(mid + n * 0.4 + base));
    int up = any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, VOXEL_DIM)) ? 0 : int(texelFetch(voxelSampler, v, 0).r);
    bool inner = up == ID_LEAVES;           // side towards the next leaf block: only close by, where one can look into the crown
    if (inner ? dist > CROWN_NEAR * 0.6 : up != 0 && up != ID_PARTIAL && up < ID_EMISSIVE) return;
    vec3 own = floor(mid - n * 0.4 + base), d = mid - n * 0.4 + base - own - 0.5, cell = mod(own + floor(cameraPosition), 128.0) + n * vec3(0.21, 0.37, 0.43); float half1 = step(0.0, dot(d - n * dot(n, d), vec3(1.0, 0.41, 0.17))); cell += half1 * 0.17;
    float far1 = smoothstep(0.20, 0.80, dist / LEAF_DISTANCE), fade = 1.0 - smoothstep(0.78, 1.0, dist / LEAF_DISTANCE), t = frameTimeCounter;
    int kind = v_bid[0] == ID_NEEDLES ? 1 : v_bid[0] == ID_BLOSSOM ? 2 : 0, m = inner ? 2 : int(mix(float(min(CARDS, 8)), 3.0, far1) + 0.5);
    float hollow = 1.0 - smoothstep(CROWN_NEAR * 0.7, CROWN_NEAR, dist);
    if (hollow > 0.0 && half1 < 0.5 && dist < CROWN_NEAR * (inner ? 0.6 : 1.0)) {          // skeleton: every side has a branch from the middle of the block, those of neighbours meet on their common side
        vec3 w0 = own - base, side = mod(own + floor(cameraPosition), 128.0); ivec3 bv = ivec3(own - n); int behind = all(greaterThanEqual(bv, ivec3(0))) && all(lessThan(bv, VOXEL_DIM)) ? int(texelFetch(voxelSampler, bv, 0).r) : 0;
        vec3 from = w0 + 0.5 + (hash33(side + 13.0) - 0.5) * 0.36, at = hash33(mod(side + max(n, vec3(0.0)), 128.0) + abs(n) * 31.0 + 5.0) - 0.5, to = w0 + 0.5 + n * (inner ? 0.5 : 0.36) + (at - n * dot(at, n)) * (inner ? 0.40 : 0.56);
        if (!inner && (behind == ID_LOG || behind == ID_LOG_X || behind == ID_LOG_Z || behind == ID_BARK)) from = w0 + 0.5 - n * 0.5 + (from - w0 - 0.5) * 0.5;        // out of the trunk
        vec3 ax = (to - from) * 0.5, c0 = (from + to) * 0.5, sd = cross(ax, -c0); float len = length(ax); sd *= len / max(length(sd), 1e-4);        // turns around its own axis only, like a round stick would look
        vec3 nb = normalize(cross(ax, sd)); if (dot(nb, c0) > 0.0) { sd = -sd; nb = -nb; }
        g3 = packFlat(ID_SPRIG, 0u, nb, vec4(ax / len, 1.0), vec4(fract(dot(at, vec3(3.1, 7.7, 5.3))), 0.45, (inner ? 4.0 : 3.0) / 4.0, 0.0)); g4 = packSprite(v_sprite[2]);
        for (int i = 0; i < 4; i++) {
            vec2 q = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -0.5 : 0.5); vec3 w = c0 + ax * q.x + sd * q.y * hollow;
            g0 = vec4(w, v_lm[0].x); g1 = vec4(v_tint[0].rgb, v_lm[0].y); g2 = q; gl_Position = gl_ProjectionMatrix * vec4(sceneToView(w), 1.0); gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w; EmitVertex();
        }
        EndPrimitive(); m = min(m, 6);
    }
    if (dot(n, mid) > 0.35 * dist) return;         // seen from behind leaves only hide themselves
    vec2 as = vec2(textureSize(gtexture, 0)); vec4 sum = vec4(0.0), px[8];       // colours of the sprite
    for (int i = 0; i < 8; i++) { px[i] = texelFetch(gtexture, ivec2(floor((v_sprite[0].xy + (vec2(float(i) + 0.5, float(i * 5 & 7) + 0.5) / 4.0 - 1.0) * v_sprite[0].zw) * as)), 0); sum += vec4(px[i].rgb, 1.0) * step(0.1, px[i].a); }
    if (sum.a < 0.5) return;
    sum.rgb /= sum.a;
    for (int j = 0; j < m; j++) {
        vec3 h = hash33(cell * 1.7 + float(j) * 3.0 + 5.0), k = hash33(cell.zxy * 1.3 + float(j) * 5.0 + 71.0);
        vec2 e = fract(hash33(cell * 2.3 + 9.0).xy + float(j) * vec2(0.7548777, 0.5698403)); if (e.x + e.y > 1.0) e = 1.0 - e;        // evenly spread: chance alone leaves bald spots
        float o = inner ? -0.9 * h.z : mix(0.02 + 0.26 * h.z, 0.28 - 1.0 * pow((float(j) + h.z) / float(m), 1.4), hollow), out1 = sat(o + 0.72);        // close by they fill the block
        vec3 p = a + (b - a) * e.x + (c - a) * e.y + n * o;
        float size = (kind == 1 ? 0.41 : 0.39) * (0.75 + 0.5 * k.x) * mix(1.0, 1.55, far1) * fade, wind = (0.10 + 0.16 * rainStrength) * smoothstep(0.1, 0.8, v_lm[0].y);
        vec3 f = normalize(n * 0.55 + (k - 0.5) * 2.1 + vec3(sin(t * 1.9 + k.x * 40.0), cos(t * 1.4 + k.y * 40.0), sin(t * 1.6 + k.z * 40.0)) * wind);
        size *= smoothstep(0.30, 1.30, length(p)); if (size < 0.02) continue;          // nothing right in front of the eyes
        vec3 s = normalize(cross(abs(f.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), f)), u = cross(f, s);
        bool back = dot(f, p) > 0.0; if (back) f = -f;          // stays where it is while the camera moves, only drawn from its other side
        vec4 tx = px[int(k.y * 7.99)]; vec3 col = mix(sum.rgb, tx.a < 0.1 ? sum.rgb : tx.rgb, 0.45) * v_tint[0].rgb;
        g3 = packFlat(ID_SPRIG, 0u, normalize(n * 0.75 + f * 0.65), vec4(s, 1.0), vec4(k.z, out1, float(kind) / 4.0, 0.0)); g4 = packSprite(v_sprite[2]);
        for (int i = 0; i < 3; i++) {           // encloses the circle of the card
            vec2 q = i == 2 ? vec2(0.0, 2.0) : (i == 0) != back ? vec2(-1.7320508, -1.0) : vec2(1.7320508, -1.0); vec3 w = p + (s * q.x + u * q.y) * size;
            g0 = vec4(w, v_lm[0].x); g1 = vec4(col, v_lm[0].y); g2 = q;
            gl_Position = gl_ProjectionMatrix * vec4(sceneToView(w), 1.0); gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w; EmitVertex();
        }
        EndPrimitive();
    }
}
#endif
void vertexOut(vec3 p, vec2 uv) {
    g0 = vec4(p, v_lm[0].x); g1 = vec4(v_tint[0].rgb, v_lm[0].y); g2 = uv;
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(p), 1.0);
    gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w;
    EmitVertex();
}
#endif
void main() {
    vec3 a = v_scenePos[0], b = v_scenePos[1], c = v_scenePos[2]; uint grown = 0u;
#ifdef BLADES
    vec3 lo = min(a, min(b, c)), mid = (a + b + c) / 3.0, centre = lo + vec3(0.5, 0.0, 0.5); float dist = length(centre);
    if (v_bid[0] == ID_GRASS && v_nrm[0].y > 0.5 && abs(v_tint[0].r - v_tint[0].g) > 0.02 && dist < GRASS_DISTANCE) {
        ivec3 v = ivec3(floor(centre + vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5));
        int up = any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, VOXEL_DIM)) ? 1 : int(texelFetch(voxelSampler, v, 0).r);
        if (up == 0 || (up >= ID_EMISSIVE && up < ID_ORE)) grown = 1u;        // open above, or just a torch
    }
#endif
    for (int i = 0; i < 3; i++) {
        g0 = vec4(v_scenePos[i], v_lm[i].x); g1 = vec4(v_tint[i].rgb, v_lm[i].y); g2 = v_uv[i];
        g3 = packFlat(v_bid[2], grown, v_nrm[2], v_tangent[2], v_oreHost[2]); g4 = packSprite(v_sprite[2]);
        gl_Position = gl_in[i].gl_Position; EmitVertex();
    }
    EndPrimitive();
#ifdef SPRIGS
    if (isLeaves(v_bid[0])) { sprout(a, b, c); return; }
#endif
#ifdef BLADES
    if (grown == 0u) return;
    vec2 wrap = fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0), cell = floor(centre.xz + wrap);
    float far1 = smoothstep(0.25, 0.85, dist / GRASS_DISTANCE), fade = 1.0 - smoothstep(0.80, 1.0, dist / GRASS_DISTANCE), half1 = mid.x - centre.x + (mid.z - centre.z) * 0.37 > 0.0 ? 1.0 : 0.0, t = frameTimeCounter;
    int n = int(mix(float(CARDS), max(float(CARDS) * 0.34, 3.0), far1) + 0.5);
    for (int j = 0; j < n; j++) {
        vec3 h = hash33(vec3(cell + 0.5, float(j) * 2.0 + half1 + 3.0)), k = hash33(vec3(cell.yx + 11.5, float(j) * 2.0 + half1 + 57.0));
        float r = sqrt(h.x), ang = k.y * TAU; vec3 p = a * (1.0 - r) + b * (r * (1.0 - h.y)) + c * (r * h.y);
        vec4 nz = textureLod(noisetex, (p.xz + wrap) / 16.0, 0.0); vec3 push = dist < 14.0 ? iaPush(p + vec3(0.0, 0.5, 0.0)) : vec3(0.0);
        float tall = GRASS_HEIGHT * (0.62 + 0.62 * k.x) * (0.70 + 0.60 * nz.r) * fade * (1.0 - 0.55 * sat(-push.y * 1.8)), wide = (0.17 + 1.1 / float(CARDS)) * mix(1.0, 1.8, far1);
        vec3 s = vec3(cos(ang), 0.0, sin(ang)), f = vec3(-s.z, 0.0, s.x);
        vec2 lean = f.xz * (0.20 + 0.65 * k.z) + (nz.ga - 0.5) * 0.9;
        float gust = 0.5 + 0.5 * sin(dot(p.xz + wrap, vec2(0.30, 0.21)) - t * 1.5);
        lean += (vec2(0.16, 0.10) * (0.3 + gust) + vec2(sin(t * 2.3 + ang), cos(t * 1.9 + ang * 1.7)) * 0.035) * (1.0 + 1.8 * rainStrength);
        vec3 tip = vec3(lean.x * tall, tall, lean.y * tall) + vec3(push.x, 0.0, push.z) * 0.8;
        tip *= tall * 1.35 / max(length(tip), 1e-3) * step(1e-4, tall);       // blades bend, they do not stretch
        if (dot(cross(s, tip), -p) < 0.0) s = -s;       // towards the camera: terrain is drawn with back faces culled
        g3 = packFlat(ID_BLADE, 0u, normalize(cross(s, tip) + 1e-5), vec4(s, 1.0), vec4(h.z, far1, 0.0, 0.0)); g4 = packSprite(v_sprite[2]);
        p.y -= 0.02; s *= wide;
        vertexOut(p - s * 2.0, vec2(-0.5, 0.0)); vertexOut(p + s * 2.0, vec2(1.5, 0.0)); vertexOut(p + tip * 2.0, vec2(0.5, 2.0));        // just encloses the card
        EndPrimitive();
    }
#endif
}
