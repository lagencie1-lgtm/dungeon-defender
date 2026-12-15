"""Blender: where the upper arm goes INSIDE each shoulder pad (sets/<Set>/pad<l|r>/game/final.fbx, cut out of the armour
by armour_split.py), measured with rays, so HeroService fits the pad round the arm like a cap (pad preview,
2026-12-14: sized by its outside, the blocky Roblox arm came out through the pad).
Rays straight up from under the pad on a grid: where the first hit is a downward-facing face in the pad's upper part,
the point is under the pad's ceiling (inside the cap). The footprint of those points is the cavity: its middle (x, z),
its width and depth; the ceiling is the median height of those hits.
Writes src/shared/PadCentres.luau, fractions of the model's box size from the box middle, Roblox axes (x right, y up,
z back; Roblox x = -Blender x, z = +Blender y, as armor_centre.py).
Run: blender -b -P art/tripo/pad_centre.py
"""
import glob
import os
import statistics

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "src", "shared", "PadCentres.luau")
N = 48           # grid points across
CEIL_ABOVE = 0.35   # a ceiling hit counts above this share of the pad's height
SOLID_W = 0.35      # a cavity narrower than this share of the width: a solid pad
SOLID_CEIL = 0.3

rows = []
for path in sorted(glob.glob(os.path.join(HERE, "sets", "*", "pad?", "game", "final.fbx"))):
    parts = path.replace("\\", "/").split("/")
    name = "gear_%s_%s" % (parts[-3], parts[-4].lower())
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    verts, polys = [], []
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH" and not ob.name.startswith("c_"):
            off = len(verts)
            verts += [ob.matrix_world @ v.co for v in ob.data.vertices]
            polys += [[off + i for i in p.vertices] for p in ob.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    lo = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
    hi = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
    size, mid = hi - lo, (lo + hi) / 2
    pts, ceil = [], []
    for i in range(N):
        for j in range(N):
            x = lo.x + size.x * (i + 0.5) / N
            y = lo.y + size.y * (j + 0.5) / N
            h = tree.ray_cast(Vector((x, y, lo.z - 1)), Vector((0, 0, 1)))
            if h[0] and h[1].z < 0 and h[0].z > lo.z + CEIL_ABOVE * size.z:
                pts.append((x, y))
                ceil.append(h[0].z)
    if len(pts) < 10:
        print("NO CAVITY", name, len(pts))
        continue
    xs, ys = sorted(p[0] for p in pts), sorted(p[1] for p in pts)
    # (the footprint between its 5th and 95th percentiles: a stray ray through a gap is not the arm's room)
    k = max(1, len(xs) // 20)
    x0, x1, y0, y1 = xs[k], xs[-1 - k], ys[k], ys[-1 - k]
    c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, statistics.median(ceil)))
    row = {"name": name, "cx": -(c.x - mid.x) / size.x, "cz": (c.y - mid.y) / size.y, "ceil": (c.z - mid.z) / size.z,
           "w": (x1 - x0) / size.x, "d": (y1 - y0) / size.y, "n": len(pts)}
    if row["w"] < SOLID_W:
        # (a solid pad - the Riftkeeper crystal pauldrons are closed blocks - has no room inside: it sits ON the arm,
        # the arm's top SOLID_CEIL of its height above its bottom, the arm under its middle 0.6 of its width)
        row.update({"cx": 0.0, "cz": 0.0, "ceil": SOLID_CEIL - 0.5, "w": 0.6, "d": 0.7})
        print("SOLID", name)
    rows.append(row)
    print("PAD %-24s cx %+.3f cz %+.3f ceil %+.3f inner w %.3f d %.3f (%d rays) size %.2f %.2f %.2f" % (
        name, row["cx"], row["cz"], row["ceil"], row["w"], row["d"], row["n"], size.x, size.y, size.z), flush=True)

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Where the upper arm goes inside each shoulder pad (art/tripo/pad_centre.py, Blender rays; do not edit).\n")
    f.write("-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):\n")
    f.write("-- centre = the cavity's middle (x, z) and its ceiling (y); w, d = its width and depth.\n")
    f.write("return {\n")
    for r in rows:
        f.write("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), w = %.3f, d = %.3f },\n" % (
            r["name"], r["cx"], r["ceil"], r["cz"], r["w"], r["d"]))
    f.write("}\n")
print("wrote", OUT, len(rows))
