// Reflections: what every water surface, pane, metal and polished stone mirrors. Runs right before composite1, which mixes the result in.
// A small program of its own: as a part of composite1 the traces slowed down every pixel, whether it mirrors anything or not.
// With FAST_REFLECTIONS each frame traces every second pixel, like the black squares of a chessboard, and the next one the white squares
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
#ifdef FAST_REFLECTIONS
const vec2 workGroupsRender = vec2(0.5, 1.0);
#else
const vec2 workGroupsRender = vec2(1.0, 1.0);
#endif
uniform sampler2D colortex0, colortex1, colortex2, colortex3, colortex8, colortex12, colortex13, colortex14;
layout(rgba16f) writeonly uniform image2D traceImg;
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#define SHOW_MIRROR
#include "/lib/mirror.glsl"
#if defined REFLECTIONS && defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
#define TRACE_VOXELS
#include "/lib/voxeltrace.glsl"
#endif
vec2 frag;          // like gl_FragCoord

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
    for (int i = 0; i <= SSR_STEPS && pt < 1.0; i++) {
        float x = (float(i) + dither + 0.15) / float(SSR_STEPS);
        float t = i == SSR_STEPS ? 1.0 : min(x * mix(x, 1.0, 0.25), 1.0);          // the end counts too: seen from close to the mirror, all that is far away lies in the last step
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
// the sky that is visible on screen is sharper than the sky map
vec3 skySharp(vec3 d, float rough) {
#ifndef DIM_NETHER
    vec3 v = mat3(gbufferModelView) * d;
    if (v.z < -0.05 && rough < 0.04) {
        vec2 p = vec2(gbufferProjection[0][0], gbufferProjection[1][1]) * v.xy / -v.z * 0.5 + 0.5 + taaJitter(frameCounter);
        vec2 e = smoothstep(0.0, 0.12, p) * smoothstep(1.0, 0.88, p);
        float w = e.x * e.y * smoothstep(0.04, 0.01, rough);
        if (w > 0.0 && depth1(p) >= SKY_D) {
            vec3 c = min(sanitize(textureLod(colortex0, inPart(p), 0.0).rgb), vec3(30.0));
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
        float cone = rough * 1.3 * distance(screenToView(hit), view) / max(zh, 0.1) * gbufferProjection[1][1] * 0.5 * viewSize.y, sl = clamp(log2(max(cone, 1.0)), 0.0, 5.0);
        ss = sanitize(textureLod(colortex0, inPart(hit.xy, sl), sl).rgb);
        ss = hitReflection(hit.xy, dir, ss);
        if (conf > 0.99) return ss;
    }
#endif
    float skyVis = 1.0;
#ifdef DIM_OW
    skyVis = smoothstep(0.35, 0.92, lm.y);
#endif
    vec3 fb = soft ? skySoft(dir, dither, -view.z) : skySharp(dir, rough);
    if (showCount().w > 0 && isEyeInWater == 0) {           // the waves are smaller than what a pixel sees of the water: they pull the picture apart, mostly up and down
        vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)) + 1e-4), up = cross(side, dir); float wide = soft ? mix(0.0025, 0.020, smoothstep(4.0, 90.0, -view.z)) : rough * 0.6; int n = soft ? 6 : wide > 0.004 ? 4 : 1; vec3 c = vec3(0.0);
        for (int i = 0; i < n; i++) { float a = (float(i) + dither) / float(n) - 0.5, b = fract(float(i) * 0.618 + dither * 7.0) - 0.5; c += showMirror(scene, n > 1 ? normalize(dir + up * a * wide * 9.0 + side * b * wide * 1.4) : dir, wide * 0.8); }
        fb += c / float(n);
    }
    fb *= skyVis;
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
void main() {
    ivec2 px = ivec2(gl_GlobalInvocationID.xy);
#ifdef FAST_REFLECTIONS
    px.x = px.x * 2 + ((px.y + frameCounter) & 1);
#endif
    if (any(greaterThanEqual(px, ivec2(viewSize)))) return;
    vec4 G = texelFetch(colortex12, px, 0), W = texelFetch(colortex3, px, 0), B = texelFetch(colortex2, px, 0);
    float d0 = depth0(px), d1 = depth1(px), dws = texelFetch(colortex14, px, 0).r, dw = abs(dws);
    bool isWater = W.a > 0.5 && dw < d1 + 1e-7, isGlass = G.a > 0.5 && d0 < d1 && !(isWater && dw <= d0 + 1e-6) && !isGate(unpack8(G.z).y);
    frag = vec2(px) + 0.5; vec2 at = frag * texelSize; float dith = ditherT(frag + 31.0);
    // the mirror behind a pane, if any
    vec3 view = vec3(0.0), scene = vec3(0.0), gN = vec3(0.0, 1.0, 0.0), dir = vec3(0.0); vec2 lm = vec2(0.0); float rough = 0.0, weight = 0.0;
    if (isWater) {
        view = screenToView(vec3(at, dw)); scene = viewToScene(view); lm = unpack8(W.z);
        vec3 V = -normalize(viewDirToScene(view)), N = octDecode(W.xy); float nv = max(dot(N, V), 0.0);
        if (dws < 0.0) { gN = N; view += mat3(gbufferModelView) * N * 0.02; weight = min(clearIceMirror(nv) * REFLECTION_STRENGTH, 1.0); dir = reflect(-V, N); }
        else { gN = vec3(0.0, sign(N.y), 0.0); rough = 0.032; weight = waterFresnel(nv, isEyeInWater == 1); dir = waterMirror(V, N); }
    } else if (d1 < SKY_D && (d0 == d1 || isGlass)) {
        vec2 b0 = unpack8(B.z); float metal = b0.y > 0.898 ? 1.0 : 0.0, cut = max(smoothstep(0.42, 0.62, b0.x), metal);
        if (cut > 0.0) {
            view = screenToView(vec3(at, d1)); scene = viewToScene(view); gN = octDecode(unpack8(B.w)); lm = unpack8(texelFetch(colortex1, px, 0).z);
            vec3 V = -normalize(viewDirToScene(view)), N = octDecode(B.xy), H = N; float a = max(sq(1.0 - b0.x), 0.001); uint rs = seed(uvec2(px) + 77u);
            if (a > 0.004) {
                float u = rnd(rs) * 0.22 * smoothstep(0.025, 0.09, a), ph = TAU * rnd(rs);
                float ct = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), st = sqrt(max(1.0 - ct * ct, 0.0));
                H = normalize(basis(N) * vec3(st * cos(ph), st * sin(ph), ct));
            }
            dir = reflect(-V, H); if (dot(dir, gN) < 0.02) dir = normalize(dir + gN * (0.04 - dot(dir, gN)));
            weight = luma(solidMirror(b0, metal, vec3(max(b0.y, 0.02)), a, max(dot(N, V), metal < 0.5 ? dot(gN, V) : 0.0))) * cut; rough = a; view += mat3(gbufferModelView) * gN * 0.02;
        }
    }
    bool soft = isWater && dws >= 0.0, pane = false;
    if (isGlass) {          // one full trace per pixel: the stronger mirror gets it, composite1 lets the other one reflect the sky only
        float through = 1.0 - texelFetch(colortex13, px, 0).a; vec3 v = screenToView(vec3(at, d0)), V = -normalize(viewDirToScene(v)), N = octDecode(G.xy); if (dot(N, V) < 0.0) N = -N;
        float f = min(envBRDF(vec3(0.085), 0.002, max(dot(N, V), 0.0)).r * REFLECTION_STRENGTH, 1.0);
        if (weight * through * (1.0 - f) <= f) { pane = true; soft = false; view = v; scene = viewToScene(v); gN = N; dir = reflect(-V, N); lm = vec2(0.0, unpack8(G.z).x); rough = 0.0; weight = f; }
    }
    vec4 o = vec4(0.0);
    if (weight > 0.002) { o.rgb = min(reflection(view, scene, gN, dir, lm, dith, rough, weight, soft), vec3(30.0)); o.a = max(-view.z, 0.01) * (pane ? -1.0 : 1.0); }          // a: how far away the mirror is, negative for a pane
#ifdef FAST_REFLECTIONS
    px.x >>= 1;
#endif
    imageStore(traceImg, px, o);
}
