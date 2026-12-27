// Cuts the top of grass blocks close to the camera into small triangles: the geometry stage grows a few blades of the meadow on each of them, which would be too few on a whole block.
// Everything else passes through, apart from what cannot be seen: leaving that out here is worth as much as the stage costs
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/terrainpack.glsl"
#ifdef TCS
layout(vertices = 3) out;
in vec2 v_uv[];
in vec2 v_lm[];
in vec4 v_tint[];
in vec3 v_nrm[];
in vec3 v_scenePos[];
flat in int v_bid[];
flat in vec4 v_sprite[];
in vec4 v_tangent[];
flat in vec4 v_oreHost[];
out vec2 t_uv[];
out vec2 t_lm[];
out vec4 t_tint[];
out vec3 t_nrm[];
out vec3 t_scenePos[];
out int t_bid[];
out vec4 t_sprite[];
out vec4 t_tangent[];
out vec4 t_oreHost[];
bool hidden() {          // outside of the picture, or it shows its back
    vec4 a = gl_in[0].gl_Position, b = gl_in[1].gl_Position, c = gl_in[2].gl_Position; vec3 w = vec3(a.w, b.w, c.w), x = vec3(a.x, b.x, c.x), y = vec3(a.y, b.y, c.y);
    return determinant(mat3(x, y, w)) <= 0.0 || all(lessThan(x, -w)) || all(greaterThan(x, w)) || all(lessThan(y, -w)) || all(greaterThan(y, w));
}
#ifdef COMBED
uniform sampler2D noisetex;
uniform usampler3D voxelSampler;
#include "/lib/voxel.glsl"
#include "/lib/season.glsl"
#include "/lib/meadow.glsl"
#include "/lib/interact.glsl"
// What all blades of a block have in common is worked out here, once, and not again for every piece of it
out vec4 t_comb[];          // see meadowFlow, and the gust
out vec4 t_host[];          // only that of the first corner counts: Iris 1.12.5 places "patch out" on top of the other outputs when it translates for Vulkan. x: 0 no grass, else 1 + the sides on which the ground falls away. y: snow. z: somebody walks here. w: things of the season, two bits each
int voxelAt(ivec3 v) { return any(lessThan(v, ivec3(0))) || any(greaterThanEqual(v, VOXEL_DIM)) ? 0 : int(texelFetch(voxelSampler, v, 0).r); }
bool away(vec3 p, float r) { vec4 c = gl_ProjectionMatrix * vec4(sceneToView(p), 1.0); return any(greaterThan(abs(c.xy), vec2(c.w) + r * (1.1 + abs(vec2(gl_ProjectionMatrix[0][0], gl_ProjectionMatrix[1][1]))))); }
#ifdef SPRIGS
// Up to six small things grow or lie on a block: 1 a fallen leaf, 2 a flower, 3 a firefly
int sown(ivec3 v, vec2 gc) {
    vec4 w = seasonWeights() * seasonal; int all1 = 0;
    for (int h = 0; h < 2; h++) {
        vec3 s = hash33(vec3(gc, float(h) * 3.0 + 9.0)); int what = 0, extra = 1;
        if (w.z > 0.15) {          // below trees
            ivec3 d = ivec3(sign(s.x - 0.5), 0, sign(s.y - 0.5)); for (int i = 2; i < 11 && what == 0; i++) if (voxelAt(v + d * (i & 1) + ivec3(0, i, 0)) == ID_LEAVES) what = 1;
            extra = w.z > 0.6 ? 3 : 2;
        } else if (w.x > 0.4 && s.x < 0.13) what = 2;
        else if (w.y > 0.4 && s.x < 0.070 && h > 0 && sunDirW.y < -0.04) what = 3;
        for (int j = 0; j < extra; j++) all1 |= what << (h * 6 + j * 2);
    }
    return all1;
}
#endif
#endif
bool bare(int id) { return id != ID_GRASS && id < 100 && !isLeaves(id); }          // nothing ever grows out of it
void main() {
    gl_out[gl_InvocationID].gl_Position = gl_in[gl_InvocationID].gl_Position;
    t_uv[gl_InvocationID] = v_uv[gl_InvocationID];
    t_lm[gl_InvocationID] = v_lm[gl_InvocationID];
    t_tint[gl_InvocationID] = v_tint[gl_InvocationID];
    t_nrm[gl_InvocationID] = v_nrm[gl_InvocationID];
    t_scenePos[gl_InvocationID] = v_scenePos[gl_InvocationID];
    t_bid[gl_InvocationID] = v_bid[gl_InvocationID];
    t_sprite[gl_InvocationID] = v_sprite[gl_InvocationID];
    t_tangent[gl_InvocationID] = v_tangent[gl_InvocationID];
    t_oreHost[gl_InvocationID] = v_oreHost[gl_InvocationID];
#ifdef COMBED
    vec2 cam = fract(cameraPosition.xz), wrap = cam + mod(floor(cameraPosition.xz), 128.0); vec3 mid = (v_scenePos[0] + v_scenePos[1] + v_scenePos[2]) / 3.0, centre = vec3(floor(mid.x + cam.x) - cam.x + 0.5, mid.y, floor(mid.z + cam.y) - cam.y + 0.5);
    bool tuft = v_bid[0] == ID_TUFT; if (tuft) { centre = v_oreHost[0].xyz - vec3(0.0, 0.5, 0.0); t_uv[gl_InvocationID] = vec2(gl_InvocationID == 0, gl_InvocationID == 1); }
    float dist = length(centre); bool lawn = v_bid[0] == ID_GRASS && v_nrm[0].y > 0.5 && isTinted(v_tint[0].rgb) && dist < SWARD_END && !away(centre, 1.7); t_comb[gl_InvocationID] = vec4(1.0, 0.0, 0.0, 0.0);
    if (lawn || tuft) { vec2 q = (tuft ? centre.xz : v_scenePos[gl_InvocationID].xz) + wrap; t_comb[gl_InvocationID] = vec4(meadowFlow(q), meadowGust(q) * smoothstep(0.1, 0.8, v_lm[gl_InvocationID].y) * MEADOW_WIND); }
#endif
#ifdef COMBED
    t_host[gl_InvocationID] = vec4(0.0);
#endif
    if (gl_InvocationID == 0) {
        float n = 1.0;
#ifdef COMBED
        vec4 host = vec4(0.0);
        if (tuft) {          // short or tall grass: two crossed sprites, each seen from both sides, make eight triangles. Every one of them grows its share of the tuft
            n = 0.0; if (v_oreHost[0].w < 1.5 && dist < MEADOW_DISTANCE && !away(centre, 2.2)) {
                vec3 a = v_scenePos[0], b = v_scenePos[1], c = v_scenePos[2], o = cross(b - a, c - a); float part = (o.x > 0.0 ? 1.0 : 0.0) + (o.z > 0.0 ? 2.0 : 0.0) + (mid.y * 2.0 > min(a.y, min(b.y, c.y)) + max(a.y, max(b.y, c.y)) ? 4.0 : 0.0);
                host = vec4(1.0, snowAmount() * smoothstep(0.80, 0.95, v_lm[0].y), dist < 15.0 ? 1.0 : 0.0, part); n = dist < TUFT_NEAR * reedZoom() ? 2.0 : 1.0;
            }
        }
        if (lawn) {
            ivec3 v = ivec3(floor(centre + vec3(0.0, 0.5, 0.0) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5)), b = v - ivec3(0, 1, 0); bool near1 = all(greaterThanEqual(b, ivec3(1))) && all(lessThan(v, VOXEL_DIM - 1)); int up = near1 ? voxelAt(v) : 1;
            if (up == 0 || (up >= ID_EMISSIVE && up < ID_ORE && up != VX_CAMPFIRE && up != VX_CAMPFIRE + 1 && up != VX_EGG)) {          // open above, or just a torch
                int side = 0; if (dist < MEADOW_DISTANCE * 0.8 && voxelAt(b) != 0) side = (voxelAt(b + ivec3(1, 0, 0)) == 0 ? 1 : 0) + (voxelAt(b - ivec3(1, 0, 0)) == 0 ? 2 : 0) + (voxelAt(b + ivec3(0, 0, 1)) == 0 ? 4 : 0) + (voxelAt(b - ivec3(0, 0, 1)) == 0 ? 8 : 0);
                float snow = snowAmount() * smoothstep(0.80, 0.95, v_lm[0].y); if (snow > 0.0) snow *= openSky(underRoof(centre, vec3(0.0, 1.0, 0.0)));
                bool feet = false; if (dist < 15.0) for (int i = 0; i < 5 && !feet; i++) { vec3 p = iaPush(centre + 0.5 * vec3(i == 1 ? 1.0 : i == 2 ? -1.0 : 0.0, 1.0, i == 3 ? 1.0 : i == 4 ? -1.0 : 0.0)); feet = dot(p, p) > 1e-6; }
                host = vec4(1 + side, snow, feet ? 1.0 : 0.0, 0.0); n = reedCuts(dist / reedZoom());
#ifdef SPRIGS
                if (dist < 26.0) host.w = float(sown(v, mod(floor(centre.xz + wrap), 128.0)));
#endif
            }
        }
#endif
#ifdef COMBED
        t_host[gl_InvocationID] = host;
#endif
        if (bare(v_bid[0]) && hidden()) n = 0.0;
        gl_TessLevelOuter[0] = gl_TessLevelOuter[1] = gl_TessLevelOuter[2] = gl_TessLevelInner[0] = n;
    }
}
#else
layout(triangles, equal_spacing, ccw) in;
in vec2 t_uv[];
in vec2 t_lm[];
in vec4 t_tint[];
in vec3 t_nrm[];
in vec3 t_scenePos[];
in int t_bid[];
in vec4 t_sprite[];
in vec4 t_tangent[];
in vec4 t_oreHost[];
out vec2 v_uv;
out vec2 v_lm;
out vec4 v_tint;
out vec3 v_nrm;
out vec3 v_scenePos;
flat out int v_bid;
flat out vec4 v_sprite;
out vec4 v_tangent;
flat out vec4 v_oreHost;
#ifdef COMBED
in vec4 t_comb[];
in vec4 t_host[];
out vec4 v_comb;
flat out vec4 v_host;
#endif
#define MIX(a) ((a)[0] * gl_TessCoord.x + (a)[1] * gl_TessCoord.y + (a)[2] * gl_TessCoord.z)
void main() {
    gl_Position = gl_in[0].gl_Position * gl_TessCoord.x + gl_in[1].gl_Position * gl_TessCoord.y + gl_in[2].gl_Position * gl_TessCoord.z;
    v_uv = MIX(t_uv);
    v_lm = MIX(t_lm);
    v_tint = MIX(t_tint);
    v_nrm = MIX(t_nrm);
    v_scenePos = MIX(t_scenePos);
    v_bid = t_bid[2];
    v_sprite = t_sprite[2];
    v_tangent = MIX(t_tangent);
    v_oreHost = t_oreHost[2];
#ifdef COMBED
    v_comb = MIX(t_comb);
    v_host = t_host[0];
#endif
}
#endif
