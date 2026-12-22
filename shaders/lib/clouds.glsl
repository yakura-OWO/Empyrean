#ifndef CLOUDS_GLSL
#define CLOUDS_GLSL
// Ray-marched cumulus layer + procedural cirrus sheet.
uniform sampler3D cloudNoise;   // R: Perlin-Worley, G: Worley fbm (tiling 128^3)
uniform sampler2D noisetex;     // R: fbm, G: worley fbm, B: white, A: fbm #2 (tiling 256^2)

const float cloudBase  = float(CLOUD_ALTITUDE);
const float cloudThick = 420.0;
const float cloudSigma = 0.055;

vec3 cloudWind() { return vec3(frameTimeCounter * 7.0, 0.0, frameTimeCounter * 2.5) * CLOUD_SPEED; }

float cloudCoverage(vec2 xz) {
    xz += cloudWind().xz;
    float day = float(worldDay & 15) + float(worldTime) / 24000.0;      // both uses below come around after 16 days, so the sky never jumps
    float weather = 0.5 + 0.13 * sin(day * TAU * 5.0 / 16.0);
    float n = textureLod(noisetex, xz / 21000.0 + day * vec2(0.125, -0.1875), 0.0).r * 0.62 + textureLod(noisetex, xz / 6100.0, 0.0).a * 0.38;
    float c = smoothstep(0.30, 0.80, n + (weather - 0.5) * 0.35 + (CLOUD_COVERAGE - 1.0) * 0.45);
    return mix(c, 1.0, rainStrength * 0.8);
}
// p: world position. detail=false skips the high-frequency erosion (used for light marching)
float cloudDensity(vec3 p, bool detail) {
    float h = (p.y - cloudBase) / cloudThick;
    if (h <= 0.0 || h >= 1.0) return 0.0;
    float cov = cloudCoverage(p.xz);
    if (cov < 0.02) return 0.0;
    vec3 q = p + cloudWind() + vec3(h * 90.0, 0.0, h * 30.0);
    float top = mix(0.35, 1.0, cov);
    float profile = smoothstep(0.0, 0.10, h) * smoothstep(top, top * 0.35, h);
    float shape = textureLod(cloudNoise, q / vec3(1250.0, 950.0, 1250.0), 0.0).r;
    float d = remap(shape * profile, 1.0 - cov * 0.84, 1.0, 0.0, 1.0);
    if (d <= 0.0) return 0.0;
    if (detail) {
        float e = textureLod(cloudNoise, (q + cloudWind() * 0.4) / 230.0, 0.0).g * 0.42
                + textureLod(cloudNoise, q / 71.0, 0.0).g * 0.33 + textureLod(cloudNoise, q / 26.0, 0.0).g * 0.25;
        e = sat(0.5 + (mix(e, 1.0 - e, sat(h * 4.0)) - 0.5) * 2.0);
        float thin = 1.0 - smoothstep(0.05, 0.45, cov);         // small clouds are about to dissolve: frayed and see-through instead of round and solid
        d += (textureLod(cloudNoise, q / 260.0, 0.0).r - 0.62) * 1.2 * thin;
        d = remap(d, e * (0.72 + 0.2 * thin), 1.0, 0.0, 1.0) * (1.0 - 0.7 * thin);
    }
    return sat(d * 4.2) * mix(0.6, 1.3, h);
}
float cloudLightOD(vec3 p, vec3 ld, float dither) {
    float od = 0.0, s = 16.0, t = 0.0;
    for (int i = 0; i < 5; i++) {
        float m = t + s * (0.3 + 0.7 * dither);
        od += cloudDensity(p + ld * m, i < 2) * s;
        t += s; s *= 1.9;
    }
    return od * cloudSigma;
}
// 2D shadow for the ground; scenePos in world axes around the camera
float cloudShadow(vec3 worldPos, vec3 ld) {
#if defined CLOUD_SHADOWS && defined VOLUMETRIC_CLOUDS && defined DIM_OW
    if (ld.y < 0.05) return 1.0;
    vec3 a = worldPos + ld * ((cloudBase + cloudThick * 0.22 - worldPos.y) / ld.y);
    vec3 b = worldPos + ld * ((cloudBase + cloudThick * 0.45 - worldPos.y) / ld.y);
    float od = (cloudDensity(a, false) + cloudDensity(b, false)) * cloudThick * 0.22 * cloudSigma;
    return mix(1.0, exp(-od * 0.9) * 0.92 + 0.08, smoothstep(0.05, 0.2, ld.y));
#else
    return 1.0;
#endif
}

float cloudPhase(float c, float k) {
    return mix(phaseHG(c, 0.80 * k), phaseHG(c, -0.22 * k), 0.38);
}
// returns in-scattered radiance (rgb) and transmittance (a)
vec4 marchClouds(vec3 ro, vec3 rd, int steps, float dither, vec3 ld, vec3 lcol, vec3 ambTop, vec3 ambBot, out float hitDist) {
    hitDist = 1e6;
    float t0 = (cloudBase - ro.y) / rd.y, t1 = (cloudBase + cloudThick - ro.y) / rd.y;
    if (abs(rd.y) < 1e-4) return vec4(0.0, 0.0, 0.0, 1.0);
    if (t0 > t1) { float s = t0; t0 = t1; t1 = s; }
    t0 = max(t0, 0.0);
    if (t1 <= t0 || t0 > 14000.0) return vec4(0.0, 0.0, 0.0, 1.0);
    t1 = min(t1, t0 + 3600.0);
    float dt = (t1 - t0) / float(steps);
    float mu = dot(rd, ld);
    float T = 1.0, wsum = 0.0, dsum = 0.0;
    vec3 L = vec3(0.0);
    for (int i = 0; i < steps; i++) {
        float t = t0 + dt * (float(i) + dither);
        vec3 p = ro + rd * t;
        float d = cloudDensity(p, true);
        if (d <= 0.001) continue;
        float h = (p.y - cloudBase) / cloudThick;
        float sigma = d * cloudSigma;
        float od = cloudLightOD(p, ld, dither);
        // energy-conserving multi-scattering octaves
        float sun = 0.0, a = 1.0, b = 1.0, k = 1.0;
        for (int o = 0; o < 4; o++) {
            sun += a * exp(-od * b) * cloudPhase(mu, k);
            a *= 0.58; b *= 0.28; k *= 0.55;
        }
        float powder = mix(1.0, 1.0 - exp(-d * 9.0 - od * 0.6), 0.45 * sat(0.5 - 0.5 * mu) + 0.1);
        vec3 amb = mix(ambBot, ambTop, sat(h * 0.9 + 0.1)) * (0.55 + 0.45 * h);
        vec3 S = lcol * sun * powder * 3.5 + amb * 0.34;
        float st = exp(-sigma * dt);
        L += T * (1.0 - st) * S;
        float w = T * (1.0 - st);
        wsum += w; dsum += w * t;
        T *= st;
        if (T < 0.01) { T = 0.0; break; }
    }
    if (wsum > 0.0) hitDist = dsum / wsum;
    return vec4(L, T);
}
#ifdef CIRRUS
vec4 cirrus(vec3 ro, vec3 rd, vec3 ld, vec3 lcol, vec3 amb) {
    if (rd.y < 0.02) return vec4(0.0, 0.0, 0.0, 1.0);
    float t = (3200.0 - ro.y) / rd.y;
    vec2 p = (ro.xz + rd.xz * t + cloudWind().xz * 3.0) / 14000.0;
    vec2 warp = vec2(textureLod(noisetex, p * 0.7, 0.0).r, textureLod(noisetex, p * 0.7 + 0.37, 0.0).a) - 0.5;
    p = rot(0.6) * p + warp * 0.03;
    float a = textureLod(noisetex, p * vec2(0.45, 1.9), 0.0).r;
    float b = textureLod(noisetex, p * vec2(1.3, 7.3) + warp * 0.05, 0.0).a * 0.6 + textureLod(noisetex, p * vec2(2.3, 23.0) + warp * 0.08, 0.0).r * 0.4;
    float m = textureLod(noisetex, p * 0.35 + 0.11, 0.0).a;
    float d = sat((a * 0.55 + b * 0.45) * 1.6 - 0.82 + (m - 0.5) * 0.9);
    d *= d * smoothstep(0.02, 0.22, rd.y) * (1.0 - rainStrength);
    float od = d * 0.9;
    float mu = dot(rd, ld);
    vec3 S = lcol * (phaseHG(mu, 0.72) * 0.8 + 0.055) + amb * 0.25;
    float T = exp(-od);
    return vec4(S * (1.0 - T), T);
}
#endif
#endif
