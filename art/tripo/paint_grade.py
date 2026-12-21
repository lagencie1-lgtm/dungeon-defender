"""TRIED 2026-12-20, NOT IN THE GAME: on the grey renders the graded looks were clearly better, in the game on the phone
Astra scored them 21.9 of 40 against 22.3 with the model's own paint (docs/tower-pipeline.md). Kept as a tool.

Colour pass on a Tripo look's paint (Lemp 2026-12-20, "Go" on Astra's repeated notes: gold reads as dull orange
clay, the timber has no dark shadows, the cool colours are muddy). Measured first: against its own concept painting a
Tripo paint is darker in the light colours (gold and cream V 0.55-0.62, painting 0.79-0.92) and more saturated in
the dark browns (S 0.9, painting 0.65), so wood and gold run together into one orange.

What the pass does, per pixel, by hue (soft edges between the bands, nothing is masked by hand):
  wood (hue 14-26)       less saturated, darker in the shadows, a touch redder: it stops glowing orange
  gold, cream (26-52)    lighter, pulled toward yellow (hue 44); the lightest spots lose saturation: pale highlights
  green, turquoise, blue lighter and more saturated: the wind ribbon, leaves and thorn balls stand out
  red                    a little lighter and fuller
The first run keeps the model's own paint as game/<label>_paint_src.png and always grades from it, so running it
again with other numbers never stacks. It writes game/<label>_paint.png (what game_upload.py uploads) and the
1024 copy.
  python art/tripo/paint_grade.py tower_gale_l3 [more ids]     grade
  python art/tripo/paint_grade.py --undo tower_gale_l3         put the model's own paint back
"""
import os
import shutil
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
STRENGTH = float(os.environ.get("GRADE", "1"))   # 0 = no change, 1 = the pass as measured


def to_hsv(a):
    mx, mn = a.max(-1), a.min(-1)
    d = mx - mn
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.zeros_like(mx)
    k = d > 1e-6
    i = k & (mx == r)
    h[i] = ((g - b)[i] / d[i]) % 6
    i = k & (mx == g) & (mx != r)
    h[i] = (b - r)[i] / d[i] + 2
    i = k & (mx == b) & (mx != r) & (mx != g)
    h[i] = (r - g)[i] / d[i] + 4
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h * 60, s, mx


def to_rgb(h, s, v):
    h6 = (h % 360) / 60
    c = v * s
    x = c * (1 - np.abs(h6 % 2 - 1))
    z = np.zeros_like(c)
    i = np.floor(h6).astype(int) % 6
    r = np.choose(i, [c, x, z, z, x, c])
    g = np.choose(i, [x, c, c, x, z, z])
    b = np.choose(i, [z, z, x, c, c, x])
    m = v - c
    return np.stack([r + m, g + m, b + m], -1)


def band(h, lo, hi, soft=6.0):
    """1 inside lo..hi degrees, falling to 0 over `soft` degrees outside"""
    up = np.clip((h - (lo - soft)) / soft, 0, 1)
    down = np.clip(((hi + soft) - h) / soft, 0, 1)
    return up * down


def grade(rgb):
    h, s, v = to_hsv(rgb)
    k = STRENGTH
    # only real colour moves: grey stone and black lines stay
    colour = np.clip((s - 0.12) / 0.15, 0, 1)
    wood = band(h, 14, 24, 4) * colour   # (from 14: the Guard Post's red roof, hue 0-12, went pink at 6)
    gold = band(h, 30, 52) * colour
    cool = band(h, 62, 300, 8) * colour
    red = (band(h, 336, 360, 8) + band(h, 0, 9, 4)).clip(0, 1) * colour
    # wood: S down, shadows deeper (a curve around V 0.45), hue 2 degrees toward red
    s2 = s * (1 - 0.22 * k * wood)
    v_wood = v * (0.72 + 0.28 * np.clip(v / 0.7, 0, 1))   # (x0.80 at V 0.2, x0.90 at 0.45, as painted from 0.7)
    v2 = v + (v_wood - v) * wood * k
    h2 = h - 2 * k * wood
    # gold and cream: lighter, toward hue 44, pale highlights
    v_gold = v ** 0.72
    v2 = v2 + (v_gold - v) * gold * k
    h2 = h2 + (44 - h) * 0.45 * gold * k
    s2 = s2 * (1 - 0.25 * k * gold * np.clip((v_gold - 0.82) / 0.18, 0, 1))
    # cool colours: lighter and fuller
    v_cool = v ** 0.75
    v2 = v2 + (v_cool - v) * cool * k
    s2 = s2 * (1 + 0.28 * k * cool)
    # red: a little lighter and fuller
    v2 = v2 + (v ** 0.9 - v) * red * k
    s2 = s2 * (1 + 0.06 * k * red)
    return to_rgb(h2, np.clip(s2, 0, 1), np.clip(v2, 0, 1))


def paths(id):
    g = os.path.join(HERE, id, "game")
    label = "img" if id == "tower_frost_l2" else "tripo"
    return (os.path.join(g, label + "_paint.png"), os.path.join(g, label + "_paint_src.png"),
            os.path.join(g, label + "_paint_1024.png"))


def main():
    args = sys.argv[1:]
    undo = "--undo" in args
    for id in [a for a in args if not a.startswith("--")]:
        paint, src, small = paths(id)
        if undo:
            if os.path.exists(src):
                shutil.copyfile(src, paint)
                Image.open(paint).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
                print("undone", id)
            continue
        if not os.path.exists(src):
            shutil.copyfile(paint, src)
        im = Image.open(src)
        alpha = im.getchannel("A") if im.mode == "RGBA" else None
        a = np.asarray(im.convert("RGB")).astype(np.float32) / 255
        out = np.empty_like(a)
        for y in range(0, a.shape[0], 512):   # (in strips: a 4096 paint in one piece needs gigabytes)
            out[y:y + 512] = grade(a[y:y + 512])
        res = Image.fromarray((out * 255 + 0.5).clip(0, 255).astype(np.uint8), "RGB")
        if alpha is not None:
            res.putalpha(alpha)
        res.save(paint)
        res.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
        with open(os.path.join(HERE, id, "log.md"), "a", encoding="utf-8") as f:
            f.write("- colour pass (art/tripo/paint_grade.py, strength %s) on the model's paint; its own paint is "
                    "game/%s\n" % (STRENGTH, os.path.basename(src)))
        print("graded", id, flush=True)


if __name__ == "__main__":
    main()
