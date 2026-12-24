"""The Riftkeeper and Rimewarden guards in the colours of the armour they are worn with (full check: "dark purple sleeves, copper bands
look disconnected from the silver armour"; "dark blue sleeves and brown straps interrupt the ice palette")."""
import os
import sys

import numpy as np
from PIL import Image

T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "tools", "redo")
sys.path.insert(0, os.path.join(T, "..", "..", "scripts"))


def go(key, shell, strap):
    p, keep = os.path.join(T, key + "_paint.png"), os.path.join(T, key + "_paint_first.png")
    if not os.path.exists(keep):
        Image.open(p).save(keep)
    a = np.asarray(Image.open(keep).convert("RGB")).astype(float) / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    light = a @ np.array([0.3, 0.59, 0.11])
    warm = np.clip((r - b) / np.maximum(r, 0.05) * 5 - 0.6, 0, 1)                                    # leather and copper
    cold = (1 - warm) * np.clip((a.max(2) - a.min(2)) / np.maximum(a.max(2), 0.05) * 4 - 0.6, 0, 1) * np.clip((0.45 - light) * 6, 0, 1)   # the dark shell
    for m, (c, lift, gain) in ((cold, shell), (warm, strap)):
        want = np.array(c)[None, None] * (lift + gain * light)[..., None]
        a = a * (1 - m[..., None]) + want * m[..., None]
    Image.fromarray((a.clip(0, 1) * 255).astype("uint8")).save(p)


for k in ("bracer", "cuisse", "greave"):
    go("gear_%s_riftkeeper" % k, ((0.74, 0.54, 0.86), 0.5, 1.7), ((0.92, 0.74, 0.86), 0.30, 1.35))
for k in ("bracer", "greave"):
    go("gear_%s_rimewarden" % k, ((0.50, 0.72, 0.98), 0.48, 1.6), ((0.78, 0.88, 0.98), 0.32, 1.35))
import redo_paint as R  # noqa: E402
for k in ("gear_bracer_riftkeeper", "gear_cuisse_riftkeeper", "gear_greave_riftkeeper", "gear_bracer_rimewarden", "gear_greave_rimewarden"):
    stem = os.path.join(T, k)
    R.blender(R.WHAT[k][2], "views", stem + ".fbx", stem + "_paint.png", stem + "_after.png")
