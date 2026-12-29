// How far every spot of the voxel grid is from the nearest block, so that the rays of voxeltrace.glsl can leap over empty space.
// One texel stands for 2x2x2 blocks and holds the largest of the three distances along the axes, 0 to 15 texels: how far one may go in any
// direction without meeting something. Lower four bits: everything a ray stops at except water, upper four: water.
// Three passes, one per AXIS: the shortest way along x, then along x and y, then along all of them. Every group owns one row
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
#if AXIS == 0
layout(local_size_x = 64) in;
const ivec3 workGroups = ivec3(1, 64, 64);
#define ROW 64
#elif AXIS == 1
layout(local_size_y = 64) in;
const ivec3 workGroups = ivec3(64, 1, 64);
#define ROW 64
#else
layout(local_size_z = 64) in;
const ivec3 workGroups = ivec3(64, 64, 1);
#define ROW 64
#endif
uniform usampler3D voxelSampler;
layout(r8ui) uniform uimage3D nearImg;
shared uint row[ROW];
void main() {
#if defined COLORED_LIGHT && defined VOXEL_REFLECTIONS
    ivec3 p = ivec3(gl_GlobalInvocationID); int me = p[AXIS]; uint own = 0u;
#if AXIS == 0
    own = 255u;
    for (int i = 0; i < 8; i++) {
        int id = int(texelFetch(voxelSampler, p * 2 + ivec3(i & 1, i >> 1 & 1, i >> 2), 0).r);
        if (id == ID_WATER) own &= 15u; else if (stopsRay(id)) own &= 240u;
    }
#else
    own = imageLoad(nearImg, p).r;
#endif
    row[me] = own; barrier();
    uvec2 best = uvec2(own & 15u, own >> 4);
    for (int k = 1; k < 15 && uint(k) < max(best.x, best.y); k++) {
        uint a = me - k >= 0 ? row[me - k] : 255u, b = me + k < ROW ? row[me + k] : 255u;
        best = min(best, max(min(uvec2(a & 15u, a >> 4), uvec2(b & 15u, b >> 4)), uvec2(k)));
    }
    imageStore(nearImg, p, uvec4(best.x | best.y << 4));
#endif
}
