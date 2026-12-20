// Ripples and trampled plants around the camera, see interact.glsl
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#define IA_N 256
#define IA_S 8.0
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(32, 32, 1);
uniform usampler3D voxelSampler;
uniform vec3 relativeEyePosition;
layout(rgba16f) uniform image2D waveImg;
layout(r32ui) readonly uniform uimage2D stirImg;

#ifdef INTERACTION
vec4 last(ivec2 p) { return any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, ivec2(IA_N))) ? vec4(0.0) : imageLoad(waveImg, p + ivec2((frameCounter + 1 & 1) * IA_N, 0)); }
// scene height of the water surface in this column near the player, or -999
float waterLevel(vec2 xz, float feet) {
#ifdef COLORED_LIGHT
    vec3 v = vec3(xz.x, feet + 2.0, xz.y) + fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 p = ivec3(floor(v)); uint above = 1u;
    if (any(lessThan(p, ivec3(0, 9, 0))) || any(greaterThanEqual(p, VOXEL_DIM))) return -999.0;
    for (int i = 0; i < 8; i++) {
        uint id = texelFetch(voxelSampler, p, 0).r;
        if (id == uint(ID_WATER)) return above == uint(ID_WATER) || i == 0 ? -999.0 : float(p.y) + 0.89 - fract(cameraPosition.y) - float(VOXEL_DIM.y) * 0.5;
        if (id != 0u && id != uint(ID_PARTIAL)) return -999.0;
        above = id; p.y--;
    }
#endif
    return -999.0;
}
#endif
void main() {
#ifdef INTERACTION
    ivec2 p = ivec2(gl_GlobalInvocationID.xy), q = p + ivec2(floor(cameraPosition.xz * IA_S) - floor(previousCameraPosition.xz * IA_S));
    vec2 xz = (vec2(p) + 0.5 - float(IA_N / 2) - fract(cameraPosition.xz * IA_S)) / IA_S;      // scene position
    vec4 c = last(q); float dt = min(frameTime, 0.025);
    vec3 eye = -relativeEyePosition; float feet = eye.y - 1.62;
    float body = 1.0 - smoothstep(0.15, 0.60, length(xz - eye.xz)), level = waterLevel(xz, feet);
    // marks of the entities drawn in the last frame, see solid.glsl
    float mark = 0.0, my = 0.0;
    if (all(greaterThanEqual(q, ivec2(0))) && all(lessThan(q, ivec2(IA_N)))) {
        uint m = imageLoad(stirImg, q).r;
        // the image is never cleared: with a short frame number old marks came back to life again and again
        if (m != 0u && (m & 65535u) == (uint(frameCounter) + 65535u & 65535u)) { mark = 1.0; my = float(m >> 16) / 16.0 - 512.0; }
    }
    float around = (last(q + ivec2(1, 0)).b + last(q - ivec2(1, 0)).b + last(q + ivec2(0, 1)).b + last(q - ivec2(0, 1)).b) * 0.25;
    if (level > -900.0) {
        float cover = max(feet < level && feet + 1.9 > level ? body : 0.0, abs(my - level - cameraPosition.y) < 0.6 ? mark * 0.5 : 0.0);
        cover *= 0.60 + 0.40 * sin(frameTimeCounter * 14.0);          // bobbing: rings follow each other like on real water
        bool same = abs(c.a - level - cameraPosition.y) < 0.6;
        if (!same) c = vec4(0.0);
        float sum = last(q + ivec2(1, 0)).r + last(q - ivec2(1, 0)).r + last(q + ivec2(0, 1)).r + last(q - ivec2(0, 1)).r;
        c.g += (sum - 4.0 * c.r) * sq(2.3 * IA_S) * dt;             // wave equation, 2.3 blocks per second
        float fall = sat(abs(cameraPosition.y - previousCameraPosition.y) / max(frameTime, 1e-3) * 0.12);       // diving in or leaping out
        c.g += (cover - c.b) * 9.0 * dt * (13.0 + 16.0 * fall);                       // a body that moves pushes water up ahead and leaves a hollow
        c.g *= exp(-0.30 * dt); c.r += c.g * dt;
        c.r = mix(c.r, sum * 0.25, 0.35 * dt) * exp(-0.55 * dt);
        c.r = clamp(c.r, -0.35, 0.35); c.g = clamp(c.g, -8.0, 8.0);
        c.b = mix(c.b, cover, 1.0 - exp(-9.0 * dt)); c.a = level + cameraPosition.y;
    } else {
        float cover = max(body, mark), y = body > mark * 0.5 ? feet + cameraPosition.y : my;
        float old = mix(c.b, around, 0.10) * exp(-0.9 * dt);        // plants rise again within a few seconds
        if (cover > old) c = vec4(0.0, 0.0, mix(old, cover, 1.0 - exp(-13.0 * dt)), y);        // pushed over, not snapped
        else {
            if (c.b < 0.02) for (int i = 0; i < 4; i++) { vec4 s = last(q + ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1))[i]); if (s.b > 0.02) c.a = s.a; }
            c = vec4(0.0, 0.0, old < 0.004 ? 0.0 : old, c.a);
        }
    }
    imageStore(waveImg, p + ivec2((frameCounter & 1) * IA_N, 0), c);
#endif
}
