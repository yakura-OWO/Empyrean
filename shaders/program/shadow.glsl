// Shadow map + scene voxelisation for the coloured light flood fill
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
uniform sampler2D noisetex;
#define IA_LAST
#include "/lib/interact.glsl"
#include "/lib/water.glsl"

#ifdef VSH
in vec4 mc_Entity;
in vec4 mc_midTexCoord;
in vec4 at_midBlock;
out vec2 uv;
out vec4 tint;
out vec3 worldPos;
flat out int bid;
flat out vec2 mid;
flat out float facing;
flat out float leafy;
flat out float own;
uniform int entityId;           // see entity.properties
uniform int renderStage;
uniform sampler2D gtexture;
#include "/lib/waving.glsl"
#include "/lib/season.glsl"
#include "/lib/shadow.glsl"
#ifdef COLORED_LIGHT
layout(r8ui) writeonly uniform uimage3D voxelImg;
layout(rgba16) writeonly uniform image3D topImg;
layout(rgba16) writeonly uniform image3D sideImg;
#endif

#ifndef MC_RENDER_STAGE_TERRAIN_CUTOUT
#define MC_RENDER_STAGE_TERRAIN_CUTOUT -1
#endif
#ifndef MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED
#define MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED -1
#endif

void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    bid = 0; leafy = 1.0; own = entityId == 2 ? 1.0 : 0.0;
    mid = mc_midTexCoord.xy;
    facing = dot(mat3(shadowModelViewInverse) * (gl_NormalMatrix * gl_Normal), lightDirW);
    vec3 sp = (shadowModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
    bool terrain = renderStage == MC_RENDER_STAGE_TERRAIN_SOLID || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT
                || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED || renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT;
#ifdef MEADOW
    bool tuft = false;
#endif
    if (terrain) {
        bid = int(max(mc_Entity.x, 0.0) + 0.5);
#ifdef MEADOW
        tuft = bid >= ID_TUFT && bid < ID_TUFT + 3; if (tuft) bid -= ID_TUFT - ID_PLANT;
#endif
#ifdef COLORED_LIGHT
        if (gl_VertexID % 4 == 0) {
            vec3 v = sp + at_midBlock.xyz / 64.0 + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5;
            ivec3 iv = ivec3(floor(v));
            if (bid >= ID_EMISSIVE && bid < ID_ORE || bid == ID_GLOWSTONE || bid == ID_LANTERN || bid == ID_CAMPFIRE || bid == ID_SOULFIRE || bid == ID_EGG || bid == ID_CRYING) {
                ivec3 f = ivec3(floor((sp + at_midBlock.xyz / 64.0) / FAR_CELL + fract(cameraPosition / FAR_CELL) + vec3(FAR_DIM) * 0.5));
                if (all(greaterThanEqual(f, ivec3(0))) && all(lessThan(f, FAR_DIM))) imageStore(voxelImg, f + ivec3(0, FAR_FLOOR, 0), uvec4(bid == ID_CAMPFIRE ? VX_CAMPFIRE : bid == ID_SOULFIRE ? VX_CAMPFIRE + 1 : bid == ID_EGG ? VX_EGG : bid, 0, 0, 0));
            }
            if (all(greaterThanEqual(iv, ivec3(0))) && all(lessThan(iv, VOXEL_DIM))) {
                uint id = uint(clamp(bid, 0, 255));
                if (bid == 0) id = 1u;                               // opaque
                else if (isLeaves(bid)) id = uint(ID_LEAVES);
                else if (bid == ID_MUD) id = uint(ID_CLAY);
                else if (bid == ID_CAMPFIRE) id = uint(VX_CAMPFIRE);
                else if (bid == ID_SOULFIRE) id = uint(VX_CAMPFIRE + 1);
                else if (bid == ID_EGG) id = uint(VX_EGG);
                else if (isPlant(bid)) id = 0u;
                else if (bid == ID_METAL_THIN || bid == ID_DEADFIRE || isPart(bid)) id = uint(ID_PARTIAL);
                else if ((bid >= ID_PLASTER && bid < 99) || bid >= 130) id = uint(voxelKind(bid));
                if (id != 0u) {
                    imageStore(voxelImg, iv, uvec4(id, 0u, 0u, 0u));
#ifdef VOXEL_REFLECTIONS
                    // remember which sprite this block shows, for world-space reflections
                    vec2 hs = abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy) * vec2(textureSize(gtexture, 0));
                    // The vertex colour also holds ambient occlusion, which differs between the faces that share this
                    // texel: whichever was written last won, and reflections flickered. Keep only the biome hue.
                    vec3 gc = bid == ID_GRASS || isLeaves(bid) ? seasonPlant(gl_Color.rgb, bid, sat(textureLod(noisetex, floor(sp.xz + at_midBlock.xz / 64.0 + cameraPosition.xz) / 41.0, 0.0).r * 1.5 - 0.25)) : gl_Color.rgb;
                    float hi = max(gc.r, max(gc.g, gc.b)), lo = min(gc.r, min(gc.g, gc.b));
                    vec3 hue = hi - lo > 0.06 * hi ? gc / hi * 0.70 : vec3(1.0);
                    vec4 spr = vec4(mc_midTexCoord.xy, pack8(hue.rg), pack8(vec2(hue.b, max(hs.x, hs.y) / 255.0)));
                    vec3 ext = abs(abs(at_midBlock.xyz) - 32.0);        // torches, stairs etc. are not mirrored as full cubes
                    // crossed quads and thin layers reach the edges of the block, but they are no cubes either
                    bool partial = max(ext.x, max(ext.y, ext.z)) > 4.5 || max(abs(gl_Normal.x), max(abs(gl_Normal.y), abs(gl_Normal.z))) < 0.9 || bid == ID_CLUSTER || bid == ID_FROST || bid == 107 || bid == 115 || bid == 118 || bid == 121;
                    bool overlay = partial || ((id == 1u || id == uint(ID_GRASS)) && isTinted(gl_Color.rgb));     // tinted fringe on grass sides
                    if (gl_Normal.y > 0.5 && !partial) imageStore(topImg, iv, spr);
                    else if (abs(gl_Normal.y) < 0.5 && !overlay) imageStore(sideImg, iv, spr);
#endif
                }
            }
        }
#endif
        if (bid == ID_BLOSSOM || bid == ID_LEAVES) leafy = bid == ID_BLOSSOM ? leafAmount() : mix(1.0, leafAmount(), seasonPlace(gl_Color.rgb) * float(isTinted(gl_Color.rgb)));
        float skyl = sat((gl_TextureMatrix[1] * gl_MultiTexCoord1).y);
        sp += wavingOffset(sp + cameraPosition, bid, gl_MultiTexCoord0.y < mc_midTexCoord.y, skyl, at_midBlock.xyz / 64.0);
    }
#ifdef REALISTIC_MATERIALS
    if (terrain && drawnAs(bid) == bid && (bid == ID_CAMPFIRE || bid == ID_SOULFIRE || bid == ID_DEADFIRE)) {          // the cone of logs that is drawn instead of the model, see terrain_gs.glsl
        vec3 o = at_midBlock.xyz / 64.0; sp.xz += o.xz * mix(0.40, 0.90, smoothstep(0.0, 0.6, 0.5 - o.y));
    }
#endif
    worldPos = sp + cameraPosition;
    vec3 c = shadowClip(sp);
    c.xy /= shadowDistort(c.xy);
    c.z *= SHADOW_Z;
    gl_Position = vec4(c, 1.0);
    // the narrow top and bottom of glass panes would draw coloured lines on the ground
    if (terrain && bid >= ID_STAINED && bid <= ID_GLASS && abs(gl_Normal.y) > 0.5 && min(abs(at_midBlock.x), abs(at_midBlock.z)) < 8.0) gl_Position = vec4(-2.0, -2.0, -2.0, 1.0);
#ifdef COMBED
    if (tuft) gl_Position = vec4(-2.0, -2.0, -2.0, 1.0);          // it is drawn as blades, which are too fine for a shadow
#endif
#ifdef DIM_NETHER
    gl_Position = vec4(-2.0, -2.0, -2.0, 1.0);      // only the voxelisation matters here
#endif
}
#endif

#ifdef FSH
in vec2 uv;
in vec4 tint;
in vec3 worldPos;
flat in int bid;
flat in vec2 mid;
flat in float facing;
flat in float leafy;
flat in float own;
uniform sampler2D gtexture;
#if defined SH_WATER && defined COLORED_SHADOWS
uniform sampler2D shadowtex1;
layout(r32ui) uniform uimage2D glassImg;
#endif
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;

void main() {
    if (bid == ID_WATER) {
        float caustic = 1.0;
#ifdef WATER_CAUSTICS
        // light focusing: area ratio of a small surface patch before / after refraction
        vec3 L = lightDirW;
        float far2 = length(worldPos.xz - cameraPosition.xz);
        vec3 n = waterNormal(worldPos.xz, 5);
        n = normalize(n - vec3(iaSlope(worldPos - cameraPosition), 0.0).xzy);
        vec3 r = refract(-L, n, 1.0 / 1.333), r0 = refract(-L, vec3(0.0, 1.0, 0.0), 1.0 / 1.333);
        vec2 d = (r.xz / -r.y - r0.xz / -r0.y) * 4.5;
        vec2 np = worldPos.xz + d;
        vec2 ox = dFdx(worldPos.xz), oy = dFdy(worldPos.xz), nx = dFdx(np), ny = dFdy(np);
        float a0 = abs(ox.x * oy.y - ox.y * oy.x), a1 = abs(nx.x * ny.y - nx.y * ny.x);
        if (far2 < 72.0) caustic = clamp(a0 / max(a1, a0 * 0.2), 0.25, 4.0);
        
#endif
        outCol = vec4(vec3(caustic * 0.25), 0.0);
        return;
    }
    vec4 c = texture(gtexture, uv);
#ifdef CONNECTED_BLOCKS
    if (bid >= ID_STAINED && bid <= ID_GLASS) c = textureLod(gtexture, mid, 0.0);      // no frames in the light either
#endif
    if (c.a < 0.1) discard;
    if (leafy < 0.97 && hash12(floor(uv * vec2(textureSize(gtexture, 0))) + floor(mod(worldPos.xz + worldPos.y, 64.0)) * 17.0) > mix(0.20, 1.0, leafy)) discard;
    vec3 col = toLinear(c.rgb * tint.rgb);
    if ((bid >= ID_STAINED && bid <= ID_PORTAL)) {
        if (bid < ID_GLASS) col = mix(vec3(1.0), max(col / max(max(col.r, max(col.g, col.b)), 0.12), 0.03), sat(c.a * 2.2));   // dyed glass is a filter
        else col = mix(vec3(1.0), col * 1.6, sat(c.a * (bid == ID_ICE ? 0.5 : 1.4)));
        col = sat(col) * (bid == ID_PORTAL ? 0.5 : 0.95);
#if defined SH_WATER && defined COLORED_SHADOWS
        // The map only keeps the pane closest to the light. Optical density of all panes above the first
        // solid surface is summed per texel instead, which does not depend on the draw order.
        ivec2 px = ivec2(gl_FragCoord.xy);
        float k = max(float(shadowMapResolution) / 2048.0, 1.0);
        ivec2 q = ivec2(vec2(px) / k);
        if (facing > 0.0 && ivec2((vec2(q) + 0.5) * k) == px && gl_FragCoord.z < texelFetch(shadowtex1, px, 0).r) {
            uvec3 d = uvec3(clamp(-log2(max(col, 1e-3)) * 32.0, 0.0, 170.0) + 0.5);
            imageAtomicAdd(glassImg, q, d.r | d.g << 10 | d.b << 20);
        }
#endif
    }
    outCol = vec4(sqrt(col), own > 0.5 ? 0.75 : 1.0);          // the mark of the own body, see ownBody()
}
#endif
