// Optional depth of field and motion blur
#define FULL_SIZE
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0;
#include "/lib/depth.glsl"
uniform float centerDepthSmooth;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;
float coc(float d, float focus) {
    float z = linDepth(noSky(d));
    return min(abs(1.0 / focus - 1.0 / z) * 0.030 * DOF_STRENGTH, 0.016);
}
void main() {
    vec3 col = texture(colortex0, texcoord).rgb;
    float d = depth1(texcoord);
#ifdef DOF
    if (d > 0.56) {
        // the smoothed depth is taken from the middle of the whole texture, where a smaller picture does not have its own
        float focus = max(linDepth(min(RENDER_SCALE < 1.0 ? depth0(vec2(0.5)) : centerDepthSmooth, 0.99999)), 0.4);
        float c0 = coc(d, focus), z0 = linDepth(d), w = 1.0;
        float a0 = 0.7;
        vec3 acc = col;
        const int N = 48;
        for (int i = 1; i <= N; i++) {
            float r = sqrt(float(i) / float(N)), a = a0 + float(i) * 2.3999632;
            vec2 o = vec2(cos(a), sin(a) * aspectRatio) * r;
            vec2 q = texcoord + o * 0.016;
            float ds = depth1(q);
            float cs = coc(ds, focus);
            if (linDepth(ds) > z0) cs = min(cs, c0);
            float k = smoothstep(r * 0.016 - 0.0015, r * 0.016 + 0.0005, cs) / max(cs * 400.0, 0.4);
            acc += textureLod(colortex0, q, 0.0).rgb * k; w += k;
        }
        col = acc / w;
    }
#endif
#ifdef MOTION_BLUR
    if (d > 0.56) {
        vec3 view = screenToView(vec3(texcoord + taaJitter(frameCounter), d));
        vec3 pp = reproject(d >= SKY_D ? viewDirToScene(view) : viewToScene(view), d >= SKY_D);
        if (pp.x > -0.9) {
            vec2 v = (texcoord - pp.xy) * MOTION_BLUR_STRENGTH;
            v *= min(1.0, 0.05 / max(length(v), 1e-6));
            float j = ditherT(gl_FragCoord.xy) - 0.5; vec3 acc = col; float w = 1.0;
            for (int i = -4; i <= 4; i++) {
                vec2 q = texcoord - v * (float(i) + j) / 8.0;
                if (textureLod(depthtex1, inPart(q), 0.0).r > 0.56) { acc += textureLod(colortex0, q, 0.0).rgb; w += 1.0; }
            }
            col = acc / w;
        }
    }
#endif
    outCol = vec4(col, 1.0);
}
#endif
