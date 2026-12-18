// Shadow map + scene voxelisation for the coloured light flood fill
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
uniform sampler2D noisetex;
#include "/lib/water.glsl"

#ifdef VSH
in vec4 mc_Entity;
in vec4 mc_midTexCoord;
in vec4 at_midBlock;
out vec2 uv;
out vec4 tint;
out vec3 worldPos;
flat out int bid;
uniform int renderStage;
uniform sampler2D gtexture;
#include "/lib/waving.glsl"
#include "/lib/shadow.glsl"
#ifdef COLORED_LIGHT
layout(r8ui) writeonly uniform uimage3D voxelImg;
layout(rgba16) writeonly uniform image3D topImg;
layout(r8ui) writeonly uniform uimage3D brickImg;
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
    bid = 0;
    vec3 sp = (shadowModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
    bool terrain = renderStage == MC_RENDER_STAGE_TERRAIN_SOLID || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT
                || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED || renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT;
    if (terrain) {
        bid = int(max(mc_Entity.x, 0.0) + 0.5);
#ifdef COLORED_LIGHT
        if (gl_VertexID % 4 == 0) {
            vec3 v = sp + at_midBlock.xyz / 64.0 + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5;
            ivec3 iv = ivec3(floor(v));
            if (all(greaterThanEqual(iv, ivec3(0))) && all(lessThan(iv, VOXEL_DIM))) {
                uint id = uint(clamp(bid, 0, 255));
                if (bid == 0) id = 1u;                               // opaque
                else if (isPlant(bid)) id = 0u;
                else if ((bid >= 70 && bid < 99) || bid >= 130) id = 1u;
                if (id != 0u) {
                    imageStore(voxelImg, iv, uvec4(id, 0u, 0u, 0u));
#ifdef VOXEL_REFLECTIONS
                    // 8^3 bricks let reflection rays jump over empty space (second half of z: water)
                    if (id < uint(ID_STAINED) || id > uint(ID_PORTAL)) imageStore(brickImg, (iv >> 3) + ivec3(0, 0, bid == ID_WATER ? 16 : 0), uvec4(1u));
                    // remember which sprite this block shows, for world-space reflections
                    vec2 hs = abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy) * vec2(textureSize(gtexture, 0));
                    vec4 spr = vec4(mc_midTexCoord.xy, pack8(gl_Color.rg), pack8(vec2(gl_Color.b, max(hs.x, hs.y) / 255.0)));
                    bool overlay = id == 1u && abs(gl_Color.r - gl_Color.g) > 0.02;     // tinted grass fringe
                    vec3 ext = abs(abs(at_midBlock.xyz) - 32.0);        // torches, stairs etc. are not mirrored as full cubes
                    if (max(ext.x, max(ext.y, ext.z)) > 4.5) overlay = true;
                    if (gl_Normal.y > 0.5 && !overlay) imageStore(topImg, iv, spr);
                    else if (abs(gl_Normal.y) < 0.5 && !overlay) imageStore(sideImg, iv, spr);
#endif
                }
            }
        }
#endif
        float skyl = sat((gl_TextureMatrix[1] * gl_MultiTexCoord1).y);
        sp += wavingOffset(sp + cameraPosition, bid, gl_MultiTexCoord0.y < mc_midTexCoord.y, skyl);
    }
    worldPos = sp + cameraPosition;
    vec3 c = shadowClip(sp);
    c.xy /= shadowDistort(c.xy);
    c.z *= SHADOW_Z;
    gl_Position = vec4(c, 1.0);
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
uniform sampler2D gtexture;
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
    if (c.a < 0.1) discard;
    vec3 col = toLinear(c.rgb * tint.rgb);
    if ((bid >= ID_STAINED && bid <= ID_PORTAL)) {
        col = mix(vec3(1.0), col * 1.6, sat(c.a * 1.4));
        col = sat(col) * (bid == ID_PORTAL ? 0.5 : 0.95);
    }
    outCol = vec4(sqrt(col), 1.0);
}
#endif
