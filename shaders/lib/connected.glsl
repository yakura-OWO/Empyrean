#ifndef CONNECTED_GLSL
#define CONNECTED_GLSL
// Seamless textures: the voxel grid tells which neighbours show the same texture, and the frame
// between them is replaced by the inside of the sprite. Works without resource pack support.
#if !(defined TERRAIN_GLSL && defined EDGE_BLEND)          // declares the same samplers
uniform usampler3D voxelSampler;
#ifdef VOXEL_REFLECTIONS
uniform sampler3D spriteTop, spriteSide;
#endif
#endif

// glass: match by block id; otherwise by sprite. mid: sprite centre in the atlas
bool sameBlock(ivec3 p, int id, bool glass, bool top, vec2 mid) {
    if (glass) return int(texelFetch(voxelSampler, p, 0).r) == id;
#ifdef VOXEL_REFLECTIONS
    vec2 s = top ? texelFetch(spriteTop, p, 0).xy : texelFetch(spriteSide, p, 0).xy;
    return all(lessThan(abs(s - mid), vec2(2e-4)));
#else
    return false;
#endif
}
// size of the drawn quad in blocks. halfSize: of its part of the atlas
vec2 quadSize(vec2 uv, vec3 scene, vec2 halfSize) {
    vec3 dx = dFdx(scene), dy = dFdy(scene); vec2 ux = dFdx(uv), uy = dFdy(uv);
    float det = ux.x * uy.y - ux.y * uy.x;
    return det == 0.0 ? vec2(1.0) : vec2(length(dx * uy.y - dy * ux.y), length(dy * ux.x - dx * uy.x)) / abs(det) * halfSize * 2.0;
}
vec2 connectedUV(vec2 uv, vec3 scene, vec3 N, int id, bool glass, vec2 mid) {
    vec3 dx = dFdx(scene), dy = dFdy(scene);
    vec2 ux = dFdx(uv), uy = dFdy(uv);
    float det = ux.x * uy.y - ux.y * uy.x;
    if (det == 0.0) return uv;
    vec3 T = (dx * uy.y - dy * ux.y) / det, B = (dy * ux.x - dx * uy.x) / det;     // blocks per unit of u and v
    vec2 len = vec2(length(T), length(B));
    vec3 tu = round(T / len.x), tv = round(B / len.y);
    if (dot(abs(tu), vec3(1.0)) != 1.0 || dot(abs(tv), vec3(1.0)) != 1.0) return uv;
    vec3 v = sceneToVoxel(scene) - N * 0.02;
    ivec3 p = ivec3(floor(v)), iu = ivec3(tu), iv = ivec3(tv);
    vec3 c = v - vec3(p) - 0.5;
    vec2 q = vec2(dot(c, tu), dot(c, tv)) + 0.5, r = q;
    // x: towards 0, y: towards 1. Blocks outside the grid count as connected
    bvec2 cu = bvec2(true), cv = bvec2(true);
    bool top = abs(N.y) > 0.5;
    if (inVoxel(v) && texelFetch(voxelSampler, p, 0).r != 0u) {
        if (!sameBlock(p, id, glass, top, mid)) return uv;
        cu = bvec2(sameBlock(p - iu, id, glass, top, mid), sameBlock(p + iu, id, glass, top, mid));
        cv = bvec2(sameBlock(p - iv, id, glass, top, mid), sameBlock(p + iv, id, glass, top, mid));
        if (!any(cu) && !any(cv)) return uv;
    }
    const float b = 2.0 / 16.0;
    if (glass) {        // keep only the outer frame, everything else is the clear centre
        if (!(q.x < b && !cu.x) && !(q.x > 1.0 - b && !cu.y)) r.x = 8.5 / 16.0;
        if (!(q.y < b && !cv.x) && !(q.y > 1.0 - b && !cv.y)) r.y = 8.5 / 16.0;
    } else {            // mirror the bevel inwards
        if (q.x < b && cu.x) r.x = 2.0 * b - q.x; else if (q.x > 1.0 - b && cu.y) r.x = 2.0 - 2.0 * b - q.x;
        if (q.y < b && cv.x) r.y = 2.0 * b - q.y; else if (q.y > 1.0 - b && cv.y) r.y = 2.0 - 2.0 * b - q.y;
    }
    return uv + (r - q) / len;
}
#endif
