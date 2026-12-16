"""python tools/preview/sheet.py out.jpg cols scene..."""
import sys
from pathlib import Path
from PIL import Image
D = Path(__file__).resolve().parents[2] / "build" / "preview"
c = int(sys.argv[2]); ims = [Image.open(D / f"{n}.png").convert("RGB") for n in sys.argv[3:]]; w, h = ims[0].size
s = Image.new("RGB", (w * c, h * -(-len(ims) // c)))
for k, i in enumerate(ims): s.paste(i.resize((w, h)), (k % c * w, k // c * h))
s.save(D / sys.argv[1], quality=90)
