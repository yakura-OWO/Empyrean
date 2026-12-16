// Optional depth of field and motion blur
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0, depthtex0, depthtex1;
uniform float centerDepthSmooth;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;
float coc(float d, float focus) {
    float z = linDepth(min(d, 0.99999));
    return min(abs(1.0 / focus - 1.0 / z) * 0.030 * DOF_STRENGTH, 0.016);
}
void main() {
    vec3 col = texture(colortex0, texcoord).rgb;
    float d = textureLod(depthtex1, texcoord, 0.0).r;
#ifdef DOF
    if (d > 0.56) {
        float focus = max(linDepth(min(centerDepthSmooth, 0.99999)), 0.4);
        float c0 = coc(d, focus), z0 = linDepth(d), w = 1.0;
        float a0 = ditherT(gl_FragCoord.xy) * TAU;
        vec3 acc = col;
        const int N = 48;
        for (int i = 1; i <= N; i++) {
            float r = sqrt(float(i) / float(N)), a = a0 + float(i) * 2.3999632;
            vec2 o = vec2(cos(a), sin(a) * aspectRatio) * r;
            vec2 q = texcoord + o * 0.016;
            float ds = textureLod(depthtex1, q, 0.0).r;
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
        vec3 pp = reproject(d >= 1.0 ? viewDirToScene(view) : viewToScene(view), d >= 1.0);
        if (pp.x > -0.9) {
            vec2 v = (texcoord - pp.xy) * MOTION_BLUR_STRENGTH;
            v *= min(1.0, 0.05 / max(length(v), 1e-6));
            float j = ditherT(gl_FragCoord.xy) - 0.5; vec3 acc = col; float w = 1.0;
            for (int i = -4; i <= 4; i++) {
                vec2 q = texcoord - v * (float(i) + j) / 8.0;
                if (textureLod(depthtex1, q, 0.0).r > 0.56) { acc += textureLod(colortex0, q, 0.0).rgb; w += 1.0; }
            }
            col = acc / w;
        }
    }
#endif
    outCol = vec4(col, 1.0);
}
#endif
