// Distant Horizons LODs -> the same G-buffer as vanilla terrain
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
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
    gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w;
}
#endif
#ifdef FSH
uniform sampler2D noisetex;
#include "/lib/season.glsl"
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
    if (length(scenePos.xz) < far * 0.6) discard;       // vanilla chunks cover this
    vec3 N = normalize(nrm), c = tint.rgb;
    if (mat == DH_BLOCK_LEAVES || mat == DH_BLOCK_GRASS) c = seasonPlant(c, mat == DH_BLOCK_LEAVES ? ID_LEAVES : ID_GRASS, sat(textureLod(noisetex, floor(scenePos.xz + cameraPosition.xz) / 41.0, 0.0).r * 1.5 - 0.25));
    if (N.y > 0.5 && (mat == DH_BLOCK_LEAVES || mat == DH_BLOCK_GRASS || mat == DH_BLOCK_DIRT || mat == DH_BLOCK_STONE || mat == DH_BLOCK_SAND)) c = mix(c, vec3(0.91, 0.93, 0.96), snowAmount() * (mat == DH_BLOCK_LEAVES ? 0.55 : 0.97));
    // LODs are flat coloured: bring back texel and block sized variation while it is larger than a pixel
    vec3 wp = scenePos + cameraPosition - N * 0.02;
    float px = length(fwidth(wp));
    float g = (hash33(floor(wp * 4.0)).x - 0.5) * smoothstep(0.35, 0.10, px) + (hash33(floor(wp)).y - 0.5) * smoothstep(1.4, 0.4, px);
    c = sat(c * (1.0 + g * (mat == DH_BLOCK_LEAVES ? 0.34 : 0.16)));

    float smoothness = 0.10, f0 = 0.028, emission = 0.0, sss = 0.0;
    int id = blockId(mat);
    builtinMaterial(id, c, smoothness, f0, emission, sss);
    if (mat == DH_BLOCK_ILLUMINATED) emission = 0.35 * smoothstep(0.35, 0.95, luma(c));
    if (id == 0) smoothness = 0.06 + 0.20 * luma(c);
    smoothness = min(smoothness, 0.40);                 // below the reflection threshold: LODs never trace
    vec3 alb = toLinear(c);
    if (id == 105) { alb *= vec3(1.0, 0.62, 0.40); emission *= 0.6; }

    vec3 enc = toSrgb(alb);
    float dth = (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    outEmit = vec4(0.0, 0.0, 0.0, 1.0);
    outA = vec4(pack8(enc.rg + dth), pack8(vec2(enc.b + dth, emission)), pack8(lm + dth * 0.5), pack8(vec2(sss * 0.94, 1.0)));
    outB = vec4(octEncode(N), pack8(vec2(smoothness, f0)), pack8(octEncode(N)));
}
#endif
