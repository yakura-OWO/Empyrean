#ifndef VOXELTRACE_GLSL
#define VOXELTRACE_GLSL
// World-space reflections: DDA through the voxel grid with real block textures, so surfaces
// can mirror things that are off screen or behind the player. Needs voxel.glsl and lighting.glsl.
uniform usampler3D voxelSampler, brickSampler;
uniform sampler3D spriteTop, spriteSide;    // xy: sprite centre, z: tint.rg, w: tint.b + half size in texels
uniform sampler2D atlasTex;

// distance in blocks from a water surface point to the nearest shore block, corners rounded off
float shoreDistance(vec3 scene) {
    vec3 v = sceneToVoxel(scene - vec3(0.0, 0.1, 0.0));
    if (!inVoxel(v)) return 8.0;
    ivec3 p = ivec3(floor(v));
    float acc = 0.0;
    ivec2 lo = ivec2(floor(v.xz - 1.5));        // the 4x4 blocks closest to the point
    for (int k = 0; k < 16; k++) {
        ivec3 q = ivec3(lo.x + (k & 3), p.y, lo.y + (k >> 2));
        int id = int(texelFetch(voxelSampler, clamp(q, ivec3(0), VOXEL_DIM - 1), 0).r);
        if (id == 0 || id == ID_WATER || id == ID_PARTIAL) continue;
        vec2 d = max(abs(v.xz - vec2(q.xz) - 0.5) - 0.5, 0.0);
        acc += exp(-length(d) * 4.5);
    }
    return acc > 0.0 ? max(-log(acc) / 4.5 + 0.22, 0.0) : 8.0;
}
// TRACE_INSIDE - skip: id the ray passes through (it starts inside a crystal), inner: distance covered inside it
bool traceVoxels(vec3 scene, vec3 dir, float rough, int steps,
#ifdef TRACE_INSIDE
                 int skip, out float inner,
#endif
                 out vec3 hit, out vec3 n, out vec4 alb, out int id) {
    vec3 v = sceneToVoxel(scene), sg = sign(dir), inv = 1.0 / (max(abs(dir), vec3(1e-5)) * mix(vec3(-1.0), vec3(1.0), greaterThanEqual(dir, vec3(0.0))));
    vec3 fw = step(0.0, dir), m;
    ivec3 p = ivec3(floor(v)), st = ivec3(fw) * 2 - 1;
    vec3 tm = (vec3(p) + fw - v) * inv;
    vec2 as = vec2(textureSize(atlasTex, 0));
#ifdef TRACE_INSIDE
    inner = -1.0;
#endif
    for (int i = 0; i < steps; i++) {
        ivec3 c = p >> 3;
        bool empty = texelFetch(brickSampler, c, 0).r == 0u && (dir.y >= 0.0 || texelFetch(brickSampler, c + ivec3(0, 0, 16), 0).r == 0u);
        vec3 te = empty ? (vec3(c) + fw) * 8.0 * inv - v * inv : tm;
        m = te.x < te.y ? (te.x < te.z ? vec3(1, 0, 0) : vec3(0, 0, 1)) : (te.y < te.z ? vec3(0, 1, 0) : vec3(0, 0, 1));
        float t = dot(te, m);
        if (empty) {                    // leap to the far side of the brick
            ivec3 q = clamp(ivec3(floor(v + dir * t)), c * 8, c * 8 + 7), e = ivec3(m);
            p = q * (1 - e) + (c * 8 + (st + 1) / 2 * 8 + (st - 1) / 2) * e;
            tm = (vec3(p) + fw - v) * inv;
        } else {
            p += st * ivec3(m); tm += abs(inv) * m;
        }
        if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOXEL_DIM))) return false;
        id = int(texelFetch(voxelSampler, p, 0).r);
#ifdef TRACE_INSIDE
        if (id == skip) continue;
        if (inner < 0.0) inner = t;
#endif
        if (id == 0 || id == ID_PARTIAL || (id == ID_WATER && dir.y >= 0.0) || (id >= ID_STAINED && id <= ID_PORTAL && id != ID_ICE && id != ID_SLIME && id != ID_HONEY)) continue;
        n = -m * sg;
        vec3 f = v + dir * t - vec3(p);
        hit = scene + dir * t;
        if (id == ID_WATER) { alb = vec4(0.0); return true; }
        bool top = m.y > 0.5;
        vec4 s = top ? texelFetch(spriteTop, p, 0) : texelFetch(spriteSide, p, 0);
        if (s.x + s.y <= 0.0) { s = texelFetch(spriteTop, p, 0); if (s.x + s.y <= 0.0) s = texelFetch(spriteSide, p, 0); }
        if (s.x + s.y <= 0.0) continue;         // not a full cube
        vec2 q = top ? f.xz : vec2(m.x > 0.5 ? f.z : f.x, 1.0 - f.y), tb = unpack8(s.w);
        float texels = tb.y * 255.0;
        float lod = clamp(log2((rough * 0.9 + 1.2 / viewHeight) * t * texels * 2.0 + 1e-4), 0.0, 4.0);
#ifdef CONNECTED_BLOCKS
        vec3 mean = vec3(-1.0);        // seamless materials: same toned down sprite as on the block itself
        if (id == ID_ICE || id == VX_METAL || id == VX_GOLD || isVxGem(id)) mean = toLinear(textureLod(atlasTex, s.xy, 4.0).rgb);
        bool soft = mean.r >= 0.0;
#endif
        vec4 tx = textureLod(atlasTex, s.xy + (clamp(q, 0.02, 0.98) * 2.0 - 1.0) * texels / as, lod);
        if (tx.a < 0.4 * smoothstep(2.5, 1.0, lod)) continue;      // distant leaves are solid, otherwise they sparkle
        alb = vec4(toLinear(tx.rgb * vec3(unpack8(s.z), tb.x)), 1.0);
#ifdef CONNECTED_BLOCKS
        if (soft) alb.rgb = (id == VX_GOLD ? goldF0 : mean) * spriteGrain(alb.rgb, mean, METAL_GRAIN);
#endif
        return true;
    }
    return false;
}
vec3 shadeVoxelHit(vec3 hit, vec3 n, vec3 alb, int id, float skyl) {
    vec3 E = minAmbient() * PI;
#ifndef DIM_NETHER
    float nl = sat(dot(n, lightDirW));
    vec3 vis = vec3(0.0);
    if (nl > 0.0 && id == ID_LEAVES) {      // the real leaves sway in the shadow map: a single tap would flicker
        vec3 t = n.yzx * 0.4, b = n.zxy * 0.4, o = hit + n * 0.35 + lightDirW * 0.25;
        vis = 0.25 * (shadowHard(o + t) + shadowHard(o - t) + shadowHard(o + b) + shadowHard(o - b));
    } else if (nl > 0.0) vis = shadowHard(hit + n * 0.06);
    if (nl > 0.0) E += skyData(0) * nl * mix(vis, vec3(skyl), shadowFade(hit));
    E += skyAmbient(n) * max(skyl, 0.05) * 0.85;
#endif
#ifdef COLORED_LIGHT
    vec3 f = sampleFlood(sceneToVoxel(hit + n * 0.55));
    E += f / (1.0 + max(f.r, max(f.g, f.b))) * 5.0;
#endif
    return alb * (E / PI + (id >= ID_EMISSIVE ? 5.0 * EMISSION_STRENGTH : 0.0));
}
#endif
