"""The boot that is worn UNDER a shin guard (2026-12-25, the 20 cycles: boot and shin guard had the same width and the boot stood as
high as the knee, so the two skins cut through each other over half the shin, more with every step). From the ankle up the shaft is
squeezed into the guard and shortened to an ankle boot; sole, toes and paint stay. The tall boot is still worn without armour.
Run: blender -b -P boot_shaft.py -- in.fbx out.fbx [width] [back] [front] [high]
 high: the new height, a share of the old one
 width: of the box, back/front: shares of the depth from the heel (0.97 0.08 0.73 = between leg and guard on the test avatar)"""
import os, sys
import bpy, numpy as np
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
a = sys.argv[sys.argv.index("--") + 1:]
W, BACK, FRONT, TALL = [float(q) for q in (a[2:] + ["0.86", "0.15", "0.66", "0.52"][len(a) - 2:])]
LOW, HIGH = 0.30, 0.46           # (heights: below LOW nothing moves, above HIGH the shaft has its new size)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
v = np.array([p.co[:] for o in obs for p in o.data.vertices]); lo, hi = v.min(0), v.max(0); d = hi - lo
q = (v - lo) / d                                              # (x 0-1, y 0 = toes, 1 = heel, z up)
hs = np.linspace(LOW, 1, 60)
band = [next(b for r in (0.04, 0.08, 0.15, 0.3) for b in [q[np.abs(q[:, 2] - h) < r]] if len(b) > 6) for h in hs]
ext = np.array([(b[:, 0].min(), b[:, 0].max(), b[:, 1].min(), b[:, 1].max()) for b in band])
new = q.copy()
for n, (x, y, z) in enumerate(q):
    if z <= LOW: continue
    t = min(1, (z - LOW) / (HIGH - LOW)); t = t * t * (3 - 2 * t)
    x0, x1, y0, y1 = [np.interp(z, hs, ext[:, i]) for i in range(4)]
    # only ever inward: a part that is narrow already stays
    w = min(1, W / max(x1 - x0, 1e-6)); nx = 0.5 + (x - (x0 + x1) / 2) * w if x1 - x0 > W else np.clip(x, 0.5 - W / 2, 0.5 + W / 2)
    f0, b1 = 1 - FRONT, 1 - BACK
    if z > HIGH or y0 >= f0: ny = f0 + (y - y0) / max(y1 - y0, 1e-6) * (b1 - f0) if (y0 < f0 or y1 > b1) else y
    else: ny = y if y < f0 else min(y, b1) if y1 <= b1 else f0 + (y - f0) / max(y1 - f0, 1e-6) * (b1 - f0)     # (the instep keeps its toes)
    new[n, 0] += (nx - x) * t; new[n, 1] += (ny - y) * t
    if z > HIGH: new[n, 2] = HIGH + (z - HIGH) * (TALL - HIGH) / (1 - HIGH)
glow = [o for o in obs if o.name.startswith("c_255")]
i = 0
for o in obs:
    for p in o.data.vertices:
        p.co = (new[i] * d + lo).tolist(); i += 1
    o.data.update()
for o in glow:                    # (a gem on the shaft would lie squashed inside the shin guard)
    z = np.mean([(p.co.z - lo[2]) / d[2] for p in o.data.vertices])
    if z > 0.44: bpy.data.objects.remove(o); print("GEM gone, it sat on the shaft")
lib.export_fbx(os.path.abspath(a[1]))
top = new[q[:, 2] > 0.5]
print("SHAFT", os.path.basename(a[1]), "above half: x %.2f-%.2f y(from heel) %.2f-%.2f" % (top[:, 0].min(), top[:, 0].max(), 1 - top[:, 1].max(), 1 - top[:, 1].min()), "moved up to %.3f" % np.abs(new - q).max())
