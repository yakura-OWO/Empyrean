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
layout(rg16f) uniform image2D printImg;
layout(r32i) uniform iimage2D burstImg;
layout(rgba32f) writeonly uniform image2D burstMidImg;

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
#if defined INTERACTION && defined COLORED_LIGHT
// height of the loose ground under a foot, in the world, or -9999. Thin snow lies in the same cell as the foot
float softGround(vec3 scene) {
    vec3 g = fract(cameraPosition) + vec3(VOXEL_DIM) * 0.5; ivec3 v = ivec3(floor(scene + vec3(0.0, 0.06, 0.0) + g)); float y = scene.y + cameraPosition.y, top = floor(y + 0.45);
    if (any(lessThan(v, ivec3(1))) || any(greaterThanEqual(v, VOXEL_DIM - 1))) return -9999.0;
    if (int(texelFetch(voxelSampler, v, 0).r) == VX_SNOW) return y;
    v.y = int(floor(top - cameraPosition.y - 0.5 + g.y)); int id = int(texelFetch(voxelSampler, v, 0).r), up = int(texelFetch(voxelSampler, v + ivec3(0, 1, 0), 0).r);
    return (id == VX_SAND || id == VX_SNOW || id == ID_SOULSAND || id == ID_GRAVEL || id == ID_CLAY || (isNatural(id) && snowAmount() > 0.6)) && (up == 0 || up == ID_PARTIAL) && y - top < 0.12 ? top : -9999.0;
}
// a boot: sole and heel. p: from the middle of the foot, y towards the toes
float boot(vec2 p) { float sole = length(vec2(p.x / 0.092, (p.y - 0.060) / 0.145)), heel = length(vec2(p.x / 0.076, (p.y + 0.145) / 0.075)); return 1.0 - smoothstep(0.60, 1.40, min(sole, heel)); }
void prints(ivec2 gid) {
    ivec2 now = ivec2(floor(cameraPosition.xz)) * 16 + ivec2(floor(fract(cameraPosition.xz) * 16.0)), was = ivec2(floor(previousCameraPosition.xz)) * 16 + ivec2(floor(fract(previousCameraPosition.xz) * 16.0));
    vec3 eye = -relativeEyePosition, move = cameraPosition - previousCameraPosition; float feet = eye.y - 1.62 + cameraPosition.y, ground = -9999.0, speed = length(move.xz) / max(frameTime, 1e-3);
    bool walks = speed > 0.6 && speed < 12.0; vec2 dir = normalize(move.xz + vec2(1e-6, 0.0)), side = vec2(-dir.y, dir.x), foot = vec2(0.0);
    if (walks) {            // every step leaves one print that stays where it is until the next
        float stride = speed > 5.0 ? 0.95 : 0.72, phase = dot(mod(floor(cameraPosition.xz), 128.0) + fract(cameraPosition.xz) + eye.xz, dir) / stride, k = floor(phase);
        foot = eye.xz + dir * (k + 0.5 - phase) * stride + side * (mod(k, 2.0) < 0.5 ? 0.13 : -0.13); ground = softGround(vec3(foot.x, feet - cameraPosition.y, foot.y)); walks = ground > -9000.0;
    }
    float keep = exp(-min(frameTime, 0.1) / mix(60.0, 12.0, rainStrength));
    for (int s = 0; s < 4; s++) {
        ivec2 t = gid * 2 + ivec2(s & 1, s >> 1), w = now - 256 + ((t - now + 256) & 511); vec2 d = imageLoad(printImg, t).rg;
        if (any(lessThan(w, was - 256)) || any(greaterThanEqual(w, was + 256))) d = vec2(0.0);          // this texel stood for another place a moment ago
        vec2 xz = (vec2(w - ivec2(floor(cameraPosition.xz)) * 16) + 0.5) / 16.0 - fract(cameraPosition.xz); d.r *= keep; if (d.r < 0.01) d.r = 0.0;
        if (walks) { vec2 o = xz - foot; if (dot(o, o) < 0.12) { float b = boot(vec2(dot(o, side), dot(o, dir))); if (b > d.r || (b > 0.1 && abs(d.g - ground) > 0.5)) d = vec2(b, ground); } }
        vec2 c = (xz + move.xz) * IA_S + fract(previousCameraPosition.xz * IA_S) + float(IA_N / 2);         // hooves and paws, see stir() in solid.glsl
        if (all(greaterThanEqual(c, vec2(0.0))) && all(lessThan(c, vec2(IA_N)))) {
            uint m = imageLoad(stirImg, ivec2(c)).r;
            if (m != 0u && (m & 65535u) == (uint(frameCounter) + 65535u & 65535u)) { float g = softGround(vec3(xz.x, float(m >> 16) / 16.0 - 512.0 - cameraPosition.y, xz.y)); if (g > -9000.0) d = vec2(max(d.r, 0.60), g); }
        }
        imageStore(printImg, t, vec4(d, 0.0, 0.0));
    }
}
#endif
void main() {
    if (gl_GlobalInvocationID.x == 0u && gl_GlobalInvocationID.y == 0u) {          // the middle of every firework, see particle_gs.glsl
        vec4 mid[32]; vec3 col[32];
        for (int i = 0; i < 32; i++) {
            int v[8]; for (int k = 0; k < 8; k++) { v[k] = imageLoad(burstImg, ivec2(i, k)).r; imageStore(burstImg, ivec2(i, k), ivec4(0)); }
            float n = float(v[3]), m = 1.0 / max(n, 1.0); mid[i] = vec4(vec3(v[0], v[1], v[2]) * m / 64.0, n); col[i] = vec3(v[4], v[5], v[6]) * m / 255.0;
        }
        for (int i = 0; i < 32; i++) {          // groups of one colour close to each other are parts of the same burst
            vec4 a = vec4(0.0); if (mid[i].w > 0.5) for (int k = 0; k < 32; k++) if (mid[k].w > 0.5 && distance(mid[k].xyz, mid[i].xyz) < 9.0 && distance(col[k], col[i]) < 0.16) a += vec4(mid[k].xyz, 1.0) * mid[k].w;
            imageStore(burstMidImg, ivec2(i, 0), vec4(a.xyz / max(a.w, 1.0), a.w)); imageStore(burstMidImg, ivec2(i, 1), vec4(col[i], 1.0));
        }
    }
#if defined INTERACTION && defined COLORED_LIGHT
    prints(ivec2(gl_GlobalInvocationID.xy));
#endif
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
