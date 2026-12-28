"""Builds build/Empyrean.zip. Run: python tools/package.py"""
import zipfile
from pathlib import Path
R = Path(__file__).resolve().parent.parent; out = R / "build" / "Empyrean.zip"; out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for p in sorted((R / "shaders").rglob("*")):
        if p.is_file(): z.write(p, p.relative_to(R).as_posix())
    for n in ("README.md", "README.zh-CN.md", "README.zh-TW.md", "LICENSE", "THIRD_PARTY_LICENSES.md"): z.write(R / n, n)
print(out, f"{out.stat().st_size / 1e6:.1f} MB")
