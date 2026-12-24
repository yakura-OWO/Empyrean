// Particles: finds the middle of each sprite, so that smoke can be soft around it, and turns the sparks of fireworks into streaks.
// A spark only knows its own place. All sparks add up their places in a small table, one column per burst and colour; shadowcomp2 turns
// the sums into the middle of the burst and tells the kinds of fireworks apart. From then on fireworks.glsl draws the burst from that table
// (show.glsl, stars.glsl) and the sparks of the game are hidden here; what stays unknown is still drawn from the sparks. Each kind becomes one of the shells of a real display, about two and a half times as large as the game's:
//   small ball: chrysanthemum with a core of another colour. large ball: brocade crown, golden tails that hang down like a willow. star: a star in a star.
//   creeper: the face, with a golden waterfall below it. burst: crossette, every spark breaks into four. trail: long glittering tails. twinkle: strobes
#include "/lib/common.glsl"
layout(triangles) in;
layout(triangle_strip, max_vertices = 16) out;
in vec2 v_uv[];
in vec2 v_lm[];
in vec4 v_tint[];
in vec3 v_nrm[];
in vec3 v_scenePos[];
flat in int v_bid[];
flat in vec4 v_sprite[];
in vec4 v_tangent[];
out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 nrm;
out vec3 scenePos;
flat out int bid;
flat out vec4 sprite;
out vec4 tangent;
out vec3 corner;            // z 0: position on the sprite, right and up, -1..1. z 1: glowing point. z 2: streak, x across, y 0 at its tail, 1 at the spark. z 3: streak of glittering gold
uniform sampler2D gtexture;
layout(r32i) uniform iimage2D burstImg;
#include "/lib/show.glsl"
// Every vertex needs all of its values: EmitVertex() leaves the outputs undefined, and only OpenGL drivers happen to keep them
vec4 dye, data;             // tint and sprite of what is sent out next
void put(vec3 p, vec3 k) {
    uv = v_uv[0]; lm = v_lm[0]; tint = dye; nrm = v_nrm[0]; bid = v_bid[0]; sprite = data; tangent = v_tangent[0]; corner = k; scenePos = p; gl_Position = gl_ProjectionMatrix * vec4(sceneToView(p), 1.0); gl_Position = toPart(jittered(gl_Position)); EmitVertex();
}
void streak(vec3 a, vec3 b, float wide, float kind) {
    vec3 ax = b - a, sd = normalize(cross(ax, -(a + b) * 0.5) + 1e-6) * clamp(wide, length(b) * 0.0024, length(b) * 0.0060); b += normalize(ax + 1e-6) * 0.10;
    put(a - sd, vec3(-1.0, 0.0, kind)); put(a + sd, vec3(1.0, 0.0, kind)); put(b - sd, vec3(-1.0, 1.0, kind)); put(b + sd, vec3(1.0, 1.0, kind)); EndPrimitive();
}
void dot1(vec3 p, float r) {
    vec3 x = gbufferModelViewInverse[0].xyz * clamp(r, length(p) * 0.010, length(p) * 0.020), y = gbufferModelViewInverse[1].xyz * clamp(r, length(p) * 0.010, length(p) * 0.020);
    for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(p + x * e.x + y * e.y, vec3(e, 1.0)); } EndPrimitive();
}
// True for what belongs to a shell or a rocket that the shader flies itself. wide: how far around the burst
bool taken(vec3 w, float wide, float until, bool way) {
    ivec4 n = showCount();
    for (int i = 0; i < n.x; i++) { vec3 c = showTexel(ivec2(i, SHELL_ROW + 5)).xyz; if (frameTimeCounter - showTexel(ivec2(i, SHELL_ROW)).w < until && distance(showNear(c, w), w) < wide) return true; }
    if (way) for (int i = 0; i < n.y; i++) {
        vec4 a = showTexel(ivec2(i, FLIGHT_ROW)), b = showTexel(ivec2(i, FLIGHT_ROW + 1)); if (showTexel(ivec2(i, FLIGHT_ROW + 2)).w > 0.5) continue;
        vec3 p = showNear(a.xyz, w), q = showNear(b.xyz, w); if (w.y > q.y - 4.0 && w.y < p.y + 2.5 && distance(w.xz, mix(q.xz, p.xz, sat((w.y - q.y) / max(p.y - q.y, 0.1)))) < 2.6) return true;
    }
    return false;
}
void main() {
    // half of a rectangle: its longest side runs through the middle
    vec3 a = v_scenePos[0], b = v_scenePos[1], c = v_scenePos[2]; float ab = distance(a, b), bc = distance(b, c), ca = distance(c, a), h = max(ab, max(bc, ca)) * 0.35355;
    vec3 mid = ab >= bc && ab >= ca ? (a + b) * 0.5 : bc >= ca ? (b + c) * 0.5 : (c + a) * 0.5, right = gbufferModelViewInverse[0].xyz, up = gbufferModelViewInverse[1].xyz; vec4 col = v_tint[0];
#ifdef IRIS_PARTICLE_PROPERTIES_SUPPORT
    bool spark = v_bid[0] == 1;
#else
    // the sparks of fireworks start at 99 percent. Smoke, which is as bright inside a fire and as grey, is never see-through
    bool spark = col.a < 0.9975 && textureSize(gtexture, 0).x <= 512 && min(v_lm[0].x, v_lm[0].y) > 0.97 && max(col.r, max(col.g, col.b)) > 0.12 && h < 0.30;
    if (spark) {            // embers of lava and fires glow just as bright, but their sprite has a colour of its own
        vec2 lo = min(v_uv[0], min(v_uv[1], v_uv[2])), hi = max(v_uv[0], max(v_uv[1], v_uv[2])); vec3 sum = vec3(0.0);
        for (int i = 0; i < 16; i++) { vec4 t = textureLod(gtexture, mix(lo, hi, (vec2(i & 3, i >> 2) + 0.5) / 4.0), 0.0); sum += t.rgb * step(0.1, t.a); }
        float top = max(sum.r, max(sum.g, sum.b)); spark = top > 0.0 && top - min(sum.r, min(sum.g, sum.b)) < 0.12 * top;
    }
#endif
    bool plain = min(col.r, min(col.g, col.b)) > 0.985;            // the tail of a rising rocket, or a burst of pure white
    dye = col; data = vec4(float(gl_PrimitiveIDIn / 2), 0.0, 0.0, 0.0);
    if (!spark) {
        if (v_bid[0] == 4 && taken(showWorld(mid), 4.0, 1.0, true)) return;            // the white flash of a burst
        for (int i = 0; i < 3; i++) { vec3 d = v_scenePos[i] - mid; uv = v_uv[i]; lm = v_lm[i]; tint = v_tint[i]; nrm = v_nrm[i]; bid = v_bid[0]; sprite = data; tangent = v_tangent[0]; corner = vec3(vec2(dot(d, right), dot(d, up)) / max(h, 1e-4), 0.0); scenePos = v_scenePos[i]; gl_Position = toPart(gl_in[i].gl_Position); EmitVertex(); }
        EndPrimitive(); return;
    }
    if ((gl_PrimitiveIDIn & 1) == 1) return;            // one card per spark
    vec3 w = mid + fract(cameraPosition) + mod(floor(cameraPosition), 1024.0), centre = vec3(0.0); bool fresh = col.a > 0.986; int from = fresh ? 0 : BURSTS_NEW, room = fresh ? BURSTS_NEW : BURSTS - BURSTS_NEW, slot = -1; float best = 18.0, n = 0.0;
    // a fresh spark still has the very colour of its group. The stars of one rocket all burst at the same place, nothing else tells them apart
    for (int i = from; i < from + room; i++) {
        vec4 m = texelFetch(burstSampler, ivec2(i, 0), 0); if (m.w < 0.5) continue; float cd = distance(texelFetch(burstSampler, ivec2(i, 1), 0).rgb, col.rgb); if (fresh && cd > 0.012) continue;
        float d = distance(m.xyz, w) + cd * 60.0; if (d < best) { best = d; slot = i; centre = m.xyz; n = m.w; }
    }
    vec4 kind = slot < 0 ? vec4(0.0) : texelFetch(burstSampler, ivec2(slot, 2), 0); int what = int(kind.x + 0.5);
    float age = slot < 0 ? 0.0 : (frameTimeCounter - texelFetch(burstSampler, ivec2(slot, 3), 0).x) * 20.0, reach = (what == 1 ? 0.35 : 0.85) * (1.0 - pow(0.91, max(age, 0.0))) / 0.09;
    bool tail = plain && (what < 1 || what > 5 || distance(w, centre) > reach + 1.2);
    if (!tail || what < 1 || what > 5) {
        if (slot < 0) {
            vec3 q = floor(w / 12.0 + 0.37) + floor(col.rgb * 255.0 + 0.5) * 0.37; slot = from + int(hash12(q.xy + q.z * 3.7 + float(frameCounter & 63) * 5.3) * (float(room) - 0.01));
            for (int i = 0; i < 6 && texelFetch(burstSampler, ivec2(slot, 0), 0).w > 0.5; i++) slot = from + (slot - from + 7) % room;
        }
        ivec3 s = ivec3(w * 64.0), k = ivec3(col.rgb * 255.0 + 0.5);
        for (int i = 0; i < 3; i++) { imageAtomicAdd(burstImg, ivec2(slot, i), s[i]); imageAtomicAdd(burstImg, ivec2(slot, i + 4), k[i]); }
        imageAtomicAdd(burstImg, ivec2(slot, 3), 1);
    }
    if (taken(w, 13.0, 4.0, plain) || (!tail && slot >= 0 && (what < 1 || what > 5) && age < 1.3)) return;         // new ones: wait until it is known what they are
    if (tail) {            // of a rising rocket: small golden sparks that sink
        dye = vec4(1.0, 0.62, 0.24, col.a * 0.6); for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(mid + (right * e.x + up * e.y) * min(h, 0.10) * 1.5, vec3(e, 1.0)); }
        EndPrimitive(); return;
    }
    vec3 d = w - centre; float len = length(d), life = sat(col.a), id = hash12(floor(d.xz / max(len, 0.01) * 9.0 + 0.5) + floor(d.y / max(len, 0.01) * 9.0 + 0.5) * 17.0); data.x = id * 97.0;         // told from where it flies: its number changes whenever another spark goes out
    if (n < 5.5 || len < 0.35) {            // alone: a point of light
        for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(mid + (right * e.x + up * e.y) * h * 3.0, vec3(e, 1.0)); }
        EndPrimitive(); return;
    }
    vec4 info = texelFetch(burstSampler, ivec2(slot, 3), 0); int kinds = int(info.z) >> 1;
    bool trail = kind.z > 0.5; data.y = kind.w; data.z = kind.z * 0.45; data.w = 1.0 - clamp(170.0 / max(info.w, 1.0), 0.30, 1.0);           // the more sparks lie over each other, the fainter each of them
    // while the stars of a rocket change their colours these may cross. How far a spark has flown still tells where it belongs
    if (!fresh && bitCount(kinds & 62) > 1) {
        float q = len / ((1.0 - pow(0.91, max(age, 1.0))) / 0.09 * 0.5);
        what = q > 0.84 && q < 1.3 && (kinds & 4) != 0 ? 2 : abs(q - 0.5) < 0.12 && (kinds & 2) != 0 ? 1 : what == 2 ? ((kinds & 8) != 0 ? 3 : (kinds & 32) != 0 ? 5 : what) : what == 1 && (kinds & 16) != 0 ? 4 : what;
    }
    // the sparks that others have shed on their way: only a glimmer, the tail itself is drawn with the spark that leads it
    if ((trail || (kinds & 1) == 1) && !fresh && life < 0.985 - max(age - 24.0, 0.0) / 44.0) {
        vec3 p = mid + d * 1.4; float r = clamp(0.05, length(p) * 0.0010, length(p) * 0.0018); data.z = 0.6;
        for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(p + (right * e.x + up * e.y) * r, vec3(e, 1.0)); }
        EndPrimitive(); return;
    }
    float big = (what == 2 ? 2.3 : what == 5 ? 2.5 : 2.4) * (what == 3 || what == 4 ? 1.0 : 0.90 + 0.20 * id), old = sat((1.0 - life) * 2.0), gold = trail ? 3.0 : 2.0;          // old: 0 until half of its time is over, then up to 1
    if (length(mid) < 14.0) big = mix(1.3, big, smoothstep(3.0, 14.0, length(mid)));            // not all over somebody who stands in it
    vec3 D = d * big, C = mid - d, P = C + D; float L = len * big, w1 = 0.085 * mix(1.0, 1.5, sat(big - 1.0)); vec4 hue = dye;
    if (what == 2) {            // brocade crown: the tail follows the arc the spark has flown, and hangs lower and lower
        float f0 = trail ? mix(0.10, 0.42, smoothstep(2.0, 18.0, age)) : mix(0.45, 0.16, old), sag = L * (0.14 + 0.80 * old * old); vec3 a = C + D * f0 - vec3(0.0, sag * f0 * f0, 0.0), v = -normalize(C + D * 0.5);
        for (int i = 0; i <= 5; i++) {
            float y = float(i) / 5.0, f = mix(f0, 1.0, y); vec3 p = C + D * f - vec3(0.0, sag * f * f, 0.0), t = D - vec3(0.0, 2.0 * sag * f, 0.0), sd = normalize(cross(t, v) + 1e-6) * clamp(w1 * 0.9, length(p) * 0.0022, length(p) * 0.0055);
            put(p - sd, vec3(-1.0, y, 3.0)); put(p + sd, vec3(1.0, y, 3.0));
        }
        EndPrimitive();
    } else if (what == 3) {
        streak(P - D * (trail ? mix(0.60, 0.35, old) : 0.16), P, w1, gold); dot1(P, 0.30);
        dye = vec4(mix(hue.rgb, hue.brg, 0.75), hue.a); dot1(C + D * 0.52, 0.20);            // the inner star
    } else if (what == 4) {
        dot1(P, 0.36); float fall = (0.25 + 2.6 * old + (trail ? 1.0 : 0.0)) * (0.5 + 0.8 * id); streak(P - vec3(0.0, fall * 0.12, 0.0), P - vec3(0.0, fall, 0.0), w1 * 0.8, 3.0);
    } else if (what == 5) {
        float t = sat((1.0 - life) * 2.4 + (id - 0.5) * 0.25);
        if (t < 0.12) streak(P - D * (trail ? 0.85 : 0.45), P, w1, gold);
        else {
            vec3 n = normalize(D), x = normalize(cross(n, vec3(0.31, 0.9, 0.2))), y = cross(n, x); float r = 2.6 * (1.0 - exp(-3.0 * (t - 0.10)));
            for (int i = 0; i < 4; i++) { float an = float(i) * PI * 0.5 + id * TAU; vec3 k = x * cos(an) + y * sin(an) + n * 0.25; streak(P + k * r * (trail ? 0.05 : 0.45), P + k * r - vec3(0.0, 0.5 * t * t, 0.0), w1 * 0.8, gold); }
        }
    } else {
        float part = (trail ? 0.80 : 0.62) * mix(1.0, 0.45, old) * (0.75 + 0.35 * id), sag = L * 0.30 * old * old, f0 = 1.0 - part; streak(C + D * f0 - vec3(0.0, sag * f0 * f0, 0.0), P - vec3(0.0, sag, 0.0), w1, gold);
        if (id < 0.40 && !trail && what == 1) { dye = vec4(mix(hue.gbr, vec3(1.0), 0.25), hue.a); streak(C + D * 0.12, C + D * 0.42, w1 * 0.9, 2.0); }           // the core
    }
}
