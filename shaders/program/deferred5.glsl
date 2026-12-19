// Crystals: diamond, emerald, amethyst and dense ice. These blocks are opaque to the game, so nothing behind them is
// ever drawn. The refracted view ray continues through the voxel grid to whatever stands there instead.
// A pass of its own: the trace is large and would slow down every other pixel of the reflection pass.
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2;
#define DEFERRED_STAGE
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#if defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
#define TRACE_VOXELS
#define TRACE_INSIDE
#include "/lib/voxeltrace.glsl"
#endif
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 col = texelFetch(colortex0, px, 0).rgb;
    outCol = vec4(col, 1.0);
#ifdef TRACE_VOXELS
    float d = depth0(px);
    if (d >= 1.0) return;
    vec4 A = texelFetch(colortex1, px, 0), B = texelFetch(colortex2, px, 0);
    float code = floor(unpack8(B.z).y * 255.0 + 0.5);
    bool hand = d < 0.56, ice = code == 77.0;
    if (!ice && (code < GEM_F0 || code > GEM_F0 + 2.5 || !(hand || abs(unpack8(A.w).x - GEM_SSS * 0.94) < 0.004))) return;
    vec3 scene = viewToScene(screenToView(vec3(texcoord, d))), rd = normalize(scene - eyeOffset()), n = octDecode(unpack8(B.w));
    if (!inVoxel(sceneToVoxel(scene))) return;
    int kind = ice ? 3 : int(code - GEM_F0), own = kind == 0 ? VX_GEM : kind == 1 ? VX_EMERALD : kind == 2 ? VX_AMETHYST : ID_ICE;
    vec2 lm = unpack8(A.z);
    vec3 w = scene + cameraPosition, t = abs(n.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), b = cross(n, t);
    vec2 cut = ice || hand ? vec2(0.0) : (textureLod(noisetex, vec2(dot(w, t), dot(w, b)) / 6.0, 0.0).ra - 0.5) * 0.08;     // uneven inside
    vec3 dir = refract(rd, normalize(n + t * cut.x + b * cut.y), ice ? 1.0 / 1.31 : 1.0 / 1.55), vh, vn;
    float inner, skyVis = 1.0; vec4 va; int id;
#ifdef DIM_OW
    skyVis = smoothstep(0.35, 0.92, lm.y);
#endif
    vec3 back = skyCloudy(vec3(dir.x, abs(dir.y) + 0.005, dir.z)) * skyVis * (dir.y < 0.0 ? 0.5 : 1.0) + minAmbient() * 0.35;
    if (traceVoxels(scene - n * 0.02, dir, 0.01, ice ? 24 : 40, own, inner, vh, vn, va, id)) {
        if (id == ID_WATER) back = waterScatter / waterExt * (skyData(0) * 0.05 + skyData(4) * 0.3) * skyVis;
        else {
            bool metal = id == VX_METAL || id == VX_GOLD || id == VX_METAL_TEX;
            back = shadeVoxelHit(vh, vn, va.rgb, id, skyCurve(lm.y));
            vec3 r = reflect(dir, vn);
            if (metal) back = back * METAL_DIFFUSE + va.rgb * skyCloudy(vec3(r.x, abs(r.y), r.z)) * skyVis * 0.7;
        }
    }
    inner = hand ? 0.8 : max(inner, 0.0);
    col = col * (0.28 + 0.50 * (1.0 - exp(-inner * 0.22))) + min(back, vec3(30.0)) * exp(-crystalExt(kind) * (0.25 + inner)) * 0.85;
    outCol = vec4(sanitize(col), 1.0);
#endif
}
#endif
