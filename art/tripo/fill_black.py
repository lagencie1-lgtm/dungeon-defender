"""Fills the pure-black texels of a set's chest paint with a dark tone of the armour's own colour (2026-12-15, back
round 3: Hearthwatch 8, Brambleguard 8, "dark undershirt shows through gaps between the back plate and shoulder pads";
the shoulder pads' inner skins and undersides (pad_wrap.py) map onto the Tripo paint's black, empty areas, so from
behind they read as the avatar's dark shirt). The tone: the median of the painted texels (luminance over 40) times
SHADE. Run: python art/tripo/fill_black.py <Set> [kind]; writes final_paint.png (the old one kept as final_paint_black.png)"""
import os
import shutil
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SHADE = 0.5
BLACK = 12   # (luminance under this is the paint's black)

s = sys.argv[1]
for k in ((sys.argv[2],) if len(sys.argv) > 2 else ("tunic", "chestplate", "mail")):
    g = os.path.join(HERE, "sets", s, k, "game")
    if os.path.exists(os.path.join(g, "final_paint.png")):
        break
p = os.path.join(g, "final_paint.png")
keep = os.path.join(g, "final_paint_black.png")
if not os.path.exists(keep):
    shutil.copy(p, keep)
a = np.asarray(Image.open(keep).convert("RGB")).astype(float)
lum = a.mean(2)
tone = np.median(a[lum > 40], axis=0) * SHADE
a[lum < BLACK] = tone
Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(p)
print("FILLED", s, k, "tone", tone.round().tolist(), f"{(lum < BLACK).mean() * 100:.1f}% of texels")
