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
    // read with a spline: the ridges of a wake are only a few texels wide, straight filtering shows them as combs and stairs
    vec2 q = c - 0.5, f = fract(q), b = floor(q) + 0.5; vec4 wx = vec4(sq(1.0 - f.x) * (1.0 - f.x), 3.0 * f.x * f.x * f.x - 6.0 * f.x * f.x + 4.0, 0.0, f.x * f.x * f.x) / 6.0, wy = vec4(sq(1.0 - f.y) * (1.0 - f.y), 3.0 * f.y * f.y * f.y - 6.0 * f.y * f.y + 4.0, 0.0, f.y * f.y * f.y) / 6.0;
    wx.z = 1.0 - wx.x - wx.y - wx.w; wy.z = 1.0 - wy.x - wy.y - wy.w; vec4 dx = vec4(-0.5 * sq(1.0 - f.x), 1.5 * f.x * f.x - 2.0 * f.x, -1.5 * f.x * f.x + f.x + 0.5, 0.5 * f.x * f.x), dy = vec4(-0.5 * sq(1.0 - f.y), 1.5 * f.y * f.y - 2.0 * f.y, -1.5 * f.y * f.y + f.y + 0.5, 0.5 * f.y * f.y);
    vec2 g = vec2(0.0); for (int i = 0; i < 16; i++) { float h = iaRead(b + vec2(i & 3, i >> 2) - 1.0, IA_HALF).r; g += h * vec2(dx[i & 3] * wy[i >> 2], wx[i & 3] * dy[i >> 2]); }
    return g * IA_S * k;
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
