"""Awning colours for the 12 plaza stalls (Lemp 2026-12-13, pick B: one stall model, each stall its own awning colour).
The stall's paint (try 1, mv35r3) has teal and cream stripes; this repaints only the teal pixels (hue 150-215 degrees,
saturated) into each colour below, keeping their light and shade, and writes game/mv35r3_paint_<colour>.png.
Wood (hue ~25), stone, cream and the lantern glow are untouched. A sheet with every colour goes to
art/plaza/plaza_stall/colours_sheet.png.
  python art/plaza/stall_colours.py
"""
import colorsys
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, "plaza_stall", "game")
SRC = os.path.join(D, "mv35r3_paint.png")
# the colours (same as PlazaBuilder's AWNINGS; teal is the paint's own)
COLOURS = {
    "red": (222, 76, 66),
    "green": (96, 178, 84),
    "blue": (70, 128, 214),
    "purple": (150, 96, 206),
    "rose": (226, 98, 150),
}


def main():
    im = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32) / 255
    mx, mn = im.max(2), im.min(2)
    v = mx
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    # soft mask: teal hue band, feathered 12 degrees, and enough colour to not be cream/grey
    band = np.clip(1 - np.maximum(0, np.maximum(150 - h, h - 215)) / 12, 0, 1)
    mask = band * np.clip((s - 0.10) / 0.10, 0, 1)
    core = (mask > 0.9) & (v > 0.45)
    ms, mv = s[core].mean(), v[core].mean()
    print("teal pixels", int((mask > 0.5).sum()), "mean s/v", round(float(ms), 2), round(float(mv), 2))
    tiles = [Image.fromarray((im * 255).astype(np.uint8)).resize((256, 256))]
    for name, rgb in COLOURS.items():
        th, ts, tv = colorsys.rgb_to_hsv(*(c / 255 for c in rgb))
        ns = np.clip(s * ts / ms, 0, 1)
        nv = np.clip(v * tv / mv, 0, 1)
        hh = th * 6
        i = int(hh) % 6
        f = hh - int(hh)
        p, q, t = nv * (1 - ns), nv * (1 - ns * f), nv * (1 - ns * (1 - f))
        rgbs = [(nv, t, p), (q, nv, p), (p, nv, t), (p, q, nv), (t, p, nv), (nv, p, q)][i]
        new = np.stack(rgbs, 2)
        out = im * (1 - mask[..., None]) + new * mask[..., None]
        img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
        img.save(os.path.join(D, f"mv35r3_paint_{name}.png"))
        tiles.append(img.resize((256, 256)))
        print("wrote", name)
    sheet = Image.new("RGB", (256 * len(tiles), 256))
    for k, t in enumerate(tiles):
        sheet.paste(t, (256 * k, 0))
    sheet.save(os.path.join(HERE, "plaza_stall", "colours_sheet.png"))


if __name__ == "__main__":
    main()
