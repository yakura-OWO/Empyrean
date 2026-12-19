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
#ifdef HAS_TANGENT
in vec4 mc_midTexCoord;
#endif
#ifdef GB_TERRAIN
in vec4 mc_Entity;
in vec4 at_midBlock;
#endif
#ifdef HAS_TANGENT
in vec4 at_tangent;
#endif
uniform int blockEntityId;
uniform int renderStage;
#if defined GB_HAND || defined GB_ENTITY
uniform int currentRenderedItemId;        // block.properties id of block items
#endif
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
#if defined GB_HAND || defined GB_ENTITY
    bid = currentRenderedItemId > 0 && currentRenderedItemId < 256 ? currentRenderedItemId : 0;
    sprite = vec4(mc_midTexCoord.xy, abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy));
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
#if !(defined GB_TERRAIN && defined REALISTIC_MATERIALS && defined COLORED_LIGHT && defined VOXEL_REFLECTIONS)
#undef EDGE_BLEND
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
#include "/lib/voxel.glsl"
#include "/lib/terrain.glsl"
#endif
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

#if (defined GB_TERRAIN || defined GB_HAND || defined GB_ENTITY) && defined CONNECTED_BLOCKS
#define MATERIALS
// brightness of randomly oriented crystal facets around p
float facet(vec3 p, vec3 V, vec3 L, out float spark) {
    vec3 b = floor(p - 0.5), id = b; float best = 9.0;
    for (int i = 0; i < 8; i++) {
        vec3 c = b + vec3(i & 1, (i >> 1) & 1, i >> 2), d = c + 0.2 + hash33(c + 17.0) * 0.6 - p;
        float l = dot(d, d);
        if (l < best) { best = l; id = c; }
    }
    vec3 n = normalize(hash33(id + 5.0) - 0.5);
    spark = pow(abs(dot(n, normalize(V + L))), 24.0);
    return abs(dot(n, V)) * 0.6 + abs(dot(n, L)) * 0.4;
}
// Stackable metal finishes. q: position on the face in blocks. Returns a colour factor, bends n (tangent space), sets the gloss
float metalFinish(vec2 q, float vis, inout vec2 n, inout float smoothness) {
    float k = 1.0;
#ifdef METAL_HAMMERED       // shallow round dents
    vec2 p = q * 4.5 + (textureLod(noisetex, q / 7.0, 0.0).rg - 0.5) * 1.2, c = floor(p), o = vec2(0.0); float d1 = 9.0, d2 = 9.0;
    for (int i = 0; i < 9; i++) {
        vec2 m = c + vec2(i % 3 - 1, i / 3 - 1), r = m + 0.2 + 0.6 * vec2(hash12(m + 3.7), hash12(m + 41.3)) - p;
        float l = dot(r, r);
        if (l < d1) { d2 = d1; d1 = l; o = r; } else d2 = min(d2, l);
    }
    float rim = smoothstep(0.0, 0.22, sqrt(d2) - sqrt(d1));
    n += o * 0.22 * rim * vis;
    k *= mix(1.0, 0.86 + 0.16 * rim, vis);
#endif
#ifdef METAL_BRUSHED        // long fine grooves that smear reflections across the grain
    float a = textureLod(noisetex, vec2(q.x * 0.045, q.y * 1.37), 0.0).g, b = textureLod(noisetex, vec2(q.x * 0.10 + 0.3, q.y * 3.1), 0.0).r;
    float g = (a - 0.5) * 0.6 + (b - 0.47) * 0.6;
    n.y += g * 0.12 * vis;
    smoothness = min(smoothness, 0.84) - 0.03 + g * 0.10;
    k *= 1.0 + g * 0.30 * vis;
#endif
#ifdef METAL_WORN           // polished where it is touched, dull stains and fine scratches elsewhere
    float st = textureLod(noisetex, q / 5.0, 0.0).r * 0.65 + textureLod(noisetex, q / 1.7, 0.0).a * 0.35;
    float stain = smoothstep(0.48, 0.66, st), s = 0.0;
    for (int i = 0; i < 3; i++) {
        vec2 w = rot(0.5 + float(i) * 1.13) * q;
        float l = textureLod(noisetex, vec2(w.x * 0.045 + float(i) * 0.37, w.y * 0.83), 0.0).g;
        s += smoothstep(0.022, 0.0, abs(l - 0.62)) * smoothstep(0.45, 0.6, textureLod(noisetex, w / 3.0 + 0.5, 0.0).a);
    }
    s = min(s, 1.0) * vis;
    smoothness -= 0.15 * stain + 0.08 * s;
    k *= mix(1.04, 0.74, stain) + s * 0.22;
#endif
#ifdef METAL_PLATES         // plates of 2x2 blocks with rivets along the seams
    vec2 t = fract(q * 0.5) * 2.0, e = min(t, 2.0 - t);
    bool side = e.x < e.y;
    vec2 v = vec2(side ? e.x - 0.125 : mod(t.x, 0.5) - 0.25, side ? mod(t.y, 0.5) - 0.25 : e.y - 0.125) * vec2(side && t.x > 1.0 ? -1.0 : 1.0, !side && t.y > 1.0 ? -1.0 : 1.0);
    float l1 = length(v) / 0.042, dome = step(l1, 1.0) * vis;
    n = mix(n, v / 0.042 * 0.75, dome);
    k *= mix(1.0, mix(0.35, 1.0, smoothstep(0.018, 0.040, min(e.x, e.y))) * (1.0 - 0.35 * smoothstep(1.45, 1.05, l1) * step(1.0, l1)), vis);
#endif
    return k;
}
// Continuous material under a toned down sprite. mean: average colour of the sprite, tex: this texel
void seamlessMaterial(int id, vec3 mean, vec3 tex, vec3 wp, vec3 gN, vec3 V, float dist, mat2x3 tb, inout vec3 alb, inout vec3 N, inout float smoothness) {
    vec3 T = tb[0], B = tb[1];
    vec2 q = vec2(dot(wp, T), dot(wp, B));
    float near1 = 1.0 - smoothstep(10.0, 48.0, dist);
    vec3 r = refract(-V, gN, 1.0 / (id == ID_ICE ? 1.31 : 1.9)), L = lightDirW;        // view ray inside the block
    if (id == ID_ICE) {         // dense ice: pale veins and haze at several depths below the mirror
        float haze = textureLod(noisetex, q / 29.0, 0.0).r, veins = 0.0;
        vec2 rq = vec2(dot(r, T), dot(r, B)) / max(-dot(r, gN), 0.3);
        for (int i = 0; i < 3 && near1 > 0.0; i++) {
            float z = 0.08 + 0.30 * float(i);
            vec2 p = q + rq * z + float(i) * 7.3;
            float n = textureLod(noisetex, p / 17.0, 0.0).g * 0.75 + textureLod(noisetex, p / 5.0, 0.0).a * 0.25;
            veins += smoothstep(0.035, 0.0, abs(n - 0.5)) * exp(-z * 2.2);
        }
        alb = mean * mix(0.55, 0.85, haze) + vec3(0.30, 0.36, 0.40) * veins * 0.28 * near1;
        alb *= spriteGrain(tex, mean, 0.5);
        smoothness = 1.0;
        return;
    }
    vec4 n = textureLod(noisetex, q / 23.0, 0.0);
    if (id == ID_OBSIDIAN) {    // volcanic glass: near black, violet flow bands below the surface
        vec2 rq = vec2(dot(r, T), dot(r, B)) / max(-dot(r, gN), 0.3);
        float b = 0.0;
        for (int i = 0; i < 2; i++) {
            vec2 p = q + rq * (0.10 + 0.35 * float(i)) + float(i) * 3.7;
            float m = textureLod(noisetex, p / 9.0, 0.0).r * 0.7 + textureLod(noisetex, p / 3.5, 0.0).a * 0.3;
            b += smoothstep(0.50, 0.78, m) * (1.0 - 0.45 * float(i));
        }
        alb = mean * spriteGrain(tex, mean, 0.45) * 0.75 + vec3(0.045, 0.012, 0.090) * b * near1;
        smoothness = 0.95;
    } else if (isGem(id)) {
        float b = 0.0, s, sp = 0.0;
        if (near1 > 0.0) {
            b  = facet((wp + r * 0.10) * 2.3, V, L, s) * 0.50;        sp += s * 0.7;
            b += facet((wp + r * 0.45) * 2.9 + 9.0, V, L, s) * 0.32;  sp += s * 0.5;
            b += facet((wp + r * 0.95) * 3.7 + 31.0, V, L, s) * 0.18; sp += s * 0.3;
        }
        b = mix(0.5, b, near1);
        alb = mean * spriteGrain(tex, mean, 0.75) * (0.82 + 0.36 * b) + (mean * 0.5 + 0.35) * sp * 0.12 * near1;
        smoothness = 0.96;
    } else {
        vec3 g = spriteGrain(tex, mean, METAL_GRAIN);
#ifdef METAL_SATIN          // grain and slow stains change both colour and gloss
        g *= mix(0.90, 1.06, n.a);
        smoothness = 0.855 + 0.12 * (luma(g) - 1.0) - 0.06 * (n.r - 0.5);
#else
        smoothness = 0.92;
#endif
        vec2 tn = (n.rg - 0.5) * 0.006; float vis = 1.0 - smoothstep(0.010, 0.045, max(length(dFdx(q)), length(dFdy(q))));
        float k = metalFinish(q, vis, tn, smoothness);
        alb = min((id == ID_GOLD ? goldF0 : mean) * g * k, vec3(1.0));
        smoothness = clamp(smoothness, 0.68, 0.93);
#if defined METAL_BRUSHED || defined METAL_HAMMERED || defined METAL_PLATES || !defined METAL_SATIN        // plain satin takes its relief from the sprite
        N = normalize(gN + (T * tn.x + B * tn.y) * SURFACE_BUMP);
#endif
    }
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
#ifdef MATERIALS
    if (isSeamless(bid) && sprite.z > 0.0) {        // mirror the bevel of the sprite inwards
        vec2 l = (uv - sprite.xy) / sprite.zw;
        l = mix(l, sign(l) * 1.5 - l, step(0.75, abs(l)));
        tuv = sprite.xy + l * sprite.zw;
    }
#endif
#ifdef SEAMLESS
    vec2 gx = dFdx(uv), gy = dFdy(uv);
    if (isFramed(bid)) tuv = connectedUV(uv, scenePos, normalize(nrm), bid, false, sprite.xy);
    c = textureGrad(gtexture, tuv, gx, gy);
#else
    c = textureGrad(gtexture, tuv, dFdx(uv), dFdy(uv));
#endif
#ifdef GB_PARTICLE
    // vanilla draws water in flat blue. Splashes: white vertex colour (block fragments are grey), drips: tinted (0.2, 0.3, 1)
    bool splash = min(tint.r, min(tint.g, tint.b)) > 0.97 && c.b > c.r * 1.5 && c.b > c.g * 1.12 && lm.x < 0.97;
    bool drop = splash || all(lessThan(abs(tint.rgb - vec3(0.2, 0.3, 1.0)), vec3(0.02)));
    if (splash) { vec2 f = fract(uv * vec2(textureSize(gtexture, 0))) - 0.5; if (dot(f, f) > 0.16) discard; }
#endif
    float cut = max(alphaTestRef, 0.1);
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
    // a discard would also end the helper pixels beyond the edge, and with them the derivatives used further down
    int matId = materialOf(bid);
    bool solidGround = (isGround(matId) || isCrafted(matId) || isOre(matId)) && !(bid == ID_GRASS && abs(tint.r - tint.g) > 0.02 && abs(nrm.y) < 0.5);
    if (c.a < cut && !solidGround) discard;
#else
    if (c.a < cut) discard;
#endif
    c.rgb *= tint.rgb;
#endif
#endif
#ifdef GB_PARTICLE
    if (drop) c.rgb = vec3(0.80, 0.84, 0.88);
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
#if defined GB_HAND || defined GB_ENTITY
    if (bid > 0) builtinMaterial(bid, c.rgb, smoothness, f0, emission, sss);
#endif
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
    sss = max(sss, 0.12);
#endif
#ifdef GB_PARTICLE
    emission = lm.x > 0.95 ? smoothstep(0.35, 0.9, luma(c.rgb)) * 0.6 : 0.0; sss = drop ? 0.9 : 0.6;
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

    bool seamless = false;
#ifdef MATERIALS
    seamless = isSeamless(bid) || bid == ID_ICE;
#ifdef LABPBR
    seamless = seamless && sp.r + sp.g + sp.b <= 0.001;       // resource packs with materials keep theirs
#endif
    if (seamless) {
        vec3 e = eyeOffset() - scenePos; float dist = length(e);
#ifdef GB_TERRAIN
        vec3 mT = normalize(cross(abs(gN.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), gN)), mB = cross(gN, mT), mp = scenePos + cameraPosition;
#else       // items: pattern fixed to the face, which spans one block
        vec3 mT = normalize(tangent.xyz - gN * dot(gN, tangent.xyz) + 1e-5), mB = cross(gN, mT);
        vec2 l = (uv - sprite.xy) / max(sprite.zw, vec2(1e-6)) * 0.5;
        vec3 mp = mT * l.x + mB * l.y;
#endif
        seamlessMaterial(bid, toLinear(textureLod(gtexture, sprite.xy, 4.0).rgb), toLinear(c.rgb / max(tint.rgb, 0.05)), mp, gN, e / dist, dist, mat2x3(mT, mB), alb, N, smoothness);
    }
#endif
#if defined GB_TERRAIN && defined REALISTIC_MATERIALS
    bool crafted = isCrafted(matId), ore = isOre(matId);
    if ((crafted || ore || isGround(matId)) && sprite.z > 0.0
#ifdef LABPBR
        && sp.r + sp.g + sp.b <= 0.001
#endif
    ) {
        bool top = abs(gN.y) > 0.5, fringe = bid == ID_GRASS && !top && abs(tint.r - tint.g) > 0.02;
        vec3 wp = scenePos + fract(cameraPosition) + mod(floor(cameraPosition), 3040.0);      // keeps float precision far from the origin
        vec3 mT = crafted ? normalize(tangent.xyz) : abs(gN.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
        vec3 mB = crafted ? cross(mT, gN) : top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, -1.0, 0.0);
        vec2 q = vec2(dot(wp, mT), dot(wp, mB));
        float px = solidGround ? max(length(dFdx(q)), length(dFdy(q))) : length(scenePos) * 1.4 / viewHeight, hgt = 0.0;
        int id = matId; vec2 sm = sprite.xy, sh = sprite.zw; vec3 tn = tint.rgb;
#ifdef EDGE_BLEND
        int nid = 0; vec4 spr = vec4(0.0);
        if (!crafted && !ore && !fringe && !isPart(bid) && blendBlock(scenePos, gN, q, mT, mB, ditherT(gl_FragCoord.xy), px, nid, spr)) {
            vec2 tb = unpack8(spr.w); float own = max(tint.r, max(tint.g, tint.b));
            float shade = abs(tint.r - tint.g) > 0.02 ? min(own / 0.72, 1.0) : own;        // keep the baked occlusion
            id = nid; sm = spr.xy; sh = vec2(tb.y * 255.0) / vec2(textureSize(gtexture, 0)); tn = vec3(unpack8(spr.z), tb.x) * shade;
        }
#endif
        vec2 wr = (textureLod(noisetex, q * 0.9, 0.0).ra - 0.5) * (crafted ? (id == ID_LOG || isMineral(id) ? 1.6 : 0.35) : 2.4);      // bends the pixel grid
        vec2 fq = (uv - sprite.xy) / sprite.zw;
        if (crafted && (id == ID_FRAMED || isMineral(id))) fq = mix(fq, sign(fq) * 1.5 - fq, step(0.75, abs(fq)));       // no bevelled frame
        fq = crafted || ore ? fq * 0.5 + 0.5 : q;
        vec3 lt = toLinear(tn), mean = toLinear(textureLod(gtexture, sm, spriteLod(sh)).rgb), tx = smoothSprite(sm, sh, fq, wr, px), m = mean;
        if (crafted) craftedMaterial(id, tx, mean, q, id == ID_LOG && sprite.z > 0.0 && abs(dot(gN, vec3(0.0, 1.0, 0.0))) > 0.5, px, m, hgt, smoothness);
        else if (!ore) terrainMaterial(id, tx, mean, q, top && gN.y > 0.0, px, m, hgt, smoothness);
        if (id != ID_FRAMED) f0 = 0.035;
        if (ore) {      // the rim of an ore sprite shows the rock it sits in
            vec2 k = sh * 0.94;
            vec3 host = 0.25 * (textureLod(gtexture, sm + k, 0.0).rgb + textureLod(gtexture, sm - k, 0.0).rgb + textureLod(gtexture, sm + vec2(k.x, -k.y), 0.0).rgb + textureLod(gtexture, sm + vec2(-k.x, k.y), 0.0).rgb);
            oreMaterial(id, tx, toLinear(host), q, px, m, hgt, smoothness, f0, emission);
        }
        if (id == 102) emission = 0.16 * smoothstep(0.10, 0.45, tx.r);       // glow without the pixels of the sprite
        alb = m * lt; sss = id == ID_SNOW ? 0.45 : id == ID_GRASS && top ? 0.18 : 0.0;
        // bump from screen-space derivatives of the height
        vec3 sx = dFdx(scenePos), sy = dFdy(scenePos), r1 = cross(sy, gN), r2 = cross(gN, sx);
        float det = dot(sx, r1);
        vec3 g = sign(det) * (clamp(dFdx(hgt), -px, px) * r1 + clamp(dFdy(hgt), -px, px) * r2);
        vec3 bn = normalize(abs(det) * gN - g * SURFACE_BUMP);
        N = !solidGround ? gN : dot(bn, gN) > 0.2 ? bn : normalize(bn + gN);
        seamless = true;
    }
#endif
#ifdef GB_TERRAIN
    // relief derived from the texture itself, so reflections break up along the texels
    if (SURFACE_BUMP > 0.0 && (!seamless || isMetal(bid)) && N == gN && !isPlant(bid) && bid != ID_LEAVES && bid != ID_ICE && bid != 105) {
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
