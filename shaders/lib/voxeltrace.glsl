#ifndef VOXELTRACE_GLSL
#define VOXELTRACE_GLSL
// World-space reflections: DDA through the voxel grid with real block textures, so surfaces
// can mirror things that are off screen or behind the player. Needs voxel.glsl and lighting.glsl.
uniform usampler3D voxelSampler;
uniform sampler3D spriteTop, spriteSide;    // xy: sprite centre, z: tint.rg, w: tint.b + half size in texels
uniform sampler2D atlasTex;

// distance in blocks from a water surface point to the nearest shore block, corners rounded off
float shoreDistance(vec3 scene) {
    vec3 v = sceneToVoxel(scene - vec3(0.0, 0.1, 0.0));
    if (!inVoxel(v)) return 8.0;
    ivec3 p = ivec3(floor(v));
    float acc = 0.0;
    for (int z = -2; z <= 2; z++) for (int x = -2; x <= 2; x++) {
        ivec3 q = p + ivec3(x, 0, z);
        int id = int(texelFetch(voxelSampler, clamp(q, ivec3(0), VOXEL_DIM - 1), 0).r);
        if (id == 0 || id == ID_WATER || id == ID_PARTIAL) continue;
        vec2 d = max(abs(v.xz - vec2(q.xz) - 0.5) - 0.5, 0.0);
        acc += exp(-length(d) * 4.5);
    }
    return acc > 0.0 ? max(-log(acc) / 4.5 + 0.22, 0.0) : 8.0;
}
bool traceVoxels(vec3 scene, vec3 dir, float rough, int steps, out vec3 hit, out vec3 n, out vec4 alb, out int id) {
    vec3 v = sceneToVoxel(scene), sg = sign(dir), inv = 1.0 / max(abs(dir), vec3(1e-5));
    ivec3 p = ivec3(floor(v)), st = ivec3(sg);
    vec3 tm = (sg * (vec3(p) - v) + sg * 0.5 + 0.5) * inv;
    vec2 as = vec2(textureSize(atlasTex, 0));
    for (int i = 0; i < steps; i++) {
        vec3 m = tm.x < tm.y ? (tm.x < tm.z ? vec3(1, 0, 0) : vec3(0, 0, 1)) : (tm.y < tm.z ? vec3(0, 1, 0) : vec3(0, 0, 1));
        float t = dot(tm, m);
        p += st * ivec3(m); tm += inv * m;
        if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOXEL_DIM))) return false;
        id = int(texelFetch(voxelSampler, p, 0).r);
        if (id == 0 || id == ID_PARTIAL || (id == ID_WATER && dir.y >= 0.0) || (id >= ID_STAINED && id <= ID_PORTAL)) continue;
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
        vec4 c = textureLod(atlasTex, s.xy + (clamp(q, 0.02, 0.98) * 2.0 - 1.0) * texels / as, lod);
        if (c.a < 0.4) continue;
        alb = vec4(toLinear(c.rgb * vec3(unpack8(s.z), tb.x)), 1.0);
        return true;
    }
    return false;
}
vec3 shadeVoxelHit(vec3 hit, vec3 n, vec3 alb, int id, float skyl) {
    vec3 E = minAmbient() * PI;
#ifndef DIM_NETHER
    float nl = sat(dot(n, lightDirW));
    if (nl > 0.0) E += skyData(0) * nl * mix(shadowHard(hit + n * 0.06), vec3(skyl), shadowFade(hit));
    E += skyAmbient(n) * max(skyl, 0.05) * 0.85;
#endif
#ifdef COLORED_LIGHT
    vec3 f = sampleFlood(sceneToVoxel(hit + n * 0.55));
    E += f / (1.0 + max(f.r, max(f.g, f.b))) * 5.0;
#endif
    return alb * (E / PI + (id >= ID_EMISSIVE ? 5.0 * EMISSION_STRENGTH : 0.0));
}
#endif
