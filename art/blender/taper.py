"""Makes a tube narrower toward one end, so it slips into its neighbour instead of cutting through it (the thigh guards at the
knee, 2026-12-25). The paint stays: only the points move. Run: blender -b -P taper.py -- in.fbx out.fbx <height share>:<width> ..."""
import os, sys
import bpy
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
src, dst, *steps = sys.argv[sys.argv.index("--") + 1:]
steps = sorted(tuple(map(float, q.split(":"))) for q in steps)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
v = [p.co for o in obs for p in o.data.vertices]
lo, hi = [min(p[i] for p in v) for i in range(3)], [max(p[i] for p in v) for i in range(3)]
mid = [(a + b) / 2 for a, b in zip(lo, hi)]
for p in v:
    z = (p.z - lo[2]) / (hi[2] - lo[2])
    k = steps[0][1] if z <= steps[0][0] else steps[-1][1]
    for (z0, k0), (z1, k1) in zip(steps, steps[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            k = k0 + (k1 - k0) * t * t * (3 - 2 * t)
    p.x, p.y = mid[0] + (p.x - mid[0]) * k, mid[1] + (p.y - mid[1]) * k
for o in obs:
    o.data.update()
import lib
lib.export_fbx(os.path.abspath(dst))
print("TAPERED", dst, [round(b - a, 3) for a, b in zip(lo, hi)])
