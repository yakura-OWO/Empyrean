// Translucents: forward-lit colour into colortex0, surface data for the composite pass into colortex3
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int bid;
#ifdef GB_WATER
in vec4 mc_Entity;
#endif
void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = sat(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667);
    tint = gl_Color;
    nrm = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    scenePos = viewToScene((gl_ModelViewMatrix * gl_Vertex).xyz);
#if defined GB_WATER
    bid = int(max(mc_Entity.x, 0.0) + 0.5);
#elif defined GB_DH
    bid = dhMaterialId == DH_BLOCK_WATER ? ID_WATER : 0;
#else
    bid = 0;
#endif
    gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
    gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w;
}
#endif
#ifdef FSH
in vec2 uv;
in vec2 lm;
in vec4 tint;
in vec3 nrm;
in vec3 scenePos;
flat in int bid;
uniform sampler2D gtexture;
#ifdef GB_DH
uniform sampler2D depthtex0;
#endif
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#if defined GB_WATER && defined CONNECTED_BLOCKS && defined COLORED_LIGHT
#define SEAMLESS
#include "/lib/connected.glsl"
#endif

// Water and glass live in separate layers so water stays visible through panes.
// Every target is alpha blended; alpha 0 leaves the other layer untouched.
/* RENDERTARGETS: 13,3,12,14 */
layout(location = 0) out vec4 outCol;       // glass colour, premultiplied by the blend unit
layout(location = 1) out vec4 outWater;     // normal, light map, mask
layout(location = 2) out vec4 outGlass;     // normal, light map, mask
layout(location = 3) out vec4 outDepth;     // water surface depth

void main() {
    outWater = vec4(0.0); outGlass = vec4(0.0); outDepth = vec4(0.0);
    vec3 N = normalize(nrm), V = normalize(eyeOffset() - scenePos);
    vec3 wp = scenePos + cameraPosition;
#ifdef DISTANT_HORIZONS
#if defined GB_WATER
    if (bid == ID_WATER && lodDissolve(scenePos, gl_FragCoord.xy)) discard;
#elif defined GB_DH
    if (length(scenePos.xz) < far * 0.6 || (bid == ID_WATER && abs(N.y) < 0.5)) discard;   // no walls at LOD borders
#endif
#endif
    if (bid == ID_WATER) {
        vec3 wN = N;
        if (abs(N.y) > 0.5) {
            wN = waterNormal(wp.xz, length(scenePos));
            wN.xz += rainRipple(wp.xz).xz * rainStrength * 0.12 * smoothstep(40.0, 6.0, length(scenePos)) * lm.y;
            wN = normalize(wN);
            if (N.y < 0.0) wN = -wN;
        } else {    // falling water: scrolling ripples on the side faces
            vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N));
            vec3 w = waterWaves(vec2(dot(wp, T) * 2.0, wp.y * 1.2 + frameTimeCounter * 4.0), 8);
            wN = normalize(N - (T * w.y + vec3(0.0, w.z, 0.0)) * 0.35 * WAVE_HEIGHT);
        }
        float nv = dot(wN, V);
        if (nv < 0.03) wN = normalize(wN + V * (0.03 - nv));
        outCol = vec4(0.0);
        outWater = vec4(octEncode(wN), pack8(lm), 1.0);
        outDepth = vec4(gl_FragCoord.z, 0.0, 0.0, 1.0);
#ifdef GB_DH
        outDepth.r += 1.0;          // combined depth, see common.glsl
#endif
        return;
    }
#ifdef GB_WATER
    if (bid == ID_ICE) {        // shares the layer with water; a negative depth marks it
        outCol = vec4(0.0);
        outWater = vec4(octEncode(N), pack8(lm), 1.0);
        outDepth = vec4(-gl_FragCoord.z, 0.0, 0.0, 1.0);
        return;
    }
#endif
#ifdef GB_DH
    if (texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r < 1.0) discard;      // DH has its own depth buffer
    vec4 c = tint;
#else
#ifdef SEAMLESS
    vec2 tuv = uv, gx = dFdx(uv), gy = dFdy(uv);
    if (bid >= ID_STAINED && bid <= ID_GLASS) tuv = connectedUV(uv, scenePos, N, bid, true, vec2(0.0));
    vec4 c = textureGrad(gtexture, tuv, gx, gy) * tint;
#else
    vec4 c = texture(gtexture, uv) * tint;
#endif
#endif
    if (c.a < 0.02 && bid != ID_GLASS) discard;     // clear panes still reflect
    vec3 alb = toLinear(c.rgb);
    Surface s;
    s.albedo = alb; s.N = N; s.roughness = 0.04; s.F0 = vec3(0.04); s.metal = 0.0;
    s.emission = bid == ID_PORTAL ? 0.55 : 0.0; s.sss = 0.25; s.lm = lm;
#ifdef GB_WEATHER
    s.N = vec3(0.0, 1.0, 0.0); s.roughness = 0.6; s.sss = 1.0;
#endif
    vec3 sh = shadowHard(scenePos + N * 0.06) * cloudShadow(wp, lightDirW);
    if (shadowFade(scenePos) >= 1.0) sh = vec3(smoothstep(0.8, 0.95, lm.y));
    vec3 col = shadeDiffuse(s, scenePos, V, sh, 1.0 - luma(sh), vec3(0.0), 1.0);
#ifdef GB_WEATHER
    outCol = vec4(col, c.a * (snowyBiome > 0.5 ? 0.85 : 0.30));
    if (true) return;
#endif
    if (bid == ID_PORTAL) {     // swirling energy
        vec2 q = vec2(dot(wp, normalize(cross(vec3(0.0, 1.0, 0.0), N) + 1e-4)), wp.y);
        float n = textureLod(noisetex, q * 0.11 + vec2(0.02, -0.05) * frameTimeCounter, 0.0).r;
        float m = textureLod(noisetex, q * 0.23 + n * 0.4 - vec2(0.03, 0.02) * frameTimeCounter, 0.0).a;
        col = mix(vec3(0.16, 0.02, 0.60), vec3(0.90, 0.22, 1.0), smoothstep(0.35, 0.75, m)) * (0.4 + 5.0 * smoothstep(0.45, 0.85, m)) * EMISSION_STRENGTH;
        c.a = 0.80;
    }
    float alpha = c.a;
    outCol = vec4(col, alpha);
    float kind = bid == ID_SLIME || bid == ID_HONEY || bid == ID_PORTAL ? 0.5 : 0.0;
    outGlass = vec4(octEncode(N), pack8(vec2(lm.y, kind)), 1.0);
}
#endif
