"""Does every new piece still face the way its live version does?  Compares the outlines in the photos of the four sides.
  python scripts/turned_check.py <old takes> <new takes>     (folders in reviews/gallery, the first that has the picture counts)
Prints the pieces whose outline fits better turned by a quarter or a half, and the ones whose size or place moved."""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, "reviews", "gallery")
old, new = [a.split(",") for a in sys.argv[1:3]]


def uploaded(t):
    """a take of the uploaded pieces has them under their own names"""
    return os.path.exists(os.path.join(G, t, "uploaded.txt"))


def find(takes, n):
    for t in takes:
        for e in (".png", ".jpg"):
            p = os.path.join(G, t, (n.removeprefix("new_") if uploaded(t) else n) + "-sides" + e)
            if os.path.exists(p):
                return Image.open(p).convert("RGB")


def cells(im):
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(2))).astype(int)[45:]
    d = np.abs(a - np.median(a, axis=1, keepdims=True)).sum(axis=2) > 60
    w = d.shape[1] // 4
    out = []
    for i in range(4):
        c = d[:, i * w:(i + 1) * w]
        ys, xs = np.where(c)
        if len(xs) < 200:
            return None
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        out.append((np.asarray(Image.fromarray(c[y0:y1, x0:x1]).resize((64, 64))), (x1 - x0, y1 - y0)))
    return out


def iou(a, b):
    return (a & b).sum() / max(1, (a | b).sum())


def colour(im):
    """how colourful the piece is: a model that lost its paint stands there white or grey"""
    a = np.asarray(im).astype(int)[45:]
    d = np.abs(a - np.median(a, axis=1, keepdims=True)).sum(axis=2) > 60
    return (a.max(axis=2) - a.min(axis=2))[d].mean()


names = sorted({f.removeprefix("new_").rsplit("-sides", 1)[0] for t in new for f in os.listdir(os.path.join(G, t))
                if "-sides" in f and (f.startswith("new_") or uploaded(t))})
n = 0
for k in names:
    a, b = find(old, k), find(new, "new_" + k)
    if not a or not b:
        continue
    ca, cb = colour(a), colour(b)
    if cb < 0.6 * ca or cb < 22:
        print("%-42s colour %.0f, was %.0f   PAINT LOST?" % (k, cb, ca))
    a, b = cells(a), cells(b)
    if not a or not b:
        print("unclear", k)
        continue
    n += 1
    fit = [np.mean([iou(a[(i + s) % 4][0], b[i][0]) for i in range(4)]) for s in range(4)]
    size = [np.mean([b[i][1][j] / a[i][1][j] for i in range(4)]) for j in (0, 1)]
    best = int(np.argmax(fit))
    if best and fit[best] > fit[0] + 0.02 or fit[0] < 0.8 or max(size) > 1.08 or min(size) < 0.93:
        print("%-42s same %.2f  quarter %.2f  half %.2f  three quarters %.2f   size x%.2f x%.2f%s" % (k, *fit, *size, "   TURNED?" if best and fit[best] > fit[0] + 0.02 else ""))
print(n, "pieces compared")
