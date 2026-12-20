# Empyrean

[繁體中文](README.md) | English

A Minecraft Java Edition shader pack written from scratch, for Iris only. It makes ground, blocks, ores and grass look realistic without a resource pack; if you use one, its colours are kept.

![Rendered by the offline previewer, not an in-game screenshot](docs/gallery.jpg)

<sub>Images come from the offline previewer with procedurally generated textures. They are not in-game screenshots.</sub>

## Requirements

- Iris 1.7 or newer (OptiFine is not supported)
- A graphics card with OpenGL 4.3 on Windows or Linux (macOS stops at 4.1 and cannot run it)
- Works with Distant Horizons for far terrain (optional, a vanilla render distance of 10 to 16 is recommended); Voxy is not supported

## Installation

1. Get `Empyrean.zip`: run `python tools/package.py`, the file is written to `build/`.
2. Put it into `.minecraft/shaderpacks`.
3. Select it under Video Settings → Shader Packs.

## Features

### Grass and interaction
- **Lush grass**: real blades grow on grass blocks; players and animals stand in them
- **It moves aside**: grass is pressed down where players walk and rises again within seconds; animals and boats leave traces too
- **Ripples**: walking and swimming draw a V-shaped wake, diving in makes a bigger splash

### Water
- Refraction, reflections, caustics, foam along the shore, light shafts under water
- From below, the surface shimmers and shows sky and clouds; water runs off the lens after surfacing

### Materials
- **Realistic materials**: stone, soil, sand, wood, bricks, sandstone, concrete, terracotta, wool and more each have their own structure, including stairs, slabs and walls
- **Deep relief**: joints of bricks and boards, stones and bark have real depth when seen from close by
- **Blended edges**: neighbouring ground such as sand and grass grow into each other
- **Ores**: minerals stand out of the rock and glow faintly in the dark; gems are translucent
- **Metal, gems, ice and glass**: reflect the blocks around them, even off screen; you can see through diamond, emerald, amethyst and ice
- **Armour and weapons**: keep their textures and gain reflections
- LabPBR resource packs are supported, puddles form in the rain

### Light and sky
- Soft shadows, coloured shadows of stained glass, light through plants, screen-space global illumination, coloured block light that spreads
- Atmospheric scattering, volumetric clouds and cirrus, moon phases, Milky Way, aurora, rainbows
- Volumetric fog and pulsing lava in the Nether; a black hole with gravitational lensing and nebulae in the End

### Camera
- TAA, bloom, auto exposure, AgX / ACES / Filmic, optional depth of field and motion blur

## Performance

The settings menu is available in English and Traditional Chinese, with five presets: Low, Medium, High, Ultra and Cinema. If it runs slowly, try these first:

| Setting | Notes |
|---|---|
| Grass → Lush Grass | The most expensive one. Shorten its distance, lower its quality or turn it off (off in Low) |
| Surfaces → Deep Relief | Only costs much when you stand close to brick walls or stone |
| Sun & Shadows → Entity Shadows | Heavy on the CPU with many mobs around |

GPU time measured in the offline previewer on an RTX 4070 at 1440p: about 6.8 ms for a normal day, 7.5 ms at a lake and 7.5 ms on a meadow. This covers the shaders only and is not the same as in-game FPS.

## Development

```
python tools/generate.py                        # regenerate the per-dimension stubs and noise textures
python tools/ids.py                             # regenerate block.properties / item.properties
python tools/preview/render.py --check          # compile every program
python tools/preview/render.py --matrix         # compile with every option toggled
python tools/preview/render.py noon night       # render scenes offline to build/preview
python tools/package.py                         # build the zip
```

Needs Python 3, numpy and Pillow. The previewer runs on Windows only and uses a generated test world and textures, no game assets.

## Credits

AgX polynomial approximation by Benjamin Wrensch, ACES fit by Stephen Hill, environment BRDF approximation by Brian Karis.
