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
