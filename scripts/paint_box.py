"""Puts one paint over another inside a box of the model, for a sign that a repaint smeared.
python scripts/paint_box.py model.fbx under.png over.png out.png x0 x1 y0 y1 z0 z1      (shares of the bounding box, front is low y)"""
import json, subprocess, sys, tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
ROOT = Path(__file__).resolve().parents[1]
model, under, over, out = sys.argv[1:5]
box = [float(x) for x in sys.argv[5:11]]
tmp = Path(tempfile.mkdtemp()) / "pieces.json"
subprocess.run([BLENDER, "-b", "-P", str(ROOT / "art/blender/piece_uv.py"), "--", model, str(tmp)],
               check=True, stdout=subprocess.DEVNULL)
a = Image.open(under).convert("RGB")
b = Image.open(over).convert("RGB").resize(a.size, Image.LANCZOS)
w, h = a.size
yes, no = Image.new("L", a.size), Image.new("L", a.size)
n = 0
for p in json.loads(tmp.read_text()):
    for t, c in zip(p["uv"], p["at"]):
        inside = all(box[2 * i] <= c[i] <= box[2 * i + 1] for i in range(3))
        n += inside
        ImageDraw.Draw(yes if inside else no).polygon([(u * w, (1 - v) * h) for u, v in t], fill=255, outline=255)
# A few texels past the edge as well, but never onto a face that stays as it is.
m = np.asarray(yes.filter(ImageFilter.MaxFilter(9))).astype(float) / 255
m = np.where((np.asarray(no) > 0) & (np.asarray(yes) == 0), 0, m)[..., None]
Image.fromarray((np.asarray(a) * (1 - m) + np.asarray(b) * m).round().astype("uint8")).save(out)
print(n, "faces painted over,", int(m.sum()), "texels")
