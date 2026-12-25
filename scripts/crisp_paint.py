"""The colours of a repaint with the crisp strokes of the paint before it (both on the same texture map).
Wide areas take their colour from the new sheet; edges, rivets and cracks come from the old one. Where the new sheet shows
another drawing (a new sign on a banner) it stays as it is.
python scripts/crisp_paint.py old.png new.png out.png [--wide 7] [--keep 0.45]"""
import argparse

import numpy as np
from PIL import Image, ImageFilter

p = argparse.ArgumentParser()
p.add_argument("old"), p.add_argument("new"), p.add_argument("out")
p.add_argument("--wide", type=float, default=7)
p.add_argument("--keep", type=float, default=0.45, help="a difference in light above this is another drawing")
a = p.parse_args()
old = Image.open(a.old).convert("RGB")
new = Image.open(a.new).convert("RGB").resize(old.size, Image.LANCZOS)
f = lambda im: np.asarray(im).astype(float) / 255  # noqa: E731
light = lambda x: x @ np.array([0.3, 0.59, 0.11])  # noqa: E731


def soft(x, r):
    if x.ndim == 2:
        return f(Image.fromarray((np.clip(x, 0, 1) * 255).round().astype("uint8")).filter(ImageFilter.GaussianBlur(r)))
    return np.stack([soft(x[..., i], r) for i in range(3)], -1)


A, B = f(old), f(new)
la, lb = light(A), light(B)
wa, wb = soft(la, a.wide), soft(lb, a.wide)
ra, rb = np.log((la + 0.04) / (wa + 0.04)), np.log((lb + 0.04) / (wb + 0.04))       # strokes: how far a texel is from its surroundings
other = soft(np.clip(np.abs(ra - rb) / a.keep - 0.5, 0, 1), a.wide / 2)                # 0 the same drawing, 1 another one
other = np.clip(other * 2.2, 0, 1)
smooth = soft(B, 2.2)                                                                  # the new colour without its own blur and crumbs
step = np.exp(np.clip(ra, -1.1, 0.7)) * (wb + 0.04) / (light(smooth) + 0.04)
crisp = np.clip(smooth * step[..., None], 0, 1)
out = B * other[..., None] + crisp * (1 - other[..., None])
Image.fromarray((out * 255).round().astype("uint8")).save(a.out)
print("kept from the new drawing: %.0f %%" % (100 * other.mean()))
