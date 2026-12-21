// Particles: finds the middle of each sprite, so that smoke can be soft around it, and turns the sparks of fireworks into streaks.
// A spark only knows its own place. All sparks add up their places in a small table, one column per burst and colour; shadowcomp1 turns
// the sums into the middle of the burst, and in the next frame every spark draws its way from there.
#include "/lib/common.glsl"
layout(triangles) in;
layout(triangle_strip, max_vertices = 4) out;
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
out vec3 corner;            // z 0: position on the sprite, right and up, -1..1. z 1: glowing point. z 2: streak, x across, y 0 at its tail, 1 at the spark
uniform sampler2D gtexture;
layout(r32i) uniform iimage2D burstImg;
uniform sampler2D burstSampler;
void put(vec3 p, vec3 k) { corner = k; scenePos = p; gl_Position = gl_ProjectionMatrix * vec4(sceneToView(p), 1.0); gl_Position.xy += taaJitter(frameCounter) * 2.0 * gl_Position.w; EmitVertex(); }
void main() {
    // half of a rectangle: its longest side runs through the middle
    vec3 a = v_scenePos[0], b = v_scenePos[1], c = v_scenePos[2]; float ab = distance(a, b), bc = distance(b, c), ca = distance(c, a), h = max(ab, max(bc, ca)) * 0.35355;
    vec3 mid = ab >= bc && ab >= ca ? (a + b) * 0.5 : bc >= ca ? (b + c) * 0.5 : (c + a) * 0.5, right = gbufferModelViewInverse[0].xyz, up = gbufferModelViewInverse[1].xyz; vec4 col = v_tint[0];
    bool spark = textureSize(gtexture, 0).x <= 512 && min(v_lm[0].x, v_lm[0].y) > 0.97 && max(col.r, max(col.g, col.b)) > 0.12 && h < 0.30;
    bool plain = min(col.r, min(col.g, col.b)) > 0.985;            // no dye is this white: not a piece of a burst
    if (spark) {            // embers of lava and fires glow just as bright, but their sprite has a colour of its own
        vec2 lo = min(v_uv[0], min(v_uv[1], v_uv[2])), hi = max(v_uv[0], max(v_uv[1], v_uv[2])); vec3 sum = vec3(0.0);
        for (int i = 0; i < 16; i++) { vec4 t = textureLod(gtexture, mix(lo, hi, (vec2(i & 3, i >> 2) + 0.5) / 4.0), 0.0); sum += t.rgb * step(0.1, t.a); }
        float top = max(sum.r, max(sum.g, sum.b)); spark = top > 0.0 && top - min(sum.r, min(sum.g, sum.b)) < 0.12 * top;
    }
    uv = v_uv[0]; lm = v_lm[0]; tint = col; nrm = v_nrm[0]; bid = v_bid[0]; sprite = vec4(float(gl_PrimitiveIDIn / 2), 0.0, 0.0, 0.0); tangent = v_tangent[0];
    if (!spark) {
        for (int i = 0; i < 3; i++) { vec3 d = v_scenePos[i] - mid; uv = v_uv[i]; lm = v_lm[i]; tint = v_tint[i]; nrm = v_nrm[i]; corner = vec3(vec2(dot(d, right), dot(d, up)) / max(h, 1e-4), 0.0); scenePos = v_scenePos[i]; gl_Position = gl_in[i].gl_Position; EmitVertex(); }
        EndPrimitive(); return;
    }
    if ((gl_PrimitiveIDIn & 1) == 1) return;            // one card per spark
    if (plain) {            // the tail of a rising rocket: small golden sparks that sink
        tint = vec4(1.0, 0.62, 0.24, col.a * 0.6); for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(mid + (right * e.x + up * e.y) * min(h, 0.10) * 1.5, vec3(e, 1.0)); }
        EndPrimitive(); return;
    }
    vec3 w = mid + fract(cameraPosition) + mod(floor(cameraPosition), 1024.0), centre = vec3(0.0); int slot = -1; float best = 18.0, n = 0.0;
    for (int i = 0; i < 32; i++) {
        vec4 m = texelFetch(burstSampler, ivec2(i, 0), 0); if (m.w < 0.5) continue;
        float d = distance(m.xyz, w) + distance(texelFetch(burstSampler, ivec2(i, 1), 0).rgb, col.rgb) * 26.0; if (d < best) { best = d; slot = i; centre = m.xyz; n = m.w; }
    }
    if (slot < 0) { vec3 q = floor(w / 12.0) + floor(col.rgb * 5.0) * 17.0; slot = int(hash12(q.xy + q.z * 3.7) * 31.99); if (texelFetch(burstSampler, ivec2(slot, 0), 0).w > 0.5) slot = (slot + 11) & 31; }
    ivec3 s = ivec3(w * 64.0), k = ivec3(col.rgb * 255.0 + 0.5);
    for (int i = 0; i < 3; i++) { imageAtomicAdd(burstImg, ivec2(slot, i), s[i]); imageAtomicAdd(burstImg, ivec2(slot, i + 4), k[i]); }
    imageAtomicAdd(burstImg, ivec2(slot, 3), 1);
    vec3 d = w - centre; float len = length(d), life = sat(col.a), id = hash12(vec2(sprite.x, 3.0));
    if (n < 5.5 || len < 0.35) {            // alone: a point of light
        for (int i = 0; i < 4; i++) { vec2 e = vec2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0); put(mid + (right * e.x + up * e.y) * h * 3.0, vec3(e, 1.0)); }
        EndPrimitive(); return;
    }
    // the way it came: straight from the middle, bent by its own weight, longest while it is fast
    float part = mix(0.42, 0.80, life) * (0.75 + 0.35 * id), from = 1.0 - min(part, 0.94); vec3 tail = mid - d * (1.0 - from) + vec3(0.0, 0.16 * len * (1.0 - from * from) * (1.15 - life), 0.0), ax = mid - tail;
    vec3 sd = normalize(cross(ax, -(mid + tail) * 0.5) + 1e-6) * max(0.085, length(mid) * 0.0032); ax = normalize(ax);
    put(tail - sd, vec3(-1.0, 0.0, 2.0)); put(tail + sd, vec3(1.0, 0.0, 2.0)); put(mid + ax * 0.10 - sd, vec3(-1.0, 1.0, 2.0)); put(mid + ax * 0.10 + sd, vec3(1.0, 1.0, 2.0));
    EndPrimitive();
}
