// Sky maps, light colours and a 6-axis ambient cube
#define FULL_SIZE
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
#include "/lib/atmosphere.glsl"
#include "/lib/skymap.glsl"
#include "/lib/clouds.glsl"
#include "/lib/celestial.glsl"
#ifdef DIM_END
#include "/lib/endsky.glsl"
#endif
#ifdef DISTANT_HORIZONS
uniform sampler2D colortex8;
#endif
/* RENDERTARGETS: 4 */
layout(location = 0) out vec4 outSky;

#include "/lib/season.glsl"
float rainDim() { return mix(1.0, 0.035, rainStrength); }
vec3 warmth(float y) { return mix(vec3(1.22, 0.86, 0.80), vec3(1.0), smoothstep(0.0, 0.32, y)); }   // graded golden hour
vec3 sunLight() {
    vec3 s = sunDirW;
    return lightTransmittance(s) * warmth(s.y) * sunlightScale * rainDim() * seasonLight();
}
vec3 moonLight() {
    float ph = 0.14 + 1.06 * pow(abs(float(moonPhase) / 4.0 - 1.0), 1.4);         // a full moon lights the way, a new moon leaves it to the stars
    return vec3(0.50, 0.70, 1.0) * moonlightScale * ph * smoothstep(0.0, 0.16, moonDirW.y) * rainDim();
}
vec3 clearSky(vec3 d) {
    vec3 s = sunDirW, m = moonDirW;
    vec3 c = vec3(0.0);
    if (s.y > -0.34) c += scatterSky(d, s) * sunlightScale * mix(vec3(1.0), warmth(s.y), smoothstep(-0.3, 0.0, s.y));
    if (m.y > -0.05) c += scatterSky(d, m) * moonlightScale * vec3(0.55, 0.72, 1.0) * 1.6;
    c += vec3(0.0010, 0.0018, 0.0042) * (1.0 + 0.8 * (1.0 - sat(d.y))) * 0.55;
    c *= mix(vec3(1.0), vec3(0.50, 0.64, 0.84), smoothstep(0.0, -0.40, d.y));     // haze below the horizon
    float g = luma(c);
    vec3 over = vec3(0.80, 0.92, 1.06) * mix(g, luma(vec3(0.5) * sat(s.y * 1.5 + 0.12)) * 1.1 + 0.0015, 0.6) * (0.75 + 0.35 * sat(d.y)) * 0.62;
    return mix(c, over, rainStrength * 0.92);
}
vec3 ambientTexel(vec3 n) {
    vec3 acc = vec3(0.0);
    const int N = 64;
    float ly = sat(lightDirW.y);
    vec3 ground = (lightCol * ly / PI + skyData(4) / PI * 0.8) * vec3(0.14, 0.13, 0.10);
    for (int i = 0; i < N; i++) {
        vec3 d = cosineDir(n, vec2((float(i) + 0.5) / float(N), fract(float(i) * 0.61803399)));
        vec4 m = textureLod(colortex4, skyMapUV(d, 1.0), 0.0); vec3 r = m.rgb;
#ifdef DIM_OW
        r *= 1.0 - m.a;                                 // without the lights of the night: they are there for mirrors
        r = mix(ground, r, smoothstep(-0.06, 0.02, d.y));
#endif
        acc += min(r, vec3(12.0));
    }
    return acc * PI / float(N) ;
}
#if defined DIM_OW && defined VOXEL_REFLECTIONS && defined COLORED_LIGHT
#define GROUND_PROBE
uniform usampler3D voxelSampler;
uniform sampler3D spriteTop;
uniform sampler2D atlasTex;
// what the player stands on, as a stand-in for ground that reflection rays cannot reach. a: how much it mirrors
vec4 groundBelow() {
    ivec3 p = ivec3(fract(cameraPosition) + eyeOffset() + vec3(VOXEL_DIM) * 0.5);
    for (; p.y >= 0; p.y--) {
        int id = int(texelFetch(voxelSampler, p, 0).r);
        if (id == ID_WATER) return vec4(0.02, 0.05, 0.07, 0.45);
        if (id == 0 || id == ID_PARTIAL || id == ID_LEAVES || (id >= ID_STAINED && id <= ID_PORTAL && id != ID_ICE)) continue;
        vec4 s = texelFetch(spriteTop, p, 0);
        if (s.x + s.y <= 0.0) continue;
        vec3 c = toLinear(textureLod(atlasTex, s.xy, 4.0).rgb * vec3(unpack8(s.z), unpack8(s.w).x));
        return vec4(c, id == ID_ICE ? 0.80 : id == VX_METAL || id == VX_GOLD ? 0.70 : 0.0);
    }
    return vec4(0.17, 0.155, 0.11, 0.0);
}
#endif
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    outSky = vec4(0.0, 0.0, 0.0, 1.0);
    if (px.y >= 1024) {
        if (px.y == 1027 && px.x == 8) {
            outSky = vec4(0.17, 0.155, 0.11, 0.0);
#ifdef GROUND_PROBE
            outSky = groundBelow();
            if (frameCounter > 12) outSky = mix(max(texelFetch(colortex4, px, 0), 0.0), outSky, 0.04);
#endif
            return;
        }
#ifdef DISTANT_HORIZONS
        if (px.y == 1027 && px.x == 9) {        // did the LODs end up in the depth buffer of the game? See lod.glsl. A few hundred pixels of the last frame tell, and as long as none of them shows a LOD the answer stays
            bool lost = false, own = false; vec2 q = vec2(hash12(vec2(frameCounter & 1023, 1.0)), hash12(vec2(frameCounter & 1023, 7.0)));
            for (int i = 0; i < 512; i++) {
                vec2 m = texelFetch(colortex8, ivec2(fract(q + float(i) * vec2(0.7548777, 0.5698403)) * renderSize * 0.5), 0).xy;
                if (m.y == 0.5) lost = true; else if (m.y == 1.0 && m.x > far * 1.5 && m.x < 5.0e4) own = true;
            }
            outSky.r = lost ? 1.0 : own ? 0.0 : step(0.5, texelFetch(colortex4, px, 0).r);
        }
#endif
        if (px.y != 1027 || px.x > 7) return;
        vec3 prev = texelFetch(colortex4, px, 0).rgb, c = vec3(0.0);
#if defined DIM_OW
        if (px.x == 0)      c = sunAngle < 0.5 ? sunLight() * smoothstep(0.0, 0.03, sunDirW.y) : moonLight();
        else if (px.x == 1) c = sunLight();
#elif defined DIM_END
        if (px.x <= 1)      c = vec3(1.0, 0.70, 0.62) * 5.1;
#endif
        if (px.x >= 2) {
            vec3 n = vec3(0.0);
            n[(px.x - 2) / 2] = (px.x & 1) == 0 ? 1.0 : -1.0;
            c = ambientTexel(n);
#if defined DIM_END
            c = c * 1.5 + vec3(0.05, 0.035, 0.09);
#endif
            if (frameCounter > 12) c = mix(c, sanitize(prev), 0.92);
        }
        outSky.rgb = sanitize(c);
        return;
    }
    vec4 last4 = texelFetch(colortex4, px, 0); vec3 last = last4.rgb; float shine = 0.0;           // shine: how much of the light is aurora and milky way
    // one sixteenth per frame in 16x16 tiles, so whole GPU waves skip together
    if ((((px.x >> 4) * 5 + (px.y >> 4) * 4) & 15) != ((frameCounter * 7) & 15) && frameCounter > 20) { outSky = last4; return; }
    float panel = px.y >= 512 ? 1.0 : 0.0;
    vec2 uv = (gl_FragCoord.xy - vec2(0.0, panel * 512.0) - 0.5) / (SKY_RES - 1.0);
    vec3 d = skyMapDir(uv);
#if defined DIM_NETHER
    outSky.rgb = toLinear(fogColor) * 0.8;
#elif defined DIM_END
    outSky.rgb = endSky(d, lightDirW, 0.5, panel > 0.5);
#else
    vec3 clear = clearSky(d), c = clear;
    if (panel > 0.5) {
        vec3 ld = lightDirW, amb = skyData(4) / PI;
        vec3 lc = skyData(0);
        vec3 ro = vec3(cameraPosition.x, max(cameraPosition.y, 64.0), cameraPosition.z), night = vec3(0.0);
#if AURORA > 0
        night += aurora(d, 0.5);
#endif
#ifdef MILKY_WAY
        if (sunDirW.y < 0.02 && d.y > 0.0) night += milkyWay(celestialSpace(d)).rgb * starlight() * smoothstep(0.02, -0.16, sunDirW.y) * (1.0 - rainStrength) * smoothstep(-0.02, 0.16, d.y);
#endif
        shine = luma(night) / max(luma(c + night), 1e-6); c += night;
#ifdef CIRRUS
        vec4 ci = cirrus(ro, d, ld, lc, amb);
        c = c * ci.a + ci.rgb;
#endif
#ifdef VOLUMETRIC_CLOUDS
        if (d.y > 0.01) {
            float hd;
            vec4 cl = marchClouds(ro, d, 20, fract(ign(gl_FragCoord.xy) + float((frameCounter >> 4) & 15) * 0.618034), ld, lc, amb, amb * 0.55, hd);
            float f = exp(-hd * 0.00011);
            c = mix(c, c * cl.a + cl.rgb, f);
        }
#endif
        c += rainbow(d, sunDirW) * luma(clear);
        c = sanitize(c);
        if (frameCounter > 12) { c = mix(c, sanitize(last), 0.80); shine = mix(shine, sat(last4.a), 0.80); }
    }
    outSky = vec4(sanitize(c), shine);
#endif
}
#endif
