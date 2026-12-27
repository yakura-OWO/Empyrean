// Distant Horizons LODs -> the same G-buffer as vanilla terrain. DH_BOXES: the plain boxes it draws besides, which are the beams of far beacons
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/lib/lod.glsl"
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int mat;
void main() {
    lm = sat(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667);
    tint = gl_Color;
    nrm = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    scenePos = viewToScene(view.xyz);
    mat = dhMaterialId;
    gl_Position = gl_ProjectionMatrix * view;
    if (lodLostDepth()) gl_Position.z = lodDepth(scenePos, gl_Position.w);
    gl_Position = toPart(jittered(gl_Position));
}
#endif
#ifdef FSH
uniform sampler2D noisetex;
#include "/lib/season.glsl"
#ifdef COMBED
#include "/lib/meadow.glsl"
#endif
in vec2 lm;
in vec4 tint;
in vec3 nrm;
in vec3 scenePos;
flat in int mat;
/* RENDERTARGETS: 0,1,2 */
layout(location = 0) out vec4 outEmit;
layout(location = 1) out vec4 outA;
layout(location = 2) out vec4 outB;

int blockId(int m) {
    if (m == DH_BLOCK_LEAVES) return ID_LEAVES;
    if (m == DH_BLOCK_WOOD)   return ID_WOOD;
    if (m == DH_BLOCK_SNOW)   return ID_SNOW;
    if (m == DH_BLOCK_SAND)   return ID_SAND;
    if (m == DH_BLOCK_LAVA)   return 105;
    return 0;
}
void main() {
    CUT_OUTSIDE
    if (length(scenePos.xz) < far * 0.6) discard;       // vanilla chunks cover this
#ifdef DH_BOXES
    if (mat == DH_BLOCK_ILLUMINATED) {                  // a beam is light, not a painted column: no daylight on it, as bright as gbuffers_beaconbeam. That one draws those in loaded chunks
        if (length(scenePos.xz) < far * 0.9) discard;
        outEmit = vec4(toLinear(tint.rgb) * 5.0, 0.5); outA = vec4(0.0, 0.0, 0.0, pack8(vec2(0.0, 1.0))); outB = vec4(octEncode(normalize(nrm)), pack8(vec2(0.0, 0.028)), pack8(octEncode(normalize(nrm)))); return;
    }
#endif
    vec3 N = normalize(nrm), c = tint.rgb; bool plain = true;
#ifdef COMBED
    vec3 waves = N; float lies = 0.0;
#endif
#ifdef DISTANT_HORIZONS_TEXTURES
    // Iris 1.12 hands on the sprites of Distant Horizons: each texel relative to the average colour, half grey is no change. This also cuts out plants
    if (dh_hasTexture()) { vec4 s = dh_sampleTexture(); c = mix(c, sat(c * s.rgb * 2.0), s.a); plain = false; }
#endif
    if (mat == DH_BLOCK_LEAVES || mat == DH_BLOCK_GRASS) c = seasonPlant(c, mat == DH_BLOCK_LEAVES ? ID_LEAVES : ID_GRASS, sat(textureLod(noisetex, floor(scenePos.xz + cameraPosition.xz) / 41.0, 0.0).r * 1.5 - 0.25));
    if (mat == DH_BLOCK_GRASS && N.y > 0.5) {           // the drier patches of the lawn go on, see naturalMaterial
        vec2 q = (scenePos.xz + fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0)) * 10.0 / 128.0; float far1 = smoothstep(2.0, 8.0, length(fwidth(scenePos)));
        vec3 l = toLinear(c); l = mix(vec3(luma(l)), l, 0.80) * vec3(0.99, 0.87, 0.88);
#ifdef COMBED
        vec2 at = scenePos.xz + fract(cameraPosition.xz) + mod(floor(cameraPosition.xz), 128.0); vec3 f = meadowFlow(at); lies = meadowGust(at) * smoothstep(0.1, 0.8, lm.y) * min(MEADOW_WIND, 1.25); float a = mix(0.75 + 0.3 * f.z, 1.45, lies);         // the waves of the meadow roll on, see meadowGround
        c = toSrgb(meadowTone(toLinear(c), sat(0.10 + 0.40 * f.z + 0.52 * lies)) * 0.95); waves = normalize(meadowNormal(vec3(f.x * sin(a), cos(a), f.y * sin(a)), normalize(-scenePos), lightDirW, N, 0.5) + N * 0.6);
#else
        c = toSrgb(l * mix(vec3(0.90, 1.0, 0.86), vec3(1.42, 1.04, 0.70), smoothstep(0.36, 0.78, mix(textureLod(noisetex, q, 0.0).r, 0.5, far1) * 0.7 + 0.15)));
#endif
    }
    if (N.y > 0.5 && (mat == DH_BLOCK_LEAVES || mat == DH_BLOCK_GRASS || mat == DH_BLOCK_DIRT || mat == DH_BLOCK_STONE || mat == DH_BLOCK_SAND)) c = mix(c, vec3(0.91, 0.93, 0.96), snowAmount() * (mat == DH_BLOCK_LEAVES ? 0.55 : 0.97));
#if defined DIM_NETHER || defined DIM_END
    // netherrack and end stone have a colour of their own near by, see terrainMaterial
    vec3 r = toLinear(c); float rl = luma(r);
#ifdef DIM_NETHER
    if (mat == DH_BLOCK_NETHER_STONE && r.r > r.g * 2.5) c = toSrgb(mix(mix(r, rl * vec3(1.36, 0.92, 0.70), 0.62), rl * vec3(0.66, 0.60, 0.52), N.y > 0.5 ? 0.25 : 0.10) * vec3(0.82, 0.76, 0.75));
#else
    if (r.g > r.b * 1.3 && abs(r.r - r.g) < 0.15 * r.g) c = toSrgb(mix(r, rl * vec3(1.07, 1.0, 0.84), 0.60) * vec3(0.90, 0.89, 0.87));
#endif
#endif
    // LODs without a sprite are flat coloured: bring back texel and block sized variation while it is larger than a pixel
    vec3 wp = scenePos + cameraPosition - N * 0.02;
    float px = length(fwidth(wp));
    float g = (hash33(floor(wp * 4.0)).x - 0.5) * smoothstep(0.35, 0.10, px) + (hash33(floor(wp)).y - 0.5) * smoothstep(1.4, 0.4, px);
    if (plain) c = sat(c * (1.0 + g * (mat == DH_BLOCK_LEAVES ? 0.34 : 0.16)));

    float smoothness = 0.10, f0 = 0.028, emission = 0.0, sss = 0.0;
    int id = blockId(mat);
    builtinMaterial(id, c, smoothness, f0, emission, sss);
    if (mat == DH_BLOCK_ILLUMINATED) emission = 0.35 * smoothstep(0.35, 0.95, luma(c));
    if (id == 0) smoothness = 0.06 + 0.20 * luma(c);
#ifdef COMBED
    if (mat == DH_BLOCK_GRASS && N.y > 0.5) { smoothness = mix(mix(0.12, 0.26, min(lies, 1.0)), smoothness, snowAmount()); f0 = 0.022 * mix(0.25, 1.0, min(lies, 1.0)); }
#endif
    smoothness = min(smoothness, 0.40);                 // below the reflection threshold: LODs never trace
    vec3 alb = toLinear(c);
    if (id == 105) {
#ifdef REALISTIC_MATERIALS
        alb = LAVA_MEAN * 0.12; emission = lavaGlow(lm.y) / max(9.0 * 0.12 * EMISSION_STRENGTH, 1e-3);          // as bright as lavaSurface on average
#else
        alb *= vec3(1.0, 0.62, 0.40); emission *= 0.6;
#endif
    }

    vec3 enc = toSrgb(alb);
    float dth = (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    outEmit = vec4(0.0, 0.0, 0.0, 0.5);                 // the alpha marks a LOD, see deferred1.glsl
    outA = vec4(pack8(enc.rg + dth), pack8(vec2(enc.b + dth, emission)), pack8(lm + dth * 0.5), pack8(vec2(sss * 0.94, 1.0)));
    outB = vec4(octEncode(N), pack8(vec2(smoothness, f0)), pack8(octEncode(N)));
#ifdef COMBED
    outB.xy = octEncode(normalize(mix(waves, N, snowAmount())));
#endif
}
#endif
