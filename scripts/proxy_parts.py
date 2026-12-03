"""Which parts make a tower's fine contrast on the phone stand-in (2026-11-30): for each part name (numbers dropped:
Wall0_3 and Wall2_7 are both "Wall"), its share of the tower's summed lightness gradient and of its pixels, from
art/blender/phone_proxy.py with HTD_PARTS=1. A part with a bigger gradient share than pixel share is busier than the
tower around it.
  python scripts/proxy_parts.py proxy.png [top=15]"""
import json
import sys

import cv2
import numpy as np

p = sys.argv[1]
top = int(sys.argv[2]) if len(sys.argv) > 2 else 15
im = cv2.imread(p, cv2.IMREAD_UNCHANGED)
ids = cv2.imread(p[:-4] + "_ids.png", cv2.IMREAD_UNCHANGED)
meta = json.load(open(p[:-4] + "_ids.json"))
ss = meta["ss"]
n = im.shape[0]
# the part seen at each final pixel: the most common id in its ss x ss block (a 0 alpha block is ground)
idk = ids[..., 2].astype(np.int32) + 256 * ids[..., 1].astype(np.int32)
idk[ids[..., 3] < 128] = 0
blocks = idk[:n * ss, :n * ss].reshape(n, ss, n, ss).transpose(0, 2, 1, 3).reshape(n, n, ss * ss)
part = np.zeros((n, n), np.int32)
for y in range(n):
    for x in range(n):
        v, c = np.unique(blocks[y, x], return_counts=True)
        part[y, x] = v[c.argmax()]
a = im[..., 3] > 127
L = cv2.cvtColor(im[..., :3], cv2.COLOR_BGR2LAB)[..., 0].astype(np.float32) * 100 / 255
g = np.hypot(cv2.Sobel(L, cv2.CV_32F, 1, 0, ksize=3), cv2.Sobel(L, cv2.CV_32F, 0, 1, ksize=3))
inner = (cv2.erode(a.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & (part > 0)
names = {int(k): v for k, v in meta["names"].items()}
tot_g, tot_n = g[inner].sum(), inner.sum()
rows = {}
for k in np.unique(part[inner]):
    sel = inner & (part == k)
    nm = names.get(int(k), "?")
    r = rows.setdefault(nm, [0.0, 0])
    r[0] += float(g[sel].sum())
    r[1] += int(sel.sum())
out = sorted(rows.items(), key=lambda kv: -kv[1][0])
print(f"{'part':24s} {'grad%':>6s} {'px%':>6s} {'busy':>5s}")
for nm, (gs, ns) in out[:top]:
    print(f"{nm:24s} {100 * gs / tot_g:6.1f} {100 * ns / tot_n:6.1f} {(gs / ns) / (tot_g / tot_n):5.2f}")
