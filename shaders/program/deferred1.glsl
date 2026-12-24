// Half-resolution screen-space path traced bounce light + ambient occlusion
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, colortex1, colortex2, colortex5, colortex6, colortex8;
#define DEFERRED_STAGE
#include "/lib/depth.glsl"
#include "/lib/voxel.glsl"
#ifdef LAMP_LIST
#include "/lib/lamps.glsl"
#endif
/* RENDERTARGETS: 6,8 */
layout(location = 0) out vec4 outGI;
layout(location = 1) out vec4 outMeta;

void main() {
    ivec2 fp = min(ivec2(gl_FragCoord.xy) * 2, ivec2(viewSize) - 1);
    vec2 uv = (vec2(fp) + 0.5) * texelSize;
    float d = depth1(fp);
    outGI = vec4(0.0, 0.0, 0.0, 1.0);
    outMeta = vec4(6.0e4, 0.0, 0.0, 1.0);
    if (d >= SKY_D) return;
    vec3 view = screenToView(vec3(uv, d));
    float ld = -view.z;
    outMeta = vec4(ld, 0.0, 0.0, 1.0);
#ifdef DISTANT_HORIZONS
    if (d >= 1.0) { outMeta.y = 1.0; return; }              // LODs: bounce light is not visible that far out
    if (texelFetch(colortex0, fp, 0).a == 0.5 && texelFetch(dhDepthTex0, fp, 0).r >= 1.0) { outMeta.y = 0.5; return; }          // a LOD in the depth buffer of the game, see lod.glsl
#endif
    if (d < 0.56) { outMeta.x = -ld; return; }              // hand, negative so that nothing filters or reflects it
#ifdef SSGI
    vec3 scene = viewToScene(view);
    vec3 N = octDecode(unpack8(texelFetch(colortex2, fp, 0).w));
    vec3 vN = normalize(mat3(gbufferModelView) * N);
    uint rs = seed(uvec2(fp));
    // temporal accumulation with depth-validated bilinear history
    float hist = 0.0; vec4 old = vec4(0.0);
#ifdef MANY_FRAMES
    vec3 pp = reproject(scene, false);
    pp.xy += taaJitter(frameCounter);
    if (all(greaterThan(pp.xy, vec2(0.0))) && all(lessThan(pp.xy, vec2(1.0))) && frameCounter > 1) {
        vec3 pv = (gbufferPreviousModelView * vec4(scene + cameraPosition - previousCameraPosition, 1.0)).xyz;
        vec2 hs = floor(viewSize * 0.5), q = pp.xy * hs - 0.5, f = fract(q);
        ivec2 b = ivec2(floor(q));
        float ws = 0.0;
        float slope = 0.04 + 0.10 * (1.0 - abs(dot(vN, normalize(view))));
        for (int i = 0; i < 4; i++) {
            ivec2 o = ivec2(i & 1, i >> 1), c = clamp(b + o, ivec2(0), ivec2(hs) - 1);
            vec2 m = texelFetch(colortex8, c, 0).xy;
            float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
            w *= abs(m.x + pv.z) < slope * -pv.z + 0.05 ? 1.0 : 0.0;
            old += texelFetch(colortex6, c, 0) * w; hist += m.y * w; ws += w;
        }
        if (ws > 0.01) { old /= ws; hist /= ws; } else hist = 0.0;
        if (any(isnan(old))) { old = vec4(0.0); hist = 0.0; }
    }
#endif
    // converged pixels trace every other frame
    if (hist > 12.0 && restTile(gl_FragCoord.xy)) { outGI = old; outMeta.y = hist; return; }

    vec3 acc = vec3(0.0); float vis = 0.0;
    float radius = 4.0 + min(ld * 0.35, 22.0);
    view += vN * (0.012 + ld * 0.0015);
    for (int r = 0; r < GI_RAYS; r++) {
        vec3 dir = cosineDir(vN, vec2(rnd(rs), rnd(rs)));
        float j = rnd(rs), v = 1.0;
        float pt = 0.0;
        for (int i = 0; i < GI_STEPS; i++) {
            float x = (float(i) + j) / float(GI_STEPS);
            float t = radius * (0.015 + 0.985 * x * x);
            vec3 p = view + dir * t;
            if (p.z > -near) break;
            vec3 s = viewToScreen(p);
            if (any(lessThan(s.xy, vec2(0.0))) || any(greaterThan(s.xy, vec2(1.0)))) break;
            float sd = textureLod(depthtex1, s.xy, 0.0).r;
            if (sd >= 1.0 || sd < 0.56) { pt = t; continue; }
            float dz = -p.z - linDepth(sd);
            if (dz > 0.0 && dz < 0.35 + (t - pt) * 1.2 + ld * 0.01) {
                vec3 hp = viewToScene(screenToView(vec3(s.xy, sd)));
                vec3 pr = reproject(hp, false);
                vec3 hN = octDecode(unpack8(textureLod(colortex2, inPart(s.xy), 0.0).w));
                float facing = dot(hN, mat3(gbufferModelViewInverse) * dir) < 0.1 ? 1.0 : 0.0;
                if (all(greaterThan(pr.xy, vec2(0.0))) && all(lessThan(pr.xy, vec2(1.0))))
                    acc += min(sanitize(textureLod(colortex5, pr.xy, 0.0).rgb), vec3(14.0)) * facing;
                v = smoothstep(0.0, 1.0, t / radius) * 0.9;
                break;
            }
            pt = t;
        }
        vis += v;
    }
    vec4 cur = vec4(acc, vis) / float(GI_RAYS);
#ifdef LAMP_LIST
    cur.rgb += farLamps(scene, N, rs) * (9.0 / PI) * BLOCKLIGHT_STRENGTH;
#endif
    hist = min(hist + 1.0, 40.0);
    outGI = mix(old, cur, 1.0 / hist);
    outMeta.y = hist;
#endif
}
#endif
