#ifndef SHOW_GLSL
#define SHOW_GLSL
// Fireworks. The game knows a few dozen sparks that fly for two or three seconds. particle_gs.glsl and shadowcomp2.glsl learn from them where a rocket
// has burst, its kind and its colours, and from the rocket itself (solid.glsl) how it climbs. From then on the shader flies the stars on its own:
// every star and every spark it sheds has a path that can be told for any moment, so nothing has to be kept but this table.
//   fireworks.glsl draws them, composite.glsl their smoke, deferred4.glsl the light on the ground, reflections.glsl the picture in the water
// Rows of burstMidImg (columns: one shell, or one rocket on its way up; the youngest last). All places are world coordinates that repeat every 1024 blocks
//   SHELL_ROW   +0 middle, moment of the burst   +1 colour, kind   +2 colour it fades to, 1 if known   +3 number, colours of this burst, which of them, flags
//               +4 towards the eyes at the burst, first group of fireworks.glsl   +5 middle without the lift, how many groups
//   FLIGHT_ROW  +0 rocket, last time seen   +1 where it started, when   +2 when it ended or 0, speed, how often seen, 1 if it does not climb like a rocket
#define SHELLS 32
#define FLIGHTS 16
#define SHELL_ROW 5
#define FLIGHT_ROW 11
#define SHOW_NOTE ivec2(10, 4)      // how many shells, rockets, groups, pictures for the water
#define STAR_GROUPS 2048            // stars in the air at once, one group of fireworks.glsl each
#define FLIGHT_GROUPS 4
#define TILES 16                    // pictures of the youngest bursts for mirrors, see tiles.glsl
#define TILE_N 128
#define SMOKE_LIFE 9.0
#define SHOW_POWER 45.0             // light of a small shell at a distance of one block
#ifndef SHOW_WRITER
#ifndef BURST_SAMPLER
#define BURST_SAMPLER
uniform sampler2D burstSampler;
#endif
#define showTexel(p) texelFetch(burstSampler, p, 0)
#endif

vec3 showWorld(vec3 scene) { return scene + fract(cameraPosition) + mod(floor(cameraPosition), 1024.0); }
vec3 showScene(vec3 w) { return mod(w - fract(cameraPosition) - mod(floor(cameraPosition), 1024.0) + 512.0, 1024.0) - 512.0; }
vec3 showNear(vec3 w, vec3 to) { return to + mod(w - to + 512.0, 1024.0) - 512.0; }          // the copy of w that is closest to another place

// ---- The way up ----  The game: 0.05 blocks per tick, 0.04 more with every tick
float climbed(float t) { return t * (1.0 + 8.0 * t); }
float climbTime(float h) { return (sqrt(1.0 + 32.0 * max(h, 0.0)) - 1.0) / 16.0; }
struct Flight { vec3 from, head; float t, end; };          // scene coordinates with the lift. t: seconds since the start, end: how long it flew
Flight flightOf(vec4 a, vec4 b, vec4 c) {
    Flight f; f.t = frameTimeCounter - b.w; f.end = c.x > 0.0 ? c.x - b.w : f.t; vec3 to = showNear(a.xyz, b.xyz);
    f.from = showScene(b.xyz); f.head = f.from + (to - b.xyz) * vec3(1.0, FIREWORK_HEIGHT, 1.0); return f;
}
// where it was t seconds after the start: sideways it speeds up by 15 percent with every tick
vec3 climb(Flight f, float t) {
    float e = max(f.end, 0.05), k = (exp(2.8 * t) - 1.0) / (exp(2.8 * e) - 1.0); return vec3(mix(f.from.xz, f.head.xz, k), mix(f.from.y, f.head.y, climbed(t) / climbed(e))).xzy;
}

// ---- Shells ----
struct Shell { vec3 c, hue, later, eye; float age, seed; int kind, n, own, first, groups, tile; bool fades, trail, twinkle; };
vec3 fireHue(vec3 srgb) { return toLinear(srgb / max(max(srgb.r, max(srgb.g, srgb.b)), 0.01)); }          // of any strength: how bright a star burns is not up to its dye
Shell shellOf(vec4 a, vec4 b, vec4 c, vec4 d, vec4 e, vec4 f) {
    Shell s; s.c = showScene(a.xyz); s.age = frameTimeCounter - a.w; s.hue = fireHue(b.rgb); s.kind = int(b.w + 0.5); s.later = fireHue(c.rgb); s.fades = c.w > 0.5; s.seed = d.x; s.n = int(d.y + 0.5); s.own = int(d.z + 0.5);
    int k = int(d.w + 0.5); s.trail = (k & 1) != 0; s.twinkle = (k & 2) != 0; s.tile = (k >> 2) - 1; s.eye = e.xyz; s.first = int(e.w + 0.5); s.groups = int(f.w + 0.5); return s;
}
int shellStars(int kind) { return kind == 1 ? 150 : kind == 2 ? 190 : kind == 3 ? 200 : kind == 4 ? 200 : 160; }
float shellBurn(int kind, bool trail) { return (kind == 1 ? 2.5 : kind == 2 ? 5.4 : kind == 5 ? 2.7 : 3.2) * (trail ? 1.25 : 1.0); }          // seconds until the last star has gone out, more or less
float shellReach(int kind) { return kind == 1 ? 8.5 : kind == 2 ? 14.5 : kind == 3 ? 10.5 : kind == 4 ? 9.5 : 11.0; }
vec4 shellAir(int kind) { return kind == 1 ? vec4(2.6, 2.4, 0.0, 0.0) : kind == 2 ? vec4(1.75, 5.0, 0.0, 0.0) : kind == 5 ? vec4(2.4, 2.4, 0.0, 0.0) : vec4(2.4, 1.2, 0.0, 0.0); }          // how the air slows its stars down, how fast they fall
#define SHOW_WIND vec3(0.62, 0.0, 0.27)
// Thrown with v into air that slows it down by k, pulled down by g and carried along by the wind
vec3 coast(vec3 v, float k, float g, float t) { float e = (1.0 - exp(-k * t)) / k; return v * e + (SHOW_WIND - vec3(0.0, g / k, 0.0)) * (t - e); }
vec3 shellMiddle(Shell s) { vec4 a = shellAir(s.kind); return s.c + coast(vec3(0.0), a.x, a.y, min(s.age, 7.0)); }
// The square its picture for mirrors fills: turned towards the picture of the viewer below the water
struct Tile { vec3 c, x, y, z; float size; };
Tile tileOf(Shell s) { Tile t; t.c = shellMiddle(s); t.z = normalize(-t.c - vec3(0.0, 3.0, 0.0)); t.x = normalize(cross(vec3(0.0, 1.0, 0.0), t.z) + 1e-4); t.y = cross(t.z, t.x); t.size = shellReach(s.kind) * 1.12 + 3.0; return t; }
// Light all stars of a shell give together: the flash of the burst, then the stars until they go out
vec3 shellLight(Shell s) {
    float x = sat(s.age / shellBurn(s.kind, s.trail)), gold = s.kind == 2 ? 0.55 : s.trail ? 0.35 : 0.0; if (s.age < 0.0 || x >= 1.0) return vec3(0.0);
    vec3 c = mix(mix(s.hue, s.fades ? s.later : s.hue, smoothstep(0.45, 0.65, x)), vec3(1.0, 0.52, 0.16), gold * smoothstep(0.0, 0.3, x));
    return (mix(c, vec3(1.0, 0.86, 0.66), 0.6) * 4.0 * exp(-s.age * 13.0) + c * smoothstep(0.0, 0.05, s.age) * pow(1.0 - x, 1.7)) * (s.kind == 2 ? 1.7 : 1.0) / float(s.n);
}
#ifndef SHOW_WRITER
ivec4 showCount() { return ivec4(showTexel(SHOW_NOTE) + 0.5); }
Shell shellAt(int i) { return shellOf(showTexel(ivec2(i, SHELL_ROW)), showTexel(ivec2(i, SHELL_ROW + 1)), showTexel(ivec2(i, SHELL_ROW + 2)), showTexel(ivec2(i, SHELL_ROW + 3)), showTexel(ivec2(i, SHELL_ROW + 4)), showTexel(ivec2(i, SHELL_ROW + 5))); }
Flight flightAt(int i) { return flightOf(showTexel(ivec2(i, FLIGHT_ROW)), showTexel(ivec2(i, FLIGHT_ROW + 1)), showTexel(ivec2(i, FLIGHT_ROW + 2))); }
// what the ground gets of it
vec3 showLight(vec3 scene, vec3 N) {
    int n = showCount().x; vec3 c = vec3(0.0);
    for (int i = 0; i < n; i++) { Shell s = shellAt(i); vec3 l = shellLight(s); if (l.r + l.g + l.b <= 0.0) continue; vec3 d = shellMiddle(s) - scene; float r2 = dot(d, d); c += l * max(0.18 + 0.82 * dot(N, d) / sqrt(r2 + 0.01), 0.0) / (r2 + 60.0); }
    return c * SHOW_POWER * 2.6;
}
// how much higher something at this height of the way of a rocket is drawn
vec3 flightLift(vec3 scene) {
    int n = showCount().y; vec3 w = showWorld(scene);
    for (int i = 0; i < n; i++) {
        vec4 a = showTexel(ivec2(i, FLIGHT_ROW)), b = showTexel(ivec2(i, FLIGHT_ROW + 1)), c = showTexel(ivec2(i, FLIGHT_ROW + 2)); vec3 d = showNear(a.xyz, w) - w;
        if ((c.x <= 0.0 || frameTimeCounter - c.x < 0.5) && c.w < 0.5 && dot(d, d) < 9.0) return vec3(0.0, (FIREWORK_HEIGHT - 1.0) * max(w.y - b.y, 0.0), 0.0);
    }
    return vec3(0.0);
}
#endif
#endif
