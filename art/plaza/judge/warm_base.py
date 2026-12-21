"""Warms the new lectern's cold grey stone base to the live lectern's sandstone, by hand (no Codex; Lemp's go via the
coordinator 2026-12-17). Mask: texels of faces in the bottom part of the model (uv_faces.py) that are grey (low
saturation, light); each keeps its own light and shade, coloured like the sandstone sampled from the live paint.
  python art/plaza/judge/warm_base.py <faces.json> <paint in> <paint out> <live paint> <live faces.json>
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw

BASE = 0.24  # the stone base reaches about a quarter of the height


def mask_for(faces_json, size):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    for z, uv in json.load(open(faces_json)):
        if z < BASE:
            d.polygon([(u * size, (1 - v) * size) for u, v in uv], fill=255)
    return np.asarray(m) > 0


def hsv(a):
    mx, mn = a.max(2), a.min(2)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return s, mx


faces, src, dst, live, live_faces = sys.argv[1:6]
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
s, v = hsv(im)
low = mask_for(faces, im.shape[0])
stone = low & (s < 0.2) & (v > 0.25)
# the live sandstone: light, warm texels of the live model's low faces
li = np.asarray(Image.open(live).convert("RGB")).astype(np.float32) / 255
ls, lv = hsv(li)
lm = mask_for(live_faces, li.shape[0]) & (lv > 0.55) & (ls > 0.15) & (ls < 0.55) & (li[..., 0] > li[..., 2])
target = np.median(li[lm], axis=0)
mean_v = v[stone].mean()
k = np.clip(v / mean_v, 0.5, 1.25)[..., None]
new = np.clip(target[None, None, :] * k, 0, 1)
# soften the mask edge a little so no hard seam shows
soft = np.asarray(Image.fromarray((stone * 255).astype(np.uint8)).filter(__import__("PIL.ImageFilter", fromlist=["x"]).GaussianBlur(1.5))) / 255.0
out = im * (1 - soft[..., None]) + new * soft[..., None]
Image.fromarray((out * 255).astype(np.uint8)).save(dst)
print("stone texels", int(stone.sum()), "live sandstone", [round(float(c) * 255) for c in target])
