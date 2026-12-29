#ifndef LATE_GLSL
#define LATE_GLSL
// Whatever is see-through: chips of glass, smoke, dropped ice, cracks, the skin of players. Since Minecraft 26 the game draws it after the
// deferred passes, where nothing lights a G-buffer any more, and it stayed black. Older versions draw it before them. So deferred4 leaves
// a note with the number of the frame (see crystals.glsl), and what comes after it lights itself
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#include "/lib/mirror.glsl"
#include "/lib/sun.glsl"
uniform sampler2D burstSampler;
bool isLate() { return texelFetch(burstSampler, LIT_NOTE, 0).r == float(frameCounter); }
vec3 lightNow(vec3 alb, vec3 N, vec3 gN, float smoothness, float f0, float emission, float sss, float ao) {
    Surface s; s.albedo = alb; s.N = N; s.roughness = max(sq(1.0 - smoothness), 0.002); s.metal = f0 > 0.898 ? 1.0 : 0.0;
    s.F0 = mix(vec3(max(f0, 0.02)), alb, s.metal); s.emission = emission; s.sss = sss; s.lm = lm;
#ifdef GB_HAND
    ownHand = true;
#endif
    vec3 V = normalize(eyeOffset() - scenePos); float thick; vec3 sh = sunShadow(scenePos, N, gN, sss, lm.y, thick), col = shadeDiffuse(s, scenePos, V, sh, thick, vec3(0.0), ao);
    // the mirror of the later passes only knows what was there before
    float shine = smoothstep(0.35, 0.75, smoothness);
    if (shine > 0.0) {
        vec3 r = skyReflect(reflect(-V, N)) * envBRDF(s.F0, s.roughness, max(dot(N, V), 0.0));
#ifdef DIM_OW
        r *= smoothstep(0.35, 0.92, lm.y);
#endif
#ifndef DIM_NETHER
        r += min(skyData(0) * sh * specGGX(N, V, lightDirW, s.F0, max(s.roughness, 0.01)), vec3(60.0));
#endif
        col += r * shine;
    }
    return col;
}
#endif
