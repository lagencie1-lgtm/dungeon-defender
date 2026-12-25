"""Which faces look at the inside of a shell (a shoulder pad, a sleeve, a boot shaft)?  blender -b -P inner_faces.py -- in.fbx out.npz
A face is inside when it looks at the middle of the hollow and nothing stands between them."""
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
V, F, U = [], [], []
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    m, n = o.data, len(V)
    m.calc_loop_triangles()
    V += [o.matrix_world @ v.co for v in m.vertices]
    uv = m.uv_layers[0].data
    for t in m.loop_triangles:
        F.append([n + i for i in t.vertices])
        U.append([tuple(uv[i].uv) for i in t.loops])
lo = Vector([min(v[i] for v in V) for i in range(3)])
hi = Vector([max(v[i] for v in V) for i in range(3)])
size = max(hi - lo)
mids = [Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z + (hi.z - lo.z) * k)) for k in (0.05, 0.2, 0.35)]
tree = BVHTree.FromPolygons(V, F)
inside, facing = [], []
for f in F:
    p = (V[f[0]] + V[f[1]] + V[f[2]]) / 3
    n = (V[f[1]] - V[f[0]]).cross(V[f[2]] - V[f[0]])
    if n.length < 1e-12:
        inside.append(0)
        facing.append((0, 0, 0))
        continue
    n.normalize()
    ok = 0
    for c in [p] + [p.lerp(V[i], 0.75) for i in f]:
        q = c + n * size * 0.003
        for mid in mids:
            d = mid - q
            far = d.length
            d.normalize()
            if n.dot(d) > 0.12 and tree.ray_cast(q, d, far)[0] is None:
                ok = 1
    inside.append(ok)
    facing.append(tuple(n))
# loose parts (welded by place) and the poles of round shapes (one point where many triangles meet)
root = {}


def find(i):
    while root.setdefault(i, i) != i:
        root[i] = root[root[i]]
        i = root[i]
    return i


key = [tuple(round(c / size, 4) for c in v) for v in V]
ring = {}
for f in F:
    for i in f:
        ring[key[i]] = ring.get(key[i], 0) + 1
    root[find(key[f[0]])] = find(key[f[1]])
    root[find(key[f[1]])] = find(key[f[2]])
names = {}
part = np.array([names.setdefault(find(key[f[0]]), len(names)) for f in F])
pole = np.array([[ring[key[i]] >= 12 for i in f] for f in F])
np.savez(a[1], part=part, pole=pole, size=size, corners=np.array([[tuple(V[i]) for i in f] for f in F]), uv=np.array(U), inside=np.array(inside), normal=np.array(facing), centre=np.array([[sum(V[i][k] for i in f) / 3 for k in range(3)] for f in F]))
print("INSIDE", sum(inside), "of", len(F))
