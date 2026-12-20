// needs blocks.glsl
// mid: from the vertex to the centre of its block. A plant moves as a whole: its vertices share one wind and one push,
// otherwise the crossed sprites are sheared and pulled flat
#include "/lib/interact.glsl"
vec3 wavingOffset(vec3 wp, int id, bool top, float skyl, vec3 mid) {
    vec3 o = vec3(0.0), root = wp + mid - vec3(0.0, id == ID_PLANT_UP ? 1.5 : 0.5, 0.0);
    float t = frameTimeCounter;
    float wind = (0.6 + 1.4 * rainStrength) * smoothstep(0.1, 0.8, skyl);
#ifdef INTERACTION
    if (id >= ID_PLANT && id <= ID_PLANT_UP && abs(root.x - cameraPosition.x) + abs(root.z - cameraPosition.z) < 22.0) {
        vec3 p = iaPush(root + vec3(0.0, 0.5, 0.0) - cameraPosition); float s = length(p.xz), h = max(wp.y - root.y, 0.0), a = min(s * 0.95 - p.y * 0.4, 0.62), r = hash12(mod(floor(root.xz), 128.0)) * TAU;
        vec2 d = mix(vec2(cos(r), sin(r)), p.xz / max(s, 1e-4), smoothstep(0.0, 0.08, s)); d /= max(length(d), 1e-3);       // trodden on from above: falls to any side
        if (a > 0.0) o += vec3(d.x * sin(a), cos(a) - 1.0, d.y * sin(a)) * h;          // leans over from the root, keeps its length
    }
#endif
    float gust = 0.55 + 0.45 * sin(dot(root.xz, vec2(0.055, 0.038)) - t * 0.9) * sin(t * 0.31 + root.x * 0.013);
#ifdef WAVING_PLANTS
    if (id == ID_PLANT || id == ID_PLANT_LOW || id == ID_PLANT_UP) {
        float k = id == ID_PLANT_UP ? (top ? 1.7 : 1.0) : (top ? 1.0 : 0.0);
        float ph = dot(root.xz, vec2(0.7, 0.9));
        vec2 w = vec2(sin(t * 1.7 + ph) * 0.050 + sin(t * 3.1 + ph * 2.3) * 0.010 + 0.05, cos(t * 1.4 + ph * 1.3) * 0.035 + sin(t * 3.4 + ph * 1.9) * 0.008) * k * wind * gust;
        o.xz += w; o.y -= dot(w, w) * 0.5;
    }
#endif
#ifdef WAVING_LEAVES
    if (isLeaves(id) || id == ID_VINE) {
        float ph = dot(wp, vec3(0.9, 1.3, 0.8));
        o += vec3(sin(t * 1.7 + ph), sin(t * 2.3 + ph * 1.4) * 0.6, cos(t * 1.5 + ph * 1.2)) * 0.028 * wind * gust;
    }
#endif
    return o;
}
