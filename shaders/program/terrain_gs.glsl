// Terrain geometry stage: hands every triangle on in packed form and plants grass on top of grass blocks
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/terrainpack.glsl"
layout(triangles) in;
#ifdef BLADES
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
#ifdef BLADES
uniform usampler3D voxelSampler;
uniform sampler2D noisetex;
#include "/lib/interact.glsl"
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
