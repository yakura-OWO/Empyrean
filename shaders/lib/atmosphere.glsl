#ifndef ATMOSPHERE_GLSL
#define ATMOSPHERE_GLSL
// Single scattering ray march (Rayleigh + Mie + ozone) with an isotropic multi-scatter approximation.
const float planetR = 6371e3, atmosR = 6471e3;
const vec3  betaR = vec3(5.802, 13.558, 33.1) * 1e-6;
const float betaMs = 4.2e-6, betaMe = 4.7e-6;
const vec3  betaO = vec3(0.650, 1.881, 0.085) * 1e-6;

vec2 raySphere(vec3 o, vec3 d, float r) {
    float b = dot(o, d), c = dot(o, o) - r * r, h = b * b - c;
    if (h < 0.0) return vec2(-1.0);
    h = sqrt(h);
    return vec2(-b - h, -b + h);
}
vec3 airDensity(float h) {
    return vec3(exp(-h / 8000.0), exp(-h / 1200.0), max(0.0, 1.0 - abs(h - 25000.0) / 15000.0));
}
vec3 extinction(vec3 d) { return betaR * d.x + betaMe * d.y + betaO * d.z; }

vec3 airTransmittance(vec3 p, vec3 dir) {
    float t1 = raySphere(p, dir, atmosR).y, pt = 0.0;
    vec3 od = vec3(0.0);
    const int N = 8;
    for (int i = 0; i < N; i++) {
        float t = t1 * sq((float(i) + 1.0) / float(N));
        float m = 0.5 * (t + pt);
        od += airDensity(max(length(p + dir * m) - planetR, 0.0)) * (t - pt);
        pt = t;
    }
    // soft planet shadow
    float mu = dot(normalize(p), dir), r = length(p);
    float horizon = -sqrt(max(1.0 - sq(planetR / r), 0.0));
    return exp(-extinction(od)) * smoothstep(-0.018, 0.006, mu - horizon);
}

vec3 lightTransmittance(vec3 dir) { return airTransmittance(vec3(0.0, planetR + 300.0, 0.0), dir); }

vec3 scatterSky(vec3 dir, vec3 lightDir) {
    dir.y = max(dir.y, 0.0) + 0.004;
    dir = normalize(dir);
    vec3 o = vec3(0.0, planetR + 300.0, 0.0);
    float t1 = raySphere(o, dir, atmosR).y, pt = 0.0;
    float mu = dot(dir, lightDir);
    float pr = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
    float pm = mix(phaseHG(mu, 0.76), phaseHG(mu, 0.35), 0.45);
    vec3 od = vec3(0.0), L = vec3(0.0);
    const int N = 20;
    float twilight = smoothstep(-0.32, 0.12, lightDir.y);
    vec3 msT = airTransmittance(o, normalize(vec3(lightDir.x, max(lightDir.y, 0.03) + 0.12, lightDir.z))) * twilight * twilight;
    for (int i = 0; i < N; i++) {
        float t = t1 * pow((float(i) + 1.0) / float(N), 2.2);
        float dt = t - pt, m = 0.5 * (t + pt);
        pt = t;
        vec3 p = o + dir * m;
        vec3 d = airDensity(max(length(p) - planetR, 0.0)) ;
        vec3 ext = extinction(d) * dt;
        vec3 T = exp(-extinction(od) - 0.5 * ext);
        od += d * dt;
        vec3 sT = airTransmittance(p, lightDir);
        vec3 sc = betaR * d.x, sm = vec3(betaMs * d.y);
        L += T * dt * (sT * (sc * pr + sm * pm) + msT * (sc * vec3(1.0, 1.12, 1.25) + sm) * mix(0.040, 0.085, sat(lightDir.y * 3.0)));
    }
    return L;
}
#endif
