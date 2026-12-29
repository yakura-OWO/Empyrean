#ifndef VOXEL_GLSL
#define VOXEL_GLSL
#include "/lib/blocks.glsl"
// Flood-filled coloured light, stored in a 128x128x128 grid that follows the camera.
uniform sampler3D floodSamplerA, floodSamplerB;

vec3 sceneToVoxel(vec3 scenePos) { return scenePos + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; }
vec3 sceneToFar(vec3 scenePos) { return scenePos / FAR_CELL + fract(cameraPosition / FAR_CELL) + vec3(FAR_DIM) * 0.5; }
float gridFade(vec3 v, ivec3 dim) { vec3 e = abs(v / vec3(dim) - 0.5) * 2.0; return 1.0 - smoothstep(0.80, 0.97, max(e.x, max(e.y, e.z))); }
bool inVoxel(vec3 v) { return all(greaterThan(v, vec3(1.0))) && all(lessThan(v, vec3(VOXEL_DIM) - 1.0)); }
vec3 sampleFlood(vec3 v) {
    vec3 uv = v / vec3(VOXEL_DIM.x, VOXEL_TALL, VOXEL_DIM.z);
    return (frameCounter & 1) == 0 ? textureLod(floodSamplerB, uv, 0.0).rgb : textureLod(floodSamplerA, uv, 0.0).rgb;
}
// How many blocks it is from here out from under the roof, 0 in the open, 4 at most: rain is blown in below the edge. The light of the sky cannot tell, it goes
// through glass, panes and bars at full strength. Smooth over three blocks, so that a single post, button or torch overhead leaves no dry spot
float roofCell(ivec3 p) { return (frameCounter & 1) == 0 ? texelFetch(floodSamplerB, p, 0).a : texelFetch(floodSamplerA, p, 0).a; }
float underRoof(vec3 scenePos, vec3 n) {
#ifdef COLORED_LIGHT
    vec3 v = sceneToVoxel(scenePos + n * 0.6), e = abs(v / vec3(VOXEL_DIM) - 0.5) * 2.0; float near1 = smoothstep(0.96, 0.88, max(e.x, max(e.y, e.z))); if (near1 <= 0.0) return 0.0;
    ivec3 c = ivec3(floor(v)); vec2 f = fract(v.xz) - 0.5; vec3 wx = vec3(0.5 * sq(0.5 - f.x), 0.75 - f.x * f.x, 0.5 * sq(0.5 + f.x)), wz = vec3(0.5 * sq(0.5 - f.y), 0.75 - f.y * f.y, 0.5 * sq(0.5 + f.y)); float all1 = 1e-4, d = 0.0;
    for (int i = 0; i < 9; i++) { int x = i % 3, z = i / 3; float a = mod(roofCell(c + ivec3(x - 1, 0, z - 1)), 16.0); if (a < 7.5) { all1 += wx[x] * wz[z]; d += wx[x] * wz[z] * a; } }          // walls do not count
    return d / all1 * near1;
#else
    return 0.0;
#endif
}
float openSky(float under) { return 1.0 - smoothstep(0.5, 3.0, under); }
vec3 lampHue(vec3 c) {
    c += warmLight * 2e-5; c /= max(c.r, max(c.g, c.b));
    return c / mix(1.0, luma(c) / luma(warmLight), 0.55);   // partially equalise perceived brightness
}
// hue of the light sources around; intensity keeps following the vanilla light map so walls never leak
vec3 blockLightHue(vec3 scenePos, vec3 n) {
#ifdef COLORED_LIGHT
    vec3 v = sceneToVoxel(scenePos + n * 0.55), far = sceneToFar(scenePos + n * 2.0);
    float fade = gridFade(v, VOXEL_DIM), farFade = gridFade(far, FAR_DIM);
    vec3 c = farFade > 0.0 && fade < 1.0 ? mix(warmLight, lampHue(sampleFlood(far + vec3(0.0, FAR_FLOOR, 0.0))), farFade) : warmLight;
    return fade > 0.0 ? mix(c, lampHue(sampleFlood(v)), fade) : c;
#else
    return warmLight;
#endif
}
#endif
