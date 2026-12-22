// The middle and the kind of every firework in the air, see particle_gs.glsl. Every invocation looks after one column of the table
#include "/lib/common.glsl"
layout(local_size_x = BURSTS) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(r32i) uniform iimage2D burstImg;
layout(rgba32f) uniform image2D burstMidImg;
// mid: middle and number of sparks, col: their colour. The others are those of the last frame. info: when it went off, how many sparks were in
// the group before (the white tail of the rocket), bit 0: it has asked its neighbours, bit 1: trails at this place, bits 2 to 6: the kinds that
// went off here, all sparks around it
shared vec4 mid[BURSTS], was[BURSTS], old[BURSTS], info[BURSTS], col[BURSTS], wasCol[BURSTS];
shared float young[BURSTS];
void main() {
    int i = int(gl_LocalInvocationID.x); float now = frameTimeCounter;
    int v[8]; for (int k = 0; k < 8; k++) v[k] = imageLoad(burstImg, ivec2(i, k)).r;
    float n = float(v[3]), m = 1.0 / max(n, 1.0); vec4 c = imageLoad(burstMidImg, ivec2(i, 1)), more = imageLoad(burstMidImg, ivec2(i, 3)), kind = c.w > 0.5 ? imageLoad(burstMidImg, ivec2(i, 2)) : vec4(0.0);
    if (n > 0.5) for (int k = 0; k < 8; k++) imageStore(burstImg, ivec2(i, k), ivec4(0));
    if (c.w < 0.5) more = vec4(now, 0.0, 0.0, 0.0); else if (kind.x > 5.5 && n - c.w > 5.0) more = vec4(now, c.w, 1.0, 0.0);
    mid[i] = vec4(vec3(v[0], v[1], v[2]) * m / 64.0, n); col[i] = vec4(vec3(v[4], v[5], v[6]) * m / 255.0, n); was[i] = imageLoad(burstMidImg, ivec2(i, 0)); wasCol[i] = c; old[i] = kind; info[i] = more;
    young[i] = i < BURSTS_NEW && now - more.x < 0.045 && now >= more.x ? n - more.y : 0.0;
    barrier();
    vec4 a = vec4(0.0);
    if (n > 0.5) {
        // groups of one colour close to each other are parts of the same burst
        // kind - x: 1 small ball, 2 large ball, 3 star, 4 creeper, 5 burst, 6 anything else, y: how many sparks there were, z: it leaves trails, w: it twinkles
        float born = 0.0, all = 0.0; bool fresh = i < BURSTS_NEW; int kinds = int(more.z) >> 1, asked = int(more.z) & 1;
        for (int k = 0; k < BURSTS; k++) if (mid[k].w > 0.5) {
            float d = distance(mid[k].xyz, mid[i].xyz);
            if (d < 9.0 && distance(col[k].rgb, col[i].rgb) < 0.16) a += vec4(mid[k].xyz, 1.0) * mid[k].w;
            if (d < 3.0) born += young[k];
            if (d < 6.0 && k < BURSTS_NEW && old[k].x < 5.5) { all += old[k].y; if (old[k].x > 0.5) kinds |= 1 << int(old[k].x + 0.5) | int(old[k].z + 0.5); }
            if (d < 6.0 && k >= BURSTS_NEW) kinds |= int(info[k].z) >> 1;
        }
        // Which firework it is: the game bursts every kind into a number of sparks of its own, all at once. One rocket may carry
        // several, they go off two ticks (0.1 seconds) apart: only what is that young counts
        if (kind.x < 0.5) kind = vec4(6.0, n, 0.0, 0.0);
        if (kind.x > 5.5 && young[i] > 0.5) {
            float k = abs(born - 70.0) < 4.0 ? 5.0 : abs(born - 98.0) < 5.0 ? 1.0 : abs(born - 121.0) < 5.0 ? 3.0 : abs(born - 265.0) < 8.0 ? 4.0 : abs(born - 386.0) < 10.0 ? 2.0 : 0.0;
            if (k > 0.5) kind = vec4(k, young[i], 0.0, 0.0);
        } else if (kind.x > 5.5 && asked == 0) {         // sparks that have begun to fade, and maybe to change their colour, take after the group they come from
            float best = 9.0; asked = 1;
            if (!fresh || min(col[i].r, min(col[i].g, col[i].b)) < 0.985) for (int q = 0; q < BURSTS; q++) if (old[q].x > 0.5 && old[q].x < 5.5) {
                float d = distance(was[q].xyz, mid[i].xyz) + distance(wasCol[q].rgb, col[i].rgb) * 14.0; if (d < best) { best = d; kind = vec4(old[q].x, n, old[q].zw); more.x = info[q].x; }
            }
        }
        // sparks fade after 1.2 seconds at the earliest, those of a trail right away. What twinkles hides some of them after 0.8 seconds
        more.z = float(kinds << 1 | asked); float age = now - more.x; more.w = max(more.w, all);          // many stars at one place would melt into a white ball
        if (fresh && kind.x < 5.5 && age < 1.15 && age > 0.0) { if (n > kind.y * 1.12) kind.z = 1.0; if (n < kind.y * 0.90) kind.w = 1.0; }
    }
    imageStore(burstMidImg, ivec2(i, 0), vec4(a.xyz / max(a.w, 1.0), a.w)); imageStore(burstMidImg, ivec2(i, 1), col[i]); imageStore(burstMidImg, ivec2(i, 2), kind); imageStore(burstMidImg, ivec2(i, 3), more);
}
