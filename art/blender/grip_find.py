"""Where a sword's, wrench's or staff's handle is (2026-12-25, the 20 cycles: every blade was held by its last half stud, at the
pommel). Width of the model in slices from its foot up; the handle is the narrow stretch between pommel and guard.
Run: blender -b -P grip_find.py -- <key>=<fbx> ...   prints GRIP key foot-of-handle top-of-handle (shares of the length) and the slices"""
import os
import sys

import bpy

for item in sys.argv[sys.argv.index("--") + 1:]:
    key, fbx = item.split("=")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    seg = []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            v = [o.matrix_world @ p.co for p in o.data.vertices]
            seg += [(v[a], v[b]) for a, b in (e.vertices[:] for e in o.data.edges)]
    lo, hi = min(min(a.z, b.z) for a, b in seg), max(max(a.z, b.z) for a, b in seg)
    L, n = hi - lo, 50
    wide = []
    for i in range(n):
        z = lo + L * (i + 0.5) / n
        x = [a.x + (b.x - a.x) * (z - a.z) / (b.z - a.z) for a, b in seg if (a.z - z) * (b.z - z) < 0]
        wide.append((max(x) - min(x), (max(x) + min(x)) / 2) if x else (0, 0))
    # the handle: from the narrowest slice between 6 % and 30 %, up and down while it stays narrow
    k = min(range(3, 15), key=lambda i: wide[i][0])
    lim = wide[k][0] * 1.45
    a = b = k
    while a > 0 and wide[a - 1][0] < lim:
        a -= 1
    while b < n - 1 and wide[b + 1][0] < lim:
        b += 1
    print("GRIP %-34s %.2f %.2f  middle x %+.3f | %s" % (key, a / n, (b + 1) / n, sum(w[1] for w in wide[a:b + 1]) / (b + 1 - a) / L,
          " ".join("%d" % round(100 * w[0] / L) for w in wide[:28])))
