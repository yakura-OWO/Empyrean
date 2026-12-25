// Water volume, refraction, mirrors (traced in reflections.glsl), fog resolve
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2, colortex3, colortex10, colortex12, colortex13, colortex14, traceSampler;
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#include "/lib/mirror.glsl"
#if defined REFLECTIONS && defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
#define TRACE_VOXELS
#include "/lib/voxeltrace.glsl"
#endif
#ifndef UPSCALER
/* RENDERTARGETS: 0 */
#else
/* RENDERTARGETS: 0,15 */
layout(location = 1) out vec4 outMove;          // where it was one frame ago, seen from where it is now
#endif
layout(location = 0) out vec4 outCol;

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
vec3 cheapReflection(vec3 dir, vec2 lm) {       // surfaces behind a pane
#ifdef DIM_OW
    return skyReflect(dir) * smoothstep(0.35, 0.92, lm.y);
#else
    return skyReflect(dir);
#endif
}
// the trace that belongs to this pixel, or to the one beside it
vec4 traceAt(ivec2 px) {
#ifdef FAST_REFLECTIONS
    px.x >>= 1;
#endif
    return texelFetch(traceSampler, px, 0);
}
// the traced mirror at this pixel. Where another one had its turn: the mean of the four around it, above all of those at the same distance
vec3 traced(ivec2 px, float dist, vec3 dir, vec2 lm) {
#ifdef FAST_REFLECTIONS
    if (((px.x + px.y + frameCounter) & 1) == 0) { vec4 c = texelFetch(traceSampler, ivec2(px.x >> 1, px.y), 0); if (c.a * dist > 0.0) return c.rgb; }
    vec4 s = vec4(0.0); ivec2 mx = ivec2(viewSize) - 1;
    for (int i = 0; i < 4; i++) {
        ivec2 q = clamp(px + ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1))[i], ivec2(0), mx); vec4 c = texelFetch(traceSampler, ivec2(q.x >> 1, q.y), 0);
        if (c.a * dist > 0.0) s += vec4(c.rgb, 1.0) / (0.004 + abs(c.a / dist - 1.0));
    }
    return s.a > 0.0 ? s.rgb / s.a : cheapReflection(dir, lm);
#else
    vec4 c = texelFetch(traceSampler, px, 0); return c.a * dist > 0.0 ? c.rgb : cheapReflection(dir, lm);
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
#ifdef UPSCALER
    outMove = vec4(-moved(texcoord, d0), 0.0, 1.0);
#endif
    vec3 v0 = screenToView(vec3(texcoord, d0));
    vec3 s0 = viewToScene(v0), rd = normalize(viewDirToScene(v0)), V = -rd;
    vec3 col = texelFetch(colortex0, px, 0).rgb;
    float dith = ditherT(gl_FragCoord.xy + 31.0);
    vec3 rqDir = vec3(0.0), rqWeight = vec3(0.0); vec2 rqLm = vec2(0.0); float rqDist = 1.0;          // the mirror, and how much of it is seen

    vec4 W = texelFetch(colortex3, px, 0);
    vec4 G = texelFetch(colortex12, px, 0), tintL = texelFetch(colortex13, px, 0);
    float dws = texelFetch(colortex14, px, 0).r, dw = abs(dws);      // negative: clear ice
    bool isWater = W.a > 0.5 && dw < d1 + 1e-7;
    bool waterFirst = isWater && dw <= d0 + 1e-6;       // nothing translucent in front of the water
    bool isGlass = G.a > 0.5 && d0 < d1 && !waterFirst && !isGate(unpack8(G.z).y);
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
                dr = dq; col = textureLod(colortex0, inPart(q.xy), 0.0).rgb;
                path = dr >= SKY_D ? 64.0 : distance(viewToScene(screenToView(vec3(q.xy, dr))), s0);
                if (waterFirst) { vec4 t = textureLod(colortex13, inPart(q.xy), 0.0); col = col * (1.0 - t.a) + t.rgb; }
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
        rqDir = reflect(rd, N); rqLm = lm; rqWeight = vec3(f); rqDist = -v0.z;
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
            if (dq > dw) { uv1 = ruv; dr = dq; col = textureLod(colortex0, inPart(ruv), 0.0).rgb;
                if (waterFirst) { vec4 t = textureLod(colortex13, inPart(ruv), 0.0); col = col * (1.0 - t.a) + t.rgb; } }
        }
#endif
        // light scattering inside deep water softens what lies far below; shallow ground stays sharp
        if (!under && dr < SKY_D && linDepth(dw) < 96.0 && linDepth(dr) - linDepth(dw) > 5.2) {
            float zr = linDepth(dr), soft = min(max(zr - linDepth(dw) - 5.0, 0.0) * 0.012, 0.07);
            vec2 rad = vec2(1.0 / aspectRatio, 1.0) * soft / zr * gbufferProjection[1][1] * 0.5;
            float a0 = dith * TAU, lod = clamp(log2(max(rad.y * viewSize.y * 0.45, 1.0)), 0.0, 3.0); vec3 acc = col; float w = 1.0;
            for (int i = 0; i < 5; i++) {
                float an = a0 + float(i) * 2.3999632, r = sqrt((float(i) + 0.5) / 5.0);
                vec2 q = uv1 + vec2(cos(an), sin(an)) * r * rad;
                if (depth1(q) > dw) { acc += textureLod(colortex0, inPart(q, lod), lod).rgb; w += 1.0; }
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
        float F = waterFresnel(max(dot(N, V), 0.0), under) * (1.0 - 0.75 * falls);
        col *= 1.0 - F;
        if (under) {        // daylight gathered by the waves overhead
            vec3 rt = refract(rd, N, 1.333);
            if (dot(rt, rt) > 0.5) { float g = sat(dot(rt, L)); col += lc * sh * vec3(0.55, 0.90, 1.0) * (0.10 * pow4(g) + 1.6 * pow(g, 90.0)) * (1.0 - F); }
        }
        rqDir = waterMirror(V, N); rqLm = lm; rqWeight = vec3(F); rqDist = dist;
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
            float nv = max(dot(N, V), 0.0);
            // relief that leans away would count as seen edge-on and light up as white lines; it is mostly hidden in reality
            if (metal < 0.5) nv = max(nv, dot(gN, V));
            vec3 f = solidMirror(b0, metal, F0, a, nv) * cut;
            col *= 1.0 - f * (1.0 - metal);          // reflected light replaces, not adds
            rqDir = reflect(-V, N); rqLm = unpack8(A.z); rqWeight = f * unpack8(A.w).y; rqDist = -v0.z;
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
            if (!isWater && depth1(q) > d0) col = mix(col, textureLod(colortex0, inPart(clamp(q, 0.002, 0.998), 3.0), clamp(log2(40.0 * drawScale * th / max(-vG.z, 0.5)), 0.0, 4.0)).rgb, 0.85);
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
        // the pane or what is behind it, see reflections.glsl: only one of the two was traced
        vec3 R = reflect(-V, N); vec4 own = traceAt(px); bool pane = own.a < 0.0; vec2 plm = vec2(0.0, gd.x);
        col += (pane ? traced(px, v0.z, R, plm) : cheapReflection(R, plm)) * f;
        if (luma(rqWeight) > 0.002) col += (pane ? cheapReflection(rqDir, rqLm) : traced(px, rqDist, rqDir, rqLm)) * rqWeight;
    } else if (luma(rqWeight) > 0.002) col += traced(px, rqDist, rqDir, rqLm) * rqWeight;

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
