// The middle and the kind of every firework in the air, see particle_gs.glsl. Every invocation looks after one column of the table. In the end the first
// one goes through the list of shells and rockets, see show.glsl
#include "/lib/common.glsl"
#define SHOW_WRITER
#include "/lib/show.glsl"
layout(local_size_x = BURSTS) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(r32i) uniform iimage2D burstImg;
layout(rgba32f) uniform image2D burstMidImg;
// mid: middle and number of sparks, col: their colour. The others are those of the last frame. info: when it went off, how many sparks were in
// the group before (the white tail of the rocket), bit 0: it has asked its neighbours, bit 1: trails at this place, bits 2 to 6: the kinds that
// went off here, all sparks around it
shared vec4 mid[BURSTS], was[BURSTS], old[BURSTS], info[BURSTS], col[BURSTS], wasCol[BURSTS];
shared float young[BURSTS];
shared vec4 shell[SHELLS][6], flight[FLIGHTS][3], rocket[FLIGHTS]; shared uint rockets; shared int news[BURSTS];         // news: kind of what has just burst
void rowsOf(int i, int n) { for (int k = 0; k < 6; k++) shell[i][k] = shell[n][k]; }
// The rockets the game has drawn in the last frame. Every cell of two blocks sums up the corners it holds
void findRockets(int i) {
    for (int j = 0; j < 4; j++) {
        ivec2 p = ivec2(i, 8 + j * 4); int n = imageLoad(burstImg, p + ivec2(0, 3)).r; if (n < 1) continue;
        vec3 w = vec3(imageLoad(burstImg, p).r, imageLoad(burstImg, p + ivec2(0, 1)).r, imageLoad(burstImg, p + ivec2(0, 2)).r) / float(n) / 64.0; for (int k = 0; k < 4; k++) imageStore(burstImg, p + ivec2(0, k), ivec4(0));
        uint at = atomicAdd(rockets, 1u); if (at < uint(FLIGHTS)) rocket[at] = vec4(w, float(n));
    }
}
bool seen(vec3 scene) { vec4 c = gbufferProjection * vec4(sceneToView(scene), 1.0); return c.w > 0.0 && all(lessThan(abs(c.xy), vec2(c.w * 0.96))); }
void flights(inout int nf) {
    float now = frameTimeCounter; int nr = min(int(rockets), FLIGHTS), keep = 0;
    for (int i = 1; i < nr; i++) for (int j = 0; j < i; j++) if (rocket[i].w > 0.0 && rocket[j].w > 0.0 && distance(rocket[i].xyz, rocket[j].xyz) < 0.9) {          // one rocket on the border of two cells
        rocket[j] = vec4(mix(rocket[j].xyz, rocket[i].xyz, rocket[i].w / (rocket[i].w + rocket[j].w)), rocket[i].w + rocket[j].w); rocket[i].w = 0.0;
    }
    for (int i = 0; i < nf; i++) {
        vec4 a = flight[i][0], b = flight[i][1], c = flight[i][2]; float t = now - b.w; if (t < 0.0 || t > 14.0 || (c.x > 0.0 && now - c.x > SMOKE_LIFE)) continue;
        if (c.x <= 0.0) {
            float away = 3.2; int at = -1; vec3 to = c.w > 0.5 ? a.xyz : vec3(a.x, b.y + climbed(t), a.z);
            for (int j = 0; j < nr; j++) if (rocket[j].w > 0.0) { vec3 d = showNear(rocket[j].xyz, to) - to; float l = length(d * vec3(1.0, 0.7, 1.0)); if (l < away) { away = l; at = j; } }
            if (at >= 0) {
                vec3 w = showNear(rocket[at].xyz, b.xyz); rocket[at].w = 0.0; float dt = max(now - a.w, 1e-3), v = (w.y - a.y) / dt, side = length(w.xz - a.xz) / dt, tv = max(v - 1.0, 0.0) / 16.0; c.z += 1.0;
                if (c.z > 1.5 && c.z < 5.5 && dt < 0.2) {        // first seen on its way: its speed tells how long it has been flying. Shot from a crossbow it does not climb like a rocket at all
                    if (v > 31.0 || side > max(v, 2.0) * 0.9) c.w = 1.0; else if (tv > t + 0.25) { b.w = now - tv; b.y = w.y - climbed(tv); }
                } else if (c.w < 0.5) b.w = mix(b.w, now - climbTime(w.y - b.y), 0.12);
                a = vec4(w, now); c.y = v;
            } else {
                if (c.w < 0.5) { a.y = b.y + climbed(t); vec3 s = showScene(a.xyz); if (now - a.w > 0.12 && length(s) < 56.0 && seen(s)) c.x = now; } else if (now - a.w > 0.12) c.x = now;
                if (t > 3.1) c.x = now;
            }
        }
        flight[keep][0] = a; flight[keep][1] = b; flight[keep][2] = c; keep++;
    }
    // the game may still show a rocket for a moment after it has burst
    for (int j = 0; j < nr; j++) for (int i = 0; i < keep; i++) if (flight[i][2].x > 0.0 && now - flight[i][2].x < 0.5 && distance(showNear(flight[i][0].xyz, rocket[j].xyz), rocket[j].xyz) < 6.0) rocket[j].w = 0.0;
    for (int j = 0; j < nr && keep < FLIGHTS; j++) if (rocket[j].w > 0.0) { flight[keep][0] = vec4(rocket[j].xyz, now); flight[keep][1] = vec4(rocket[j].xyz - vec3(0.0, 0.05, 0.0), now); flight[keep][2] = vec4(0.0, 0.0, 1.0, 0.0); keep++; }
    nf = keep;
}
void shells(inout int ns, int nf) {
    float now = frameTimeCounter; int keep = 0;
    for (int i = 0; i < ns; i++) {
        float age = now - shell[i][0].w; int kind = int(shell[i][1].w + 0.5); if (age < 0.0 || age > max(shellBurn(kind, true) + 1.5, SMOKE_LIFE)) continue;
        if (keep != i) rowsOf(keep, i); keep++;
    }
    ns = keep;
    for (int i = 0; i < BURSTS_NEW; i++) if (news[i] > 0) {
        if (ns == SHELLS) { for (int k = 1; k < SHELLS; k++) rowsOf(k - 1, k); ns--; }
        vec3 c = mid[i].xyz; float base = mod(floor(cameraPosition.y), 1024.0); bool known = false; vec3 w = c;
        for (int k = 0; k < nf; k++) {          // the rocket it comes from
            vec3 d = showNear(flight[k][0].xyz, c) - c; if (dot(d.xz, d.xz) < 9.0 && abs(d.y) < 8.0 && (flight[k][2].x <= 0.0 || now - flight[k][2].x < 0.3)) { known = true; if (flight[k][2].x <= 0.0) flight[k][2].x = now; base = flight[k][2].w > 0.5 ? c.y : flight[k][1].y; }
        }
        if (!known) base = c.y - clamp(c.y - base, 0.0, 55.0);          // nobody has seen it start: most likely from the ground the player stands on
        w.y += (c.y - base) * (FIREWORK_HEIGHT - 1.0); vec3 eye = normalize(-showScene(w) + 1e-4); float seed = hash12(c.xz * 1.37 + c.y); int own = 0;
        for (int k = 0; k < ns; k++) if (shell[k][0].w > now - 0.03 && distance(shell[k][5].xyz, c) < 3.0 && int(shell[k][1].w + 0.5) == news[i]) { if (own == 0) { w = shell[k][0].xyz; c = shell[k][5].xyz; seed = shell[k][3].x; } own++; }
        shell[ns][0] = vec4(w, now); shell[ns][1] = vec4(col[i].rgb, float(news[i])); shell[ns][2] = vec4(0.0); shell[ns][3] = vec4(seed, 1.0, float(own), 0.0); shell[ns][4] = vec4(eye, 0.0); shell[ns][5] = vec4(c, 0.0); ns++;
        for (int k = 0; k < ns; k++) if (shell[k][0].w > now - 0.03 && distance(shell[k][5].xyz, c) < 0.01 && int(shell[k][1].w + 0.5) == news[i]) shell[k][3].y = float(own + 1);
    }
    // what only shows with time: trails, twinkling, the colours they fade to
    for (int i = 0; i < ns; i++) {
        float age = now - shell[i][0].w; int kind = int(shell[i][1].w + 0.5), flags = int(shell[i][3].w + 0.5) & 3; if (age > 3.0) continue;
        float got = 0.0; vec3 pick = vec3(0.0), mate[4] = vec3[4](vec3(9.0), vec3(9.0), vec3(9.0), vec3(9.0)); int q = 0;
        for (int k = 0; k < ns && q < 4; k++) if (k != i && shell[k][5].xyz == shell[i][5].xyz) mate[q++] = shell[k][1].rgb;
        for (int k = 0; k < BURSTS; k++) if (mid[k].w > 0.5) {
            float cd = distance(col[k].rgb, shell[i][1].rgb); vec3 d = showNear(mid[k].xyz, shell[i][5].xyz) - shell[i][5].xyz;
            if (k < BURSTS_NEW) { if (cd < 0.012 && int(old[k].x + 0.5) == kind && dot(d, d) < 25.0) flags |= int(old[k].z + 0.5) | int(old[k].w + 0.5) * 2; }
            else if (age > 1.85 && age < 2.7 && cd > 0.10 && mid[k].w > 2.5 && dot(d, d) < 36.0 && min(min(distance(col[k].rgb, mate[0]), distance(col[k].rgb, mate[1])), min(distance(col[k].rgb, mate[2]), distance(col[k].rgb, mate[3]))) > 0.10) { if (mod(got, shell[i][3].y) == shell[i][3].z || got == 0.0) pick = col[k].rgb; got++; }
        }
        if (got > 0.0 && shell[i][2].w < 0.5) shell[i][2] = vec4(pick, 1.0);
        shell[i][3].w = float(flags);
    }
}
void main() {
    int i = int(gl_LocalInvocationID.x); float now = frameTimeCounter;
    int v[8]; for (int k = 0; k < 8; k++) v[k] = imageLoad(burstImg, ivec2(i, k)).r;
    float n = float(v[3]), m = 1.0 / max(n, 1.0); vec4 c = imageLoad(burstMidImg, ivec2(i, 1)), more = imageLoad(burstMidImg, ivec2(i, 3)), kind = c.w > 0.5 ? imageLoad(burstMidImg, ivec2(i, 2)) : vec4(0.0);
    if (n > 0.5) for (int k = 0; k < 8; k++) imageStore(burstImg, ivec2(i, k), ivec4(0));
    if (c.w < 0.5) more = vec4(now, 0.0, 0.0, 0.0); else if (kind.x > 5.5 && n - c.w > 5.0) more = vec4(now, c.w, 1.0, 0.0);
    mid[i] = vec4(vec3(v[0], v[1], v[2]) * m / 64.0, n); col[i] = vec4(vec3(v[4], v[5], v[6]) * m / 255.0, n); was[i] = imageLoad(burstMidImg, ivec2(i, 0)); wasCol[i] = c; old[i] = kind; info[i] = more;
    young[i] = i < BURSTS_NEW && now - more.x < 0.045 && now >= more.x ? n - more.y : 0.0;
    news[i] = 0; if (i == 0) rockets = 0u;
    if (i < SHELLS) for (int k = 0; k < 6; k++) shell[i][k] = imageLoad(burstMidImg, ivec2(i, SHELL_ROW + k)); if (i < FLIGHTS) for (int k = 0; k < 3; k++) flight[i][k] = imageLoad(burstMidImg, ivec2(i, FLIGHT_ROW + k));
    barrier();
    findRockets(i);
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
            if (k > 0.5) { kind = vec4(k, young[i], 0.0, 0.0); news[i] = int(k); }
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
    memoryBarrierShared(); barrier();
    if (i > 0) return;
    ivec4 note = ivec4(imageLoad(burstMidImg, SHOW_NOTE) + 0.5); int ns = clamp(note.x, 0, SHELLS), nf = clamp(note.y, 0, FLIGHTS), groups = 0, tiles = 0; float want = 0.0;
    flights(nf); shells(ns, nf);
    for (int k = 0; k < ns; k++) { int kd = int(shell[k][1].w + 0.5); if (now - shell[k][0].w < shellBurn(kd, true)) want += float(shellStars(kd)) / shell[k][3].y; }
    for (int k = ns - 1; k >= 0; k--) {          // the youngest come first when there is too much to draw
        int kd = int(shell[k][1].w + 0.5), g = now - shell[k][0].w < shellBurn(kd, true) ? int(float(shellStars(kd)) / shell[k][3].y * min(1.0, float(STAR_GROUPS) / max(want, 1.0))) : 0, tile = 0;
        if (g > 0) { if (shell[k][3].z < 0.5) { if (tiles < TILES) tile = ++tiles; } }
        shell[k][3].w = float(int(shell[k][3].w + 0.5) & 3 | tile << 2); shell[k][4].w = float(groups); shell[k][5].w = float(g); groups += g;
    }
    for (int k = 0; k < ns; k++) if (shell[k][3].z > 0.5) for (int j = k - 1; j >= 0; j--) if (shell[j][3].z < 0.5 && shell[j][0].xyz == shell[k][0].xyz && shell[j][0].w == shell[k][0].w) { shell[k][3].w = float(int(shell[k][3].w + 0.5) & 3 | int(shell[j][3].w + 0.5) & ~3); break; }
    for (int k = 0; k < ns; k++) for (int j = 0; j < 6; j++) imageStore(burstMidImg, ivec2(k, SHELL_ROW + j), shell[k][j]);
    for (int k = 0; k < nf; k++) for (int j = 0; j < 3; j++) imageStore(burstMidImg, ivec2(k, FLIGHT_ROW + j), flight[k][j]);
    imageStore(burstMidImg, SHOW_NOTE, vec4(float(ns), float(nf), float(groups), float(tiles)));
}
