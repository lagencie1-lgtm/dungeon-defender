"""The clean strokes of the old paint in the colours of the new one.
A repaint sometimes has the better colours but smears small signs. Both sheets lie on the same texture map, so this learns
which old colour became which new colour over the whole sheet and puts that one step on the old paint.
python scripts/regrade.py old.png new.png out.png [--hue 150 210 -14]      (last: turn a range of new hues, in degrees)"""
import argparse, colorsys

import numpy as np
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument("old"), p.add_argument("new"), p.add_argument("out")
p.add_argument("--hue", type=float, nargs=3)
p.add_argument("--bins", type=int, default=32)
p.add_argument("--soft", type=float, default=1.2)
a = p.parse_args()
old = Image.open(a.old).convert("RGB")
new = Image.open(a.new).convert("RGB").resize(old.size, Image.LANCZOS)


def split(im):
    """light and two colour axes, all 0..1"""
    r, g, b = np.moveaxis(np.asarray(im).astype(float) / 255, -1, 0)
    y = 0.3 * r + 0.59 * g + 0.11 * b
    return np.stack([y, (r - y) / 1.4 + 0.5, (b - y) / 1.78 + 0.5], -1)


def join(c):
    y, u, v = c[..., 0], (c[..., 1] - 0.5) * 1.4, (c[..., 2] - 0.5) * 1.78
    r, b = y + u, y + v
    return np.stack([r, (y - 0.3 * r - 0.11 * b) / 0.59, b], -1)


if a.hue:
    lo, hi, turn = a.hue
    h, s, v = (x.astype(float) for x in np.moveaxis(np.asarray(new.convert("HSV")), -1, 0))
    deg = h * 360 / 255
    near = np.clip(np.minimum(deg - lo, hi - deg) / 8, 0, 1) * np.clip(s / 255 * 4 - 0.4, 0, 1)
    new = Image.fromarray(np.stack([((deg + turn * near) % 360) * 255 / 360, s, v], -1).round().astype("uint8"), "HSV").convert("RGB")
A, B = split(old), split(new)
n = a.bins
at = np.clip(A * (n - 1), 0, n - 1)
idx = at.round().astype(int).reshape(-1, 3)
flat = np.ravel_multi_index(idx.T, (n, n, n))
step = (B - A).reshape(-1, 3)
count = np.bincount(flat, minlength=n ** 3).reshape(n, n, n).astype(float)
total = np.stack([np.bincount(flat, step[:, i], n ** 3).reshape(n, n, n) for i in range(3)], -1)
r = int(4 * a.soft) + 1
k = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * a.soft ** 2))


def blur(x):
    for ax in range(3):
        x = np.apply_along_axis(lambda q: np.convolve(q, k, "same"), ax, x)
    return x


weight = blur(count) + 1e-6
grid = np.stack([blur(total[..., i]) for i in range(3)], -1) / weight[..., None]
i0 = np.minimum(at.astype(int), n - 2)
f = at - i0
out = np.zeros_like(A)
for c in np.ndindex(2, 2, 2):
    w = np.prod([f[..., i] if c[i] else 1 - f[..., i] for i in range(3)], axis=0)
    out += w[..., None] * grid[i0[..., 0] + c[0], i0[..., 1] + c[1], i0[..., 2] + c[2]]
res = np.clip(join(A + out), 0, 1)
Image.fromarray((res * 255).round().astype("uint8")).save(a.out)
print("mean step old to new", np.abs(B - A).mean().round(3), "old to regraded", np.abs(out).mean().round(3))
