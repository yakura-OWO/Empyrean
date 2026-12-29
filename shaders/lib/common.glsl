#ifndef COMMON_GLSL
#define COMMON_GLSL
#include "/lib/settings.glsl"

uniform mat4 gbufferModelView, gbufferModelViewInverse, gbufferPreviousModelView;
uniform mat4 gbufferProjection, gbufferProjectionInverse, gbufferPreviousProjection;
uniform mat4 shadowModelView, shadowModelViewInverse, shadowProjection, shadowProjectionInverse;
uniform vec3 cameraPosition, previousCameraPosition, relativeEyePosition;       // the last one: from the eyes of the player to the camera
#define BURSTS 64           // table of the fireworks in the air, one column per colour of a burst. See particle_gs.glsl
#define LIT_NOTE ivec2(8, 4)  // its texel that says in which frame deferred4 ran last. See late.glsl
#define BURSTS_NEW 40       // the first ones hold sparks at full strength, the others those that fade
uniform vec3 sunPosition, moonPosition, shadowLightPosition;
uniform vec3 fogColor, skyColor;
uniform float viewWidth, viewHeight, aspectRatio, near, far;
uniform float frameTimeCounter, frameTime, rainStrength, wetness, sunAngle;
uniform float nightVision, blindness, darknessFactor, darknessLightFactor, screenBrightness;
uniform float snowyBiome;
uniform int frameCounter, worldTime, worldDay, moonPhase, isEyeInWater;
uniform int heldBlockLightValue, heldBlockLightValue2, heldItemId, heldItemId2;
uniform ivec2 eyeBrightnessSmooth;
// Combined depth: [0,1) vanilla, [1,2) = 1 + Distant Horizons depth, SKY_D = nothing drawn.
// Vanilla geometry always wins over the LODs, so the combined value still sorts correctly.
#ifdef DISTANT_HORIZONS
uniform mat4 dhProjectionInverse;
uniform int dhRenderDistance;
#define SKY_D 2.0
#define viewFar float(dhRenderDistance)
#else
#define SKY_D 1.0
#define viewFar far
#endif
#define noSky(d) min(d, SKY_D - 0.00001)

#define PI 3.14159265359
#define TAU 6.28318530718
// With drawScale below 1 everything up to composite1 only covers the lower left part of the screen, renderSize pixels large. composite2 puts
// several of these frames together to one picture of outSize. viewSize: whichever the pass works on. Positions on the screen stay 0..1 over the
// whole view everywhere; only where a texture is read with them, inPart() has to lead the way
#define outSize vec2(viewWidth, viewHeight)
// The mod Super Resolution (DLSS, FSR, XeSS) does this instead of composite2 when it is in use, see superresolution.v3.json. It then says how large
// the frames are and by which part of a pixel each of them is moved
#ifdef SR_ENABLE
#if SR_ENABLE == 1 && SR_SHOULD_APPLY_SCALE == 1
#define UPSCALER
#endif
#endif
#ifdef UPSCALER
uniform vec2 SRScaledViewportSize, SRJitterOffset;
#define drawScale SR_RENDER_SCALE_FACTOR
#define renderSize SRScaledViewportSize
#else
#define drawScale RENDER_SCALE
#define renderSize (drawScale < 1.0 ? floor(outSize * (drawScale * 0.5) + 0.01) * 2.0 : outSize)
#endif
#if defined TAA || defined UPSCALER
#define MANY_FRAMES         // what is seen is made of several frames: noise may change from one to the next
#endif
#ifdef FULL_SIZE
#define viewSize outSize
#else
#define viewSize renderSize
#endif
#define texelSize (1.0 / viewSize)

float sat(float x) { return clamp(x, 0.0, 1.0); }
vec2  sat(vec2 x)  { return clamp(x, 0.0, 1.0); }
vec3  sat(vec3 x)  { return clamp(x, 0.0, 1.0); }
float sq(float x)  { return x * x; }
vec3  sq(vec3 x)   { return x * x; }
float pow4(float x) { x *= x; return x * x; }
float pow5(float x) { float y = x * x; return y * y * x; }
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float linstep(float a, float b, float x) { return sat((x - a) / (b - a)); }
float remap(float v, float a, float b, float c, float d) { return c + (v - a) * (d - c) / (b - a); }
vec3 toLinear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 toSrgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
vec3 sanitize(vec3 c) { return (any(isnan(c)) || any(isinf(c))) ? vec3(0.0) : clamp(c, 0.0, 6.0e4); }
mat2 rot(float a) { float s = sin(a), c = cos(a); return mat2(c, s, -s, c); }

// ---- Noise ----
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
float ditherT(vec2 p) {
#ifdef MANY_FRAMES
    p += 5.588238 * float(frameCounter & 63);
#endif
    return ign(p);
}
float hash12(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
// Number of a cell within the pattern. A plain mod(n, n) may give n instead of 0 on the graphics card, which changes the cells at the wrap
float cellOf(float c, float n) { return mod(c + 0.5, n) - 0.5; }
vec2 cellOf(vec2 c, vec2 n) { return mod(c + 0.5, n) - 0.5; }
vec3 cellOf(vec3 c, vec3 n) { return mod(c + 0.5, n) - 0.5; }
vec3 hash33(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yxx) * p.zyx);
}
// Alternating 8x8 tiles: half of the screen per frame, coherent enough for whole GPU waves to skip work
bool restTile(vec2 p) { ivec2 t = ivec2(p) >> 3; return ((t.x + t.y + frameCounter) & 1) == 0; }
uint pcg(inout uint s) {
    s = s * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
float rnd(inout uint s) { return float(pcg(s)) * (1.0 / 4294967296.0); }
uint seed(uvec2 p) {
#ifdef MANY_FRAMES
    return p.x * 1973u + p.y * 9277u + uint(frameCounter & 1023) * 26699u + 1u;
#else
    return p.x * 1973u + p.y * 9277u + 1u;
#endif
}

#ifdef DISTANT_HORIZONS
// vanilla chunks dissolve into the LODs that are drawn behind them
bool lodDissolve(vec3 scenePos, vec2 frag) { return smoothstep(far - 28.0, far - 6.0, length(scenePos.xz)) > ditherT(frag); }
#endif

// ---- Packing ----
vec2 octEncode(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 s = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * s;
    return e * 0.5 + 0.5;
}
vec3 octDecode(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    float t = max(-n.z, 0.0);
    n.x += n.x >= 0.0 ? -t : t;
    n.y += n.y >= 0.0 ? -t : t;
    return normalize(n);
}
float pack8(vec2 v) { v = floor(sat(v) * 255.0 + 0.5); return (v.x + v.y * 256.0) / 65535.0; }
vec2 unpack8(float p) {
    float v = floor(p * 65535.0 + 0.5);
    float y = floor(v / 256.0);
    return vec2(v - y * 256.0, y) / 255.0;
}

// ---- Spaces ----  scene = player-relative world axes
vec3 projDiv(mat4 m, vec3 p) { vec4 h = m * vec4(p, 1.0); return h.xyz / h.w; }
vec2 inPart(vec2 uv, float lod) { return drawScale < 1.0 ? min(uv, 1.0 - 0.5 * exp2(lod) / renderSize) * renderSize / outSize : uv; }
vec2 inPart(vec2 uv) { return inPart(uv, 0.0); }
vec2 taaJitter(int f) {
#if defined UPSCALER
    return SRJitterOffset / renderSize;
#elif defined TAA
    if (drawScale < 1.0) return (fract(vec2(f & 31) * vec2(0.7548777, 0.5698403) + 0.5) - 0.5) / renderSize;       // more places: every pixel of the picture wants its own
    const vec2 h[8] = vec2[8](
        vec2(0.5, 0.3333), vec2(0.25, 0.6667), vec2(0.75, 0.1111), vec2(0.125, 0.4444),
        vec2(0.625, 0.7778), vec2(0.375, 0.2222), vec2(0.875, 0.5556), vec2(0.0625, 0.8889));
    return (h[f & 7] - 0.5) / renderSize;   // in UV units
#else
    return vec2(0.0);
#endif
}
// Where a vertex goes: moved a little every frame for TAA, then into the part of the screen in use
vec4 toPart(vec4 c) { if (drawScale < 1.0) { vec2 s = renderSize / outSize; c.xy = c.xy * s + (s - 1.0) * c.w; } return c; }
vec4 jittered(vec4 c) { c.xy += taaJitter(frameCounter) * 2.0 * c.w; return c; }
#define CUT_OUTSIDE if (drawScale < 1.0 && any(greaterThan(gl_FragCoord.xy, renderSize))) discard;
vec3 screenToView(vec3 s) {
    bool hand = s.z < 0.56; if (hand) s.z = (s.z - 0.5) / MC_HAND_DEPTH + 0.5;
    s.xy -= taaJitter(frameCounter);
#ifdef DISTANT_HORIZONS
    if (s.z >= 1.0) return projDiv(dhProjectionInverse, vec3(s.xy, s.z - 1.0) * 2.0 - 1.0);
#endif
    vec3 v = projDiv(gbufferProjectionInverse, s * 2.0 - 1.0);
    if (hand) v.xy *= gbufferProjection[1][1] * 0.70021;          // tan 35: the game draws the hand at 70 degrees, whatever the setting, a sprint or a zoom make of the world
    return v;
}
vec3 viewToScreen(vec3 v) {
    vec3 s = projDiv(gbufferProjection, v) * 0.5 + 0.5;
    s.xy += taaJitter(frameCounter);
    return s;
}
vec3 viewToScene(vec3 v) { return mat3(gbufferModelViewInverse) * v + gbufferModelViewInverse[3].xyz; }
vec3 sceneToView(vec3 s) { return (gbufferModelView * vec4(s, 1.0)).xyz; }
vec3 eyeOffset() { return gbufferModelViewInverse[3].xyz; }
vec3 viewDirToScene(vec3 d) { return mat3(gbufferModelViewInverse) * d; }
float linDepth(float d) {
#ifdef DISTANT_HORIZONS
    if (d >= 1.0) return -dhProjectionInverse[3][2] / (dhProjectionInverse[2][3] * (d * 2.0 - 3.0) + dhProjectionInverse[3][3]);
#endif
    float z = d * 2.0 - 1.0; return -(gbufferProjectionInverse[3][2] + 0.0) / (gbufferProjectionInverse[2][3] * z + gbufferProjectionInverse[3][3]);
}
// previous-frame screen position of a scene-space point (sky: treat as infinitely far)
vec3 reproject(vec3 scenePos, bool isSky) {
    vec3 p = scenePos + (isSky ? vec3(0.0) : cameraPosition - previousCameraPosition);
    vec4 v = isSky ? vec4(mat3(gbufferPreviousModelView) * p, 1.0) : gbufferPreviousModelView * vec4(p, 1.0);
    vec4 c = gbufferPreviousProjection * v;
    return c.w <= 0.0 ? vec3(-1.0) : c.xyz / c.w * 0.5 + 0.5;
}
// How far what is seen at uv, with the depth d, has moved over the screen since the last frame, by the movement of the camera
vec2 moved(vec2 uv, float d) {
    if (d < 0.56) return vec2(0.0);         // the hand comes along
    vec3 view = screenToView(vec3(uv, d)), p = reproject(d >= SKY_D ? viewDirToScene(view) : viewToScene(view), d >= SKY_D);
    return p.x > -0.9 ? uv - taaJitter(frameCounter) - p.xy : vec2(0.0);
}

#define sunDirW   normalize(mat3(gbufferModelViewInverse) * sunPosition)
#define moonDirW  (-sunDirW)
#define lightDirW normalize(mat3(gbufferModelViewInverse) * shadowLightPosition)

float phaseHG(float c, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * c, 1e-4), 1.5));
}
mat3 basis(vec3 n) {
    float s = n.z >= 0.0 ? 1.0 : -1.0;
    float a = -1.0 / (s + n.z), b = n.x * n.y * a;
    return mat3(vec3(1.0 + s * n.x * n.x * a, s * b, -s * n.x), vec3(b, s + n.y * n.y * a, -n.y), n);
}
vec3 cosineDir(vec3 n, vec2 u) {
    float r = sqrt(u.x), a = TAU * u.y;
    return normalize(basis(n) * vec3(r * cos(a), r * sin(a), sqrt(1.0 - u.x)));
}
#endif
