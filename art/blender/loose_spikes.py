"""The winter spiked barricade had four spikes hanging in the air before its back wall (2026-12-25): takes them away.
  blender -b -P art/blender/loose_spikes.py -- in.fbx out.fbx [keep the ledge below z]"""
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keep_normals as K  # noqa: E402
import lib  # noqa: E402

a = sys.argv[sys.argv.index("--") + 1:]
low = float(a[2]) if len(a) > 2 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
o = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.polygons) > 2000][0]
K.stash(o.data)
bm = bmesh.new()
bm.from_mesh(o.data)
M = o.matrix_world
key = lambda v: tuple(round(c, 3) for c in (M @ v.co))  # noqa: E731  (split along the paint seams, so by place)
up = {}


def root(k):
    while up[k] != k:
        up[k] = up[up[k]]
        k = up[k]
    return k


for v in bm.verts:
    up.setdefault(key(v), key(v))
for e in bm.edges:
    p, q = root(key(e.verts[0])), root(key(e.verts[1]))
    if p != q:
        up[p] = q
part = {}
for f in bm.faces:
    part.setdefault(root(key(f.verts[0])), []).append(f)
gone = []
for fs in part.values():
    co = [M @ v.co for f in fs for v in f.verts]
    y0, z1, n = min(c.y for c in co), max(c.z for c in co), len(fs)
    if n > 5000 or y0 < 0.9 or z1 < 2:
        continue
    print("PART", n, "x %.2f %.2f z %.2f %.2f" % (min(c.x for c in co), max(c.x for c in co), min(c.z for c in co), z1))
    gone += [f for f in fs if low is None or (M @ f.calc_center_median()).z > low]
bmesh.ops.delete(bm, geom=gone, context="FACES")
print("GONE", len(gone))
bm.to_mesh(o.data)
bm.free()
K.restore(o.data)
lib.export_fbx(os.path.abspath(a[1]))
