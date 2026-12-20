// needs blocks.glsl
#include "/lib/interact.glsl"
vec3 wavingOffset(vec3 wp, int id, bool top, float skyl) {
    vec3 o = vec3(0.0);
    float t = frameTimeCounter;
    float wind = (0.6 + 1.4 * rainStrength) * smoothstep(0.1, 0.8, skyl);
#ifdef INTERACTION
    if (id >= ID_PLANT && id <= ID_PLANT_UP && (top || id == ID_PLANT_UP) && abs(wp.x - cameraPosition.x) + abs(wp.z - cameraPosition.z) < 22.0) o += iaPush(wp - cameraPosition) * (id == ID_PLANT_UP ? 1.4 : 1.0);
#endif
    float gust = 0.55 + 0.45 * sin(dot(wp.xz, vec2(0.055, 0.038)) - t * 0.9) * sin(t * 0.31 + wp.x * 0.013);
#ifdef WAVING_PLANTS
    if (id == ID_PLANT || id == ID_PLANT_LOW || id == ID_PLANT_UP) {
        float k = id == ID_PLANT_UP ? (top ? 1.7 : 1.0) : (top ? 1.0 : 0.0);
        float ph = dot(wp.xz, vec2(0.7, 0.9));
        o.x += (sin(t * 2.1 + ph) * 0.05 + sin(t * 4.7 + ph * 2.3) * 0.018 + 0.05) * k * wind * gust;
        o.z += (cos(t * 1.8 + ph * 1.3) * 0.045 + sin(t * 5.3 + ph * 1.9) * 0.015) * k * wind * gust;
        o.y -= min(dot(o.xz, o.xz), 0.25) * 0.8;
    }
#endif
#ifdef WAVING_LEAVES
    if (id == ID_LEAVES || id == ID_VINE) {
        float ph = dot(wp, vec3(0.9, 1.3, 0.8));
        o += vec3(sin(t * 1.7 + ph), sin(t * 2.3 + ph * 1.4) * 0.6, cos(t * 1.5 + ph * 1.2)) * 0.028 * wind * gust;
    }
#endif
    return o;
}
