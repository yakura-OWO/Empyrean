#ifndef SKYMAP_GLSL
#define SKYMAP_GLSL
// colortex4: [0,512) clear atmosphere | [512,1024) atmosphere + clouds | row 1027 light data texels
uniform sampler2D colortex4;
const vec2 SKY_RES = vec2(1024.0, 512.0);
const vec2 SKY_BUF = vec2(1024.0, 1032.0);

vec3 skyMapDir(vec2 uv) {  // uv in [0,1] inside one panel
    float az = (uv.x - 0.5) * TAU;
    float l = uv.y * 2.0 - 1.0;
    float el = sign(l) * l * l * PI * 0.5;
    return vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
}
vec2 skyMapUV(vec3 d, float panel) {
    float el = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5);
    vec2 uv = vec2(atan(d.x, d.z) / TAU + 0.5, 0.5 + 0.5 * sign(el) * sqrt(abs(el)));
    uv = (uv * (SKY_RES - 1.0) + 0.5);
    uv.y += panel * SKY_RES.y;
    return uv / SKY_BUF;
}
vec3 skyClear(vec3 d)  { return textureLod(colortex4, skyMapUV(d, 0.0), 0.0).rgb; }
vec3 skyCloudy(vec3 d) { return textureLod(colortex4, skyMapUV(d, 1.0), 0.0).rgb; }
vec3 skyData(int i)    { return texelFetch(colortex4, ivec2(i, 1027), 0).rgb; }
#define lightCol   skyData(0)   // radiance-scaled colour of the shadow-casting body
#define sunColRaw  skyData(1)
vec3 skyAmbient(vec3 n) {
    vec3 w = n * n;
    return skyData(n.x > 0.0 ? 2 : 3) * w.x + skyData(n.y > 0.0 ? 4 : 5) * w.y + skyData(n.z > 0.0 ? 6 : 7) * w.z;
}
#endif
