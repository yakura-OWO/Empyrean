// Water volume, refraction, screen-space reflections, fog resolve
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2, colortex3, colortex8, colortex10, colortex12, colortex13, colortex14;
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#if defined REFLECTIONS && defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
#define TRACE_VOXELS
#include "/lib/voxeltrace.glsl"
#endif
const bool colortex0MipmapEnabled = true;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;

// Marches the half-resolution view depth and only refines plausible hits against the full-resolution buffer.
// s.z holds 1 / view depth: linear on screen and valid under both the vanilla and the LOD projection.
bool traceSSR(vec3 view, vec3 dir, vec3 n, float dither, out vec3 hit) {
    float reach = max(far * 1.5, viewFar), maxLen = dir.z > 0.0 ? min((-near * 1.5 - view.z) / dir.z, reach) : reach;
    vec3 e = view + dir * max(maxLen, 0.01);
    vec3 a = vec3(viewToScreen(view).xy, -1.0 / view.z), dl = vec3(viewToScreen(e).xy, -1.0 / e.z) - a;
    vec2 lim = (step(0.0, dl.xy) - a.xy) / (dl.xy + vec2(equal(dl.xy, vec2(0.0))) * 1e-6), hs = floor(viewSize * 0.5);
    dl *= min(1.0, min(abs(lim.x), abs(lim.y)));
    float pt = 0.0, pr = -view.z;
    // plane of the reflecting surface for (screen xy, 1) * view depth
    vec2 f = vec2(gbufferProjection[0][0], gbufferProjection[1][1]);
    vec4 pl = vec4(n.xy * 2.0 / f, -n.z - dot(n.xy, 1.0 / f), dot(view, n) + 0.02 - view.z * 0.002);
    for (int i = 0; i < SSR_STEPS; i++) {
        float x = (float(i) + dither + 0.15) / float(SSR_STEPS);
        float t = x * mix(x, 1.0, 0.25);
        if (t > 1.0) break;
        vec3 s = a + dl * t;
        float sc = texelFetch(colortex8, ivec2(min(s.xy * hs, hs - 1.0)), 0).x, ray = 1.0 / s.z;
        // negative: hand. The ray must have crossed the surface during this step, not long before
        // and anything in the plane of the mirror is the mirror itself, seen at a grazing angle
        if (sc > 0.0 && ray * 0.9998 > sc && min(pr, ray) < sc * 1.05 + 0.5 && dot(pl.xyz, vec3(s.xy, 1.0)) * sc > pl.w) {
            float lo = pt, hi = t;
            for (int k = 0; k < 10; k++) {
                float m = 0.5 * (lo + hi);
                vec3 q = a + dl * m;
                if (1.0 / q.z > linDepth(depth1(q.xy))) hi = m; else lo = m;
            }
            hit = a + dl * hi;
            float hd = depth1(hit.xy);
            ray = 1.0 / hit.z; sc = linDepth(hd);
            hit.z = hd;
            // Near the camera the voxel grid can take over, so only exact hits count: a loose test smears silhouettes
            if (abs(ray - sc) < (ray < 48.0 ? 0.04 + ray * 0.006 : ray * 0.03) && hd > 0.56 && hd < SKY_D) return true;
            ray = 1.0 / s.z;
        }
        pt = t; pr = ray;
    }
    return false;
}
vec3 skyReflect(vec3 d) {
#ifdef DIM_OW
    vec3 sky = skyCloudy(vec3(d.x, max(d.y, 0.005), d.z));
    // rays that leave the screen downwards see lit terrain, not more sky
    if (d.y > 0.014) return sky;
    vec4 g = texelFetch(colortex4, ivec2(8, 1027), 0);
    vec3 ground = g.rgb * (skyData(0) * sat(lightDirW.y) * 0.55 + skyData(4) * 0.8) / PI;
    if (g.a > 0.01) ground = mix(ground, skyCloudy(vec3(d.x, max(-d.y, 0.005), d.z)), g.a);
    return mix(ground, sky, smoothstep(-0.10, 0.015, d.y));
#else
    return skyCloudy(d);
#endif
}
// the sky that is visible on screen is sharper than the sky map
vec3 skySharp(vec3 d, float rough) {
#ifndef DIM_NETHER
    vec3 v = mat3(gbufferModelView) * d;
    if (v.z < -0.05 && rough < 0.04) {
        vec2 p = vec2(gbufferProjection[0][0], gbufferProjection[1][1]) * v.xy / -v.z * 0.5 + 0.5 + taaJitter(frameCounter);
        vec2 e = smoothstep(0.0, 0.12, p) * smoothstep(1.0, 0.88, p);
        float w = e.x * e.y * smoothstep(0.04, 0.01, rough);
        if (w > 0.0 && depth1(p) >= SKY_D) {
            vec3 c = min(sanitize(textureLod(colortex0, p, 0.0).rgb), vec3(30.0));
            return w > 0.99 ? c : mix(skyReflect(d), c, w);
        }
    }
#endif
    return skyReflect(d);
}
// what a mirror seen in a mirror shows
vec3 secondBounce(vec3 d, vec3 n, float skyVis) { return skyReflect(reflect(d, n)) * skyVis + minAmbient() * 0.35; }
vec3 hitReflection(vec2 uv, vec3 dir, vec3 ss) {     // on-screen colours were lit before reflections were added
    ivec2 p = ivec2(uv * viewSize);
    vec4 A = texelFetch(colortex1, p, 0), B = texelFetch(colortex2, p, 0), W = texelFetch(colortex3, p, 0);
    vec2 b0 = unpack8(B.z), a0 = unpack8(A.x);
    vec3 n = octDecode(unpack8(B.w));
    float sv = smoothstep(0.35, 0.92, unpack8(A.z).y);
#ifndef DIM_OW
    sv = 1.0;
#endif
    if (b0.y > 0.898) ss += toLinear(vec3(a0, unpack8(A.y).x)) * secondBounce(dir, n, sv) * smoothstep(0.42, 0.62, b0.x);
    else if (floor(b0.y * 255.0 + 0.5) == 77.0) ss = mix(ss, secondBounce(dir, n, sv), iceMirror(abs(dot(dir, n))));
    if (W.a > 0.5 && isEyeInWater == 0) {
        float dw = texelFetch(colortex14, p, 0).r;
        if (abs(dw) < depth1(p)) {
            n = octDecode(W.xy); float c = abs(dot(dir, n));
            ss = mix(ss, secondBounce(dir, n, sv), dw < 0.0 ? clearIceMirror(c) : 0.02 + 0.98 * pow5(1.0 - c));
        }
    }
    return ss;
}
// water: ripples smaller than a pixel spread the reflected sky over a small cone. Close by there are none left out:
// a wide cone turned the clouds into fog lying on the water
vec3 skySoft(vec3 d, float dither, float dist) {
    float wide = mix(0.012, 0.13, smoothstep(6.0, 70.0, dist));
    vec3 t = normalize(cross(d, vec3(0.31, 0.17, 0.93))), b = cross(d, t), c = vec3(0.0);
    for (int i = 0; i < 6; i++) {
        float r = sqrt((float(i) + 0.5) / 6.0) * wide, a = (float(i) + dither) * 2.3999632;
        c += skyReflect(normalize(d + (t * cos(a) + b * sin(a)) * r));
    }
    return c / 6.0;
}
vec3 reflection(vec3 view, vec3 scene, vec3 gN, vec3 dir, vec2 lm, float dither, float rough, float weight, bool soft) {
    vec3 hit, ss = vec3(0.0);
    float conf = 0.0;
#ifdef REFLECTIONS
    if (traceSSR(view, normalize(mat3(gbufferModelView) * dir), mat3(gbufferModelView) * gN, dither, hit)) {
        vec2 e = smoothstep(0.0, 0.10, hit.xy) * smoothstep(1.0, 0.90, hit.xy);
        conf = e.x * e.y;
        // pre-blurred lookup: cone footprint instead of per-pixel noise
        float zh = linDepth(depth1(hit.xy));
        float cone = rough * 1.3 * distance(screenToView(hit), view) / max(zh, 0.1) * gbufferProjection[1][1] * 0.5 * viewHeight;
        ss = sanitize(textureLod(colortex0, hit.xy, clamp(log2(max(cone, 1.0)), 0.0, 5.0)).rgb);
        ss = hitReflection(hit.xy, dir, ss);
        if (conf > 0.99) return ss;
    }
#endif
    float skyVis = 1.0;
#ifdef DIM_OW
    skyVis = smoothstep(0.35, 0.92, lm.y);
#endif
    vec3 fb = (soft ? skySoft(dir, dither, -view.z) : skySharp(dir, rough)) * skyVis;
    if (skyVis < 1.0) fb += (minAmbient() + blockLightHue(scene, gN) * blockCurve(lm.x) * 0.5) * 0.35 * (1.0 - skyVis);
#ifdef TRACE_VOXELS
    vec3 vh, vn; vec4 va; int id;
    if (inVoxel(sceneToVoxel(scene)) && traceVoxels(scene + gN * 0.02, dir, rough, int(mix(12.0, 48.0, sat(weight * 8.0)) * (1.0 - 0.5 * sat(-view.z / 64.0))), vh, vn, va, id)) {
        if (id == ID_WATER) fb = mix(waterScatter / waterExt * (skyData(0) * 0.05 + skyData(4) * 0.3), skyReflect(reflect(dir, vn)), 0.02 + 0.98 * pow5(1.0 - sat(dot(-dir, vn)))) * skyVis;
        else {
            bool metal = id == VX_METAL || id == VX_GOLD || id == VX_METAL_TEX;
            float nv = abs(dot(dir, vn));
            vec3 F = metal ? va.rgb : vec3(id == ID_ICE ? iceMirror(nv) : isVxGem(id) ? 0.18 + 0.82 * pow5(1.0 - nv) : 0.0);
            fb = shadeVoxelHit(vh, vn, va.rgb, id, skyCurve(lm.y)) * (metal ? vec3(METAL_DIFFUSE) : 1.0 - F);
            if (F.r > 0.0) fb += F * secondBounce(dir, vn, skyVis);
        }
    }
#endif
    if (isEyeInWater == 1) {        // the underside of the surface mirrors the water: pale towards the horizon and the sun, dark below
        vec3 lit = waterScatter * (skyData(4) / PI + skyData(0) * 0.06) * skyVis;
        fb = lit * mix(5.0, 34.0, smoothstep(-0.75, 0.05, dir.y)) + waterScatter * skyData(0) * skyVis * 2.4 * pow4(sat(dot(vec3(dir.x, abs(dir.y), dir.z), lightDirW)));
    }
    return mix(fb, ss, conf);
}
vec4 upsampleFog(float ld) {
    vec2 hs = floor(viewSize * 0.5), q = texcoord * hs - 0.5, f = fract(q);
    ivec2 b = ivec2(floor(q));
    vec4 s = vec4(0.0); float ws = 0.0;
    for (int i = 0; i < 4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1), c = clamp(b + o, ivec2(0), ivec2(hs) - 1);
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) + 0.02;
        float z = linDepth(noSky(depth0(c * 2)));
        w *= exp(-abs(z - ld) / (0.08 * ld + 0.1)) + 1e-4;
        s += texelFetch(colortex10, c, 0) * w; ws += w;
    }
    return s / ws;
}
// The full trace is expensive and divergent, so every pixel queues at most one and runs it at a single call site.
vec3 rqView = vec3(0.0), rqScene = vec3(0.0), rqN = vec3(0.0), rqDir = vec3(0.0), rqWeight = vec3(0.0);
vec2 rqLm = vec2(0.0);
float rqDither = 0.0, rqRough = 0.0;
bool rqSoft = false;
void queueReflection(vec3 view, vec3 scene, vec3 gN, vec3 dir, vec2 lm, float dither, float rough, vec3 weight) {
    rqView = view; rqScene = scene; rqN = gN; rqDir = dir; rqLm = lm; rqDither = dither; rqRough = rough; rqWeight = weight; rqSoft = false;
}
vec3 cheapReflection(vec3 dir, vec2 lm) {       // surfaces behind a pane
#ifdef DIM_OW
    return skyReflect(dir) * smoothstep(0.35, 0.92, lm.y);
#else
    return skyReflect(dir);
#endif
}
#ifdef TRACE_VOXELS
// blocks of water along a ray that starts at a water surface, 64 if unknown
float waterRun(vec3 p, vec3 d) {
    if (!inVoxel(sceneToVoxel(p))) return 64.0;
    float n = 0.0;
    for (int i = 0; i < 12; i++) { vec3 v = sceneToVoxel(p + d * (float(i) + 0.35)); if (!inVoxel(v) || texelFetch(voxelSampler, ivec3(v), 0).r != uint(ID_WATER)) break; n++; }
    return n;
}
#endif
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float d0 = depth0(px), d1 = depth1(px);
    vec3 v0 = screenToView(vec3(texcoord, d0));
    vec3 s0 = viewToScene(v0), rd = normalize(viewDirToScene(v0)), V = -rd;
    vec3 col = texelFetch(colortex0, px, 0).rgb;
    float dith = ditherT(gl_FragCoord.xy + 31.0);
    uint rs = seed(uvec2(px) + 77u);

    vec4 W = texelFetch(colortex3, px, 0);
    vec4 G = texelFetch(colortex12, px, 0), tintL = texelFetch(colortex13, px, 0);
    float dws = texelFetch(colortex14, px, 0).r, dw = abs(dws);      // negative: clear ice
    bool isWater = W.a > 0.5 && dw < d1 + 1e-7;
    bool waterFirst = isWater && dw <= d0 + 1e-6;       // nothing translucent in front of the water
    bool isGlass = G.a > 0.5 && d0 < d1 && !waterFirst;
    vec3 vG = v0, sG = s0;
    if (waterFirst) col = col * (1.0 - tintL.a) + tintL.rgb;

    if (isWater && dws < 0.0) {
        v0 = screenToView(vec3(texcoord, dw)); s0 = viewToScene(v0);
        vec3 N = octDecode(W.xy);
        vec2 lm = unpack8(W.z);
        // what lies behind is seen through up to one block of ice, shifted by refraction
        float dr = d1;
        vec3 s1 = viewToScene(screenToView(vec3(texcoord, d1)));
        float path = d1 >= SKY_D ? 64.0 : distance(s1, s0), in1 = min(path, 1.0);
#ifdef WATER_REFRACTION
        vec3 q = viewToScreen(sceneToView(s0 + refract(rd, N, 1.0 / 1.31) * in1 + rd * (min(path, 64.0) - in1)));
        if (all(greaterThan(q.xy, vec2(0.0))) && all(lessThan(q.xy, vec2(1.0)))) {
            float dq = depth1(q.xy);
            if (dq > dw) {
                dr = dq; col = textureLod(colortex0, q.xy, 0.0).rgb;
                path = dr >= SKY_D ? 64.0 : distance(viewToScene(screenToView(vec3(q.xy, dr))), s0);
                if (waterFirst) { vec4 t = textureLod(colortex13, q.xy, 0.0); col = col * (1.0 - t.a) + t.rgb; }
            }
        }
#endif
        float skyl = skyCurve(lm.y), thick = min(path, 2.0);
        vec3 amb = skyData(4) / PI * skyl + minAmbient(), T = exp(-vec3(0.150, 0.052, 0.030) * thick);
#ifdef TRACE_VOXELS
        vec3 below = sceneToVoxel(s0 - N * 1.2);          // a frozen lake keeps its water
        if (path > 1.0 && inVoxel(below) && texelFetch(voxelSampler, ivec3(below), 0).r == uint(ID_WATER)) {
            vec3 tw = exp(-waterExt * (path - 1.0));
            col = col * tw + waterScatter / waterExt * (1.0 - tw) * (skyData(0) * skyl * 0.08 + amb * 0.55);
        }
#endif
        col = col * T + vec3(0.55, 0.78, 0.95) * (1.0 - exp(-0.07 * thick)) * (amb + skyData(0) * skyl * 0.06);
        float nv = max(dot(N, V), 0.0), f = min(clearIceMirror(nv) * REFLECTION_STRENGTH, 1.0);
        col *= 1.0 - f * f;         // deliberately lossless head-on: clear and reflective at once
        vec3 sh = shadowHard(s0 + N * 0.06) * cloudShadow(s0 + cameraPosition, lightDirW);
        sh = mix(sh, vec3(smoothstep(0.80, 0.96, lm.y)), shadowFade(s0));
        col += min(skyData(0) * sh * specGGX(N, V, lightDirW, vec3(0.04), 0.006), vec3(260.0));
        queueReflection(v0 + mat3(gbufferModelView) * N * 0.02, s0, N, reflect(rd, N), lm, dith, 0.0, vec3(f));
    } else if (isWater) {
        v0 = screenToView(vec3(texcoord, dw)); s0 = viewToScene(v0);
        vec3 N = octDecode(W.xy);
        vec2 lm = unpack8(W.z);
        bool under = isEyeInWater == 1;
        float dist = -v0.z;
        // refraction
        vec2 uv1 = texcoord; float dr = d1;
#ifdef WATER_REFRACTION
        vec3 flatN = abs(N.y) > 0.5 ? vec3(0.0, sign(N.y), 0.0) : N;
        vec3 vo = mat3(gbufferModelView) * (N - flatN);
        float thick0 = linDepth(d1) - linDepth(dw);
        vec2 off = vo.xy * vec2(1.0 / aspectRatio, 1.0) * 0.11 * (1.0 - exp(-thick0 * 0.45)) / (1.0 + dist * 0.08);
        vec2 ruv = texcoord + off;
        if (all(greaterThan(ruv, vec2(0.0))) && all(lessThan(ruv, vec2(1.0)))) {
            float dq = depth1(ruv);
            if (dq > dw) { uv1 = ruv; dr = dq; col = textureLod(colortex0, ruv, 0.0).rgb;
                if (waterFirst) { vec4 t = textureLod(colortex13, ruv, 0.0); col = col * (1.0 - t.a) + t.rgb; } }
        }
#endif
        // light scattering inside deep water softens what lies far below; shallow ground stays sharp
        if (!under && dr < SKY_D && linDepth(dw) < 96.0 && linDepth(dr) - linDepth(dw) > 5.2) {
            float zr = linDepth(dr), soft = min(max(zr - linDepth(dw) - 5.0, 0.0) * 0.012, 0.07);
            vec2 rad = vec2(1.0 / aspectRatio, 1.0) * soft / zr * gbufferProjection[1][1] * 0.5;
            float a0 = dith * TAU, lod = clamp(log2(max(rad.y * viewHeight * 0.45, 1.0)), 0.0, 3.0); vec3 acc = col; float w = 1.0;
            for (int i = 0; i < 5; i++) {
                float an = a0 + float(i) * 2.3999632, r = sqrt((float(i) + 0.5) / 5.0);
                vec2 q = uv1 + vec2(cos(an), sin(an)) * r * rad;
                if (depth1(q) > dw) { acc += textureLod(colortex0, q, lod).rgb; w += 1.0; }
            }
            col = acc / w;
        }
        vec3 s1 = viewToScene(screenToView(vec3(uv1, dr)));
        float path = dr >= SKY_D ? 64.0 : distance(s1, s0), falls = 0.0;
        vec3 side = abs(N.y) > 0.5 ? vec3(0.0) : normalize(round(vec3(N.x, 0.0, N.z) * 1.2) + 1e-5);
#ifdef TRACE_VOXELS
        if (!under && (abs(N.y) < 0.5 || dr >= SKY_D)) path = min(path, waterRun(s0 - side * 0.02, rd) + 0.4);      // a falling column is thin, whatever stands behind it
        if (abs(N.y) < 0.5 && dist < 96.0) { uint o = texelFetch(voxelSampler, ivec3(clamp(sceneToVoxel(s0 + side * 0.4), vec3(0.0), vec3(VOXEL_DIM) - 1.0)), 0).r; falls = o == 0u || o == uint(ID_PARTIAL) ? 1.0 : 0.0; }      // open side: water that falls. Behind glass it stands still
#endif
        vec3 L = lightDirW, lc = skyData(0);
        vec3 sh = shadowHard(s0 + (abs(N.y) > 0.5 ? vec3(0.0, 0.08, 0.0) : side * 0.06)) * cloudShadow(s0 + cameraPosition, L);
        sh = mix(sh, vec3(smoothstep(0.80, 0.96, lm.y)), shadowFade(s0));
        float skyl = skyCurve(lm.y);
        if (!under) {
            vec3 T = exp(-waterExt * path);
            float mu = dot(rd, L);
            vec3 inL = lc * sh * (0.10 + phaseHG(mu, 0.5) * 0.6) + skyData(4) / PI * skyl * 0.55 + minAmbient();
            col = col * T + waterScatter / waterExt * (1.0 - T) * inL;
            // sunlight shining through the thin crests that lean towards the viewer
            float thin = abs(N.y) > 0.5 ? sat(dot(N.xz, V.xz) * 2.6) * pow4(sat(mu * 0.5 + 0.5)) * smoothstep(0.05, 0.3, length(V.xz)) : 0.0;
            col += vec3(0.010, 0.050, 0.044) * lc * sh * thin * (1.0 - exp(-path * 0.8)) / (1.0 + dist * 0.01);
#ifdef TRACE_VOXELS
            float white = 0.0, t = frameTimeCounter; vec3 w0 = s0 + cameraPosition;
            if (falls > 0.0) {          // strands of white water rushing down
                float u = dot(w0, vec3(side.z, 0.0, -side.x));
                float a = textureLod(noisetex, vec2(u * 0.42 + side.x * 0.37, (w0.y + t * 3.4) * 0.050), 0.0).r, b = textureLod(noisetex, vec2(u * 1.10, (w0.y + t * 4.8) * 0.095) + 0.31, 0.0).a, c = textureLod(noisetex, vec2(u * 2.7, (w0.y + t * 5.8) * 0.24) + 0.67, 0.0).r;
                white = 0.16 + 0.74 * smoothstep(0.40, 0.66, a * 0.45 + b * 0.33 + c * 0.22);
            } else if (N.y > 0.5 && dist < 40.0) {          // it hits the surface: churned water around the foot
                float d0 = 9.0; vec3 v = sceneToVoxel(s0 + vec3(0.0, 0.6, 0.0));
                for (int i = 0; i < 9; i++) { ivec3 q = ivec3(floor(v)) + ivec3(i % 3 - 1, 0, i / 3 - 1); if (texelFetch(voxelSampler, clamp(q, ivec3(0), VOXEL_DIM - 1), 0).r == uint(ID_WATER)) d0 = min(d0, length(max(abs(v.xz - vec2(q.xz) - 0.5) - 0.5, 0.0))); }
                if (d0 < 1.0) { float a = textureLod(noisetex, w0.xz * 0.55 + vec2(0.05, -0.07) * t, 0.0).g, b = textureLod(noisetex, w0.xz * 1.3 - vec2(0.09, 0.06) * t, 0.0).g; white = smoothstep(1.0, 0.0, d0) * smoothstep(0.30, 0.62, a * 0.55 + b * 0.45) * 0.85; }
            }
            if (white > 0.0) {
                vec3 fl = (lc * sh * (0.35 + 0.65 * sat(dot(abs(N.y) > 0.5 ? vec3(0.0, 1.0, 0.0) : side, L))) * 0.8 + skyData(4) * skyl) / PI + minAmbient() + blockLightHue(s0, abs(N.y) > 0.5 ? vec3(0.0, 1.0, 0.0) : side) * blockCurve(lm.x) * 2.5;
                col = mix(col, fl * vec3(0.82, 0.90, 0.94), white); falls = max(falls, 1e-3) * white;
            } else falls = 0.0;
#endif
#if defined WATER_FOAM && defined TRACE_VOXELS
            if (N.y > 0.5) {        // surf line that follows the shore in smooth curves
                float sd = shoreDistance(s0);
                if (sd < 2.0) {
                    vec2 fp = s0.xz + cameraPosition.xz;
                    float n1 = textureLod(noisetex, fp / 19.0 + frameTimeCounter * 0.004, 0.0).r;
                    float n2 = textureLod(noisetex, fp / 5.5 - frameTimeCounter * 0.009, 0.0).g;
                    float n3 = textureLod(noisetex, fp / 2.3 + frameTimeCounter * 0.006, 0.0).g;
                    float lap = 0.5 + 0.5 * sin(frameTimeCounter * 0.9 + n1 * 12.0);
                    float edge = 0.24 + 0.30 * lap + (n1 - 0.5) * 0.35;
                    float lace = n2 * 0.6 + n3 * 0.4;
                    float foam = smoothstep(edge, edge * 0.25, sd) * (0.45 + 0.55 * smoothstep(0.35, 0.65, lace));
                    foam += smoothstep(edge + 0.55, edge, sd) * smoothstep(0.50, 0.75, lace) * 0.55;
                    vec3 fl = (lc * sh * sat(L.y) + skyData(4) * skyl) / PI + minAmbient() + blockLightHue(s0, N) * blockCurve(lm.x) * 2.0;
                    col = mix(col, fl * 0.70, sat(foam) * 0.50);
                }
            }
#endif
        }
        // reflection + fresnel (total internal reflection from below)
        float nv = max(dot(N, V), 0.0), F;
        if (under) {
            float s2 = 1.333 * 1.333 * (1.0 - nv * nv);
            F = s2 >= 1.0 ? 1.0 : 0.02 + 0.98 * pow5(1.0 - sqrt(1.0 - s2));
        } else F = (0.02 + 0.98 * pow5(1.0 - nv)) * (1.0 - 0.75 * falls);
        vec3 R = reflect(-V, N);
        if (!under && abs(N.y) > 0.5) R.y = abs(R.y);
        R = normalize(R);
        col *= 1.0 - F;
        if (under) {        // daylight gathered by the waves overhead
            vec3 rt = refract(rd, N, 1.333);
            if (dot(rt, rt) > 0.5) { float g = sat(dot(rt, L)); col += lc * sh * vec3(0.55, 0.90, 1.0) * (0.10 * pow4(g) + 1.6 * pow(g, 90.0)) * (1.0 - F); }
        }
        queueReflection(v0, s0, vec3(0.0, sign(N.y), 0.0), R, lm, dith, 0.032, vec3(F));     rqSoft = true;
        if (!under) col += min(lc * sh * specGGX(N, V, L, vec3(0.02), 0.006 + sat(dist / 300.0) * 0.02), vec3(260.0));
    } else if (d1 < SKY_D && (d0 == d1 || isGlass)) {
        v0 = screenToView(vec3(texcoord, d1)); s0 = viewToScene(v0);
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
                float u = rnd(rs) * 0.22 * smoothstep(0.025, 0.09, a), ph = TAU * rnd(rs);
                float ct = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), st = sqrt(max(1.0 - ct * ct, 0.0));
                H = normalize(basis(N) * vec3(st * cos(ph), st * sin(ph), ct));
            }
            vec3 R = reflect(-V, H);
            if (dot(R, gN) < 0.02) R = normalize(R + gN * (0.04 - dot(R, gN)));
            float nv = max(dot(N, V), 0.0);
            // relief that leans away would count as seen edge-on and light up as white lines; it is mostly hidden in reality
            if (metal < 0.5) nv = max(nv, dot(gN, V));
            vec3 f = envBRDF(F0, a, nv) * REFLECTION_STRENGTH;
            if (floor(b0.y * 255.0 + 0.5) == 77.0) f = vec3(mix(0.50, 0.98, sq(1.0 - nv)) * REFLECTION_STRENGTH);
            f = min(f, vec3(1.0)) * cut * (1.0 - metal * METAL_DIFFUSE * 0.7);
            col *= 1.0 - f * (1.0 - metal);          // reflected light replaces, not adds
            float ao = unpack8(A.w).y;
            queueReflection(v0 + mat3(gbufferModelView) * gN * 0.02, s0, gN, R, unpack8(A.z), dith, a, f * ao);
        }
    }
    v0 = vG; s0 = sG;
    vec2 gd = unpack8(G.z);               // sky light, kind (0 glass, 0.5 slime, 0.6 honey, 0.8 portal)
    if (!waterFirst) {
        vec3 T = vec3(1.0 - tintL.a), add = tintL.rgb;
        if (isGlass && gd.y < 0.25 && tintL.a > 0.01) {     // dyed glass filters the light behind it; frames stay opaque
            vec3 hue = tintL.rgb / max(max(tintL.r, max(tintL.g, tintL.b)), 1e-5);
            float body = 1.0 - smoothstep(0.80, 0.98, tintL.a);
            T = mix(T, mix(vec3(1.0), max(hue, 0.04), sat(tintL.a * 1.5)) * (1.0 - tintL.a * 0.35), body);
            add *= mix(1.0, 0.35, body);
        }
        if (isGlass && gd.y > 0.45 && gd.y < 0.65) {        // jelly: bends, blurs and colours what is behind it
            vec3 n = mat3(gbufferModelView) * octDecode(G.xy);
            float far1 = d1 >= SKY_D ? 8.0 : distance(viewToScene(screenToView(vec3(texcoord, d1))), sG), th = min(far1, 1.0);
            vec2 q = texcoord - n.xy * vec2(1.0 / aspectRatio, 1.0) * 0.06 * th / max(-vG.z * 0.5, 0.6);
            if (!isWater && depth1(q) > d0) col = mix(col, textureLod(colortex0, clamp(q, 0.002, 0.998), clamp(log2(40.0 * th / max(-vG.z, 0.5)), 0.0, 4.0)).rgb, 0.85);
            T = exp(-(gd.y < 0.55 ? vec3(1.9, 0.30, 1.8) : vec3(0.30, 1.05, 3.4)) * (0.25 + th)) * (1.0 - tintL.a * 0.5);
            rqWeight *= 0.35;
        }
        col = col * T + add; rqWeight *= T;
    }
    if (isGlass) {
        vec3 N = octDecode(G.xy);
        if (dot(N, V) < 0.0) N = -N;
        float nv = max(dot(N, V), 0.0);
        vec3 f = envBRDF(vec3(0.085), 0.002, nv) * REFLECTION_STRENGTH;
        f = min(f, vec3(1.0));
        col *= 1.0 - f; rqWeight *= 1.0 - f;
        // one full trace per pixel: the stronger mirror gets it, the other one reflects the sky only
        vec3 R = reflect(-V, N);
        if (luma(rqWeight) > luma(f)) col += cheapReflection(R, vec2(0.0, gd.x)) * f;
        else {
            if (luma(rqWeight) > 0.002) col += cheapReflection(rqDir, rqLm) * rqWeight;
            queueReflection(v0, s0, N, R, vec2(0.0, gd.x), dith, 0.0, f);
        }
    }
    float rqL = luma(rqWeight);
    if (rqL > 0.002) col += min(reflection(rqView, rqScene, rqN, rqDir, rqLm, rqDither, rqRough, rqL, rqSoft), vec3(30.0)) * rqWeight;

#ifdef VOLUMETRIC_FOG
    vec4 fog = upsampleFog(linDepth(noSky(d0)));
#ifdef DIM_OW
    if (isEyeInWater == 1) {
        vec3 T = exp(-waterExt * min(d0 >= SKY_D ? 64.0 : length(s0 - eyeOffset()), 64.0));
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
