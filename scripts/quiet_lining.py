"""python scripts/quiet_lining.py <out folder> gear_padr_moonstone ... : the inside of a shell gets one quiet dark lining (the painter's
views never see it, so the projection leaves hatching and scraps there). Reads mesh and paint as the cycles use them."""
import os, subprocess, sys
import cv2
import numpy as np
from PIL import Image
import cycle_trials as C
R = C.R.ROOT


def raster(uv, faces, n, grow=2):
    m = np.zeros((n, n), np.uint8)
    for t in uv[faces]:
        p = np.round(np.stack([t[:, 0] * n - .5, (1 - t[:, 1]) * n - .5], 1) * 16).astype(np.int32)
        cv2.fillPoly(m, [p], 255, shift=4)
        cv2.polylines(m, [p], True, 255, 1, shift=4)
    return m


def run(key, out, dark=0.42):
    f = os.path.join(C.C, key + ".fbx")
    f = f if os.path.exists(f) else os.path.join(R, C.SOURCES[key][0])
    p = os.path.join(R, C.paint_of(key))
    z = os.path.join(R, "tools", "look", "inner_%s.npz" % key)
    r = subprocess.run([C.R.P.BLENDER, "-b", "-P", os.path.join(R, "art", "blender", "inner_faces.py"), "--", f, z], capture_output=True, text=True, errors="ignore").stdout
    d = np.load(z)
    im = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
    n = im.shape[0]
    ins = raster(d["uv"], d["inside"] == 1, n)
    outs = raster(d["uv"], d["inside"] == 0, n)
    grown = cv2.dilate(ins, np.ones((5, 5), np.uint8))
    m = (ins > 0) | ((grown > 0) & (outs == 0))
    m &= ~((outs > 0) & (ins == 0))
    px = im[ins > 0]
    lum = px.mean(1)
    base = np.median(px[(lum > np.percentile(lum, 20)) & (lum < np.percentile(lum, 70))], 0)
    base = base * (dark * 128 / max(base.mean(), 1)) if base.mean() > dark * 128 else base
    # a soft light: darker deep inside, a little lighter at faces that look down
    nz = d["normal"][:, 2]
    shade = np.zeros((n, n), np.float32)
    for t, s, i in zip(d["uv"], np.clip(1.0 - 0.18 * (-nz), .78, 1.1), d["inside"]):
        if i:
            q = np.round(np.stack([t[:, 0] * n - .5, (1 - t[:, 1]) * n - .5], 1) * 16).astype(np.int32)
            cv2.fillPoly(shade, [q], float(s), shift=4)
    shade[shade == 0] = 0.9
    shade = cv2.GaussianBlur(shade, (0, 0), 3)
    new = np.clip(base[None, None] * shade[..., None], 0, 255)
    im[m] = new[m]
    q = os.path.join(out, key + "_paint.png")
    Image.fromarray(im.astype(np.uint8)).save(q)
    print(key, [ln for ln in r.splitlines() if ln.startswith("INSIDE")], base.astype(int), q)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for k in sys.argv[2:]:
        run(k, sys.argv[1])
