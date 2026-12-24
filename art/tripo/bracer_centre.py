"""Blender: where the forearm goes INSIDE each bracer model (art/tripo/armguards.py), measured with rays like the
helms (helm_centre.py), so HeroService fits it round each avatar's LowerArm: the tube's middle and its inner width and
depth, at a quarter, half and three quarters of its height (the narrowest counts: the arm must pass all of them).
A closed (solid) Tripo mesh has no hollow: measured from outside in, less a wall's thickness (8 % of the width).
Writes src/shared/BracerCentres.luau as fractions of the model's box size from the box middle, Roblox axes
(x right, y up, z back; Roblox x = -Blender x, z = +Blender y, as in helm_centre.py).
Run: blender -b -P art/tripo/bracer_centre.py
"""
import glob
import json
import os

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "src", "shared", "BracerCentres.luau")

KEEP = json.load(open(os.path.join(ROOT, "reviews", "redo-20261224", "keep_live.json"), encoding="utf-8"))
rows = []
# (2026-12-15) the leg guards too (legguards.py): greave round LowerLeg, cuisse round UpperLeg, fitted like bracers
paths = [p for k in ("bracer", "greave", "cuisse")
         for p in sorted(glob.glob(os.path.join(HERE, "sets", "*", k, "game", "final.fbx")))]
for path in paths:
    s = path.split(os.sep)[-4]
    name = "gear_%s_%s" % (path.split(os.sep)[-3], s.lower())
    # (2026-12-24) a guard built again without Tripo is the live one, unless it kept its live look
    again = os.path.join(ROOT, "art", "redo", "game", name + ".fbx")
    if os.path.exists(again) and name not in KEEP:
        path = again
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    verts, polys = [], []
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            off = len(verts)
            verts += [ob.matrix_world @ v.co for v in ob.data.vertices]
            polys += [[off + i for i in p.vertices] for p in ob.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    lo = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
    hi = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
    mid, size = (lo + hi) / 2, hi - lo
    reach = max(size.x, size.y) * 2
    cx, cy = mid.x, mid.y
    ws, ds, solid = [], [], False
    for _ in range(3):   # (the middle refined from the walls found, as helm_centre.py)
        ws, ds, xs, ys = [], [], [], []
        for f in (0.25, 0.5, 0.75):
            z = lo.z + size.z * f
            c = Vector((cx, cy, z))
            # inside the solid? count faces on a ray straight up
            n, z0 = 0, z
            for _ in range(30):
                h = tree.ray_cast(Vector((cx, cy, z0)), Vector((0, 0, 1)))
                if not h[0]:
                    break
                n += 1
                z0 = h[0].z + 1e-4
            solid = n % 2 == 1
            walls = {}
            for key, d in (("l", Vector((-1, 0, 0))), ("r", Vector((1, 0, 0))), ("f", Vector((0, -1, 0))), ("b", Vector((0, 1, 0)))):
                if solid:
                    h = tree.ray_cast(c + d * reach, -d, reach * 2)
                    walls[key] = (h[0] - c).length - size.x * 0.08 if h[0] else 0
                else:
                    h = tree.ray_cast(c, d, reach)
                    walls[key] = (h[0] - c).length if h[0] else 0
            ws.append(walls["l"] + walls["r"])
            ds.append(walls["f"] + walls["b"])
            xs.append((walls["r"] - walls["l"]) / 2)
            ys.append((walls["b"] - walls["f"]) / 2)
        cx += sum(xs) / 3
        cy += sum(ys) / 3
    r = dict(name=name, cx=-(cx - mid.x) / size.x, cz=(cy - mid.y) / size.y, w=min(ws) / size.x, d=min(ds) / size.y)
    rows.append(r)
    print("SOLID" if solid else "HOLLOW", "BRACER %-24s cx %+.3f cz %+.3f inner w %.3f d %.3f size %.2f %.2f %.2f"
          % (name, r["cx"], r["cz"], r["w"], r["d"], *size))

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Where the forearm goes inside each bracer model (art/tripo/bracer_centre.py, Blender rays; do not edit).\n"
            "-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):\n"
            "-- centre = the tube's middle (x, z); w, d = its narrowest inner width and depth.\n"
            "return {\n")
    for r in rows:
        f.write("\t%s = { centre = Vector3.new(%.3f, 0, %.3f), w = %.3f, d = %.3f },\n" % (r["name"], r["cx"], r["cz"], r["w"], r["d"]))
    f.write("}\n")
print("wrote", OUT, len(rows))
