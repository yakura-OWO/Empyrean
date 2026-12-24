// Half-resolution volumetric light: god rays, height fog, underwater shafts, torch glow
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
#include "/lib/depth.glsl"
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/smoke.glsl"
#ifdef DISTANT_HORIZONS
#define FOG_TAIL 1
#else
#define FOG_TAIL 0
#endif
const bool colortex0MipmapEnabled = true;            // for reflections.glsl and composite1, which come next
/* RENDERTARGETS: 10 */
layout(location = 0) out vec4 outFog;
void main() {
    outFog = vec4(0.0, 0.0, 0.0, 1.0);
#ifdef VOLUMETRIC_FOG
    ivec2 fp = min(ivec2(gl_FragCoord.xy) * 2, ivec2(viewSize) - 1);
    float d = depth0(fp);
    vec3 scene = viewToScene(screenToView(vec3((vec2(fp) + 0.5) * texelSize, d)));
    vec3 o = eyeOffset(), ray = scene - o;
    float len = length(ray); vec3 rd = ray / len;
    bool water = isEyeInWater == 1;
#if defined DIM_NETHER
    float maxD = 128.0;
#elif defined DIM_END
    float maxD = 192.0;
#else
    float maxD = water ? 64.0 : 420.0;
#endif
#ifdef DISTANT_HORIZONS
    float tail = d >= SKY_D || water ? 0.0 : len - maxD;      // LODs beyond the marched range: one extra segment
#endif
    len = min(d >= SKY_D ? 1e6 : len, maxD);
    float dither = ditherT(gl_FragCoord.xy), pt = 0.0;
    float eyeSky = float(eyeBrightnessSmooth.y) / 240.0;
    vec3 ld = lightDirW, lc = skyData(0);
    float mu = dot(rd, ld);
    vec3 T = vec3(1.0), L = vec3(0.0);
#if defined DIM_OW
    float phase = mix(phaseHG(mu, 0.72), phaseHG(mu, 0.20), 0.55);
    vec3 amb = skyData(4) / PI * mix(0.10, 1.0, eyeSky * eyeSky);
    float mist = smoothstep(0.42, 0.02, abs(sunDirW.y)) * 1.1 + 0.50;
    float baseD = 0.00052 * FOG_DENSITY * (mist + rainStrength * 5.0);
    if (water) phase = mix(phaseHG(mu, 0.80), phaseHG(mu, 0.2), 0.5);
#elif defined DIM_END
    float phase = mix(phaseHG(mu, 0.6), 0.08, 0.5);
    vec3 amb = skyData(4) / PI * 0.6;
#else
    vec3 amb = toLinear(fogColor); amb = mix(vec3(luma(amb)), amb, 0.75) * 0.9 + vec3(0.0085, 0.0068, 0.0062);      // smoke in the colour of the biome
#endif
    // on the shadow map and in the voxel grid the ray is a straight line too
    vec3 sc0 = shadowClip(o), scd = mat3(shadowProjection) * (mat3(shadowModelView) * rd);
#ifdef COLORED_LIGHT
    vec3 vx0 = sceneToVoxel(o);
#endif
#ifdef DIM_OW
    // Where the water ends above us: every block of it takes one level of sky light. Without any of that, the height of the sea has to do
    float surfaceY = cameraPosition.y + (1.0 - eyeSky) * 15.0; surfaceY = mix(max(surfaceY, 62.9), surfaceY, smoothstep(0.0, 0.15, eyeSky));
#endif
    float cs = 1.0;
    for (int i = 0; i < VL_STEPS + FOG_TAIL; i++) {
        float x = (float(i) + dither) / float(VL_STEPS);
        float t = len * x * sqrt(x);
        float x1 = float(i + 1) / float(VL_STEPS);
        float nt = len * x1 * sqrt(x1), dt = nt - pt; pt = nt;
#ifdef DISTANT_HORIZONS
        if (i == VL_STEPS) {
            if (tail <= 0.0) break;
            dt = tail; t = maxD + tail * 0.4; cs = 1.0;
        }
#endif
        vec3 p = o + rd * t, wp = p + cameraPosition;
        vec3 sig, S;
#if defined DIM_NETHER
        float n = textureLod(cloudNoise, (wp + vec3(0.0, -frameTimeCounter * 0.8, frameTimeCounter * 0.3)) / 90.0, 0.0).r;
        float low = exp(-max(wp.y - 32.0, 0.0) / 11.0), dens = (0.0014 + 0.0085 * smoothstep(0.38, 0.80, n)) * (1.0 + 1.2 * low) * FOG_DENSITY;
        sig = vec3(dens);
        S = (amb + vec3(0.150, 0.036, 0.007) * low * (0.35 + 1.1 * n)) * dens;          // lit from below, close over the lava sea
#elif defined DIM_END
        float n = textureLod(cloudNoise, (wp + vec3(frameTimeCounter * 0.9, 0.0, 0.0)) / 130.0, 0.0).r;
        float dens = (0.0075 * smoothstep(0.42, 0.8, n) * exp(-sq((wp.y - 48.0) / 20.0)) + 0.0002) * FOG_DENSITY;
        sig = vec3(dens);
        S = (lc * phase * (t < shadowDistance ? shadowHardClip(sc0 + scd * t) : vec3(1.0)) + amb) * dens;
#else
        if (water) {
            vec3 sh = t < shadowDistance ? shadowHardClip(sc0 + scd * t) : vec3(eyeSky);
            float depthBelow = max(surfaceY - wp.y, 0.0);
            sig = waterExt;
            S = waterScatter * (lc * sh * phase * 2.6 * exp(-waterExt * depthBelow * 0.8) + amb * 1.5 * exp(-waterExt * depthBelow * 0.9));      // bright under the surface, deep blue below
        } else {
            float h = wp.y - 63.0;
            float n = textureLod(cloudNoise, (wp + cloudWind() * 0.15) / vec3(210.0, 90.0, 210.0), 0.0).r;
            float dens = baseD * (exp(-max(h, 0.0) / 38.0) * (0.5 + 1.8 * smoothstep(0.3, 0.75, n)) + 0.22 * exp(-max(h, 0.0) / 220.0));
            vec3 ray0 = vec3(0.6, 1.4, 3.3) * 5.5e-5 * FOG_DENSITY;      // blue aerial perspective
            float far1 = shadowFade(p); vec3 sh = far1 < 1.0 ? mix(shadowHardClip(sc0 + scd * t), vec3(1.0), far1) : vec3(1.0);
            if (i % 3 == 0 && i < VL_STEPS) cs = cloudShadow(wp, ld);
            sh *= cs;
            sig = dens + ray0;
            S = (lc * sh * phase + amb) * dens + (lc * sh * 0.06 * (1.0 + mu * mu) + amb) * ray0;
        }
#endif
#ifdef COLORED_LIGHT
        if (LIGHT_GLOW > 0.0) {
            vec3 v = vx0 + rd * t;
            if (inVoxel(v)) {
                vec3 f = sampleFlood(v);
                #ifdef DIM_NETHER
                f *= 0.22;          // lava oceans would drown everything in glow
#endif
                S += f * (water ? 0.010 : 0.0035) * LIGHT_GLOW;
            }
        }
#endif
        vec3 st = exp(-sig * dt);
        L += T * S * (1.0 - st) / max(sig, vec3(1e-7));
        T *= st;
    }
    if (!water) showSmoke(o, rd, d >= SKY_D ? 1e6 : distance(scene, o), dither, skyData(4) / PI * 0.9 + lc * 0.06, L, T);
    outFog = vec4(sanitize(L), dot(T, vec3(1.0 / 3.0)));
#endif
}
#endif
