// Water volume, refraction, screen-space reflections, fog resolve
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2, colortex3, colortex10, depthtex0, depthtex1;
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;

bool traceSSR(vec3 view, vec3 dir, float dither, out vec3 hit) {
    float maxLen = dir.z > 0.0 ? min((-near * 1.5 - view.z) / dir.z, far * 1.5) : far * 1.5;
    vec3 a = viewToScreen(view), b = viewToScreen(view + dir * max(maxLen, 0.01));
    vec3 dl = b - a;
    vec2 lim = (step(0.0, dl.xy) - a.xy) / (dl.xy + vec2(equal(dl.xy, vec2(0.0))) * 1e-6);
    dl *= min(1.0, min(abs(lim.x), abs(lim.y)));
    float pt = 0.0;
    for (int i = 0; i < SSR_STEPS; i++) {
        float x = (float(i) + dither + 0.15) / float(SSR_STEPS);
        float t = x * mix(x, 1.0, 0.25);
        if (t > 1.0) break;
        vec3 s = a + dl * t;
        if (s.z >= 1.0) break;
        float d = textureLod(depthtex1, s.xy, 0.0).r;
        if (s.z > d && d > 0.56) {
            float lo = pt, hi = t;
            for (int k = 0; k < 6; k++) {
                float m = 0.5 * (lo + hi);
                vec3 q = a + dl * m;
                if (q.z > textureLod(depthtex1, q.xy, 0.0).r) hi = m; else lo = m;
            }
            hit = a + dl * hi;
            float hd = textureLod(depthtex1, hit.xy, 0.0).r;
            float ray = linDepth(hit.z), sc = linDepth(hd);
            if (ray - sc < 0.25 + ray * 0.03 && hd < 1.0) return true;
        }
        pt = t;
    }
    return false;
}
vec3 skyReflect(vec3 d) {
#ifdef DIM_OW
    return skyCloudy(vec3(d.x, max(d.y, 0.005), d.z));
#else
    return skyCloudy(d);
#endif
}
vec3 reflection(vec3 view, vec3 scene, vec3 N, vec3 dir, vec2 lm, float dither) {
    vec3 hit;
    float skyVis = 1.0;
#ifdef DIM_OW
    skyVis = smoothstep(0.35, 0.92, lm.y);
#endif
    vec3 fb = skyReflect(dir) * skyVis;
    if (skyVis < 1.0) fb += (minAmbient() + blockLightHue(scene, N) * blockCurve(lm.x) * 0.5) * 0.35 * (1.0 - skyVis);
    if (isEyeInWater == 1) fb = waterScatter * 12.0 * (skyData(4) / PI + skyData(0) * 0.05);
#ifdef REFLECTIONS
    if (traceSSR(view, normalize(mat3(gbufferModelView) * dir), dither, hit)) {
        vec2 e = smoothstep(0.0, 0.07, hit.xy) * smoothstep(1.0, 0.93, hit.xy);
        return mix(fb, texture(colortex0, hit.xy).rgb, e.x * e.y);
    }
#endif
    return fb;
}
vec4 upsampleFog(float ld) {
    vec2 hs = floor(viewSize * 0.5), q = texcoord * hs - 0.5, f = fract(q);
    ivec2 b = ivec2(floor(q));
    vec4 s = vec4(0.0); float ws = 0.0;
    for (int i = 0; i < 4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1), c = clamp(b + o, ivec2(0), ivec2(hs) - 1);
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) + 0.02;
        float z = linDepth(min(texelFetch(depthtex0, c * 2, 0).r, 0.99999));
        w *= exp(-abs(z - ld) / (0.08 * ld + 0.1)) + 1e-4;
        s += texelFetch(colortex10, c, 0) * w; ws += w;
    }
    return s / ws;
}
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float d0 = texelFetch(depthtex0, px, 0).r, d1 = texelFetch(depthtex1, px, 0).r;
    vec3 v0 = screenToView(vec3(texcoord, d0));
    vec3 s0 = viewToScene(v0), rd = normalize(viewDirToScene(v0)), V = -rd;
    vec3 col = texelFetch(colortex0, px, 0).rgb;
    float dith = ditherT(gl_FragCoord.xy + 31.0);
    uint rs = seed(uvec2(px) + 77u);

    vec4 W = texelFetch(colortex3, px, 0);
    vec2 w3 = unpack8(W.w);
    float type = floor(w3.x * 255.0 + 0.5);
    bool isWater = type == 10.0 && d0 < d1 + 1e-7;
    bool isGlass = (type == 20.0 || type == 30.0) && d0 < d1;

    if (isWater) {
        vec3 N = octDecode(W.xy);
        vec2 lm = unpack8(W.z);
        bool under = isEyeInWater == 1;
        float dist = -v0.z;
        // refraction
        vec2 uv1 = texcoord; float dr = d1;
#ifdef WATER_REFRACTION
        vec3 flatN = abs(N.y) > 0.5 ? vec3(0.0, sign(N.y), 0.0) : N;
        vec3 vo = mat3(gbufferModelView) * (N - flatN);
        float thick0 = linDepth(d1) - linDepth(d0);
        vec2 off = vo.xy * vec2(1.0 / aspectRatio, 1.0) * 0.55 * sat(thick0 * 0.4) / (1.0 + dist * 0.08);
        vec2 ruv = texcoord + off;
        if (all(greaterThan(ruv, vec2(0.0))) && all(lessThan(ruv, vec2(1.0)))) {
            float dq = textureLod(depthtex1, ruv, 0.0).r;
            if (dq > d0) { uv1 = ruv; dr = dq; col = textureLod(colortex0, ruv, 0.0).rgb; }
        }
#endif
        vec3 s1 = viewToScene(screenToView(vec3(uv1, dr)));
        float path = dr >= 1.0 ? 64.0 : distance(s1, s0);
        vec3 L = lightDirW, lc = skyData(0);
        vec3 sh = shadowHard(s0 + vec3(0.0, 0.08, 0.0)) * cloudShadow(s0 + cameraPosition, L);
        sh = mix(sh, vec3(smoothstep(0.80, 0.96, lm.y)), shadowFade(s0));
        float skyl = skyCurve(lm.y);
        if (!under) {
            vec3 T = exp(-waterExt * path);
            float mu = dot(rd, L);
            vec3 inL = lc * sh * (0.10 + phaseHG(mu, 0.5) * 0.6) + skyData(4) / PI * skyl * 0.55 + minAmbient();
            col = col * T + waterScatter / waterExt * (1.0 - T) * inL;
#ifdef WATER_FOAM
            if (N.y > 0.5 && d1 < 1.0) {
                vec3 f1 = viewToScene(screenToView(vec3(texcoord, d1)));
                float dep = s0.y - f1.y;
                vec2 fp = s0.xz + cameraPosition.xz;
                float fn = textureLod(noisetex, fp / 7.0 + frameTimeCounter * 0.010, 0.0).g * 0.6 + textureLod(noisetex, fp / 2.9 - frameTimeCounter * 0.013, 0.0).g * 0.4;
                float foam = smoothstep(0.55, 0.0, dep) * smoothstep(0.42, 0.78, fn + 0.28 * smoothstep(0.3, 0.0, dep));
                vec3 fl = (lc * sh * sat(L.y) + skyData(4) * skyl) / PI + minAmbient() + blockLightHue(s0, N) * blockCurve(lm.x) * 2.0;
                col = mix(col, fl * 0.80, foam * 0.75 * step(0.0, dep));
            }
#endif
        }
        // reflection + fresnel (total internal reflection from below)
        float nv = max(dot(N, V), 0.0), F;
        if (under) {
            float s2 = 1.333 * 1.333 * (1.0 - nv * nv);
            F = s2 >= 1.0 ? 1.0 : 0.02 + 0.98 * pow5(1.0 - sqrt(1.0 - s2));
        } else F = 0.02 + 0.98 * pow5(1.0 - nv);
        vec3 R = reflect(-V, N);
        if (!under && abs(N.y) > 0.5) R.y = abs(R.y);
        vec3 rc = reflection(v0, s0, N, normalize(R), lm, dith);
        col = mix(col, rc, F);
        if (!under) col += min(lc * sh * specGGX(N, V, L, vec3(0.02), 0.006 + sat(dist / 300.0) * 0.02), vec3(260.0));
    } else if (isGlass) {
        vec3 N = octDecode(W.xy);
        if (dot(N, V) < 0.0) N = -N;
        float a = sq(1.0 - w3.y);
        vec3 f = envBRDF(vec3(0.045), a, max(dot(N, V), 0.0));
        col += reflection(v0, s0, N, reflect(-V, N), unpack8(W.z), dith) * f;
    } else if (d0 < 1.0) {
        vec4 A = texelFetch(colortex1, px, 0), B = texelFetch(colortex2, px, 0);
        vec2 b0 = unpack8(B.z);
        float metal = b0.y > 0.898 ? 1.0 : 0.0;
        float cut = max(smoothstep(0.42, 0.62, b0.x), metal);
        if (cut > 0.0) {
            vec3 N = octDecode(B.xy), gN = octDecode(unpack8(B.w));
            vec2 a0 = unpack8(A.x), a1 = unpack8(A.y);
            vec3 F0 = mix(vec3(max(b0.y, 0.02)), toLinear(vec3(a0, a1.x)), metal);
            float a = max(sq(1.0 - b0.x), 0.001);
            vec3 H = N;
            if (a > 0.004) {
                float u = rnd(rs) * 0.75, ph = TAU * rnd(rs);
                float ct = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), st = sqrt(max(1.0 - ct * ct, 0.0));
                H = normalize(basis(N) * vec3(st * cos(ph), st * sin(ph), ct));
            }
            vec3 R = reflect(-V, H);
            if (dot(R, gN) < 0.02) R = normalize(R + gN * (0.04 - dot(R, gN)));
            vec3 f = envBRDF(F0, a, max(dot(N, V), 0.0));
            float ao = unpack8(A.w).y;
            vec3 rc = reflection(v0 + mat3(gbufferModelView) * gN * 0.02, s0, N, R, unpack8(A.z), rnd(rs));
            col += min(rc, vec3(30.0)) * f * cut * ao;
        }
    }

#ifdef VOLUMETRIC_FOG
    vec4 fog = upsampleFog(linDepth(min(d0, 0.99999)));
#ifdef DIM_OW
    if (isEyeInWater == 1) {
        vec3 T = exp(-waterExt * min(d0 >= 1.0 ? 64.0 : length(s0 - eyeOffset()), 64.0));
        col = col * T + fog.rgb;
    } else
#endif
    col = col * fog.a + fog.rgb;
#endif
    float dv = length(s0);
    if (isEyeInWater == 2) col = mix(col, vec3(2.6, 0.55, 0.06), 1.0 - exp(-dv * 1.6));
    if (isEyeInWater == 3) col = mix(col, vec3(0.75, 0.85, 1.0) * luma(skyData(4)) * 0.3, 1.0 - exp(-dv * 1.2));
    col *= mix(1.0, exp(-max(dv - 2.0, 0.0) * 0.45), blindness);
    col *= mix(1.0, exp(-max(dv - 6.0, 0.0) * 0.16), darknessFactor);
    outCol = vec4(sanitize(col), 1.0);
}
#endif
