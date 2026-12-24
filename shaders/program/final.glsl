// Contrast-adaptive sharpening, grain, dithering
#define FULL_SIZE
#include "/lib/common.glsl"
#ifdef VSH
#include "/program/fullscreen.glsl"
#endif
#ifdef FSH
in vec2 texcoord;
uniform sampler2D colortex0;
layout(location = 0) out vec4 outCol;

/*
const int colortex0Format  = RGBA16F;
const int colortex1Format  = RGBA16;
const int colortex2Format  = RGBA16;
const int colortex3Format  = RGBA16;
const int colortex4Format  = RGBA16F;
const int colortex5Format  = RGBA16F;
const int colortex6Format  = RGBA16F;
const int colortex7Format  = RGBA16F;
const int colortex8Format  = RG32F;
const int colortex9Format  = RGBA16F;
const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
const int colortex12Format = RGBA16;
const int colortex13Format = RGBA16F;
const int colortex14Format = R32F;
const int colortex15Format = RG16F;
const int shadowcolor0Format = RGBA8;
*/
const bool colortex1Clear  = true;
const vec4 colortex1ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const bool colortex4Clear  = false;
const bool colortex5Clear  = false;
const bool colortex6Clear  = false;
const bool colortex7Clear  = false;
const bool colortex8Clear  = false;
const bool colortex9Clear  = false;
const bool colortex10Clear = false;
const bool colortex11Clear = false;

vec3 px(ivec2 o) { return texelFetch(colortex0, clamp(ivec2(gl_FragCoord.xy) + o, ivec2(0), ivec2(viewSize) - 1), 0).rgb; }
void main() {
    vec3 c = px(ivec2(0));
    if (SHARPEN > 0.0) {
        vec3 n = px(ivec2(0, 1)), s = px(ivec2(0, -1)), e = px(ivec2(1, 0)), w = px(ivec2(-1, 0));
        vec3 mn = min(c, min(min(n, s), min(e, w))), mx = max(c, max(max(n, s), max(e, w)));
        vec3 a = sqrt(sat(min(mn, 1.0 - mx) / max(mx, 1e-4)));
        vec3 k = -a * mix(0.06, 0.18, SHARPEN);
        c = sat((c + (n + s + e + w) * k) / (1.0 + 4.0 * k));
    }
    float g = hash12(gl_FragCoord.xy + float(frameCounter % 64) * 17.3) - 0.5;
#ifdef FILM_GRAIN
    c += g * 0.045 * (1.0 - 0.6 * luma(c));
#endif
    outCol = vec4(c + g / 255.0, 1.0);
}
#endif
