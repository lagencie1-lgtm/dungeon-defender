"""Takes the patchwork out of a repaint: every loose stone of a model gets the same step from the old paint to the new.
python scripts/even_pieces.py model.fbx old.png new.png out.png
The new paint keeps its own strokes; only the mean colour of each piece moves. Green (moss, leaves) stays as painted."""
import json, subprocess, sys, tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
ROOT = Path(__file__).resolve().parents[1]
model, old, new, out = sys.argv[1:5]
tmp = Path(tempfile.mkdtemp()) / "pieces.json"
subprocess.run([BLENDER, "-b", "-P", str(ROOT / "art/blender/piece_uv.py"), "--", model, str(tmp)],
               check=True, stdout=subprocess.DEVNULL)
pieces = json.loads(tmp.read_text())
a = np.asarray(Image.open(old).convert("RGB")).astype(float) / 255
b = np.asarray(Image.open(new).convert("RGB")).astype(float) / 255
h, w = b.shape[:2]
if a.shape != b.shape:
    a = np.asarray(Image.open(old).convert("RGB").resize((w, h))).astype(float) / 255
green = lambda p: p[..., 1] > p[..., 0] * 1.02
stone = ~(green(a) | green(b))


def drawn(tris):
    im = Image.new("L", (w, h))
    d = ImageDraw.Draw(im)
    for t in tris:
        d.polygon([(u * w, (1 - v) * h) for u, v in t], fill=255, outline=255)
    return np.asarray(im) > 0


masks = [drawn(p["uv"]) for p in pieces]
# Only the faces that look sideways count for the mean: the joints between two stones are never seen.
sides = [drawn([t for t, s in zip(p["uv"], p["side"]) if s]) for p in pieces]
seen = np.any(sides, axis=0) & stone
whole = b[seen].mean(0) / a[seen].mean(0)
gain = np.ones_like(b)
for p, m, side in zip(pieces, masks, sides):
    s = side & stone
    if s.sum() < 200 or (m & stone).sum() < 0.4 * m.sum():
        continue
    want = a[s].mean(0) * whole
    g = want / b[s].mean(0)
    print("%-28s %6d texels, moved by %s" % (p["centre"], s.sum(), np.round(g, 2)))
    # The border of an island is padded with its own colours, so the step reaches a few texels past it.
    wide = m
    for _ in range(4):
        q = wide.copy()
        q[1:] |= wide[:-1]; q[:-1] |= wide[1:]; q[:, 1:] |= wide[:, :-1]; q[:, :-1] |= wide[:, 1:]
        wide = q
    others = np.any([x for x in masks if x is not m], axis=0)
    gain[wide & ~(others & ~m) & ~green(b)] = g
Image.fromarray((np.clip(b * gain, 0, 1) * 255 + 0.5).astype("uint8")).save(out)
