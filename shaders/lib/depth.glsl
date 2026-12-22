#ifndef DEPTH_GLSL
#define DEPTH_GLSL
// Combined vanilla + Distant Horizons depth (see common.glsl). 0: with translucents, 1: opaque only
uniform sampler2D depthtex0, depthtex1;
#ifdef DISTANT_HORIZONS
#ifdef DEFERRED_STAGE           // Iris fills dhDepthTex1 only after the deferred passes
uniform sampler2D dhDepthTex0;
#define dhDepthTex1 dhDepthTex0
#else
uniform sampler2D dhDepthTex0, dhDepthTex1;
#endif
float depth0(vec2 uv)  { uv = inPart(uv); float d = textureLod(depthtex0, uv, 0.0).r; return d < 1.0 ? d : 1.0 + textureLod(dhDepthTex0, uv, 0.0).r; }
float depth1(vec2 uv)  { uv = inPart(uv); float d = textureLod(depthtex1, uv, 0.0).r; return d < 1.0 ? d : 1.0 + textureLod(dhDepthTex1, uv, 0.0).r; }
float depth0(ivec2 p)  { float d = texelFetch(depthtex0, p, 0).r; return d < 1.0 ? d : 1.0 + texelFetch(dhDepthTex0, p, 0).r; }
float depth1(ivec2 p)  { float d = texelFetch(depthtex1, p, 0).r; return d < 1.0 ? d : 1.0 + texelFetch(dhDepthTex1, p, 0).r; }
#else
float depth0(vec2 uv)  { return textureLod(depthtex0, inPart(uv), 0.0).r; }
float depth1(vec2 uv)  { return textureLod(depthtex1, inPart(uv), 0.0).r; }
float depth0(ivec2 p)  { return texelFetch(depthtex0, p, 0).r; }
float depth1(ivec2 p)  { return texelFetch(depthtex1, p, 0).r; }
#endif
#endif
