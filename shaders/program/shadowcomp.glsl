// Flood fill of coloured block light through the voxel grid (one step per frame)
#include "/lib/common.glsl"
#include "/lib/blocks.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(16, 25, 16);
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
    if (n < uint(LAMP_MAX)) imageStore(lampImg, ivec2(n & 127u, n >> 7), uvec4(uint(p.x) | uint(p.y) << 7 | uint(p.z) << 14 | uint(id) << 21));
}
#endif

vec4 prevCell(ivec3 p) {
    if (any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, VOXEL_DIM))) return vec4(0.0);
    return (frameCounter & 1) == 0 ? texelFetch(floodSamplerA, p, 0) : texelFetch(floodSamplerB, p, 0);
}
float inside(float a) { return mod(a, 16.0) > 7.5 ? 4.0 : mod(a, 8.0); }
void store(ivec3 p, vec4 c) { if ((frameCounter & 1) == 0) imageStore(floodImgB, p, c); else imageStore(floodImgA, p, c); }
// the cells further away, see VOXEL_TALL. Several lamps share a cell and take turns in it, so it only follows them slowly
vec3 farCell(ivec3 p) { return any(lessThan(p, ivec3(0))) || any(greaterThanEqual(p, FAR_DIM)) ? vec3(0.0) : (frameCounter & 1) == 0 ? texelFetch(floodSamplerA, p + ivec3(0, FAR_FLOOR, 0), 0).rgb : texelFetch(floodSamplerB, p + ivec3(0, FAR_FLOOR, 0), 0).rgb; }
void spreadFar(ivec3 p) {
    if (p.y < 0) { store(p + ivec3(0, FAR_FLOOR, 0), vec4(0.0)); return; }
    ivec3 q = p + ivec3(floor(cameraPosition / FAR_CELL) - floor(previousCameraPosition / FAR_CELL)); int id = int(texelFetch(voxelSampler, p + ivec3(0, FAR_FLOOR, 0), 0).r);
    vec3 l = (farCell(q + ivec3(1, 0, 0)) + farCell(q - ivec3(1, 0, 0)) + farCell(q + ivec3(0, 1, 0)) + farCell(q - ivec3(0, 1, 0)) + farCell(q + ivec3(0, 0, 1)) + farCell(q - ivec3(0, 0, 1))) * (0.90 / 6.0);
    if (id != 0) { vec3 e = emitColor(id); l = mix(farCell(q), e * e * 8.0, 0.1); }
    store(p + ivec3(0, FAR_FLOOR, 0), vec4(max(l - 1e-7, 0.0), 0.0));
}
void main() {
#ifdef COLORED_LIGHT
    ivec3 p = ivec3(gl_GlobalInvocationID); if (p.y >= VOXEL_DIM.y) { spreadFar(p - ivec3(0, FAR_FLOOR, 0)); return; }
    ivec3 q = p + ivec3(floor(cameraPosition) - floor(previousCameraPosition));
    int id = int(texelFetch(voxelSampler, p, 0).r);
    bool clear1 = id == 0 || (id >= ID_WATER && id < ID_EMISSIVE && (id < ID_LOG || id > ID_LOG_Z) && !isNatural(id)), airy = !stopsRain(id) || id == ID_PARTIAL;
    vec3 l = vec3(0.0); vec4 over = prevCell(q + ivec3(0, 1, 0)), e = vec4(0.0), w = e, s = e, n = e; if (clear1 || airy) { e = prevCell(q + ivec3(1, 0, 0)); w = prevCell(q - ivec3(1, 0, 0)); s = prevCell(q + ivec3(0, 0, 1)); n = prevCell(q - ivec3(0, 0, 1)); }
    if (id >= ID_EMISSIVE) {
        l = emitColor(id);
        l = l * l * 8.0;                 // square for extra saturation
#ifdef LAMP_LIST
        if (isLamp(id)) listLamp(p, id);
#endif
    } else if (clear1) {
        l = (e.rgb + w.rgb + over.rgb + prevCell(q - ivec3(0, 1, 0)).rgb + s.rgb + n.rgb) * (0.985 / 6.0);
        if (id >= ID_STAINED && id < ID_STAINED + 16) l *= dyeColor[id - ID_STAINED] * dyeColor[id - ID_STAINED];
        else if (id == ID_SLIME) l *= vec3(0.5, 1.0, 0.45);
        else if (id == ID_HONEY) l *= vec3(1.0, 0.65, 0.2);
        l = max(l - 1e-7, 0.0);
    }
    // alpha, for underRoof(): how many blocks it is from here to the open sky at the same height, 0..4, around walls. 8 more in a wall, 16 more if the block keeps rain off those below
    float roof = 0.0;
    if (over.a > 15.5 || mod(over.a, 8.0) > 0.5) roof = airy ? min(1.0 + min(min(inside(e.a), inside(w.a)), min(inside(s.a), inside(n.a))), 4.0) : 4.0;
    roof += (airy ? 0.0 : 8.0) + (stopsRain(id) ? 16.0 : 0.0);
    store(p, vec4(l, roof));
#endif
}
