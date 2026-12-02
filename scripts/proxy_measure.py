"""Fine contrast of offline phone stand-ins (art/blender/phone_proxy.py) against the paintings, with the same
numbers as scripts/phone_measure.py (sharpness = mean Sobel of lightness inside the tower, value range = lightness
std; the painting scaled so the tower is as tall in pixels). 2026-11-30 phone-scale detail pass.
  python scripts/proxy_measure.py <dir with <kind><level>.png> [out.md] [label]"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from phone_measure import ROOT, stats  # noqa: E402

KINDS = ("ranger", "ballista", "storm", "flame", "frost")


def load_proxy(path):
    im = cv2.imread(path, cv2.IMREAD_UNCHANGED)
    a = im[..., 3].astype(np.float32) / 255
    bg = np.array([70, 120, 90], np.float32)   # (the trail's dark earth-green, BGR; only the outline ring sees it)
    rgb = im[..., :3].astype(np.float32) * a[..., None] + bg * (1 - a[..., None])
    return rgb.astype(np.uint8), a > 0.5


def painting(kind, lv, h):
    pt = cv2.imread(os.path.join(ROOT, "art", "ref3d", f"tower_{kind}_l{lv}.png"))
    pm = (pt.astype(int).sum(-1) < 3 * 235)
    pys, pxs = np.nonzero(pm)
    crop = pt[pys.min():pys.max() + 1, pxs.min():pxs.max() + 1]
    cm = pm[pys.min():pys.max() + 1, pxs.min():pxs.max() + 1]
    k = h / crop.shape[0]
    crop = cv2.resize(crop, (max(1, int(crop.shape[1] * k)), h), interpolation=cv2.INTER_AREA)
    cm = cv2.resize(cm.astype(np.uint8), (crop.shape[1], h), interpolation=cv2.INTER_NEAREST) > 0
    return crop, cm


def measure(d, kinds=KINDS):
    res = {}
    for kind in kinds:
        for lv in (1, 2, 3):
            p = os.path.join(d, f"{kind}{lv}.png")
            if not os.path.exists(p):
                continue
            img, m = load_proxy(p)
            ys, xs = np.nonzero(m)
            h = ys.max() - ys.min() + 1
            crop, cm = painting(kind, lv, h)
            s1, _, v1, _ = stats(img, m)
            s2, _, v2, _ = stats(crop, cm)
            res[(kind, lv)] = (s1 / s2, v1 / v2, s1, int(m.sum()))
    return res


def main():
    d = sys.argv[1]
    res = measure(d)
    rows = ["| tower level | sharpness proxy/painting | value range proxy/painting | sharpness (abs) | outline px |", "|---|---|---|---|---|"]
    for (k, lv), (s, v, a, n) in res.items():
        rows.append(f"| {k} {lv} | {s:.2f} | {v:.2f} | {a:.2f} | {n} |")
    a = np.array([r[:2] for r in res.values()])
    rows.append(f"| **mean** | {a[:, 0].mean():.2f} | {a[:, 1].mean():.2f} | | |")
    txt = "\n".join(rows)
    print(txt)
    if len(sys.argv) > 2:
        open(sys.argv[2], "w", encoding="utf-8").write(txt + "\n")


if __name__ == "__main__":
    main()
