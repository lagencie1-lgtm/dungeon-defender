"""python scripts/closeup.py out.jpg W job.json : close pictures on one sheet (art/blender/closeup.py). In job.json a model is a key
(its mesh and paint as the cycles' trials use them) or [fbx, paint]; shots are [turn, pitch, zoom, x, z]."""
import json, os, re, subprocess, sys
from PIL import Image, ImageDraw
import cycle_trials as C
R = C.R.ROOT


def model(m):
    if isinstance(m, list):
        return m
    p = os.path.join(C.C, m + ".fbx")
    return [p if os.path.exists(p) else os.path.join(R, C.SOURCES[m][0]), os.path.join(R, C.paint_of(m))]


def sheet(out, w, jobs):
    rows = [[*model(j[0]), j[2] if len(j) > 2 else [1, 0, 0.6], j[1]] for j in jobs]
    t = os.path.join(R, "tools", "look", "closeup_%d.png" % os.getpid())
    json.dump(rows, open(t[:-4] + ".json", "w"))
    r = subprocess.run([C.R.P.BLENDER, "-b", "-P", os.path.join(R, "art", "blender", "closeup.py"), "--", t, str(w), t[:-4] + ".json"], capture_output=True, text=True, encoding="utf-8", errors="ignore")
    m = re.search(r"^TILES (.*)$", r.stdout, re.M)
    if not m:
        raise SystemExit(r.stdout[-900:] + r.stderr[-900:])
    tiles = json.loads(m[1]); cols = max(c for _, c, _ in tiles) + 1
    o = Image.new("RGB", (cols * w, len(rows) * w))
    for r, c, f in tiles:
        o.paste(Image.open(f).convert("RGB"), (c * w, r * w)); os.remove(f)
        if c == 0:
            ImageDraw.Draw(o).text((5, r * w + 4), str(jobs[r][0] if isinstance(jobs[r][0], str) else os.path.basename(jobs[r][0][0])), fill=(255, 255, 0))
    o.save(out, quality=90); print(out, o.size)


if __name__ == "__main__":
    sheet(sys.argv[1], int(sys.argv[2]), json.load(open(sys.argv[3])))
