#ifndef VOXEL_GLSL
#define VOXEL_GLSL
#include "/lib/blocks.glsl"
// Flood-filled coloured light, stored in a 128x64x128 grid that follows the camera.
uniform sampler3D floodSamplerA, floodSamplerB;

vec3 sceneToVoxel(vec3 scenePos) { return scenePos + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; }
bool inVoxel(vec3 v) { return all(greaterThan(v, vec3(1.0))) && all(lessThan(v, vec3(VOXEL_DIM) - 1.0)); }
vec3 sampleFlood(vec3 v) {
    vec3 uv = v / vec3(VOXEL_DIM);
    return (frameCounter & 1) == 0 ? textureLod(floodSamplerB, uv, 0.0).rgb : textureLod(floodSamplerA, uv, 0.0).rgb;
}
// hue of nearby light sources; intensity keeps following the vanilla light map so walls never leak
vec3 blockLightHue(vec3 scenePos, vec3 n) {
#ifdef COLORED_LIGHT
    vec3 v = sceneToVoxel(scenePos + n * 0.55);
    vec3 e = abs(v / vec3(VOXEL_DIM) - 0.5) * 2.0;
    float fade = 1.0 - smoothstep(0.80, 0.97, max(e.x, max(e.y, e.z)));
    if (fade <= 0.0) return warmLight;
    vec3 c = sampleFlood(v) + warmLight * 2e-5;
    float m = max(c.r, max(c.g, c.b));
    c /= m;
    c /= mix(1.0, luma(c) / luma(warmLight), 0.55);   // partially equalise perceived brightness
    return mix(warmLight, c, fade);
#else
    return warmLight;
#endif
}
#endif
