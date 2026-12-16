#ifndef CELESTIAL_GLSL
#define CELESTIAL_GLSL
// Sun, moon, stars, milky way, aurora, rainbow. All directions in world axes.
// needs noisetex (clouds.glsl) to be included first

vec3 celestialSpace(vec3 d) {            // rotates with the sky
    vec3 s = sunDirW;
    vec3 ax = normalize(vec3(0.0, sin(radians(sunPathRotation)), cos(radians(sunPathRotation))));
    vec3 t = normalize(cross(ax, s));
    return vec3(dot(d, s), dot(d, t), dot(d, ax));
}
vec3 starField(vec3 d, float density, float scale) {
    vec3 p = d * scale, c = floor(p), acc = vec3(0.0);
    vec3 h = hash33(c + 17.0);
    if (h.x < density) {
        vec3 o = hash33(c + 91.7) * 0.7 + 0.15;
        vec3 sp = normalize(c + o);
        float r = length(d - sp) * scale;
        float mag = pow(h.y, 6.0) * 5.0 + 0.25;
        float tw = 0.8 + 0.2 * sin(frameTimeCounter * (2.0 + h.z * 5.0) + h.y * 90.0);
        vec3 tint = mix(vec3(1.0, 0.72, 0.48), vec3(0.58, 0.75, 1.0), h.z);
        acc = tint * mag * tw * smoothstep(0.13 + mag * 0.014, 0.0, r);
    }
    return acc;
}
vec3 nightSky(vec3 d) {
    vec3 c = celestialSpace(d);
    vec3 col = starField(c, 0.10, 85.0) * 0.22 + starField(c.yzx, 0.16, 150.0) * 0.07;
#ifdef MILKY_WAY
    vec3 gn = normalize(vec3(0.35, 0.62, 0.70));
    float lat = dot(c, gn);
    vec3 u = normalize(cross(gn, vec3(0.0, 0.0, 1.0))), v = cross(gn, u);
    float lon = atan(dot(c, v), dot(c, u));
    vec2 q = vec2(lon / TAU * 3.0, lat * 1.1);
    float n1 = textureLod(noisetex, q, 0.0).r, n2 = textureLod(noisetex, q * 3.1 + 0.2, 0.0).a;
    float n3 = textureLod(noisetex, q * 8.0, 0.0).r;
    float core = exp(-sq((lat + (n1 - 0.5) * 0.12) * 5.2));
    float bulge = exp(-sq(lat * 3.4)) * exp(-sq((lon - 0.6) * 0.9));
    float dust = smoothstep(0.42, 0.72, n2 * 0.65 + n3 * 0.35 + exp(-sq(lat * 15.0)) * 0.22);
    vec3 mw = mix(vec3(0.20, 0.28, 0.52), vec3(0.85, 0.62, 0.45), sat(bulge * 1.1)) * (core * 0.55 + bulge * 0.75);
    mw *= (0.35 + n1 * 0.9) * (1.0 - dust * 0.82);
    mw += vec3(0.55, 0.16, 0.30) * core * smoothstep(0.62, 0.85, n3) * 0.35;
    col += mw * 0.060;
    col += starField(c.zxy, 0.45 * core, 210.0) * 0.035;
#endif
    return col;
}
vec3 sunDisc(vec3 d, vec3 s, vec3 tint) {
    float a = acos(clamp(dot(d, s), -1.0, 1.0)) / 0.021;
    if (a > 1.0) return vec3(0.0);
    float mu = sqrt(1.0 - a * a);
    return tint * 42.0 * pow(vec3(mu), vec3(0.35, 0.45, 0.6)) * smoothstep(1.0, 0.93, a);
}
// returns colour + coverage (hides stars behind the dark limb)
vec4 moonDisc(vec3 d, vec3 m) {
    const float R = 0.034;
    vec3 x = normalize(cross(vec3(0.0, sin(radians(sunPathRotation)), cos(radians(sunPathRotation))), m)), y = cross(m, x);
    vec2 p = vec2(dot(d, x), dot(d, y)) / R;
    float r2 = dot(p, p);
    if (dot(d, m) < 0.0 || r2 > 1.0) return vec4(0.0);
    vec3 n = vec3(p, sqrt(1.0 - r2));
    float ph = float(moonPhase) / 8.0 * TAU;
    vec3 l = vec3(sin(ph), 0.0, cos(ph));
    float lit = smoothstep(-0.03, 0.22, dot(n, l));
    vec2 q = n.xy / (1.0 + n.z) * 0.22 + 0.31;
    float mare = smoothstep(0.40, 0.66, textureLod(noisetex, q, 0.0).r);
    float crater = textureLod(noisetex, q * 5.0, 0.0).g * 0.6 + textureLod(noisetex, q * 2.0, 0.0).g * 0.4;
    float alb = mix(0.95, 0.42, mare) * (0.55 + 0.75 * crater);
    vec3 c = vec3(1.0, 0.95, 0.86) * alb * (lit + 0.012) * 1.15;
    return vec4(c, smoothstep(1.0, 0.94, r2));
}
#if AURORA > 0
vec3 aurora(vec3 d, float dither) {
    float amt = AURORA == 2 ? 1.0 : snowyBiome;
    amt *= smoothstep(-0.06, -0.20, sunDirW.y) * (1.0 - rainStrength) * smoothstep(0.04, 0.22, d.y);
    if (amt < 0.01) return vec3(0.0);
    vec3 acc = vec3(0.0);
    const int N = 22;
    float tm = frameTimeCounter * 0.006;
    for (int i = 0; i < N; i++) {
        float f = (float(i) + dither) / float(N);
        float h = 1.0 + f * 0.95;
        vec2 p = d.xz / (d.y + 0.12) * h * 0.085;
        vec2 w = vec2(textureLod(noisetex, p * 0.55 + tm, 0.0).r, textureLod(noisetex, p * 0.55 - tm + 0.4, 0.0).a) - 0.5;
        p += w * 0.55;
        float n = textureLod(noisetex, p * vec2(0.55, 0.8) + vec2(tm, 0.0), 0.0).r;
        float ridge = pow(1.0 - sat(abs(n - 0.5) * 10.0), 3.0);
        float rays = 0.55 + 0.9 * textureLod(noisetex, p * 5.0 + tm * 3.0, 0.0).a;
        float fall = exp(-f * 3.2) * smoothstep(0.0, 0.07, f);
        vec3 c = mix(vec3(0.10, 1.0, 0.42), vec3(0.50, 0.16, 1.0), smoothstep(0.05, 0.75, f));
        acc += c * ridge * rays * fall;
    }
    return acc / float(N) * amt * 1.25;
}
#endif
vec3 rainbow(vec3 d, vec3 s) {
#ifdef RAINBOW
    float amt = sat(wetness - rainStrength * 1.2) * smoothstep(0.02, 0.1, s.y) * smoothstep(0.0, 0.12, d.y + 0.05);
    if (amt < 0.01) return vec3(0.0);
    float a = degrees(acos(clamp(dot(d, -s), -1.0, 1.0)));
    vec3 w = exp(-sq((vec3(42.2, 41.3, 40.4) - a) / 0.62)) + 0.35 * exp(-sq((vec3(50.5, 51.8, 53.1) - a) / 0.9));
    return w * amt * 0.35;
#else
    return vec3(0.0);
#endif
}
#endif
