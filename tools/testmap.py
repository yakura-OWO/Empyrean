"""Builds build/EmpyreanTest.zip, a data pack that puts up a test map for the shaders inside the game. Run: python tools/testmap.py

Put the zip into <world>/datapacks, /reload, then /function empyrean:start. Made for Minecraft 26.4.
Blocks are placed through macros: a block the game version does not know is skipped instead of breaking the whole function.
"""
import json, zipfile
from pathlib import Path
R = Path(__file__).resolve().parent.parent; OUT = R / "build" / "EmpyreanTest.zip"
DYES = "white light_gray gray black brown red orange yellow lime green cyan light_blue blue purple magenta pink".split()
WOODS = "oak spruce birch jungle acacia dark_oak mangrove cherry pale_oak poplar".split()
W, D, H = 112, 178, 20              # size of the map; it starts at the corner where the player stands and grows to the east and south
F = {}                              # function name -> commands
STOPS = []                          # (title, x, y, z, yaw, pitch)

def fill(f, a, b, block, mode=""):
    """Split so that no command touches more than 32768 blocks"""
    (x0, y0, z0), (x1, y1, z1) = [min(p) for p in zip(a, b)], [max(p) for p in zip(a, b)]
    step = max(1, 32768 // ((x1 - x0 + 1) * (z1 - z0 + 1)))
    for y in range(y0, y1 + 1, step): F[f].append(f"fill ~{x0} ~{y} ~{z0} ~{x1} ~{min(y + step - 1, y1)} ~{z1} {block}{' ' + mode if mode else ''}")
def put(f, x, y, z, block): F[f].append(f"setblock ~{x} ~{y} ~{z} {block}")
def call(f, x, y, z, fn, **kw): F[f].append(f"execute positioned ~{x} ~{y} ~{z} run function empyrean:{fn} " + "{" + ",".join(f'{k}:"{v}"' for k, v in kw.items()) + "}")
ZH = {"New blocks": "新方塊", "Ice cave": "冰洞", "Sulfur cave": "硫磺洞", "New plants": "新植物", "Stone": "石材", "Soil": "土壤", "Nether": "地獄", "Polished": "磨製", "Bricks": "磚塊", "Sandstone": "砂岩", "Planks": "木板", "Logs": "原木", "Metal": "金屬", "Minerals": "礦物塊", "Ores": "礦石", "Deep ores": "深層礦石", "Terracotta": "陶土", "Concrete": "混凝土", "Wool": "羊毛",
    "Glazed": "釉陶", "Others": "其他", "Stairs, slabs, walls": "樓梯半磚牆", "Stairs, slabs, walls 2": "樓梯半磚牆 2", "Lawn": "草地", "Lawn: animals": "草地：動物", "Lawn: hill": "草地：坡", "Lawn: borders": "草地：交界", "Waterfall": "瀑布", "Basins": "淺水池", "Basin: smooth stone": "平滑石頭水池", "Deep pool": "深水池",
    "Deep pool: window": "水池側窗", "Under water": "水下", "Glass": "玻璃", "Coloured light": "彩色透光", "Mirrors": "反射", "Dark cave: ores": "暗洞礦石", "Light sources": "光源", "Redstone": "紅石", "Armour and tools": "盔甲武器", "Enchanted": "附魔裝備"}
def sign(f, x, y, z, text, rot=0): call(f, x, y, z, "sign", t=text, r=rot)
def stop(title, x, y, z, yaw=180, pitch=15): STOPS.append((f"{ZH[title]} {title}", x, y, z, yaw, pitch))

# ---- helpers that run inside the game ----
F["sign"] = ["$setblock ~ ~ ~ oak_sign[rotation=$(r)]{front_text:{messages:[\"$(t)\",\"\",\"\",\"\"]}}"]
# a sample: 3 wide, 2 high, its name in the language of the player on a sign in front
F["sample"] = ["$fill ~ ~ ~ ~2 ~1 ~ $(b)", "$setblock ~1 ~ ~1 oak_sign[rotation=0]{front_text:{messages:[{translate:\"block.minecraft.$(n)\"},\"\",\"\",\"\"]}}"]
F["one"] = ["$setblock ~ ~ ~ $(b)"]
# every shape that is cut from a block. b: the block, s: how stairs, slabs and walls are called
F["shape"] = ["$fill ~ ~ ~ ~1 ~1 ~ $(b)", "$fill ~3 ~ ~ ~5 ~ ~ $(s)_stairs[facing=north]", "$fill ~3 ~ ~2 ~4 ~ ~2 $(s)_slab[type=bottom]", "$setblock ~5 ~ ~2 $(s)_slab[type=double]", "$fill ~ ~2 ~ ~1 ~2 ~ $(s)_slab[type=top]",
              "$setblock ~3 ~1 ~ $(s)_stairs[facing=south,half=top]", "$fill ~ ~ ~2 ~1 ~ ~2 $(w)", "$setblock ~2 ~ ~3 oak_sign[rotation=0]{front_text:{messages:[{translate:\"block.minecraft.$(n)\"},\"\",\"\",\"\"]}}"]

def ground():
    F["ground"] = []; fill("ground", (0, 0, 0), (W - 1, H, D - 1), "air"); fill("ground", (0, -1, 0), (W - 1, -1, D - 1), "smooth_stone"); fill("ground", (0, -2, 0), (W - 1, -2, D - 1), "stone")

def samples():
    """Walls of plain cubes, sorted by material"""
    rows = [("Stone", "stone granite diorite andesite deepslate tuff calcite dripstone_block cobblestone mossy_cobblestone cobbled_deepslate smooth_stone bedrock infested_stone end_stone".split()),
        ("Soil", "grass_block dirt coarse_dirt rooted_dirt podzol mycelium mud packed_mud clay moss_block pale_moss_block sand red_sand gravel snow_block".split()),
        ("Nether", "netherrack soul_sand soul_soil basalt smooth_basalt blackstone gilded_blackstone crimson_nylium warped_nylium magma_block nether_wart_block warped_wart_block ancient_debris obsidian crying_obsidian".split()),
        ("Polished", "polished_granite polished_diorite polished_andesite polished_deepslate polished_blackstone polished_tuff polished_basalt quartz_block smooth_quartz quartz_pillar chiseled_quartz_block purpur_block purpur_pillar smooth_stone prismarine".split()),
        ("Bricks", "bricks stone_bricks mossy_stone_bricks cracked_stone_bricks chiseled_stone_bricks deepslate_bricks deepslate_tiles nether_bricks red_nether_bricks mud_bricks tuff_bricks end_stone_bricks polished_blackstone_bricks prismarine_bricks resin_bricks".split()),
        ("Sandstone", "sandstone smooth_sandstone cut_sandstone chiseled_sandstone red_sandstone smooth_red_sandstone cut_red_sandstone chiseled_red_sandstone terracotta dark_prismarine sea_lantern bone_block packed_ice blue_ice ice".split()),
        ("Planks", [w + "_planks" for w in WOODS] + "crimson_planks warped_planks bamboo_planks bamboo_mosaic bookshelf crafting_table".split()),
        ("Logs", [w + "_log" for w in WOODS] + "crimson_stem warped_stem bamboo_block stripped_oak_log stripped_birch_log stripped_cherry_log".split()),
        ("Metal", "iron_block gold_block netherite_block copper_block exposed_copper weathered_copper oxidized_copper cut_copper chiseled_copper copper_grate raw_iron_block raw_gold_block raw_copper_block heavy_core anvil".split()),
        ("Minerals", "diamond_block emerald_block lapis_block redstone_block coal_block amethyst_block budding_amethyst slime_block honey_block glowstone shroomlight ochre_froglight verdant_froglight pearlescent_froglight sculk".split()),
        ("Ores", "coal_ore iron_ore copper_ore gold_ore redstone_ore lapis_ore diamond_ore emerald_ore nether_gold_ore nether_quartz_ore oak_leaves spruce_leaves birch_leaves cherry_leaves azalea_leaves flowering_azalea_leaves".split()),
        ("Deep ores", [f"deepslate_{o}_ore" for o in "coal iron copper gold redstone lapis diamond emerald".split()] + "infested_stone infested_cobblestone infested_deepslate infested_stone_bricks".split()),
        ("Terracotta", [d + "_terracotta" for d in DYES]), ("Concrete", [d + "_concrete" for d in DYES]), ("Wool", [d + "_wool" for d in DYES]), ("Glazed", [d + "_glazed_terracotta" for d in DYES]),
        ("Others", "pumpkin jack_o_lantern melon hay_block sponge wet_sponge target note_block jukebox honeycomb_block dried_kelp_block tnt bee_nest composter barrel lodestone".split())]
    F["samples"] = []
    for r, (title, names) in enumerate(rows):
        z = 4 + r * 5; call("samples", 1, 0, z, "sign", t=f"{ZH[title]} {title}", r=0)
        for k, n in enumerate(names):
            b = n + ("[axis=y]" if n.endswith(("_log", "_stem", "_pillar")) else "[persistent=true]" if n.endswith("_leaves") else ""); call("samples", 3 + k * 4, 0, z, "sample", b=b, n=n)
        stop(title, 32, 0, z + 4)

def shapes():
    kinds = [("stone", "stone", "stone_brick_wall"), ("cobblestone", "cobblestone", "cobblestone_wall"), ("andesite", "andesite", "andesite_wall"), ("granite", "granite", "granite_wall"), ("blackstone", "blackstone", "blackstone_wall"), ("tuff", "tuff", "tuff_wall"),
        ("stone_bricks", "stone_brick", "stone_brick_wall"), ("bricks", "brick", "brick_wall"), ("deepslate_tiles", "deepslate_tile", "deepslate_tile_wall"), ("nether_bricks", "nether_brick", "nether_brick_wall"), ("mud_bricks", "mud_brick", "mud_brick_wall"), ("prismarine", "prismarine", "prismarine_wall"),
        ("sandstone", "sandstone", "sandstone_wall"), ("red_sandstone", "red_sandstone", "red_sandstone_wall"), ("polished_andesite", "polished_andesite", "andesite_wall"), ("polished_deepslate", "polished_deepslate", "polished_deepslate_wall"), ("quartz_block", "quartz", "quartz_pillar"), ("purpur_block", "purpur", "purpur_pillar")] \
        + [(w + "_planks", w, w + "_fence") for w in ("oak", "spruce", "birch", "dark_oak", "cherry", "crimson")]
    F["shapes"] = []
    for k, (b, s, w) in enumerate(kinds): call("shapes", 72 + k % 4 * 9, 0, 4 + k // 4 * 7, "shape", b=b, s=s, w=w, n=b)
    put("shapes", 72, 0, 46, "smooth_stone_slab[type=bottom]"); put("shapes", 73, 0, 46, "smooth_stone_slab[type=double]"); put("shapes", 74, 0, 46, "smooth_stone")
    stop("Stairs, slabs, walls", 88, 1, 12); stop("Stairs, slabs, walls 2", 88, 1, 40)

def lawn():
    """Big lawn with steps, plants, a pit, animals, small patches and paths"""
    f = "lawn"; F[f] = []; x, z = 70, 52
    fill(f, (x, -1, z), (x + 39, -1, z + 27), "grass_block"); fill(f, (x + 26, 0, z), (x + 39, 0, z + 10), "grass_block"); fill(f, (x + 31, 1, z), (x + 39, 1, z + 6), "grass_block"); fill(f, (x + 35, 2, z), (x + 39, 2, z + 3), "grass_block")
    fill(f, (x + 4, -1, z + 18), (x + 8, -1, z + 22), "air"); fill(f, (x + 4, -2, z + 18), (x + 8, -2, z + 22), "grass_block")                       # pit, one block deep
    for k, b in enumerate(("sand", "dirt_path", "podzol", "gravel", "stone", "moss_block")): fill(f, (x + 12 + k * 4, -1, z + 20), (x + 14 + k * 4, -1, z + 25), b)      # borders that blend
    for k, p in enumerate("short_grass fern dandelion poppy cornflower oxeye_daisy azure_bluet red_tulip".split()):
        for j in range(3): put(f, x + 12 + k * 3, 0, z + 13 + j, p)
    for k, p in enumerate("tall_grass large_fern sunflower rose_bush lilac peony".split()):
        put(f, x + 12 + k * 3, 0, z + 17, p + "[half=lower]"); put(f, x + 12 + k * 3, 1, z + 17, p + "[half=upper]")
    for k, b in enumerate(("oak_fence", "torch", "stone_slab", "white_carpet", "rail", "oak_pressure_plate", "lantern", "campfire")): put(f, x + 2 + k * 2, 0, z + 10, b)       # things that stand on grass
    fill(f, (x, 0, z), (x + 10, 0, z + 8), "oak_fence", "outline"); fill(f, (x + 1, 0, z + 1), (x + 9, 0, z + 7), "air")
    for k, m in enumerate(("cow", "sheep", "pig", "chicken", "rabbit", "horse")): F[f].append(f"summon {m} ~{x + 2 + k} ~ ~{z + 3 + k % 3} {{PersistenceRequired:1b,Tags:[\"empyrean\"]}}")
    for k, (t, l) in enumerate((("oak", "oak"), ("birch", "birch"), ("cherry", "cherry"), ("dark_oak", "dark_oak"))):
        a = x + 14 + k * 3; fill(f, (a - 1, 3, z + 3), (a + 1, 4, z + 5), l + "_leaves[persistent=true]"); fill(f, (a, 0, z + 4), (a, 4, z + 4), t + "_log")
    fill(f, (x + 2, 0, z + 25), (x + 8, 0, z + 27), "netherrack"); fill(f, (x + 4, 0, z + 25), (x + 6, 0, z + 27), "grass_block")                    # small patch on other ground
    stop("Lawn", x + 18, 0, z + 24); stop("Lawn: animals", x + 5, 0, z + 14); stop("Lawn: hill", x + 24, 0, z + 12, 235, 5); stop("Lawn: borders", x + 22, 2, z + 30, 180, 35)

def water():
    f = "water"; F[f] = []; z = 92
    # basins: the same steps (1, 2, 3, 5 blocks of water) in different materials
    for k, b in enumerate(("white_concrete", "smooth_stone", "dirt", "sand", "dark_prismarine")):
        a = 2 + k * 11; fill(f, (a, 0, z), (a + 9, 5, z + 13), b)
        for d, (z0, z1) in zip((1, 2, 3, 5), ((1, 3), (4, 6), (7, 9), (10, 12))): fill(f, (a + 1, 6 - d, z + z0), (a + 8, 5, z + z1), "water")
    stop("Basins", 28, 7, z + 17, 180, 35); stop("Basin: smooth stone", 18, 6, z + 13, 180, 40)
    # deep pool to swim in, a window to look in from the side, boats, a waterfall, an ice sheet
    a = 62; fill(f, (a, 0, z), (a + 30, 7, z + 25), "sandstone"); fill(f, (a + 1, 1, z + 1), (a + 29, 7, z + 24), "water"); fill(f, (a + 1, 1, z + 1), (a + 29, 1, z + 24), "sand"); fill(f, (a + 8, 1, z + 25), (a + 22, 5, z + 25), "glass")
    for k, b in enumerate(("stone", "gold_block", "diamond_block", "sea_lantern", "white_concrete")): fill(f, (a + 4 + k * 5, 2, z + 14), (a + 5 + k * 5, 3 + k % 3, z + 15), b)
    fill(f, (a + 1, 8, z), (a + 9, 17, z), "stone"); fill(f, (a + 1, 8, z + 1), (a + 1, 17, z + 1), "stone"); fill(f, (a + 9, 8, z + 1), (a + 9, 17, z + 1), "stone"); fill(f, (a + 2, 16, z + 1), (a + 8, 16, z + 1), "water")        # a curtain, seven wide
    fill(f, (a + 24, 7, z + 1), (a + 29, 7, z + 8), "ice")
    for k in range(4): put(f, a + 10 + k * 3, 2, z + 20, "seagrass"); put(f, a + 11 + k * 3, 2, z + 18, "sea_pickle[pickles=4,waterlogged=true]")
    for k, m in enumerate(("oak_boat", "birch_chest_boat")): F[f].append(f"summon {m} ~{a + 10 + k * 5} ~8 ~{z + 6} {{Tags:[\"empyrean\"]}}")
    for m in ("cod", "tropical_fish", "squid", "dolphin"): F[f].append(f"summon {m} ~{a + 15} ~5 ~{z + 10} {{PersistenceRequired:1b,FromBucket:1b,Tags:[\"empyrean\"]}}")
    for k in range(8): fill(f, (a - 1, k, z + 24 - k), (a - 1, k, z + 24 - k), "sandstone_stairs[facing=north]")
    stop("Waterfall", a + 5, 9, z + 9, 180, -12); stop("Deep pool", a + 15, 9, z + 23, 180, 15); stop("Deep pool: window", a + 15, 1, z + 30, 180, 0); stop("Under water", a + 15, 3, z + 20, 180, -35)

def glass():
    f = "glass"; F[f] = []; z = 110
    for k, d in enumerate(DYES): fill(f, (2 + k * 3, 0, z), (3 + k * 3, 2, z), d + "_stained_glass")
    for k, d in enumerate(DYES): fill(f, (2 + k * 3, 0, z + 4), (3 + k * 3, 1, z + 4), d + "_stained_glass_pane")
    fill(f, (50, 0, z), (54, 2, z), "glass"); fill(f, (50, 0, z + 4), (54, 1, z + 4), "glass_pane"); fill(f, (56, 0, z), (58, 2, z), "tinted_glass")
    # roofs of coloured glass above white ground: light through one, two and three layers
    fill(f, (2, -1, z + 9), (30, -1, z + 16), "white_concrete")
    for k, d in enumerate(("red", "yellow", "lime", "cyan", "blue", "magenta")): fill(f, (3 + k * 4, 4, z + 10), (6 + k * 4, 4, z + 15), d + "_stained_glass")
    fill(f, (3, 6, z + 13), (26, 6, z + 15), "light_blue_stained_glass"); fill(f, (3, 8, z + 15), (26, 8, z + 15), "yellow_stained_glass")
    # mirror corner
    fill(f, (36, -1, z + 9), (46, -1, z + 18), "iron_block"); fill(f, (36, 0, z + 9), (46, 3, z + 9), "gold_block"); fill(f, (36, 0, z + 10), (36, 3, z + 18), "iron_block")
    for k, b in enumerate(("ice", "red_wool", "diamond_block", "amethyst_block", "sea_lantern")): put(f, 38 + k * 2, 0, z + 13, b)       # ice melts next to a light
    stop("Glass", 28, 0, z + 8); stop("Coloured light", 16, 0, z + 18, 180, 20); stop("Mirrors", 43, 0, z + 18, 170, 12)

def cave():
    """Closed, dark room: glowing ores, light sources of every colour"""
    f = "cave"; F[f] = []; x, z = 2, 130
    fill(f, (x, 0, z), (x + 44, 6, z + 16), "deepslate"); fill(f, (x + 1, 0, z + 1), (x + 21, 5, z + 15), "air"); fill(f, (x + 23, 0, z + 1), (x + 43, 5, z + 15), "air")
    ores = "coal iron copper gold redstone lapis diamond emerald".split()
    for k, o in enumerate(ores): fill(f, (x + 2 + k * 2, 1, z), (x + 2 + k * 2, 1, z), f"deepslate_{o}_ore"); fill(f, (x + 3 + k * 2, 3, z), (x + 3 + k * 2, 3, z), f"{o}_ore"); put(f, x + 2 + k * 2, 0, z + 15, f"deepslate_{o}_ore")
    for k, o in enumerate(("nether_gold_ore", "nether_quartz_ore", "ancient_debris")): put(f, x, 1 + k, z + 4 + k * 3, o)
    for k in range(3): put(f, x + 18, k, z + 8, "amethyst_block"); put(f, x + 17, k, z + 8, "amethyst_cluster[facing=west]")
    lights = "torch soul_torch redstone_torch lantern soul_lantern end_rod glowstone sea_lantern shroomlight magma_block ochre_froglight verdant_froglight pearlescent_froglight jack_o_lantern crying_obsidian campfire soul_campfire beacon".split()
    for k, b in enumerate(lights):
        a, c = x + 24 + k % 6 * 3, z + 3 + k // 6 * 4; put(f, a, 0, c, b)
        if k % 6 < 5: fill(f, (a + 1, 0, c - 1), (a + 1, 2, c + 1), "white_concrete")
    for k, b in enumerate(("redstone_lamp", "furnace", "candle[candles=4,lit=true]", "glow_lichen[down=true]")): put(f, x + 26 + k * 4, 0, z + 14, b)
    fill(f, (x + 10, 0, z + 16), (x + 11, 2, z + 16), "air"); fill(f, (x + 33, 0, z + 16), (x + 34, 2, z + 16), "air")
    stop("Dark cave: ores", x + 10, 0, z + 12, 180, 0); stop("Light sources", x + 33, 0, z + 14, 180, 10)

def redstone():
    f = "redstone"; F[f] = []; x, z = 52, 128
    fill(f, (x, -1, z), (x + 20, -1, z + 12), "smooth_stone")
    for k, b in enumerate(("repeater[facing=east]", "comparator[facing=east]", "lever[face=floor]", "redstone_torch", "observer", "piston[facing=up]", "sticky_piston[facing=up]", "dispenser", "dropper", "hopper", "target", "daylight_detector", "redstone_lamp", "note_block[note=12]", "tripwire_hook", "stone_button[face=floor]", "lightning_rod", "sculk_sensor", "crafter", "copper_bulb")): put(f, x + 1 + k % 10 * 2, 0, z + 1 + k // 10 * 3, b)
    put(f, x + 1, 0, z + 8, "redstone_block"); fill(f, (x + 2, 0, z + 8), (x + 17, 0, z + 8), "redstone_wire[east=side,west=side]"); put(f, x + 18, 0, z + 8, "redstone_lamp")
    for k, b in enumerate(("rail", "powered_rail", "detector_rail", "activator_rail")): fill(f, (x + 1 + k * 3, 0, z + 10), (x + 2 + k * 3, 0, z + 10), b)
    stop("Redstone", x + 10, 1, z + 14, 180, 30)

def figures():
    f = "figures"; F[f] = []; x, z = 78, 122; item = lambda i, n="": f'{{id:"minecraft:{i}",count:1{n}}}'
    fill(f, (x, -1, z), (x + 30, -1, z + 14), "smooth_stone"); glint = ',components:{"minecraft:enchantment_glint_override":true}'
    for row, extra in enumerate(("", glint)):
        for k, (a, t) in enumerate((("leather", "wooden"), ("chainmail", "stone"), ("copper", "copper"), ("iron", "iron"), ("golden", "golden"), ("diamond", "diamond"), ("netherite", "netherite"))):
            worn = ",".join(f"{s}:{item(f'{a}_{p}', extra)}" for s, p in (("feet", "boots"), ("legs", "leggings"), ("chest", "chestplate"), ("head", "helmet"))); tool = ("sword", "axe")[row]
            F[f].append(f'summon armor_stand ~{x + 3 + k * 4}.5 ~ ~{z + 4 + row * 5}.5 {{ShowArms:1b,NoBasePlate:0b,Tags:["empyrean"],equipment:{{{worn},mainhand:{item(t + "_" + tool, extra)}{",offhand:" + item("shield") if a == "iron" else ""}}}}}')
    for k, i in enumerate(("bow", "crossbow", "trident", "mace", "fishing_rod", "elytra")): F[f].append(f'summon armor_stand ~{x + 3 + k * 4}.5 ~ ~{z + 12}.5 {{ShowArms:1b,Tags:["empyrean"],equipment:{{mainhand:{item(i)}}}}}')
    stop("Armour and tools", x + 13, 0, z + 9, 180, 8); stop("Enchanted", x + 13, 0, z + 14, 180, 8)

def newer():
    """What came after 1.21.4: sulfur and cinnabar, bricks of ice and snow, icicles, crystals, poplars, copper of all kinds, small plants"""
    f = "newer"; F[f] = []; z = 150
    for row, names in enumerate(("sulfur potent_sulfur polished_sulfur sulfur_bricks chiseled_sulfur cinnabar polished_cinnabar cinnabar_bricks chiseled_cinnabar packed_ice_bricks chiseled_packed_ice brittle_ice snow_bricks",
                                 "red_poplar_leaves orange_poplar_leaves yellow_poplar_leaves oak_shelf poplar_shelf dried_ghast creaking_heart trial_spawner vault copper_chest copper_golem_statue resin_block")):
        for k, n in enumerate(names.split()): call(f, 3 + k * 4, 0, z + row * 5, "sample", b=n + ("[persistent=true]" if n.endswith("_leaves") else ""), n=n)
    for k, (b, s, w) in enumerate((("sulfur", "sulfur", "sulfur_wall"), ("cinnabar", "cinnabar", "cinnabar_wall"), ("packed_ice_bricks", "packed_ice_brick", "packed_ice_brick_wall"), ("snow_bricks", "snow_brick", "snow_brick_wall"), ("calcite", "calcite", "calcite_wall"), ("white_concrete", "white_concrete", "poplar_fence"))):
        call(f, 58 + k * 9, 0, z, "shape", b=b, s=s, w=w, n=b)
    # a cave of ice and one of sulfur, open to the south
    for x, b in ((2, "packed_ice"), (18, "sulfur")): fill(f, (x, -1, z + 12), (x + 13, 5, z + 22), b); fill(f, (x + 1, 0, z + 13), (x + 12, 4, z + 22), "air")
    for k in range(5):
        a, c = 4 + k * 2, z + 14 + k % 3 * 2; drops = ("base", "middle", "frustum", "tip")[-(1 + k % 4):]
        for j, th in enumerate(drops): put(f, a, 4 - j, c, f"icicle[vertical_direction=down,thickness={th}]")
        put(f, a, 0, c + 1, "ice_crystal" if k % 2 else "icicle[vertical_direction=up,thickness=tip]"); put(f, 20 + k * 2, 4, c, "sulfur_spike[vertical_direction=down]"); put(f, 21 + k * 2, 0, c + 1, "sulfur_spike[vertical_direction=up]")
    fill(f, (34, -1, z + 12), (56, -1, z + 22), "grass_block"); fill(f, (58, -1, z + 12), (70, -1, z + 22), "sand")
    for k, p in enumerate(("wildflowers[flower_amount=4]", "leaf_litter[segment_amount=4]", "bush", "firefly_bush", "open_eyeblossom", "closed_eyeblossom", "poplar_sapling")): fill(f, (35 + k * 3, 0, z + 14), (36 + k * 3, 0, z + 15), p)
    for k, p in enumerate(("short_dry_grass", "tall_dry_grass")): fill(f, (59 + k * 3, 0, z + 14), (60 + k * 3, 0, z + 15), p)
    put(f, 66, 0, z + 14, "cactus"); put(f, 66, 1, z + 14, "cactus_flower"); fill(f, (38, 0, z + 19), (38, 4, z + 19), "poplar_log"); fill(f, (36, 5, z + 17), (40, 7, z + 21), "red_poplar_leaves[persistent=true]")
    for k, b in enumerate(("copper_torch", "copper_lantern", "exposed_copper_lantern", "weathered_copper_lantern", "oxidized_copper_lantern", "copper_chain", "copper_bars", "oxidized_copper_bars", "oxidized_lightning_rod")): put(f, 74 + k * 3, 0, z + 14, b)
    stop("New blocks", 28, 0, z + 9); stop("Ice cave", 8, 0, z + 21, 180, -8); stop("Sulfur cave", 24, 0, z + 21, 180, -8); stop("New plants", 48, 0, z + 21, 180, 15)

def views():
    """Something to stand on below the viewpoints that are above the ground"""
    F["views"] = []
    for t, x, y, z, *_ in STOPS:
        if y > 0 and "Under water" not in t: put("views", x, y - 1, z, "smooth_stone")

def control():
    F["start"] = ['tellraw @s {"text":"\\nEmpyrean test map","color":"aqua","bold":true}',
        f'tellraw @s {{"text":"生成測試地圖將覆蓋以玩家為基準，向東 {W} 格、向南 {D} 格、高 {H + 3} 格範圍內的原有方塊，且無法復原。建議在新建立的創造模式超平坦世界中使用。","color":"yellow"}}',
        f'tellraw @s {{"text":"Generating the test map overwrites all blocks within {W} blocks east, {D} blocks south and {H + 3} blocks of height from the player. This cannot be undone. Using a new superflat world in Creative mode is recommended.","color":"gray"}}',
        'tellraw @s {"text":"[ 開始生成 / Generate ]","color":"green","click_event":{"action":"run_command","command":"/function empyrean:build"},"hover_event":{"action":"show_text","value":"/function empyrean:build"}}']
    c = [(x, z) for x in range(0, W + 16, 16) for z in range(0, D + 16, 16)]
    F["build"] = ["execute if entity @e[type=marker,tag=empyrean_origin] run tellraw @s {\"text\":\"測試地圖已存在，請先移除 / A test map already exists. Remove it first: /function empyrean:clear\",\"color\":\"red\"}", "execute unless entity @e[type=marker,tag=empyrean_origin] align xyz run function empyrean:build_begin"]
    F["build_begin"] = ['summon marker ~ ~ ~ {Tags:["empyrean_origin"]}', f"forceload add ~ ~ ~{W} ~{D}", 'tellraw @s {"text":"正在載入區域，5 秒後開始生成 / Loading the area. Generation starts in 5 seconds","color":"gray"}', "schedule function empyrean:build_step1 5s"]
    at = "execute as @e[type=marker,tag=empyrean_origin,limit=1] at @s run function empyrean:"
    F["build_step1"] = [at + "ground", "schedule function empyrean:build_step2 10t"]
    F["build_step2"] = [at + p for p in ("samples", "shapes", "lawn")] + ["schedule function empyrean:build_step3 10t"]
    F["build_step3"] = [at + p for p in ("water", "glass", "cave", "redstone", "figures", "newer", "views")] + [at + "unload", 'tellraw @a {"text":"測試地圖已生成 / Test map generated. /function empyrean:tour","color":"green"}', "execute as @a run function empyrean:tour"]
    F["unload"] = [f"forceload remove ~ ~ ~{W} ~{D}"]
    F["clear"] = ['tellraw @s {"text":"請先站在測試地圖範圍內。範圍內的方塊將全部清空，不會恢復原有地形 / Stand inside the test map first. All blocks in the area are removed, and the original terrain is not restored.","color":"yellow"}', 'tellraw @s {"text":"[ 移除測試地圖 / Remove ]","color":"red","click_event":{"action":"run_command","command":"/function empyrean:clear_now"}}']
    F["clear_now"] = ["kill @e[tag=empyrean]", at + "clear_area", "kill @e[type=marker,tag=empyrean_origin]", 'tellraw @s {"text":"已移除 / Removed","color":"green"}']
    F["clear_area"] = [f"forceload add ~ ~ ~{W} ~{D}"]; fill("clear_area", (0, -2, 0), (W - 1, H, D - 1), "air"); F["clear_area"] += [f"kill @e[type=item,dx={W},dy={H},dz={D}]", f"forceload remove ~ ~ ~{W} ~{D}"]
    link = lambda t, c, col="aqua": {"text": f"[{t}] ", "color": col, "click_event": {"action": "run_command", "command": "/" + c}}
    tour = ['tellraw @s {"text":"\\nEmpyrean 測試地圖：點擊傳送 / Click to teleport","color":"gold"}']; F["tour"] = tour
    for k in range(0, len(STOPS), 5): tour.append("tellraw @s " + json.dumps([""] + [link(s[0], f"function empyrean:go/{k + j}") for j, s in enumerate(STOPS[k:k + 5])]))
    tour.append("tellraw @s " + json.dumps(["", link("正午 Noon", "time set noon", "yellow"), link("日落 Sunset", "time set 12300", "yellow"), link("夜晚 Night", "time set midnight", "yellow"), link("晴天 Clear", "weather clear", "gray"), link("下雨 Rain", "weather rain", "gray"), link("關閉夜視 Night vision off", "effect clear @s night_vision", "gray")]))
    for k, (t, x, y, z, yaw, pitch) in enumerate(STOPS): F[f"go/{k}"] = [f"execute at @e[type=marker,tag=empyrean_origin,limit=1] run tp @s ~{x}.5 ~{y} ~{z}.5 {yaw} {pitch}"]

def fireworks():
    """All fireworks one after the other in front of the player, works anywhere: every shape, then with trails and with twinkling, then rockets of several stars"""
    W0 = 16777215; shapes = {"small_ball": ("小型球 Small ball", 0xFF4030), "large_ball": ("大型球 Large ball", 0xFFC030), "star": ("星形 Star", 0x40A0FF), "creeper": ("苦力怕 Creeper", 0x50F040), "burst": ("散射 Burst", 0xD050FF)}
    s = lambda shape, col, fade=(), trail=0, twinkle=0: (shape, col, fade, trail, twinkle)
    show = [(n, [s(k, (c,))]) for k, (n, c) in shapes.items()] + [(n + " + 尾跡 trail", [s(k, (c,), (), 1)]) for k, (n, c) in shapes.items()] + [(n + " + 閃爍 twinkle", [s(k, (c,), (), 0, 1)]) for k, (n, c) in shapes.items()]
    show += [("純白 White", [s("large_ball", (W0,))]), ("漸變色 Fading", [s("large_ball", (0xFF4030,), (0x40A0FF,))])]
    yakura = [("星河夢境", [s("large_ball", (58879, 3499263), (11228671,), 1), s("small_ball", (W0,), (7602175,), 0, 1)]), ("黃金之雨", [s("large_ball", (16756515, 16770688), (16736802,), 1), s("burst", (16774077,), (16760125,), 1, 1)]),
        ("櫻花之吻", [s("star", (16724047, 16740756), (16770466,), 1), s("star", (16775659,), (16729224,), 0, 1)]), ("極光幻想", [s("burst", (5439407, 65518), (4487167,), 1), s("large_ball", (10905343,), (65488,), 0, 1)]),
        ("苦力怕之魂", [s("creeper", (8388352,), (65433,), 0, 1), s("small_ball", (36693,), (11271985,), 1)]),
        ("天穹終章", [s("large_ball", (16721534, 16746812), (16770972,), 1), s("large_ball", (6641151, 1698559), (16755455,), 0, 1), s("star", (W0,), (16758846,), 1, 1), s("burst", (16755656, 16775116), (13138431,), 1), s("small_ball", (16776156,), (16732066,), 0, 1)])]
    show += yakura + [("六重奏 全 15 段", [x for _, v in yakura for x in v])]
    for k, (name, stars) in enumerate(show):
        ex = ",".join(f'{{"shape":"{a}","colors":[I;{",".join(map(str, c))}]' + (f',"fade_colors":[I;{",".join(map(str, d))}]' if d else "") + (',"has_trail":true' if t else "") + (',"has_twinkle":true' if w else "") + "}" for a, c, d, t, w in stars)
        F[f"fw/{k}"] = [f'execute at @e[type=marker,tag=empyrean_fw,limit=1] run summon firework_rocket ~ ~ ~ {{"LifeTime":26,"FireworksItem":{{"id":"minecraft:firework_rocket","count":1,"components":{{"minecraft:fireworks":{{"flight_duration":2,"explosions":[{ex}]}}}}}}}}',
            f"title @a actionbar " + json.dumps({"text": f"{k + 1}/{len(show)}  {name}", "color": "gold"}, ensure_ascii=False), f"schedule function empyrean:fw/{k + 1} 80t replace" if k + 1 < len(show) else "schedule function empyrean:fireworks_stop 100t replace"]
    # the last thing the player sees is the sky right in front of them, whatever way they turn afterwards
    F["fireworks"] = ["function empyrean:fireworks_stop", 'execute at @s rotated ~ 0 positioned ^ ^4 ^42 run summon marker ~ ~ ~ {Tags:["empyrean_fw"]}', "schedule function empyrean:fw/0 40t replace"]
    F["fireworks_stop"] = [f"schedule clear empyrean:fw/{k}" for k in range(len(show))] + ["kill @e[type=marker,tag=empyrean_fw]"]
    F["tour"].append("tellraw @s " + json.dumps(["", {"text": "[依序施放所有煙火 / All fireworks] ", "color": "light_purple", "click_event": {"action": "run_command", "command": "/function empyrean:fireworks"}}, {"text": "[停止 / Stop]", "color": "red", "click_event": {"action": "run_command", "command": "/function empyrean:fireworks_stop"}}]))

def check():
    """What can be told without the game: balanced brackets, bounds, command sizes, unique stops"""
    import re
    for n, cmds in F.items():
        assert cmds, n
        for c in cmds:
            q, depth, esc = None, [], False
            for ch in c:
                if esc: esc = False; continue
                if ch == "\\": esc = True
                elif q: q = None if ch == q else q
                elif ch in "\"'": q = ch
                elif ch in "{[(": depth.append(ch)
                elif ch in "}])": assert depth and "{[(".index(depth.pop()) == "}])".index(ch), (n, c)
            assert q is None and not depth, (n, c)
            if "tellraw" in c: json.loads(c[c.index("{" if "@s {" in c or "@a {" in c else "["):])
            if m := re.match(r"fill ~(-?\d+) ~(-?\d+) ~(-?\d+) ~(-?\d+) ~(-?\d+) ~(-?\d+)", c):
                a = list(map(int, m.groups())); assert all(a[i] <= a[i + 3] for i in range(3)) and (a[3] - a[0] + 1) * (a[4] - a[1] + 1) * (a[5] - a[2] + 1) <= 32768, (n, c)
                assert 0 <= a[0] and a[3] < W and 0 <= a[2] and a[5] < D and a[1] >= -2 and a[4] <= H, ("outside the map", n, c)
            elif m := re.match(r"(?:setblock|execute positioned|summon \w+) ~(-?\d+)\S* ~(-?\d*)\S* ~(-?\d+)", c): assert 0 <= int(m[1]) < W and 0 <= int(m[3]) < D, ("outside the map", n, c)
    for f in re.findall(r"empyrean:([\w/]+)", " ".join(c for v in F.values() for c in v)): assert f in F, f
    return sum(map(len, F.values()))

for part in (ground, samples, shapes, lawn, water, glass, cave, redstone, figures, newer, views, control, fireworks): part()
total = check(); OUT.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("pack.mcmeta", json.dumps({"pack": {"min_format": 129, "max_format": 129, "description": "Empyrean test map: /function empyrean:start"}}))
    for n, cmds in F.items(): z.writestr(f"data/empyrean/function/{n}.mcfunction", "\n".join(cmds) + "\n")
print(OUT, f"{len(F)} functions, {total} commands, {len(STOPS)} stops")
