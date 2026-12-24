// The light level of the game ends 15 blocks from a lamp, so the middle of a great hall stays black however many lamps it has. This is the rest of their light.
// shadowcomp.glsl lists the lamps around the camera, deferred1.glsl picks one of them for each pixel and looks whether something stands in between
uniform usampler2D lampSampler;
uniform usampler3D voxelSampler, nearSampler;
const int LAMP_TRIES = 12;
vec3 lampAt(uint e) { return vec3(uvec3(e, e >> 7, e >> 13) & uvec3(127u, 63u, 127u)) + 0.5; }
// from v to a lamp in the voxel grid, leaping over empty space like traceVoxels()
bool seesLamp(vec3 v, vec3 to) {
    vec3 dir = to - v, inv = 1.0 / (max(abs(dir), vec3(1e-4)) * mix(vec3(-1.0), vec3(1.0), greaterThanEqual(dir, vec3(0.0)))), fw = step(0.0, dir);
    ivec3 p = ivec3(floor(v)), goal = ivec3(floor(to)), ahead = ivec3(fw);
    for (int i = 0; i < 40; i++) {
        int room = int(texelFetch(nearSampler, p >> 1, 0).r & 15u);
        ivec3 lo = room > 0 ? ((p >> 1) - room + 1) * 2 : p, hi = room > 0 ? ((p >> 1) + room) * 2 : p + 1;
        vec3 te = (mix(vec3(lo), vec3(hi), fw) - v) * inv;
        ivec3 e = te.x < te.y ? (te.x < te.z ? ivec3(1, 0, 0) : ivec3(0, 0, 1)) : (te.y < te.z ? ivec3(0, 1, 0) : ivec3(0, 0, 1));
        float t = dot(te, vec3(e)); if (t >= 1.0) return true;
        p = clamp(ivec3(floor(v + dir * t)), lo, hi - 1) * (1 - e) + (hi * ahead + (lo - 1) * (1 - ahead)) * e;
        if (p == goal) return true;
        if (stopsRay(int(texelFetch(voxelSampler, p, 0).r))) return false;
    }
    return false;
}
// as much light as blockCurve() would give, in the colour of the lamp
vec3 farLamps(vec3 scene, vec3 n, inout uint rs) {
    uint all = texelFetch(lampSampler, ivec2(0, LAMP_MAX / 128), 0).r, num = min(all, uint(LAMP_MAX)), pick = 0u;
    vec3 v = sceneToVoxel(scene + n * 0.1);
    if (num == 0u || !inVoxel(v)) return vec3(0.0);
    int tries = min(int(num), LAMP_TRIES); float sum = 0.0;
    for (int i = 0; i < tries; i++) {
        uint k = num <= uint(LAMP_TRIES) ? uint(i) : min(uint(rnd(rs) * float(num)), num - 1u), e = texelFetch(lampSampler, ivec2(k & 127u, k >> 7), 0).r;
        vec3 at = lampAt(e), d = at - v, b = abs(at / vec3(VOXEL_DIM) - 0.5) * 2.0; float r2 = dot(d, d), c = dot(d, n);
        if (c <= 0.0) continue;
        // near a lamp the light level does it. A lamp at the edge of the grid must not go on and off as the camera moves
        float w = c * inversesqrt(r2) / (1.0 + 0.22 * r2) * smoothstep(5.0, 14.0, sqrt(r2)) * (1.0 - smoothstep(0.80, 0.97, max(b.x, max(b.y, b.z))));
        sum += w; if (rnd(rs) * sum < w) pick = e;
    }
    if (sum <= 0.0 || !seesLamp(v, lampAt(pick) + (vec3(rnd(rs), rnd(rs), rnd(rs)) - 0.5) * 0.7)) return vec3(0.0);
    float l = sum * float(all) / float(tries);
    vec3 hue = emitColor(int(pick >> 20)); hue /= max(hue.r, max(hue.g, hue.b)); hue /= mix(1.0, luma(hue) / luma(warmLight), 0.55);
    return hue * l / (1.0 + l / 0.25);          // walls full of lamps: not brighter than close to one of them
}
