"""The dome of a shoulder pad ended in a pin-sized opening on top: draw each ring together into one point.
blender -b -P close_top.py -- file.fbx ... (overwrites; run once, a closed dome is left alone)"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402

for f in sys.argv[sys.argv.index("--") + 1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(f))
    closed = 0
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        size = max(o.dimensions)
        P = [v.co.copy() for v in o.data.vertices]
        flat = {}
        for i, p in enumerate(P):
            flat.setdefault(round(p.z, 4), []).append(i)
        dead = set()
        for z, ids in flat.items():
            left = set(ids)
            while left:
                near = [left.pop()]
                for i in near:              # neighbours of neighbours: the whole ring
                    more = [j for j in left if (P[j] - P[i]).length < size * 0.007]
                    left -= set(more)
                    near += more
                spots = {tuple(round(c, 5) for c in P[i]) for i in near}
                if len(spots) < 20:
                    continue
                c = Vector([sum(s[k] for s in spots) / len(spots) for k in range(3)])
                r = max((Vector(s) - c).length for s in spots)
                if r > size * 0.035:
                    continue
                for i in near:
                    o.data.vertices[i].co = c
                    dead.add(i)
                closed += 1
                print("CLOSED", os.path.basename(f), len(spots), [round(x, 3) for x in c], "radius", round(r, 4))
        if dead:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.verts.ensure_lookup_table()
            gone = [q for q in bm.faces if q.calc_area() < 1e-9]
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(o.data)
            bm.free()
    if closed:
        lib.export_fbx(os.path.abspath(f))
