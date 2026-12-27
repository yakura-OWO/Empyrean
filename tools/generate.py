"""Generates the per-dimension program stubs and the tiling noise textures. Run: python tools/generate.py"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "shaders"
DIMS = {"world0": "DIM_OW", "world-1": "DIM_NETHER", "world1": "DIM_END"}

# program -> (source, defines, stages)
P = {
    "shadow": ("shadow", []), "shadow_water": ("shadow", ["SH_WATER"]), "shadowcomp": ("shadowcomp", []), "shadowcomp1": ("shadowcomp1", []), "shadowcomp2": ("shadowcomp2", []), **{f"shadowcomp{3 + k}": ("shadowcomp3", [f"AXIS {k}"]) for k in range(3)}, **{f"shadowcomp{6 + k}": ("tiles", [f"TILE_STEP {k}"]) for k in range(3)}, "prepare": ("prepare", []),
    # the game draws full blocks and cut-out ones (grass, leaves, plants, campfires) apart; neither has to carry the code of the other
    "gbuffers_terrain": ("solid", ["GB_TERRAIN"]), "gbuffers_terrain_solid": ("solid", ["GB_TERRAIN", "SOLID_PASS"]), "gbuffers_terrain_cutout": ("solid", ["GB_TERRAIN", "CUTOUT_PASS"]), "gbuffers_damagedblock": ("solid", ["GB_PARTICLE", "GB_CRACK", "LATE"]),
    "gbuffers_block": ("solid", ["GB_BLOCK"]), "gbuffers_entities": ("solid", ["GB_ENTITY"]),
    "gbuffers_hand": ("solid", ["GB_HAND"]), "gbuffers_textured": ("solid", ["GB_PARTICLE", "GB_SHEET"]),
    "gbuffers_textured_lit": ("solid", ["GB_PARTICLE", "GB_SHEET"]), "gbuffers_basic": ("solid", ["GB_BASIC"]),
    "gbuffers_line": ("solid", ["GB_LINE"]),
    # see-through things, which new versions of the game draw after the deferred passes
    "gbuffers_particles_translucent": ("solid", ["GB_PARTICLE", "GB_SHEET", "LATE"]), "gbuffers_entities_translucent": ("solid", ["GB_ENTITY", "LATE"]), "gbuffers_block_translucent": ("solid", ["GB_BLOCK", "LATE"]),
    "gbuffers_water": ("water", ["GB_WATER"]), "gbuffers_hand_water": ("water", ["GB_HANDWATER"]),
    "gbuffers_weather": ("water", ["GB_WEATHER"]),
    "dh_terrain": ("dh_terrain", []), "dh_generic": ("dh_terrain", ["DH_BOXES"]), "dh_water": ("water", ["GB_DH"]),
    "gbuffers_spidereyes": ("glow", ["GLOW_GAIN 6.0"]), "gbuffers_beaconbeam": ("glow", ["GLOW_GAIN 5.0"]),
    "gbuffers_armor_glint": ("glow", ["GLOW_GAIN 0.7"]),
    "gbuffers_lightning": ("glow", ["GLOW_GAIN 40.0", "GLOW_UNTEXTURED"]),
    "gbuffers_skybasic": ("discard", []), "gbuffers_skytextured": ("discard", []), "gbuffers_clouds": ("discard", []),
    "deferred": ("deferred", []), "deferred1": ("deferred1", []),
    "deferred2": ("atrous", ["ATROUS_SRC colortex6", "ATROUS_STEP 1.6"]),
    "deferred3": ("atrous", ["ATROUS_SRC colortex11", "ATROUS_STEP 3.7"]),
    "deferred4": ("deferred4", []),
    "composite": ("composite", []), "composite1": ("composite1", []), "composite2": ("composite2", []),
    "composite3": ("composite3", []), "composite4": ("bloom", ["BLOOM_H"]), "composite5": ("bloom", ["BLOOM_V"]),
    "composite6": ("composite6", []), "final": ("final", []),
}

# compute programs that run right before the pass of the same name
BEFORE = {"deferred4": "crystals", "composite1": "reflections", "composite2": "fireworks"}

def stubs():
    for folder, dim in DIMS.items():
        d = ROOT / folder
        d.mkdir(exist_ok=True)
        for name, (src, defs) in P.items():
            stages = {"csh": "CSH"} if name.startswith("shadowcomp") else {"vsh": "VSH", "fsh": "FSH"}
            for ext, st in stages.items():
                lines = ["#version 430 compatibility", f"#define {dim}", f"#define {st}"]
                lines += [f"#define {x}" for x in defs]
                lines.append(f'#include "/program/{src}.glsl"')
                (d / f"{name}.{ext}").write_text("\n".join(lines) + "\n", newline="\n")
            if name in BEFORE: (d / f"{name}.csh").write_text(f'#version 430 compatibility\n#define {dim}\n#define CSH\n#include "/program/{BEFORE[name]}.glsl"\n', newline="\n")
            if name.startswith("gbuffers_terrain"):      # plants the grass
                (d / f"{name}.gsh").write_text(f'#version 430 compatibility\n#define {dim}\n' + "".join(f"#define {x}\n" for x in defs if x.endswith("PASS")) + f'#include "/program/terrain_gs.glsl"\n', newline="\n")
            if name == "gbuffers_terrain" and dim == "DIM_OW":          # only used with the meadow, see shaders.properties
                for ext in ("tcs", "tes"): (d / f"{name}.{ext}").write_text(f'#version 430 compatibility\n#define {dim}\n#define {ext.upper()}\n#include "/program/terrain_ts.glsl"\n', newline="\n")
            if "GB_SHEET" in defs: (d / f"{name}.gsh").write_text(f'#version 430 compatibility\n#define {dim}\n#include "/program/particle_gs.glsl"\n', newline="\n")

def fade(t): return t * t * t * (t * (t * 6 - 15) + 10)

def perlin(n, f, dims, rng):
    g = rng.normal(size=(f,) * dims + (dims,)); g /= np.linalg.norm(g, axis=-1, keepdims=True)
    x = np.arange(n) / n * f
    co = np.meshgrid(*[x] * dims, indexing="ij"); i = [c.astype(int) for c in co]; fr = [c - k for c, k in zip(co, i)]
    out = 0
    for corner in range(2 ** dims):
        o = [(corner >> k) & 1 for k in range(dims)]
        gr = g[tuple((i[k] + o[k]) % f for k in range(dims))]
        dot = sum(gr[..., k] * (fr[k] - o[k]) for k in range(dims))
        w = 1
        for k in range(dims): w = w * (fade(fr[k]) if o[k] else 1 - fade(fr[k]))
        out = out + dot * w
    return out

def worley(n, f, dims, rng):
    pts = rng.random((f,) * dims + (dims,))
    x = np.arange(n) / n * f
    co = np.meshgrid(*[x] * dims, indexing="ij"); i = [c.astype(int) for c in co]
    best = np.full((n,) * dims, 9.0)
    for c in range(3 ** dims):
        o = [(c // 3 ** k) % 3 - 1 for k in range(dims)]
        p = pts[tuple((i[k] + o[k]) % f for k in range(dims))]
        best = np.minimum(best, sum((i[k] + o[k] + p[..., k] - co[k]) ** 2 for k in range(dims)))
    return 1 - np.clip(np.sqrt(best), 0, 1)

def fbm(fn, n, f, oct_, dims, rng):
    return sum(fn(n, f * 2 ** o, dims, rng) * 0.5 ** o for o in range(oct_))

def norm(a, lo=0.5, hi=99.5):
    a0, a1 = np.percentile(a, [lo, hi]); return np.clip((a - a0) / (a1 - a0), 0, 1)

def textures():
    t = ROOT / "tex"; t.mkdir(exist_ok=True)
    rng = np.random.default_rng(20)
    n = 128
    pn = norm(fbm(perlin, n, 4, 4, 3, rng)); w = norm(fbm(worley, n, 4, 3, 3, rng))
    base = np.clip((pn - (w - 1)) / (1 - (w - 1)), 0, 1)        # Perlin dilated by Worley
    hi = norm(fbm(worley, n, 8, 3, 3, rng))
    vol = (np.stack([norm(base), hi], -1) * 255 + 0.5).astype(np.uint8)
    (t / "clouds.bin").write_bytes(vol.transpose(2, 1, 0, 3).tobytes())
    m = 256
    img = np.stack([norm(fbm(perlin, m, 4, 6, 2, rng)), norm(fbm(worley, m, 8, 4, 2, rng)),
                    rng.random((m, m)), norm(fbm(perlin, m, 8, 5, 2, rng))], -1)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(t / "noise.png", optimize=True)
    # smaller versions of the noise, 128 to 4 pixels, each with a border of one wrapped pixel: distant surfaces read these, see nz() in terrain.glsl
    lod = np.zeros((134, 196, 4), np.uint8)
    for k in range(1, 7):
        n = m >> k; a = np.pad(img.reshape(n, m // n, n, m // n, 4).mean((1, 3)), ((1, 1), (1, 1), (0, 0)), "wrap"); x, y = (0, 0) if k == 1 else (130, 128 - 2 * n + 2 * (k - 2))
        lod[y:y + n + 2, x:x + n + 2] = (a * 255 + 0.5).astype(np.uint8)
    Image.fromarray(lod, "RGBA").save(t / "noiselod.png", optimize=True)
    for f in ("clouds.bin", "noise.png", "noiselod.png"):
        (t / (f + ".mcmeta")).write_text(json.dumps({"texture": {"blur": True, "clamp": False}}) + "\n")

if __name__ == "__main__":
    stubs(); textures(); print("ok")
