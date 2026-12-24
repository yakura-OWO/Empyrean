// Half-resolution volumetric clouds with temporal accumulation
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex7, colortex8;
#define DEFERRED_STAGE
#include "/lib/depth.glsl"
#include "/lib/skymap.glsl"
#include "/lib/clouds.glsl"
#ifdef DISTANT_HORIZONS
const float SKY_LD = 3.0e4;             // colortex8 stores 6e4 for sky
#else
#define SKY_LD (far * 1.5)
#endif
/* RENDERTARGETS: 7 */
layout(location = 0) out vec4 outCloud;
void main() {
    outCloud = vec4(0.0, 0.0, 0.0, 1.0);
#if defined VOLUMETRIC_CLOUDS && defined DIM_OW
    bool vis = false;
    for (int i = 0; i < 9; i++) {
        vec2 o = (vec2(i % 3, i / 3) - 1.0) * 2.5 * texelSize;
        if (depth1(texcoord + o) >= SKY_D) { vis = true; break; }
    }
    if (!vis) return;
    vec3 rd = normalize(viewDirToScene(screenToView(vec3(texcoord, 1.0))));
    vec3 amb = skyData(4) / PI;
    float hd;
    int steps = CLOUD_STEPS;
    float dither = ditherT(gl_FragCoord.xy);
#ifdef MANY_FRAMES
    // freshly revealed pixels have no history to hide the dither: march them finer
    vec3 pe = reproject(rd * 2000.0, true);
    if (any(lessThan(pe.xy, vec2(0.0))) || any(greaterThan(pe.xy, vec2(1.0))) || textureLod(colortex8, inPart(pe.xy, 1.0), 0.0).r < SKY_LD) {
        dither = 0.5 + (dither - 0.5) * 0.25;       // nothing to average the noise with yet
        steps = max(steps, min(steps * 4, 72));   // capped: a fast turn reveals the whole sky at once
    } else if (restTile(gl_FragCoord.xy) && frameCounter > 8) {     // valid history: march every other frame
        float t = (cloudBase - cameraPosition.y) / rd.y;
        vec2 q = reproject(rd * clamp(t > 0.0 ? t * 1.15 : 20000.0, 300.0, 20000.0), false).xy + taaJitter(frameCounter);
        vec4 h = textureLod(colortex7, inPart(q, 1.0), 0.0);
        if (textureLod(colortex8, inPart(q, 1.0), 0.0).r > SKY_LD && !any(isnan(h))) { outCloud = h; return; }
    }
#endif
    vec4 c = marchClouds(cameraPosition, rd, steps, dither, lightDirW, skyData(0), amb, amb * 0.55, hd);
    if (c.a < 0.999) {     // aerial perspective
        float f = exp(-hd * 0.00011);
        c.rgb = mix(skyClear(rd) * (1.0 - c.a), c.rgb, f);
    }
    c.rgb = sanitize(c.rgb);
#ifdef MANY_FRAMES
    vec3 pp = reproject(rd * min(hd, 20000.0), hd > 9e5);
    pp.xy += taaJitter(frameCounter);
    if (pp.x > 0.0 && pp.y > 0.0 && pp.x < 1.0 && pp.y < 1.0) {
        vec4 h = textureLod(colortex7, inPart(pp.xy, 1.0), 0.0);
        float pd = textureLod(colortex8, inPart(pp.xy, 1.0), 0.0).r;
        if (pd > SKY_LD && frameCounter > 2 && !any(isnan(h))) c = mix(c, h, 0.88);
    }
#endif
    outCloud = c;
#endif
}
#endif
