// Flood fill of coloured block light through the voxel grid (one step per frame)
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(16, 8, 16);
uniform usampler3D voxelSampler;
uniform sampler3D floodSamplerA, floodSamplerB;
layout(rgba16f) writeonly uniform image3D floodImgA;
layout(rgba16f) writeonly uniform image3D floodImgB;
#ifdef LAMP_LIST
layout(r32ui) uniform uimage2D lampImg;         // place and kind of up to LAMP_MAX lamps, then how many there are
bool open(ivec3 p) { return all(greaterThanEqual(p, ivec3(0))) && all(lessThan(p, VOXEL_DIM)) && !stopsRay(int(texelFetch(voxelSampler, p, 0).r)); }
void listLamp(ivec3 p, int id) {
    if (!(open(p + ivec3(1, 0, 0)) || open(p - ivec3(1, 0, 0)) || open(p + ivec3(0, 1, 0)) || open(p - ivec3(0, 1, 0)) || open(p + ivec3(0, 0, 1)) || open(p - ivec3(0, 0, 1)))) return;
    uint n = imageAtomicAdd(lampImg, ivec2(0, LAMP_MAX / 128), 1u);
    if (n >= uint(LAMP_MAX)) { uint s = seed(uvec2(p.x + p.y * 128, p.z)); n = uint(rnd(s) * float(n + 1u)); }         // too many: every one gets the same chance to stay
    if (n < uint(LAMP_MAX)) imageStore(lampImg, ivec2(n & 127u, n >> 7), uvec4(uint(p.x) | uint(p.y) << 7 | uint(p.z) << 13 | uint(id) << 20));
}
#endif

vec3 prevLight(ivec3 p) {
    if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOXEL_DIM))) return vec3(0.0);
    return (frameCounter & 1) == 0 ? texelFetch(floodSamplerA, p, 0).rgb : texelFetch(floodSamplerB, p, 0).rgb;
}
void main() {
#ifdef COLORED_LIGHT
    ivec3 p = ivec3(gl_GlobalInvocationID);
    ivec3 q = p + ivec3(floor(cameraPosition) - floor(previousCameraPosition));
    int id = int(texelFetch(voxelSampler, p, 0).r);
    vec3 l = vec3(0.0);
    if (id >= ID_EMISSIVE) {
        l = emitColor(id);
        l = l * l * 8.0;                 // square for extra saturation
#ifdef LAMP_LIST
        if (isLamp(id)) listLamp(p, id);
#endif
    } else if (id == 0 || (id >= ID_WATER && (id < ID_LOG || id > ID_LOG_Z) && !isNatural(id))) {
        l = prevLight(q + ivec3(1, 0, 0)) + prevLight(q - ivec3(1, 0, 0))
          + prevLight(q + ivec3(0, 1, 0)) + prevLight(q - ivec3(0, 1, 0))
          + prevLight(q + ivec3(0, 0, 1)) + prevLight(q - ivec3(0, 0, 1));
        l *= 0.985 / 6.0;
        if (id >= ID_STAINED && id < ID_STAINED + 16) l *= dyeColor[id - ID_STAINED] * dyeColor[id - ID_STAINED];
        else if (id == ID_SLIME) l *= vec3(0.5, 1.0, 0.45);
        else if (id == ID_HONEY) l *= vec3(1.0, 0.65, 0.2);
        l = max(l - 1e-7, 0.0);
    }
    if ((frameCounter & 1) == 0) imageStore(floodImgB, p, vec4(l, 1.0));
    else                         imageStore(floodImgA, p, vec4(l, 1.0));
#endif
}
