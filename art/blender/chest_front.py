"""How far each set's chest really stands in front of the torso's middle, where the amulet hangs (2026-12-24: the amulet
floated in front of the chest, because it was hung on the front of the armour's whole box, belt and collar included).
Prints the share of the armour's box depth. Run: blender -b -P chest_front.py -- <key> <fbx> <cx> <cy> <cz> <bottom> [more...]"""
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

a = sys.argv[sys.argv.index("--") + 1:]
for k in range(0, len(a), 6):
    key, src = a[k], a[k + 1]
    cx, cy, cz, bottom = map(float, a[k + 2:k + 6])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=src)
    v, f = [], []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            n = len(v)
            v += [o.matrix_world @ p.co for p in o.data.vertices]
            f += [[n + i for i in p.vertices] for p in o.data.polygons]
    lo = Vector([min(p[i] for p in v) for i in range(3)])
    hi = Vector([max(p[i] for p in v) for i in range(3)])
    mid, size = (lo + hi) / 2, hi - lo
    tree = BVHTree.FromPolygons(v, f)
    got = []
    for i in range(9):
        t = cy - (0.16 + 0.30 * i / 8) * (cy - bottom) / 1.04
        for j in range(-2, 3):
            hit = tree.ray_cast(Vector((mid.x + (cx + j * 0.03) * size.x, lo.y - 1, mid.z + t * size.z)), Vector((0, 1, 0)))[0]
            if hit:
                got.append((mid.y + cz * size.y - hit.y) / size.y)
    got.sort()
    print("FRONT", key, "n", len(got), "median %.3f  high %.3f  box %.3f" % (got[len(got) // 2], got[int(len(got) * 0.85)], got and 0.5 + cz))
