#ifndef STARS_GLSL
#define STARS_GLSL
// The path and the look of every star of a shell, see show.glsl. One work group of 128 looks after one star: the first ones draw the star itself, a
// streak as long as the way of a twentieth of a second, the others the sparks it has shed. Every spark has a number that stays the same as long as it
// glows, and with it its own life, its own way to flicker and its own end
#include "/lib/show.glsl"
#define HEAD 24
struct Star { vec3 v, u, hue, later, ember; float k, g, split, life, tail, gain, size, gold, loose, id; uint rng; };
uint showHash(uint a, uint b) { uint s = a * 747796405u + b * 2891336453u + 77u; pcg(s); return s; }
vec3 onBall(float a, float b) { float y = 1.0 - 2.0 * a, r = sqrt(max(1.0 - y * y, 0.0)); return vec3(cos(TAU * b) * r, y, sin(TAU * b) * r); }
// Outline of a five-pointed star, x: 0..1 along it
vec2 starLine(float x) {
    float e = x * 10.0, i = floor(e), a0 = i * PI * 0.2, a1 = (i + 1.0) * PI * 0.2; bool tip = mod(i, 2.0) < 0.5; vec2 p = vec2(sin(a0), cos(a0)) * (tip ? 1.0 : 0.42), q = vec2(sin(a1), cos(a1)) * (tip ? 0.42 : 1.0); return mix(p, q, e - i);
}
// The face: eight by eight fields, 20 of them glow. Eyes, nose, mouth
vec2 creeperFace(int i, vec2 r) {
    const int f[20] = int[20](9, 10, 17, 18, 13, 14, 21, 22, 27, 28, 34, 35, 36, 37, 42, 43, 44, 45, 50, 53); int c = f[i % 20]; return (vec2(float(c & 7), 7.0 - float(c >> 3)) + 0.5 + (r - 0.5) * 0.86 - 4.0) / 4.0 * vec2(1.0, 1.0);
}
Star starOf(Shell s, int j) {
    Star o; int g = j * s.n + s.own, n = shellStars(s.kind); uint r = showHash(uint(s.seed * 65535.0) + 1u, uint(g)); vec4 air = shellAir(s.kind); float a = rnd(r), b = rnd(r), c = rnd(r), d = rnd(r), e = rnd(r), reach = shellReach(s.kind);
    o.id = a; o.k = air.x * mix(0.93, 1.07, b); o.g = air.y * mix(0.85, 1.15, c); o.split = 1e3; o.u = vec3(0.0); o.gain = mix(0.80, 1.25, d) / sqrt(0.25 + luma(s.hue)); o.size = mix(0.85, 1.20, e); o.gold = s.trail ? 0.45 : 0.0; o.loose = 0.0; o.hue = s.hue; o.later = s.fades ? s.later : s.hue;
    o.life = shellBurn(s.kind, s.trail) * mix(0.66, 1.0, rnd(r)); if (rnd(r) < 0.08) o.life *= 0.65; o.tail = s.trail ? 1.5 : 0.80;
    vec3 way = onBall((float(g) + 0.5) / float(n), fract(float(g) * 0.618034 + s.seed)) + (vec3(rnd(r), rnd(r), rnd(r)) - 0.5) * 0.16; float speed = mix(0.93, 1.05, rnd(r));
    if (s.kind == 1) {
        if (rnd(r) < 0.24) { speed *= 0.40; o.hue = mix(o.hue, vec3(1.0, 0.70, 0.34), 0.75); o.later = o.hue; o.gain = 0.75; o.life *= 0.85; o.tail *= 0.6; }          // the pistil: a small ball of pale gold in the middle
    } else if (s.kind == 2) { o.gold = 0.75; o.tail = s.trail ? 3.0 : 2.4; speed *= mix(0.88, 1.04, rnd(r)); }          // golden willow
    else if (s.kind == 5) {         // crossette: every star breaks into four
        int p = g >> 2; uint q = showHash(uint(s.seed * 65535.0) + 9u, uint(p)); way = onBall((float(p) + 0.5) / float(n / 4), fract(float(p) * 0.618034 + s.seed)); speed = mix(0.62, 0.78, rnd(q)); o.split = mix(0.62, 0.80, rnd(q)); o.k = air.x; o.g = air.y;
        vec3 x = normalize(cross(way, vec3(0.31, 0.9, 0.2))), y = cross(way, x); float an = float(g & 3) * PI * 0.5 + rnd(q) * TAU; o.u = (x * cos(an) + y * sin(an) + way * 0.3) * 10.5 * mix(0.9, 1.1, b); o.gain *= 0.8;
    } else {            // star and face: they turn towards whoever looked at the burst
        vec3 z = s.eye, x = normalize(cross(vec3(0.0, 1.0, 0.0), z) + 1e-4), y = cross(z, x); vec2 p; o.k = air.x; o.g = air.y * mix(0.95, 1.05, c); o.loose = 1.0; speed = mix(0.985, 1.015, rnd(r)); o.tail = s.trail ? 1.3 : 0.60;
        if (s.kind == 3) { bool inner = g % 4 == 3; p = starLine(fract(float(g) * 0.618034 + rnd(r) * 0.022)) * (inner ? 0.44 : 1.0) * mix(0.965, 1.02, rnd(r)); if (inner) o.hue = mix(o.hue, vec3(1.0, 0.85, 0.6), 0.6); }
        else { int q = g / 20; p = creeperFace(g, (vec2(q % 3, q / 3 % 3) + mix(vec2(0.2), vec2(0.8), vec2(rnd(r), rnd(r)))) / 3.0) * 0.86; }
        way = x * p.x + y * p.y + z * (rnd(r) - 0.5) * 0.08; o.gain *= mix(0.45, 1.25, rnd(r)); o.size *= mix(0.75, 1.15, rnd(r));
    }
    o.v = way * speed * reach * o.k; o.ember = vec3(1.0, 0.16, 0.03); o.rng = r; return o;
}
// where the star is t seconds after the burst. seed: of the slow swirls in the air
vec3 starAt(Star o, float t, float seed) {
    vec3 p = t < o.split ? coast(o.v, o.k, o.g, t) : coast(o.v, o.k, o.g, o.split) + coast(o.u, 3.2, o.g, t - o.split);
    if (o.loose > 0.0 && t > 1.25) { float e = t - 1.25; uint r = o.rng; p += (vec3(rnd(r), rnd(r) * 0.6 - 0.75, rnd(r)) - vec3(0.5, 0.0, 0.5)) * 1.5 * e * sqrt(e); }          // a picture holds only for a moment
    return p;
}
vec3 swirl(vec3 p, float t, float seed) { vec3 q = p * 0.085 + seed * 40.0; return (sin(q.yzx * 1.7 + q.zxy + vec3(0.0, 2.1, 4.2)) + 0.35 * sin(q.zxy * 3.7 + q.xyz * 2.3 + vec3(1.0, 0.0, 3.0) + t * 0.5)) * 0.20 * max(t - 0.35, 0.0); }
vec3 fireGold(float x) {        // white gold, gold, orange, dark red, out
    return x < 0.25 ? mix(vec3(1.0, 0.80, 0.46), vec3(1.0, 0.56, 0.15), x * 4.0) : x < 0.60 ? mix(vec3(1.0, 0.56, 0.15), vec3(1.0, 0.30, 0.05), (x - 0.25) / 0.35) : mix(vec3(1.0, 0.30, 0.05), vec3(0.75, 0.07, 0.012), (x - 0.60) / 0.40);
}
// What invocation i of a star draws: where, how large in blocks, how bright. False: nothing. thin: only every thin-th spark
bool starSpark(Shell s, Star o, int i, int thin, out vec3 p, out float size, out vec3 c) {
    float t = s.age, now = frameTimeCounter; p = vec3(0.0); size = 0.0; c = vec3(0.0);
    if (i < HEAD) {
        if (t > o.life) return false;
        float x = t / o.life, bit = min(0.05, t), len = distance(starAt(o, t, s.seed), starAt(o, t - bit, s.seed)); int n = clamp(int(len / 0.055) + 1, 1, HEAD); if (i >= n) return false;
        float back = float(i) / float(n), at = t - bit * back; vec3 q = starAt(o, at, s.seed); p = s.c + q + swirl(s.c + q, at, s.seed);
        vec3 hue = mix(o.hue, o.later, smoothstep(0.42, 0.58, x + (o.id - 0.5) * 0.14)); float white = max(0.75 * exp(-t * 3.2), 0.10), burn = pow(1.0 - x, 0.65);
        hue = mix(mix(hue, vec3(1.0, 0.92, 0.80), white), o.ember, smoothstep(0.72, 1.0, x) * 0.7);
        float flick = 0.88 + 0.24 * fract(sin(floor(now * 30.0) * 12.9 + o.id * 437.0) * 43758.5);
        if (s.twinkle && t > 0.75) { float w = floor(now * 11.0 + o.id * 17.0); flick = fract(sin(w * 7.13 + o.id * 311.0) * 43758.5) > 0.52 ? 1.9 : 0.05; hue = mix(hue, vec3(1.0), 0.35 * step(1.0, flick)); }
        float last = t > o.life - 0.12 && o.id < 0.22 ? 3.0 : 1.0;           // some flare up before they go out
        size = 0.046 * o.size * mix(1.15, 0.50, x); c = hue * (10.0 + 26.0 * exp(-t * 3.0)) * o.gain * burn * flick * last * mix(1.0, 0.55, back) / pow(float(n), 0.55) * smoothstep(0.0, 0.03, t); return true;
    }
    // the tail. Sparks lie evenly along the fast part of the way, later they come at an even pace
    int j = (i - HEAD) * thin; const float N1 = 46.0; float t1 = 2.303 / o.k, dt = max(o.tail * 1.5 / 58.0, 0.016), u = t < t1 ? N1 * (1.0 - exp(-o.k * t)) / 0.9 : N1 + (t - t1) / dt, e = floor(u / float(thin)) * float(thin) - float(j); if (e < 0.0) return false;
    uint r = showHash(o.rng, uint(e)); float a = min(e + rnd(r), u), born = a < N1 ? -log(1.0 - 0.9 * a / N1) / o.k : t1 + (a - N1) * dt, age = t - born, live = o.tail * (s.kind == 2 ? mix(0.45, 1.5, rnd(r)) : mix(0.35, 1.5, sq(rnd(r)))); if (born > o.life || age < 0.0 || age > live) return false;
    float x = age / live, id = rnd(r); vec3 q = starAt(o, born, s.seed), side = vec3(rnd(r), rnd(r), rnd(r)) - 0.5, v = (q - starAt(o, max(born - 0.02, 0.0), s.seed)) / 0.02 * 0.10;
    q += coast(v + side * (s.kind == 2 ? 1.5 : 0.9), 3.0, s.kind == 2 ? 1.5 : 2.6, age); p = s.c + q + swirl(s.c + q, t, s.seed);
    vec3 dye = mix(mix(o.hue, o.later, smoothstep(0.42, 0.58, born / o.life)), o.ember, x * x * 0.55); c = mix(dye, fireGold(x), o.gold * mix(1.0, 0.55, exp(-age * 7.0)));
    float glint = fract(sin(floor(now * mix(14.0, 26.0, id) + id * 91.0) * 3.7 + id * 517.0) * 43758.5), flick = mix(1.0, glint > 0.62 ? 2.1 : 0.35, smoothstep(0.05, 0.4, x) * (s.kind == 2 || s.trail ? 0.9 : 0.6));
    float end = id < 0.10 && x > 0.86 ? 4.0 : 1.0;
    size = 0.034 * mix(1.2, 0.7, x); c *= (s.kind == 2 ? 6.5 : 5.5) * o.gain * pow(1.0 - x, 1.35) * flick * end * mix(1.0, 0.75, born / o.life) * (1.0 + 2.2 * exp(-t * 5.0)); return true;
}
// Sparks of a rocket on its way up: a thin tail of fire and a few that fall out of it
bool rocketSpark(Flight f, int k, int i, out vec3 p, out float size, out vec3 c) {
    p = vec3(0.0); size = 0.0; c = vec3(0.0); float t = f.t; bool flies = f.end >= t - 1e-4;
    if (i < 16) {
        if (!flies) return false;
        float back = float(i) / 16.0 * min(0.045, t); p = climb(f, t - back); size = 0.060; c = vec3(1.0, 0.74, 0.40) * 4.2 * mix(1.0, 0.35, float(i) / 16.0) * (0.75 + 0.5 * fract(sin(floor(frameTimeCounter * 40.0)) * 43758.5)); return true;
    }
    const float STEP = 1.0 / 420.0; float e = floor(t / STEP) - float(i - 16); if (e < 0.0) return false;
    uint r = showHash(uint(k) * 977u + uint(mod(f.from.x + cameraPosition.x, 97.0)), uint(e)); float born = (e + rnd(r)) * STEP, age = t - born, kind = rnd(r); if (born > f.end || age < 0.0) return false;
    bool falls = kind < 0.13; float live = falls ? mix(0.5, 1.35, rnd(r)) : mix(0.08, 0.42, sq(rnd(r))); if (age > live) return false;
    float x = age / live, id = rnd(r); vec3 side = vec3(rnd(r), rnd(r), rnd(r)) - 0.5; float speed = (climbed(born + 0.02) - climbed(born)) / 0.02;
    p = climb(f, born) + coast(vec3(side.x, 0.0, side.z) * (falls ? 2.6 : 1.1) - vec3(0.0, min(speed * 0.10, 3.0), 0.0), 2.2, falls ? 9.0 : 3.0, age);
    size = falls ? 0.034 : 0.036; c = fireGold(x * 0.9) * (falls ? 8.0 : 6.0) * pow(1.0 - x, 1.2) * (fract(sin(floor(frameTimeCounter * 24.0 + id * 50.0) + id * 517.0) * 43758.5) > 0.4 ? 1.4 : 0.5); return true;
}
#endif
