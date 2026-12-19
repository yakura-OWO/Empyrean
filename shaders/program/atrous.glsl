// Edge-aware a-trous filter for the GI buffer.  ATROUS_SRC / ATROUS_STEP set by the stub
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex2, colortex6, colortex8, colortex11;
/* RENDERTARGETS: 11 */
layout(location = 0) out vec4 outGI;
void main() {
    ivec2 p = ivec2(gl_FragCoord.xy), sz = ivec2(viewSize * 0.5);
    vec4 c = texelFetch(ATROUS_SRC, p, 0);
#ifdef SSGI
    vec2 m = texelFetch(colortex8, p, 0).xy;
#ifdef DISTANT_HORIZONS
    if (m.x > far * 1.5 || m.x < 0.0) {
#else
    if (m.x > 5.0e4 || m.x < 0.0) {
#endif
        outGI = c; return; }
    vec3 n = octDecode(unpack8(texelFetch(colortex2, p * 2, 0).w));
    float stepS = ATROUS_STEP * (1.0 + 1.5 / m.y);
    float lc = luma(c.rgb), ws = 1.0;
    float lumTol = 0.25 + 6.0 / m.y;
    const float k[2] = float[2](0.40, 0.26);
    float ang = ditherT(vec2(p)) * 1.57;
    mat2 R = rot(ang);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        if (x == 0 && y == 0) continue;
        ivec2 q = p + ivec2(round(R * vec2(x, y) * stepS * 1.5));
        if (any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, sz))) continue;
        float z = texelFetch(colortex8, q, 0).x;
        vec4 s = texelFetch(ATROUS_SRC, q, 0);
        vec3 sn = octDecode(unpack8(texelFetch(colortex2, q * 2, 0).w));
        float w = k[abs(x)] * k[abs(y)] * 6.25;
        w *= exp(-abs(z - m.x) / (0.03 * m.x + 0.06)) * pow(sat(dot(n, sn)), 24.0);
        w *= exp(-abs(luma(s.rgb) - lc) / (lc * 2.0 + 0.03) / lumTol);
        c += s * w; ws += w;
    }
    c /= ws;
#endif
    outGI = c;
}
#endif
