"""Procedural test worlds (blocks, light map, mesh) and a hand-painted 16px atlas. No game assets involved."""
import numpy as np

T = {n: k for k, n in enumerate("""grass_top grass_side dirt stone sand log log_top leaves planks glass water cobble torch glowstone tallgrass flower
 iron gold brick netherrack lava end_stone obsidian soul redstone white red_glass blue_glass snow lantern bricks verdant pearl ice diamond emerald netherite pink_glass slime honey copper splash gravel ore_coal ore_iron ore_gold ore_redstone ore_diamond ore_lapis ore_emerald cluster polished quartz amethyst lapis coal raw_iron
 granite diorite deepslate concrete sandstone sbricks vbricks soulsand soulsoil basalt smoothbasalt blackstone moss podzol clay calcite tuff drip nylium bedrock terracotta polgranite stripped stripped_top wool birch crimson_top ore_copper ore_quartz ore_deepdia ore_nethergold ore_deepcoal infested hl smooth pane pane_top cpane_top armour_0 armour_1 armour_2 armour_3 armour_4 armour_5 armour_6 armour_9 sword_0 sword_1 sword_2 sword_3 sword_4 sword_5 sword_7 sword_8 glazed_a glazed_b chiseled pillar melon pumpkin hay hay_top sponge comb wart kelp bone bone_top sealamp froglight magma sculk crying needles cherry dwool dcone dbase campfire spark smoke sulfur cinnabar cut_cinnabar ice_bricks snow_bricks red_leaves icicle_tip icicle_base frost spike_tip brittle
 copper_exposed copper_weathered copper_oxidized cut_copper cut_copper_oxidized chiseled_copper chiseled_copper_oxidized camp_off bud_s bud_m bud_l lava_flow wet_sponge""".split() + [f"{m}_{p}" for m in ("dr", "su", "ic") for p in ("tip", "frustum", "middle", "base")])}
GEAR = {0: (.80, .80, .80), 1: (.95, .80, .25), 2: (.25, .85, .80), 3: (.27, .23, .25), 4: (.55, .55, .57), 5: (.80, .45, .33), 6: (.55, .34, .22), 7: (.50, .38, .18), 8: (.52, .52, .52), 9: (.28, .60, .30)}

# tiles of the atlas that can be taken from a resource pack, see --pack
PACK = {"stone": "stone", "dirt": "dirt", "cobble": "cobblestone", "netherrack": "netherrack", "deepslate": "deepslate", "planks": "oak_planks", "sbricks": "stone_bricks", "vbricks": "bricks", "gravel": "gravel", "infested": "infested_stone", "smooth": "smooth_stone", "hl": "high_light_b",
        "ore_deepdia": "deepslate_diamond_ore", "ore_quartz": "nether_quartz_ore", "ore_nethergold": "nether_gold_ore", "ore_deepcoal": "deepslate_coal_ore", **{"ore_" + n: n + "_ore" for n in "coal iron gold copper redstone diamond lapis emerald".split()},
        "iron": "iron_block", "gold": "gold_block", "netherite": "netherite_block", "diamond": "diamond_block", "emerald": "emerald_block", "amethyst": "amethyst_block", "cluster": "amethyst_cluster", "bud_s": "small_amethyst_bud", "bud_m": "medium_amethyst_bud", "bud_l": "large_amethyst_bud", "sponge": "sponge", "wet_sponge": "wet_sponge",
        "lava": "lava_still", "lava_flow": "lava_flow", "camp_off": "campfire_log", "copper": "copper_block", **{n: n[len(n.rsplit("_", 1)[0]) + 1:] + "_copper" for n in ("copper_exposed", "copper_weathered", "copper_oxidized")}, "cut_copper": "cut_copper", "cut_copper_oxidized": "oxidized_cut_copper", "chiseled_copper": "chiseled_copper", "chiseled_copper_oxidized": "oxidized_chiseled_copper", "grass_top": "grass_block_top", "sand": "sand", "granite": "granite", "diorite": "diorite", "tuff": "tuff"}
def atlas(pack=None):
    a = draw_atlas()
    if pack:
        from PIL import Image; from pathlib import Path
        for n, f in PACK.items():
            p = next(iter(Path(pack).rglob(f"textures/block/{f}.png")), None)
            if p:
                i = np.array(Image.open(p).convert("RGBA")); y, x = divmod(T[n], 16); a[y*16:y*16+16, x*16:x*16+16] = np.array(Image.fromarray(i[:i.shape[1]]).resize((16, 16), 0)); print("pack:", f)
    return a

def draw_atlas():
    rng = np.random.default_rng(3)
    a = np.zeros((256, 256, 4), np.float32)
    def put(name, img):
        k = T[name]; y, x = divmod(k, 16); a[y*16:y*16+16, x*16:x*16+16] = img
    def noisy(rgb, amt=.10, lev=4):
        n = np.floor(rng.random((16, 16)) * lev) / (lev - 1) - .5
        return np.dstack([np.clip(np.array(rgb)[None, None] * (1 + n[..., None] * amt * 2), 0, 1), np.ones((16, 16))])
    put("grass_top", noisy((.60, .60, .60), .16)); put("dirt", noisy((.52, .37, .26), .14)); put("stone", noisy((.49, .49, .49), .07)); put("sand", noisy((.86, .81, .64), .05))
    s = noisy((.52, .37, .26), .14); g = noisy((.42, .62, .28), .14); h = rng.integers(2, 5, 16)
    for c in range(16): s[:h[c], c] = g[:h[c], c]
    put("grass_side", s)
    l = noisy((.42, .33, .20), .08); l[:, ::3, :3] *= .78; put("log", l)
    q = noisy((.70, .56, .34), .05); yy, xx = np.mgrid[:16, :16]; r = np.maximum(abs(xx-7.5), abs(yy-7.5)).astype(int); q[(r % 2) == 1, :3] *= .85; put("log_top", q)
    lv = noisy((.55, .55, .55), .35); lv[..., 3] = rng.random((16, 16)) > .24; put("leaves", lv)
    pl = noisy((.66, .52, .32), .06); pl[3::4, :, :3] *= .62; pl[0:4, 5, :3] *= .7; pl[8:12, 11, :3] *= .7; put("planks", pl)
    gl = np.zeros((16, 16, 4)); gl[..., :3] = (.85, .95, 1); gl[0, :, 3] = gl[:, 0, 3] = gl[-1, :, 3] = gl[:, -1, 3] = 1; put("glass", gl)
    w = noisy((.75, .75, .75), .05); w[..., 3] = .7; put("water", w)
    co = noisy((.50, .50, .50), .12); m = ((xx + (yy // 5) * 3) % 6 == 0) | (yy % 5 == 0); co[m, :3] *= .6; put("cobble", co); put("brick", co)
    t = np.zeros((16, 16, 4)); t[6:, 7:9] = (.45, .33, .18, 1); t[6:8, 7:9] = (1, .85, .45, 1); t[6, 7:9] = (1, 1, .8, 1); put("torch", t)
    so = t.copy(); so[6:8, 7:9] = (.35, .9, .95, 1); so[6, 7:9] = (.8, 1, 1, 1); put("soul", so)
    gs = noisy((.80, .60, .33), .3); gs[rng.random((16, 16)) > .6] = (1, .88, .58, 1); put("glowstone", gs)
    tg = np.zeros((16, 16, 4))
    for c in range(16):
        hh = rng.integers(3, 15) if c % 2 else rng.integers(0, 8); tg[16-hh:, c] = (*(np.array((.60,)*3) * rng.uniform(.75, 1.15)), 1)
    put("tallgrass", tg)
    fl = np.zeros((16, 16, 4)); fl[8:, 7] = (.25, .5, .15, 1); fl[4:8, 5:10] = (.85, .12, .10, 1); fl[5:7, 6:9] = (.95, .25, .12, 1); put("flower", fl)
    ir = noisy((.86, .86, .86), .03); ir[::5, :, :3] *= .9; put("iron", ir); go = noisy((.98, .82, .28), .06); put("gold", go)
    nr = noisy((.44, .17, .17), .25); put("netherrack", nr); la = noisy((.95, .42, .08), .25, 6); put("lava", la); put("end_stone", noisy((.86, .88, .64), .08))
    put("obsidian", noisy((.07, .05, .12), .4)); put("redstone", noisy((.72, .08, .04), .25)); put("white", noisy((.82, .84, .85), .01)); put("snow", noisy((.94, .97, .99), .02))
    for n, c in (("red_glass", (.75, .12, .10)), ("blue_glass", (.12, .18, .80))):
        g2 = np.zeros((16, 16, 4)); g2[..., :3] = c; g2[..., 3] = .45; g2[0] = g2[-1] = (*c, .8); g2[:, 0] = g2[:, -1] = (*c, .8); put(n, g2)
    put("lantern", noisy((1, .78, .42), .1))
    b = noisy((.58, .30, .25), .10); m = (yy % 4 == 3) | ((xx + (yy // 4 % 2) * 4) % 8 == 7); b[m] = (.62, .58, .54, 1); put("bricks", b)
    put("verdant", noisy((.82, .97, .84), .05)); put("pearl", noisy((.97, .90, .96), .05))
    put("ice", np.dstack([noisy((.55, .72, .98), .05)[..., :3], np.full((16, 16), .62)])); di = noisy((.42, .90, .88), .06); di[0] = di[:, 0] = (.75, 1, .98, 1); di[-1] = di[:, -1] = (.2, .62, .6, 1); put("diamond", di)
    em = noisy((.16, .78, .36), .08)            # nested squares, bevelled edges as in the vanilla sprites
    for k, v in ((0, .75), (3, 1.25), (5, .8)): em[k, k:16-k, :3] = em[k:16-k, k, :3] = np.clip(np.array((.16, .78, .36)) * v * 1.15, 0, 1); em[15-k, k:16-k, :3] = em[k:16-k, 15-k, :3] = np.array((.16, .78, .36)) * v * .85
    put("emerald", em)
    ne = noisy((.26, .24, .25), .12); ne[0] = ne[:, 0] = (.34, .32, .33, 1); ne[-1] = ne[:, -1] = (.16, .14, .15, 1); ne[4:6, 9:11, :3] = ne[10:12, 4:7, :3] = .12; put("netherite", ne)
    for m, hi, lo in ((ir, (.94,) * 3, (.66,) * 3), (go, (1, .97, .62), (.86, .56, .08))): m[0] = m[:, 0] = (*hi, 1); m[-1] = m[:, -1] = (*lo, 1)
    go[(xx + yy) % 7 == 0, :3] *= (1, .9, .7); go[0] = go[:, 0] = (1, .97, .62, 1); put("iron", ir); put("gold", go)
    g2 = np.zeros((16, 16, 4)); g2[..., :3] = (.95, .50, .65); g2[..., 3] = .45; g2[0] = g2[-1] = g2[:, 0] = g2[:, -1] = (.95, .50, .65, .8); put("pink_glass", g2)
    sl = noisy((.45, .75, .38), .08); sl[..., 3] = .70; sl[0] = sl[-1] = sl[:, 0] = sl[:, -1] = (.36, .62, .30, .85); put("slime", sl)
    ho = noisy((.98, .68, .18), .06); ho[..., 3] = .75; ho[0] = ho[-1] = ho[:, 0] = ho[:, -1] = (.86, .50, .08, .9); put("honey", ho)
    cu = noisy((.75, .42, .32), .06); cu[0] = cu[:, 0] = (.90, .56, .44, 1); cu[-1] = cu[:, -1] = (.55, .28, .20, 1); put("copper", cu)
    am = noisy((.54, .38, .78), .14); put("amethyst", am)
    la = noisy((.14, .28, .62), .14); la[0] = la[:, 0] = (.25, .42, .80, 1); la[-1] = la[:, -1] = (.08, .17, .42, 1); put("lapis", la)
    co = noisy((.09, .09, .09), .35); co[0] = co[:, 0] = (.16, .16, .16, 1); co[-1] = co[:, -1] = (.04, .04, .04, 1); put("coal", co); put("raw_iron", noisy((.70, .56, .46), .22))
    gv = noisy((.52, .50, .49), .28); put("gravel", gv)
    st = a[(T["stone"] // 16) * 16:(T["stone"] // 16) * 16 + 16, (T["stone"] % 16) * 16:(T["stone"] % 16) * 16 + 16]
    for k, (n, c) in enumerate((("coal", (.13, .13, .13)), ("iron", (.85, .69, .58)), ("gold", (.98, .87, .30)), ("redstone", (.85, .05, .05)), ("diamond", (.36, .92, .91)), ("lapis", (.12, .30, .75)), ("emerald", (.10, .85, .38)))):
        o = st.copy(); r2 = np.random.default_rng(40 + k)
        for _ in range(7):
            y, x = r2.integers(2, 12, 2); o[y:y+2, x:x+3, :3] = np.array(c) * r2.uniform(.8, 1.15); o[y+2, x:x+2, :3] = np.array(c) * .7
        put("ore_" + n, np.clip(o, 0, 1))
    sm = noisy((.63, .63, .63), .03); rs = np.random.default_rng(8).uniform(.40, .56, 64); sm[0, :, :3] = rs[:16, None]; sm[-1, :, :3] = rs[16:32, None]; sm[:, 0, :3] = rs[32:48, None]; sm[:, -1, :3] = rs[48:, None]; put("smooth", sm)
    pa = np.zeros((16, 16, 4)); pa[..., :3] = (.90, .88, .20); pa[..., 3] = .45; pa[0] = pa[-1] = pa[:, 0] = pa[:, -1] = (.90, .88, .20, .8); put("pane", pa)
    pt = np.zeros((16, 16, 4)); pt[:, 7:9] = (.90, .88, .20, .8); put("pane_top", pt); pt = pt.copy(); pt[:, 7:9] = (.82, .94, .95, 1); pt[7:9] = 0; put("cpane_top", pt)
    put("infested", st.copy()); put("hl", np.ones((16, 16, 4)) * (.75, .45, 1, 1))
    for n, base, c in (("nethergold", a[(T["netherrack"] // 16) * 16:(T["netherrack"] // 16) * 16 + 16, (T["netherrack"] % 16) * 16:(T["netherrack"] % 16) * 16 + 16], (.98, .80, .25)), ("deepcoal", noisy((.31, .31, .32), .14), (.08, .08, .08)), ("copper", st, (.88, .48, .32)), ("quartz", a[(T["netherrack"] // 16) * 16:(T["netherrack"] // 16) * 16 + 16, (T["netherrack"] % 16) * 16:(T["netherrack"] % 16) * 16 + 16], (.90, .85, .80)), ("deepdia", noisy((.31, .31, .32), .14), (.36, .92, .91))):
        o = base.copy(); r2 = np.random.default_rng(60)
        for _ in range(7): y, x = r2.integers(2, 12, 2); o[y:y+2, x:x+3, :3] = np.array(c) * r2.uniform(.8, 1.1)
        put("ore_" + n, np.clip(o, 0, 1))
    cl = np.zeros((16, 16, 4))
    for x0, h0, w0 in ((7, 13, 3), (3, 8, 2), (11, 9, 2)):
        for dy in range(h0):
            ww = max(1, int(round(w0 * min(1, (h0 - dy) / 4)))); cl[15-dy, x0:x0+ww] = (.62 + .03 * (dy % 5), .42 + .03 * (dy % 4), .86, 1)
    put("cluster", np.clip(cl, 0, 1))
    for n, c in (("polished", (.54, .54, .55)), ("quartz", (.92, .90, .87))): o = noisy(c, .05); o[0] = o[:, 0] = (*np.minimum(np.array(c) * 1.1, 1), 1); o[-1] = o[:, -1] = (*(np.array(c) * .8), 1); put(n, o)
    dr = np.zeros((16, 16, 4)); dr[9:11, 5] = dr[7, 8] = dr[10, 10] = (.12, .25, .85, 1); put("splash", dr)
    for n, c, v in (("granite", (.58, .40, .33), .12), ("diorite", (.74, .74, .75), .16), ("deepslate", (.31, .31, .32), .14), ("concrete", (.14, .45, .50), .02), ("sandstone", (.85, .80, .61), .05)): put(n, noisy(c, v))
    for n, c, v in (("soulsand", (.32, .24, .20), .10), ("soulsoil", (.30, .23, .18), .14), ("basalt", (.31, .31, .33), .14), ("smoothbasalt", (.28, .28, .30), .10), ("blackstone", (.16, .14, .16), .20), ("moss", (.35, .43, .18), .14), ("podzol", (.36, .25, .11), .22),
                    ("clay", (.63, .65, .70), .03), ("calcite", (.87, .88, .86), .04), ("tuff", (.42, .43, .40), .12), ("drip", (.53, .42, .36), .10), ("nylium", (.51, .12, .12), .25), ("bedrock", (.33, .33, .33), .45), ("terracotta", (.60, .37, .26), .03),
                    ("polgranite", (.60, .42, .35), .08), ("stripped", (.69, .56, .34), .06), ("stripped_top", (.66, .54, .33), .08), ("wool", (.63, .15, .13), .05), ("crimson_top", (.51, .12, .12), .25)): put(n, noisy(c, v))
    ss = a[(T["soulsand"] // 16) * 16:(T["soulsand"] // 16) * 16 + 16, (T["soulsand"] % 16) * 16:(T["soulsand"] % 16) * 16 + 16]; ss[4:6, 3:5, :3] = ss[4:6, 8:10, :3] = ss[8:11, 5:8, :3] = (.20, .14, .11)
    bi = noisy((.85, .85, .83), .03); bi[3, 2:7] = bi[7, 9:14] = bi[12, 4:8] = (.22, .22, .20, 1); put("birch", bi)
    sb = noisy((.48, .48, .48), .06); sb[(yy % 8 == 7) | ((xx + (yy // 8 % 2) * 8) % 16 == 15)] = (.35, .35, .35, 1); put("sbricks", sb)      # dark joints
    vb = noisy((.59, .38, .33), .08); vb[(yy % 4 == 3) | ((xx + (yy // 4 % 2) * 4) % 8 == 7)] = (.64, .58, .55, 1); put("vbricks", vb)          # pale joints
    r3 = np.random.default_rng(11); lv = lambda c, s: (*np.clip(np.array(c) * s, 0, 1), 1)
    for k, c in GEAR.items():
        if f"armour_{k}" in T:      # plates with a lit upper edge, a dark seam and two highlights
            o = np.zeros((16, 16, 4))
            for y in range(16):
                for x in range(16): o[y, x] = lv(c, (1.12, 1.0, .92, .84, .62)[y % 5] * (1 - .05 * r3.integers(0, 3)) * (.75 if x in (0, 15) else 1))
            o[1, 3:5] = o[6, 10:12] = lv(c, 1.30); put(f"armour_{k}", o)
        if f"sword_{k}" in T:
            o = np.zeros((16, 16, 4))
            for i in range(11):
                x, y = 5 + i, 10 - i
                for dx, dy, s in ((0, 0, 1.2), (-1, 0, .95), (0, 1, .70)):
                    if 0 <= x + dx < 16 and 0 <= y + dy < 16: o[y + dy, x + dx] = lv(c, s)
            for i in range(4): o[15 - i, i] = (.41, .31, .12, 1); o[min(15, 16 - i), i] = (.29, .21, .08, 1)
            for i in range(5): o[8 + i, 2 + i] = lv(c, .6)
            put(f"sword_{k}", o)
    # drawings with an outline, a motif and two or three colours, like the glazed terracotta
    c1, c2, c3 = np.array((.18, .35, .62)), np.array((.93, .90, .80)), np.array((.85, .55, .15)); g1 = noisy(c1, .05); d = abs(xx - 7.5) + abs(yy - 7.5)
    g1[(d > 8) & (d < 11), :3] = c2; g1[(d < 5), :3] = c3; g1[(d < 2), :3] = c2; g1[(xx + yy) % 15 == 0, :3] = c2 * .9; put("glazed_a", g1)
    g1 = noisy((.16, .50, .50), .05); ar = (xx >= yy) & (xx - yy < 4); g1[ar, :3] = (.95, .80, .30); g1[(xx > 8) & (yy > 9), :3] = (.75, .22, .18); g1[12:14, 11:14, :3] = (.95, .92, .85); g1[2:4, 1:6, :3] = (.95, .92, .85); put("glazed_b", g1)
    q0 = (.92, .90, .87); ch = noisy(q0, .02); r = np.maximum(abs(xx - 7.5), abs(yy - 7.5)).astype(int); ch[(r == 7) | (r == 4), :3] *= .80; ch[(r == 6), :3] *= 1.04; ch[(r == 2), :3] *= .85; put("chiseled", np.clip(ch, 0, 1))
    pl = noisy(q0, .02); pl[:, [2, 3, 7, 8, 12, 13], :3] *= .84; pl[:, [4, 9, 14], :3] *= 1.05; put("pillar", np.clip(pl, 0, 1))
    me = noisy((.45, .60, .15), .08); me[:, [1, 2, 6, 9, 10, 14], :3] *= .72; put("melon", me); pu = noisy((.86, .50, .12), .05); pu[:, [0, 4, 8, 12], :3] *= .74; pu[:, [2, 6, 10, 14], :3] *= 1.1; put("pumpkin", np.clip(pu, 0, 1))
    hy = noisy((.72, .58, .12), .14); hy[[3, 4, 11, 12], :, :3] = (.60, .22, .06); put("hay", hy); put("hay_top", noisy((.70, .56, .14), .16)); put("sponge", noisy((.77, .76, .30), .16)); put("comb", noisy((.90, .58, .12), .10)); put("wart", noisy((.45, .02, .02), .22))
    ke = noisy((.20, .23, .15), .12); ke[::4, :, :3] *= .6; ke[1::4, :, :3] *= 1.25; put("kelp", ke); bn = noisy((.88, .86, .77), .04); bn[:, [3, 9, 13], :3] *= .88; put("bone", bn); bt = noisy((.82, .79, .68), .06); bt[r > 5, :3] *= 1.08; put("bone_top", np.clip(bt, 0, 1))
    se = noisy((.70, .80, .78), .08); se[(yy % 5 == 0) | ((xx + yy // 5 * 2) % 5 == 0), :3] = (.45, .60, .60); se[(xx % 5 == 2) & (yy % 5 == 2), :3] = (.95, 1, .97); put("sealamp", se); put("froglight", noisy((.96, .90, .72), .04))
    ma = noisy((.35, .12, .05), .25); ma[rng.random((16, 16)) > .72] = (.95, .50, .12, 1); put("magma", ma); sk = noisy((.03, .09, .11), .4); sk[rng.random((16, 16)) > .95] = (.10, .65, .70, 1); put("sculk", sk); cr = noisy((.10, .04, .18), .4); cr[rng.random((16, 16)) > .92] = (.55, .15, .95, 1); put("crying", cr)
    for n, c in (("needles", (.50, .50, .50)), ("cherry", (.90, .68, .78))): lf = noisy(c, .25); lf[..., 3] = rng.random((16, 16)) > .24; put(n, lf)
    for n, w0, w1 in (("dcone", 1, 6), ("dbase", 6, 12)):           # pointed dripstone hanging down: its point and its root
        o = np.zeros((16, 16, 4)); t = noisy((.53, .42, .36), .12)
        for r0 in range(16): hw = (w0 + (w1 - w0) * (15 - r0) / 15 + (r0 % 5 == 0)) / 2; a0, b0 = int(round(8 - hw)), int(round(8 + hw)); o[r0, a0:max(b0, a0 + 1)] = t[r0, a0:max(b0, a0 + 1)]
        put(n, o)
    cf = np.zeros((16, 16, 4))
    for k, hh in enumerate((3, 6, 9, 12, 10, 13, 15, 12, 14, 11, 12, 9, 10, 6, 5, 2)): cf[16-hh:, k] = (.95, .55, .12, 1)
    put("campfire", cf); sp = np.zeros((16, 16, 4)); dd = np.hypot(xx - 7.5, yy - 7.5); sp[(abs(xx - 7.5) < 1.6) | (abs(yy - 7.5) < 1.6)] = (1, 1, 1, 1); sp[dd > 6] = 0; put("spark", sp)
    sm = np.zeros((16, 16, 4)); sm[..., :3] = .62; sm[..., 3] = (dd + rng.random((16, 16)) * 2 < 7.2); put("smoke", sm)
    put("dwool", noisy((.91, .92, .92), .04))
    # Minecraft 26: sulfur, cinnabar and the ice of the deep freeze
    put("sulfur", noisy((.75, .69, .40), .07)); put("cinnabar", noisy((.60, .33, .31), .10)); o = noisy((.58, .16, .16), .05); o[(r == 7) | (r == 4), :3] *= .7; o[(r == 6) | (r == 2), :3] *= 1.15; put("cut_cinnabar", np.clip(o, 0, 1))
    for n, c, s in (("ice_bricks", (.55, .70, .96), .72), ("snow_bricks", (.94, .98, .98), .88)): o = noisy(c, .04); o[(yy % 8 == 7) | ((xx + (yy // 8 % 2) * 8) % 16 == 15), :3] *= s; o[(yy % 8 == 0), :3] *= 1.06; put(n, np.clip(o, 0, 1))
    lf = noisy((.60, .17, .15), .25); lf[..., 3] = rng.random((16, 16)) > .28; put("red_leaves", lf)
    for n, w0, w1, c, last in (("icicle_tip", 1, 5, (.70, .80, .98), 11), ("icicle_base", 5, 11, (.62, .74, .97), 16), ("spike_tip", 1, 8, (.74, .69, .38), 14)):
        o = np.zeros((16, 16, 4)); t = noisy(c, .12)
        for r0 in range(last): hw = (w0 + (w1 - w0) * (last - 1 - r0) / (last - 1)) / 2; a0, b0 = int(round(8 - hw)), int(round(8 + hw)); o[r0, a0:max(b0, a0 + 1)] = t[r0, a0:max(b0, a0 + 1)]
        put(n, o)
    for m, c, wd in (("dr", (.51, .41, .35), ((8, 7, 6, 6, 6, 4, 4, 4, 3, 3, 2), (12, 12, 12, 12, 12, 11, 11, 11, 10, 10, 10, 9, 9, 9, 8, 8), (12, 12, 12, 12, 11, 11, 11, 12, 12, 12, 12, 11, 11, 11, 12, 12), (16, 16, 16, 16, 15, 14, 14, 14, 14, 14, 14, 14, 14, 14, 13, 12))),
            ("su", (.73, .68, .38), ((8, 9, 10, 9, 7, 5, 6, 5, 4, 4, 4, 2), (12, 12, 13, 12, 11, 9, 9, 9, 9, 9, 8, 8, 8, 8, 8, 8), (12, 12, 11, 11, 11, 11, 11, 11, 13, 14, 13, 11, 11, 12, 12, 12), (16, 16, 16, 14, 13, 12, 12, 14, 14, 14, 14, 12, 10, 11, 12, 12))),
            ("ic", (.62, .74, .97), ((6, 6, 5, 5, 4, 4, 4, 4, 3, 3, 2, 1, 1), (6, 6, 6, 6, 7, 7, 7, 7, 6, 6, 5, 5, 5, 6, 6, 6), (6, 6, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 6, 6), (14, 14, 13, 12, 12, 10, 9, 9, 9, 9, 9, 9, 8, 8, 7, 7)))):
        for p, ww in zip(("tip", "frustum", "middle", "base"), wd):          # as wide as the sprites of the game, row by row
            o = np.zeros((16, 16, 4)); t = noisy(c, .12)
            for r0, x in enumerate(ww): o[r0, 8 - x // 2:8 - x // 2 + x] = t[r0, 8 - x // 2:8 - x // 2 + x]
            put(f"{m}_{p}", o)
    o = np.zeros((16, 16, 4)); t = noisy((.65, .77, .98), .15)
    for k, hh in enumerate((2, 4, 5, 8, 7, 11, 13, 15, 14, 11, 12, 8, 6, 7, 4, 2)): o[16-hh:, k] = t[16-hh:, k]
    put("frost", o)
    o = noisy((.62, .78, .97), .04); o[..., 3] = np.where(np.isin(np.arange(256).reshape(16, 16), [(int(8 + a * k + np.sin(k * 1.7 + a * 9)) % 16) * 16 + int(8 + b * k) % 16 for a, b in ((1, .3), (-.4, 1), (-.8, -.7), (.5, -1)) for k in range(9)]), 1, .745); put("brittle", o)
    ob = noisy((.06, .04, .10), .4); ob[rng.random((16, 16)) > .82] = (.24, .14, .36, 1); put("obsidian", ob)
    cu = ((.75, .42, .31), (.63, .49, .41), (.42, .60, .43), (.32, .64, .52))
    for n, c in zip(("copper_exposed", "copper_weathered", "copper_oxidized"), cu[1:]): put(n, noisy(c, .07))
    for n, c in (("", cu[0]), ("_oxidized", cu[3])):
        o = noisy(c, .04); o[[7, 15], :, :3] *= .75; o[:, [7, 15], :3] *= .75; o[[0, 8], :, :3] *= 1.12; put("cut_copper" + n, np.clip(o, 0, 1)); o = noisy(c, .04); o[(r == 7) | (r == 4), :3] *= .72; o[(r == 6) | (abs(xx - yy) < 2) & (r < 4), :3] *= 1.15; put("chiseled_copper" + n, np.clip(o, 0, 1))
    o = noisy((.25, .20, .15), .3); o[4:7, 5:] = 0; put("camp_off", o)
    for n, hh in (("bud_s", 4), ("bud_m", 6), ("bud_l", 9)): o = np.zeros((16, 16, 4)); o[16-hh:, 4:12] = noisy((.60, .45, .80), .2)[16-hh:, 4:12]; put(n, o)
    put("lava_flow", noisy((.92, .40, .08), .25, 6)); put("wet_sponge", noisy((.67, .71, .27), .16))
    return (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)

# block: (shader id, top, side, bottom, kind, light)   kind: 0 cube 1 cutout cube 2 cross 3 torch 4 translucent
G = "grass"
BL = [None,
  ("stone", 41, "stone", "stone", 0, 0), ("grass", 43, "grass_top", "grass_side", 0, 0), ("dirt", 42, "dirt", "dirt", 0, 0), ("sand", 75, "sand", "sand", 0, 0),
  ("water", 10, "water", "water", 4, 0), ("log", 47, "log_top", "log", 0, 0), ("leaves", 50, "leaves", "leaves", 1, 0), ("planks", 78, "planks", "planks", 0, 0),
  ("glass", 36, "glass", "glass", 4, 0), ("cobble", 45, "cobble", "cobble", 0, 0), ("torch", 100, "torch", "torch", 3, 14), ("glowstone", 103, "glowstone", "glowstone", 0, 15),
  ("tallgrass", 51, "tallgrass", "tallgrass", 2, 0), ("flower", 51, "flower", "flower", 2, 0), ("iron", 70, "iron", "iron", 0, 0), ("gold", 71, "gold", "gold", 0, 0),
  ("netherrack", 46, "netherrack", "netherrack", 0, 0), ("lava", 105, "lava", "lava", 0, 15), ("end_stone", 59, "end_stone", "end_stone", 0, 0), ("obsidian", 77, "obsidian", "obsidian", 0, 0),
  ("soul", 101, "soul", "soul", 3, 10), ("redstone", 102, "redstone", "redstone", 0, 9), ("white", 74, "white", "white", 0, 0), ("red_glass", 34, "red_glass", "red_glass", 4, 0),
  ("blue_glass", 31, "blue_glass", "blue_glass", 4, 0), ("snow", 76, "snow", "snow", 0, 0), ("bricks", 88, "bricks", "bricks", 0, 0),
  ("ice", 37, "ice", "ice", 4, 0), ("diamond", 73, "diamond", "diamond", 0, 0),
  ("verdant", 110, "verdant", "verdant", 0, 15), ("pearl", 111, "pearl", "pearl", 0, 15), ("packed", 37, "ice", "ice", 0, 0),
  ("emerald", 84, "emerald", "emerald", 0, 0), ("netherite", 70, "netherite", "netherite", 0, 0), ("pink_glass", 26, "pink_glass", "pink_glass", 4, 0), ("purple_glass", 30, "blue_glass", "blue_glass", 4, 0),
  ("slime", 38, "slime", "slime", 4, 0), ("honey", 39, "honey", "honey", 4, 0), ("copper", 82, "copper", "copper", 0, 0),
  ("amethyst", 85, "amethyst", "amethyst", 0, 0), ("lapis", 83, "lapis", "lapis", 0, 0), ("coal", 86, "coal", "coal", 0, 0), ("raw_iron", 86, "raw_iron", "raw_iron", 0, 0), ("gravel", 44, "gravel", "gravel", 0, 0),
  *[("ore_" + n, i, "ore_" + n, "ore_" + n, 0, 0) for n, i in (("coal", 137), ("iron", 136), ("gold", 134), ("redstone", 130), ("diamond", 131), ("lapis", 133), ("emerald", 132))],
  ("polished", 79, "polished", "polished", 0, 0), ("quartz", 169, "quartz", "quartz", 0, 0), ("cluster", 116, "cluster", "cluster", 2, 5),
  ("granite", 61, "granite", "granite", 0, 0), ("diorite", 61, "diorite", "diorite", 0, 0), ("deepslate", 62, "deepslate", "deepslate", 0, 0), ("pore", 63, "end_stone", "end_stone", 0, 0), ("concrete", 67, "concrete", "concrete", 0, 0),
  ("sandstone", 68, "sandstone", "sandstone", 0, 0), *[(n, i, t, s, 0, 0) for n, i, t, s in (("soulsand", 11, "soulsand", "soulsand"), ("soulsoil", 12, "soulsoil", "soulsoil"), ("basalt", 13, "basalt", "basalt"), ("smoothbasalt", 14, "smoothbasalt", "smoothbasalt"), ("blackstone", 15, "blackstone", "blackstone"), ("moss", 16, "moss", "moss"), ("podzol", 17, "podzol", "dirt"),
    ("clay", 18, "clay", "clay"), ("calcite", 19, "calcite", "calcite"), ("tuff", 55, "tuff", "tuff"), ("drip", 56, "drip", "drip"), ("nylium", 57, "nylium", "netherrack"), ("bedrock", 58, "bedrock", "bedrock"), ("terracotta", 140, "terracotta", "terracotta"), ("polgranite", 141, "polgranite", "polgranite"), ("stripped", 143, "stripped_top", "stripped"), ("wool", 147, "wool", "wool"), ("birch", 47, "stripped_top", "birch"),
    ("ore_copper", 135, "ore_copper", "ore_copper"), ("ore_quartz", 139, "ore_quartz", "ore_quartz"), ("ore_deepdia", 131, "ore_deepdia", "ore_deepdia"), ("ore_nethergold", 134, "ore_nethergold", "ore_nethergold"), ("ore_deepcoal", 137, "ore_deepcoal", "ore_deepcoal"), ("infested", 41, "infested", "infested"), ("outlined", 85, "amethyst", "amethyst"), ("smooth", 150, "smooth", "smooth"), ("smooth_slab", 151, "smooth", "smooth"), ("pane", 24, "pane", "pane"), ("cpane", 36, "glass", "glass"), ("falls", 10, "water", "water"))],
  *[(n, i, t, s, 1 if n in ("needles", "cherry") else 2 if n.startswith(("tall_", "dcone", "dbase")) else 7 if "camp" in n else 0, l) for n, i, t, s, l in (("glazed_a", 153, "glazed_a", "glazed_a", 0), ("glazed_b", 153, "glazed_b", "glazed_b", 0), ("chiseled", 171, "chiseled", "chiseled", 0), ("pillar", 171, "chiseled", "pillar", 0), ("melon", 155, "melon", "melon", 0), ("pumpkin", 155, "pumpkin", "pumpkin", 0), ("hay", 163, "hay_top", "hay", 0), ("sponge", 156, "sponge", "sponge", 0),
    ("comb", 157, "comb", "comb", 0), ("wart", 158, "wart", "wart", 0), ("kelp", 159, "kelp", "kelp", 0), ("bone", 160, "bone_top", "bone", 0), ("glow2", 122, "glowstone", "glowstone", 15), ("sealamp", 104, "sealamp", "sealamp", 15), ("froglight", 109, "froglight", "froglight", 15), ("magma", 106, "magma", "magma", 3), ("sculk", 123, "sculk", "sculk", 0), ("crying", 124, "crying", "crying", 10),
    ("needles", 152, "needles", "needles", 0), ("cherry", 168, "cherry", "cherry", 0), ("tall_lo", 52, "tallgrass", "tallgrass", 0), ("tall_up", 53, "flower", "flower", 0), ("dcone", 173, "dcone", "dcone", 0), ("dbase", 173, "dbase", "dbase", 0), ("campfire", 175, "log", "log", 15), ("soulcamp", 176, "log", "log", 10), ("dwool", 147, "dwool", "dwool", 0))],
  ("sbricks", 88, "sbricks", "sbricks", 0, 0), ("vbricks", 88, "vbricks", "vbricks", 0, 0),
  *[(f"{n}_{s}", i, t, t, k, 0) for n, i, t in (("stone", 89, "stone"), ("cobble", 90, "cobble"), ("sbricks", 91, "sbricks"), ("planks", 92, "planks"), ("polished", 93, "polished"), ("quartz", 170, "quartz"), ("deepslate", 65, "deepslate"), ("snow", 76, "snow"), ("sandstone", 69, "sandstone")) for s, k in (("slab", 5), ("stairs", 6))]]
BL += [("sulfur", 63, "sulfur", "sulfur", 0, 0), ("cinnabar", 61, "cinnabar", "cinnabar", 0, 0), ("cut_cinnabar", 154, "cut_cinnabar", "cut_cinnabar", 0, 0), ("ice_bricks", 153, "ice_bricks", "ice_bricks", 0, 0), ("snow_bricks", 88, "snow_bricks", "snow_bricks", 0, 0),
  ("red_leaves", 50, "red_leaves", "red_leaves", 1, 0), ("icicle_tip", 185, "icicle_tip", "icicle_tip", 2, 0), ("icicle_base", 185, "icicle_base", "icicle_base", 2, 0), ("icicle_tip_up", 185, "icicle_tip", "icicle_tip", 2, 0), ("icicle_base_up", 185, "icicle_base", "icicle_base", 2, 0),
  ("brittle", 37, "brittle", "brittle", 4, 0), ("frost", 128, "frost", "frost", 2, 4), ("spike", 173, "spike_tip", "spike_tip", 2, 0), ("concrete_stairs", 181, "concrete", "concrete", 6, 0), ("calcite_stairs", 182, "calcite", "calcite", 6, 0), ("sulfur_slab", 183, "sulfur", "sulfur", 5, 0), ("ice_stairs", 184, "ice_bricks", "ice_bricks", 6, 0), ("cinnabar_stairs", 64, "cinnabar", "cinnabar", 6, 0)]
BL += [(n, i, t, t, 0, 0) for n, i, t in (("copper_exposed", 82, "copper_exposed"), ("copper_weathered", 82, "copper_weathered"), ("copper_oxidized", 82, "copper_oxidized"), ("cut_copper", 72, "cut_copper"), ("cut_copper_oxidized", 72, "cut_copper_oxidized"), ("chiseled_copper", 72, "chiseled_copper"), ("chiseled_copper_oxidized", 72, "chiseled_copper_oxidized"), ("wet_sponge", 156, "wet_sponge"))]
BL += [*[(f"lava_{n}", 105, "lava" if n == 8 else "lava_flow", "lava_flow", 11, 15) for n in (8, 6, 4, 2)], ("lava_fall", 105, "lava_flow", "lava_flow", 0, 15), ("camp_off", 186, "camp_off", "camp_off", 12, 0), *[(n, 116, n, n, 10, 3) for n in ("bud_s", "bud_m", "bud_l")], *[("cluster_" + n, 116, "cluster", "cluster", 10, 5) for n in ("up", "down", "north", "south", "west", "east")]]
BL += [(f"{m}_{p}{u}", i, f"{m}_{p}", f"{m}_{p}", 2, 0) for m, i in (("dr", 173), ("su", 173), ("ic", 185)) for p in ("tip", "frustum", "middle", "base") for u in ("", "_up")]
N = {b[0]: k for k, b in enumerate(BL) if b}
kind = np.array([9] + [b[4] for b in BL[1:]]); kind[N["smooth_slab"]] = 5; kind[N["pane"]] = kind[N["cpane"]] = 8; kind[N["falls"]] = 4; opaque = kind == 0

# what the game draws in its cut-out batch. Sodium moves faces whose sprite has no holes to the solid one: the grass block and the logs of a campfire
OPAQUE = [43, 175, 176, 186]
SWAP = {}          # other ids for some blocks: options can change block.properties
CUTOUT = [43, 50, 51, 52, 53, 54, 189, 190, 191, 87, 100, 101, 107, 112, 115, 116, 118, 119, 121, 128, 152, 168, 173, 175, 176, 185, 186]
def fractal(n, f0, octv, seed):
    rng = np.random.default_rng(seed); out = np.zeros((n, n)); x = np.arange(n) / n
    for o in range(octv):
        f = f0 * 2 ** o; g = rng.random((f + 2, f + 2)); u = x * f; i = u.astype(int); t = u - i; t = t * t * (3 - 2 * t)
        a = g[np.ix_(i, i)]; b = g[np.ix_(i + 1, i)]; c = g[np.ix_(i, i + 1)]; d = g[np.ix_(i + 1, i + 1)]; tx, tz = t[:, None], t[None]
        out += (a * (1 - tx) * (1 - tz) + b * tx * (1 - tz) + c * (1 - tx) * tz + d * tx * tz) * .5 ** o
    return (out - out.min()) / (out.max() - out.min())

def tree(w, x, y, z, rng):
    h = rng.integers(4, 7)
    for dy in range(h - 2, h + 2):
        r = 2 if dy < h else 1
        for dx in range(-r, r + 1):
            for dz in range(-r, r + 1):
                if abs(dx) == r and abs(dz) == r and rng.random() < .6: continue
                if w[x+dx, y+dy, z+dz] == 0: w[x+dx, y+dy, z+dz] = N["leaves"]
    w[x, y:y+h, z] = N["log"]

def overworld():
    S, H = 224, 128; w = np.zeros((S, H, S), np.uint8); rng = np.random.default_rng(5)
    f = fractal(S, 3, 6, 11); m = fractal(S, 2, 5, 4); xx, zz = np.mgrid[:S, :S]
    h = 56 + f * 14 + np.clip(m - .55, 0, 1) ** 1.3 * 130
    lake = np.exp(-(((xx - 118) / 40.) ** 2 + ((zz - 92) / 30.) ** 2)); h -= lake * 16
    hut = np.exp(-(((xx - 92) / 13.) ** 2 + ((zz - 132) / 13.) ** 4)); h = h * (1 - hut) + 65 * hut
    h = h.astype(int)
    yy = np.arange(H)[None, :, None]; hh = h[:, None, :]
    w[np.broadcast_to(yy < hh - 3, w.shape)] = N["stone"]; w[np.broadcast_to((yy >= hh - 3) & (yy < hh), w.shape)] = N["dirt"]
    top = np.broadcast_to(yy == hh, w.shape); hb = np.broadcast_to(hh, w.shape)
    w[top & (hb >= 64)] = N["grass"]; w[np.broadcast_to((yy <= hh) & (yy > hh - 3), w.shape) & (hb < 64)] = N["sand"]
    w[top & (hb > 92)] = N["stone"]; w[top & (hb > 102)] = N["snow"]
    w[(w == 0) & np.broadcast_to(yy <= 62, w.shape)] = N["water"]
    for _ in range(330):
        x, z = rng.integers(6, S - 6, 2)
        if 64 <= h[x, z] < 90 and not (72 < x < 112 and 112 < z < 152): tree(w, x, h[x, z] + 1, z, rng)
    for _ in range(9000):
        x, z = rng.integers(1, S - 1, 2); y = h[x, z] + 1
        if y < 93 and w[x, y-1, z] == N["grass"] and w[x, y, z] == 0: w[x, y, z] = N["flower"] if rng.random() < .08 else N["tallgrass"]
    # cottage
    x0, z0, y0 = 84, 126, 65
    w[x0-3:x0+14, y0+1:y0+12, z0-3:z0+13] = 0
    w[x0:x0+11, y0, z0:z0+10] = N["planks"]
    w[x0:x0+11, y0+1:y0+5, z0:z0+10] = N["bricks"]; w[x0+1:x0+10, y0+1:y0+5, z0+1:z0+9] = 0
    for c in ((x0, z0), (x0+10, z0), (x0, z0+9), (x0+10, z0+9)): w[c[0], y0+1:y0+5, c[1]] = N["log"]
    for k in range(6): w[x0-1:x0+12, y0+5+k, z0-1+k:z0+11-k] = N["planks"] if k < 5 else 0
    for k in range(5): w[x0+1:x0+10, y0+5+k-1 if k else y0+5, z0+1+k:z0+9-k] = 0
    w[x0+2:x0+4, y0+2:y0+4, z0] = N["glass"]; w[x0+7:x0+9, y0+2:y0+4, z0] = N["red_glass"]; w[x0+10, y0+2:y0+4, z0+3:z0+6] = N["blue_glass"]
    w[x0+5, y0+1:y0+3, z0] = 0; w[x0+5, y0+1, z0+7] = N["glowstone"]; w[x0+2, y0+1, z0+7] = N["gold"]; w[x0+8, y0+1, z0+7] = N["iron"]
    w[x0+4, y0+2, z0-1] = N["torch"]; w[x0+6, y0+2, z0-1] = N["torch"]; w[x0-3, y0+1, z0-2] = N["soul"]
    for k, n in enumerate(("soul", "torch", "soul", "torch")): w[x0+2+k*6, y0+1, z0-7] = N[n] if w[x0+2+k*6, y0+1, z0-7] == 0 else w[x0+2+k*6, y0+1, z0-7]
    # material row on its own sand bar
    for x in range(65, 86):
        for z in range(113, 123): w[x, 50:64, z] = N["sand"]; w[x, 64:, z] = 0; h[x, z] = 63
    for k, n in enumerate(("gold", "iron", "white", "obsidian", "redstone", "verdant", "pearl", "glowstone")):
        x, z = 68 + k * 2, 118; y = h[x, z] + 1; w[x, y:y+2, z] = N[n]; w[x, y+2:y+6, z] = 0
    # 3x3 wall on the sand bar with the lake behind it
    for k, n in enumerate(("gold", "redstone", "iron", "obsidian", "glass", "ice", "diamond")):
        w[65+k*3:68+k*3, 64:67, 121] = N[n]
    w[112:118, 70, 184:192] = N["gold"]; w[111, 66:70, 184:192] = N["gold"]      # overhang and wall above grass
    # glass house, two colours stacked, on the sand bar east of the lake row
    w[60:65, 64:72, 100:112] = 0; w[60:65, 63, 100:112] = N["white"]
    w[60:64, 64:67, 111] = N["glass"]; w[61:64, 69, 101:108] = N["red_glass"]; w[60:63, 67, 103:110] = N["blue_glass"]
    return w

def ice():
    w = overworld(); w[:, 62:, :][np.isin(w[:, 62:, :], [N["tallgrass"], N["flower"]])] = 0; w[60:200, 62:66, 60:125][np.isin(w[60:200, 62:66, 60:125], [N["sand"], N["grass"], N["dirt"]])] = 0
    w[(w == N["water"])] = N["packed"]; w[60:200, 62, 60:125][w[60:200, 62, 60:125] == 0] = N["packed"]; return w

def lab():
    """Ice sheet with 3x3 material walls, glass panes in front of them and an iron corner"""
    w = np.zeros((160, 80, 160), np.uint8); w[:, 29] = N["packed"]; w[:, 30] = N["ice"]
    for k, n in enumerate(("netherite", "packed", "iron", "gold", "diamond", "emerald")): w[70+k*3:73+k*3, 31:34, 80] = N[n]
    for k, n in enumerate(("pink_glass", "purple_glass")): w[74+k*3:77+k*3, 31:34, 100] = N[n]
    w[75:81, 37, 103:106] = N["pink_glass"]; w[75:81, 38, 103:106] = N["blue_glass"]; w[75:81, 30, 102:108] = N["white"]
    w[102:124, 29:31, 98:128] = N["sand"]; w[102:124, 31, 98] = N["bricks"]
    for k, n in enumerate(("netherite", "iron", "gold", "copper")): w[104+k*4:108+k*4, 31:35, 102] = N[n]; w[105+k*4, 31, 105] = N[n]
    for k, n in enumerate(("slime", "honey")): w[96+k*5:99+k*5, 31:34, 120] = N[n]; w[97+k*5, 31, 122] = N[n]
    w[94:106, 29:31, 112:124] = N["grass"]; w[95:105, 31, 117] = N["flower"]; w[94:106:3, 31:33, 115] = N["log"]
    w[94:125, 29:31, 132:152] = N["sand"]
    for k, n in enumerate(("diamond", "emerald", "amethyst", "obsidian", "coal", "lapis", "redstone", "raw_iron")): w[95+k*4:97+k*4, 31:33, 144] = N[n]; w[95+k*4, 31, 147] = N[n]
    w[94:125:3, 31:35, 139] = N["log"]; w[95:125:4, 31, 141] = N["bricks"]; w[96:125:5, 31, 140] = N["flower"]
    for k, n in enumerate(("sand", "grass", "stone", "dirt", "gravel", "cobble", "snow")): w[20+k*3:23+k*3, 29:31, 100:112] = N[n]; w[20+k*3:23+k*3, 31:34, 100] = N[n]
    rr = np.random.default_rng(4); w[18:44, 29:31, 112:124] = np.array([N[n] for n in ("sand", "grass", "stone", "dirt", "gravel")], np.uint8)[(fractal(26, 5, 2, 6)[:, :12] * 4.99).astype(int)][:, None]
    for k, n in enumerate(("log", "planks", "bricks", "cobble")): w[46+k*4:49+k*4, 31:34, 108] = N[n]
    w[44:62, 29:31, 106:124] = N["grass"]; w[50:56, 29:31, 112:124] = N["sand"]
    w[60:84, 29:31, 132:150] = N["stone"]; w[60:84, 31:36, 140] = N["stone"]
    for k, n in enumerate(("coal", "iron", "gold", "redstone", "diamond", "lapis", "emerald")): w[61+k*3:63+k*3, 32+k%2:34+k%2, 140] = N["ore_" + n]
    for k, n in enumerate(("polished", "quartz", "coal", "lapis", "redstone", "raw_iron")): w[61+k*4:63+k*4, 31:33, 144] = N[n]
    for k, n in enumerate(("obsidian", "diamond", "lapis", "emerald", "gold", "iron", "netherite", "coal", "amethyst", "copper")): w[20+k*3:23+k*3, 40:43, 60] = N[n]
    w[44:47, 43, 60] = N["cluster"]; w[100:110, 33, 143] = 0; w[103:106, 33, 144] = N["cluster"]
    w[40:48, 30, 40:48] = N["iron"]; w[40:48, 31:35, 47] = N["iron"]; w[47, 31:34, 43:48] = N["iron"]; w[42:44, 31, 43:45] = N["iron"]; w[46, 31, 41] = N["iron"]; w[43:45, 30, 55:60] = N["iron"]
    for k, n in enumerate(("stone", "bricks", "planks", "log", "cobble", "dirt", "sand", "snow")): w[104+k*3:106+k*3, 50:52, 36:38] = N[n]     # floating: lit and shaded faces
    kinds = ("stone", "cobble", "sbricks", "planks", "polished", "quartz", "deepslate", "sandstone"); w[100:142, 59, 96:110] = N["grass"]
    for k, n in enumerate(kinds): w[102+k*5:105+k*5, 60, 106] = N[n + "_stairs"]; w[102+k*5:105+k*5, 60, 104] = N[n + "_slab"]; w[102+k*5:104+k*5, 60:62, 102] = N[n]
    for k, n in enumerate(("stone", "granite", "diorite", "deepslate", "pore", "cobble", "sandstone", "concrete", "sbricks", "vbricks", "planks", "log", "raw_iron", "lapis", "coal")): w[100+k*2:102+k*2, 62:64, 78] = N[n]
    for k, n in enumerate(("soulsand", "soulsoil", "basalt", "smoothbasalt", "blackstone", "deepslate", "bedrock", "netherrack", "nylium", "moss", "podzol", "clay", "calcite", "tuff", "drip", "pore")): w[4+k*2:6+k*2, 60:62, 140:142] = N[n]
    for k, n in enumerate(("nethergold", "deepcoal")): w[60+k*2:62+k*2, 60:62, 140] = N["ore_" + n]
    w[64:66, 60:62, 140] = N["infested"]; w[67:69, 60, 140] = N["outlined"]
    for k, n in enumerate(("redstone", "diamond", "emerald", "lapis", "quartz", "gold", "copper", "iron", "coal", "deepdia", "nethergold", "deepcoal")): w[40+k*2, 66, 140] = N["ore_" + n]       # single blocks, all sides in view
    for k, n in enumerate(("terracotta", "concrete", "wool", "stripped", "birch", "log", "polgranite", "polished")): w[4+k*2:6+k*2, 66:68, 140] = N[n]
    for k, n in enumerate(("redstone", "diamond", "emerald", "lapis", "quartz", "gold", "copper", "iron", "coal", "deepdia")): w[40+k*2:42+k*2, 60:62, 140] = N["ore_" + n]
    w[38:62, 40:58, 120:138] = 0; w[38:62, 45, 120:137] = w[38:62, 50, 120:137] = N["stone"]; w[37, 45:51, 120:137] = w[62, 45:51, 120:137] = w[37:63, 45:51, 119] = w[37:63, 45:51, 136] = N["stone"]        # dark cave with ores
    for k, n in enumerate(("redstone", "diamond", "emerald", "lapis", "gold", "copper", "iron", "coal", "deepdia")): w[40+k*2, 47, 119] = N["ore_" + n]
    w[144:158, 45:47, 52:66] = N["nylium"]; w[148:153, 46, 57:62] = N["grass"]; w[148, 47:51, 57] = N["log"]; w[150:152, 47, 64] = N["grass"]      # a small patch on other ground
    for x0, n in ((4, "dirt"), (18, "smooth"), (32, "concrete")):        # basins with steps at 1, 2, 4 and 8 blocks of water
        w[x0:x0+12, 50:60, 4:20] = N[n]; w[x0+1:x0+11, 59, 5:19] = N["water"]
        for k, d in enumerate((2, 4, 8)): w[x0+1:x0+11, 60-d:59, 5+4*(k+1)-1:19] = N["water"]
    w[56:58, 46:49, 126:128] = N["amethyst"]; w[58, 46:49, 126] = N["cluster"]; w[57, 46:49, 125] = N["cluster"]; w[54, 46, 130] = N["torch"]         # clusters behind a block that can be seen through
    w[46:60, 59, 4:20] = N["smooth"]; w[48:57, 60:62, 8] = N["pane"]; w[49:56, 60:62, 15] = N["cpane"]; w[48:51, 60, 12] = N["smooth_slab"]         # panes and slabs on smooth stone
    w[64:75, 59, 4:20] = N["smooth"]; w[65:74, 59, 5:19] = N["water"]; w[64:75, 58, 4:20] = N["smooth"]; w[66:73, 60:68, 4] = N["stone"]; w[67:72, 60:67, 5] = N["falls"]; w[73, 60:66, 12] = N["falls"]       # a curtain and a single column of falling water
    w[100:142, 60, 108:110] = N["tallgrass"]
    for k, n in enumerate(("glazed_a", "glazed_b", "chiseled", "pillar", "melon", "pumpkin", "hay", "sponge", "comb", "wart", "kelp", "bone", "wool", "dwool")): w[90+k*2:92+k*2, 70:72, 140] = N[n]
    for k, n in enumerate(("glow2", "sealamp", "froglight", "magma", "sculk", "crying")): w[124+k*2:126+k*2, 70:72, 140] = N[n]
    for k, n in enumerate(("leaves", "needles", "cherry")): w[140+k*3:143+k*3, 69:72, 139:142] = N[n]
    w[120:158, 45, 20:26] = N["planks"]          # raised deck, for rain at grazing angles
    w[40:44, 31, 52:56] = N["iron"]; w[43:46, 32:34, 55] = N["iron"]; w[42, 32, 53] = N["ice"]; w[41, 32, 52] = N["ice"]
    return w

def grove():
    """Three trees on a lawn"""
    w = np.zeros((64, 64, 64), np.uint8); w[:, 0:21] = N["stone"]; w[:, 21] = N["grass"]
    w[4:13, 22:27, 46] = N["quartz"]; w[13:15, 22:27, 46] = N["pillar"]; w[15:17, 22:25, 46] = N["chiseled"]; w[4:17, 21, 47:56] = N["quartz"]; w[6:9, 22, 49] = N["quartz_stairs"]; w[10:13, 22, 49] = N["quartz_slab"]        # a marble hall
    for k in range(8): w[26+k, 22, 44] = N["flower"]; w[26+k, 22, 45] = N["tall_lo"]; w[26+k, 23, 45] = N["tall_up"]; w[26+k, 22, 46] = N["tallgrass"]        # flowers to walk through
    for k, n in enumerate(("ore_diamond", "ore_emerald", "ore_deepdia")): w[44+k*4:46+k*4, 22:24, 50:52] = N[n]
    w[44:56, 27, 56:60] = N["drip"]
    for k in range(5): w[45+k*2, 26, 58] = N["dbase"]; w[45+k*2, 25, 58] = N["dcone"]        # gems and hanging dripstone
    w[18:43, 21, 52:62] = N["sand"]; w[34:43, 21, 52:62] = N["gravel"]; w[18:26, 22, 52:62] = N["snow_slab"]        # to walk on: thin snow, sand, gravel
    w[12, 22, 38] = N["campfire"]; w[9, 22, 38] = N["soulcamp"]
    for x0, l in ((20, "leaves"), (31, "needles"), (42, "cherry")):
        w[x0, 22:27, 30] = N["log"]
        for x in range(-4, 5):
            for y in range(-2, 4):
                for z in range(-4, 5):
                    if (x / 4.2) ** 2 + (y / (2.6 if y < 0 else 3.4)) ** 2 + (z / 4.2) ** 2 < 1.0 and w[x0+x, 28+y, 30+z] == 0: w[x0+x, 28+y, 30+z] = N[l]
    for x0, n in ((50, "leaves"), (54, "cherry"), (58, "needles")):          # small trees, their trunk ends among the leaves
        w[x0, 22:28, 38] = N["log"]
        for x in range(-2, 3):
            for y in range(25, 29):
                for z in range(-2, 3):
                    if abs(x) + abs(z) <= (2 if y < 28 else 1) and w[x0+x, y, 38+z] == 0: w[x0+x, y, 38+z] = N[n]
    return w

def nether():
    S, H = 128, 96; w = np.full((S, H, S), N["netherrack"], np.uint8); rng = np.random.default_rng(2)
    f = fractal(S, 3, 5, 3); c = fractal(S, 3, 5, 9); fl = (24 + f * 22).astype(int); ce = (62 + c * 22).astype(int)
    for x in range(S):
        for z in range(S): w[x, fl[x, z]:ce[x, z], z] = 0; w[x, 2:33, z][w[x, 2:33, z] == 0] = N["lava"]
    for _ in range(60):
        x, z = rng.integers(4, S-4, 2); y = ce[x, z]
        if y < H - 2: w[x-1:x+1, y-rng.integers(1, 4):y, z-1:z+1] = N["glowstone"]
    for x, z, n in ((60, 70, "soul"), (66, 76, "soul"), (58, 64, "torch")): w[x, fl[x, z] if fl[x, z] > 33 else 33, z] = N[n]
    return w

def end():
    S, H = 160, 96; w = np.zeros((S, H, S), np.uint8); f = fractal(S, 4, 5, 8); xx, zz = np.mgrid[:S, :S]
    r = np.hypot(xx - 80, zz - 80); t = (56 + f * 7 - np.clip(r - 52, 0, 99) * .35).astype(int); b = (56 - np.clip(58 - r, 0, 99) * .5 - f * 6).astype(int)
    for x in range(S):
        for z in range(S):
            if t[x, z] > b[x, z] and r[x, z] < 66: w[x, b[x, z]:t[x, z], z] = N["end_stone"]
    for k in range(8):
        a = k / 8 * 6.283; cx, cz = int(80 + 36 * np.cos(a)), int(80 + 36 * np.sin(a)); m = np.hypot(xx - cx, zz - cz) < 3.2
        
        for y in range(50, 72 + k * 2): w[:, y][m] = N["obsidian"]
        w[cx, 72 + k * 2, cz] = N["pearl"]
    return w

def yard():
    """Campfires, amethyst, lava, copper, sponge and a wall of rock beds"""
    w = np.zeros((64, 48, 64), np.uint8); w[:, :10] = N["stone"]
    for k, n in enumerate(("campfire", "soulcamp", "camp_off")): w[10+k*3, 10, 12] = N[n]
    for k, n in enumerate(("bud_s", "bud_m", "bud_l", "cluster_up")): w[24+k*2, 10, 12] = N[n]
    w[35, 12, 12] = N["amethyst"]
    for n, o in (("up", (0, 1, 0)), ("down", (0, -1, 0)), ("north", (0, 0, -1)), ("south", (0, 0, 1)), ("west", (-1, 0, 0)), ("east", (1, 0, 0))): w[35+o[0], 12+o[1], 12+o[2]] = N["cluster_" + n]
    w[42:49, 9, 8:15] = N["lava_8"]; w[42:49, 10:15, 7] = N["stone"]; w[45, 10:15, 7] = N["lava_fall"]; w[45, 9, 8:15] = N["lava_6"]
    for x in range(-3, 4):          # a spring that spreads over flat ground
        for z in range(abs(x) - 3, 4 - abs(x)): w[56+x, 10, 12+z] = N[f"lava_{8 - 2 * (abs(x) + abs(z))}"]
    w[3:6, 10:13, 30] = N["sponge"]; w[3:6, 9, 31:34] = N["sponge"]; w[7:10, 10:13, 30] = N["wet_sponge"]
    for k, n in enumerate(("copper", "copper_exposed", "copper_weathered", "copper_oxidized", "iron", "gold", "netherite")): w[12+k*3:15+k*3, 10:13, 30] = N[n]
    for k, n in enumerate(("cut_copper", "chiseled_copper", "cut_copper_oxidized", "chiseled_copper_oxidized")): w[12+k*3:15+k*3, 13:15, 30] = N[n]; w[12+k*3:15+k*3, 9, 31:33] = N[n]
    for k, n in enumerate(("diamond", "emerald", "amethyst")): w[36+k*4:40+k*4, 10:14, 27:31] = N[n]
    b = np.full((26, 14), N["stone"], np.uint8); b[:, :5] = N["deepslate"]; b[:, 11:] = N["dirt"]; b[16:18, 9:11] = N["dirt"]; b[18, 10] = N["dirt"]; b[2:7, 7:10] = N["granite"]; b[2:4, 9] = N["stone"]; b[8:13, 6:8] = N["cobble"]; b[19:22, 6:10] = N["gravel"]; b[22:26, 5:7] = N["diorite"]; b[9:16, 4] = N["tuff"]; b[4, 3] = N["ore_deepdia"]; b[12, 9] = N["ore_iron"]
    w[4:30, 10:24, 50] = b; w[4:30, 24, 50] = N["grass"]; w[4:30, 10:24, 48:50] = N["stone"]; w[4:30, 24, 48:50] = N["grass"]
    for k, n in enumerate(("sand", "gravel", "dirt", "stone")): w[34+k*5:39+k*5, 9, 44:49] = N[n]; w[34+(k*2+1)%4*5:39+(k*2+1)%4*5, 9, 49:54] = N[n]
    w[34:54, 9, 54:60] = N["grass"]
    return w

def spires():
    """Pointed dripstone, spikes of sulfur, icicles: hanging and standing, one to four blocks long"""
    w = np.zeros((64, 48, 64), np.uint8); w[:, :10] = N["stone"]
    for k, (m, c) in enumerate((("dr", "drip"), ("su", "sulfur"), ("ic", "packed"))):
        w[4+k*14:16+k*14, 18, 6:14] = N[c]; w[4+k*14:16+k*14, 9, 6:14] = N[c]
        for i in range(4):
            for j, p in enumerate((["tip"], ["tip", "frustum"], ["tip", "frustum", "base"], ["tip", "frustum", "middle", "base"])[i]): x = 5 + k * 14 + i * 3; w[x, 18 - (i + 1) + j, 8] = N[f"{m}_{p}"]; w[x, 10 + i - j, 11] = N[f"{m}_{p}_up"]
    return w

def freeze():
    """A hall of the blocks Minecraft 26 brought"""
    w = np.zeros((48, 48, 48), np.uint8); w[:, :10] = N["stone"]
    for k, n in enumerate(("sulfur", "cinnabar", "calcite", "ice_bricks", "snow_bricks", "packed")): w[4+k*7:11+k*7, 9, 4:40] = N[n]; w[4+k*7:11+k*7, 10:17, 4] = N[n]
    for k, n in enumerate(("sulfur_slab", "cinnabar_stairs", "calcite_stairs", "ice_stairs", "concrete_stairs")): w[5+k*7:9+k*7, 10, 7] = N[n]
    w[12:16, 10:13, 5] = N["cut_cinnabar"]; w[26:29, 12, 5] = N["cut_cinnabar"]
    w[4:46, 17, 4:11] = N["packed"]; w[4:18, 17, 4:11] = N["sulfur"]
    for k in range(5): w[27+k*3, 16, 9-k%2] = N["icicle_base"]; w[27+k*3, 15, 9-k%2] = N["icicle_base" if k % 2 else "icicle_tip"]; w[27+k*3, 14, 9-k%2] = N["icicle_tip"] if k % 2 else 0; w[6+k*2, 16, 9-k%2] = N["spike"]
    for k in range(3): w[28+k*4, 10, 11] = N["icicle_base_up"]; w[28+k*4, 11, 11] = N["icicle_tip_up"]; w[26+k*5, 10, 13-k] = N["frost"]
    w[40:44, 10:13, 10] = N["packed"]; w[40:44, 13, 10] = N["frost"]; w[33:39, 9, 14:19] = N["brittle"]; w[33:39, 8, 14:19] = N["calcite"]; w[5:9, 13:16, 14:18] = N["red_leaves"]; w[7, 10:13, 16] = N["log"]
    return w

def flat():
    """Superflat land, goes on in the LODs a hair lower than the blocks"""
    w = np.zeros((224, 40, 224), np.uint8); w[:, :5] = N["stone"]; w[:, 5] = N["grass"]; return w

def light(w, has_sky=True):
    op = opaque[w]; trans = ~op; H = w.shape[1]
    sky = np.zeros(w.shape, np.int8); blk = np.array([0] + [b[5] for b in BL[1:]], np.int8)[w]
    if has_sky:
        col = np.cumprod(trans[:, ::-1], 1)[:, ::-1].astype(bool)
        wat = np.cumsum(((w == N["water"]) | (w == N["leaves"]))[:, ::-1], 1)[:, ::-1]
        sky = np.where(col, np.clip(15 - wat, 0, 15), 0).astype(np.int8)
    for L in (sky, blk):
        for _ in range(15):
            n = np.zeros_like(L)
            for ax in range(3):
                for s in (1, -1):
                    r = np.roll(L, s, ax); e = [slice(None)] * 3; e[ax] = 0 if s == 1 else -1; r[tuple(e)] = 0; n = np.maximum(n, r)
            n = np.where(trans, n - 1, 0); L[:] = np.maximum(L, n)
    return sky.astype(np.float32), blk.astype(np.float32)

F = [((1,0,0), [(1,1,1),(1,0,1),(1,0,0),(1,1,0)]), ((-1,0,0), [(0,1,0),(0,0,0),(0,0,1),(0,1,1)]), ((0,1,0), [(0,1,0),(0,1,1),(1,1,1),(1,1,0)]),
     ((0,-1,0), [(0,0,1),(0,0,0),(1,0,0),(1,0,1)]), ((0,0,1), [(0,1,1),(0,0,1),(1,0,1),(1,1,1)]), ((0,0,-1), [(1,1,0),(1,0,0),(0,0,0),(0,1,0)])]
UV = np.array([(0, 0), (0, 1), (1, 1), (1, 0)], np.float32)
GREEN = np.array((.47, .74, .33), np.float32)

def box(lo, size, tile):
    """One cube with the same sprite on every side, for what the game lays over a block"""
    o = []
    for n, cs in F:
        q = np.zeros((4, 30), np.float32); ty, tx = divmod(T[tile], 16); q[:, :3] = np.asarray(lo) + np.array(cs, float) * size; q[:, 3:6] = n; q[:, 6:10] = 1
        q[:, 10] = (tx + UV[:, 0]) / 16; q[:, 11] = (ty + UV[:, 1]) / 16; q[:, 13] = 240; q[:, 14] = -1; o.append(q)
    return np.array(o, np.float32)
def gear(k, x, y, z):
    """Armour on a stand and the sword of the same material: {shader id: quads}, see ID_GEAR"""
    def quad(c, n, tile, r, t):
        q = np.zeros((4, 30), np.float32); ty, tx = divmod(T[tile], 16); uv = np.array(r[:2]) + UV * (np.array(r[2:]) - np.array(r[:2]))
        q[:, :3] = np.array((x, y, z)) + c; q[:, 3:6] = n; q[:, 6:10] = 1; q[:, 10] = (tx + uv[:, 0] / 16) / 16; q[:, 11] = (ty + uv[:, 1] / 16) / 16; q[:, 13] = 240
        q[:, 18:20] = q[:, 10:12].mean(0); q[:, 22:25] = t; q[:, 25] = 1; return q
    out = {}
    if f"armour_{k}" in T:
        o = []
        for (a, b) in (((-4, 24, -4), (4, 32, 4)), ((-5, 12, -3), (5, 24, 3)), ((-9, 14, -2.5), (-5, 24, 2.5)), ((5, 14, -2.5), (9, 24, 2.5)), ((-4.5, 0, -2.5), (0, 12, 2.5)), ((0, 0, -2.4), (4.5, 12, 2.6))):
            a, b = np.array(a) / 16., np.array(b) / 16.
            for n, cs in F:
                c = a + np.array(cs) * (b - a); t = c[3] - c[0]; h = np.linalg.norm(c[1] - c[0]) * 16; o.append(quad(c, n, f"armour_{k}", (0, 0, np.linalg.norm(t) * 16, h), t / np.linalg.norm(t)))
        out[200 + k] = np.array(o)
    if f"sword_{k}" in T:
        c = np.array([(.95, 1.5, .5), (.95, .5, .5), (1.95, .5, .5), (1.95, 1.5, .5)]); out[210 + k] = np.array([quad(c, (0, 0, 1), f"sword_{k}", (0, 0, 16, 16), (1, 0, 0))])
    return out

def mesh(w, has_sky=True):
    """returns {layer: float32[n,4,29]}; pos3 nrm3 col4 uv2 lm2 ent4 mid2->4 tan4 midb4"""
    sky, blk = light(w, has_sky); S = w.shape; out = {"solid": [], "translucent": []}
    tile = np.array([[0, 0]] + [[T[b[2]], T[b[3]]] for b in BL[1:]]); ids = np.array([-1] + [SWAP.get(b[0], b[1]) or -1 for b in BL[1:]])
    emi = np.array([0] + [b[5] for b in BL[1:]])
    def emit(layer, idx, corners, n, tl, lp, uvr=(0, 0, 1, 1), center=None, tint=None):
        m = len(idx)
        if not m: return
        b = w[tuple(idx.T)]; q = np.zeros((m, 4, 30), np.float32); c = np.asarray(corners, np.float32)
        q[..., :3] = idx[:, None] + c; q[..., 3:6] = n; q[..., 6:10] = 1
        if tint is not None: q[..., 6:9] = tint[:, None]
        ty, tx = np.divmod(tl, 16); uv = np.array(uvr[:2]) + UV * (np.array(uvr[2:]) - np.array(uvr[:2]))
        q[..., 10] = (tx[:, None] + uv[:, 0]) / 16; q[..., 11] = (ty[:, None] + uv[:, 1]) / 16
        lp = np.clip(lp, 0, np.array(S) - 1)
        q[..., 12] = blk[tuple(lp.T)][:, None] * 16; q[..., 13] = np.where((lp[:, 1] >= S[1] - 1), 15 if has_sky else 0, sky[tuple(lp.T)])[:, None] * 16
        if tint is not None or layer == "solid":         # baked ambient occlusion, like vanilla
            nn = np.array(n); ax = int(np.argmax(np.abs(nn))) if np.abs(nn).max() == 1 else -1
            if ax >= 0 and np.shape(corners) == (4, 3):
                a1, a2 = [a for a in range(3) if a != ax]; at = lambda o: opaque[w[tuple(np.clip(idx + nn + o, 0, np.array(S) - 1).T)]]
                for v in range(4):
                    o1 = np.zeros(3, int); o2 = o1.copy(); o1[a1] = 1 if c[v, a1] > .5 else -1; o2[a2] = 1 if c[v, a2] > .5 else -1
                    q[:, v, 6:9] *= (1 - .2 * (at(o1).astype(np.float32) + at(o2) + at(o1 + o2)))[:, None]
        q[..., 14] = ids[b][:, None]; q[..., 15] = -1
        q[..., 18] = (tx[:, None] + np.mean(uv[:, 0])) / 16; q[..., 19] = (ty[:, None] + np.mean(uv[:, 1])) / 16
        t = c[3] - c[0]; q[..., 22:25] = t / np.linalg.norm(t); q[..., 25] = 1
        q[..., 26:29] = (.5 - c) * 64; q[..., 29] = emi[b][:, None]
        out[layer].append(q)
    pad = np.zeros(np.array(S) + 2, np.uint8); pad[1:-1, 1:-1, 1:-1] = w
    k = kind[w]
    for fi, (n, cs) in enumerate(F):
        nb = pad[1+n[0]:1+n[0]+S[0], 1+n[1]:1+n[1]+S[1], 1+n[2]:1+n[2]+S[2]]
        cube = ((k == 0) | (k == 1)) & ~opaque[nb] & ~((k == 1) & False)
        idx = np.argwhere(cube); b = w[tuple(idx.T)]; tl = tile[b, 0 if n[1] else 1].copy()
        if n[1] == -1: tl[b == N["grass"]] = T["dirt"]
        tint = np.ones((len(idx), 3), np.float32)
        if n[1] == 1: tint[b == N["grass"]] = GREEN
        tint[(b == N["leaves"]) | (b == N["needles"])] = GREEN * .85
        emit("solid", idx, cs, n, tl, idx + n, tint=tint)
        tr = (k == 4) & ~opaque[nb] & (nb != w)
        idx = np.argwhere(tr); b = w[tuple(idx.T)]
        wt = b == N["water"]; c = np.array(cs, np.float32)
        cw = c.copy(); cw[:, 1] *= .888
        emit("translucent", idx[wt], cw if True else c, n, tile[b[wt], 0], idx[wt] + n, tint=np.tile(np.array((.25, .46, .89), np.float32), (wt.sum(), 1)))
        fa = b == N["falls"]; rest = ~wt & ~fa
        for full in (False, True):      # falling water: whole cells below more water, sides drawn from both directions and a hair inside the cell like in the game
            p = idx[fa]; up = pad[1 + p[:, 0], 2 + p[:, 1], 1 + p[:, 2]] == N["falls"]; p = p[up == full]; cf = c.copy(); cf[:, 1] *= 1. if full else .888
            if n[1] == 0: cf -= np.array(n) * .001
            emit("translucent", p, cf, n, np.full(len(p), T["water"]), p + n, tint=np.tile(np.array((.25, .46, .89), np.float32), (len(p), 1)))
            if n[1] == 0: emit("translucent", p, cf[::-1], tuple(-np.array(n)), np.full(len(p), T["water"]), p + n, tint=np.tile(np.array((.25, .46, .89), np.float32), (len(p), 1)))
        emit("translucent", idx[rest], c, n, tile[b[rest], 0], idx[rest] + n)
    idx = np.argwhere(k == 2); b = w[tuple(idx.T)]; tint = np.ones((len(idx), 3), np.float32); tint[b == N["tallgrass"]] = GREEN
    for a, e in (((.05, .05), (.95, .95)), ((.95, .95), (.05, .05)), ((.05, .95), (.95, .05)), ((.95, .05), (.05, .95))):
        cs = [(a[0], .95, a[1]), (a[0], 0, a[1]), (e[0], 0, e[1]), (e[0], .95, e[1])]
        dx, dz = e[0]-a[0], e[1]-a[1]; nn = np.array((-dz, 0, dx)) / np.hypot(dx, dz)
        up = np.isin(b, [v for k, v in N.items() if k.endswith("_up") and BL[v][1] in (173, 185)]); emit("solid", idx[~up], cs, nn, tile[b[~up], 0], idx[~up], tint=tint[~up])
        emit("solid", idx[up], [(x, .95 - y, z) for x, y, z in (cs[3], cs[2], cs[1], cs[0])], nn, tile[b[up], 0], idx[up])          # the same model on its head
    idx = np.argwhere(k == 3); b = w[tuple(idx.T)]
    lo, hi, ht = 7/16, 9/16, 10/16
    for n, cs in F:
        c = np.array(cs, np.float32); c[:, 0] = lo + c[:, 0] * (hi - lo); c[:, 2] = lo + c[:, 2] * (hi - lo); c[:, 1] *= ht
        emit("solid", idx, c, n, tile[b, 0], idx, (lo, 6/16, hi, 8/16) if n[1] else (lo, 6/16, hi, 1))
    idx = np.argwhere(w == N["outlined"])        # coloured strips along the edges, like the models of some resource packs
    for lo, hi in (((2, 14, 0), (14, 16, 2)), ((2, 14, 14), (14, 16, 16)), ((2, 0, 14), (14, 2, 16)), ((0, 0, 14), (2, 16, 16)), ((14, 0, 14), (16, 16, 16)), ((0, 14, 2), (2, 16, 14)), ((14, 14, 2), (16, 16, 14))):
        for n, cs in (F[2], F[4]):
            cs = np.array(cs, np.float32); c = np.array(lo) / 16 + cs * (np.array(hi) - np.array(lo)) / 16 + np.array(n) * .0016; u, v = cs[3] - cs[0], cs[1] - cs[0]
            emit("solid", idx, c, n, np.full(len(idx), T["hl"]), idx + n, ((c[0] - cs[0]) @ u, (c[0] - cs[0]) @ v, (c[2] - cs[0]) @ u, (c[2] - cs[0]) @ v))
    q = 1 / 16.      # panes along x: big faces, and edges cut from the middle of another sprite
    for idx, body, edge, (n, cs) in [(np.argwhere(w == N[b]), bd, e, f) for b, bd, e in (("pane", "pane", "pane_top"), ("cpane", "glass", "cpane_top")) for f in F]:
        if n[2]:
            for x0, x1, dx in ((0, 7, -1), (7, 9, 0), (9, 16, 1)):          # an arm towards each neighbour, and the post between them
                at = idx[w[tuple((idx + (dx, 0, 0)).T)] == w[tuple(idx.T)]]; c = np.array(cs, np.float32); flip = c[0, 0] > .5; c[:, 0] = (x0 + c[:, 0] * (x1 - x0)) * q; c[:, 2] = 9 * q if n[2] > 0 else 7 * q
                emit("translucent", at, c, n, np.full(len(at), T[body]), at, ((16 - x1) * q, 0, (16 - x0) * q, 1) if flip else (x0 * q, 0, x1 * q, 1))
        elif n[0]:
            at = idx[w[tuple((idx + n).T)] != w[tuple(idx.T)]]; c = np.array(cs, np.float32); c[:, 2] = (7 + c[:, 2] * 2) * q; c[:, 0] = (9 if n[0] > 0 else 7) * q          # where the row ends
            emit("translucent", at, c, n, np.full(len(at), T[body]), at, (7 * q, 0, 9 * q, 1))
        elif n[1]:
            for x0, x1 in ((0, 7), (7, 9), (9, 16)):
                c = np.array([(x0, n[1] > 0, 7), (x1, n[1] > 0, 7), (x1, n[1] > 0, 9), (x0, n[1] > 0, 9)], np.float32) * (q, 1, q); c = c if n[1] < 0 else c[::-1]
                at = idx[w[tuple((idx + ((x0 > 8) - (x1 < 8), 0, 0)).T)] == w[tuple(idx.T)]]; m = len(at); before = len(out["translucent"]); emit("translucent", at, c, n, np.full(m, T[edge]), at)
                if len(out["translucent"]) > before:
                    v = out["translucent"][-1]; ty, tx = divmod(T[edge], 16); uu = np.stack([c[:, 2], c[:, 0]], -1); v[..., 10] = (tx + uu[:, 0]) / 16; v[..., 11] = (ty + uu[:, 1]) / 16; v[..., 18:20] = v[:, :, 10:12].mean(1, keepdims=True)
    idx = np.argwhere(k == 7)        # campfires: four logs and two crossed flames
    for a0, e0 in (((.0, .0), (1., 1.)), ((1., 1.), (.0, .0)), ((.0, 1.), (1., .0)), ((1., .0), (.0, 1.))):
        dx, dz = e0[0]-a0[0], e0[1]-a0[1]; emit("solid", idx, [(a0[0], 1.06, a0[1]), (a0[0], .06, a0[1]), (e0[0], .06, e0[1]), (e0[0], 1.06, e0[1])], np.array((-dz, 0, dx)) / np.hypot(dx, dz), np.full(len(idx), T["campfire"]), idx)
    idx = np.argwhere(k == 10); b = w[tuple(idx.T)]        # buds and clusters, growing in any direction: the crossed pictures, turned
    for n, m in (("up", np.eye(3)), ("down", np.diag((1, -1, -1))), ("south", ((1, 0, 0), (0, 0, -1), (0, 1, 0))), ("north", ((1, 0, 0), (0, 0, 1), (0, -1, 0))), ("east", ((0, 1, 0), (-1, 0, 0), (0, 0, 1))), ("west", ((0, -1, 0), (1, 0, 0), (0, 0, 1)))):
        at = b == N["cluster_" + n] if n != "up" else np.isin(b, [N[x] for x in ("cluster_up", "bud_s", "bud_m", "bud_l")]); m = np.array(m, float)
        for a, e in (((.05, .05), (.95, .95)), ((.95, .95), (.05, .05)), ((.05, .95), (.95, .05)), ((.95, .05), (.05, .95))):
            dx, dz = e[0]-a[0], e[1]-a[1]; emit("solid", idx[at], (np.array([(a[0], 1., a[1]), (a[0], 0, a[1]), (e[0], 0, e[1]), (e[0], 1., e[1])]) - .5) @ m.T + .5, m @ (np.array((-dz, 0, dx)) / np.hypot(dx, dz)), tile[b[at], 0], idx[at])
    high = np.zeros(w.shape) - (kind[w] == 0)           # how high lava stands: 0 air, -1 stone. The corners are the mean of the four blocks around them, those that are full count ten times
    for n in (8, 6, 4, 2): high[w == N[f"lava_{n}"]] = n / 9
    for x, y, z in np.argwhere(k == 11):
        h = {}
        for a in (0, 1):
            for c in (0, 1): v = [high[x+p, y, z+q] for p in ((0, a * 2 - 1)) for q in ((0, c * 2 - 1))]; g = [(10 if e >= .8 else 1, e) for e in v if e >= 0]; h[a, c] = sum(p * e for p, e in g) / sum(p for p, e in g)
        at = np.array([(x, y, z)]); tl = np.array([tile[w[x, y, z], 0]]); emit("solid", at, [(0, h[0, 0], 0), (0, h[0, 1], 1), (1, h[1, 1], 1), (1, h[1, 0], 0)], (0, 1, 0), tl, at + (0, 1, 0))
        for n, (a, c), (d, e) in (((-1, 0, 0), (0, 0), (0, 1)), ((1, 0, 0), (1, 1), (1, 0)), ((0, 0, -1), (1, 0), (0, 0)), ((0, 0, 1), (0, 1), (1, 1))):
            if high[x+n[0], y, z+n[2]] == 0: emit("solid", at, [(a, h[a, c], c), (a, 0, c), (d, 0, e), (d, h[d, e], e)], n, tl, at + n)
    for kd, boxes in ((12, [((.06, 0, 0), (.31, .25, 1)), ((.69, 0, 0), (.94, .25, 1)), ((0, .19, .06), (1, .44, .31)), ((0, .19, .69), (1, .44, .94)), ((.31, 0, 0), (.69, .0625, 1))]), (7, [((.06, 0, 0), (.31, .25, 1)), ((.69, 0, 0), (.94, .25, 1)), ((0, .19, .06), (1, .44, .31)), ((0, .19, .69), (1, .44, .94))]), (5, [((0, 0, 0), (1, .5, 1))]), (6, [((0, 0, 0), (1, .5, 1)), ((0, .5, 0), (1, 1, .5))])):        # slabs and stairs: faces show part of the sprite
        idx = np.argwhere(k == kd); b = w[tuple(idx.T)]
        for lo, hi in boxes:
            for n, cs in F:
                cs = np.array(cs, np.float32); c = np.array(lo) + cs * (np.array(hi) - np.array(lo)); u, v = cs[3] - cs[0], cs[1] - cs[0]
                emit("solid", idx, c, n, tile[b, 0], idx, ((c[0] - cs[0]) @ u, (c[0] - cs[0]) @ v, (c[2] - cs[0]) @ u, (c[2] - cs[0]) @ v))
    return {k: np.concatenate(v) if v else np.zeros((0, 4, 30), np.float32) for k, v in out.items()}

LOD_R = 1500
def lods(w):
    """Coarse terrain around the test world in the spirit of Distant Horizons: flat coloured 4 block columns."""
    S, c = w.shape[0], 4; n = (2 * LOD_R + S) // c; o = -LOD_R
    if w.shape[1] == 40:
        q = np.zeros((1, 4, 30), np.float32); a, b = -LOD_R, S + LOD_R; q[0, :, :3] = [(a, 5.98, a), (a, 5.98, b), (b, 5.98, b), (b, 5.98, a)]; q[..., 4] = 1; q[..., 6:10] = (.30, .46, .21, 1); q[..., 13] = 240; q[..., 14] = 13
        return {"lod": q, "lodwater": q * 0, "lodbox": q * 0}
    solid = (w > 0) & (w != N["water"]) & (w != N["tallgrass"]) & (w != N["flower"]); top = w.shape[1] - 1 - solid[:, ::-1].argmax(1)
    f = fractal(n, 9, 7, 21); m = fractal(n, 5, 6, 22); h = 38 + f * 52 + np.clip(m - .5, 0, 1) ** 1.4 * 420; x = (np.arange(n) + .5) * c + o; near = np.maximum(abs(x - S / 2)[:, None], abs(x - S / 2)[None]) - S / 2
    t = np.clip(near / 160, 0, 1); h = h * t + 63 * (1 - t); i = np.clip(x.astype(int), 0, S - 1); ins = near < 0; h = np.where(ins, top[np.ix_(i, i)] + 1, h).astype(int)
    blk = np.where(ins, w[np.ix_(i, i)[0], np.minimum(h, w.shape[1]) - 1, np.ix_(i, i)[1]], 0)
    rng = np.random.default_rng(1); leaf = ((h > 66) & (h < 120) & ~ins & (rng.random((n, n)) < .18)) | (blk == N["leaves"]); h = h + np.where(leaf & ~ins, 7, 0)
    mat = np.where(leaf, 1, np.where(h > 170, 8, np.where(h > 130, 2, np.where(h < 64, 9, 13)))); col = np.zeros((16, 3), np.float32)
    col[1] = (.26, .40, .18); col[2] = (.49,) * 3; col[8] = (.94, .97, .99); col[9] = (.86, .81, .64); col[13] = (.30, .46, .21)
    X, Z = np.meshgrid(np.arange(n) * c + o, np.arange(n) * c + o, indexing="ij")
    def quads(sel, corner, nrm, color, matid):
        q = np.zeros((int(sel.sum()), 4, 30), np.float32); q[..., :3] = corner; q[..., 3:6] = nrm; q[..., 6:9] = color[:, None]; q[..., 9] = 1; q[..., 13] = 240; q[..., 14] = matid[:, None]; return q
    out = []; a = np.ones((n, n), bool); P = lambda s, *v: np.stack([np.stack(np.broadcast_arrays(*[e[s] if isinstance(e, np.ndarray) else e for e in p]), -1) for p in v], 1)
    out.append(quads(a, P(a, (X, h, Z), (X, h, Z + c), (X + c, h, Z + c), (X + c, h, Z)), (0, 1, 0), col[mat[a]], mat[a]))
    for ax, sg in ((0, 1), (0, -1), (1, 1), (1, -1)):
        nb = np.roll(h, -sg, ax); e = [slice(None)] * 2; e[ax] = -1 if sg == 1 else 0; nb[tuple(e)] = 0; s = nb < h; d = np.maximum(nb, h - 60)
        if ax == 0: x0 = X + (c if sg == 1 else 0); v = P(s, (x0, h, Z), (x0, d, Z), (x0, d, Z + c), (x0, h, Z + c))
        else: z0 = Z + (c if sg == 1 else 0); v = P(s, (X, h, z0), (X, d, z0), (X + c, d, z0), (X + c, h, z0))
        if (sg == 1) == (ax == 0): v = v[:, ::-1]
        sm = np.where(mat == 13, 5, mat); cc = col.copy(); cc[5] = (.52, .37, .26); out.append(quads(s, v, (sg, 0, 0) if ax == 0 else (0, 0, sg), cc[sm[s]], sm[s]))
    s = h <= 62; wq = quads(s, P(s, (X, 62.888, Z), (X, 62.888, Z + c), (X + c, 62.888, Z + c), (X + c, 62.888, Z)), (0, 1, 0), np.tile(np.float32((.25, .46, .89)), (int(s.sum()), 1)), np.full(int(s.sum()), 12)); wq[..., 9] = .7
    box = np.zeros((12, 4, 30), np.float32); box[..., 9] = 1; box[..., 12:14] = 240; box[..., 14] = 15                 # the beams of three far beacons
    for k, (x, z, r, tint) in enumerate(((44, 300, 1, (.98, .98, .98)), (68, 367, 1.5, (.70, .18, .15)), (26, 235, .5, (.09, .61, .61)))):
        for j, (a, b) in enumerate((((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1)))):
            q = box[4 * k + j]; q[:, 0] = x + r * np.float32([a[0], b[0], b[0], a[0]]); q[:, 2] = z + r * np.float32([a[1], b[1], b[1], a[1]]); q[:, 1] = 64, 64, 420, 420; q[:, 3:6] = ((0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0))[j]; q[:, 6:9] = tint
    return {"lod": np.concatenate(out), "lodwater": wq, "lodbox": box}
