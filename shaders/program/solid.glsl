// Opaque geometry -> G-buffer.  Variants: GB_TERRAIN GB_BLOCK GB_ENTITY GB_HAND GB_PARTICLE GB_BASIC GB_LINE
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#if defined GB_TERRAIN || defined GB_BLOCK || defined GB_ENTITY || defined GB_HAND
#define HAS_TANGENT
#endif

#ifdef VSH
out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int bid;
flat out vec4 sprite;      // centre and half size in the atlas
out vec4 tangent;
#ifdef GB_TERRAIN
in vec4 mc_Entity;
in vec4 mc_midTexCoord;
in vec4 at_midBlock;
#endif
#ifdef HAS_TANGENT
in vec4 at_tangent;
#endif
uniform int blockEntityId;
uniform int renderStage;
#include "/lib/waving.glsl"

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = sat(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667);
    tint = gl_Color;
    bid = 0;
    sprite = vec4(0.0);
    tangent = vec4(1.0, 0.0, 0.0, 1.0);
    vec3 view = (gl_ModelViewMatrix * gl_Vertex).xyz;
    nrm = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
#ifdef HAS_TANGENT
    tangent = vec4(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * at_tangent.xyz), at_tangent.w);
#endif
    scenePos = viewToScene(view);
#ifdef GB_TERRAIN
    bid = int(max(mc_Entity.x, 0.0) + 0.5);
    sprite = vec4(mc_midTexCoord.xy, abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy));
    scenePos += wavingOffset(scenePos + cameraPosition, bid, gl_MultiTexCoord0.y < mc_midTexCoord.y, lm.y);
    if (isPlant(bid)) nrm = vec3(0.0, 1.0, 0.0);
#endif
#ifdef GB_BLOCK
    bid = max(blockEntityId, 0);
#endif
#ifdef GB_LINE
    lm = vec2(0.0, 1.0);        // Iris widens the line quads itself
#endif
    gl_Position = gl_ProjectionMatrix * vec4(sceneToView(scenePos), 1.0);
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
flat in vec4 sprite;
in vec4 tangent;
uniform sampler2D gtexture;
uniform sampler2D normals;
uniform sampler2D specular;
uniform sampler2D noisetex;
uniform vec4 entityColor;
uniform float alphaTestRef;
#include "/lib/water.glsl"
#if defined GB_TERRAIN && defined CONNECTED_BLOCKS && defined COLORED_LIGHT
#define SEAMLESS
#include "/lib/voxel.glsl"
#include "/lib/connected.glsl"
#endif

/* RENDERTARGETS: 0,1,2 */
layout(location = 0) out vec4 outEmit;
layout(location = 1) out vec4 outA;
layout(location = 2) out vec4 outB;

#ifdef GB_TERRAIN
float texelHeight(vec2 p, vec2 as) { return luma(textureLod(gtexture, clamp(p, sprite.xy - sprite.zw + 0.5 / as, sprite.xy + sprite.zw - 0.5 / as), 0.0).rgb); }
#endif
#ifdef GB_BLOCK
// End portal / gateway: parallax star tunnel
vec3 portalStars(vec3 V) {
    vec3 col = vec3(0.004, 0.010, 0.022);
    for (int i = 1; i <= 9; i++) {
        float z = float(i) * 0.9;
        vec2 p = (scenePos.xz + cameraPosition.xz) + V.xz / max(abs(V.y), 0.12) * z;
        p = rot(float(i) * 1.7) * p * (0.5 + float(i) * 0.12) + frameTimeCounter * 0.018 * float(i);
        vec2 c = floor(p * 4.0), f = fract(p * 4.0) - 0.5;
        float h = hash12(c + float(i) * 13.7);
        vec3 tintS = mix(vec3(0.10, 0.75, 0.65), vec3(0.55, 0.30, 1.0), hash12(c * 1.7));
        col += tintS * smoothstep(0.86, 1.0, h) * smoothstep(0.32, 0.0, length(f)) * 1.6 / (1.0 + z * 0.4);
        col += tintS * textureLod(noisetex, p * 0.03, 0.0).r * 0.018;
    }
    return col;
}
#endif

void main() {
#if defined DISTANT_HORIZONS && defined GB_TERRAIN
    if (lodDissolve(scenePos, gl_FragCoord.xy)) discard;
#endif
    vec4 c = tint;
    vec2 tuv = uv;
#ifndef GB_LINE
#ifndef GB_BASIC
#ifdef SEAMLESS
    vec2 gx = dFdx(uv), gy = dFdy(uv);
    if (isFramed(bid)) tuv = connectedUV(uv, scenePos, normalize(nrm), bid, false, sprite.xy);
    c = textureGrad(gtexture, tuv, gx, gy);
#else
    c = texture(gtexture, uv);
#endif
    float cut = max(alphaTestRef, 0.1);
    if (c.a < cut) discard;
    c.rgb *= tint.rgb;
#endif
#endif
#ifdef GB_ENTITY
    c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);
#endif
    outEmit = vec4(0.0, 0.0, 0.0, 1.0);

    vec3 gN = normalize(nrm);
#if defined GB_PARTICLE || defined GB_BASIC || defined GB_LINE
    gN = vec3(0.0, 1.0, 0.0);
#endif
    vec3 N = gN;
    vec3 alb = toLinear(c.rgb);
    float smoothness = 0.10, f0 = 0.028, emission = 0.0, sss = 0.0, ao = 1.0;
#if defined GB_TERRAIN || defined GB_BLOCK
    builtinMaterial(bid, c.rgb, smoothness, f0, emission, sss);
    if (bid == 0) smoothness = 0.06 + 0.20 * luma(c.rgb);
    if (bid == 105) {           // lava: slow glowing veins under a dark crust
        vec2 q = (scenePos.xz + cameraPosition.xz) / 38.0 + frameTimeCounter * 0.0016;
        float w = textureLod(noisetex, q * 0.6, 0.0).a;
        float v = textureLod(noisetex, q + w * 0.22, 0.0).g * 0.6 + textureLod(noisetex, q * 2.7 - w * 0.2, 0.0).g * 0.4;
        emission *= 0.10 + 1.1 * smoothstep(0.30, 0.78, 1.0 - v + 0.12 * luma(c.rgb));
        alb *= vec3(1.0, 0.62, 0.40);
    }
#endif
#ifdef GB_ENTITY
    sss = 0.12;
#endif
#ifdef GB_PARTICLE
    emission = lm.x > 0.95 ? smoothstep(0.35, 0.9, luma(c.rgb)) * 0.6 : 0.0; sss = 0.6;
#endif

#ifdef LABPBR
#ifdef HAS_TANGENT
    vec4 sp = texture(specular, tuv);
    if (sp.r + sp.g + sp.b > 0.001) {
        smoothness = sp.r;
        f0 = sp.g;
        if (sp.b > 0.2549) sss = max(sss, (sp.b - 0.2549) / 0.7451);
        if (sp.a < 0.9981) emission = max(emission, sp.a);
    }
    vec3 nt = texture(normals, tuv).rgb;
    if (nt.r + nt.g > 0.01 && !isPlant(bid)) {
        vec2 nxy = (nt.rg * 2.0 - 1.00392) * NORMAL_STRENGTH;
        if (dot(nxy, nxy) > 1e-4) {
            vec3 T = normalize(tangent.xyz - gN * dot(gN, tangent.xyz));
            vec3 B = cross(T, gN) * -sign(tangent.w);
            N = normalize(mat3(T, -B, gN) * vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.05))));
        }
        ao = nt.b > 0.0 ? nt.b : 1.0;
    }
#endif
#endif

#ifdef GB_TERRAIN
    // relief derived from the texture itself, so reflections break up along the texels
    if (SURFACE_BUMP > 0.0 && N == gN && !isPlant(bid) && bid != ID_LEAVES && bid != ID_ICE && bid != 105) {
        vec2 as = vec2(textureSize(gtexture, 0)), tp = tuv * as;
        float vis = 1.0 - smoothstep(0.25, 1.1, length(fwidth(uv * as)));
        if (vis > 0.0) {
            vec2 cuv = (floor(tp) + 0.5) / as, e = 1.0 / as;
            vec2 g = vec2(texelHeight(cuv + vec2(e.x, 0.0), as) - texelHeight(cuv - vec2(e.x, 0.0), as),
                          texelHeight(cuv + vec2(0.0, e.y), as) - texelHeight(cuv - vec2(0.0, e.y), as));
            float k = mix(0.70, 0.045, smoothstep(0.35, 0.75, smoothness)) * SURFACE_BUMP * vis;
            vec3 T = normalize(tangent.xyz - gN * dot(gN, tangent.xyz)), B = cross(T, gN) * sign(tangent.w);
            N = normalize(gN - (T * g.x + B * g.y) * k);
        }
    }
#if defined RAIN_PUDDLES && defined DIM_OW
    float wet = wetness * smoothstep(0.86, 0.97, lm.y) * (1.0 - snowyBiome);
    if (wet > 0.01 && bid != ID_LEAVES && !isPlant(bid)) {
        vec3 wp = scenePos + cameraPosition;
        float n = textureLod(noisetex, wp.xz / 46.0, 0.0).r * 0.7 + textureLod(noisetex, wp.xz / 13.0, 0.0).a * 0.3;
        float pud = smoothstep(0.50, 0.62, n + wet * 0.12 - 0.04) * smoothstep(0.85, 0.99, gN.y) * wet;
        alb *= mix(1.0, 0.62, wet * 0.8);
        smoothness = mix(max(smoothness, wet * (0.50 + 0.12 * luma(c.rgb))), 0.97, pud);
        f0 = f0 < 0.9 ? mix(f0, 0.028, pud) : f0;
        vec3 rip = rainRipple(wp.xz) * rainStrength * 0.10 * smoothstep(40.0, 8.0, length(scenePos));
        N = normalize(mix(N, gN + rip, pud));
    }
#endif
#endif
#ifdef GB_BLOCK
    if (bid == ID_END_PORTAL) {
        outEmit.rgb = portalStars(normalize(scenePos - eyeOffset())) * 6.0;
        alb = vec3(0.0); emission = 0.0; smoothness = 0.9;
    }
#endif
    // keep shading normals facing the viewer so grazing speculars do not go black
    vec3 V = normalize(eyeOffset() - scenePos);
    float nv = dot(N, V);
    if (nv < 0.02 && !isPlant(bid)) N = normalize(N + V * (0.02 - nv));

    float flagMat = sss * 0.94;
#ifdef GB_HAND
    flagMat = 1.0;                      // hand marker
#endif
    vec3 enc = toSrgb(alb);
    float dth = (ign(gl_FragCoord.xy) - 0.5) / 255.0;
    outA = vec4(pack8(enc.rg + dth), pack8(vec2(enc.b + dth, emission)), pack8(lm + dth * 0.5), pack8(vec2(flagMat, ao)));
    outB = vec4(octEncode(N), pack8(vec2(smoothness, f0)), pack8(octEncode(gN)));
}
#endif
