// Additive emissive layers (eyes, glint, beacon, lightning) -> colortex0, picked up by the lighting pass
#include "/lib/common.glsl"
#ifdef VSH
out vec2 uv;
out vec4 tint;
void main() {
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint = gl_Color;
    gl_Position = gl_ProjectionMatrix * (gl_ModelViewMatrix * gl_Vertex);
    gl_Position = toPart(jittered(gl_Position));
}
#endif
#ifdef FSH
in vec2 uv;
in vec4 tint;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outCol;
void main() {
    CUT_OUTSIDE
#ifdef GLOW_UNTEXTURED
    vec4 c = tint;
#else
    vec4 c = texture(gtexture, uv, log2(RENDER_SCALE)) * tint;
#endif
    if (c.a < 0.02) discard;
    outCol = vec4(toLinear(c.rgb) * GLOW_GAIN, c.a);
}
#endif
