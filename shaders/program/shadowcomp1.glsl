// Ripples and trampled plants around the camera, see interact.glsl
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#include "/lib/season.glsl"
#define IA_N 256
#define IA_S 8.0
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(32, 32, 1);
uniform usampler3D voxelSampler;
uniform vec3 relativeEyePosition;
layout(rgba16f) uniform image2D waveImg;
layout(r32ui) readonly uniform uimage2D stirImg;
layout(rgba16f) uniform image2D printImg;
layout(rgba32f) uniform image2D burstMidImg;

#ifdef INTERACTION
// How the player moves, in blocks per second. Seen from behind the camera swings around with every turn of the head: its own way says nothing.
// Last row of burstMidImg, one pair of texels per half frame: from the eyes to the camera, speed (smoothed: the game moves in ticks)
vec3 eyeSpeed() {
    int h = frameCounter + 1 & 1; vec3 was = imageLoad(burstMidImg, ivec2(h * 2, 4)).xyz, old = imageLoad(burstMidImg, ivec2(h * 2 + 1, 4)).xyz, v = (cameraPosition - previousCameraPosition - relativeEyePosition + was) / max(frameTime, 1e-3);
    return dot(v, v) > 900.0 ? vec3(0.0) : mix(old, v, 1.0 - exp(-14.0 * min(frameTime, 0.1)));          // so fast: carried off to another place
}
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
#if defined INTERACTION && defined COLORED_LIGHT
// height of the loose ground under a foot, in the world, or -9999. Thin snow lies in the same cell as the foot
float softGround(vec3 scene) {
    vec3 g = fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 v = ivec3(floor(scene + vec3(0.0, 0.06, 0.0) + g)); float y = scene.y + cameraPosition.y, top = floor(y + 0.45);
    if (any(lessThan(v, ivec3(1))) || any(greaterThanEqual(v, VOXEL_DIM - 1))) return -9999.0;
    if (int(texelFetch(voxelSampler, v, 0).r) == VX_SNOW) return y;
    v.y = int(floor(top - cameraPosition.y - 0.5 + g.y)); int id = int(texelFetch(voxelSampler, v, 0).r), up = int(texelFetch(voxelSampler, v + ivec3(0, 1, 0), 0).r);
    bool loose = id == VX_SAND || id == VX_SNOW || id == ID_SOULSAND || id == ID_GRAVEL || id == ID_CLAY || (isNatural(id) && snowAmount() > 0.6);
    if (!loose || (up != 0 && up != ID_PARTIAL) || y - top >= 0.12) return -9999.0;
    // not under water. Only its surface is in the voxel grid, everything below looks like air: go up to the first thing there is
    for (int i = 2; i < 40 && v.y + i < VOXEL_DIM.y; i++) { int o = int(texelFetch(voxelSampler, v + ivec3(0, i, 0), 0).r); if (o == ID_WATER) return -9999.0; if (o != 0 && o != ID_PARTIAL) break; }
    return top;
}
// Loose ground gives way along the path of the body. Kept is not the shape but the way to the path, 1 on it and 0 at TRACK_WIDE: trackHeight() in
// terrain.glsl makes a smooth trough with banks of it. b: how much of it is left
#define TRACK_WIDE 0.75
void prints(ivec2 gid, vec3 speed3) {
    ivec2 now = ivec2(floor(cameraPosition.xz)) * 16 + ivec2(floor(fract(cameraPosition.xz) * 16.0)), was = ivec2(floor(previousCameraPosition.xz)) * 16 + ivec2(floor(fract(previousCameraPosition.xz) * 16.0));
    vec3 eye = -relativeEyePosition, move = cameraPosition - previousCameraPosition; float feet = eye.y - 1.62 + cameraPosition.y, ground = -9999.0, speed = length(speed3.xz);
    bool walks = speed > 0.6 && speed < 12.0;
    if (walks) { ground = softGround(vec3(eye.x, feet - cameraPosition.y, eye.z)); walks = ground > -9000.0; }
    float keep = exp(-min(frameTime, 0.1) / mix(60.0, 12.0, rainStrength));
    for (int s = 0; s < 4; s++) {
        ivec2 t = gid * 2 + ivec2(s & 1, s >> 1), w = now - 256 + ((t - now + 256) & 511); vec3 d = imageLoad(printImg, t).rgb;
        if (any(lessThan(w, was - 256)) || any(greaterThanEqual(w, was + 256))) d = vec3(0.0);          // this texel stood for another place a moment ago
        vec2 xz = (vec2(w - ivec2(floor(cameraPosition.xz)) * 16) + 0.5) / 16.0 - fract(cameraPosition.xz); d.b *= keep; if (d.b < 0.02) d = vec3(0.0);
        if (walks) { float b = 1.0 - length(xz - eye.xz) / TRACK_WIDE; if (b > 0.0 && (b >= d.r * d.b || abs(d.g - ground) > 0.5)) d = vec3(b, ground, 1.0); }
        vec2 c = (xz + move.xz) * IA_S + fract(previousCameraPosition.xz * IA_S) + float(IA_N / 2);         // hooves and paws, see stir() in solid.glsl
        if (all(greaterThanEqual(c, vec2(0.0))) && all(lessThan(c, vec2(IA_N)))) {
            uint m = imageLoad(stirImg, ivec2(c)).r;
            if (m != 0u && (m & 65535u) == (uint(frameCounter) + 65535u & 65535u)) { float g = softGround(vec3(xz.x, float(m >> 16) / 16.0 - 512.0 - cameraPosition.y, xz.y)); if (g > -9000.0) d = vec3(max(d.r, 0.70), g, 1.0); }
        }
        imageStore(printImg, t, vec4(d, 0.0));
    }
}
#endif
void main() {
#ifdef INTERACTION
    vec3 way = eyeSpeed();
    if (gl_GlobalInvocationID.xy == uvec2(0u)) { int h = (frameCounter & 1) * 2; imageStore(burstMidImg, ivec2(h, 4), vec4(relativeEyePosition, 0.0)); imageStore(burstMidImg, ivec2(h + 1, 4), vec4(way, 0.0)); }
#endif
#if defined INTERACTION && defined COLORED_LIGHT
    prints(ivec2(gl_GlobalInvocationID.xy), way);
#endif
#ifdef INTERACTION
    ivec2 p = ivec2(gl_GlobalInvocationID.xy), q = p + ivec2(floor(cameraPosition.xz * IA_S) - floor(previousCameraPosition.xz * IA_S));
    vec2 xz = (vec2(p) + 0.5 - float(IA_N / 2) - fract(cameraPosition.xz * IA_S)) / IA_S;      // scene position
    vec4 c = last(q); float dt = min(frameTime, 0.025), v = length(way.xz), going = smoothstep(0.4, 1.6, v);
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
        cover *= mix(0.60 + 0.40 * sin(frameTimeCounter * 9.0), 0.94 + 0.06 * sin(frameTimeCounter * 17.0), going);          // bobbing: rings follow each other like on real water. Who swims on leaves a wedge with clear edges
        bool same = abs(c.a - level - cameraPosition.y) < 0.6;
        if (!same) c = vec4(0.0);
        float sum = last(q + ivec2(1, 0)).r + last(q - ivec2(1, 0)).r + last(q + ivec2(0, 1)).r + last(q - ivec2(0, 1)).r;
        c.g += (sum - 4.0 * c.r) * sq(mix(1.7, clamp(v * 0.42, 0.9, 2.2), going) * IA_S) * dt;             // wave equation. The waves of a wake are the ones that keep up with the swimmer: its edges open by about 25 degrees at any speed
        float fall = sat(abs(way.y) * 0.12);       // diving in or leaping out
        c.g += (cover - c.b) * 9.0 * dt * (15.0 + 34.0 * fall);                       // a body that moves pushes water up ahead and leaves a hollow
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
