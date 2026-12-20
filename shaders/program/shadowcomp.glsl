// Flood fill of coloured block light through the voxel grid (one step per frame)
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(16, 8, 16);
uniform usampler3D voxelSampler;
uniform sampler3D floodSamplerA, floodSamplerB;
layout(rgba16f) writeonly uniform image3D floodImgA;
layout(rgba16f) writeonly uniform image3D floodImgB;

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
