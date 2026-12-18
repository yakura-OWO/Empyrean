"""A/B timing of two checkouts, interleaved so background GPU load hits both alike.
python tools/preview/compare.py OLD_ROOT rounds [render.py args]"""
import re, subprocess, sys
from pathlib import Path
new = Path(__file__).resolve().parents[2]; roots = {"old": Path(sys.argv[1]), "new": new}; best = {"old": {}, "new": {}}
for _ in range(int(sys.argv[2])):
    for k, r in roots.items():
        o = subprocess.run([sys.executable, str(r / "tools/preview/render.py"), "--times", "--suffix", "_ab", *sys.argv[3:]], capture_output=True, text=True); sc = None
        if o.returncode: sys.exit(k + o.stdout[-1500:] + o.stderr[-1500:])
        for l in o.stdout.splitlines():
            if "hdr mean" in l: sc = l.split(":")[0]
            elif "| total" in l:
                for n, v in re.findall(r"(\w+) ([\d.]+)(?:  | \|)", l): d = best[k].setdefault(sc, {}); d[n] = min(d.get(n, 99), float(v))
for sc in best["old"]:
    a, b = best["old"][sc], best["new"][sc]; ta, tb = sum(a.values()), sum(b.values())
    print(f"{sc}: {ta:.2f} -> {tb:.2f} ms ({(tb/ta-1)*100:+.0f}%)  " + "  ".join(f"{n} {a[n]:.2f}>{b[n]:.2f}" for n in a if abs(a[n] - b[n]) > .06))
