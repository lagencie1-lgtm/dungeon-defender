"""New colours for a paint whose strokes are good: inside a box of the model, one range of colours becomes another.
Nothing is painted anew, so every edge, rivet and shingle keeps its crisp stroke.
python scripts/recolour.py model.fbx paint.png out.png rules.json
rules: [{"box": [x0, x1, y0, y1, z0, z1] (shares of the bounding box, front is low y), "hue": [from, to] (degrees),
         "not": [boxes left as they are], "sat": [from, to], "to": new middle hue, "keep": share of the old spread of hue, "s": [times, plus], "v": [times, plus]}]"""
import colorsys, json, subprocess, sys, tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
ROOT = Path(__file__).resolve().parents[1]
model, paint, out, rules = sys.argv[1:5]
tmp = Path(tempfile.mkdtemp()) / "pieces.json"
subprocess.run([BLENDER, "-b", "-P", str(ROOT / "art/blender/piece_uv.py"), "--", model, str(tmp)], check=True, stdout=subprocess.DEVNULL)
faces = [(t, c) for p in json.loads(tmp.read_text()) for t, c in zip(p["uv"], p["at"])]
im = Image.open(paint).convert("RGB")
w, h = im.size
hsv = np.asarray(im.convert("HSV")).astype(float) / 255
H, S, V = hsv[..., 0] * 360, hsv[..., 1], hsv[..., 2]


def edge(x, lo, hi, soft):          # 1 inside lo..hi, falling to 0 over `soft` outside it
    return np.clip(1 - np.maximum(np.maximum(lo - x, x - hi), 0) / soft, 0, 1)


res = np.asarray(im).astype(float)
for r in json.loads(Path(rules).read_text()):
    b, yes, no = r["box"], Image.new("L", im.size), Image.new("L", im.size)
    for t, c in faces:
        at = lambda q: all(q[2 * i] <= c[i] <= q[2 * i + 1] for i in range(3))  # noqa: E731, B023
        inside = at(b) and not any(at(q) for q in r.get("not", []))
        ImageDraw.Draw(yes if inside else no).polygon([(u * w, (1 - v) * h) for u, v in t], fill=255, outline=255)
    m = np.asarray(yes.filter(ImageFilter.MaxFilter(9))) > 0
    m &= ~((np.asarray(no) > 0) & (np.asarray(yes) == 0))
    mid = sum(r["hue"]) / 2
    d = (H - mid + 180) % 360 - 180
    take = m * edge(d, r["hue"][0] - mid, r["hue"][1] - mid, 6) * edge(S, *r["sat"], 0.06)
    take = np.asarray(Image.fromarray((take * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.8))).astype(float)[..., None] / 255
    new = np.stack([(r["to"] + d * r.get("keep", 0.5)) % 360 / 360, np.clip(S * r["s"][0] + r["s"][1], 0, 1), np.clip(V * r["v"][0] + r["v"][1], 0, 1)], -1)
    new = np.asarray(Image.fromarray((new * 255).round().astype("uint8"), "HSV").convert("RGB")).astype(float)
    res = res * (1 - take) + new * take
    print(r["box"], "recoloured", int(take.sum()), "of", int(m.sum()), "texels")
Image.fromarray(res.round().astype("uint8")).save(out)
