# Empyrean

English | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

> [!IMPORTANT]
> **AI Development Notice**
>
> This project began with my curiosity about how well AI can develop software on its own. I wanted to know how far a Minecraft shader pack could go if its development were left entirely to AI.
>
> The technical design, code, implementation and performance optimization were all done by AI. My role was to define requirements, decide the design direction and give feedback from playing the game.
>
> The source code has not undergone a comprehensive human review. Undiscovered bugs, performance issues and compatibility problems may remain.

A shader pack for Minecraft Java Edition (Iris only).

It adds realistic materials and depth to terrain, blocks, ores and vegetation without an additional resource pack. If a resource pack is installed, its colors are kept.

![Empyrean](docs/gallery.jpg)

<sub>Rendered in the offline previewer with generated textures. Not an in-game screenshot.</sub>

## Requirements

- Iris 1.7 or later (OptiFine is not supported)
- A GPU supporting OpenGL 4.3 or Vulkan
- Windows or Linux (macOS is not supported)

Distant Horizons can be used to display distant terrain. A vanilla render distance of 10 to 16 chunks is recommended. Its block textures are used if Iris provides them.

Voxy is not currently supported.

## Installation

1. Download `Empyrean.zip` from the [latest release](https://github.com/yakura-OWO/Empyrean/releases/latest). Do not extract it.
2. Place it in `.minecraft/shaderpacks`.
3. Select `Empyrean.zip` under **Video Settings → Shader Packs**.

To update, overwrite the old file. Keep the original file name to retain your settings.

The shaders have to be compiled the first time they are loaded and after each update, so loading may take longer.

## Features

### Vegetation and Interaction

- **Lush Grass**  
  Generates individual 3D blades on grass blocks, with wind and entity interaction.

- **Windswept Meadow** (off by default)  
  An alternative grass mode with longer, thinner blades. Changes in wind direction, wind speed and gust size form waves in the grass, and blades bend to both sides as players pass.

- **Lush Leaves**  
  Generates twigs, needles or cherry blossoms according to the tree species, and gives nearby tree crowns a rounder shape.

- **Plant interaction**  
  Plants lean away from passing players and mobs, then recover within a few seconds.

- **Ground deformation**  
  Walking on sand, red sand, snow, gravel, soul sand, mud or clay leaves a depression with slightly raised edges, which recovers over time.

- **Water interaction**  
  Moving through water, swimming and boating create ripples and wakes. Jumping into water creates larger waves.

![Lush leaves, cherry blossoms, branches and grass](docs/plants.jpg)

![Windswept Meadow](docs/meadow.jpg)

### Seasons

Seasons follow the in-game time. Each season lasts 8 in-game days by default, and a fixed season can be selected in the settings.

| Season | Changes |
|---|---|
| Spring | Small flowers on the ground and falling cherry petals |
| Summer | Fireflies at night |
| Autumn | Leaves change color and fall |
| Winter | Trees lose their leaves, snow covers the ground, trees and distant terrain, and rain turns into snow |

Jungles, savannas and deserts are not affected by the seasons.

> [!NOTE]
> Seasonal changes and snow cover are visual effects only. No snow blocks are placed, and crop growth is not affected.

![Seasons](docs/seasons.jpg)

### Water

- Reflection, refraction and caustics
- Dynamic waves and shoreline foam
- Underwater volumetric light
- Surface refraction and sky rendering as seen from underwater
- Water running down the lens after surfacing

![Lake, ripples, underwater view and waterfall](docs/water.jpg)

### Materials

Procedural materials and LabPBR resource packs are supported. The following effects do not require an additional resource pack.

- **Realistic materials**  
  Dedicated materials for stone, dirt, sand, wood, bricks, sandstone, concrete, terracotta, glazed terracotta, quartz, wool, sponge, honeycomb and other blocks, including stairs, slabs and walls. Each block can be turned off separately in the settings, and quartz can look like marble or plain quartz.

- **Surface relief**  
  Adds depth to brick joints, plank seams, rock and bark.

- **Material blending**  
  Materials of adjacent blocks blend where they meet. For example, sand next to rock extends slightly onto the rock, which makes block borders and repeating textures less visible.

- **Ores**  
  Minerals protrude slightly from the rock and glow faintly in the dark. Some gems are translucent. If a resource pack adds colored borders to ores, the borders are kept and given depth.

- **Mineral crystals**  
  Diamond and emerald ores grow crystals at the positions of the minerals in the original texture.

- **Campfires and dripstone**  
  Campfires have remodeled logs, stones and flames. Pointed dripstone is cylindrical.

- **Metal**  
  Available in a worn and a polished style. Brush marks, oxidation and verdigris continue across blocks.

- **Reflections and translucent materials**  
  Metal, gems, ice and glass reflect their surroundings, including blocks outside the screen. Light passes through diamond, emerald, amethyst and ice.

- **Armor and weapons**  
  Keep their original textures, with reflections added according to the material.

- **Wetness and puddles**  
  The ground gradually becomes wet and forms puddles in rain. Areas under a roof, including glass roofs, are not affected by rain or snow.

- **Minecraft 26 blocks**  
  Dedicated materials for sulfur, cinnabar and ice bricks, and remodeled icicles, sulfur spikes, ice crystals and brittle ice.

![Block materials](docs/materials.jpg)

![Ores, crystals, mirror reflections and stained glass](docs/minerals.jpg)

### Lighting and Sky

#### Lighting

- Soft shadows
- Colored shadows from stained glass
- Light transmission through plants
- Screen-space global illumination (SSGI)
- Colored block light with light propagation
- Distant light sources beyond the vanilla limit of 15 blocks

#### Sky

- Atmospheric scattering
- Volumetric clouds and cirrus
- Moon phases and the Milky Way
- Auroras and rainbows

#### Fireworks

The appearance and particles of vanilla fireworks have been redesigned, and their size has been increased to more than twice the original.

| Vanilla firework | Effect |
|---|---|
| Small Ball | Chrysanthemum with a colored core |
| Large Ball | Golden willow |
| Star-shaped | Double-layered star |
| Creeper-shaped | Creeper face with a golden waterfall |
| Burst | Splits a second time |
| Trail | Glittering tails |
| Twinkle | White strobe |

![Aurora, rainbow, moonlight and fireworks](docs/sky.jpg)

### Nether, End and Portals

- **Nether**  
  Cracked volcanic rock, volumetric fog that varies by biome, and lava with flowing and pulsing effects.

- **End**  
  Redesigned end stone, nebulae and a black hole with gravitational lensing.

- **Portals**  
  Nether portals, End portals and End gateways show a simulated view of the corresponding dimension with depth. Each type can be switched back to the swirl or star effect in the settings.

- **Dragon egg**  
  Redesigned scales with periodically changing purple light between them, surrounded by particles.

> [!NOTE]
> Portal views are simulated by the shader pack and do not show the actual terrain at the destination.

![The Nether, the End, portals and the dragon egg](docs/worlds.jpg)

### Camera and Post-Processing

- Temporal anti-aliasing (TAA)
- Bloom
- Auto exposure
- Tone mapping (AgX / ACES / Filmic)
- Depth of field (optional)
- Motion blur (optional)

## Performance

The settings menu is available in English, Simplified Chinese and Traditional Chinese, with six quality presets.

**Turbo / Low / Medium / High / Ultra / Cinema**

Turbo keeps all effects of High, but reduces grass density and halves the width and height of the internal render resolution.

If you run into performance problems, adjust the following settings first.

| Setting | Description |
|---|---|
| Camera → Internal Resolution | Lowers the actual render resolution and reconstructs the image from several frames. Improves performance considerably at the cost of some detail. |
| Grass and Leaves → Lush Grass | High performance cost. Reduce its density and distance first, or turn it off. Off in the Low preset, and less dense in Medium. |
| Grass and Leaves → Windswept Meadow | Off by default. Reduce its density first, then its distance if necessary. |
| Grass and Leaves → Lush Leaves | High cost near trees or inside tree crowns. Reduce its distance or turn it off. |
| Surfaces → Deep Relief | Most noticeable when viewing brick walls, rock and similar surfaces up close. |
| Sun & Shadows → Entity Shadows | Adds rendering cost when many mobs are present. Try turning it off if the frame rate drops in places such as animal farms. |

### Benchmarks

Measured in the offline previewer.

- GPU: NVIDIA GeForce RTX 4070
- Resolution: 2560 × 1440
- Settings: default (except for Windswept Meadow)

| Scene | GPU render time |
|---|---:|
| Normal daytime | 7.4 ms |
| Lake at sunset | 7.6 ms |
| Trees up close | 9.8 ms |
| Lush Grass | 9.7 ms |
| Windswept Meadow | 10.3 ms |

Compared with Lush Grass at its default settings, Windswept Meadow adds about 0.5 to 1 ms per frame, or about 2 ms on slopes. With Lush Grass at its highest settings, the cost of both is similar.

> [!NOTE]
> These figures cover only the GPU render time of the shaders. They do not include the cost of Minecraft or other mods and cannot be converted directly into in-game FPS.

### DLSS, FSR and XeSS

> [!WARNING]
> This feature has only been tested with a substitute implementation in the offline previewer. DLSS, FSR and XeSS have not been tested in the game, so stability and compatibility problems may occur.

Empyrean integrates the following upscaling technologies provided by the [Super Resolution](https://modrinth.com/mod/superresolution) mod.

- NVIDIA DLSS
- AMD FSR
- Intel XeSS

After installing the mod, select an upscaling technology in its settings.

It replaces the built-in TAA and Internal Resolution setting, and the render scale is then controlled by the mod.

FSR 1, SGSR and Anime4K are disabled because they upscale from a single frame, which tends to produce noise.

## Development

### Prerequisites

- Python 3
- NumPy
- Pillow

The offline previewer currently runs on Windows only. Its test world and textures are generated and contain no original Minecraft assets.

### Tools

```bash
# Regenerate the entry files of each dimension and the noise textures
python tools/generate.py

# Regenerate block, item and particle.properties
python tools/ids.py

# Compile all shaders
python tools/preview/render.py --check

# Toggle each option and test compilation
python tools/preview/render.py --matrix

# Render specific scenes offline
python tools/preview/render.py noon night

# Package the shader pack
python tools/package.py

# Generate the data pack for in-game testing
python tools/testmap.py
```

Offline renders are saved to `build/preview/`, and the packaged shader pack to `build/`.

### Test Map

`python tools/testmap.py` creates `build/EmpyreanTest.zip`.

This data pack for Minecraft 26.4 builds test scenes in the game. They include block materials, stairs, slabs, grass, water, stained glass, ores, light sources, redstone, armor, weapons and the blocks added in Minecraft 26.

> [!CAUTION]
> Generating the test map overwrites all blocks within 112 blocks east and 178 blocks south of the player. This cannot be undone.
>
> Using a new superflat world in Creative mode is recommended.

#### Usage

1. Place `EmpyreanTest.zip` in the `datapacks` folder of the world.
2. Enter the game and run `/reload`.
3. Run `/function empyrean:start` and click the button to start.

#### Commands

| Command | Function |
|---|---|
| `/function empyrean:start` | Opens the test map generation prompt |
| `/function empyrean:tour` | Opens the teleport menu for the test scenes |
| `/function empyrean:clear` | Removes the test map without restoring the original terrain |
| `/function empyrean:fireworks` | Launches each type of firework in turn |
| `/function empyrean:fireworks_stop` | Stops the fireworks |

The fireworks test does not require the test map.

## Credits

Some algorithms in this project are based on the work of the following authors.

| Item | Author |
|---|---|
| AgX polynomial approximation | Benjamin Wrensch |
| ACES fit | Stephen Hill |
| Filmic tone mapping curve | John Hable |
| Environment BRDF approximation | Brian Karis |

See [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) for the AgX and ACES license terms.

## License

Copyright © 2026 yakura-OWO

This project is licensed under [CC BY-NC 4.0 (Attribution-NonCommercial 4.0 International)](https://creativecommons.org/licenses/by-nc/4.0/).

- Modification and redistribution of original or modified versions are permitted.
- You must credit the original author and include a link to this project and the license information.
- If you make changes, you must indicate what was changed.
- Commercial use is not permitted.

See [LICENSE](LICENSE) for the full terms.

### Attribution Example

> Based on [Empyrean by yakura-OWO](https://github.com/yakura-OWO/Empyrean), licensed under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Changes were made.

Third-party content listed in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) remains under its own license terms.
