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
    if (gl_InvocationID == 0) {
        float n = 1.0;
#ifdef COMBED
        if (v_bid[0] == ID_GRASS && v_nrm[0].y > 0.5) { vec3 m = (v_scenePos[0] + v_scenePos[1] + v_scenePos[2]) / 3.0; vec4 c = gl_ProjectionMatrix * vec4(sceneToView(m), 1.0); if (all(lessThan(abs(c.xy), vec2(c.w) + 2.0 * (1.1 + abs(vec2(gl_ProjectionMatrix[0][0], gl_ProjectionMatrix[1][1])))))) n = reedCuts(length(m)); }          // none behind the camera or beside the picture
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
}
#endif
