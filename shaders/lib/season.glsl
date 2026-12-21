#ifndef SEASON_GLSL
#define SEASON_GLSL
// The calendar. One season lasts SEASON_DAYS days; with 8 it spans exactly one cycle of the moon.
float seasonTime() {        // 0..4, the middle of spring is 0.5
#if SEASON_MODE > 0
    return float(SEASON_MODE) - 0.5;
#else
    int year = SEASON_DAYS * 4;
    return (float(worldDay % year) + float(worldTime) / 24000.0) / float(SEASON_DAYS);
#endif
}
// shares of spring, summer, autumn, winter. They add up to one and blend over a third of a season
vec4 seasonWeights() {
#ifdef SEASONS
    vec4 d = abs(mod(vec4(seasonTime()) - vec4(0.5, 1.5, 2.5, 3.5) + 2.0, 4.0) - 2.0);
    return 1.0 - smoothstep(0.33, 0.67, d);
#else
    return vec4(0.0, 1.0, 0.0, 0.0);
#endif
}
uniform float seasonal;         // 1 where the player stands in a climate with four seasons, see shaders.properties
float snowAmount() { return smoothstep(0.15, 0.85, seasonWeights().w) * seasonal; }
// share of its leaves a tree that sheds them still has
float leafAmount() { vec4 w = seasonWeights(); return w.x * 0.82 + w.y + w.z * 0.62; }
const vec3 snowCol = vec3(0.80, 0.85, 0.92);
// the sun of each season
vec3 seasonLight() { vec4 w = seasonWeights(); return mix(vec3(1.0), w.x * vec3(1.00, 1.00, 0.98) + w.y * vec3(1.0) + w.z * vec3(1.02, 0.95, 0.83) + w.w * vec3(0.82, 0.89, 1.00), seasonal); }
#ifdef BLOCKS_GLSL
// How much of a year a place has, told from the green the game gives it: none in jungle, savanna, desert and badlands
float seasonPlace(vec3 tint) { float k = tint.r / max(tint.g, 0.01); return smoothstep(0.32, 0.44, k) * (1.0 - smoothstep(0.94, 1.03, k)); }
// Colour of grass and leaves. tree: 0..1, differs from tree to tree
vec3 seasonPlant(vec3 tint, int id, float tree) {
#ifdef SEASONS
    vec4 w = seasonWeights(); float l = luma(tint);
    if (id == ID_BLOSSOM) return tint * (w.x * vec3(1.0) + w.y * mix(vec3(0.42, 0.80, 0.36), vec3(0.52, 0.86, 0.42), tree) + w.z * mix(vec3(1.02, 0.46, 0.22), vec3(1.05, 0.72, 0.26), tree) + w.w * vec3(0.52, 0.48, 0.40));      // cherry: pink in spring only
    if (!isTinted(tint)) return tint;
    vec3 c;
    if (id == ID_NEEDLES) c = tint * (w.x * vec3(1.06, 1.06, 0.92) + w.y * vec3(1.0) + w.z * vec3(1.02, 0.97, 0.90) + w.w * vec3(0.80, 0.88, 0.94));          // evergreen
    else if (id == ID_LEAVES) {
        vec3 fall = tree < 0.45 ? mix(vec3(1.95, 1.25, 0.22), vec3(1.95, 0.86, 0.16), tree / 0.45) : mix(vec3(1.95, 0.86, 0.16), vec3(1.55, 0.36, 0.16), (tree - 0.45) / 0.55);
        c = w.x * tint * vec3(1.16, 1.14, 0.78) + w.y * tint * vec3(0.92, 1.0, 0.96) + w.z * l * fall + w.w * l * vec3(1.02, 0.86, 0.62);
    } else c = w.x * tint * vec3(1.06, 1.10, 0.82) + w.y * tint * vec3(0.94, 1.0, 0.94) + w.z * l * mix(vec3(1.52, 1.10, 0.40), vec3(1.30, 1.14, 0.46), tree) + w.w * l * vec3(1.20, 1.06, 0.66);
    return mix(tint, c, seasonPlace(tint));
#else
    return tint;
#endif
}
#endif
#endif
