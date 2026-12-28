# Empyrean

English | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

A Minecraft Java Edition shader pack written from scratch, for Iris only. It makes ground, blocks, ores and grass look realistic without a resource pack; if you use one, its colours are kept.

![Rendered by the offline previewer, not an in-game screenshot](docs/gallery.jpg)

<sub>Images come from the offline previewer with procedurally generated textures. They are not in-game screenshots.</sub>

## Requirements

- Iris 1.7 or newer (OptiFine is not supported). Every program is checked with the shader translator of Iris 1.12.5 for Minecraft 26.4.1, for Vulkan and for OpenGL
- A graphics card with OpenGL 4.3 or Vulkan on Windows or Linux (macOS stops at 4.1 and cannot run it)
- Works with Distant Horizons for far terrain (optional, a vanilla render distance of 10 to 16 is recommended). Its block textures are used where Iris passes them on; Voxy is not supported

## Installation

1. Download `Empyrean.zip` from the [latest release](https://github.com/yakura-OWO/Empyrean/releases/latest). Do not unpack it.
2. Put it into `.minecraft/shaderpacks`.
3. Select it under Video Settings → Shader Packs.

To update, replace the file and keep its name: your settings stay. The first start after an update takes longer, because the graphics driver compiles all shaders again.

To build the file yourself, run `python tools/package.py`. It is written to `build/`.

## Features

### Grass and interaction
- **Lush grass**: real blades grow on grass blocks; players and animals stand in them
- **Windswept meadow** (off by default): long grass combed by the wind takes the place of the lush grass. Every blade is thin and bends; gusts keep changing their direction, strength and size and roll over the land to the horizon; walking through presses the grass aside
- **Lush leaves**: real sprigs, needles and cherry blossoms grow out of leaf blocks, with branches inside the crown, and the crown of every tree nearby is rounded
- **It moves aside**: grass and flowers lean over where players walk and rise again within seconds; animals and boats leave traces too
- **Tracks**: walking through sand, red sand, snow, gravel, soul sand, mud and clay ploughs a shallow furrow with raised sides that stays for a while
- **Ripples**: walking and swimming draw a V-shaped wake, diving in makes a bigger splash

![Trees with real leaves, cherry blossoms, branches inside the crown, a meadow](docs/plants.jpg)

![The windswept meadow: at noon, at sunset, a gust from close by, in autumn](docs/meadow.jpg)

### Seasons
- Spring, summer, autumn and winter follow the in-game calendar, 8 days each by default, or stay fixed on one
- **Plants**: flowers and cherry petals in spring, fireflies on summer nights, coloured and falling leaves in autumn, bare trees in winter
- **Snow**: settles on natural ground, trees and distant LODs in winter, and rain turns into snowfall. This is only how it looks: no snow blocks are placed and crops grow as usual
- Jungles, savannas and deserts stay as they are

![Spring, summer night, autumn and winter](docs/seasons.jpg)

### Water
- Refraction, reflections, caustics, foam along the shore, light shafts under water
- From below, the surface shimmers and shows sky and clouds; water runs off the lens after surfacing

![A lake, the wake of a swimmer, the surface from below, a waterfall](docs/water.jpg)

### Materials
- **Realistic materials**: stone, soil, sand, wood, bricks, sandstone, concrete, terracotta, glazed terracotta, marble for quartz, knitted wool, sponge, honeycomb and more each have their own structure, including stairs, slabs and walls
- **Deep relief**: joints of bricks and boards, stones and bark have real depth when seen from close by
- **Blended edges**: neighbouring ground grows into each other: soil, sand and gravel spread over the rock beside them, without a pattern that repeats
- **Ores**: minerals stand out of the rock and glow faintly in the dark; gems are translucent. Coloured outlines that redstone or x-ray style resource packs draw around ores are kept as a raised frame
- **Crystals on ores**: crystals grow out of diamond and emerald ore exactly where the texture shows the mineral
- **Campfires, dripstone**: campfires become leaning logs in a ring of stones with real flames, pointed dripstone becomes round stone
- **Blocks of Minecraft 26**: sulfur, cinnabar and bricks of ice have their own materials, icicles and sulfur spikes are round, ice crystals grow as clear prisms, cracks show in brittle ice
- **Worn or polished metal**: brush strokes, tarnish and verdigris that run on from block to block, or smooth as a mirror
- **Metal, gems, ice and glass**: reflect the blocks around them, even off screen; you can see through diamond, emerald, amethyst and ice
- **Armour and weapons**: keep their textures and gain reflections
- **Rain**: the ground gets wet and puddles form. Under a roof it stays dry and free of snow, also under glass
- LabPBR resource packs are supported

![Wood, bricks, marble, glazed terracotta, sponge, honeycomb, rock, knitted wool, worn metal and campfires](docs/materials.jpg)

![Crystals, ores, mirrors and the coloured shadows of stained glass](docs/minerals.jpg)

### Light and sky
- Soft shadows, coloured shadows of stained glass, light through plants, screen-space global illumination, coloured block light that spreads, lamps that light up great halls beyond the 15 blocks of the game
- Atmospheric scattering, volumetric clouds and cirrus, moon phases, Milky Way, aurora, rainbows
- **Fireworks**: more than twice as large, and every kind becomes a shell of a real display: chrysanthemum with a coloured core (small ball), golden willow (large ball), double star, creeper with a golden waterfall, crossette (burst), long glittering tails (trail) and strobes (twinkle)

![Aurora, rainbow, moonlight and fireworks](docs/sky.jpg)

### Nether, End and portals
- **Nether**: cracked volcanic rock, volumetric fog in the colour of the biome and flowing, pulsing lava
- **End**: pale stone full of craters under a black hole with gravitational lensing and nebulae
- **See-through portals**: Nether portals, End portals and End gateways show an imagined view of the world behind them, with real depth. It is not your actual terrain. The swirl and the stars are still there: each portal has its own style option
- **Dragon egg**: black overlapping scales with violet light in the gaps that beats like a heart, a purple glow on its surroundings and slivers of light that rise around it

![The Nether, the End, portals from both sides, the End portal and the dragon egg](docs/worlds.jpg)

### Camera
- TAA, bloom, auto exposure, AgX / ACES / Filmic, optional depth of field and motion blur

## Performance

The settings menu is available in English and Traditional Chinese, with six presets: Turbo, Low, Medium, High, Ultra and Cinema. Turbo keeps all effects of High, with thinner grass, and calculates the picture at half the width and height. If it runs slowly, try these first:

| Setting | Notes |
|---|---|
| Camera → Internal Resolution | Calculates the picture smaller and puts it together at full size over several frames. Helps everywhere; fine detail gets softer |
| Grass and Leaves → Lush Grass | The most expensive one. Shorten its distance, lower its density or turn it off (off in Low, less dense in Medium) |
| Grass and Leaves → Windswept Meadow | Off by default. Takes about 0.5 to 1 ms per frame more than Lush Grass at its default height, about 2 ms more on slopes, and about the same as Lush Grass at full height. If it runs slowly, lower its density first, then its distance |
| Grass and Leaves → Lush Leaves | Costs time when you stand close to or inside a tree. Shorten its distance or turn it off |
| Surfaces → Deep Relief | Only costs much when you stand close to brick walls or stone |
| Sun & Shadows → Entity Shadows | Heavy on the CPU with many mobs around |

GPU time measured in the offline previewer on an RTX 4070 at 1440p: about 7.4 ms for a normal day, 7.6 ms at a lake at sunset, 9.8 ms in front of trees and 9.7 ms on a meadow, with the default settings; about 10.3 ms on that meadow with Windswept Meadow turned on. This covers the shaders only and is not the same as in-game FPS.

### DLSS, FSR and XeSS

The pack works with the mod [Super Resolution](https://modrinth.com/mod/superresolution), which brings DLSS, FSR and XeSS. Choose one of them in the settings of the mod. It then takes the place of TAA and Internal Resolution of this pack, and the scale is set in the mod. FSR 1, SGSR and Anime4K are switched off: they only enlarge a single frame and would make this pack noisy. So far this has only been tested in the offline previewer with a stand-in, not with real DLSS, FSR or XeSS in the game.

## Development

```
python tools/generate.py                        # regenerate the per-dimension stubs and noise textures
python tools/ids.py                             # regenerate block, item and particle.properties
python tools/preview/render.py --check          # compile every program
python tools/preview/render.py --matrix         # compile with every option toggled
python tools/preview/render.py noon night       # render scenes offline to build/preview
python tools/package.py                         # build the zip
python tools/testmap.py                         # build the in-game test map
```

Needs Python 3, numpy and Pillow. The previewer runs on Windows only and uses a generated test world and textures, no game assets.

### Test map

`tools/testmap.py` writes `build/EmpyreanTest.zip`, a data pack for Minecraft 26.4 that builds a test map inside the game: walls of every material, stairs and slabs, lawns, pools, coloured glass, a dark cave with ores and lights, redstone, armour and tools, the blocks of Minecraft 26. Best used in a new creative superflat world.

1. Put the zip into the `datapacks` folder of the world and run `/reload`.
2. Run `/function empyrean:start` and click the button. **It replaces everything within 112 blocks east and 178 blocks south of you and cannot be undone.**
3. `/function empyrean:tour` shows a menu that takes you to each part, `/function empyrean:clear` removes the map.
4. `/function empyrean:fireworks` sets off every kind of firework one after the other in front of you, also without the map. `/function empyrean:fireworks_stop` ends it.

## Credits

AgX polynomial approximation by Benjamin Wrensch, ACES fit by Stephen Hill, filmic curve by John Hable, environment BRDF approximation by Brian Karis. The licenses of the first two are in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).

## License

Copyright © 2026 yakura-OWO. Empyrean is available under [Creative Commons Attribution-NonCommercial 4.0 International](https://creativecommons.org/licenses/by-nc/4.0/) (CC BY-NC 4.0); the full text is in [LICENSE](LICENSE). In short:

- You may change it and share it, with or without changes
- Name the original author, link to this repository, and say what you changed
- No commercial use

For example: `Based on Empyrean by yakura-OWO (https://github.com/yakura-OWO/Empyrean), CC BY-NC 4.0, modified`

The parts listed in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) keep their own licenses.
