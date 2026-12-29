#ifndef BLOCKS_GLSL
#define BLOCKS_GLSL
// IDs shared by block.properties, item.properties and the voxel grid (0..255)
#define ID_WATER 10
#define ID_SOULSAND 11       // 11..19, 41..46, 55..58, 61..63: natural ground, see terrain.glsl
#define ID_SOULSOIL 12
#define ID_BASALT 13
#define ID_BASALT_FLAT 14
#define ID_BLACKSTONE 15
#define ID_MOSS 16
#define ID_LITTER 17         // podzol, mycelium
#define ID_CLAY 18
#define ID_CALCITE 19
#define ID_STAINED 20        // 20..35 = the 16 dye colours
#define ID_GLASS 36
#define ID_ICE 37
#define ID_SLIME 38
#define ID_HONEY 39
#define ID_PORTAL 40
#define ID_STONE 41
#define ID_DIRT 42
#define ID_GRASS 43
#define ID_GRAVEL 44
#define ID_COBBLE 45
#define ID_NETHER 46
#define ID_LOG 47            // 47..49: along y, x, z
#define ID_LOG_X 48
#define ID_LOG_Z 49
#define ID_LEAVES 50
#define ID_PLANT 51
#define ID_PLANT_LOW 52
#define ID_PLANT_UP 53
#define ID_VINE 54
#define ID_TUFF 55
#define ID_DRIP 56
#define ID_NYLIUM 57
#define ID_BEDROCK 58
#define ID_END_STONE 59
#define ID_PARTIAL 60
#define ID_GRANITE 61        // granite, diorite, andesite, cinnabar
#define ID_SLATE 62          // deepslate
#define ID_PORE 63           // sulfur
#define ID_GRANITE_PART 64   // stairs, slabs and walls
#define ID_BLACKSTONE_PART 65
#define ID_TUFF_PART 66
#define ID_PLASTER 67        // concrete
#define ID_SANDSTONE 68
#define ID_SANDSTONE_PART 69
#define ID_IRON 70
#define ID_GOLD 71
#define ID_COPPER 72
#define ID_GEM 73            // diamond
#define ID_POLISHED 74
#define ID_SAND 75
#define ID_SNOW 76
#define ID_OBSIDIAN 77
#define ID_WOOD 78
#define ID_FRAMED 79         // polished blocks with a bevelled edge
#define ID_METAL_PART 80     // metal that keeps its own texture
#define ID_COPPER_PLAIN 82
#define ID_LAPIS 83
#define ID_EMERALD 84
#define ID_AMETHYST 85
#define ID_MINERAL 86        // coal and raw ore blocks: plain rock
#define ID_METAL_THIN 87     // bars, chains, hoppers: metal that does not fill its block
#define ID_MASONRY 88        // bricks, concrete: smooth but not polished
#define ID_STONE_PART 89     // 89..93: stairs, slabs, walls of stone, cobble, masonry, wood, polished stone
#define ID_COBBLE_PART 90
#define ID_MASONRY_PART 91
#define ID_WOOD_PART 92
#define ID_FRAMED_PART 93
#define ID_BARK 94           // bark on all sides
#define ID_END_PORTAL 99
#define ID_CLUSTER 116       // amethyst clusters and buds
#define ID_ORE 130           // 130..139: redstone diamond emerald lapis gold copper iron coal debris quartz
#define ID_EMISSIVE 100      // >= 100 emits light
#define ID_TERRACOTTA 140    // 140..147: plain cubes again, they give no light
#define ID_CRYSTALLINE 141   // polished granite, diorite, andesite
#define ID_CRYSTALLINE_PART 142
#define ID_STRIPPED 143      // 143..146: stripped logs along y, x, z, on all sides
#define ID_WOOL 147
#define ID_HIGHLIGHT 148     // coloured edges that a resource pack adds to a block, set by the vertex shader
#define ID_BLADE 149         // set by the geometry shader
#define ID_SMOOTH 150        // smooth stone: keeps its outline, builders count blocks by it
#define ID_SMOOTH_PART 151
#define ID_NEEDLES 152       // spruce leaves
#define ID_GLAZED 153        // 153..166 keep the drawing of their sprite and get its relief
#define ID_CARVED 154        // chiselled quartz, pillars, lodestone
#define ID_GOURD 155         // pumpkin, melon
#define ID_SPONGE 156
#define ID_COMB 157
#define ID_WART 158
#define ID_EMBOSS 159        // dried kelp, bee nest
#define ID_BONE 160          // 160..162, 163..165: along y, x, z
#define ID_HAY 163
#define ID_WOOL_PART 166     // carpet
#define ID_SPRIG 167         // set by the geometry shader
#define ID_BLOSSOM 168       // cherry leaves
#define ID_MARBLE 169        // the quartz family
#define ID_MARBLE_PART 170
#define ID_MARBLE_CUT 171    // chiselled, pillars, bricks
#define ID_SPIKE 172         // crystals on diamond and emerald ore, set by the geometry shader
#define ID_DRIPCONE 173      // pointed dripstone
#define ID_MUD 174           // clay that keeps tracks
#define ID_CAMPFIRE 175      // burning; in the voxel grid they shine like torches
#define ID_SOULFIRE 176
#define ID_FLAME 177         // 177..180: set by the geometry shader
#define ID_BILLET 178        // its logs
#define ID_HEARTH 180        // stones and ash
#define ID_PLASTER_PART 181  // 181..184: stairs, slabs and walls again
#define ID_CALCITE_PART 182
#define ID_PORE_PART 183     // sulfur
#define ID_GLAZED_PART 184   // bricks of ice
#define ID_ICICLE 185
#define ID_EGG 187           // dragon egg
#define ID_EMBER 188         // the sparks around it, set by the geometry shader
#define ID_TUFT 189          // 189..191: short grass, the lower and the upper half of tall grass, only with the meadow. They stand for ID_PLANT..ID_PLANT_UP
#define ID_DEADFIRE 186      // campfire that has gone out
#define ID_FROST 128         // ice crystal
#define ID_GLOWSTONE 122     // 122..125: light sources that are told apart by their surface
#define ID_SCULK 123
#define ID_CRYING 124
#define ID_LANTERN 125       // jack o'lantern
#define ID_GEAR 200          // item.properties only. 200..209 armour, 210..219 tools, each in the order of GEAR_*
#define GEAR_IRON 0
#define GEAR_GOLD 1
#define GEAR_DIAMOND 2
#define GEAR_NETHERITE 3
#define GEAR_TEXTURED 4      // metal in the colours of its texture: chain mail, mace
#define GEAR_COPPER 5
#define GEAR_LEATHER 6
#define GEAR_WOOD 7
#define GEAR_STONE 8
#define GEAR_SCUTE 9         // turtle shell, armadillo, trident
// opaque cubes inside the voxel grid (below ID_WATER): what a second bounce should look like
#define VX_PLAIN 1
#define VX_METAL 2
#define VX_GOLD 3
#define VX_GEM 4
#define VX_METAL_TEX 5
#define VX_EMERALD 6
#define VX_AMETHYST 7
#define VX_SAND 8
#define VX_SNOW 9
#define VX_CAMPFIRE 126      // 127: soul
#define VX_EGG 129

const vec3 dyeColor[16] = vec3[16](
    vec3(1.0), vec3(1.0, 0.52, 0.12), vec3(0.85, 0.28, 0.85), vec3(0.35, 0.65, 1.0),
    vec3(1.0, 0.88, 0.15), vec3(0.45, 1.0, 0.12), vec3(1.0, 0.45, 0.62), vec3(0.30),
    vec3(0.62), vec3(0.12, 0.62, 0.75), vec3(0.52, 0.18, 0.85), vec3(0.15, 0.22, 0.95),
    vec3(0.45, 0.26, 0.12), vec3(0.25, 0.55, 0.10), vec3(0.95, 0.12, 0.10), vec3(0.08));

const vec3 warmLight = vec3(1.0, 0.56, 0.24);
// lamps that are listed for lamps.glsl. Lava and whatever only glimmers is not
#if defined FAR_LAMPS && defined SSGI && defined COLORED_LIGHT && defined VOXEL_REFLECTIONS && !defined DIM_NETHER
#define LAMP_LIST
#endif
#define LAMP_MAX 4096
bool isLamp(int id) { return (id >= 100 && id <= 113 && id != 102 && id != 105 && id != 106) || id == 119 || id == 120 || id == VX_CAMPFIRE || id == VX_CAMPFIRE + 1 || id == ID_GLOWSTONE || id == ID_LANTERN; }
vec3 emitColor(int id) {        // light emitted into the voxel grid
    if (id == 100 || id == VX_CAMPFIRE) return vec3(1.0, 0.54, 0.22);          // torch, lantern, campfire
    if (id == 101 || id == VX_CAMPFIRE + 1) return vec3(0.16, 0.78, 1.0);          // soul fire family
    if (id == 102) return vec3(1.0, 0.10, 0.05) * 0.6;    // redstone
    if (id == 103 || id == ID_GLOWSTONE) return vec3(1.0, 0.72, 0.36);          // glowstone, lamps
    if (id == 104) return vec3(0.58, 0.90, 1.0);          // sea lantern, conduit
    if (id == 105) return vec3(1.0, 0.36, 0.08);          // lava
    if (id == 106) return vec3(1.0, 0.28, 0.06) * 0.4;    // magma
    if (id == 107) return vec3(1.0, 0.46, 0.14);          // fire
    if (id == 108) return vec3(1.0, 0.50, 0.24);          // shroomlight
    if (id == 109) return vec3(1.0, 0.70, 0.34);          // ochre froglight
    if (id == 110) return vec3(0.46, 1.0, 0.50);          // verdant froglight
    if (id == 111) return vec3(0.92, 0.52, 1.0);          // pearlescent froglight
    if (id == 112) return vec3(0.95, 0.82, 1.0);          // end rod
    if (id == 113) return vec3(0.62, 0.92, 1.0);          // beacon
    if (id == 114 || id == ID_CRYING) return vec3(0.58, 0.16, 1.0) * 0.8;    // nether portal, crying obsidian
    if (id == VX_EGG) return vec3(0.60, 0.14, 1.0) * 1.2;
    if (id == 115) return vec3(0.48, 1.0, 0.72) * 0.35;   // glow lichen
    if (id == 116) return vec3(0.72, 0.40, 1.0) * 0.4;    // amethyst
    if (id == ID_FROST) return vec3(0.50, 0.78, 1.0) * 0.25;
    if (id == 117 || id == ID_SCULK) return vec3(0.05, 0.80, 0.90) * 0.4;   // sculk
    if (id == 118) return vec3(1.0, 0.62, 0.20) * 0.8;    // glow berries, candles
    if (id == 119) return vec3(0.35, 1.0, 0.42);          // copper torch / lantern
    if (id == 120 || id == ID_LANTERN) return vec3(1.0, 0.50, 0.20);          // lit furnaces, jack o'lantern
    if (id == 121) return vec3(0.60, 1.0, 0.45) * 0.6;    // sea pickle, firefly bush
    if (id == 130) return vec3(1.0, 0.10, 0.06) * 0.25;   // redstone ore
    return id >= ID_EMISSIVE ? vec3(1.0, 0.66, 0.36) * 0.15 : vec3(0.0);
}
// exact value doubles as the "ice" marker in the G-buffer (77 / 255)
const float ICE_F0 = 0.301961;
float iceMirror(float nv) { float g = 1.0 - nv; return mix(0.66, 0.98, g * g); }     // a salt flat: neutral mirror from every angle
// clear ice shows what is behind it head-on and turns into the same mirror at an angle
float clearIceMirror(float nv) { float g = 1.0 - nv; return mix(0.34, 0.98, g * sqrt(g)); }
const vec3 goldF0 = vec3(1.0, 0.62, 0.135);
bool isSlab(int id) { return id == ID_FRAMED || id == ID_MARBLE || id == ID_CRYSTALLINE || id == ID_SMOOTH; }        // polished stone
bool isFramed(int id) { return (isSlab(id) && id != ID_SMOOTH) || id == 102 || id == ID_LAPIS || id == ID_MINERAL; }
// kind: what the glass layer notes about a pixel, see water.glsl. A window into another world mirrors nothing
#if NETHER_PORTAL_STYLE == 1 && defined COLORED_LIGHT
bool isGate(float kind) { return kind > 0.7; }
#else
bool isGate(float kind) { return false; }
#endif
bool isGem(int id) { return id == ID_GEM || id == ID_EMERALD || id == ID_AMETHYST; }
// what a reflected ray may hit: panes and torches let it pass
bool stopsRay(int id) { return id != 0 && id != ID_PARTIAL && (id < ID_STAINED || id > ID_PORTAL || id == ID_ICE || id == ID_SLIME || id == ID_HONEY); }
// what rain and snow do not get past: glass and panes too, though all of the sky's light does
bool stopsRain(int id) { return id != 0 && id != ID_WATER && id != ID_LEAVES && id != ID_PORTAL && id != ID_CLUSTER && id != 100 && id != 101 && id != 107 && id != 112 && id != 115 && id != 118 && id != 119 && id != 121; }
bool isVxGem(int id) { return id == VX_GEM || id == VX_EMERALD || id == VX_AMETHYST; }
// light lost per block of crystal. k: 0 diamond, 1 emerald, 2 amethyst, 3 dense ice, 4 amethyst cluster
vec3 crystalExt(int k) { return k == 0 ? vec3(1.50, 0.42, 0.20) : k == 1 ? vec3(2.8, 0.52, 1.9) : k == 2 || k == 4 ? vec3(0.95, 2.2, 0.40) : vec3(0.62, 0.19, 0.09); }
const float GEM_F0 = 43.0;       // 43..46 / 255 together with GEM_SSS marks the crystals in the G-buffer
const float GEM_SSS = 0.50;
// which crystal a stored surface is: 0 diamond, 1 emerald, 2 amethyst, 3 dense ice, 4 amethyst cluster, -1 none. flag: as stored, more than 1 in the hand
int crystalKind(float f0, float flag) {
    float c = floor(f0 * 255.0 + 0.5); if (c == 77.0) return 3;
    return c < GEM_F0 || c > GEM_F0 + 3.5 || (flag < 1.0 && abs(flag - GEM_SSS) > 0.0045) ? -1 : c > GEM_F0 + 2.5 ? 4 : int(c - GEM_F0);
}
bool isMetal(int id) { return (id >= ID_IRON && id <= ID_COPPER) || id == ID_METAL_PART || id == ID_COPPER_PLAIN || id == ID_METAL_THIN; }
#if METAL_STYLE == 1 && defined CONNECTED_BLOCKS
#define WORN_METAL      // see metal.glsl
#endif
// grain of the sprite relative to its average colour, at reduced contrast
vec3 spriteGrain(vec3 c, vec3 mean, float k) { return mix(vec3(1.0), clamp(c / max(mean, vec3(0.02)), 0.35, 1.8), k); }
#define METAL_GRAIN 0.12
#define METAL_DIFFUSE 0.26      // brushed metal scatters part of the light instead of mirroring it
// drawn as one continuous piece of material instead of a repeated sprite
bool isSeamless(int id) { return id == ID_IRON || id == ID_GOLD || id == ID_COPPER_PLAIN || id == ID_OBSIDIAN || isGem(id); }
bool isPart(int id) { return (id >= ID_STONE_PART && id <= ID_FRAMED_PART) || (id >= ID_GRANITE_PART && id <= ID_TUFF_PART) || id == ID_SANDSTONE_PART || id == ID_CRYSTALLINE_PART || id == ID_SMOOTH_PART || id == ID_WOOL_PART || id == ID_MARBLE_PART || id == ID_DRIPCONE || (id >= ID_PLASTER_PART && id <= ID_ICICLE); }
bool isLeaves(int id) { return id == ID_LEAVES || id == ID_NEEDLES || id == ID_BLOSSOM; }
// light sources with a surface of their own, see craftedMaterial
bool isGlowing(int id) { return id == 104 || id == 106 || (id >= 108 && id <= 111) || (id >= ID_GLOWSTONE && id <= ID_LANTERN); }
// How bright lava looks: less where the eye is used to the dark, or all of it turns pale
#define LAVA_MEAN vec3(1.55, 0.22, 0.011)
float lavaGlow(float sky) { return mix(0.42, 1.0, sky * smoothstep(-0.05, 0.25, sunDirW.y)) * EMISSION_STRENGTH; }
int materialOf(int id) {       // cut shapes use the material of their block
    if (id == ID_GRANITE_PART) return ID_GRANITE;
    if (id == ID_BLACKSTONE_PART) return ID_BLACKSTONE;
    if (id == ID_TUFF_PART) return ID_TUFF;
    if (id == ID_CRYSTALLINE_PART) return ID_CRYSTALLINE;
    if (id == ID_SMOOTH_PART) return ID_SMOOTH;
    if (id == ID_WOOL_PART) return ID_WOOL;
    if (id >= ID_PLASTER_PART && id <= ID_GLAZED_PART) return id == ID_PLASTER_PART ? ID_PLASTER : id == ID_CALCITE_PART ? ID_CALCITE : id == ID_PORE_PART ? ID_PORE : ID_GLAZED;
    if (id == ID_MUD) return ID_CLAY;
    if (id == ID_MARBLE_PART) return ID_MARBLE;
    if (id >= ID_BONE && id < ID_WOOL_PART) return id < ID_HAY ? ID_BONE : ID_HAY;
    if (id >= ID_STRIPPED && id <= ID_STRIPPED + 3) return ID_STRIPPED;
    if (id == ID_SANDSTONE_PART) return ID_SANDSTONE;
    return id == ID_LOG_X || id == ID_LOG_Z || id == ID_BARK ? ID_LOG : id == ID_STONE_PART ? ID_STONE : id == ID_COBBLE_PART ? ID_COBBLE : id == ID_MASONRY_PART ? ID_MASONRY : id == ID_WOOD_PART ? ID_WOOD : id == ID_FRAMED_PART ? ID_FRAMED : id;
}
// ground that keeps its id in the voxel grid
bool isNatural(int id) { return (id >= ID_SOULSAND && id <= ID_CALCITE) || (id >= ID_STONE && id <= ID_NETHER) || (id >= ID_TUFF && id <= ID_END_STONE) || (id >= ID_GRANITE && id <= ID_PORE); }
// loose ground that keeps tracks
bool isSoft(int id) { return id == ID_SAND || id == ID_SNOW || id == ID_SOULSAND || id == ID_GRAVEL; }
int voxelKind(int id) {
    if (id == ID_SAND) return VX_SAND;
    if (id == ID_SNOW) return VX_SNOW;
#ifdef CONNECTED_BLOCKS
    if (id == ID_GOLD) return VX_GOLD;
    if (isGem(id)) return id == ID_GEM ? VX_GEM : id == ID_EMERALD ? VX_EMERALD : VX_AMETHYST;
    if (isMetal(id)) return isSeamless(id) ? VX_METAL : VX_METAL_TEX;
#else
    if (isMetal(id)) return VX_METAL_TEX;
#endif
    return VX_PLAIN;
}
// coloured by the biome. Occlusion alone keeps a vertex colour grey
bool isTinted(vec3 c) { float hi = max(c.r, c.g); return hi - c.b > 0.04 * hi + 0.002; }
bool isPlant(int id) { return id >= ID_PLANT && id <= ID_VINE; }

// Every material has a switch of its own, see screen.MATERIALS. Without it a block is drawn as one of no special kind, with the texture of the resource pack: 0 a cube, 60 anything smaller.
// The voxel grid still knows what it is
int drawnAs(int id) {
#ifndef MAT_DIRT
    if (id == 42) return 0;
#endif
#ifndef MAT_PODZOL
    if (id == 17) return 0;
#endif
#ifndef MAT_MOSS
    if (id == 16) return 0;
#endif
#ifndef MAT_MUD
    if (id == 18 || id == 174) return 0;
#endif
#ifndef MAT_SAND
    if (id == 75) return 0;
#endif
#ifndef MAT_GRAVEL
    if (id == 44) return 0;
#endif
#ifndef MAT_SNOW
    if (id == 76) return 0;
#endif
#ifndef MAT_ICE
    if (id == 37) return 0;
#endif
#ifndef MAT_SOUL
    if (id == 11 || id == 12) return 0;
#endif
#ifndef MAT_NYLIUM
    if (id == 57) return 0;
#endif
#ifndef MAT_STONE
    if (id == 41) return 0; if (id == 89) return 60;
#endif
#ifndef MAT_COBBLE
    if (id == 45) return 0; if (id == 90) return 60;
#endif
#ifndef MAT_GRANITE
    if (id == 61) return 0; if (id == 64) return 60;
#endif
#ifndef MAT_DEEPSLATE
    if (id == 62) return 0;
#endif
#ifndef MAT_TUFF
    if (id == 55) return 0; if (id == 66) return 60;
#endif
#ifndef MAT_CALCITE
    if (id == 19) return 0; if (id == 182) return 60;
#endif
#ifndef MAT_DRIPSTONE
    if (id == 56) return 0; if (id == 173) return 60;
#endif
#ifndef MAT_SULFUR
    if (id == 63) return 0; if (id == 183) return 60;
#endif
#ifndef MAT_SANDSTONE
    if (id == 68) return 0; if (id == 69) return 60;
#endif
#ifndef MAT_BASALT
    if (id == 13 || id == 14) return 0;
#endif
#ifndef MAT_BLACKSTONE
    if (id == 15) return 0; if (id == 65) return 60;
#endif
#ifndef MAT_NETHERRACK
    if (id == 46) return 0;
#endif
#ifndef MAT_OBSIDIAN
    if (id == 77) return 0;
#endif
#ifndef MAT_BEDROCK
    if (id == 58) return 0;
#endif
#ifndef MAT_END_STONE
    if (id == 59) return 0;
#endif
#ifndef MAT_BRICKS
    if (id == 88) return 0; if (id == 91) return 60;
#endif
#ifndef MAT_POLISHED
    if (id == 79) return 0; if (id == 93) return 60;
#endif
#ifndef MAT_CRYSTALLINE
    if (id == 141) return 0; if (id == 142) return 60;
#endif
#ifndef MAT_SMOOTH_STONE
    if (id == 150) return 0; if (id == 151) return 60;
#endif
#ifndef MAT_CARVED
    if (id == 154) return 0;
#endif
#ifndef MAT_CONCRETE
    if (id == 67) return 0; if (id == 181) return 60;
#endif
#ifndef MAT_TERRACOTTA
    if (id == 140) return 0;
#endif
#ifndef MAT_GLAZED
    if (id == 153) return 0; if (id == 184) return 60;
#endif
#ifndef MAT_WOOL
    if (id == 147) return 0; if (id == 166) return 60;
#endif
#ifndef MAT_LOG
    if (id == 47 || id == 48 || id == 49 || id == 94) return 0;
#endif
#ifndef MAT_STRIPPED
    if (id == 143 || id == 144 || id == 145 || id == 146) return 0;
#endif
#ifndef MAT_PLANKS
    if (id == 78) return 0; if (id == 92) return 60;
#endif
#ifndef MAT_GOURD
    if (id == 155) return 0;
#endif
#ifndef MAT_HAY
    if (id == 163 || id == 164 || id == 165) return 0;
#endif
#ifndef MAT_KELP
    if (id == 159) return 0;
#endif
#ifndef MAT_COMB
    if (id == 157) return 0;
#endif
#ifndef MAT_SPONGE
    if (id == 156) return 0;
#endif
#ifndef MAT_WART
    if (id == 158) return 0;
#endif
#ifndef MAT_BONE
    if (id == 160 || id == 161 || id == 162) return 0;
#endif
#ifndef MAT_IRON
    if (id == 70) return 80;
#endif
#ifndef MAT_GOLD
    if (id == 71) return 80;
#endif
#ifndef MAT_COPPER
    if (id == 72 || id == 82) return 80;
#endif
#ifndef MAT_DIAMOND
    if (id == 73) return 0;
#endif
#ifndef MAT_EMERALD
    if (id == 84) return 0;
#endif
#ifndef MAT_AMETHYST
    if (id == 85) return 0;
#endif
#ifndef MAT_CLUSTER
    if (id == 116) return 115;
#endif
#ifndef MAT_LAPIS
    if (id == 83) return 0;
#endif
#ifndef MAT_COAL
    if (id == 86) return 0;
#endif
#ifndef MAT_ORE_COAL
    if (id == 137) return 0;
#endif
#ifndef MAT_ORE_IRON
    if (id == 136) return 0;
#endif
#ifndef MAT_ORE_COPPER
    if (id == 135) return 0;
#endif
#ifndef MAT_ORE_GOLD
    if (id == 134) return 0;
#endif
#ifndef MAT_ORE_REDSTONE
    if (id == 130) return 0;
#endif
#ifndef MAT_ORE_LAPIS
    if (id == 133) return 0;
#endif
#ifndef MAT_ORE_DIAMOND
    if (id == 131) return 0;
#endif
#ifndef MAT_ORE_EMERALD
    if (id == 132) return 0;
#endif
#ifndef MAT_ORE_QUARTZ
    if (id == 139) return 0;
#endif
#ifndef MAT_DEBRIS
    if (id == 138) return 0;
#endif
#ifndef MAT_CAMPFIRE
    if (id == 175) return 100; if (id == 176) return 101; if (id == 186) return 60;
#endif
#ifndef MAT_DRAGON_EGG
    if (id == 187) return 0;
#endif
#ifndef MAT_ICICLE
    if (id == 185) return 60; if (id == 128) return 115;
#endif
#if QUARTZ_STYLE == 0
    if (id == ID_MARBLE || id == ID_MARBLE_CUT) return 0; if (id == ID_MARBLE_PART) return ID_PARTIAL;
#endif
    return id;
}
// These keep their kind, for it also says how they shine or what grows on them
bool keepsSprite(int id) {
#if !defined MAT_GRASS && !defined COMBED
    if (id == 43) return true;
#endif
#ifndef MAT_CRYING
    if (id == 124) return true;
#endif
#ifndef MAT_JACK
    if (id == 125) return true;
#endif
#ifndef MAT_REDSTONE
    if (id == 102) return true;
#endif
#ifndef MAT_GLOWSTONE
    if (id == 122) return true;
#endif
#ifndef MAT_SEA_LANTERN
    if (id == 104) return true;
#endif
#ifndef MAT_SHROOMLIGHT
    if (id == 108) return true;
#endif
#ifndef MAT_FROGLIGHT
    if (id == 109 || id == 110 || id == 111) return true;
#endif
#ifndef MAT_MAGMA
    if (id == 106) return true;
#endif
#ifndef MAT_SCULK
    if (id == 123) return true;
#endif
    return false;
}

// procedural material parameters for vanilla textures
void builtinMaterial(int bid, vec3 alb, inout float smoothness, inout float f0, inout float emission, inout float sss) {
    int id = materialOf(bid);
    float l = luma(alb), mx = max(alb.r, max(alb.g, alb.b)), mn = min(alb.r, min(alb.g, alb.b));
    float satu = mx > 0.0 ? (mx - mn) / mx : 0.0;
    if (isLeaves(id))           { sss = 0.75; smoothness = 0.36; f0 = 0.035; }
    else if (isPlant(id))       { sss = 1.0;  smoothness = 0.10; f0 = 0.02; }
    else if (id == ID_IRON || id == ID_METAL_PART || id == ID_METAL_THIN) { smoothness = 0.80 + 0.14 * l; f0 = 1.0; }
    else if (id == ID_GOLD)     { smoothness = 0.80 + 0.14 * l; f0 = 1.0; }
    else if (id == ID_COPPER || id == ID_COPPER_PLAIN) { smoothness = 0.68 + 0.18 * l; f0 = 1.0; }
    else if (isGem(id))         { smoothness = 0.94; f0 = (GEM_F0 + float(id == ID_GEM ? 0 : id == ID_EMERALD ? 1 : 2)) / 255.0; sss = GEM_SSS; }
    else if (id == ID_LAPIS)    { smoothness = 0.34 + 0.12 * l; f0 = 0.04; }
    else if (id == ID_MINERAL)  { smoothness = 0.22 + 0.16 * l; f0 = 0.04; }
    else if (id == ID_MASONRY)  { smoothness = 0.30 + 0.12 * l; f0 = 0.035; }
    else if (id == ID_POLISHED || isSlab(id)) { smoothness = 0.78 + 0.14 * l; f0 = 0.12; }
    else if (id == ID_OBSIDIAN) { smoothness = 0.95 - 0.14 * smoothstep(0.12, 0.35, mx); f0 = 0.032; }
    else if (id == ID_SAND)     { smoothness = 0.20 + 0.3 * smoothstep(0.55, 0.8, l); }
    else if (id == ID_SNOW)     { smoothness = 0.38; sss = 0.45; }
    else if (id == ID_WOOD)     { smoothness = 0.36 + 0.1 * l; }
    else if (id == ID_ICE)      { smoothness = 1.0; f0 = ICE_F0; sss = 0.35; }
    else if (id >= ID_EMISSIVE) {
        if (id == 136 || id == 137 || id >= 138) emission = 0.0;      // iron, coal, debris, quartz do not glow
        else if (id >= 130)             emission = smoothstep(0.35, 0.65, satu) * smoothstep(0.15, 0.5, mx) * 0.30;   // ores
        else if (id == 105)             emission = 0.55 + 0.45 * l;
        else if (id == 107)             emission = 0.9;
        else if (id == 106)             emission = smoothstep(0.30, 0.85, alb.r) * smoothstep(0.2, 0.6, satu) * 0.6;
        else if (id == 100 || id == 101 || id == 118 || id == 119 || id == 120 || id == ID_LANTERN)
                                        emission = smoothstep(0.52, 0.86, mx) * smoothstep(0.30, 0.62, l + 0.1);
        else if (id == 102)             emission = smoothstep(0.45, 0.9, alb.r) * smoothstep(0.3, 0.7, satu) * 0.16;
        else if (id == 114 || id == 117 || id == ID_CRYING || id == ID_SCULK) emission = smoothstep(0.35, 0.75, mx) * satu * 0.7;
        else if (id == 115 || id == 116 || id == 121 || id == ID_FROST) emission = smoothstep(0.35, 0.9, l) * 0.25;
        else                            emission = 0.35 + 0.65 * smoothstep(0.35, 0.95, l);
    }
}
#endif
