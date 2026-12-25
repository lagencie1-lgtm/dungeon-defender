"""The new pads and sleeves in the colour of their own chest piece (2026-12-25: the pads were a deeper green, blue and black than the
armour they belong to). Only the plates' own hue moves; metal rims, leaves, gems and leather stay. python scripts/tone_match.py <rule> ... (each once: it changes the file)"""
import io, os, subprocess, sys
import numpy as np
from PIL import Image, ImageFilter
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# set: hue range (degrees), saturation range, value range of the plates; what they get: hue shift, saturation x, value x
RULE = {"brambleguard": [(70, 125), (0.35, 1), (0.05, 0.55), -20, 0.92, 1.22],
        "moonstone": [(200, 250), (0.18, 1), (0.05, 1), -12, 0.80, 1.28],
        "cinderforge": [(-180, 180), (0.0, 0.62), (0.0, 0.32), None, 0.42, 1.55],
        "lanternwood": [(30, 60), (0.6, 1), (0.25, 1), -5, 0.93, 1.0]}
RULE["moonstone+"] = RULE["moonstone"]             # (the second round: bracers and shin guards painted anew, each once)
RULE["riftkeeper+"] = [(285, 345), (0.25, 1), (0.05, 0.75), -24, 0.95, 1.12]
RULE["rimewarden+"] = [(195, 225), (0.35, 1), (0.2, 1), -2, 0.80, 1.06]
PIECES = {"moonstone+": ("bracer", "greave"), "riftkeeper+": ("bracer", "greave"), "rimewarden+": ("padr",)}


def soft(x, lo, hi, w):
    return np.clip((x - lo) / w + 1, 0, 1) * np.clip((hi - x) / w + 1, 0, 1)


for s, (h, st, v, dh, ks, kv) in RULE.items():
    if s not in sys.argv[1:]: continue
    for piece in PIECES.get(s, ("padr", "sleeve")):
        s = s.strip("+"); p = "art/cycles/gear_%s_%s_paint.png" % (piece, s); f = os.path.join(ROOT, p)
        im = Image.open(f).convert("RGB")
        a = np.asarray(im).astype(float) / 255; mx, mn = a.max(2), a.min(2); d = mx - mn + 1e-9
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        H = np.where(mx == r, (g - b) / d % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
        S = np.where(mx > 0, d / (mx + 1e-9), 0)
        m = (1 if dh is None else soft(H, *h, 10)) * soft(S, *st, 0.08) * soft(mx, *v, 0.06)
        dark = np.clip((0.12 - mx) / 0.04, 0, 1)  # nearly black: the hue there is only noise, take the neighbours' word (else black speckle)
        near = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(float) / 255
        m = m * (1 - dark) + np.maximum(m, near) * dark
        v2 = np.clip(mx * (1 + (kv - 1) * m), 0, 1)
        if dh is None:  # black plates: their hue is noise, so they all get one warm brown (hue 5, saturation ks)
            t = np.stack([v2, v2 * (1 - ks * (1 - 5 / 60)), v2 * (1 - ks)], -1)
            o = a * (1 - m[..., None]) + t * m[..., None]
            Image.fromarray((o * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(f)
            print(p, "moved %.0f%%" % (100 * m.mean())); continue
        h2 = (H + dh * m) % 360; s2 = np.clip(S * (1 + (ks - 1) * m), 0, 1)
        c = v2 * s2; q = h2 / 60; x = c * (1 - np.abs(q % 2 - 1)); z = np.zeros_like(c); i = q.astype(int) % 6
        o = np.select([(i == k)[..., None] for k in range(6)], [np.stack(t, -1) for t in ((c, x, z), (x, c, z), (z, c, x), (z, x, c), (x, z, c), (c, z, x))]) + (v2 - c)[..., None]
        Image.fromarray((o * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(f)
        print(p, "moved %.0f%%" % (100 * m.mean()))
