// Crystals: diamond, emerald, amethyst and dense ice. These blocks are opaque to the game, so nothing behind them is
// ever drawn. The refracted view ray continues through the voxel grid to whatever stands there instead.
// Runs right before deferred4, which adds the result to the surface. rgb: what shines through, a: how much of the surface itself stays
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
const vec2 workGroupsRender = vec2(1.0, 1.0);
uniform sampler2D colortex1, colortex2;
layout(rgba16f) writeonly uniform image2D traceImg;
layout(rgba32f) writeonly uniform image2D burstMidImg;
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
void main() {
    if (gl_GlobalInvocationID.xy == uvec2(0u)) imageStore(burstMidImg, LIT_NOTE, vec4(float(frameCounter)));           // for late.glsl
#ifdef TRACE_VOXELS
    ivec2 px = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(px, ivec2(viewSize)))) return;
    vec4 B = texelFetch(colortex2, px, 0); vec2 b0 = unpack8(B.z);
    if (crystalKind(b0.y, GEM_SSS) < 0) return;
    vec4 A = texelFetch(colortex1, px, 0); int kind = crystalKind(b0.y, unpack8(A.w).x / 0.94);
    float d = depth0(px); if (kind < 0 || d >= 1.0) return;
    bool hand = d < 0.56, ice = kind == 3;
    vec3 scene = viewToScene(screenToView(vec3((vec2(px) + 0.5) * texelSize, d))), rd = normalize(scene - eyeOffset()), n = octDecode(unpack8(B.w));
    if (!inVoxel(sceneToVoxel(scene - n * 0.05))) { imageStore(traceImg, px, vec4(0.0, 0.0, 0.0, 1.0)); return; }       // a point in the block: its face may lie right on the border of the grid
    int own = kind == 0 ? VX_GEM : kind == 1 ? VX_EMERALD : kind == 2 ? VX_AMETHYST : kind == 4 ? ID_CLUSTER : ID_ICE;
    vec2 lm = unpack8(A.z); vec4 o;
    if (dot(n, rd) > 0.0) n = -n;
    vec3 nf = ice ? n : octDecode(B.xy);            // every surface plane bends the view its own way
    if (dot(nf, rd) > 0.0) nf = n;
    vec3 dir = refract(rd, nf, ice ? 1.0 / 1.31 : 1.0 / 1.55), vh, vn;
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
    inner = hand ? 0.8 : kind == 4 ? 0.30 : max(inner, 0.0);
    if (!ice) back *= clamp(1.0 + 2.4 * dot(nf - n, vec3(0.42, 0.78, 0.46)), 0.45, 1.6);       // planes catch the light differently
    if (kind >= 2 && !ice) {        // amethyst: pale zones are cloudy, violet ones clear
        vec3 a = toLinear(vec3(unpack8(A.x), unpack8(A.y).x)), hue = a / max(max(a.r, a.g), max(a.b, 1e-3));
        float milk = smoothstep(0.35, 0.85, hue.g);
        o = vec4(min(back, vec3(30.0)) * hue * mix(0.62, 0.30, milk) * exp(-0.35 * inner), mix(0.42, 0.80, milk));
    } else o = vec4(min(back, vec3(30.0)) * exp(-crystalExt(kind) * (0.25 + inner)) * 0.85, ice ? 0.28 + 0.50 * (1.0 - exp(-inner * 0.22)) : 0.34 + 0.30 * (1.0 - exp(-inner * 0.30)));
    imageStore(traceImg, px, vec4(sanitize(o.rgb), o.a));
#endif
}
