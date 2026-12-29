// Translucents: forward-lit colour into colortex0, surface data for the composite pass into colortex3
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#ifdef VSH
#ifdef GB_DH
#include "/lib/lod.glsl"
flat out int lostDepth;
#endif
out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int bid;
flat out vec4 sprite;       // centre and half size in the atlas
#ifdef GB_WATER
in vec4 mc_Entity;
#endif
#if defined GB_WATER || defined GB_HANDWATER
in vec4 mc_midTexCoord;
#endif
#ifdef GB_HANDWATER
uniform int currentRenderedItemId;
#endif
void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = sat(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 0.03125) * 1.06667);
    tint = gl_Color;
    nrm = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    scenePos = viewToScene((gl_ModelViewMatrix * gl_Vertex).xyz);
#if defined GB_WATER
    bid = int(max(mc_Entity.x, 0.0) + 0.5);
#elif defined GB_DH
    bid = dhMaterialId == DH_BLOCK_WATER ? ID_WATER : 0;
#elif defined GB_HANDWATER
    bid = currentRenderedItemId > 0 && currentRenderedItemId < 256 ? currentRenderedItemId : 0;
#else
    bid = 0;
#endif
    sprite = vec4(0.0);
#if defined GB_WATER || defined GB_HANDWATER
    sprite = vec4(mc_midTexCoord.xy, abs(gl_MultiTexCoord0.xy - mc_midTexCoord.xy));
#endif
    gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
#ifdef GB_DH
    lostDepth = int(lodLostDepth());
    if (lostDepth > 0) gl_Position.z = lodDepth(scenePos, gl_Position.w);
#endif
    gl_Position = toPart(jittered(gl_Position));
}
#endif
#ifdef FSH
in vec2 uv;
in vec2 lm;
in vec4 tint;
in vec3 nrm;
in vec3 scenePos;
flat in int bid;
flat in vec4 sprite;
uniform sampler2D gtexture;
#ifdef GB_DH
flat in int lostDepth;                  // see lod.glsl
uniform sampler2D depthtex0;
#endif
#include "/lib/clouds.glsl"
#include "/lib/skymap.glsl"
#include "/lib/season.glsl"
#include "/lib/water.glsl"
#include "/lib/interact.glsl"
uniform sampler2D burstSampler;          // its last row: how the player moves, see shadowcomp1.glsl
// Small ripples right around the swimming player, too fine for the map: rings that crowd behind the back while one moves, slow ones at rest
vec2 bodyRipples(vec3 scene) {
#ifdef INTERACTION
    vec3 eye = -relativeEyePosition; vec2 d = scene.xz - eye.xz, m = texelFetch(burstSampler, ivec2((frameCounter & 1) * 2 + 1, 4), 0).xz; float r = length(d), v = min(length(m), 8.0); if (r > 7.0 || r < 0.05 || scene.y < eye.y - 1.70 || scene.y > eye.y + 0.45) return vec2(0.0);
    d /= r; float back = v < 0.3 ? 1.0 : mix(1.0, smoothstep(0.45, 0.85, dot(d, -m / v)), smoothstep(0.3, 2.0, v)), amp = mix(0.05, 0.85, smoothstep(0.3, 3.5, v)) * back * smoothstep(0.15, 0.45, r) * exp(-r * 0.24) * smoothstep(7.0, 4.5, r);
    float ph = r * 24.0 - frameTimeCounter * 11.0 + 1.3 * sin(atan(d.y, d.x) * 5.0 + frameTimeCounter * 1.7) * smoothstep(0.3, 2.0, r); return d * (sin(ph) + 0.45 * sin(ph * 1.83 + 1.1)) * amp;
#else
    return vec2(0.0);
#endif
}
#include "/lib/shadow.glsl"
#include "/lib/voxel.glsl"
#include "/lib/lighting.glsl"
#if defined GB_WATER && defined CONNECTED_BLOCKS && defined COLORED_LIGHT
#define SEAMLESS
#include "/lib/connected.glsl"
// does a pane reach out to this block
bool joins(ivec3 p) { int id = int(texelFetch(voxelSampler, p, 0).r); return id != 0 && id != ID_PARTIAL && id != ID_WATER; }
#endif

#if NETHER_PORTAL_STYLE == 1 && defined GB_WATER && defined COLORED_LIGHT
#define GATE
#ifdef DIM_NETHER
#define GATE_OVERWORLD
#define GATE_PLACE PLACE_OVERWORLD
#else
#define GATE_NETHER
#define GATE_PLACE PLACE_NETHER
#endif
#ifndef SEAMLESS
uniform usampler3D voxelSampler;
#endif
#include "/lib/gate.glsl"
// how many more blocks of the portal follow in this direction
int gateRun(ivec3 p, ivec3 s) { int n = 0; for (; n < 22; n++) { p += s; if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOXEL_DIM)) || texelFetch(voxelSampler, p, 0).r != uint(ID_PORTAL)) break; } return n; }
// The place behind a nether portal under a veil of energy, thick at the frame. swirl: two patterns that drift
vec3 gateWindow(vec3 N, vec3 d, vec2 swirl) {
    vec3 v = sceneToVoxel(scenePos), S = abs(N.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), F = S.zyx; ivec3 b = ivec3(floor(v)), si = ivec3(S);
    int left = gateRun(b, -si), wide = left + gateRun(b, si) + 1, low = gateRun(b, ivec3(0, -1, 0)), tall = low + gateRun(b, ivec3(0, 1, 0)) + 1; vec3 foot = vec3(b - si * left - ivec3(0, low, 0)), l = v - foot, w = mod(foot - vec3(VOXEL_DIM) * 0.5 + floor(cameraPosition), 1024.0);
    float x = dot(l, S), e = min(min(x, float(wide) - x), min(l.y, float(tall) - l.y)), rim = smoothstep(0.50, 0.0, e + (swirl.y - 0.5) * 0.40);
    vec3 o = vec3(x - floor(float(wide) * 0.5), l.y, dot(l, F)); d = normalize(d + (S * (swirl.x - 0.5) + vec3(0.0, swirl.y - 0.5, 0.0)) * mix(0.012, 0.20, rim));
    vec3 col = gateView(o, vec3(dot(d, S), d.y, dot(d, F)), GATE_PLACE, floor(vec2(hash12(w.xz + w.y * 7.0), hash12(w.zx + w.y * 3.0 + 31.0)) * 64.0) * 4.0);
    float m = smoothstep(0.45, 0.85, swirl.y); return mix(col, mix(vec3(0.16, 0.02, 0.60), vec3(0.90, 0.22, 1.0), smoothstep(0.35, 0.75, swirl.y)) * (0.35 + 1.0 * m) * mix(0.45, 1.0, rim), min(0.03 + 0.05 * m + (0.40 + 0.50 * m) * rim, 0.90)) * gateGain();
}
#endif

// Slime and honey: bubbles suspended at several depths. x: rims, y: inside
vec2 bubbles(vec2 q, vec2 slope) {
    vec2 o = vec2(0.0);
    for (int i = 0; i < 3; i++) {
        vec2 p = (q + slope * (0.10 + 0.22 * float(i))) * (2.6 + float(i) * 1.3) + float(i) * 5.1, c = floor(p);
        float h = hash12(c + 1.7);
        if (h < 0.68) continue;
        vec2 k = c + 0.3 + 0.4 * vec2(hash12(c + 9.1), hash12(c + 23.9));
        float r = 0.07 + 0.20 * fract(h * 7.0), l = length(p - k) / r, w = fwidth(l) + 0.12, f = exp(-float(i) * 0.45);
        vec2 d = (p - k) / r; o.x += smoothstep(w + 0.15, 0.0, abs(l - 0.82)) * f * (0.25 + 0.75 * smoothstep(0.0, 0.9, dot(d, vec2(-0.6, -0.8))));     // lit from one side
        o.y += smoothstep(1.0, 0.7, l) * f;
    }
    return min(o, 1.0);
}
// Water and glass live in separate layers so water stays visible through panes.
// Every target is alpha blended; alpha 0 leaves the other layer untouched.
/* RENDERTARGETS: 13,3,12,14 */
layout(location = 0) out vec4 outCol;       // glass colour, premultiplied by the blend unit
layout(location = 1) out vec4 outWater;     // normal, light map, mask
layout(location = 2) out vec4 outGlass;     // normal, light map, mask
layout(location = 3) out vec4 outDepth;     // water surface depth

void main() {
    CUT_OUTSIDE
    outWater = vec4(0.0); outGlass = vec4(0.0); outDepth = vec4(0.0);
    vec3 N = normalize(nrm), V = normalize(eyeOffset() - scenePos);
    vec3 wp = scenePos + cameraPosition;
#ifdef DISTANT_HORIZONS
#if defined GB_WATER
    if (bid == ID_WATER && lodDissolve(scenePos, gl_FragCoord.xy)) discard;
#elif defined GB_DH
    if (length(scenePos.xz) < far * 0.6 || (bid == ID_WATER && abs(N.y) < 0.5)) discard;   // no walls at LOD borders
#endif
#endif
    if (bid == ID_WATER) {
        if (dot(N, V) < 0.0) N = -N;        // seen from below: the game keeps the upward normal
        vec3 wN = N;
        if (abs(N.y) > 0.5) {
            wN = waterNormal(wp.xz + waveParallax(wp.xz, V, length(scenePos)), length(scenePos));
#ifdef GB_WATER
            vec3 sp = scenePos;
            if (length(scenePos) < 20.0) for (int i = 0; i < 3; i++) sp.xz = scenePos.xz + V.xz / max(abs(V.y), 0.25) * iaHeight(sp);      // the swell hides what is behind it
            vec2 sl = iaSlope(sp); float ih = iaHeight(sp);
            sl = sl * 1.35 + bodyRipples(sp);
            wN.xz -= sl * 1.25 / (1.0 + 1.9 * length(sl));
#endif
            wN.xz += rainRipple(wp.xz).xz * rainStrength * 0.12 * smoothstep(40.0, 6.0, length(scenePos)) * lm.y * (rainStrength > 0.01 ? openSky(underRoof(scenePos, N)) : 1.0);
            wN = normalize(wN);
            if (N.y < 0.0) wN = -wN;
        } else {    // falling water: scrolling ripples on the side faces
            vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N));
            vec3 w = waterWaves(vec2(dot(wp, T) * 2.0, wp.y * 1.2 + frameTimeCounter * 4.0), 8);
            wN = normalize(N - (T * w.y + vec3(0.0, w.z, 0.0)) * 0.35 * WAVE_HEIGHT);
        }
        float nv = dot(wN, V);
        if (nv < 0.03) wN = normalize(wN + V * (0.03 - nv));
        outCol = vec4(0.0);
        outWater = vec4(octEncode(wN), pack8(lm), 1.0);
        outDepth = vec4(gl_FragCoord.z, 0.0, 0.0, 1.0);
#ifdef GB_DH
        if (lostDepth == 0) outDepth.r += 1.0;          // combined depth, see common.glsl
#endif
        return;
    }
#if defined GB_WATER || defined GB_HANDWATER
    if (bid == ID_ICE) {        // shares the layer with water; a negative depth marks it
        outCol = vec4(0.0);
        if (texture(gtexture, uv).a > 0.80) {           // cracks of ice that is about to break: denser in the sprite. Seen through the surface like everything below
            vec3 E = skyData(4) * skyCurve(lm.y) + skyData(0) * cloudShadow(wp, lightDirW) * smoothstep(0.80, 0.96, lm.y) * 0.5 + minAmbient() + blockLightHue(scenePos, N) * blockCurve(lm.x) * 3.0; outCol = vec4(E / PI * vec3(0.80, 0.90, 0.96), 0.60);
        }
        outWater = vec4(octEncode(N), pack8(lm), 1.0);
        outDepth = vec4(-gl_FragCoord.z, 0.0, 0.0, 1.0);
        return;
    }
#endif
#ifdef GB_WEATHER
    if (snowyBiome < 0.5 && snowAmount() > 0.5) {       // winter where the game only knows rain: flakes that drift down on the same sheets
        vec3 fn = normalize(cross(dFdx(scenePos), dFdy(scenePos)) + 1e-9), side = normalize(cross(vec3(0.0, 1.0, 0.0), fn) + 1e-5); vec2 p = vec2(dot(wp, side), wp.y); float a = 0.0, d1 = length(scenePos);
        for (int i = 0; i < 3; i++) {
            float k = float(i), s = 2.6 + k * 1.3; vec2 q = p * s + vec2(sin(frameTimeCounter * (0.5 + 0.2 * k) + p.y * 0.6) * 0.5 + k * 7.3, frameTimeCounter * (1.1 + 0.35 * k) * s * 0.75), cl = floor(q); vec3 h = hash33(vec3(cl, k * 11.0 + floor(dot(wp, fn) * 2.0)));
            float r = length(q - cl - 0.25 - 0.5 * h.xy), R = (0.016 + 0.018 * h.z) * s * 0.6; a = max(a, smoothstep(R, R * 0.35, r) * step(h.z, 0.62));
        }
        a *= tint.a * smoothstep(0.5, 2.0, d1) * 0.85; if (a < 0.02) discard;
        vec3 E = skyData(4) * skyCurve(lm.y) + skyData(0) * cloudShadow(wp, lightDirW) * lm.y * 0.5 + minAmbient() + blockLightHue(scenePos, vec3(0.0, 1.0, 0.0)) * blockCurve(lm.x) * 3.0; outCol = vec4(E / PI * vec3(0.92, 0.96, 1.0), a); return;
    }
    if (snowyBiome < 0.5) {     // short faint drops instead of the blue vanilla sheets
        float x = uv.x * 11.0, c = floor(x), h = hash12(vec2(c, 3.0)), y = uv.y * 8.5 + h * 9.0;
        float g = hash12(vec2(c, floor(y))), f = fract(y), w = max(0.055, fwidth(x) * 0.8);
        float m = smoothstep(w, 0.0, abs(fract(x) - 0.2 - 0.6 * g)) * 0.055 / w * step(0.66, g) * smoothstep(0.0, 0.25, f) * smoothstep(0.95, 0.45, f);
        m *= tint.a * smoothstep(0.8, 3.5, length(scenePos));
        if (m < 0.004) discard;
        vec3 E = skyData(4) * skyCurve(lm.y) + skyData(0) * cloudShadow(wp, lightDirW) * lm.y * phaseHG(dot(-V, lightDirW), 0.6) * 2.0
               + minAmbient() + blockLightHue(scenePos, vec3(0.0, 1.0, 0.0)) * blockCurve(lm.x) * 3.0;
        outCol = vec4(E / PI * vec3(0.95, 1.02, 1.12), m * 0.50);
        return;
    }
#endif
#ifdef GB_DH
    if (lostDepth == 0 && texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r < 1.0) discard;        // DH has its own depth buffer
    vec4 c = tint;
#else
#ifdef SEAMLESS
    vec2 tuv = uv, gx = dFdx(uv) * drawScale, gy = dFdy(uv) * drawScale;
    bool rim = false;
    if (bid >= ID_STAINED && bid <= ID_GLASS) {
        vec2 qs = quadSize(uv, scenePos, sprite.zw);
        rim = min(qs.x, qs.y) < 0.3;            // narrow edge of a pane: its sprite does not line up with the block
        // the post in the middle of a pane is as narrow, but it stands well inside the block and shows the glass itself, not its edge
        vec3 pv = sceneToVoxel(scenePos), nr = round(N); bool frame1 = false;
        if (rim && abs(N.y) < 0.5 && abs(fract(dot(pv, abs(nr)) + 0.5) - 0.5) > 0.2) {
            rim = false;
            if (inVoxel(pv)) {          // where a row of panes ends, the post closes the frame
                ivec3 p0 = ivec3(floor(pv - N * 0.02)), i1 = ivec3(nr), i2 = ivec3(nr.z, 0, nr.x); bool a = joins(p0 + i2), b = joins(p0 - i2);
                frame1 = a != b && dot(pv - vec3(p0) - 0.5, vec3(i2)) * (a ? -1.0 : 1.0) > 0.0 || (joins(p0 - i1) && !joins(p0 + i1) && !(a && b));
            }
        }
        if (frame1) { tuv = sprite.xy - vec2(sprite.zw.x * 7.5, 0.0); gx = gy = vec2(0.0); }           // the post shows two of the sixteen columns: from its middle out to the first one
        else if (rim) {
            vec3 v = sceneToVoxel(scenePos + N * 0.3);
            if (abs(N.y) > 0.5 && inVoxel(v) && texelFetch(voxelSampler, ivec3(v), 0).r == uint(bid)) discard;      // inside a stack of panes
            tuv = sprite.xy; gx = gy = vec2(0.0);
        } else tuv = connectedUV(uv, scenePos, N, bid, true, vec2(0.0));
    }
    vec4 c = textureGrad(gtexture, tuv, gx, gy) * tint;
    if (rim) c = bid == ID_GLASS ? vec4(0.72, 0.86, 0.88, 0.10) : vec4(c.rgb, 0.38);       // as faint as the pane itself: its own sprite is a nearly opaque bar
#else
    vec4 c = texture(gtexture, uv, log2(drawScale)) * tint;
#endif
#endif
    if (c.a < 0.02 && bid != ID_GLASS) discard;     // clear panes still reflect
    vec3 alb = toLinear(c.rgb);
    Surface s;
    s.albedo = alb; s.N = N; s.roughness = 0.04; s.F0 = vec3(0.04); s.metal = 0.0;
    s.emission = bid == ID_PORTAL ? 0.55 : 0.0; s.sss = 0.25; s.lm = lm;
#ifdef GB_WEATHER
    s.N = vec3(0.0, 1.0, 0.0); s.roughness = 0.6; s.sss = 1.0;
#endif
#if defined GB_WATER || defined GB_HANDWATER
    bool jelly = bid == ID_SLIME || bid == ID_HONEY;
    if (jelly) {
        vec3 T = normalize(cross(abs(N.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), N) + 1e-5), B = cross(N, T), p = wp;
#ifdef GB_HANDWATER
        vec2 l = (uv - sprite.xy) / max(sprite.zw, vec2(1e-6)) * 0.5; p = T * l.x + B * l.y;
#endif
        vec2 q = vec2(dot(p, T), dot(p, B)), b = bubbles(q, -vec2(dot(V, T), dot(V, B)) / max(dot(V, N), 0.35));
        vec3 mean = toLinear(textureLod(gtexture, sprite.xy, 4.0).rgb * tint.rgb);
        s.albedo = mix(mean, alb, 0.22) * (1.0 + 0.35 * b.x - 0.10 * b.y) + b.x * 0.05;
        vec2 t = vec2(0.02, 0.013) * frameTimeCounter * (bid == ID_HONEY ? 0.3 : 1.0);
        vec2 n = textureLod(noisetex, q / 11.0 + t, 0.0).rg + textureLod(noisetex, q / 6.0 - t, 0.0).ga * 0.5 - 0.75;
        N = normalize(N + (T * n.x + B * n.y) * 0.16);       // soft, slowly wobbling skin
        s.N = N; s.sss = 1.0; s.roughness = 0.03;
        c.a = 0.42 + 0.12 * b.x;
    }
#endif
#ifdef GB_HANDWATER
    ownHand = true;
#endif
    vec3 sh = shadowHard(scenePos + N * 0.06) * cloudShadow(wp, lightDirW);
    if (shadowFade(scenePos) >= 1.0) sh = vec3(smoothstep(0.8, 0.95, lm.y));
    vec3 col = shadeDiffuse(s, scenePos, V, sh, 1.0 - luma(sh), vec3(0.0), 1.0);
#ifdef GB_WEATHER
    outCol = vec4(col, c.a * (snowyBiome > 0.5 ? 0.85 : 0.30));
    if (true) return;
#endif
    if (bid == ID_PORTAL) {     // swirling energy
        vec2 q = vec2(dot(wp, normalize(cross(vec3(0.0, 1.0, 0.0), N) + 1e-4)), wp.y);
        float n = textureLod(noisetex, q * 0.11 + vec2(0.02, -0.05) * frameTimeCounter, 0.0).r;
        float m = textureLod(noisetex, q * 0.23 + n * 0.4 - vec2(0.03, 0.02) * frameTimeCounter, 0.0).a;
        col = mix(vec3(0.16, 0.02, 0.60), vec3(0.90, 0.22, 1.0), smoothstep(0.35, 0.75, m)) * (0.4 + 5.0 * smoothstep(0.45, 0.85, m)) * EMISSION_STRENGTH;
        c.a = 0.80;
#ifdef GATE
        vec3 e = abs(sceneToVoxel(scenePos) / vec3(VOXEL_DIM) - 0.5) * 2.0; float seen = 1.0 - smoothstep(0.75, 0.90, max(e.x, max(e.y, e.z)));          // beyond the map of blocks nobody knows where the portal ends
        if (seen > 0.0) { col = mix(col, gateWindow(N, -V, vec2(n, m)), seen); c.a = mix(0.80, 1.0, seen); }
#endif
    }
    float alpha = c.a;
    outCol = vec4(col, alpha);
    float kind = bid == ID_SLIME ? 0.5 : bid == ID_HONEY ? 0.6 : bid == ID_PORTAL ? 0.8 : 0.0;
    outGlass = vec4(octEncode(N), pack8(vec2(lm.y, kind)), 1.0);
}
#endif
