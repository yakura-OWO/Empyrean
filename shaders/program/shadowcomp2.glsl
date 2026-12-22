// The middle and the kind of every firework in the air, see particle_gs.glsl. A program of its own: with these tables on board every cell of the ripples took ten times as long
#include "/lib/common.glsl"
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(r32i) uniform iimage2D burstImg;
layout(rgba32f) uniform image2D burstMidImg;
void main() {
    vec4 mid[BURSTS], was[BURSTS], old[BURSTS], info[BURSTS], keep[BURSTS * 3], col[BURSTS]; float young[BURSTS], now = frameTimeCounter;
    for (int i = 0; i < BURSTS; i++) {
        int v[8]; for (int k = 0; k < 8; k++) { v[k] = imageLoad(burstImg, ivec2(i, k)).r; imageStore(burstImg, ivec2(i, k), ivec4(0)); }
        float n = float(v[3]), m = 1.0 / max(n, 1.0); mid[i] = vec4(vec3(v[0], v[1], v[2]) * m / 64.0, n); was[i] = imageLoad(burstMidImg, ivec2(i, 0)); vec4 c = imageLoad(burstMidImg, ivec2(i, 1));
        col[i] = vec4(vec3(v[4], v[5], v[6]) * m / 255.0, n); old[i] = c.w > 0.5 ? imageLoad(burstMidImg, ivec2(i, 2)) : vec4(0.0); info[i] = imageLoad(burstMidImg, ivec2(i, 3));
        // info: when it went off, how many sparks were in the group before (the white tail of the rocket), bit 0: it has asked its neighbours, bit 1: trails at this place, bits 2 to 6: the kinds that went off here, all sparks around it
        if (c.w < 0.5) info[i] = vec4(now, 0.0, 0.0, 0.0); else if (old[i].x > 5.5 && n - c.w > 5.0) info[i] = vec4(now, c.w, 1.0, 0.0);
        young[i] = i < BURSTS_NEW && now - info[i].x < 0.045 && now >= info[i].x ? n - info[i].y : 0.0;
    }
    for (int i = 0; i < BURSTS; i++) {          // groups of one colour close to each other are parts of the same burst
        vec4 a = vec4(0.0), kind = old[i], more = info[i]; float born = 0.0, all = 0.0; int kinds = int(more.z) >> 1; float n = mid[i].w; bool fresh = i < BURSTS_NEW; int asked = int(more.z) & 1;
        // x: 1 small ball, 2 large ball, 3 star, 4 creeper, 5 burst, 6 anything else, y: how many sparks there were, z: it leaves trails, w: it twinkles
        if (n > 0.5) {
            for (int k = 0; k < BURSTS; k++) if (mid[k].w > 0.5) {
                float d = distance(mid[k].xyz, mid[i].xyz); if (d < 9.0 && distance(col[k].rgb, col[i].rgb) < 0.16) a += vec4(mid[k].xyz, 1.0) * mid[k].w; if (d < 3.0) born += young[k]; if (d < 6.0 && k < BURSTS_NEW && old[k].x < 5.5) { all += old[k].y; if (old[k].x > 0.5) kinds |= 1 << int(old[k].x + 0.5) | int(old[k].z + 0.5); } if (d < 6.0 && k >= BURSTS_NEW) kinds |= int(info[k].z) >> 1;
            }
            // Which firework it is: the game bursts every kind into a number of sparks of its own, all at once. One rocket may carry
            // several, they go off two ticks (0.1 seconds) apart: only what is that young counts
            if (kind.x < 0.5) kind = vec4(6.0, n, 0.0, 0.0);
            if (kind.x > 5.5 && young[i] > 0.5) {
                float k = abs(born - 70.0) < 4.0 ? 5.0 : abs(born - 98.0) < 5.0 ? 1.0 : abs(born - 121.0) < 5.0 ? 3.0 : abs(born - 265.0) < 8.0 ? 4.0 : abs(born - 386.0) < 10.0 ? 2.0 : 0.0;
                if (k > 0.5) kind = vec4(k, young[i], 0.0, 0.0);
            } else if (kind.x > 5.5 && (int(more.z) & 1) == 0) {         // sparks that have begun to fade, and maybe to change their colour, take after the group they come from
                float best = 9.0; asked = 1;
                if (!fresh || min(col[i].r, min(col[i].g, col[i].b)) < 0.985) for (int q = 0; q < BURSTS; q++) if (old[q].x > 0.5 && old[q].x < 5.5) { float d = distance(was[q].xyz, mid[i].xyz) + distance(imageLoad(burstMidImg, ivec2(q, 1)).rgb, col[i].rgb) * 14.0; if (d < best) { best = d; kind = vec4(old[q].x, n, old[q].zw); more.x = info[q].x; } }
            }
            // sparks fade after 1.2 seconds at the earliest, those of a trail right away. What twinkles hides some of them after 0.8 seconds
            more.z = float(kinds << 1 | asked); float age = now - more.x; more.w = max(more.w, all);          // many stars at one place would melt into a white ball
            if (fresh && kind.x < 5.5 && age < 1.15 && age > 0.0) { if (n > kind.y * 1.12) kind.z = 1.0; if (n < kind.y * 0.90) kind.w = 1.0; }
        }
        keep[i * 3] = vec4(a.xyz / max(a.w, 1.0), a.w); keep[i * 3 + 1] = kind; keep[i * 3 + 2] = more;
    }
    for (int i = 0; i < BURSTS; i++) { imageStore(burstMidImg, ivec2(i, 0), keep[i * 3]); imageStore(burstMidImg, ivec2(i, 1), col[i]); imageStore(burstMidImg, ivec2(i, 2), keep[i * 3 + 1]); imageStore(burstMidImg, ivec2(i, 3), keep[i * 3 + 2]); }
}
