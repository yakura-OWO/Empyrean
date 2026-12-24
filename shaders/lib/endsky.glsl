#ifndef ENDSKY_GLSL
#define ENDSKY_GLSL
// The End: lensed black hole with a relativistically beamed accretion disc in front of a nebula.
// The hole sits at the shadow light direction, so the disc is what actually lights the island.
float fbm2(vec2 p) { return textureLod(noisetex, p, 0.0).r * 0.6 + textureLod(noisetex, p * 2.3 + 0.17, 0.0).a * 0.28 + textureLod(noisetex, p * 5.1, 0.0).r * 0.12; }

vec3 endBackdrop(vec3 d) {
    vec3 w = abs(d); w = w * w * w * w; w /= w.x + w.y + w.z;
    float t = frameTimeCounter * 0.0004;
    vec2 wp = vec2(fbm2(d.xz * 0.21 + t), fbm2(d.zy * 0.21 - t)) - 0.5;
    float a = fbm2(d.yz * 0.30 + wp) * w.x + fbm2(d.xz * 0.30 + wp) * w.y + fbm2(d.xy * 0.30 + wp) * w.z;
    float b = fbm2(d.zy * 0.52 + 0.4 + wp) * w.x + fbm2(d.zx * 0.52 + 0.4 - wp) * w.y + fbm2(d.yx * 0.52 + 0.4 + wp) * w.z;
    float band = exp(-sq(dot(d, normalize(vec3(0.4, 0.75, -0.5))) * 1.9));
    float neb = smoothstep(0.42, 0.78, a) * (0.25 + band);
    vec3 c = vec3(0.010, 0.007, 0.021);
    c += mix(vec3(0.16, 0.05, 0.42), vec3(0.85, 0.16, 0.48), smoothstep(0.40, 0.66, b)) * neb * 0.52;
    c += vec3(0.08, 0.40, 0.60) * smoothstep(0.50, 0.80, b) * band * 0.38;
    c *= 1.0 - 0.75 * smoothstep(0.52, 0.72, fbm2(d.xz * 0.9 + d.yy * 0.4));
    c += starField(d, 0.12, 90.0) * 0.55 + starField(d.yzx, 0.25, 170.0) * 0.20;
    return c;
}
vec3 endSky(vec3 rd, vec3 bh, float dither, bool full) {
    if (!full) return endBackdrop(rd);
    const float D = 24.0;                       // camera distance, in Schwarzschild radii
    float c0 = dot(rd, bh);
    if (c0 < 0.60) return endBackdrop(rd);
    vec3 p = -bh * D, v = rd;
    vec3 up = normalize(mix(normalize(cross(cross(bh, vec3(0.0, 1.0, 0.0)), bh)), bh, -0.17));
    up = normalize(up + 0.32 * normalize(cross(bh, vec3(0.0, 1.0, 0.0))));
    vec3 e1 = normalize(cross(up, bh)), e2 = cross(up, e1);
    vec3 hv = cross(p, v); float h2 = dot(hv, hv);
    vec3 col = vec3(0.0); float T = 1.0; bool eaten = false;
    float jitter = 0.75 + 0.25 * dither;
    for (int i = 0; i < 72; i++) {
        float r = length(p);
        if (r < 1.0) { eaten = true; break; }
        if (r > D * 1.15 && dot(p, v) > 0.0) break;
        float ds = clamp(r * 0.14, 0.06, 1.8) * (i == 0 ? jitter : 1.0);
        vec3 acc = -1.5 * h2 * p / (r * r * r * r * r);
        vec3 nv = normalize(v + acc * ds), np = p + nv * ds;
        float s0 = dot(p, up), s1 = dot(np, up);
        if (s0 * s1 < 0.0) {
            vec3 q = mix(p, np, s0 / (s0 - s1));
            float rr = length(q);
            if (rr > 2.4 && rr < 9.5) {
                float ang = atan(dot(q, e2), dot(q, e1));
                float om = 3.0 * pow(rr, -1.5);
                float sp = ang + om * frameTimeCounter * 0.35 + 5.0 / rr;
                float n = textureLod(noisetex, vec2(sp / TAU * 2.0, rr * 0.11), 0.0).r * 0.6
                        + textureLod(noisetex, vec2(sp / TAU * 5.0, rr * 0.55), 0.0).a * 0.5;
                float fade = smoothstep(2.4, 3.0, rr) * smoothstep(9.5, 5.0, rr);
                float dens = sat(fade * smoothstep(0.28, 0.85, n) * 1.5);
                vec3 vel = normalize(cross(up, q)) * sqrt(0.5 / rr);
                float dop = 1.0 / max(1.0 + dot(vel, nv) * 1.15, 0.2);
                float beam = dop * dop * dop;
                float tp = pow(2.6 / rr, 0.9);
                vec3 em = mix(vec3(1.0, 0.16, 0.10), mix(vec3(1.0, 0.45, 0.14), vec3(0.95, 0.90, 1.0), sat(tp * tp * dop - 0.15)), sat(tp * 1.7 - 0.25));
                col += T * em * dens * beam * tp * tp * 13.0;
                T *= 1.0 - dens * 0.85;
            }
        }
        p = np; v = nv;
    }
    if (!eaten) {
        col += T * endBackdrop(mix(rd, v, smoothstep(0.60, 0.72, c0)) );
    }
    return col;
}
#endif
