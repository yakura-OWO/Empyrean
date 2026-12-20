#ifndef INTERACT_GLSL
#define INTERACT_GLSL
// Traces that players, animals and boats leave around the camera: ripples on water, plants pushed aside.
// One map of 32x32 blocks, 8 texels per block, centred on the camera. Both halves of the image alternate between frames.
// r: height of the water in blocks, g: its speed, b: how much a body covers the spot, a: world height of that body or of the water
#define IA_N 256
#define IA_S 8.0
uniform sampler2D waveSampler;
// half: which frame wrote it, cam: camera position of that frame
vec2 iaCoord(vec3 scene, vec3 cam) { return (scene.xz + cameraPosition.xz - cam.xz) * IA_S + fract(cam.xz * IA_S) + float(IA_N / 2); }
vec4 iaRead(vec2 c, int half1) { return textureLod(waveSampler, (clamp(c, vec2(1.0), vec2(float(IA_N) - 1.0)) + vec2(float(half1 * IA_N), 0.0)) / vec2(IA_N * 2, IA_N), 0.0); }
float iaFade(vec2 c) { vec2 d = abs(c / float(IA_N) - 0.5); return 1.0 - smoothstep(0.38, 0.48, max(d.x, d.y)); }
#ifdef IA_LAST          // the shadow pass runs before the map of this frame exists
#define IA_HALF ((frameCounter + 1) & 1)
#define IA_CAM previousCameraPosition
#else
#define IA_HALF (frameCounter & 1)
#define IA_CAM cameraPosition
#endif
// slope of the ripples at a point of a water surface
vec2 iaSlope(vec3 scene) {
#ifdef INTERACTION
    vec2 c = iaCoord(scene, IA_CAM); float k = iaFade(c);
    if (k <= 0.0 || abs(iaRead(c, IA_HALF).a - scene.y - cameraPosition.y) > 0.7) return vec2(0.0);
    vec2 e = vec2(1.0, 0.0);
    return vec2(iaRead(c + e.xy, IA_HALF).r - iaRead(c - e.xy, IA_HALF).r, iaRead(c + e.yx, IA_HALF).r - iaRead(c - e.yx, IA_HALF).r) * IA_S * 0.5 * k;
#else
    return vec2(0.0);
#endif
}
float iaHeight(vec3 scene) {
#ifdef INTERACTION
    vec2 c = iaCoord(scene, IA_CAM); vec4 s = iaRead(c, IA_HALF);
    return abs(s.a - scene.y - cameraPosition.y) > 0.7 ? 0.0 : s.r * iaFade(c);
#else
    return 0.0;
#endif
}
// shift of the tip of a plant
vec3 iaPush(vec3 scene) {
#ifdef INTERACTION
    vec2 c = iaCoord(scene, IA_CAM); float k = iaFade(c), y = scene.y + cameraPosition.y;
    if (k <= 0.0) return vec3(0.0);
    vec2 g = vec2(0.0); float mid = 0.0;
    for (int i = 0; i < 9; i++) {
        vec2 o = vec2(i % 3 - 1, i / 3 - 1); vec4 s = iaRead(c + o * 2.5, IA_HALF);
        float b = s.b * (1.0 - smoothstep(0.9, 1.6, abs(s.a + 0.6 - y)));
        g -= o * b; mid += b;
    }
    mid /= 9.0; float l = length(g);
    vec2 p = g / max(l, 1e-3) * min(l * 0.30, 0.55);
    return vec3(p.x, -0.42 * mid - 0.35 * dot(p, p), p.y) * k;
#else
    return vec3(0.0);
#endif
}
#endif
