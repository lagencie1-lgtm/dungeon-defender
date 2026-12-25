"""python scripts/pad_spots.py <out folder> <paint folder> [--leaks] gear_padr_suncrest ... : clean the dome of a shoulder pad: the pinched dot on
its top, and (--leaks) scraps of another part's colour that the projection left on it. Needs tools/look/inner_<key>.npz (quiet_lining.py)."""
import os, sys
import cv2
import numpy as np
from PIL import Image
from quiet_lining import R, raster


def run(key, src, out, leaks):
    d = np.load(os.path.join(R, "tools", "look", "inner_%s.npz" % key))
    im = np.asarray(Image.open(os.path.join(src, key + "_paint.png")).convert("RGB")).copy()
    n = im.shape[0]
    tri, ins, part = d["corners"], d["inside"], d["part"]
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    top = tri[..., 2].mean(1)
    best = max(set(part.tolist()), key=lambda q: area[(part == q) & (ins == 0)].sum())
    dome = (part == best) & (ins == 0)
    m = np.zeros((n, n), np.uint8)
    for t, pl in zip(d["uv"][dome], d["pole"][dome]):
        for k in range(3):
            if pl[k]:
                cv2.circle(m, (int(t[k, 0] * n), int((1 - t[k, 1]) * n)), 7, 255, -1)
    zone = raster(d["uv"], dome, n)
    poles = int((m & zone).any())
    if leaks:
        lab = cv2.cvtColor(im, cv2.COLOR_RGB2LAB).astype(np.float32)
        mid = np.median(lab[zone > 0], 0)
        off = (np.linalg.norm(lab[..., 1:] - mid[1:], axis=2) > leaks) & (zone > 0)
        off = cv2.dilate(cv2.morphologyEx(off.astype(np.uint8) * 255, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)), np.ones((7, 7), np.uint8))
        m |= off
    m &= zone
    # fill each spot from the dome's own colour round it, never from the neighbour part in the paint
    f = im.astype(np.float32)
    w = ((zone > 0) & (m == 0)).astype(np.float32)
    fill, have = f.copy(), w.copy()
    for s in (4, 8, 16, 32, 64):
        g = cv2.GaussianBlur(w, (0, 0), s)
        c = cv2.GaussianBlur(f * w[..., None], (0, 0), s) / np.maximum(g, 1e-6)[..., None]
        take = (have == 0) & (g > 0.12)
        fill[take] = c[take]
        have[take] = 1
    a = cv2.GaussianBlur((m > 0).astype(np.float32), (0, 0), 1.2)[..., None] * (zone > 0)[..., None]
    a = np.where(m[..., None] > 0, 1, a)
    im = (f * (1 - a) + fill * a).clip(0, 255).astype(np.uint8)
    Image.fromarray(im).save(os.path.join(out, key + "_paint.png"))
    print(key, "dome faces", int(dome.sum()), "poles", poles, "cleaned", round(100 * (m > 0).sum() / max((zone > 0).sum(), 1), 1), "%")


if __name__ == "__main__":
    leaks = [float(a.split("=")[1]) for a in sys.argv if a.startswith("--leaks")]
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    os.makedirs(a[0], exist_ok=True)
    for k in a[2:]:
        run(k, a[1], a[0], leaks[0] if leaks else 0)
