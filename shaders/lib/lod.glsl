#ifndef LOD_GLSL
#define LOD_GLSL
// Whenever the depth buffer of the game is made anew, Iris 1.12 attaches it to the framebuffers of the LODs as well. It gives them back their own
// one only if the size of the screen changed too. From then on both share one buffer: with the projection of Distant Horizons, whose near plane
// lies far out, LODs would cover everything up to the hand and count as near. prepare.glsl finds that out from the frame before
uniform sampler2D colortex4;
bool lodLostDepth() { return texelFetch(colortex4, ivec2(9, 1027), 0).r > 0.5; }
// The depth a LOD takes on then: that of the game, so that every pass reads the right place from it. Where chunks of the game may stand the LOD
// moves behind them, and what lies beyond the far plane stays in front of it
float lodDepth(vec3 scene, float w) {
    float r = length(scene.xz), o = max(far - r, 0.0), x = r / (r + o * o / (0.8 * far)) - w * (1.0 + gbufferProjection[2][2]) / gbufferProjection[3][2];
    if (x < 0.1) x = 0.03 + 0.07 * exp((x - 0.1) / 0.07);
    return w + gbufferProjection[3][2] * x;
}
#endif
