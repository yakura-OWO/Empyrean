"""Final-frame cost of a still camera vs. fast turns (same final view), interleaved. python tools/preview/turncost.py rounds [render.py args]"""
import re, subprocess, sys
from pathlib import Path
best = {}
for _ in range(int(sys.argv[1])):
    for t in ("0", "3", "15", "60"):
        o = subprocess.run([sys.executable, str(Path(__file__).with_name("render.py")), "--times", "--last", "--suffix", "_ab", "--turn", t, *sys.argv[2:]], capture_output=True, text=True); sc = None
        if o.returncode: sys.exit(o.stdout[-1500:] + o.stderr[-1500:])
        for l in o.stdout.splitlines():
            if "hdr mean" in l: sc = l.split(":")[0]
            elif "| total" in l:
                d = best.setdefault((sc, t), {})
                for n, v in re.findall(r"(\w+) ([\d.]+)(?:  | \|)", l): d[n] = min(d.get(n, 99), float(v))
for (sc, t), d in sorted(best.items()): print(f"{sc:12} turn {t:>2}: total {sum(d.values()):5.2f}  " + "  ".join(f"{k} {d[k]:.2f}" for k in ("deferred", "deferred1", "deferred4", "composite1") if k in d))
