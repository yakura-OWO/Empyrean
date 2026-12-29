#ifndef SETTINGS_GLSL
#define SETTINGS_GLSL

// ---- Shadows ----
const int shadowMapResolution = 3072; // [1024 2048 3072 4096 6144 8192]
const float shadowDistance = 128.0; // [64.0 96.0 128.0 160.0 192.0 256.0 320.0]
#define SHADOW_SAMPLES 12 // [4 6 8 12 16 24 32]
#define SHADOW_SOFTNESS 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0 4.0]
#define ENTITY_SHADOWS 1 // [0 1 2]
#define COLORED_SHADOWS
#define WATER_CAUSTICS
#define SUBSURFACE 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]

// ---- Indirect light ----
#define SSGI
#define GI_RAYS 2 // [1 2 3 4 6 8]
#define GI_STEPS 12 // [6 8 10 12 16 24]
#define GI_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define AO_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5]
#define COLORED_LIGHT
#define FAR_LAMPS
#define BLOCKLIGHT_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define EMISSION_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0 4.0]
#define MIN_LIGHT 1.0 // [0.0 0.25 0.5 1.0 2.0 4.0 8.0]
#define HANDHELD_LIGHT

// ---- Sky ----
#define VOLUMETRIC_CLOUDS
#define CLOUD_STEPS 32 // [12 16 24 32 48 64 96]
#define CLOUD_COVERAGE 1.0 // [0.4 0.6 0.8 0.9 1.0 1.1 1.2 1.4 1.6]
#define CLOUD_ALTITUDE 420 // [200 260 320 420 520 640 800]
#define CLOUD_SPEED 1.0 // [0.0 0.5 1.0 2.0 4.0 8.0]
#define CLOUD_SHADOWS
#define CIRRUS
#define AURORA 1 // [0 1 2]
#define FIREWORK_HEIGHT 1.6 // [1.0 1.2 1.4 1.6 1.8 2.0 2.5]
#define MILKY_WAY
#define RAINBOW 2 // [0 1 2]

// ---- Atmosphere & fog ----
#define VOLUMETRIC_FOG
#define VL_STEPS 16 // [6 8 12 16 24 32 48]
#define FOG_DENSITY 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0 3.0 4.0]
#define LIGHT_GLOW 1.0 // [0.0 0.5 1.0 1.5 2.0 3.0]
#define BORDER_FOG

// ---- Water ----
#define WAVE_HEIGHT 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define WATER_CLARITY 1.0 // [0.25 0.5 0.75 1.0 1.5 2.0 3.0]
#define WATER_REFRACTION
#define WATER_FOAM

// ---- Surfaces ----
#define REFLECTIONS
#define REFLECTION_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define VOXEL_REFLECTIONS
#define FAST_REFLECTIONS
#define CONNECTED_BLOCKS
#define METAL_STYLE 1 // [0 1]
#define REALISTIC_MATERIALS
#define EDGE_BLEND
#define QUARTZ_STYLE 2 // [0 1 2]
#define MAT_GRASS
#define MAT_DIRT
#define MAT_PODZOL
#define MAT_MOSS
#define MAT_MUD
#define MAT_SAND
#define MAT_GRAVEL
#define MAT_SNOW
#define MAT_ICE
#define MAT_SOUL
#define MAT_NYLIUM
#define MAT_STONE
#define MAT_COBBLE
#define MAT_GRANITE
#define MAT_DEEPSLATE
#define MAT_TUFF
#define MAT_CALCITE
#define MAT_DRIPSTONE
#define MAT_SULFUR
#define MAT_SANDSTONE
#define MAT_BASALT
#define MAT_BLACKSTONE
#define MAT_NETHERRACK
#define MAT_OBSIDIAN
#define MAT_CRYING
#define MAT_BEDROCK
#define MAT_END_STONE
#define MAT_BRICKS
#define MAT_POLISHED
#define MAT_CRYSTALLINE
#define MAT_SMOOTH_STONE
#define MAT_CARVED
#define MAT_CONCRETE
#define MAT_TERRACOTTA
#define MAT_GLAZED
#define MAT_WOOL
#define MAT_LOG
#define MAT_STRIPPED
#define MAT_PLANKS
#define MAT_LEAVES
#define MAT_GOURD
#define MAT_JACK
#define MAT_HAY
#define MAT_KELP
#define MAT_COMB
#define MAT_SPONGE
#define MAT_WART
#define MAT_BONE
#define MAT_IRON
#define MAT_GOLD
#define MAT_COPPER
#define MAT_DIAMOND
#define MAT_EMERALD
#define MAT_AMETHYST
#define MAT_CLUSTER
#define MAT_LAPIS
#define MAT_REDSTONE
#define MAT_COAL
#define MAT_ORE_COAL
#define MAT_ORE_IRON
#define MAT_ORE_COPPER
#define MAT_ORE_GOLD
#define MAT_ORE_REDSTONE
#define MAT_ORE_LAPIS
#define MAT_ORE_DIAMOND
#define MAT_ORE_EMERALD
#define MAT_ORE_QUARTZ
#define MAT_DEBRIS
#define MAT_GLOWSTONE
#define MAT_SEA_LANTERN
#define MAT_SHROOMLIGHT
#define MAT_FROGLIGHT
#define MAT_MAGMA
#define MAT_SCULK
#define MAT_LAVA
#define MAT_CAMPFIRE
#define MAT_DRAGON_EGG
#define MAT_ICICLE
#define ORE_GLOW
#define LUSH_GRASS
#define GRASS_HEIGHT 0.45 // [0.25 0.35 0.45 0.55 0.70 0.85]
#define GRASS_DISTANCE 32.0 // [16.0 24.0 32.0 40.0 48.0]
#define GRASS_DENSITY 8 // [5 8 12 16]
//#define MEADOW
#define MEADOW_HEIGHT 0.70 // [0.45 0.55 0.70 0.85 1.00]
#define MEADOW_DISTANCE 40.0 // [24.0 32.0 40.0 56.0 72.0]
#define MEADOW_DENSITY 1 // [1 2 3]
#define MEADOW_WIND 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5]
#if defined MEADOW && defined REALISTIC_MATERIALS && defined COLORED_LIGHT && defined DIM_OW
#define COMBED      // the meadow has all it needs to grow
#endif
#define SEASONS
#define SEASON_MODE 0 // [0 1 2 3 4]
#define SEASON_DAYS 8 // [1 2 4 8 16 32]
#define LUSH_LEAVES
#define GEM_SPIKES
#define NETHER_PORTAL_STYLE 1 // [0 1]
#define END_PORTAL_STYLE 1 // [0 1]
#define LEAF_DISTANCE 40.0 // [16.0 24.0 32.0 40.0 56.0 72.0]
#define PARALLAX
#define RELIEF_DEPTH 1.5 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define SURFACE_BUMP 1.0 // [0.0 0.25 0.5 0.75 1.0 1.5 2.0]
#define SSR_STEPS 16 // [8 12 16 24 32 48]
#define RAIN_PUDDLES
#define INTERACTION
#define WAVING_PLANTS
#define WAVING_LEAVES
#define LABPBR
#define NORMAL_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5]

// ---- Camera ----
#define TAA
#define RENDER_SCALE 1.0 // [0.5 0.6 0.7 0.8 0.9 1.0]
#define BLOOM 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0 3.0]
#define AUTO_EXPOSURE
#define EXPOSURE 1.0 // [0.25 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.25 1.5 1.75 2.0 3.0]
#define TONEMAP 0 // [0 1 2]
#define SATURATION 1.0 // [0.0 0.25 0.5 0.75 0.9 1.0 1.1 1.2 1.3 1.5]
#define CONTRAST 1.0 // [0.8 0.9 1.0 1.05 1.1 1.2]
#define SHARPEN 0.5 // [0.0 0.25 0.5 0.75 1.0]
#define VIGNETTE 0.5 // [0.0 0.25 0.5 0.75 1.0]
//#define DOF
#define DOF_STRENGTH 1.0 // [0.25 0.5 1.0 1.5 2.0 3.0 4.0]
//#define MOTION_BLUR
#define MOTION_BLUR_STRENGTH 0.5 // [0.25 0.5 0.75 1.0]
#define LENS_FLARE
#define WET_LENS
//#define FILM_GRAIN

// ---- Fixed engine constants ----
const float sunlightScale   = 20.0;
const float moonlightScale  = 0.14;
const float voxelDistance   = 48.0;         // chunks kept around the player regardless of view
const float entityShadowDistanceMul = 0.30;  // entities are redrawn on the CPU for the shadow map
const float shadowDistanceRenderMul = 1.0;
const float shadowIntervalSize = 2.0;
const float ambientOcclusionLevel = 1.0;
const float wetnessHalflife = 200.0;
const float drynessHalflife = 100.0;
const float centerDepthHalflife = 1.0;
const float eyeBrightnessHalflife = 6.0;
#if defined DIM_END
const float sunPathRotation = -55.0;
#else
const float sunPathRotation = -32.0; // [-60.0 -50.0 -40.0 -32.0 -25.0 -15.0 0.0 15.0 25.0 32.0 40.0 50.0 60.0]
#endif

// Iris only lists switches that are referenced by a plain #ifdef
#ifdef COLORED_SHADOWS
#endif
#ifdef WATER_CAUSTICS
#endif
#ifdef SSGI
#endif
#ifdef COLORED_LIGHT
#endif
#ifdef FAR_LAMPS
#endif
#ifdef HANDHELD_LIGHT
#endif
#ifdef VOLUMETRIC_CLOUDS
#endif
#ifdef CLOUD_SHADOWS
#endif
#ifdef CIRRUS
#endif
#ifdef MILKY_WAY
#endif
#ifdef VOLUMETRIC_FOG
#endif
#ifdef BORDER_FOG
#endif
#ifdef WATER_REFRACTION
#endif
#ifdef WATER_FOAM
#endif
#ifdef REFLECTIONS
#endif
#ifdef VOXEL_REFLECTIONS
#endif
#ifdef CONNECTED_BLOCKS
#endif
#ifdef REALISTIC_MATERIALS
#endif
#ifdef EDGE_BLEND
#endif
#ifdef MAT_GRASS
#endif
#ifdef MAT_DIRT
#endif
#ifdef MAT_PODZOL
#endif
#ifdef MAT_MOSS
#endif
#ifdef MAT_MUD
#endif
#ifdef MAT_SAND
#endif
#ifdef MAT_GRAVEL
#endif
#ifdef MAT_SNOW
#endif
#ifdef MAT_ICE
#endif
#ifdef MAT_SOUL
#endif
#ifdef MAT_NYLIUM
#endif
#ifdef MAT_STONE
#endif
#ifdef MAT_COBBLE
#endif
#ifdef MAT_GRANITE
#endif
#ifdef MAT_DEEPSLATE
#endif
#ifdef MAT_TUFF
#endif
#ifdef MAT_CALCITE
#endif
#ifdef MAT_DRIPSTONE
#endif
#ifdef MAT_SULFUR
#endif
#ifdef MAT_SANDSTONE
#endif
#ifdef MAT_BASALT
#endif
#ifdef MAT_BLACKSTONE
#endif
#ifdef MAT_NETHERRACK
#endif
#ifdef MAT_OBSIDIAN
#endif
#ifdef MAT_CRYING
#endif
#ifdef MAT_BEDROCK
#endif
#ifdef MAT_END_STONE
#endif
#ifdef MAT_BRICKS
#endif
#ifdef MAT_POLISHED
#endif
#ifdef MAT_CRYSTALLINE
#endif
#ifdef MAT_SMOOTH_STONE
#endif
#ifdef MAT_CARVED
#endif
#ifdef MAT_CONCRETE
#endif
#ifdef MAT_TERRACOTTA
#endif
#ifdef MAT_GLAZED
#endif
#ifdef MAT_WOOL
#endif
#ifdef MAT_LOG
#endif
#ifdef MAT_STRIPPED
#endif
#ifdef MAT_PLANKS
#endif
#ifdef MAT_LEAVES
#endif
#ifdef MAT_GOURD
#endif
#ifdef MAT_JACK
#endif
#ifdef MAT_HAY
#endif
#ifdef MAT_KELP
#endif
#ifdef MAT_COMB
#endif
#ifdef MAT_SPONGE
#endif
#ifdef MAT_WART
#endif
#ifdef MAT_BONE
#endif
#ifdef MAT_IRON
#endif
#ifdef MAT_GOLD
#endif
#ifdef MAT_COPPER
#endif
#ifdef MAT_DIAMOND
#endif
#ifdef MAT_EMERALD
#endif
#ifdef MAT_AMETHYST
#endif
#ifdef MAT_CLUSTER
#endif
#ifdef MAT_LAPIS
#endif
#ifdef MAT_REDSTONE
#endif
#ifdef MAT_COAL
#endif
#ifdef MAT_ORE_COAL
#endif
#ifdef MAT_ORE_IRON
#endif
#ifdef MAT_ORE_COPPER
#endif
#ifdef MAT_ORE_GOLD
#endif
#ifdef MAT_ORE_REDSTONE
#endif
#ifdef MAT_ORE_LAPIS
#endif
#ifdef MAT_ORE_DIAMOND
#endif
#ifdef MAT_ORE_EMERALD
#endif
#ifdef MAT_ORE_QUARTZ
#endif
#ifdef MAT_DEBRIS
#endif
#ifdef MAT_GLOWSTONE
#endif
#ifdef MAT_SEA_LANTERN
#endif
#ifdef MAT_SHROOMLIGHT
#endif
#ifdef MAT_FROGLIGHT
#endif
#ifdef MAT_MAGMA
#endif
#ifdef MAT_SCULK
#endif
#ifdef MAT_LAVA
#endif
#ifdef MAT_CAMPFIRE
#endif
#ifdef MAT_DRAGON_EGG
#endif
#ifdef MAT_ICICLE
#endif
#ifdef ORE_GLOW
#endif
#ifdef LUSH_LEAVES
#endif
#ifdef GEM_SPIKES
#endif
#ifdef SEASONS
#endif
#ifdef LUSH_GRASS
#endif
#ifdef MEADOW
#endif
#ifdef PARALLAX
#endif
#ifdef RAIN_PUDDLES
#endif
#ifdef INTERACTION
#endif
#ifdef WAVING_PLANTS
#endif
#ifdef WAVING_LEAVES
#endif
#ifdef LABPBR
#endif
#ifdef TAA
#endif
#ifdef AUTO_EXPOSURE
#endif
#ifdef DOF
#endif
#ifdef MOTION_BLUR
#endif
#ifdef WET_LENS
#endif
#ifdef LENS_FLARE
#endif
#ifdef FILM_GRAIN
#endif

const ivec3 VOXEL_DIM = ivec3(128);
// Above the grid, in the same images: another one that knows only lamps, in cells of FAR_CELL blocks. It gives the light further away its colour
const int FAR_FLOOR = 136, VOXEL_TALL = 200;
const ivec3 FAR_DIM = ivec3(128, 64, 128);
const float FAR_CELL = 4.0;

#endif
