"""Offline Iris-style pipeline: compiles every program of the pack and renders test scenes.

  python tools/preview/render.py --check                    compile all programs (strict mode)
  python tools/preview/render.py noon water_sunset ...      render scenes to build/preview/
"""
import argparse, ctypes as C, math, re, sys, time
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
from gl import gl, load, gen, check
import scene

ROOT = Path(__file__).resolve().parents[2]; SH = ROOT / "shaders"; OUT = ROOT / "build" / "preview"
FMT = {"RGBA16F": (0x881A, 0x1908, 0x1406), "RGBA16": (0x805B, 0x1908, 0x1406), "RGBA8": (0x8058, 0x1908, 0x1406), "RG32F": (0x8230, 0x8227, 0x1406),
       "R32F": (0x822E, 0x1903, 0x1406), "RG16F": (0x822F, 0x8227, 0x1406), "RGBA": (0x8058, 0x1908, 0x1406)}
STAGES = "NONE SKY SUNSET CUSTOM_SKY SUN MOON STARS VOID TERRAIN_SOLID TERRAIN_CUTOUT_MIPPED TERRAIN_CUTOUT ENTITIES BLOCK_ENTITIES DESTROY OUTLINE DEBUG HAND_SOLID TERRAIN_TRANSLUCENT TRIPWIRE PARTICLES CLOUDS RAIN_SNOW WORLD_BORDER HAND_TRANSLUCENT".split()
# what Iris 1.12.5 announces on Minecraft 26.4.1. -D OLD_IRIS=1 leaves out what older versions do not have. -D VULKAN=1 draws by the rules of that backend, see source()
# -D DH_LOST_DEPTH=1: Iris 1.12.5 gives the framebuffers of Distant Horizons the depth of the game whenever that is made anew, and only takes it back if the size changed too
# -D SR=1.7: the mod Super Resolution is in use at that ratio. STAND_IN takes the place of DLSS. It is given nothing but what superresolution.v3.json names, by the rules
# of the mod: the frame lies at the lower left, its content is moved by SRJitterOffset pixels, and the motion is the place on the screen one frame ago less the one now
def sr_macros(r): return ["SR_INSTALLED 1", "SR_ENABLE 1", "SR_DISABLE 0", "SR_SHOULD_APPLY_SCALE 1", "SR_SHOULD_APPLY_JITTER 1", "SR_ALGO_SUPPORTS_JITTER 1", f"SR_UPSCALE_RATIO {r}", f"SR_RENDER_SCALE_FACTOR {1 / r:.7f}"]
STAND_IN = """#version 430
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, binding = 0) uniform image2D target; layout(rgba16f, binding = 1) uniform image2D keep;
uniform sampler2D color, depth, motion, old; uniform vec2 size, jitter; uniform int first;
vec3 tm(vec3 c) { return c / (1.0 + max(c.r, max(c.g, c.b))); }
void main() {
    vec2 full = vec2(imageSize(target)), uv = (vec2(gl_GlobalInvocationID.xy) + 0.5) / full, at = uv * size + jitter; if (any(greaterThan(uv, vec2(1.0)))) return;
    ivec2 c = clamp(ivec2(at), ivec2(0), ivec2(size) - 1), n = c; vec4 s = vec4(0.0), w = vec4(0.0); vec3 lo = vec3(9.0), hi = vec3(0.0); float d = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        ivec2 q = clamp(c + ivec2(x, y), ivec2(0), ivec2(size) - 1); vec3 v = tm(texelFetch(color, q, 0).rgb); vec2 o = vec2(q) + 0.5 - at; float e = texelFetch(depth, q, 0).r;
        s += vec4(v, 1.0) * exp(-dot(o, o) * 2.3 * pow(full.x / size.x, 2.0)); w += vec4(v, 1.0) * exp(-dot(o, o) * 2.3); lo = min(lo, v); hi = max(hi, v); if (e < d) { d = e; n = q; }
    }
    vec2 p = uv + texelFetch(motion, n, 0).rg; vec4 h = textureLod(old, p, 0.0);
    if (first == 1 || any(lessThan(p, vec2(0.0))) || any(greaterThan(p, vec2(1.0)))) h = vec4(w.rgb / w.a, 0.5);
    h.rgb = clamp(h.rgb, lo, hi); float k = min(s.a, 1.0), a = min(h.a + k, 14.0); vec3 r = mix(h.rgb, s.rgb / max(s.a, 1e-5), k / max(a, 1e-3));
    imageStore(keep, ivec2(gl_GlobalInvocationID.xy), vec4(r, a)); imageStore(target, ivec2(gl_GlobalInvocationID.xy), vec4(r / max(1.0 - max(r.r, max(r.g, r.b)), 1e-4), 1.0));
}"""
def halton(i, b):
    f, r = 1, 0
    while i: f /= b; r += f * (i % b); i //= b
    return r
MACROS = ["MC_VERSION 260401", "IRIS_VERSION 11205", "MC_GL_VERSION 460", "MC_GLSL_VERSION 460", "IS_IRIS", "MC_HAND_DEPTH 0.125", "IRIS_FEATURE_REVERSED_CULLING", "IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE"] \
    + [f"MC_RENDER_STAGE_{s} {k}" for k, s in enumerate(STAGES)] \
    + [f"DH_BLOCK_{s} {k}" for k, s in enumerate("UNKNOWN LEAVES STONE WOOD METAL DIRT LAVA DEEPSLATE SNOW SAND TERRACOTTA NETHER_STONE WATER GRASS AIR ILLUMINATED".split())]
NEW = ["IRIS_PARTICLE_PROPERTIES_SUPPORT", "DISTANT_HORIZONS_TEXTURES"]
DH_SPRITE = ["in vec3 iris_vBlockPos;", "bool dh_hasTexture() { return true; }", "vec4 dh_sampleTexture() { vec3 q = floor(fract(iris_vBlockPos + 1e-3) * 16.0); return vec4(vec3(0.35 + 0.3 * fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453)), 1.0); }"]         # stands in for the sprites of Distant Horizons
ATTR = {"mc_Entity": 11, "mc_midTexCoord": 12, "at_tangent": 13, "at_midBlock": 14}

def source(path, opts, strict=True):
    files = []
    def inc(p):
        o = []
        if p not in files: files.append(p)
        for n, l in enumerate(p.read_text(encoding="utf8").splitlines(), 1):
            m = re.match(r'\s*#include\s+"(.+)"', l)
            if m:
                if not l.rstrip().endswith('"'): raise SystemExit(f"{p.name}:{n}: Iris takes everything after #include for the name of the file")
                q = SH / m[1].lstrip("/")
                if q not in files: files.append(q)
                o += [f"#line 1 {files.index(q)}", *inc(q), f"#line {n+1} {files.index(p)}"]; continue
            m = re.match(r"\s*(//)?\s*#define\s+(\w+)(\s+\S+)?(\s*//.*)?$", l)
            if m and m[2] in opts and p.name == "settings.glsl":
                v = opts[m[2]]; l = (f"#define {m[2]}" if v else "") if isinstance(v, bool) else f"#define {m[2]} {v}"
            m = re.match(r"(\s*const \w+ (\w+)\s*=\s*)([^;]+);", l)
            if m and m[2] in opts: l = f"{m[1]}{opts[m[2]]};"
            o.append(l)
        return o
    L = inc(path); head = L[0]; dh = path.name.startswith("dh_"); new = [] if opts.get("OLD_IRIS") else NEW[:1 + dh]
    if dh and new and path.suffix == ".vsh": L = [l.replace("void main() {", "out vec3 iris_vBlockPos; void main() { iris_vBlockPos = gl_Vertex.xyz;") for l in L]
    if opts.get("VULKAN") and path.suffix == ".gsh":          # what is not written again before the next vertex is lost there. OpenGL drivers tend to keep it
        T = "\n".join(L); outs = re.findall(r"^\s*(?:flat )?out (\w+) (\w+);", T, re.M); L = T.replace("EmitVertex();", "{ EmitVertex(); " + " ".join(f"{n} = {t}(77);" for t, n in outs) + " }").split("\n")
    return "\n".join([head] + (["#pragma optionNV(strict on)"] if strict else []) + [f"#define {m}" for m in MACROS + new + (["DISTANT_HORIZONS"] if opts.get("DISTANT_HORIZONS") else []) + (sr_macros(float(opts["SR"])) if opts.get("SR") else [])]
        + (["in vec4 mc_Entity;", "int dhMaterialId = int(mc_Entity.x + 0.5);"] if dh and path.suffix == ".vsh" else []) + (DH_SPRITE if dh and new and path.suffix == ".fsh" else []) + ["#line 2 0"] + L[1:]) + "\n", files

def switched(n, opts):
    return bool(opts[n]) if n in opts else re.search(rf"^#define {n}\b", (SH / "lib" / "settings.glsl").read_text(encoding="utf8"), re.M) is not None
def enabled(name, dim, opts):
    """Whether shaders.properties leaves a program of the geometry switched on"""
    m = re.search(rf"^program\.{dim}/{name}\.enabled = (.+)$", (SH / "shaders.properties").read_text(encoding="utf8"), re.M)
    if not m or not name.startswith("gbuffers"): return True
    return eval(re.sub(r"\w+", lambda k: str(switched(k[0], opts)), m[1]).replace("&&", " and ").replace("||", " or ").replace("!", " not "))

def programs(dim, opts):
    """Names of all programs. "name.csh" is a compute program that runs before the pass of that name"""
    s = {p.stem for p in (SH / dim).iterdir() if (opts.get("DISTANT_HORIZONS") or not p.stem.startswith("dh_")) and enabled(p.stem, dim, opts)}; return sorted(s | {n + ".csh" for n in s if (SH / dim / f"{n}.csh").exists() and (SH / dim / f"{n}.fsh").exists()})

def work_groups(src):
    """The size Iris reads from the source. Where it is given several times, the axis or the option in use picks one"""
    ax = re.search(r"^#define (?:AXIS|TILE_STEP) (\d)", src, re.M); w = re.findall(r"const ivec3 workGroups = ivec3\((\d+), (\d+), (\d+)\)", src)
    if w: return tuple(map(int, w[int(ax[1]) if ax else 0]))
    w = re.findall(r"const vec2 workGroupsRender = vec2\(([\d.]+), ([\d.]+)\)", src); return tuple(map(float, w[0 if re.search(r"^#define FAST_REFLECTIONS", src, re.M) else -1]))

class Program:
    def __init__(s, name, dim, opts, strict):
        s.name = name; s.id = gl.CreateProgram(); s.src = {}
        for ext, t in (("vsh", 0x8B31), ("tcs", 0x8E88), ("tes", 0x8E87), ("gsh", 0x8DD9), ("fsh", 0x8B30), ("csh", 0x91B9)):
            p = SH / dim / f"{name}.{ext}" if not name.endswith(".csh") else SH / dim / name
            if not p.exists() or (ext == "csh") != (name.endswith(".csh") or name.startswith("shadowcomp")): continue
            src, files = source(p, opts, strict); s.src[ext] = src
            sh = gl.CreateShader(t); b = C.c_char_p(src.encode()); gl.ShaderSource(sh, 1, C.byref(b), None); gl.CompileShader(sh)
            ok = C.c_int(); gl.GetShaderiv(sh, 0x8B81, C.byref(ok)); log = C.create_string_buffer(8000); gl.GetShaderInfoLog(sh, 8000, None, log)
            if not ok.value or (log.value and b"warning" in log.value):
                txt = re.sub(r"^(\d+)\(", lambda m: files[int(m[1])].name + "(" if int(m[1]) < len(files) else m[0], log.value.decode(errors="replace"), flags=re.M)
                print(f"[{'FAIL' if not ok.value else 'warn'}] {dim}/{name}.{ext}\n{txt}"[:2600])
            s.ok = bool(ok.value); gl.AttachShader(s.id, sh)
            if not ok.value: raise SystemExit(1)
        for a, l in ATTR.items(): gl.BindAttribLocation(s.id, l, a.encode())
        gl.LinkProgram(s.id); ok = C.c_int(); gl.GetProgramiv(s.id, 0x8B82, C.byref(ok))
        log = C.create_string_buffer(8000); gl.GetProgramInfoLog(s.id, 8000, None, log)
        if not ok.value or log.value.strip(): print(f"[link {'ok' if ok.value else 'FAIL'}] {dim}/{name}: {log.value.decode()[:1500]}")
        if not ok.value: raise SystemExit(1)
        s.uni = {}; n = C.c_int(); gl.GetProgramiv(s.id, 0x8B86, C.byref(n))
        for k in range(n.value):
            b = C.create_string_buffer(128); sz, ty = C.c_int(), C.c_uint(); gl.GetActiveUniform(s.id, k, 128, None, C.byref(sz), C.byref(ty), b)
            if not b.value.startswith(b"gl_"): s.uni[b.value.decode()] = (gl.GetUniformLocation(s.id, b.value), ty.value)
        if "csh" in s.src: s.groups = work_groups(s.src["csh"])
        f = s.src.get("fsh", ""); m = re.findall(r"RENDERTARGETS:\s*([\d,]+)", f); s.targets = [int(x) for x in m[-1 if name == "composite1" and opts.get("SR") else 0].split(",")] if m else [0]
        s.mips = re.findall(r"const bool (colortex\d+)MipmapEnabled = true", "".join(s.src.values())) if name in ("composite", "composite4") else []

def rotx(a): c, s = math.cos(a), math.sin(a); return np.array([[1,0,0,0],[0,c,-s,0],[0,s,c,0],[0,0,0,1]], float)
def roty(a): c, s = math.cos(a), math.sin(a); return np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1]], float)
def rotz(a): c, s = math.cos(a), math.sin(a); return np.array([[c,-s,0,0],[s,c,0,0],[0,0,1,0],[0,0,0,1]], float)

class Renderer:
    def __init__(s, w, h, dim, opts, strict=True):
        s.w, s.h, s.dim, s.opts = w, h, dim, opts
        names = programs(dim, opts); s.p = {n: Program(n, dim, opts, strict) for n in names}
        consts = source(SH / dim / "final.fsh", opts)[0]
        g = lambda n, d: (re.search(rf"const \w+\s+{n}\s*=\s*([^;]+);", re.sub(r"#if defined DIM_END\n.*?\n#else" if dim != "world1" else r"\x00", "", consts, flags=re.S)) or [0, d])[1]
        s.smres = int(g("shadowMapResolution", "1024")); s.sdist = float(g("shadowDistance", "160")); s.spr = float(g("sunPathRotation", "0"))
        s.sinter = float(g("shadowIntervalSize", "2"))
        s.sizes = {}; props = (SH / "shaders.properties").read_text()
        for n, a, b in re.findall(r"size\.buffer\.colortex(\d+)\s*=\s*(\S+) (\S+)", props):
            s.sizes[int(n)] = (int(a), int(b)) if "." not in a else (int(w * float(a)), int(h * float(b)))
        s.fmt = {k: g(f"colortex{k}Format", "RGBA") for k in range(16)}
        s.clear = {k: not re.search(rf"const bool colortex{k}Clear\s*=\s*false", consts) for k in range(16)}
        s.ct = {k: [s.tex2d(*s.sizes.get(k, (w, h)), *FMT[s.fmt[k]]) for _ in (0, 1)] for k in range(16)}; s.cur = {k: 0 for k in range(16)}
        s.depth = [s.tex2d(w, h, 0x8CAC, 0x1902, 0x1406, near=True) for _ in range(2)]
        s.dhdepth = [s.tex2d(w, h, 0x8CAC, 0x1902, 0x1406, near=True) for _ in range(2)]
        s.sdepth = [s.tex2d(s.smres, s.smres, 0x8CAC, 0x1902, 0x1406, near=True) for _ in range(2)]
        s.scol = s.tex2d(s.smres, s.smres, *FMT["RGBA8"])
        s.glass = s.tex2d(2048, 2048, 0x8236, 0x8D94, 0x1405, near=True)
        a = scene.atlas(PACK_DIR); s.atlas = s.tex2d(256, 256, 0x8058, 0x1908, 0x1401, a, near=True, repeat=True, mips=4); s.chips = s.tex2d(1024, 1024, 0x8058, 0x1908, 0x1401, np.ascontiguousarray(np.asarray(a).reshape(256, 256, 4).repeat(4, 0).repeat(4, 1)), near=True)         # as large as the real one: the shader tells the atlas of the blocks by its size
        s.noise = s.tex2d(256, 256, 0x8058, 0x1908, 0x1401, np.array(Image.open(SH / "tex/noise.png")), repeat=True)
        s.nlod = s.tex2d(196, 134, 0x8058, 0x1908, 0x1401, np.array(Image.open(SH / "tex/noiselod.png")))
        s.cloud = s.tex3d(128, 128, 128, 0x822B, 0x8227, 0x1401, (SH / "tex/clouds.bin").read_bytes(), True)
        s.vox = s.tex3d(128, 200, 128, 0x8232, 0x8D94, 0x1401, None, False, True)
        s.near = s.tex3d(64, 64, 64, 0x8232, 0x8D94, 0x1401, None, False, True)
        s.sprites = [s.tex3d(128, 128, 128, 0x805B, 0x1908, 0x1406, None, False, True) for _ in (0, 1)]
        s.fl = [s.tex3d(128, 200, 128, 0x881A, 0x1908, 0x1406, None, False) for _ in (0, 1)]
        s.wave = s.tex2d(512, 256, 0x881A, 0x1908, 0x1406); s.stir = s.tex2d(256, 256, 0x8236, 0x8D94, 0x1405, near=True); s.lamps = s.tex2d(128, 33, 0x8236, 0x8D94, 0x1405, near=True); s.prints = s.tex2d(512, 512, 0x881A, 0x1908, 0x1406); s.burst = s.tex2d(512, 1600, 0x8235, 0x8D94, 0x1404, near=True); s.bmid = s.tex2d(64, 16, 0x8814, 0x1908, 0x1406, near=True); s.fire = s.tex2d(w, h * 3, 0x8236, 0x8D94, 0x1405, near=True); s.tiles = s.tex2d(768, 512, 0x881A, 0x1908, 0x1406)
        for t in s.fl + s.sprites: gl.ClearTexImage(t, 0, 0x1908, 0x1406, None)
        s.trace = s.tex2d(w, h, 0x881A, 0x1908, 0x1406)
        s.nrm = s.tex2d(1, 1, 0x8058, 0x1908, 0x1401, np.array([[[128, 128, 255, 255]]], np.uint8)); s.spec = s.tex2d(1, 1, 0x8058, 0x1908, 0x1401, np.zeros((1, 1, 4), np.uint8))
        s.ratio = float(opts.get("SR") or 0)
        if s.ratio:
            s.keep = [s.tex2d(w, h, 0x881A, 0x1908, 0x1406) for _ in (0, 1)]; s.up = s.tex2d(w, h, 0x881A, 0x1908, 0x1406); s.mod = gl.CreateProgram(); sh = gl.CreateShader(0x91B9); b = C.c_char_p(STAND_IN.encode()); gl.ShaderSource(sh, 1, C.byref(b), None); gl.CompileShader(sh); gl.AttachShader(s.mod, sh); gl.LinkProgram(s.mod)
            ok = C.c_int(); gl.GetProgramiv(s.mod, 0x8B82, C.byref(ok)); log = C.create_string_buffer(2000); gl.GetShaderInfoLog(sh, 2000, None, log); assert ok.value, log.value.decode()
        s.fbo = gen(gl.GenFramebuffers); s.zero()
        q = np.array([[0,0,0, 0,0],[1,0,0, 1,0],[1,1,0, 1,1],[0,1,0, 0,1]], np.float32); s.quad = s.vbo(q); s.frame = 0; s.only = 0; s.times = {}; check("init")
    def zero(s):
        for k in s.ct:
            for t in s.ct[k]: gl.ClearTexImage(t, 0, 0x1908, 0x1406, None)
    def tex2d(s, w, h, internal, fmt, ty, data=None, near=False, repeat=False, mips=0):
        t = gen(gl.GenTextures); gl.BindTexture(0xDE1, t); gl.PixelStorei(0xCF5, 1)
        buf = np.ascontiguousarray(data).tobytes() if data is not None else None
        gl.TexImage2D(0xDE1, 0, internal, w, h, 0, fmt, ty, buf); f = 0x2600 if near else 0x2601
        gl.TexParameteri(0xDE1, 0x2801, 0x2702 if mips else f); gl.TexParameteri(0xDE1, 0x2800, f)
        for p in (0x2802, 0x2803): gl.TexParameteri(0xDE1, p, 0x2901 if repeat else 0x812F)
        if mips: gl.TexParameteri(0xDE1, 0x813D, mips); gl.GenerateMipmap(0xDE1)
        return t
    def tex3d(s, w, h, d, internal, fmt, ty, data, repeat, near=False):
        t = gen(gl.GenTextures); gl.BindTexture(0x806F, t); gl.PixelStorei(0xCF5, 1); gl.TexImage3D(0x806F, 0, internal, w, h, d, 0, fmt, ty, data)
        for p in (0x2801, 0x2800): gl.TexParameteri(0x806F, p, 0x2600 if near else 0x2601)
        for p in (0x2802, 0x2803, 0x8072): gl.TexParameteri(0x806F, p, 0x2901 if repeat else 0x812F)
        return t
    def vbo(s, a, target=0x8892):
        b = gen(gl.GenBuffers); gl.BindBuffer(target, b); raw = np.ascontiguousarray(a).tobytes(); gl.BufferData(target, len(raw), raw, 0x88E4); return b
    def set_world(s, w, sky):
        s.mesh = {}; scene.SWAP = dict(tallgrass=189, tall_lo=190, tall_up=191) if switched("MEADOW", s.opts) else {}          # as in block.properties
        m = scene.mesh(w, sky); bid = m["solid"][:, 0, 14]; cut = np.isin(bid, scene.CUTOUT) & ~(np.isin(bid, scene.OPAQUE) & (np.abs(m["solid"][:, 0, 3:6]).max(1) > .99)); m["cutout"] = m["solid"][cut]; s.faces = m["solid"]; m["solid"] = m["solid"][~cut]
        for k, q in m.items():
            n = len(q); i = (np.arange(n, dtype=np.uint32)[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3], np.uint32)).ravel()
            s.mesh[k] = [q, s.vbo(q), s.vbo(i, 0x8893), n * 6]
    def set_lods(s, w):
        for k, q in scene.lods(w).items():
            n = len(q); i = (np.arange(n, dtype=np.uint32)[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3], np.uint32)).ravel(); s.mesh[k] = [q, s.vbo(q), s.vbo(i, 0x8893), n * 6]
    # -- binding -----------------------------------------------------------
    def sort_translucent(s):
        """Like the game: back to front, faces that look away are dropped (water has both sides)"""
        m = s.mesh.get("translucent")
        if m is None or not len(m[0]) or getattr(s, "sorted_for", None) == tuple(s.cam): return
        s.sorted_for = tuple(s.cam); q = m[0]; d = q[..., :3].mean(1) - s.cam; keep = ((d * q[:, 0, 3:6]).sum(-1) < 0) | (q[:, 0, 14] == 10)
        o = np.flatnonzero(keep); o = o[np.argsort(-(d[o] ** 2).sum(-1), kind="stable")].astype(np.uint32); i = (o[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3], np.uint32)).ravel()
        s.viewsorted = [q, m[1], s.vbo(i, 0x8893), len(i)]
    def samplers(s):
        d = {f"colortex{k}": (0xDE1, s.ct[k][s.cur[k]]) for k in s.ct}
        d.update(dhDepthTex0=(0xDE1, s.dhdepth[0]), dhDepthTex1=(0xDE1, s.dhdepth[1]), depthtex0=(0xDE1, s.depth[0]), depthtex1=(0xDE1, s.depth[1]), depthtex2=(0xDE1, s.depth[1]), shadowtex0=(0xDE1, s.sdepth[0]), shadowtex1=(0xDE1, s.sdepth[1]),
                 shadowcolor0=(0xDE1, s.scol), gtexture=(0xDE1, s.atlas), normals=(0xDE1, s.nrm), specular=(0xDE1, s.spec), noisetex=(0xDE1, s.noise), cloudNoise=(0x806F, s.cloud), noiseLod=(0xDE1, s.nlod),
                 voxelSampler=(0x806F, s.vox), atlasTex=(0xDE1, s.atlas), nearSampler=(0x806F, s.near), lampSampler=(0xDE1, s.lamps), traceSampler=(0xDE1, s.trace), spriteTop=(0x806F, s.sprites[0]), spriteSide=(0x806F, s.sprites[1]), glassSampler=(0xDE1, s.glass), waveSampler=(0xDE1, s.wave), printSampler=(0xDE1, s.prints), burstSampler=(0xDE1, s.bmid), tileSampler=(0xDE1, s.tiles), floodSamplerA=(0x806F, s.fl[0]), floodSamplerB=(0x806F, s.fl[1]))
        return d
    def use(s, p, extra=None):
        s.patches = "tes" in p.src; gl.UseProgram(p.id); sm = s.samplers(); unit = iu = 0
        for n, (loc, ty) in p.uni.items():
            if n in sm:
                gl.ActiveTexture(0x84C0 + unit); gl.BindTexture(*sm[n]); gl.Uniform1i(loc, unit); unit += 1; continue
            im = ("voxelImg", "floodImgA", "floodImgB", "topImg", "sideImg", "nearImg", "glassImg", "waveImg", "stirImg", "printImg", "burstImg", "burstMidImg", "traceImg", "fireImg", "tileImg", "lampImg")
            if n in im:
                k = im.index(n); t = (s.vox, *s.fl, *s.sprites, s.near, s.glass, s.wave, s.stir, s.prints, s.burst, s.bmid, s.trace, s.fire, s.tiles, s.lamps)[k]; gl.BindImageTexture(iu, t, 0, 1, 0, 0x88BA, (0x8232, 0x881A, 0x881A, 0x805B, 0x805B, 0x8232, 0x8236, 0x881A, 0x8236, 0x881A, 0x8235, 0x8814, 0x881A, 0x8236, 0x881A, 0x8236)[k]); gl.Uniform1i(loc, iu); iu += 1; continue
            v = (extra or {}).get(n, s.u.get(n))
            if v is None: print("unset uniform", p.name, n); s.u[n] = 0 if ty in (0x1404, 0x1406) else (0,) * 4; continue
            if ty == 0x8B5C: gl.UniformMatrix4fv(loc, 1, 0, np.asarray(v, np.float32).T.tobytes())
            elif ty in (0x1404, 0x8B56): gl.Uniform1i(loc, int(v))
            elif ty == 0x1406: gl.Uniform1f(loc, v)
            elif ty == 0x8B50: gl.Uniform2f(loc, *v)
            elif ty == 0x8B51: gl.Uniform3f(loc, *v)
            elif ty == 0x8B52: gl.Uniform4f(loc, *v)
            elif ty == 0x8B53: gl.Uniform2i(loc, *v)
            else: raise RuntimeError(f"{n} type {ty:x}")
        gl.ActiveTexture(0x84C0)
    def target(s, cols, depth=None, size=None):
        gl.BindFramebuffer(0x8D40, s.fbo)
        for k in range(5): gl.FramebufferTexture2D(0x8D40, 0x8CE0 + k, 0xDE1, cols[k] if k < len(cols) else 0, 0)
        gl.FramebufferTexture2D(0x8D40, 0x8D00, 0xDE1, depth or 0, 0)
        gl.DrawBuffers(len(cols), (C.c_uint * len(cols))(*[0x8CE0 + k for k in range(len(cols))])); gl.Viewport(0, 0, *size)
        st = gl.CheckFramebufferStatus(0x8D40)
        if st != 0x8CD5: raise RuntimeError(f"fbo {st:x}")
    def mat(s, mode, m): gl.MatrixMode(mode); gl.LoadMatrixf(np.asarray(m, np.float32).T.tobytes())
    def full(s, name):
        p = s.p[name]
        if name + ".csh" in s.p:
            c = s.p[name + ".csh"]; q = s.begin(c.name); s.use(c); gl.DispatchCompute(*c.groups) if len(c.groups) == 3 else gl.DispatchCompute(math.ceil(s.w * c.groups[0] / 8), math.ceil(s.h * c.groups[1] / 8), 1); gl.MemoryBarrier(0xFFFFFFFF); s.end(q); check(c.name)
        for m in p.mips:
            k = int(m[8:]); gl.BindTexture(0xDE1, s.ct[k][s.cur[k]]); gl.GenerateMipmap(0xDE1); gl.TexParameteri(0xDE1, 0x2801, 0x2703)
        s.use(p); final = name == "final"
        if final: s.target([s.out], None, (s.w, s.h))
        else: s.target([s.ct[k][1 - s.cur[k]] for k in p.targets], None, s.sizes.get(p.targets[0], (s.w, s.h)))
        s.mat(0x1701, [[2,0,0,-1],[0,2,0,-1],[0,0,-1,0],[0,0,0,1]]); s.mat(0x1700, np.eye(4)); gl.ActiveTexture(0x84C0); s.mat(0x1702, np.eye(4))
        gl.Disable(0xB71); gl.Disable(0xB44); gl.Disable(0xBE2); gl.BindBuffer(0x8892, s.quad); gl.EnableClientState(0x8074); gl.VertexPointer(3, 0x1406, 20, None)
        gl.ClientActiveTexture(0x84C0); gl.EnableClientState(0x8078); gl.TexCoordPointer(2, 0x1406, 20, C.c_void_p(12)); q = s.begin(name); gl.DrawArrays(7, 0, 4); s.end(q); check(name)
        if not final:
            for k in p.targets: s.cur[k] ^= 1
        if final:            # like Iris: the levels stay in use up to the end of the frame
            for k in s.ct:
                for x in s.ct[k]: gl.BindTexture(0xDE1, x); gl.TexParameteri(0xDE1, 0x2801, 0x2601)
    def geom(s, layer, proj, mv, stage):
        q, vb, ib, n = s.viewsorted if layer == "translucent" and stage else s.mesh[layer]
        if not n: return
        s.mat(0x1701, proj); s.mat(0x1700, mv @ np.block([[np.eye(3), -s.cam[:, None]], [np.zeros((1, 3)), np.ones((1, 1))]]))
        gl.ActiveTexture(0x84C1); s.mat(0x1702, np.array([[1/256,0,0,1/32],[0,1/256,0,1/32],[0,0,1,0],[0,0,0,1.]])); gl.ActiveTexture(0x84C0); s.mat(0x1702, np.eye(4))
        gl.BindBuffer(0x8892, vb); gl.BindBuffer(0x8893, ib); st = 120; o = lambda k: C.c_void_p(k * 4)
        gl.EnableClientState(0x8074); gl.VertexPointer(3, 0x1406, st, o(0)); gl.EnableClientState(0x8075); gl.NormalPointer(0x1406, st, o(3)); gl.EnableClientState(0x8076); gl.ColorPointer(4, 0x1406, st, o(6))
        gl.ClientActiveTexture(0x84C0); gl.EnableClientState(0x8078); gl.TexCoordPointer(2, 0x1406, st, o(10)); gl.ClientActiveTexture(0x84C1); gl.EnableClientState(0x8078); gl.TexCoordPointer(2, 0x1406, st, o(12))
        for l, (k, c) in {11: (14, 4), 12: (18, 4), 13: (22, 4), 14: (26, 4)}.items(): gl.EnableVertexAttribArray(l); gl.VertexAttribPointer(l, c, 0x1406, 0, st, o(k))
        gl.DrawElements(14 if s.patches else 4, n, 0x1405, None)          # patches of three corners for programs that tessellate
        for l in (11, 12, 13, 14): pass
        gl.ClientActiveTexture(0x84C1); gl.DisableClientState(0x8078); gl.ClientActiveTexture(0x84C0); gl.DisableClientState(0x8075); gl.DisableClientState(0x8076); check("geom " + layer)
    def particles(s, cam, mv, kind, clock):
        """Camera facing sprites: a firework that has just burst, the smoke of a campfire, the chips of a broken block. The game sorts them into opaque and see-through ones"""
        rng = np.random.default_rng(4); q = []; late = []; chips = []; rockets = []; rt, up = mv[0, :3], mv[1, :3]
        def one(p, size, tile, col, light, to=None):
            ty, tx = divmod(scene.T[tile], 16); a = np.zeros((4, 30), np.float32)
            for k, (x, y) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))): a[k, :3] = p + (rt * x + up * y) * size; a[k, 10:12] = (tx + .5 + x * .5) / 16, (ty + .5 - y * .5) / 16
            a[:, 3:6] = 0, 1, 0; a[:, 6:10] = col; a[:, 12:14] = light; a[:, 14] = 1 if tile == "spark" else -1; (to if to is not None else late if tile == "spark" else q).append(a)          # the id of particle.properties
        if "smoke" in kind:
            for k in range(26): f = k / 26; one(np.array((12.5, 22.9 + f * 5, 38.5)) + rng.normal(0, .08 + f * .25, 3), .28 + .25 * f, "smoke", (1, 1, 1, .9 * (1 - f) ** .5), (60, 240), late)
            for k in range(9): one(np.array((12.5, 22.6 + .16 * k, 38.5)) + rng.normal(0, .35, 3), .05 + .02 * k % .11, "lava", (1, 1, 1, 1), (240, 240))          # embers that pop out of the fire
        if "chips" in kind:
            for i, tile in enumerate(("red_glass", "blue_glass", "slime", "ice", "honey")):
                for k in range(26): one(np.array(CHIPS) + (i * 1.5 - 3, 0, 0) + rng.uniform(-.55, .55, 3), rng.uniform(.04, .09), tile, (.8, .8, .8, 1), (20, 240), chips)
        if "motes" in kind:            # what the game lets float in water
            for k in range(60): one(cam + mv[:3, :3].T @ np.array((rng.uniform(-1.6, 1.6), rng.uniform(-1, 1), -rng.uniform(.8, 4))), rng.uniform(.02, .08), "smoke", (.4, .4, .7, 1), (0, 200))
        if "flames" in kind:          # what burning blocks give off: grey, opaque, and as bright as a spark
            for k in range(60): g = rng.uniform(.1, .3); one(np.array((12.5, 22.4, 38.5)) + (rng.uniform(-1.5, 1.5), rng.uniform(0, 1.6), rng.uniform(-1.5, 1.5)), .12, "smoke", (g, g, g, 1), (240, 240))
        if "show" in kind:          # where, then every star of the rocket: shape, colours, colours it fades to, trail, twinkle. They go off two ticks apart
            fly = getattr(s, "fly", 0); now = max(clock - 40.05 - fly / 20, 0) * 20; way = lambda n: (1 - .91 ** n) / .09; drop = lambda n: np.array((0, .004 / .09 * (n - way(n)), 0))
            for r, (c, stars) in enumerate(SHOW[kind[kind.index("show"):]]):
                c = np.array(c, float); rr = np.random.default_rng(r + 90)
                if fly:          # its way up: 0.05 blocks in the first tick, 0.04 more with every other. A spark per tick
                    rise = lambda n: .05 * n + .02 * n * n; tk = (clock - 40.05) * 20 - rr.integers(0, 4) * (r > 0); foot = c - (0, rise(fly), 0)
                    for k in range(int(min(tk, fly)) + 1 if tk >= 0 else 0):
                        n = int(tk) - k
                        if n < 48 + k % 12: one(foot + (0, rise(k), 0) + (rr.normal(0, .05, 3) - (0, (.05 + .04 * k) * .5, 0)) * way(n) - drop(n), .085, "spark", (1, 1, 1, .99 if n < 26 else 1 - (n - 26) / 54), (240, 240))
                    if 0 <= tk < fly: one(foot + (0, rise(math.floor(tk)) + (rise(math.floor(tk) + 1) - rise(math.floor(tk))) * (tk % 1) + .12, 0), .12, "spark", (1, .5, .4, 1), (200, 240), rockets)
                else:
                  for k in range(24): one(c - (0, 1 + k * .9, 0) + rr.normal(0, .1, 3), .085, "spark", (1, 1, 1, .99 if k < 8 else 1 - k / 30), (240, 240))          # the tail of its way up
                for i, (sort, col, fade, trail, tw) in enumerate(stars):
                    rr = np.random.default_rng(r * 20 + i); tk = int(now - 2 * i)
                    if now < 2 * i or clock < 40.05 + fly / 20: continue
                    if sort in ("small", "large"):
                        m, v = (2, .25) if sort == "small" else (4, .5); g = [np.array(o) for o in np.ndindex(2*m+1, 2*m+1, 2*m+1)]; g = [o - m for o in g if max(abs(o - m)) == m]; vs = [o / np.linalg.norm(o) * v + rr.normal(0, .05, 3) for o in g]
                    elif sort == "burst": b = rr.normal(0, .05, 2); vs = [np.array((rr.normal(0, .15) + b[0], rr.random() * .5, rr.normal(0, .15) + b[1])) for _ in range(70)]
                    else:
                        sh = [(0, 1), (.3455, .309), (.9511, .309), (.3795918367, -.1265306122), (.6122448979, -.8040816326), (0, -.3591836734)] if sort == "star" else [(0, .2), (.2, .2), (.2, .6), (.6, .6), (.6, .2), (.2, .2), (.2, 0), (.4, 0), (.4, -.6), (.2, -.6), (.2, -.4), (0, -.4)]
                        vs = [np.array((sh[0][0], sh[0][1], 0)) * .5]; f = .3 if sort == "star" else -.1
                        for t in range(3):
                            an = f + t * math.pi * (.34 if sort == "star" else .034)
                            for (a, b), (e, g) in zip(sh, sh[1:]):
                                for q8 in (.25, .5, .75, 1.):
                                    x, y = (a + (e - a) * q8) * .5, (b + (g - b) * q8) * .5; vs += [np.array((x * math.cos(an) * s0, y, x * math.sin(an) * s0)) for s0 in (-1, 1)]
                    rgb = lambda h: np.array((h >> 16, h >> 8 & 255, h & 255)) / 255.
                    def spark(p, life, age, c0, c1):
                        if age > life or tw and age >= life // 3 and (age + life) // 3 % 2: return
                        old = max(age - life // 2, 0); cc = c0 if c1 is None else c1 + (c0 - c1) * .8 ** old; one(p, .085, "spark", (*cc, 1 - old / life if old else .99), (240, 240))
                    for v in vs:
                        life = 48 + int(rr.integers(0, 12)); c0 = rgb(int(col[rr.integers(len(col))])); c1 = rgb(int(fade[rr.integers(len(fade))])) if fade else None; at = lambda n: c + v * way(n) - drop(n); spark(at(tk), life, tk, c0, c1)
                        if trail:
                            for bt in range(2 - life % 2, min(tk, life // 2 - 1) + 1, 2): l2 = 48 + (bt * 7 + life) % 12; spark(at(bt) - drop(tk - bt), l2, l2 // 2 + tk - bt, c0, c1)
        if "firework" in kind:
            bt = 1 - math.exp(-4.2 * max(clock - 40.1, 0))
            for k in range(24): one(np.array((37, 24 + k * .8, 30)) + rng.normal(0, .12, 3), .085, "spark", (1, 1, 1, 1 - k / 40), (240, 240))          # the tail of a rising rocket
            for c, r, col in (((31, 47, 18), 7.5, (1., .25, .15)), ((20, 41, 14), 5.5, (.35, .6, 1.)), ((43, 40, 12), 6., (.5, 1., .35))):
                for k in range(170):
                    d = rng.normal(0, 1, 3); d /= np.linalg.norm(d); age = rng.random() * .5 if c[0] == 31 else .5 + rng.random() * .5
                    one(np.array(c) + d * r * bt * rng.uniform(.86, 1.) - (0, r * .16 * bt ** 3, 0), .085, "spark", (*(np.array(col) * rng.uniform(.8, 1.)), 1. if age < .5 else 2 - 2 * age), (240, 240))
        for n, x in (("parts", q), ("late", late), ("chips", chips), ("rockets", rockets)): s.dyn(n, np.array(x, np.float32).reshape(-1, 4, 30))
    def see_through(s, cfg, cam, pr, mv, water):
        """What the game sorts as translucent. Since 26.4.1 it comes after the deferred passes: entities and cracks before the water, particles after it. -D OLD_IRIS=1: everything before them.
        Shaders without programs for these get the ones Iris falls back to"""
        P = lambda a, b: s.p.get("gbuffers_" + a) or s.p["gbuffers_" + b]; at = lambda p: s.target([s.ct[k][s.cur[k]] for k in p.targets], s.depth[0], (s.w, s.h)); gl.Enable(0xB71); gl.Disable(0xB44); gl.Disable(0xBE2)
        if water and cfg.get("parts"):
            p = P("particles_translucent", "textured_lit"); at(p); s.use(p); s.geom("late", pr, mv, 0); a, s.atlas = s.atlas, s.chips; s.use(p); s.geom("chips", pr, mv, 0); s.atlas = a
        if not water and cfg.get("ghost"): p = P("entities_translucent", "entities"); at(p); s.gear(cfg, pr, mv, p)
        if not water and cfg.get("crack"):
            q = scene.box(np.array(cfg["crack"]) - .001, 1.002, "tallgrass"); s.dyn("crack", q); p = P("damagedblock", "terrain"); at(p); s.use(p); s.geom("crack", pr, mv, 0)
        gl.Enable(0xB44)
    def rain(s, cam, clock):
        """Vanilla-like weather quads around the camera, blue splash sprites and block fragments on the ground"""
        rng = np.random.default_rng(int(clock * 2)); fix = np.random.default_rng(7); q = []; sp = []
        for x in range(-7, 8):
            for z in range(-7, 8):
                r = math.hypot(x, z)
                if r < .5 or r > 7: continue
                c = np.floor(cam) + (x + .5, 0, z + .5); t = np.array((-z, 0, x)) / r * .5; o = fix.random() - clock * 2.5; a = np.zeros((4, 30), np.float32)
                for k, (sg, y) in enumerate(((-1, 6), (-1, -4), (1, -4), (1, 6))): a[k, :3] = c + t * sg + (0, y, 0); a[k, 10:12] = (sg + 1) / 2, y * .25 - o
                a[:, 3:6] = 0, 1, 0; a[:, 6:10] = 1, 1, 1, (1 - (r / 7) ** 2) * .5 + .5; a[:, 13] = 240; q.append(a)
        ty, tx = divmod(scene.T["splash"], 16); g = s.faces; top = g[(g[:, 0, 4] == 1) & (np.abs(g[:, 0, [0, 2]] - cam[[0, 2]]).max(1) < 9) & (g[:, 0, 1] < cam[1]) & (g[:, 0, 13] > 239)]
        for f in top[rng.integers(0, max(len(top), 1), 60)] if len(top) else []:
            p = f[0, :3] + (rng.random(), .06, rng.random()); d = cam - p; t = np.array((d[2], 0, -d[0])) / np.hypot(d[0], d[2]) * .07; a = np.zeros((4, 30), np.float32)
            for k, (sg, y) in enumerate(((-1, .14), (-1, 0), (1, 0), (1, .14))): a[k, :3] = p + t * sg + (0, y, 0); a[k, 10:12] = (tx + .25 + (sg + 1) / 4) / 16, (ty + .75 - y / .14 * .5) / 16
            a[:, 3:6] = 0, 1, 0; a[:, 6:10] = 1; a[:, 13] = 240; a[:, 14] = 2
            if len(sp) % 2:     # fragments of a broken blue block
                a[:, 14] = -1; ly, lx = divmod(scene.T["lapis"], 16); a[:, 6:9] = .6; a[:, 10] += (lx - tx) / 16; a[:, 11] += (ly - ty) / 16; a[:, 1] += .25
            sp.append(a)
        for n, v in (("rain", q), ("splash", sp)): s.dyn(n, np.array(v, np.float32).reshape(-1, 4, 30))
    def dyn(s, name, q):
        n = len(q); i = (np.arange(n, dtype=np.uint32)[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3], np.uint32)).ravel(); s.mesh[name] = [q, s.vbo(q), s.vbo(i, 0x8893), n * 6]
    def hand(s, block, pr, layer):
        if block != getattr(s, "held", None):
            w = np.zeros((3, 3, 3), np.uint8); w[1, 1, 1] = scene.N[block]; s.held = block
            for k, v in scene.mesh(w).items(): v[..., 13] = 240; s.dyn("hand_" + k, v)
        h = rotx(math.radians(24)) @ roty(math.radians(35)) @ np.diag([.5, .5, .5, 1]); h[:3, 3] = (.62, -.52, -1.05); z = 1 / math.tan(math.radians(35)) / pr[1, 1]; p = np.diag([z, z, .125, 1]) @ pr; cam, s.cam = s.cam, np.array((1.5, 1.5, 1.5))
        s.use(s.p["gbuffers_hand" if layer == "solid" else "gbuffers_hand_water"], {"currentRenderedItemId": scene.BL[scene.N[block]][1]}); s.geom("hand_" + layer, p, h, 0); s.cam = cam
    def gear(s, cfg, pr, mv, p=None):
        """Armour stands and swords, drawn like Iris does: one draw per item with its id as a uniform"""
        for i, k in enumerate(scene.GEAR):
            for d, q in scene.gear(k, 108 + i * 2.6, 46, 60).items():
                n = f"gear_{d}"; n in s.mesh or s.dyn(n, q); s.use(p or s.p["gbuffers_entities"], {"currentRenderedItemId": d}); s.geom(n, pr, mv, 0)
    def outline(s, b, pr, mv):
        """Selection box like the game sends it: both ends of every edge twice, the normal holds the direction"""
        v = []; c = [np.array(p, float) for p in np.ndindex(2, 2, 2)]
        for p in c:
            for ax in range(3):
                if p[ax] == 0:
                    e = p.copy(); e[ax] = 1
                    for x in (p, p, e, e): q = np.zeros(30, np.float32); q[:3] = np.array(b) + x * 1.004 - .002; q[3+ax] = 1; q[9] = .4; v.append(q)
        q = np.array(v, np.float32).reshape(-1, 4, 30); n = len(q); i = (np.arange(n, dtype=np.uint32)[:, None] * 4 + np.array([0, 1, 2, 3, 2, 1], np.uint32)).ravel()
        s.mesh["outline"] = [q, s.vbo(q), s.vbo(i, 0x8893), n * 6]; s.use(s.p["gbuffers_line"]); gl.Disable(0xB44); s.geom("outline", pr, mv, 0); gl.Enable(0xB44)
    def stand_in(s):
        gl.UseProgram(s.mod); u = lambda n: gl.GetUniformLocation(s.mod, n); q = s.begin("stand-in")
        for k, (n, t) in enumerate(((b"color", s.ct[0][s.cur[0]]), (b"depth", s.depth[0]), (b"motion", s.ct[15][s.cur[15]]), (b"old", s.keep[s.frame & 1]))): gl.ActiveTexture(0x84C0 + k); gl.BindTexture(0xDE1, t); gl.Uniform1i(u(n), k)
        gl.BindImageTexture(0, s.up, 0, 0, 0, 0x88B9, 0x881A); gl.BindImageTexture(1, s.keep[~s.frame & 1], 0, 0, 0, 0x88B9, 0x881A)
        gl.Uniform2f(u(b"size"), *s.u["SRScaledViewportSize"]); gl.Uniform2f(u(b"jitter"), *s.u["SRJitterOffset"]); gl.Uniform1i(u(b"first"), int(s.frame == 0))
        gl.DispatchCompute(math.ceil(s.w / 8), math.ceil(s.h / 8), 1); gl.MemoryBarrier(0xFFFFFFFF); s.end(q); gl.CopyImageSubData(s.up, 0xDE1, 0, 0, 0, 0, s.ct[0][s.cur[0]], 0xDE1, 0, 0, 0, 0, s.w, s.h, 1); gl.ActiveTexture(0x84C0); check("stand-in")
    def begin(s, n): 
        if s.frame != s.only if s.only else (s.frame < 24 or s.frame % 2): return None
        q = gen(gl.GenQueries); gl.BeginQuery(0x88BF, q); return (n, q)
    def end(s, q):
        if not q: return
        gl.EndQuery(0x88BF); r = C.c_uint64(); gl.GetQueryObjectui64v(q[1], 0x8866, C.byref(r)); s.times[q[0]] = min(s.times.get(q[0], 1e9), r.value / 1e6)       # minimum: robust while other programs use the GPU
    # -- one frame ----------------------------------------------------------
    def render(s, cfg, dt=1 / 60):
        if "player" in cfg:         # eyes and view of somebody seen from behind: the camera swings around them when they turn
            eye, (yaw, pitch) = cfg["player"](s.frame * dt); y, p = math.radians(yaw), math.radians(pitch); cfg = dict(cfg, look=(yaw, pitch), cam=tuple(np.array(eye) - 4 * np.array((-math.sin(y) * math.cos(p), -math.sin(p), math.cos(y) * math.cos(p)))))
            cfg["trail"] = tuple(np.array(cfg["cam"]) - eye)
        if callable(cfg.get("fluid")): cfg = dict(cfg, fluid=cfg["fluid"](s.frame * dt))
        if s.frame == 0: s.wet = 0.
        up, down = map(float, re.search(r"wetLens = smooth\(2, .*, ([0-9.]+), ([0-9.]+)\)", (SH / "shaders.properties").read_text(encoding="utf-8")).groups()); w0 = float(cfg.get("fluid", 0) == 1); s.wet = w0 + (s.wet - w0) * .5 ** (dt / (.1 * (up if w0 > s.wet else down)))          # Iris counts half lives in tenths of a second
        cam = np.array(cfg["cam"], float); yaw, pitch = map(math.radians, cfg["look"]); s.cam = cam; t = cfg.get("time", 6000) % 24000
        mv = rotx(pitch) @ roty(yaw + math.pi); near, far = .05, cfg.get("far", 160.)
        f = 1 / math.tan(math.radians(cfg.get("fov", 70)) / 2); zf = max(far * 4, 2048 * bool(s.opts.get("DH_LOST_DEPTH")))         # the game itself never goes below 16 x 128, the reach of its clouds
        pr = np.array([[f * s.h / s.w,0,0,0],[0,f,0,0],[0,0,-(zf+near)/(zf-near),-2*zf*near/(zf-near)],[0,0,-1,0]])
        dh = s.opts.get("DISTANT_HORIZONS"); lost = s.opts.get("DH_LOST_DEPTH"); n3, f3 = far * .4, (scene.LOD_R + 512) * 2 ** .5; dpr = pr.copy(); dpr[2, 2:] = -(f3 + n3) / (f3 - n3), -2 * f3 * n3 / (f3 - n3)
        x = (t / 24000 - .25) % 1; sky = x + ((0.5 - math.cos(x * math.pi) / 2) - x) / 3; sunA = sky + .25 if sky < .75 else sky - .75
        if s.dim != "world0": sky, sunA = 0., .25
        sa = sunA if sunA < .5 else sunA - .5; r = math.radians
        cel = roty(r(-90)) @ rotz(r(s.spr)) @ rotx(r(sky * 360)); sunw = (cel @ [0, 100, 0, 0])[:3]
        k = sa + .75 if sa < .25 else sa - .25
        smv = rotx(r(90)) @ rotz(r(k * -360)) @ rotx(r(s.spr)); ld = smv[2, :3].copy(); li = sunw if sunA < .5 else -sunw
        assert np.dot(ld, li / np.linalg.norm(li)) > .999, (ld, li)
        off = np.fmod(cam, s.sinter) - s.sinter / 2; tr = np.eye(4); tr[:3, 3] = off; smv = smv @ tr; n2, f2 = -100.05, 156.
        spr = np.diag([1 / s.sdist, 1 / s.sdist, -2 / (f2 - n2), 1.]); spr[2, 3] = -(f2 + n2) / (f2 - n2)
        v3 = lambda a: tuple((mv[:3, :3] @ a)); prev = s.u if s.frame else None
        s.u = dict(gbufferModelView=mv, gbufferModelViewInverse=np.linalg.inv(mv), gbufferProjection=pr, gbufferProjectionInverse=np.linalg.inv(pr), shadowModelView=smv, shadowModelViewInverse=np.linalg.inv(smv),
            shadowProjection=spr, shadowProjectionInverse=np.linalg.inv(spr), cameraPosition=tuple(cam + np.array(cfg.get("shift", (0, 0, 0)))), sunPosition=v3(sunw), moonPosition=v3(-sunw), shadowLightPosition=v3(li),
            fogColor=cfg.get("fog", (.6, .7, 1.)), skyColor=(.5, .7, 1.), viewWidth=s.w, viewHeight=s.h, aspectRatio=s.w / s.h, near=near, far=far, frameTimeCounter=cfg.get("clock", 40.) + s.frame * dt, frameTime=dt,
            rainStrength=cfg.get("rain", 0.), wetness=cfg.get("wet", cfg.get("rain", 0.)), sunAngle=sunA, nightVision=0., blindness=0., darknessFactor=0., darknessLightFactor=0., screenBrightness=.5,
            snowyBiome=cfg.get("snowy", 0.), seasonal=cfg.get("seasonal", 1.), wetLens=cfg.get("wetlens", s.wet), frameCounter=s.frame, worldTime=int(t), worldDay=cfg.get("day", 2), moonPhase=cfg.get("phase", 0), isEyeInWater=cfg.get("fluid", 0),
            heldBlockLightValue=cfg.get("held", 0), heldBlockLightValue2=0, heldItemId=100, heldItemId2=0, eyeBrightnessSmooth=(0, cfg.get("eye", 240)), entityColor=(0,) * 4, currentRenderedItemId=0, alphaTestRef=.1, blockEntityId=0, entityId=0, renderStage=0,
            centerDepthSmooth=.99, relativeEyePosition=cfg["trail"] if "trail" in cfg else tuple(cam - np.array(cfg["walker"](s.frame * dt) if "walker" in cfg else cam - (0, 60, 0))), dhProjectionInverse=np.linalg.inv(dpr), dhRenderDistance=scene.LOD_R)
        s.u["previousCameraPosition"] = prev["cameraPosition"] if prev else s.u["cameraPosition"]
        s.u["gbufferPreviousModelView"] = prev["gbufferModelView"] if prev else mv; s.u["gbufferPreviousProjection"] = prev["gbufferProjection"] if prev else pr
        if s.ratio: n = math.ceil(8 * s.ratio ** 2); s.u.update(SRScaledViewportSize=(int(s.w / s.ratio), int(s.h / s.ratio)), SRJitterOffset=(halton(s.frame % n + 1, 2) - .5, .5 - halton(s.frame % n + 1, 3)))
        # shadow + voxels
        for t in s.sprites: gl.ClearTexImage(t, 0, 0x1908, 0x1406, None)
        gl.ClearTexImage(s.glass, 0, 0x8D94, 0x1405, None); gl.ClearTexImage(s.lamps, 0, 0x8D94, 0x1405, None)
        gl.ClearTexImage(s.vox, 0, 0x8D94, 0x1401, None); gl.Enable(0xB71); gl.DepthFunc(0x203); gl.DepthMask(1); gl.Disable(0xB44); gl.Disable(0xBE2); one = (C.c_float * 4)(1, 1, 1, 1)
        s.target([s.scol], s.sdepth[0], (s.smres,) * 2); gl.ClearBufferfv(0x1801, 0, one); gl.ClearBufferfv(0x1800, 0, one); q = s.begin("shadow")
        s.use(s.p["shadow"], {"renderStage": STAGES.index("TERRAIN_SOLID")}); s.geom("solid", spr, smv, 0); s.geom("cutout", spr, smv, 0); s.copy(s.sdepth, s.smres, s.smres)
        s.use(s.p.get("shadow_water", s.p["shadow"]), {"renderStage": STAGES.index("TERRAIN_TRANSLUCENT")}); s.geom("translucent", spr, smv, 0); s.end(q); gl.MemoryBarrier(0xFFFFFFFF)
        for n in sorted(k for k in s.p if k.startswith("shadowcomp")):
            q = s.begin(n); s.use(s.p[n]); gl.DispatchCompute(*s.p[n].groups); gl.MemoryBarrier(0xFFFFFFFF); s.end(q)
        check("compute")
        for k in s.ct:
            if s.clear[k] and k not in s.sizes: gl.ClearTexImage(s.ct[k][s.cur[k]], 0, 0x1908, 0x1406, None)
        s.full("prepare")
        g = [s.ct[k][s.cur[k]] for k in (0, 1, 2)]
        if dh:
            s.target([], s.depth[0], (s.w, s.h)); gl.ClearBufferfv(0x1801, 0, one); s.target(g, s.dhdepth[0], (s.w, s.h)); gl.Enable(0xB71); gl.ClearBufferfv(0x1801, 0, one)
            if lost: s.target(g, s.depth[0], (s.w, s.h))
            q = s.begin("dh_terrain"); gl.Enable(0xB44); s.use(s.p["dh_terrain"]); s.geom("lod", dpr, mv, 0); s.end(q)
            if cfg.get("beams"): gl.Disable(0xB44); s.use(s.p["dh_terrain" if s.opts.get("DH_NO_BOXES") else "dh_generic"]); s.geom("lodbox", dpr, mv, 0)
            gl.ClearTexImage(s.dhdepth[1], 0, 0x1902, 0x1406, None)     # like Iris: not valid before the translucent pass
        s.target(g, s.depth[0], (s.w, s.h)); gl.Enable(0xB71)
        if not dh: gl.ClearBufferfv(0x1801, 0, one)
        q = s.begin("gbuffers_terrain"); gl.Enable(0xB44); s.use(s.p.get("gbuffers_terrain_solid", s.p["gbuffers_terrain"])); s.geom("solid", pr, mv, 0); s.use(s.p.get("gbuffers_terrain_cutout", s.p["gbuffers_terrain"])); s.geom("cutout", pr, mv, 0); s.end(q)
        if cfg.get("rain") and s.dim == "world0" and not cfg.get("snowy"): s.rain(cam, s.u["frameTimeCounter"]); s.use(s.p["gbuffers_textured_lit"]); gl.Disable(0xB44); s.geom("splash", pr, mv, 0); gl.Enable(0xB44)
        if cfg.get("parts"): s.fly = cfg.get("fly", 0); s.particles(cam, mv, cfg["parts"], s.u["frameTimeCounter"]); s.use(s.p["gbuffers_textured"]); gl.Disable(0xB44); s.geom("parts", pr, mv, 0); s.use(s.p["gbuffers_entities"], {"entityId": 1}); s.geom("rockets", pr, mv, 0); gl.Enable(0xB44)
        if s.opts.get("OLD_IRIS"): s.see_through(cfg, cam, pr, mv, False); s.see_through(cfg, cam, pr, mv, True); s.target(g, s.depth[0], (s.w, s.h))
        if cfg.get("gear"): gl.Disable(0xB44); s.gear(cfg, pr, mv); gl.Enable(0xB44)
        if "player" in cfg:
            for d, q in scene.gear(1, *(np.array(cfg["cam"]) - cfg["trail"] - (0, 1.62, 0))).items():
                if d < 210: s.dyn("player", q); s.use(s.p["gbuffers_entities"], {"currentRenderedItemId": d}); gl.Disable(0xB44); s.geom("player", pr, mv, 0); gl.Enable(0xB44)
        if cfg.get("outline"): s.outline(cfg["outline"], pr, mv)
        if cfg.get("hand"): s.hand(cfg["hand"], pr, "solid")
        s.copy(s.depth, s.w, s.h)
        for n in ("deferred", "deferred1", "deferred2", "deferred3", "deferred4"):
            if not (n == "deferred" and s.dim != "world0"): s.full(n)
        if not s.opts.get("OLD_IRIS"): s.see_through(cfg, cam, pr, mv, False)
        tr = [s.ct[k][s.cur[k]] for k in (13, 3, 12, 14)]; gl.Disable(0xB44); gl.BlendFuncSeparate(0x302, 0x303, 1, 0x303)
        if dh:
            s.copy(s.dhdepth, s.w, s.h); s.target(tr, (s.depth if lost else s.dhdepth)[0], (s.w, s.h)); gl.Enable(0xB71); gl.Enable(0xBE2); q = s.begin("dh_water"); s.use(s.p["dh_water"]); s.geom("lodwater", dpr, mv, 0); s.end(q)
        s.target(tr, s.depth[0], (s.w, s.h)); gl.Enable(0xB71); gl.Enable(0xBE2); q = s.begin("gbuffers_water"); s.use(s.p["gbuffers_water"]); s.sort_translucent(); s.geom("translucent", pr, mv, 1); s.end(q)
        if not s.opts.get("OLD_IRIS"): s.see_through(cfg, cam, pr, mv, True); s.target(tr, s.depth[0], (s.w, s.h)); gl.Enable(0xBE2); gl.Disable(0xB44)
        if cfg.get("hand"): s.hand(cfg["hand"], pr, "translucent")
        if "rain" in s.mesh and cfg.get("rain"): gl.DepthMask(0); s.use(s.p["gbuffers_weather"]); s.geom("rain", pr, mv, 0); gl.DepthMask(1)
        gl.Disable(0xBE2)
        for n in ("composite", "composite1", "composite2", "composite3", "composite4", "composite5", "composite6", "final"):
            if n == "composite3" and not (s.opts.get("DOF") or s.opts.get("MOTION_BLUR")): continue
            if n == "composite2" and s.ratio: s.stand_in()
            s.full(n)
        s.frame += 1
    def copy(s, d, w, h): gl.CopyImageSubData(d[0], 0xDE1, 0, 0, 0, 0, d[1], 0xDE1, 0, 0, 0, 0, w, h, 1)
    def read(s, tex=None, w=None, h=None, raw=False):
        w, h = w or s.w, h or s.h; s.target([tex or s.out], None, (w, h)); gl.ReadBuffer(0x8CE0); b = (C.c_float * (w * h * 4))(); gl.PixelStorei(0xD05, 1); gl.ReadPixels(0, 0, w, h, 0x1908, 0x1406, b)
        a = np.frombuffer(b, np.float32).reshape(h, w, 4)[::-1]; return a if raw else (np.clip(a[..., :3], 0, 1) * 255 + .5).astype(np.uint8)

PACK_DIR = None
CHIPS = (13.5, 11.3, 13.2)          # where a row of see-through blocks has just been broken
HOUSE = (89, 68.5, 106)
W = 16777215
STARS = {"dream": [("large", (58879, 3499263), (11228671,), 1, 0), ("small", (W,), (7602175,), 0, 1)], "gold": [("large", (16756515, 16770688), (16736802,), 1, 0), ("burst", (16774077,), (16760125,), 1, 1)],
    "sakura": [("star", (16724047, 16740756), (16770466,), 1, 0), ("star", (16775659,), (16729224,), 0, 1)], "aurora": [("burst", (5439407, 65518), (4487167,), 1, 0), ("large", (10905343,), (65488,), 0, 1)],
    "creeper": [("creeper", (8388352,), (65433,), 0, 1), ("small", (36693,), (11271985,), 1, 0)],
    "finale": [("large", (16721534, 16746812), (16770972,), 1, 0), ("large", (6641151, 1698559), (16755455,), 0, 1), ("star", (W,), (16758846,), 1, 1), ("burst", (16755656, 16775116), (13138431,), 1, 0), ("small", (16776156,), (16732066,), 0, 1)]}          # the rockets of Yakura's pack
STARS["all"] = [x for v in STARS.values() for x in v]
SHOW = {"show1": [((22, 46, -2), [("small", (0xE62620,), (), 0, 0)]), ((42, 54, -6), [("large", (0xF2BF33,), (), 0, 0)]), ((2, 52, -6), [("star", (0x4073FF,), (), 0, 0)])],
    "show2": [((22, 50, -4), [("creeper", (0x4DF240,), (), 0, 0)]), ((41, 50, -4), [("burst", (0xCC4DF2, 0x33CCE6), (), 0, 0)]), ((3, 50, -4), [("small", (0x33B3F2,), (), 1, 1)])],
    "show3": [((22, 50, -2), [("large", (0xF24D8C,), (), 1, 0), ("star", (0x4DCCFF,), (), 0, 1)]), ((50, 48, -4), [("burst", (0x4DE666,), (), 0, 0), ("small", (0xFFCC40,), (), 0, 0)])],
    "show4": [((4, 50, -4), [("small", (W,), (), 0, 0)]), ((24, 50, -4), [("star", (W,), (), 1, 1)]), ((44, 50, -4), [("burst", (W,), (0xFF4040,), 0, 0)])], **{"show_" + k: [((24, 62, -6), v)] for k, v in STARS.items()}}
SCENES = {
    "noon": dict(cam=(60, 78, 92), look=(-38, 12), time=4500), "morning": dict(cam=(74, 71, 98), look=(-30, 4), time=900), "house": dict(cam=(90.5, 67.7, 113.5), look=(3, 2), time=3500),
    "sunset": dict(cam=(150, 68, 96), look=(96, 0), time=12350), "water_sunset": dict(cam=(150, 65.2, 92), look=(88, 3), time=11900), "water_noon": dict(cam=(142, 67, 106), look=(120, 18), time=5000),
    "night": dict(cam=(95, 68, 108), look=(12, 0), time=17000), "nightsky": dict(cam=(120, 70, 92), look=(30, -38), time=18500, phase=4), "aurora": dict(cam=(130, 68, 92), look=(60, -16), time=17500, phase=5, snowy=1.),
    "moon": dict(cam=(120, 70, 92), look=(-90, -26), time=14700, fov=40),
    "underwater": dict(cam=(118, 56.5, 92), look=(60, -12), time=4000, fluid=1, eye=150), "rain": dict(cam=(89, 67.6, 112), look=(0, 6), time=6000, rain=1.), "clouds": dict(cam=(112, 100, 112), look=(-120, -14), time=3000),
    "materials": dict(cam=(75, 66.6, 109), look=(0, 6), time=8200),
    "inside": dict(cam=(91.5, 67.4, 134.4), look=(146, 6), time=2500, eye=100), "forest": dict(cam=(48, 71, 150), look=(-70, -4), time=1700),
    "meadow": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=1400), "meadow_dusk": dict(cam=(135.5, 67.62, 159.5), look=(70, 0), time=11600),
    "nether_floor": dict(cam=(60.5, 40.6, 106.5), look=(200, 4), dim="world-1", fog=(.20, .03, .03), eye=0), "grass_night": dict(cam=(135.5, 67.62, 159.5), look=(40, -8), time=15500, held=14),
    "wall": dict(cam=(75.5, 68.4, 113.5), look=(0, 14), time=8200), "wall_back": dict(cam=(75.5, 68.4, 129.5), look=(180, 14), time=3500),
    "obsidian": dict(cam=(75.3, 65.9, 119.6), look=(-62, -4), time=4000), "front": dict(cam=(72.5, 65.7, 125.5), look=(180, 2), time=3500), "shore": dict(cam=(97, 69.5, 119), look=(30, 62), time=4500), "rainbow": dict(cam=(120, 67, 92), look=(88, -8), time=1800),
    "nether": dict(cam=(58, 50, 56), look=(-30, 12), dim="world-1", fog=(.20, .03, .03), eye=0), "end": dict(cam=(80, 68, 46), look=(0, -2), dim="world1", fog=(.02, .01, .03), eye=0),
    "ice": dict(cam=(150, 65.2, 92), look=(88, 8), time=11900, ice=True), "ice_day": dict(cam=(150, 65.2, 92), look=(88, 18), time=3500, ice=True), "glass": dict(cam=(62.3, 65.7, 106.5), look=(0, 4), time=5500),
    "stacked": dict(cam=(66.5, 67.2, 97.5), look=(48, 18), time=5800), "ceiling": dict(cam=(119.5, 67.6, 188.5), look=(80, -38), time=3500), "goldwall": dict(cam=(115.5, 69.3, 187.5), look=(90, -2), time=3500),
    "moonlake": dict(cam=(150, 66.5, 92), look=(-90 + 180, 4), time=22300), "lakeview": dict(cam=(97, 76, 119), look=(-150, 20), time=9600),
    "gallery": dict(cam=(79, 33.6, 88), look=(180, 2), time=3500, world="lab"), "gallery_low": dict(cam=(79, 36.5, 89), look=(180, 24), time=11000, world="lab"),
    "panes": dict(cam=(77, 32.6, 104), look=(180, 4), time=3500, world="lab"), "filter": dict(cam=(78, 33.4, 111), look=(180, 8), time=6000, world="lab"),
    "ironroom": dict(cam=(41.6, 33.6, 39.2), look=(-28, 30), time=11217, world="lab"), "icecube": dict(cam=(40.6, 33.8, 50.6), look=(-24, 30), time=4500, world="lab"),
    "lakedusk": dict(cam=(152, 84, 88), look=(80, 10), time=12700), "lakeday": dict(cam=(152, 74, 88), look=(80, 16), time=4000), "lakelamp": dict(cam=(84, 66.5, 100), look=(0, 8), time=17500),
    "metals": dict(cam=(112, 33.2, 109), look=(180, 4), time=3800, world="lab"), "metals_side": dict(cam=(103, 33.4, 107.5), look=(215, 6), time=10500, world="lab"), "jelly": dict(cam=(100.5, 33.2, 126), look=(180, 12), time=3800, world="lab"),
    "rainlake": dict(cam=(97, 67.6, 119), look=(60, 10), time=9900, rain=1.), "hand_gold": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=3500, hand="gold"), "hand_iron": dict(cam=(152, 74, 88), look=(80, 16), time=4000, hand="iron"),
    "hand_diamond": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=3500, hand="diamond"), "hand_ice": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=3500, hand="ice"), "hand_slime": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=3500, hand="slime"),
    "minerals": dict(cam=(101.5, 33.4, 151.5), look=(180, 10), time=3800, world="lab"), "minerals2": dict(cam=(117, 33.4, 151.5), look=(180, 10), time=3800, world="lab"), "minerals_low": dict(cam=(93, 32.6, 149), look=(215, 4), time=9500, world="lab"), "hand_amethyst": dict(cam=(126.5, 67.62, 187.5), look=(-70, 3), time=3500, hand="amethyst"),
    "ground": dict(cam=(30.5, 33.4, 110), look=(180, 18), time=3000, world="lab"), "ground_mix": dict(cam=(31, 34.6, 125.5), look=(180, 28), time=3000, world="lab"), "ground_close": dict(cam=(27, 32.4, 115), look=(160, 40), time=2600, world="lab"), "crafted": dict(cam=(54, 32.8, 114.5), look=(180, 4), time=3000, world="lab"),
    "grass_close": dict(cam=(48, 32.5, 122), look=(120, 32), time=2600, world="lab"), "cliff": dict(cam=(150, 78, 150), look=(150, 2), time=4000),
    "ores": dict(cam=(67, 33.4, 146.2), look=(180, 4), time=3000, world="lab"), "ores2": dict(cam=(77, 33.8, 146.6), look=(172, 6), time=3000, world="lab"), "ore_close": dict(cam=(69.5, 33.4, 142.6), look=(180, 2), time=3000, world="lab"), "minerals3": dict(cam=(72, 33.2, 149.2), look=(180, 10), time=3000, world="lab"),
    "wallrow": dict(cam=(35, 42.2, 78), look=(180, -2), time=3800, world="lab"), "wallrow_l": dict(cam=(26, 42, 67.5), look=(185, -2), time=3800, world="lab"), "wallrow_r": dict(cam=(43.5, 42.6, 66.5), look=(176, -2), time=3800, world="lab"), "floor": dict(cam=(31, 32.8, 118), look=(200, 8), time=3000, world="lab"), "cluster": dict(cam=(105.2, 33.9, 147.2), look=(180, 6), time=3800, world="lab"),
    "freeze_crack": dict(cam=(36, 12.2, 21.5), look=(180, 30), time=3500, world="freeze"), "freeze": dict(cam=(25, 12.4, 26), look=(180, 0), time=3500, world="freeze"), "freeze_ice": dict(cam=(33, 12.2, 17.5), look=(180, -4), time=3500, world="freeze"), "freeze_red": dict(cam=(13, 12.2, 19), look=(185, -2), time=4500, world="freeze"),
    "gems": dict(cam=(85, 32.8, 83.4), look=(180, 4), time=3500, world="lab"),
    "shade_n": dict(cam=(115.5, 51.6, 27), look=(0, 3), time=3500, world="lab"), "shade_s": dict(cam=(115.5, 51.6, 47), look=(180, 3), time=3500, world="lab"), "shade_under": dict(cam=(110, 46.6, 31), look=(-20, -32), time=3500, world="lab"), "shade_close": dict(cam=(106.6, 51.2, 33.4), look=(-10, 2), time=3500, world="lab"), "shade_close2": dict(cam=(106.6, 51.2, 40.6), look=(190, 2), time=3500, world="lab"),
    "gear": dict(cam=(120, 47.4, 69), look=(180, 4), time=3500, world="lab", gear=True), "gear_l": dict(cam=(111.5, 47.4, 63.4), look=(180, 6), time=3500, world="lab", gear=True), "gear_m": dict(cam=(117.5, 47.4, 63.4), look=(180, 6), time=3500, world="lab", gear=True),
    "gear_shade": dict(cam=(112, 47.4, 56.6), look=(0, 6), time=3500, world="lab", gear=True), "gear_night": dict(cam=(114, 47.4, 64), look=(180, 6), time=17000, world="lab", gear=True, held=14),
    "parts": dict(cam=(109, 62.4, 109.6), look=(180, 24), time=3500, world="lab"), "parts_r": dict(cam=(129, 62.4, 109.6), look=(180, 24), time=3500, world="lab"), "parts_close": dict(cam=(113.5, 61.5, 107.8), look=(180, 30), time=3500, world="lab"), "planks_close": dict(cam=(118.5, 61.4, 107.6), look=(170, 34), time=2500, world="lab"),
    "stones": dict(cam=(105, 63.2, 81.6), look=(180, 2), time=3500, world="lab"), "stones_m": dict(cam=(115, 63.2, 81.6), look=(180, 2), time=3500, world="lab"), "stones_r": dict(cam=(125, 63.2, 81.6), look=(180, 2), time=3500, world="lab"), "stones_side": dict(cam=(117.4, 63.0, 79.9), look=(232, 2), time=3500, world="lab"),
    # a player walking through grass / wading through the lake: eye position over time
    "walk_grass": dict(cam=(112, 63.4, 112.6), look=(180, 34), time=3500, world="lab", walker=lambda t: (108.5 + 3.4 * t, 61.62, 109.4)), "wade": dict(cam=(112, 65.6, 93.5), look=(180, 26), time=5000, walker=lambda t: (108 + 3.4 * t, 63.5, 88.5)),
    "ripples": dict(cam=(112, 67.5, 91.5), look=(180, 58), time=5000, walker=lambda t: (109.5 + 2.2 * t, 63.5, 88.5)),
    "swim": dict(cam=(112, 66.4, 94), look=(180, 34), time=5000, walker=lambda t: (111 + 1.5 * math.cos(t * 2.2), 62.9, 88.5 + 1.5 * math.sin(t * 2.2))),
    "audit0": dict(cam=(8, 62.6, 145.2), look=(180, 16), time=3500, world="lab"), "audit1": dict(cam=(16, 62.6, 145.2), look=(180, 16), time=3500, world="lab"), "audit2": dict(cam=(24, 62.6, 145.2), look=(180, 16), time=3500, world="lab"), "audit3": dict(cam=(32, 62.6, 145.2), look=(180, 16), time=3500, world="lab"), "audit_c0": dict(cam=(8, 67.2, 144.2), look=(180, 2), time=3500, world="lab"), "audit_c1": dict(cam=(16, 67.2, 144.2), look=(180, 2), time=3500, world="lab"), "orerow0": dict(cam=(44, 61.2, 144.2), look=(180, 2), time=3500, world="lab"), "orerow1": dict(cam=(53, 61.2, 144.2), look=(180, 2), time=3500, world="lab"), "orerow_close": dict(cam=(43.2, 61.1, 142.6), look=(172, 2), time=3500, world="lab"), "orecave": dict(cam=(48, 47.6, 124.5), look=(180, 4), time=3500, world="lab", eye=0),
    "under_up": dict(cam=(118, 57.5, 92), look=(96, -34), time=3000, fluid=1, eye=200), "under_down": dict(cam=(118, 61.0, 92), look=(60, 14), time=4500, fluid=1, eye=220), "motes": dict(cam=(118, 61.0, 92), look=(60, 14), time=4500, fluid=1, eye=220, parts="motes"), "surfacing": dict(cam=(142, 63.6, 100), look=(110, 4), time=5000, wetlens=.8), "surfacing2": dict(cam=(142, 63.6, 100), look=(110, 4), time=5000, wetlens=.45), "surfacing3": dict(cam=(142, 63.6, 100), look=(110, 4), time=5000, wetlens=.2),
    "wake_follow": dict(cam=(112.0, 65.0, 88.5), look=(270, 20), time=1800, drive=(4.3, 0, 0), trail=(-3.6, 1.5, 0.0)), "wake": dict(cam=(109.5, 65.2, 88.5), look=(270, 24), time=4000, walker=lambda t: (103.5 + 4.3 * t, 63.5, 88.5)),
    # like somebody plays: seen from behind, swimming, turning around on the spot, coming up
    "swim_behind": dict(cam=(0, 0, 0), look=(0, 0), time=3000, player=lambda t: ((104 + 2.2 * t, 63.55 + .06 * math.sin(t * 5), 88.5), (270, 24))), "swim_fast": dict(cam=(0, 0, 0), look=(0, 0), time=3000, player=lambda t: ((104 + 4.6 * t, 63.55, 88.5), (270, 24))),
    "swim_turn": dict(cam=(0, 0, 0), look=(0, 0), time=3000, player=lambda t: ((112, 63.55 + .06 * math.sin(t * 5), 88.5), (200 + 70 * t, 24))), "swim_curve": dict(cam=(0, 0, 0), look=(0, 0), time=3000, player=lambda t: ((112 - 4 * math.sin(.8 * t), 63.55, 88.5 + 4 * math.cos(.8 * t)), (90 + math.degrees(.8 * t), 24))),
    "calm": dict(cam=(0, 0, 0), look=(0, 0), time=3000, player=lambda t: ((112, 62.6, 88.5), (150, 9))), "emerge": dict(cam=(142, 63.75, 100), look=(110, 4), time=5000, fluid=lambda t: int(t < 1.0)),
    "under_sun": dict(cam=(118, 56.5, 92), look=(96, -62), time=4500, fluid=1, eye=200),
    "lawn": dict(cam=(120, 63.2, 101.5), look=(170, 42), time=4000, world="lab", walker=lambda t: (116.4 + 1.6 * t, 61.62, 99.6)), "lawn_low": dict(cam=(112, 61.62, 109.5), look=(200, 10), time=2000, world="lab"), "lawn_top": dict(cam=(127, 62.4, 101), look=(170, 70), time=4000, world="lab"),
    "lawn_hill": dict(cam=(135.5, 69.2, 162.5), look=(60, 14), time=2500),
    "orerow2": dict(cam=(63.5, 61.2, 144.4), look=(180, 2), time=3500, world="lab"), "oresingle": dict(cam=(46, 67.6, 143.2), look=(190, 14), time=3500, world="lab"),
    "patch": dict(cam=(151.2, 48.6, 63.4), look=(160, 30), time=4000, world="lab", walker=lambda t: (151.2, 48.6, 62.6)), "patch_side": dict(cam=(147.5, 48.0, 65.0), look=(215, 10), time=3000, world="lab"),
    "pool_dirt": dict(cam=(10, 64.5, 23.5), look=(180, 34), time=4000, world="lab", outline=(8, 59, 19)), "pool_smooth": dict(cam=(24, 63.2, 22.5), look=(180, 30), time=4000, world="lab", outline=(25, 59, 19)), "pool_white": dict(cam=(38, 66, 24), look=(180, 38), time=4000, world="lab"), "outline": dict(cam=(112.4, 62.4, 106.9), look=(180, 24), time=3500, world="lab", outline=(112, 60, 104)),
    "ghost": dict(cam=(117.5, 47.4, 63.4), look=(180, 6), time=3500, world="lab", ghost=True), "ghost_night": dict(cam=(114, 47.4, 64), look=(180, 6), time=17000, world="lab", ghost=True, held=14),          # the same armour stands, sent as see-through
    "chips": dict(cam=(13.5, 11.9, 16.2), look=(180, 10), time=4000, world="yard", parts="chips smoke", crack=(16, 10, 13)), "chips_night": dict(cam=(13.5, 11.9, 16.2), look=(180, 10), time=17000, world="yard", parts="chips", crack=(16, 10, 13), held=14),
    "behind_gem": dict(cam=(54.2, 47.9, 130.2), look=(214, 6), time=4000, world="lab", eye=0), "panes_clear": dict(cam=(52.5, 63.4, 18.8), look=(176, 38), time=4000, world="lab"), "panes_edge": dict(cam=(51.4, 63.2, 10.2), look=(168, 48), time=4000, world="lab"), "panes_front": dict(cam=(52.5, 61.3, 19.6), look=(180, 2), time=4000, world="lab"), "panes_far": dict(cam=(54, 62.6, 13.5), look=(150, 18), time=4000, world="lab"),
    "falls": dict(cam=(69.5, 62.2, 14.5), look=(180, 0), time=4000, world="lab"), "falls_up": dict(cam=(73.4, 61.6, 14.1), look=(188, -42), time=4000, world="lab"), "falls_behind": dict(cam=(71.3, 61.6, 8.4), look=(160, -12), time=9000, world="lab"),
    "raindeck": dict(cam=(147, 46.5, 28.2), look=(170, 8), time=6000, rain=1., world="lab"), "raindeck2": dict(cam=(133, 46.5, 28.2), look=(190, 8), time=6000, rain=1., world="lab"), "raindeck_top": dict(cam=(140, 47.6, 28.2), look=(180, 30), time=6000, rain=1., world="lab"),
    **{f"drawn{k}": dict(cam=(93 + k * 6, 71.4, 144.2), look=(180, 4), time=3500, world="lab") for k in range(4)}, "lamps": dict(cam=(130, 71.4, 144.2), look=(180, 4), time=3500, world="lab"), "lamps_night": dict(cam=(130, 71.4, 144.2), look=(180, 4), time=17000, world="lab"),
    "trees": dict(cam=(31.5, 25.2, 46.5), look=(180, -6), time=3500, world="grove"), "tree_cherry": dict(cam=(45.0, 23.8, 38.5), look=(160, -32), time=3500, world="grove"), "flowers": dict(cam=(30, 25.4, 49.5), look=(180, 34), time=3500, world="grove", walker=lambda t: (25.5 + 3.2 * t, 23.62, 45.3)), "marble": dict(cam=(10.5, 24.4, 54.5), look=(180, 8), time=3500, world="grove"), "marble_near": dict(cam=(8.0, 24.0, 49.6), look=(196, 6), time=3500, world="grove"), "spikes": dict(cam=(48.5, 24.6, 56.0), look=(186, 14), time=3500, world="grove"), "spikes_near": dict(cam=(46.4, 23.9, 53.6), look=(172, 14), time=3500, world="grove"), "dripcone": dict(cam=(49.5, 24.6, 63.0), look=(180, -14), time=9000, world="grove"), "sand_near": dict(cam=(32.0, 23.9, 57.6), look=(150, 50), time=2600, world="grove", drive=(3.0, 0, 0), trail=(0.0, 0.28, 1.6)), "sand_trail": dict(cam=(27.0, 24.4, 57.0), look=(270, 30), time=2600, world="grove", drive=(3.0, 0, 0), trail=(-4.5, 0.78, 0.0)), "sand_noon": dict(cam=(27.0, 24.4, 57.0), look=(270, 30), time=7800, world="grove", drive=(3.0, 0, 0), trail=(-4.5, 0.78, 0.0)), "gravel_trail": dict(cam=(35.0, 24.2, 57.0), look=(270, 36), time=7800, world="grove", drive=(3.0, 0, 0), trail=(-4.0, 0.58, 0.0)), "plant_near": dict(cam=(29.6, 23.0, 46.3), look=(188, 10), time=6500, world="grove"), "small_trees": dict(cam=(53.5, 24.2, 46.0), look=(180, -14), time=9500, world="grove"), "snow_walk": dict(cam=(25.0, 24.6, 57.6), look=(150, 46), time=2600, world="grove", drive=(3.0, 0, 0), trail=(0.0, 0.605, 1.6)), "ore_spikes": dict(cam=(46.6, 23.6, 53.4), look=(168, 8), time=9500, world="grove"), "sand_walk": dict(cam=(32.0, 25.0, 59.0), look=(180, 46), time=2600, world="grove", drive=(3.0, 0, 0), trail=(0.0, 1.38, 3.0)), "campfire": dict(cam=(11.0, 23.6, 41.6), look=(180, 12), time=13200, world="grove", parts="smoke"), "autumn_floor": dict(cam=(21.5, 24.0, 35.5), look=(190, 26), time=3500, world="grove"), "summer_night": dict(cam=(31, 24.0, 44), look=(180, 4), time=17800, world="grove"), "winter_rain": dict(cam=(31.5, 24.2, 44.5), look=(180, 2), time=4000, rain=1., world="grove"), "campfire_turn": dict(cam=(13.3, 23.5, 40.0), look=(202, 24), time=5000, world="grove"), "campfire_side": dict(cam=(10.7, 23.5, 38.5), look=(270, 24), time=5000, world="grove"), "campfire_top": dict(cam=(12.5, 24.9, 39.2), look=(180, 66), time=5000, world="grove"), "campfire_near": dict(cam=(12.9, 23.5, 40.3), look=(192, 24), time=12700, world="grove"), "flames": dict(cam=(12.4, 23.9, 42.6), look=(180, 14), time=5000, world="grove", parts="flames"), "campfire_day": dict(cam=(12.4, 23.5, 40.6), look=(180, 14), time=5000, world="grove", parts="smoke"), "firework": dict(cam=(31, 24.5, 52), look=(180, -24), time=17500, world="grove", parts="firework"), "show1": dict(cam=(22, 24.5, 56), look=(180, -28), time=17500, world="grove", parts="show1", fov=52), "show3": dict(cam=(22, 24.5, 56), look=(180, -26), time=17500, world="grove", parts="show3", fov=52), "show_in": dict(cam=(22, 46, 14), look=(180, -10), time=17500, world="grove", parts="show3", fov=70), "show2": dict(cam=(22, 24.5, 56), look=(180, -26), time=17500, world="grove", parts="show2", fov=52), "tree_top": dict(cam=(20.5, 33.2, 34.0), look=(170, 48), time=3500, world="grove"), "tree_edge": dict(cam=(25.6, 29.6, 36.4), look=(152, 12), time=3500, world="grove"), "tree_in": dict(cam=(22.3, 26.9, 33.6), look=(150, -20), time=3500, world="grove"), "tree_oak": dict(cam=(22.5, 23.8, 38.0), look=(170, -30), time=9500, world="grove"), "tree_spruce": dict(cam=(33.5, 24.5, 38.5), look=(168, -18), time=3500, world="grove"), "tree_night": dict(cam=(45.0, 23.8, 38.5), look=(160, -32), time=17000, world="grove", held=14),
    "leaves_near": dict(cam=(144.5, 71.2, 145.6), look=(180, 6), time=3500, world="lab"), "leaves_low": dict(cam=(141.5, 69.8, 143.4), look=(190, -8), time=3500, world="lab"), "wool_near": dict(cam=(116.2, 71.1, 142.4), look=(184, 4), time=3500, world="lab"), "drawn_side": dict(cam=(95.6, 72.6, 142.0), look=(140, 26), time=3000, world="lab"),
    "marble_far": dict(cam=(10.5, 26.0, 62.0), look=(180, 8), time=3500, world="grove", fov=32), "gems_far": dict(cam=(34, 43.5, 92), look=(180, 3), time=3800, world="lab", fov=34), "gems_near": dict(cam=(34, 42.2, 69), look=(180, 1), time=3800, world="lab"),
    # the same wall from two places a hair apart, on both sides of a 128 block border
    **{f"seam{k}{s}": dict(cam=(x + d, y + d, z), look=(180, 6), time=3500, world="lab", shift=(128 - x, 128 - y, 0)) for k, (x, y, z) in enumerate(((8, 61.6, 145.5), (16, 61.6, 145.5), (24, 61.6, 145.5), (32, 61.6, 145.5), (97, 71.2, 144.5), (105, 71.2, 144.5), (113, 71.2, 144.5), (126, 71.2, 144.5), (25, 41.6, 64.5), (35, 41.6, 64.5), (45, 41.6, 64.5), (105, 63.2, 82), (117, 63.2, 82), (42, 61.6, 144), (52, 61.6, 144))) for s, d in (("a", -.0002), ("b", .0002))},
    "end_hole": dict(cam=(80, 68, 46), look=(0, -30), dim="world1", fog=(.02, .01, .03), eye=0, fov=60),
    "camp": dict(cam=(13.5, 11.9, 16.2), look=(180, 16), time=4000, world="yard"), "camp_east": dict(cam=(18.6, 11.5, 14.6), look=(130, 16), time=4000, world="yard"), "camp_top": dict(cam=(13.5, 13.8, 13.4), look=(180, 74), time=4000, world="yard"), "camp_night": dict(cam=(13.5, 11.9, 16.2), look=(180, 16), time=18000, world="yard"), "camp_off": dict(cam=(16.9, 11.0, 14.0), look=(170, 14), time=4000, world="yard"),
    "spires": dict(cam=(10, 14, 21.5), look=(180, 0), time=4000, world="spires"), "spires_su": dict(cam=(24, 14, 21.5), look=(180, 0), time=4000, world="spires"), "spires_ic": dict(cam=(38, 14, 21.5), look=(180, 0), time=4000, world="spires"), "spires_near": dict(cam=(12.6, 12.2, 14.2), look=(176, 2), time=4000, world="spires"), "spires_side": dict(cam=(18.0, 12.4, 13.0), look=(110, 4), time=4000, world="spires"), "spires_su_near": dict(cam=(26.6, 12.2, 14.2), look=(176, 2), time=4000, world="spires"), "spires_ic_near": dict(cam=(40.6, 12.2, 14.2), look=(176, 2), time=4000, world="spires"),
    "buds": dict(cam=(27.4, 11.5, 15.4), look=(180, 14), time=4000, world="yard"), "buds_side": dict(cam=(32.6, 11.8, 14.4), look=(130, 18), time=4000, world="yard"), "buds_top": dict(cam=(29.6, 13.2, 13.2), look=(150, 64), time=4000, world="yard"), "bunch": dict(cam=(35.8, 13.0, 15.4), look=(168, 4), time=4000, world="yard"), "bunch_low": dict(cam=(38.0, 11.2, 14.6), look=(135, -14), time=4000, world="yard"),
    "fire_near": dict(cam=(10.5, 11.0, 14.1), look=(180, 12), time=4000, world="yard"), "fire_east": dict(cam=(12.2, 11.2, 12.9), look=(102, 16), time=4000, world="yard"), "fire_night": dict(cam=(10.5, 11.0, 14.1), look=(180, 12), time=18000, world="yard"), "fire_top": dict(cam=(10.9, 13.2, 12.9), look=(140, 76), time=4000, world="yard"),
    "bud_near": dict(cam=(30.9, 11.0, 14.0), look=(168, 14), time=4000, world="yard"), "bud_near2": dict(cam=(31.9, 11.4, 13.4), look=(122, 30), time=4000, world="yard"), "bud_dusk": dict(cam=(30.9, 11.0, 14.0), look=(168, 14), time=12400, world="yard"),
    "spring": dict(cam=(56.5, 14.5, 18.0), look=(180, 40), time=4000, world="yard"), "spring_low": dict(cam=(59.5, 11.8, 16.5), look=(140, 14), time=4000, world="yard"), "spring_top": dict(cam=(55.5, 16.5, 12.6), look=(180, 85), time=4000, world="yard"),
    "lava": dict(cam=(45.5, 14.5, 17.5), look=(180, 40), time=4000, world="yard"), "lava_low": dict(cam=(47.0, 11.2, 16.5), look=(160, 8), time=4000, world="yard"), "lava_night": dict(cam=(45.5, 13.5, 17.5), look=(180, 30), time=18000, world="yard"),
    "sponge_near": dict(cam=(6.6, 11.8, 32.3), look=(206, 8), time=4000, world="yard"), "sponge_low": dict(cam=(7.4, 11.6, 32.4), look=(150, 10), time=9500, world="yard"),
    "sponge": dict(cam=(6.8, 11.9, 34.0), look=(180, 8), time=4000, world="yard"), "copper": dict(cam=(18.0, 12.4, 36.2), look=(180, 4), time=4000, world="yard"), "copper_near": dict(cam=(21.0, 11.8, 32.6), look=(200, 6), time=4000, world="yard"), "copper_side": dict(cam=(9.6, 12.2, 33.4), look=(235, 10), time=9000, world="yard"), "metal3": dict(cam=(28.0, 11.8, 35.0), look=(180, 2), time=4000, world="yard"), "gems3": dict(cam=(42.0, 12.4, 38.0), look=(180, 2), time=4000, world="yard"),
    "borders_near": dict(cam=(43.0, 12.4, 53.5), look=(200, 42), time=4000, world="yard"), "beds": dict(cam=(17.0, 17.5, 61.0), look=(180, -1), time=4000, world="yard"), "beds_near": dict(cam=(20.5, 19.4, 55.0), look=(190, 0), time=4000, world="yard"), "borders": dict(cam=(44.0, 14.5, 61.0), look=(180, 38), time=4000, world="yard"),
}
for _n, _s in (("dh_noon", dict(cam=(112, 118, 112), look=(-60, 12), time=4500)), ("dh_lake", dict(cam=(112, 65.2, 80), look=(160, 2), time=3500)), ("dh_dusk", dict(cam=(112, 96, 112), look=(88, 4), time=12000)),
    ("dh_fly", dict(cam=(112, 260, 112), look=(-100, 24), time=7000)), ("dh_night", dict(cam=(112, 96, 112), look=(20, 2), time=17000)), ("dh_beam", dict(cam=(112, 96, 112), look=(20, -10), time=4500, beams=1)), ("dh_beam_night", dict(cam=(112, 96, 112), look=(20, -10), time=17000, beams=1)), ("dh_edge", dict(cam=(60, 78, 92), look=(-38, 8), time=4500))):
    SCENES[_n] = dict(_s, far=96., dh=True)
SHOW["show_sea"] = [((100, 84, 92), [("large", (0xF2BF33,), (), 0, 0)]), ((96, 84, 118), [("small", (0xE62620,), (), 0, 0)]), ((92, 84, 68), [("star", (0x4073FF,), (), 0, 0)])]
SCENES["sea_show"] = dict(cam=(150, 65.4, 92), look=(88, -8), fov=82, time=17500, parts="show_sea", fly=30); SCENES["sea_day"] = dict(SCENES["sea_show"], time=5000); SCENES["sea_land"] = dict(cam=(112, 72, 122), look=(118, 10), fov=80, time=17500, parts="show_sea", fly=30); SCENES["fly_ground"] = dict(SCENES["show1"], cam=(22, 27, 40), look=(180, 6), fov=85, fly=30); SCENES["dh_show"] = dict(SCENES["sea_show"], cam=(170, 80, 92), look=(88, -4), far=96., dh=True); SCENES["sea_down"] = dict(SCENES["sea_show"], look=(88, 24)); SCENES["sea_aurora"] = dict(cam=(150, 65.4, 92), look=(88, -4), fov=82, time=17500, snowy=1.)
for _n, _k in (("fly", "show1"), ("fly2", "show2"), ("fly3", "show3")): SCENES[_n] = dict(SCENES["show1"], cam=(22, 26.5, 66), look=(180, -20), fov=62, parts=_k, fly=30)          # with the way up
for _n in ["show4"] + ["show_" + k for k in STARS]: SCENES[_n] = dict(SCENES["show1"], look=(182, -34), parts=_n)
SCENES["dh_flat"] = dict(cam=(112, 30, 112), look=(40, 14), time=10600, far=96., dh=True, world="flat")
SCENES["dh_flat_noon"] = dict(SCENES["dh_flat"], time=5000)
def parse(v): return True if v == "on" else False if v == "off" else v
def main():
    a = argparse.ArgumentParser(); a.add_argument("scenes", nargs="*"); a.add_argument("--check", action="store_true"); a.add_argument("--matrix", action="store_true", help="compile with every option toggled"); a.add_argument("--size", default="1280x720"); a.add_argument("--frames", type=int, default=64)
    a.add_argument("--flicker", action="store_true", help="static camera: share of pixels that keep changing over the last 24 frames")
    a.add_argument("-D", action="append", default=[], metavar="OPT=VAL"); a.add_argument("--pack", help="folder of an extracted resource pack whose block textures replace the drawn ones"); a.add_argument("--suffix", default=""); a.add_argument("--times", action="store_true"); a.add_argument("--last", action="store_true", help="time only the final frame, e.g. the cost of a fast turn"); a.add_argument("--move", type=float, default=0); a.add_argument("--turn", type=float, default=0, help="degrees per frame"); a.add_argument("--fps", type=float, default=60); a.add_argument("--film", type=int, default=0, help="save a sheet with every n-th frame"); a.add_argument("--box", help="part of the picture for the film: left,top,right,bottom"); a.add_argument("--zoom", type=float, default=0, help="fov change per frame")
    a = a.parse_args(); print(*load(), sep=" | "); opts = dict((k, parse(v)) for k, v in (d.split("=", 1) for d in a.D)); w, h = map(int, a.size.split("x"))
    gl.PatchParameteri(0x8E72, 3)
    if opts.get("VULKAN"): gl.ProvokingVertex(0x8E4D)            # flat values come from the first vertex of a triangle, not from the last
    if a.matrix:
        st = (SH / "lib/settings.glsl").read_text(); n = 0
        tog = [(m[2], m[1] == "//") for m in re.finditer(r"^(//)?#define (\w+)\s*$", st, re.M) if m[2] != "SETTINGS_GLSL"]
        val = [(m[1], v) for m in re.finditer(r"^#define (\w+) \S+ // \[(.+)\]", st, re.M) for v in {m[2].split()[0], m[2].split()[-1]}]
        for k, v in tog + val + [(None, None)]:
            o = {k: v} if k else {t: False for t, _ in tog}
            print("*", o if k else "all switches off", flush=True)
            for dh in (False, True):
                oo = dict(o, DISTANT_HORIZONS=dh)
                for p in programs("world0", oo): q = Program(p, "world0", oo, True); gl.DeleteProgram(q.id); n += 1
        return print(f"{n} program variants compiled")
    if a.check:
        n = 0
        for d in a.scenes or ("world0", "world-1", "world1"):
            for dh in (False, True):
                o = dict(opts, DISTANT_HORIZONS=dh)
                for p in programs(d, o): Program(p, d, o, True); n += 1
        return print(f"{n} programs compiled and linked")
    global PACK_DIR; PACK_DIR = a.pack
    OUT.mkdir(parents=True, exist_ok=True); worlds, r = {}, {}
    for n in a.scenes or SCENES:
        c = SCENES[n]; dim = c.get("dim", "world0"); dh = c.get("dh", False); d = (dim, dh, c.get("world", c.get("ice")))
        if d not in r:
            r[d] = Renderer(w, h, dim, dict(opts, DISTANT_HORIZONS=dh)); r[d].out = r[d].tex2d(w, h, 0x8058, 0x1908, 0x1401)
            t = time.time(); world = getattr(scene, c["world"])() if "world" in c else {"world0": scene.ice if c.get("ice") else scene.overworld, "world-1": scene.nether, "world1": scene.end}[dim](); r[d].set_world(world, dim == "world0")
            if dh: r[d].set_lods(world)
            r[d].viewsorted = r[d].mesh["translucent"]; print(dim, f"mesh {time.time()-t:.1f}s")
        R = r[d]; R.times = {}; R.only = a.frames - 1 if a.last else 0; R.frame = 0; R.zero(); [gl.ClearTexImage(t, 0, 0x1908, 0x1406, None) for t in R.fl + [R.wave, R.prints]]; gl.ClearTexImage(R.stir, 0, 0x8D94, 0x1405, None); gl.ClearTexImage(R.burst, 0, 0x8D94, 0x1404, None); gl.ClearTexImage(R.bmid, 0, 0x1908, 0x1406, None)
        for k in range(a.frames):
            cc = dict(c); cc["cam"] = tuple(np.array(c["cam"]) + np.array(c.get("drive", (0, 0, 0))) * (k - a.frames) / 60 + np.array((1, 0, .5)) * a.move * (k - a.frames)); cc["look"] = (c["look"][0] + a.turn * (k - a.frames), c["look"][1] + a.turn * .4 * (k - a.frames)); cc["fov"] = c.get("fov", 70) + a.zoom * (k - a.frames); R.render(cc, 1 / a.fps)
            if a.film and (a.frames - 1 - k) % a.film == 0: film = [] if k < a.film else film; film.append(Image.fromarray(R.read()).crop(a.box and tuple(map(int, a.box.split(",")))).resize((640, 360), Image.LANCZOS))
            if a.flicker and k >= a.frames - 24: seq = [] if k == a.frames - 24 else seq; seq.append(R.read().astype(np.float32).mean(-1))
        hdr = R.read(R.ct[0][R.cur[0]] if False else R.ct[5][R.cur[5]], raw=True)[..., :3]; ex = R.read(R.ct[9][R.cur[9]], raw=True)[5, 5, 3]
        Image.fromarray(R.read()).save(OUT / f"{n}{a.suffix}.png"); print(f"{n}: hdr mean {np.nanmean(hdr):.3f} max {np.nanmax(hdr):.1f} nan {int(np.isnan(hdr).sum())} exposure {ex:.3f}")
        if a.film:
            c4 = 4; sheet = Image.new("RGB", (640 * c4, 360 * -(-len(film) // c4))); [sheet.paste(f, (i % c4 * 640, i // c4 * 360)) for i, f in enumerate(film)]; sheet.save(OUT / f"{n}{a.suffix}_film.png")
        if a.flicker:
            sd = np.std(seq, 0); j = np.sqrt(np.mean(np.diff(seq, 2, 0) ** 2, 0)); print(f"  flicker: mean {sd.mean():.3f}, pixels with std>4: {(sd > 4).mean() * 100:.2f}%, >8: {(sd > 8).mean() * 100:.2f}%, jumps >4: {(j > 4).mean() * 100:.2f}%, >10: {(j > 10).mean() * 100:.2f}%"); Image.fromarray(np.clip(j * 12, 0, 255).astype(np.uint8)).save(OUT / f"{n}{a.suffix}_flicker.png")
        if str(c.get("parts", "")).startswith("show"): m = R.read(R.bmid, 64, 5, raw=True)[::-1]; b = R.read(R.bmid, 64, 16, raw=True)[::-1]; print("  shells, rockets, groups, pictures:", b[4, 10].astype(int), *[f"| {b[6, k, 3]:.0f} at {b[5, k, :3].round(1)} age {R.u['frameTimeCounter'] - b[5, k, 3]:.2f} of {b[8, k, 1]:.0f} flags {int(b[8, k, 3]) & 3} fades {b[7, k].round(2)}" for k in range(int(b[4, 10, 0]))]); print("  bursts:", *sorted(f"{'- small large star creeper burst other'.split()[int(m[2, i, 0] + .5)]}{' trail' * int(m[2, i, 2])}{' twinkle' * int(m[2, i, 3])} {m[2, i, 1]:.0f}/{m[0, i, 3]:.0f}{'' if i < 40 else ' fading'} |" for i in range(64) if m[0, i, 3] > .5))
        if "walker" in c: m = R.read(R.wave, 512, 256, raw=True); print(f"  ripples: height {m[..., 0].min():.3f}..{m[..., 0].max():.3f}, cover {m[..., 2].max():.2f}"); Image.fromarray(np.clip(128 + np.concatenate([m[..., 0] * 800, m[..., 2] * 120]), 0, 255).astype(np.uint8)).save(OUT / f"{n}{a.suffix}_map.png")
        if a.times: m = R.read(R.ct[4][R.cur[4]], 1024, 1032, raw=True)[::-1]; print("sun/amb:", *["(%.2f %.2f %.2f)" % tuple(m[1027, i, :3]) for i in range(8)]); print("sky el 2/20/60/90:", *["(%.2f %.2f %.2f)" % tuple(m[y * 2, 200, :3]) for y in (148, 188, 232, 254)])
        if a.times: print("  ".join(f"{k} {v:.2f}" for k, v in R.times.items()), "| total %.2f ms" % sum(R.times.values()))
if __name__ == "__main__": main()
