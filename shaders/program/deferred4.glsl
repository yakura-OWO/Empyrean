// Opaque lighting and sky
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2, colortex7, colortex8, colortex11, traceSampler;
#define DEFERRED_STAGE
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/celestial.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#ifdef DIM_END
#include "/lib/endsky.glsl"
#endif
#ifdef DISTANT_HORIZONS
#define BORDER_START 0.80
#else
#define BORDER_START 0.72
#endif
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;

vec4 upsampleGI(float ld, vec3 gN) {
    vec2 hs = floor(viewSize * 0.5), q = texcoord * hs - 0.5, f = fract(q);
    ivec2 b = ivec2(floor(q));
    vec4 s = vec4(0.0); float ws = 0.0;
    for (int i = 0; i < 4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1), c = clamp(b + o, ivec2(0), ivec2(hs) - 1);
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y) + 0.02;
        float z = texelFetch(colortex8, c, 0).x;
        vec3 n = octDecode(unpack8(texelFetch(colortex2, c * 2, 0).w));
        w *= exp(-abs(z - ld) / (0.02 * ld + 0.05)) * pow4(sat(dot(n, gN))) + 1e-5;
        s += texelFetch(colortex11, c, 0) * w; ws += w;
    }
    return s / ws;
}
vec3 renderSky(vec3 rd) {
    float dth = ditherT(gl_FragCoord.xy);
#if defined DIM_NETHER
    return skyClear(rd);
#elif defined DIM_END
    return endSky(rd, lightDirW, dth, true);
#else
    vec3 c = skyClear(rd);
    vec3 ld = lightDirW, sd = sunDirW;
    vec3 ext = vec3(0.0);
    float night = smoothstep(0.02, -0.16, sd.y) * (1.0 - rainStrength);
    float hz = smoothstep(-0.02, 0.16, rd.y);
    vec4 moon = moonDisc(rd, moonDirW);
    if (night > 0.0) ext += nightSky(rd) * night * hz * (1.0 - moon.a);
    ext += moon.rgb * moon.a * smoothstep(-0.03, 0.06, rd.y) * (1.0 - rainStrength) * mix(0.22, 1.0, night);
    ext += sunDisc(rd, sd, skyData(1)) * smoothstep(-0.035, -0.015, rd.y) * (1.0 - rainStrength);
#if AURORA > 0
    ext += aurora(rd, dth);
#endif
    c += ext;
#ifdef CIRRUS
    vec4 ci = cirrus(cameraPosition, rd, ld, skyData(0), skyData(4) / PI);
    c = c * ci.a + ci.rgb;
#endif
#ifdef VOLUMETRIC_CLOUDS
    vec4 cl = textureLod(colortex7, inPart(texcoord, 1.0), 0.0);
    c = c * cl.a + cl.rgb;
#endif
    c += rainbow(rd, sd) * luma(skyClear(rd));
    return c;
#endif
}
void main() {
    float d = depth0(ivec2(gl_FragCoord.xy));
    vec3 view = screenToView(vec3(texcoord, d));
    vec3 rd = normalize(viewDirToScene(view));
    if (d >= SKY_D) { outCol = vec4(sanitize(renderSky(rd)), 1.0); return; }

    vec4 A = texelFetch(colortex1, ivec2(gl_FragCoord.xy), 0);
    vec4 B = texelFetch(colortex2, ivec2(gl_FragCoord.xy), 0);
    vec2 a0 = unpack8(A.x), a1 = unpack8(A.y), a3 = unpack8(A.w), b0 = unpack8(B.z);
    vec3 scene = viewToScene(view), gN = octDecode(unpack8(B.w));
    bool hand = d < 0.56;
    Surface s;
    s.albedo = toLinear(vec3(a0, a1.x));
    s.N = octDecode(B.xy);
    s.roughness = max(sq(1.0 - b0.x), 0.002);
    s.metal = b0.y > 0.898 ? 1.0 : 0.0;
    s.F0 = mix(vec3(max(b0.y, 0.02)), s.albedo, s.metal);
    s.emission = a1.y;
    s.sss = hand ? 0.0 : a3.x / 0.94;
    s.lm = unpack8(A.z);

    float ao = a3.y; vec3 gi = vec3(0.0);
#ifdef SSGI
    if (!hand && d < 1.0) {
        vec4 g = upsampleGI(-view.z, gN);
        gi = g.rgb * GI_STRENGTH;
        ao *= pow(mix(0.10, 1.0, sat(g.a)), AO_STRENGTH);
    }
#endif
    if (s.sss < 0.9) {      // plants carry a made-up normal
        // The ambient light above hardly changes with a small tilt, which left relief flat wherever the sun does not reach.
        // Most of it comes from above and from the sunny side of the sky.
        vec3 from = normalize(vec3(lightDirW.x * 0.6, 0.8, lightDirW.z * 0.6));
        float relief = clamp(1.0 + 1.5 * dot(s.N - gN, from), 0.35, 1.7);
        ao *= relief; gi *= relief;
    }
    vec3 sh = vec3(0.0); float thick = 100.0;
#ifndef DIM_NETHER
    vec3 L = lightDirW;
    float ndl = dot(s.N, L), gndl = dot(gN, L);
    float fade = shadowFade(scene);
    vec2 nz = vec2(ditherT(gl_FragCoord.xy), ditherT(gl_FragCoord.yx + 71.0));     // evenly spread noise settles faster under TAA than white noise
    if ((ndl > 0.0 && gndl > -0.01) || s.sss > 0.0) {
        bool plant = s.sss > 0.9;       // crossed quads: push towards the light, not along the fake normal
        sh = vec3(1.0);
        if (fade < 1.0) sh = shadowSoft(plant ? scene + L * 0.28 : scene, plant ? L : gN, gndl, nz, thick);
        if (gndl <= 0.0) sh = vec3(0.0);
#ifdef DIM_OW
        float lmS = smoothstep(0.80, 0.96, s.lm.y);
#else
        float lmS = 1.0;
#endif
        sh = mix(sh, vec3(lmS), fade);
        thick = mix(thick, 2.0 * (1.0 - lmS) + 0.4, fade);
        float cs = cloudShadow(scene + cameraPosition, L);
        sh *= cs; thick += (1.0 - cs) * 1.6;
    }
#endif
    vec3 col = shadeDiffuse(s, scene, -rd, sh, thick, gi, ao);
    col += max(texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb, 0.0);
#if defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
    if (d < 1.0 && crystalKind(b0.y, a3.x / 0.94) >= 0) { vec4 c = texelFetch(traceSampler, ivec2(gl_FragCoord.xy), 0); col = col * c.a + c.rgb; }          // what shines through, see crystals.glsl
#endif
#if defined BORDER_FOG && defined DIM_OW
    float bf = smoothstep(BORDER_START, 0.99, length(scene.xz) / viewFar);
    if (bf > 0.0) {
        vec3 sky = skyClear(normalize(vec3(rd.x, max(rd.y, 0.015), rd.z)));
        col = mix(col, sky, bf * smoothstep(0.2, 0.7, s.lm.y + float(eyeBrightnessSmooth.y) / 240.0));
    }
#endif
    outCol = vec4(sanitize(col), 1.0);
}
#endif
