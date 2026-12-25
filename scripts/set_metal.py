"""One silver and one plate colour for a whole armour set (2026-12-25: every piece was painted on its own, so the silver of one set was
rose on the boots, tan on the bracers and grey on the chest). Metal = pale, hardly coloured paint: it gets the set's own cool silver.
Plates = the set's strong colour: their hue moves toward one middle. Light and dark, leather, gems and gold stay as painted.
  python scripts/set_metal.py <set> ...      reads each piece's paint as it is before the first run (tools/look/untoned2), so it can run again"""
import os
import shutil
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import cycle_trials as C  # noqa: E402

KEEP = os.path.join(ROOT, "tools", "look", "untoned2")
# set: silver (hue, saturation), pale paint up to this saturation, plates (hues from, to, the middle, how much of the spread stays, saturation x, value x)
SETS = {"moonstone": ((219, 0.13), 0.27, (196, 250, 212, 0.5, 0.92, 1.0)),
        "rimewarden": ((214, 0.17), 0.24, None),
        "riftkeeper": ((276, 0.13), 0.33, (283, 352, 291, 0.35, 1.0, 1.0))}
LIFT = {"gear_cuisse_moonstone": 1.55}          # (painted much darker than its set)
RICH = {"gear_helm_riftkeeper": (0.22, 1.35, 0.86)}  # (its plates were nearly as pale as the bands: pale up to, saturation x, value x)
PIECES = ("mail", "chestplate", "helm", "crown", "boot", "bracer", "cuisse", "greave", "padr", "sleeve")
ARMS = ("sword_long", "sword_great", "sword_twin", "staff", "bow", "wrench")   # (Rimewarden's are cool already)


def soft(x, lo, hi, w):
    return np.clip((x - lo) / w + 1, 0, 1) * np.clip((hi - x) / w + 1, 0, 1)


def hsv(a):
    mx, mn = a.max(2), a.min(2)
    d = mx - mn + 1e-9
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, (g - b) / d % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    return h, np.where(mx > 0, (mx - mn) / (mx + 1e-9), 0), mx


def rgb(h, s, v):
    c = v * s
    q = h % 360 / 60
    x = c * (1 - np.abs(q % 2 - 1))
    z = np.zeros_like(c)
    i = q.astype(int) % 6
    return np.select([(i == k)[..., None] for k in range(6)],
                     [np.stack(t, -1) for t in ((c, x, z), (x, c, z), (z, c, x), (z, x, c), (x, z, c), (c, z, x))]) + (v - c)[..., None]


os.makedirs(KEEP, exist_ok=True)
for s in sys.argv[1:]:
    (sh, ss), pale, plate = SETS[s]
    for k in PIECES + (() if s == "rimewarden" else ARMS):
        key = f"gear_{k}_{s}"
        kept = os.path.join(KEEP, key + "_paint.png")
        if not os.path.exists(kept):
            p = C.paint_of(key)
            if not p or p.startswith("rbx"):
                continue
            Image.open(p if os.path.isabs(p) else os.path.join(ROOT, p)).convert("RGB").save(kept)
        pale, more, dim = RICH.get(key, (SETS[s][1], 1, 1))
        a = np.asarray(Image.open(kept).convert("RGB")).astype(float) / 255
        h, sa, v = hsv(a)
        m = soft(sa, 0, pale, 0.07) * soft(v, 0.16, 1, 0.08)
        # (these three sets have no leather and no gold: a warm tone is always a tan patch on the silver, also a stronger one)
        warm = np.maximum(soft(h, 0, 62, 8), soft(h, 350, 360, 8)) * soft(sa, 0, 0.58, 0.08) * soft(v, 0.16, 1, 0.08)
        m = np.maximum(m, warm)
        o = a * (1 - m[..., None]) + rgb(np.full_like(h, sh), np.minimum(np.maximum(sa, ss * 0.6), ss), v) * m[..., None]
        if plate:
            lo, hi, mid, spread, ks, kv = plate
            n = soft(h, lo, hi, 8) * np.clip((sa - pale + 0.05) / 0.07, 0, 1)
            o2 = rgb(mid + (h - mid) * spread, np.clip(sa * ks * more, 0, 1), np.clip(v * kv * dim * LIFT.get(key, 1), 0, 1))
            o = o * (1 - n[..., None]) + o2 * n[..., None]
        out = os.path.join(ROOT, "art", "cycles", key + "_paint.png")
        Image.fromarray((o * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(out)
        print("%-24s metal %.0f%%" % (key, 100 * m.mean()))
