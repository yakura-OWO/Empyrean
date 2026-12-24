// Smoke of fireworks: the column a rocket leaves and the cloud that is left of a burst. Seen from far away, so a line and a ball each are enough. Both
// drift with the wind and spread. What makes them visible are the stars: those that burst later light up the older smoke in their colours
// needs clouds.glsl (cloudNoise)
#include "/lib/show.glsl"
vec3 smokeGlow(vec3 p, int n) {         // light of all stars in the air
    vec3 c = vec3(0.0); for (int i = 0; i < n; i++) { Shell s = shellAt(i); vec3 l = shellLight(s); if (l.r + l.g + l.b <= 0.0) continue; vec3 d = shellMiddle(s) - p; float r = shellReach(s.kind) * (1.0 - exp(-s.age * 2.0)) * 0.8; c += l / (dot(d, d) + r * r + 6.0); }
    return c * SHOW_POWER * 0.08;
}
void showSmoke(vec3 o, vec3 rd, float len, float dither, vec3 sky, inout vec3 L, inout vec3 T) {
    ivec4 n = showCount(); if (n.x + n.y == 0) return; vec3 anchor = fract(cameraPosition) + mod(floor(cameraPosition), 1024.0);
    for (int i = 0; i < n.x; i++) {
        vec4 a = showTexel(ivec2(i, SHELL_ROW)), b = showTexel(ivec2(i, SHELL_ROW + 3)); float age = frameTimeCounter - a.w; if (b.z > 0.5 || age < 0.05 || age > SMOKE_LIFE) continue;
        int kind = int(showTexel(ivec2(i, SHELL_ROW + 1)).w + 0.5); vec3 c = showScene(a.xyz) + SHOW_WIND * age * 1.15 - vec3(0.0, 0.30 * age, 0.0); float R = shellReach(kind) * (0.92 - 0.80 * exp(-age * 2.4)) + 0.45 * age;
        vec3 v = c - o; float m = dot(v, rd), d2 = dot(v, v) - m * m; if (d2 > R * R) continue; float h = sqrt(R * R - d2), t0 = max(m - h, 0.0), t1 = min(m + h, len); if (t1 <= t0) continue;
        const int N = 5; float dt = (t1 - t0) / float(N), k = 0.115 * min(age * 1.6, 1.0) * exp(-sq(age / SMOKE_LIFE) * 3.2) * smoothstep(SMOKE_LIFE, SMOKE_LIFE - 1.5, age); vec3 lit = smokeGlow(c, n.x);
        for (int j = 0; j < N; j++) {
            vec3 p = o + rd * (t0 + (float(j) + dither) * dt), q = p - c; float r = length(q) / R; vec3 w = (q + SHOW_WIND * age * 0.3) / (34.0 + 2.0 * age) + b.x * 7.0; vec2 f = textureLod(cloudNoise, w, 0.0).rg;
            float body = smoothstep(1.0, 0.35, r) * smoothstep(0.38, 0.78, f.r * 0.62 + textureLod(cloudNoise, w * 2.7 + 0.3, 0.0).r * 0.38), st = exp(-k * body * dt * 2.2); if (body <= 0.0) continue;
            L += T * (1.0 - st) * (sky * 1.25 + lit * mix(1.9, 0.7, r)); T *= st;
        }
    }
    float flat1 = max(dot(rd.xz, rd.xz), 1e-3);
    for (int i = 0; i < n.y; i++) {
        vec4 x = showTexel(ivec2(i, FLIGHT_ROW + 2)); if (x.w > 0.5) continue; Flight f = flightAt(i); float y = mix(f.from.y, f.head.y, 0.5), age = 0.0, d = 1e3, t = 0.0, born = 0.0; vec3 p = vec3(0.0); float top = f.head.y - f.from.y; if (top < 0.05) continue;
        vec2 q0 = f.from.xz - o.xz; if (abs(q0.x * rd.z - q0.y * rd.x) > 9.0 * sqrt(flat1)) continue;
        for (int j = 0; j < 3; j++) {           // the column leans and drifts: where along it does this line of sight pass?
            born = min(climbTime(max(y - f.from.y, 0.0) / FIREWORK_HEIGHT), f.end); age = f.t - born; p = climb(f, born); p.xz += SHOW_WIND.xz * age * (0.9 + 0.35 * sin(p.y * 0.21 + age * 0.3)) + 0.10 * age * vec2(sin(p.y * 0.55 + age), cos(p.y * 0.47));
            t = dot(p.xz - o.xz, rd.xz) / flat1; y = o.y + rd.y * t; d = length(p.xz - o.xz - rd.xz * t);
        }
        if (t <= 0.0 || t > len || y < f.from.y - 0.1 || y > f.head.y + 0.05) continue; if (age > 6.5) continue;
        float w = 0.10 + 0.34 * pow(age, 0.72), n1 = textureLod(cloudNoise, vec3(p.x + d * 0.6, y - 0.4 * age, p.z) * 0.11 + float(i) * 0.37, 0.0).r, n2 = textureLod(cloudNoise, vec3(p.x, y * 0.8, d) * 0.034 + float(i) * 0.21, 0.0).r;
        float k = 0.80 * exp(-sq(d / (w * mix(0.80, 1.45, n2)))) * mix(0.42, 1.0, smoothstep(0.25, 0.75, n1 * 0.45 + n2 * 0.55)) * exp(-age * 0.26) * smoothstep(6.5, 4.5, age) * smoothstep(0.0, 0.05, age) * min(1.0 / sqrt(flat1), 2.0);
        vec3 fire = f.end >= f.t - 1e-4 ? vec3(1.0, 0.55, 0.20) * 0.50 / (1.0 + dot(f.head - p, f.head - p) * 0.7) : vec3(0.0);
        L = mix(L, (sky * 1.25 + fire + smokeGlow(p, n.x) * 1.5) , k); T *= 1.0 - k;
    }
}
