"""Writes block.properties / item.properties from one table. Run: python tools/ids.py"""
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent / "shaders"
DYES = "white orange magenta light_blue yellow lime pink gray light_gray cyan purple blue brown green red black".split()
WOODS = "oak spruce birch jungle acacia dark_oak mangrove cherry pale_oak bamboo crimson warped poplar".split()
COPPER = [a + b for a in ("", "waxed_") for b in ("", "exposed_", "weathered_", "oxidized_")]

B = {}
def add(i, names): B.setdefault(i, []).extend(names.split() if isinstance(names, str) else names)

add(10, "water flowing_water")
for k, d in enumerate(DYES): add(20 + k, [f"{d}_stained_glass", f"{d}_stained_glass_pane"])
add(36, "glass glass_pane"); add(37, "ice frosted_ice packed_ice blue_ice brittle_ice"); add(38, "slime_block"); add(39, "honey_block")
add(40, "nether_portal")
add(41, "stone infested_stone"); add(61, "granite diorite andesite"); add(62, "deepslate infested_deepslate"); add(59, "end_stone"); add(63, "sulfur potent_sulfur sulfur_slab:type=double"); add(183, "sulfur_stairs sulfur_slab:type=bottom sulfur_slab:type=top sulfur_wall"); add(61, "cinnabar")
add(11, "soul_sand"); add(12, "soul_soil"); add(13, "basalt"); add(14, "smooth_basalt"); add(15, "blackstone gilded_blackstone"); add(16, "moss_block pale_moss_block"); add(17, "podzol mycelium"); add(18, "clay packed_mud"); add(174, "mud"); add(19, "calcite")
add(182, "calcite_stairs calcite_slab:type=bottom calcite_slab:type=top calcite_wall"); add(19, "calcite_slab:type=double")
add(55, "tuff"); add(56, "dripstone_block"); add(57, "crimson_nylium warped_nylium"); add(58, "bedrock")
add(42, "dirt coarse_dirt rooted_dirt dirt_path grass_block:snowy=true")
add(43, "grass_block:snowy=false")
add(44, "gravel suspicious_gravel"); add(45, "cobblestone mossy_cobblestone cobbled_deepslate infested_cobblestone")
add(46, "netherrack")
TREES = [w for w in WOODS if w not in ("bamboo", "crimson", "warped")]
logs = [f"{w}_log" for w in TREES] + ["crimson_stem", "warped_stem"]; bare = ["stripped_" + l for l in logs] + ["bamboo_block", "stripped_bamboo_block"]
for k, axis in enumerate("yxz"): add(47 + k, [f"{l}:axis={axis}" for l in logs])     # the axis tells bark from end grain
for k, axis in enumerate("yxz"): add(143 + k, [f"{l}:axis={axis}" for l in bare])
for i, p in ((94, ""), (146, "stripped_")): add(i, [f"{p}{w}_wood" for w in TREES] + [f"{p}{w}_hyphae" for w in ("crimson", "warped")])
add(50, [f"{w}_leaves" for w in WOODS[:9] if w not in ("spruce", "cherry")] + ["azalea_leaves", "flowering_azalea_leaves", "red_poplar_leaves", "orange_poplar_leaves", "yellow_poplar_leaves"]); add(152, "spruce_leaves"); add(168, "cherry_leaves")
add(51, """short_grass grass fern dead_bush bush short_dry_grass tall_dry_grass leaf_litter wildflowers pink_petals dandelion poppy blue_orchid allium azure_bluet red_tulip orange_tulip
 white_tulip pink_tulip oxeye_daisy cornflower lily_of_the_valley wither_rose torchflower open_eyeblossom closed_eyeblossom sugar_cane wheat carrots potatoes beetroots
 torchflower_crop sweet_berry_bush nether_wart crimson_roots warped_roots nether_sprouts seagrass kelp kelp_plant brown_mushroom red_mushroom attached_melon_stem attached_pumpkin_stem
 melon_stem pumpkin_stem red_shrub golden_dandelion warped_fungus crimson_fungus""")
add(51, [f"{w}_sapling" for w in ("oak", "spruce", "birch", "jungle", "acacia", "dark_oak", "cherry", "pale_oak", "poplar")])
tall = "tall_grass large_fern sunflower lilac rose_bush peony tall_seagrass pitcher_plant small_dripleaf".split()
add(52, [f"{t}:half=lower" for t in tall]); add(53, [f"{t}:half=upper" for t in tall])
add(54, "vine weeping_vines weeping_vines_plant twisting_vines twisting_vines_plant hanging_roots spore_blossom pale_hanging_moss mangrove_propagule")
# blocks that must not stop light in the voxel grid
add(35, "tinted_glass")
partial = "lever tripwire tripwire_hook rail powered_rail detector_rail activator_rail ladder cobweb scaffolding flower_pot lily_pad big_dripleaf moss_carpet pale_moss_carpet snow bamboo bamboo_sapling bubble_column cactus cake redstone_wire repeater comparator brewing_stand sea_pickle turtle_egg end_rod barrier light chorus_plant decorated_pot".split()
# more that do not fill their block. Without an id they would stop light like a cube
partial += """straw_bed cactus_flower shelf_mushroom dried_ghast sniffer_egg resin_clump sculk_vein frogspawn cocoa azalea flowering_azalea big_dripleaf_stem pitcher_crop
 daylight_detector composter grindstone stonecutter piston_head structure_void""".split()
partial += [f"{d}{c}_coral{s}" for d in ("", "dead_") for c in ("tube", "brain", "bubble", "fire", "horn") for s in ("", "_fan", "_wall_fan")]
partial += ["potted_" + p for p in ("""torchflower oak_sapling spruce_sapling birch_sapling jungle_sapling acacia_sapling cherry_sapling dark_oak_sapling pale_oak_sapling poplar_sapling mangrove_propagule
 fern dandelion golden_dandelion poppy blue_orchid allium azure_bluet red_tulip orange_tulip white_tulip pink_tulip oxeye_daisy cornflower lily_of_the_valley wither_rose red_mushroom brown_mushroom
 dead_bush cactus bamboo crimson_fungus warped_fungus crimson_roots warped_roots azalea_bush flowering_azalea_bush open_eyeblossom closed_eyeblossom""").split()]
for p in ("sea_pickle", "end_rod", "snow"): partial.remove(p)
add(60, partial)
for w in WOODS:
    add(60, [f"{w}_{s}" for s in "door trapdoor sign wall_sign hanging_sign wall_hanging_sign shelf".split()])
    add(92, [f"{w}_{s}" for s in "fence fence_gate pressure_plate button slab:type=bottom slab:type=top stairs".split()]); add(78, [f"{w}_slab:type=double"])
add(92, "bamboo_mosaic_stairs bamboo_mosaic_slab:type=bottom bamboo_mosaic_slab:type=top petrified_oak_slab:type=bottom petrified_oak_slab:type=top"); add(78, "bamboo_mosaic_slab:type=double petrified_oak_slab:type=double")
# stairs, slabs and walls look like the block they are cut from but do not fill their cell
CUT = ("stairs", "slab:type=bottom", "slab:type=top")
for part, full, walls, names in ((89, 41, "", "stone"), (64, 61, "andesite granite diorite cinnabar", "andesite granite diorite cinnabar"), (65, 15, "blackstone", "blackstone"), (66, 55, "tuff", "tuff"),
    (69, 68, "sandstone red_sandstone", "sandstone red_sandstone smooth_sandstone smooth_red_sandstone cut_sandstone cut_red_sandstone"),
    (90, 45, "cobblestone mossy_cobblestone cobbled_deepslate", "cobblestone mossy_cobblestone cobbled_deepslate"),
    (91, 88, "stone_brick mossy_stone_brick brick nether_brick red_nether_brick deepslate_brick deepslate_tile mud_brick prismarine end_stone_brick polished_blackstone_brick tuff_brick sulfur_brick cinnabar_brick polished_calcite_brick snow_brick resin_brick",
     "stone_brick mossy_stone_brick brick nether_brick red_nether_brick deepslate_brick deepslate_tile mud_brick prismarine prismarine_brick end_stone_brick polished_blackstone_brick tuff_brick purpur dark_prismarine sulfur_brick cinnabar_brick polished_calcite_brick snow_brick resin_brick"),
    (93, 79, "polished_blackstone polished_deepslate polished_tuff polished_sulfur polished_cinnabar polished_calcite", "polished_blackstone polished_deepslate polished_tuff polished_sulfur polished_cinnabar polished_calcite"),
    (184, 153, "packed_ice_brick", "packed_ice_brick"),
    (170, 169, "", "quartz smooth_quartz"),
    (151, 150, "", "smooth_stone"),
    (142, 141, "", "polished_andesite polished_granite polished_diorite")):
    add(part, [f"{s}_{k}" for s in names.split() for k in CUT if (s, k) not in (("smooth_stone", "stairs"), ("cut_sandstone", "stairs"), ("cut_red_sandstone", "stairs"))] + [f"{s}_wall" for s in walls.split()])
    add(full, [f"{s}_slab:type=double" for s in names.split()])
add(91, "nether_brick_fence")
add(166, [f"{d}_carpet" for d in DYES] + [f"{d}_wool_{k}" for d in DYES for k in CUT]); add(60, [f"{d}_{s}" for d in DYES for s in ("bed", "banner", "wall_banner")])
add(181, [f"{d}_concrete_{k}" for d in DYES for k in CUT]); add(89, "stone_button stone_pressure_plate"); add(93, "polished_blackstone_button polished_blackstone_pressure_plate")
add(70, "iron_block netherite_block")
add(87, "iron_bars chain iron_chain iron_door iron_trapdoor hopper lightning_rod heavy_core bell heavy_weighted_pressure_plate light_weighted_pressure_plate")
add(87, [f"{c}{s}" for c in COPPER for s in ("copper_bars", "copper_chain", "lightning_rod") if c + s != "lightning_rod"])
add(80, "anvil chipped_anvil damaged_anvil cauldron"); add(80, [f"{c}{s}" for c in COPPER for s in ("copper_chest", "copper_golem_statue")])
add(86, "coal_block raw_gold_block raw_iron_block raw_copper_block")
add(71, "gold_block")
add(72, [f"{c}{s}" for c in COPPER for s in ("cut_copper", "chiseled_copper", "copper_grate", "cut_copper_stairs", "cut_copper_slab", "copper_door", "copper_trapdoor")])
add(82, [("waxed_" if c.startswith("waxed_") else "") + (c.replace("waxed_", "") + "copper" if c not in ("", "waxed_") else "copper_block") for c in COPPER])
add(73, "diamond_block"); add(84, "emerald_block"); add(85, "amethyst_block budding_amethyst"); add(83, "lapis_block")
add(154, "polished_basalt purpur_pillar lodestone calcite_pillar chiseled_cinnabar chiseled_sulfur chiseled_soulshale chiseled_tuff chiseled_tuff_bricks chiseled_deepslate chiseled_polished_blackstone"); add(169, "quartz_block smooth_quartz"); add(171, "chiseled_quartz_block quartz_pillar quartz_bricks")
add(155, "pumpkin carved_pumpkin melon"); add(156, "sponge wet_sponge"); add(157, "honeycomb_block"); add(158, "nether_wart_block warped_wart_block"); add(159, "dried_kelp_block bee_nest")
for k, axis in enumerate("yxz"): add(160 + k, f"bone_block:axis={axis}"); add(163 + k, f"hay_block:axis={axis}")
add(88, "purpur_block dark_prismarine prismarine prismarine_bricks polished_blackstone_bricks deepslate_tiles deepslate_bricks bricks end_stone_bricks stone_bricks mossy_stone_bricks cracked_stone_bricks chiseled_stone_bricks nether_bricks red_nether_bricks mud_bricks tuff_bricks cracked_deepslate_bricks cracked_deepslate_tiles cracked_polished_blackstone_bricks")
add(88, "cracked_nether_bricks chiseled_nether_bricks resin_bricks chiseled_resin_bricks sulfur_bricks cinnabar_bricks polished_calcite_bricks snow_bricks infested_stone_bricks infested_mossy_stone_bricks infested_cracked_stone_bricks infested_chiseled_stone_bricks")
add(147, [f"{d}_wool" for d in DYES] + [f"{d}_wool_slab:type=double" for d in DYES]); add(140, ["terracotta"] + [f"{d}_terracotta" for d in DYES])
add(153, [f"{d}_glazed_terracotta" for d in DYES] + ["packed_ice_bricks", "chiseled_packed_ice"]); add(67, [f"{d}_concrete" for d in DYES] + [f"{d}_concrete_slab:type=double" for d in DYES])
add(187, "dragon_egg"); add(173, "pointed_dripstone sulfur_spike"); add(185, "icicle"); add(128, "ice_crystal"); add(75, "sand red_sand suspicious_sand"); add(75, [f"{d}_concrete_powder" for d in DYES]); add(68, "sandstone red_sandstone smooth_sandstone smooth_red_sandstone cut_sandstone cut_red_sandstone chiseled_sandstone chiseled_red_sandstone")
add(76, "snow snow_block powder_snow"); add(77, "obsidian")
add(78, [f"{w}_planks" for w in WOODS] + "bookshelf crafting_table barrel lectern loom cartography_table fletching_table smithing_table bamboo_mosaic jukebox beehive".split())
add(141, "polished_andesite polished_granite polished_diorite"); add(79, "polished_deepslate polished_blackstone polished_tuff polished_sulfur polished_cinnabar polished_calcite"); add(150, "smooth_stone")
add(99, "end_portal end_gateway")
add(100, "torch wall_torch lantern"); add(175, "campfire:lit=true"); add(176, "soul_campfire:lit=true"); add(186, "campfire:lit=false soul_campfire:lit=false")
add(101, "soul_torch soul_wall_torch soul_lantern soul_fire")
add(102, "redstone_torch:lit=true redstone_wall_torch:lit=true redstone_block")
add(122, "glowstone"); add(103, "redstone_lamp:lit=true"); add(103, [f"{c}copper_bulb:lit=true" for c in COPPER])
add(104, "sea_lantern conduit"); add(105, "lava flowing_lava lava_cauldron"); add(106, "magma_block"); add(107, "fire")
add(108, "shroomlight"); add(109, "ochre_froglight"); add(110, "verdant_froglight"); add(111, "pearlescent_froglight")
add(112, "end_rod"); add(113, "beacon"); add(124, "crying_obsidian"); add(114, "respawn_anchor:charges=1 respawn_anchor:charges=2 respawn_anchor:charges=3 respawn_anchor:charges=4")
add(115, "glow_lichen"); add(116, "amethyst_cluster large_amethyst_bud medium_amethyst_bud small_amethyst_bud")
add(117, "sculk_sensor calibrated_sculk_sensor sculk_shrieker"); add(123, "sculk_catalyst sculk")
add(118, "cave_vines:berries=true cave_vines_plant:berries=true candle:lit=true"); add(118, ["candle_cake:lit=true"] + [f"{d}_candle{c}:lit=true" for d in DYES for c in ("", "_cake")]); add(60, ["candle_cake:lit=false"] + [f"{d}_candle{c}:lit=false" for d in DYES for c in ("", "_cake")] + ["candle:lit=false"])
add(54, "cave_vines:berries=false cave_vines_plant:berries=false")
add(119, "copper_torch copper_wall_torch"); add(119, [f"{c}copper_lantern" for c in COPPER])
add(120, "furnace:lit=true blast_furnace:lit=true smoker:lit=true"); add(125, "jack_o_lantern")
for s in ("waiting_for_players", "active", "waiting_for_reward_ejection", "ejecting_reward"): add(120, f"trial_spawner:ominous=false:trial_spawner_state={s}"); add(101, f"trial_spawner:ominous=true:trial_spawner_state={s}")
add(120, "vault:ominous=false"); add(101, "vault:ominous=true")
add(121, "sea_pickle:waterlogged=true firefly_bush")
ores = "redstone diamond emerald lapis gold copper iron".split()
add(130, ["redstone_ore", "deepslate_redstone_ore"])
for k, o in enumerate(ores[1:]): add(131 + k, [f"{o}_ore", f"deepslate_{o}_ore"])
add(134, "nether_gold_ore"); add(138, "ancient_debris"); add(137, "coal_ore deepslate_coal_ore"); add(139, "nether_quartz_ore")

TUFTS = "short_grass grass tall_grass:half=lower tall_grass:half=upper".split()
def main():
    seen = {}
    out = ["# Generated by tools/ids.py - do not edit by hand"]
    for i in sorted(B):
        names = []
        for n in B[i]:
            assert n not in seen, f"{n}: {seen.get(n)} and {i}"
            seen[n] = i; names.append(n)
        less = [n for n in names if n not in TUFTS]          # the meadow grows its own short and tall grass, see terrain_ts.glsl
        out += [f"block.{i} = " + " ".join(names)] if less == names else ["#ifdef MEADOW", f"block.{i} = " + " ".join(less), f"block.{138 + i} = " + " ".join(n for n in names if n in TUFTS), "#else", f"block.{i} = " + " ".join(names), "#endif"]
    out += ["", "layer.translucent = glass glass_pane"]
    (ROOT / "block.properties").write_text("\n".join(out) + "\n", newline="\n")
    items = {100: "torch lantern campfire", 101: "soul_torch soul_lantern soul_campfire", 102: "redstone_torch", 103: "glowstone redstone_lamp",
             104: "sea_lantern conduit", 105: "lava_bucket", 106: "magma_block", 108: "shroomlight", 109: "ochre_froglight", 110: "verdant_froglight",
             111: "pearlescent_froglight", 112: "end_rod", 113: "beacon", 114: "crying_obsidian", 115: "glow_lichen", 118: "glow_berries",
             119: " ".join(["copper_torch"] + [f"{c}copper_lantern" for c in COPPER]), 120: "jack_o_lantern", 128: "ice_crystal"}
    # armour and tools, see ID_GEAR in lib/blocks.glsl. Iris names the trims trim_<material>
    armour = lambda m: [f"{m}_{p}" for p in ("helmet", "chestplate", "leggings", "boots", "horse_armor", "nautilus_armor")]
    tools = lambda m: [f"{m}_{p}" for p in ("sword", "axe", "pickaxe", "shovel", "hoe", "spear")]
    gear = {200: armour("iron") + ["trim_iron"], 201: armour("golden") + ["trim_gold"], 202: armour("diamond") + ["trim_diamond"], 203: armour("netherite") + ["trim_netherite"],
            204: armour("chainmail"), 205: armour("copper") + ["trim_copper"], 206: armour("leather"), 209: ["turtle_helmet", "wolf_armor"],
            210: tools("iron") + ["shears", "shield"], 211: tools("golden"), 212: tools("diamond"), 213: tools("netherite"), 214: ["mace"], 215: tools("copper"),
            217: tools("wooden") + ["bow", "crossbow", "fishing_rod", "stick"], 218: tools("stone"), 219: ["trident"]}
    items.update({k: " ".join(v) for k, v in gear.items()})
    (ROOT / "item.properties").write_text("# Generated by tools/ids.py\n" + "".join(f"item.{k} = {v}\n" for k, v in items.items()), newline="\n")
    # told apart by particle_gs.glsl, solid.glsl and water.glsl. Iris older than 1.12.5 ignores this file, the shaders then judge by colour
    particles = {1: "firework", 2: "splash fishing rain", 3: "dripping_water falling_water dripping_dripstone_water falling_dripstone_water", 4: "flash"}
    (ROOT / "particle.properties").write_text("# Generated by tools/ids.py\n" + "".join(f"particle.{k} = {v}\n" for k, v in particles.items()), newline="\n")
    (ROOT / "entity.properties").write_text("# Generated by tools/ids.py\n# rockets, see show.glsl\nentity.1 = firework_rocket\n# the own body, see shadow.glsl\nentity.2 = current_player\n", newline="\n")
    print(len(seen), "block entries")
main()
