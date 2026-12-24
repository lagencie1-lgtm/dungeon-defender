"""Brush filter: every pixel takes the calmest of its four neighbouring dabs (Kuwahara), so noise turns into strokes."""
import os
import numpy as np
from PIL import Image, ImageFilter
H = os.path.dirname(os.path.abspath(__file__))
im = Image.open(os.path.join(H, "bake_raw.png")).convert("RGB"); A = np.asarray(im, "f") / 255
A = np.where(A.max(2, keepdims=True) == 0, np.array([.13, .07, .06], 'f'), A)      # unpainted parts: dark brown
def box(a, r):
    a = np.cumsum(np.cumsum(np.pad(a, ((r + 1, r), (r + 1, r)) + ((0, 0),) * (a.ndim - 2), mode="edge"), 0, "f8"), 1)
    k = 2 * r + 1; return ((a[k:, k:] - a[:-k, k:] - a[k:, :-k] + a[:-k, :-k]) / k / k).astype("f")
r = max(1, round(im.size[0] / 1100)); L = A @ np.array([.3, .59, .11], "f")
m = box(A, r); v = box(L * L, r) - box(L, r) ** 2
M = np.stack([np.roll(m, (dy, dx), (0, 1)) for dy in (-r, r) for dx in (-r, r)]); V = np.stack([np.roll(v, (dy, dx), (0, 1)) for dy in (-r, r) for dx in (-r, r)])
i = V.argmin(0); K = np.take_along_axis(M, i[None, ..., None], 0)[0]
O = np.clip(K * .75 + A * .25, 0, 1)
o = Image.fromarray((O * 255 + .5).astype("u1")).resize((1024, 1024), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 45, 0))
o.save(os.path.join(H, "paint.png"))
