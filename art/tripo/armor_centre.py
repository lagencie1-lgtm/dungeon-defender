"""Blender: where the torso goes INSIDE each armour model (chestplate, mail, tunic), measured with rays, so HeroService
can fit it round the Roblox torso like the helms (helm_centre.py): the barrel's inner walls round UpperTorso, its
shoulder ceiling on the top of UpperTorso, its lower edge towards the bottom of LowerTorso.
(Gear fit cycles, 2026-12-13: fitted by the whole model's width, the chest pieces read as a narrow strip on the
shirt; Tripo armour is shaped for a person, tall and narrow, the Roblox torso is wide and short.)

Per model, from the middle of the barrel seen from above:
  walls    - rays out sideways at 8 heights through the barrel (between the lower edge and the shoulders): the
             narrowest inner width and depth are kept (the torso box must fit everywhere). A SOLID model (closed
             Tripo mesh) is measured from outside in, minus a shell's thickness.
  shoulder - rays from above beside the neck: the top of the shoulders (y in centre).
  waist    - the narrowest outer width in the lower 40 % (it must still cover the tops of the legs).
  bottom   - the model's lowest point.
Writes src/shared/ArmorCentres.luau, fractions of the model's box size from the box middle, Roblox axes
(x right, y up, z back; Roblox x = -Blender x, z = +Blender y: the importer turns the model
180 degrees, helm cycle 3: the Cinderforge helm sat off to one side; Blender z up, -y front, so Roblox z = +Blender y).
Run: blender -b -P art/tripo/armor_centre.py
"""
import glob
import os

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "src", "shared", "ArmorCentres.luau")
SHELL = 0.05   # a solid model's wall thickness, share of its width

jobs = []
for kind in ("chestplate", "mail", "tunic"):
    base = os.path.join(HERE, "gear_" + kind, "game", "final.fbx")
    if os.path.exists(base):
        jobs.append(("gear_" + kind, base))
    for path in sorted(glob.glob(os.path.join(HERE, "sets", "*", kind, "game", "final.fbx"))):
        s = path.replace("\\", "/").split("/")[-4]
        jobs.append(("gear_%s_%s" % (kind, s.lower()), path))

# (2026-12-25, the 20 cycles: pieces turned straight, art/blender/symmetry.py) with "-- cycles" only the pieces in art/cycles
# are measured and only their lines in the table change
import sys  # noqa: E402
CYCLES = "cycles" in sys.argv
if CYCLES:
    jobs = []
    for path in sorted(glob.glob(os.path.join(ROOT, "art", "cycles", "gear_*.fbx"))):
        name = os.path.basename(path)[:-4]
        if name.split("_")[1] in ("chestplate", "mail", "tunic"):
            jobs.append((name, path))

rows = []
for name, path in jobs:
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
    far = max(size.x, size.y) * 3

    def inside(p):
        count, z0 = 0, p.z
        for _ in range(40):
            h = tree.ray_cast(Vector((p.x, p.y, z0)), Vector((0, 0, 1)))
            if not h[0]:
                break
            count += 1
            z0 = h[0].z + 1e-4
        return count % 2 == 1

    def walls(cx, cy, z):
        p = Vector((cx, cy, z))
        solid = inside(p)
        out = {}
        for key, d in (("left", Vector((-1, 0, 0))), ("right", Vector((1, 0, 0))), ("front", Vector((0, -1, 0))), ("back", Vector((0, 1, 0)))):
            if solid:
                h = tree.ray_cast(p + d * far, -d, far * 2)
                out[key] = ((h[0] - p).length - size.x * SHELL) if h[0] else None
            else:
                h = tree.ray_cast(p, d, far)
                out[key] = (h[0] - p).length if h[0] else None
        return out, solid

    def shoulder_at(cx, cy):
        # the top of the shoulders: rays from above, beside the neck (a fifth to a third of the width out from the
        # middle), the median first hit (the collar and the pads are higher, the neck hole lower)
        tops = []
        for f in (0.18, 0.22, 0.26, 0.30):
            for side in (-1, 1):
                h = tree.ray_cast(Vector((cx + side * f * size.x, cy, hi.z + 1)), Vector((0, 0, -1)))
                if h[0]:
                    tops.append(h[0].z)
        tops.sort()
        return tops[len(tops) // 2] if tops else lo.z + size.z * 0.8

    def outer_width(z0, z1):
        ws = []
        for k in range(6):
            z = z0 + (z1 - z0) * k / 5
            ring = [v.x for v in verts if abs(v.z - z) < size.z * 0.015]
            if len(ring) > 8:
                ws.append(max(ring) - min(ring))
        return min(ws) if ws else size.x

    cx, cy = mid.x, mid.y
    zw = lo.z + size.z * 0.3
    for _ in range(3):   # the barrel's middle, from its inner walls at the waist
        w, _ = walls(cx, cy, zw)
        if w["left"] and w["right"]:
            cx += (w["right"] - w["left"]) / 2
        if w["front"] and w["back"]:
            cy += (w["back"] - w["front"]) / 2
    w, solid = walls(cx, cy, zw)
    ceiling = shoulder_at(cx, cy)
    bottom = lo.z
    span = ceiling - bottom
    widths, depths, solids = [], [], 0
    for k in range(8):
        z = bottom + span * (0.12 + 0.6 * k / 7)
        ww, s = walls(cx, cy, z)
        solids += s
        if ww["left"] and ww["right"]:
            widths.append(ww["left"] + ww["right"])
        if ww["front"] and ww["back"]:
            depths.append(ww["front"] + ww["back"])
    inner_w = min(widths) if widths else size.x * 0.4
    inner_d = min(depths) if depths else size.y * 0.5
    waist = outer_width(bottom + span * 0.05, bottom + span * 0.4)
    r = dict(name=name, waist=waist / size.x, cx=-(cx - mid.x) / size.x, cz=(cy - mid.y) / size.y, ceiling=(ceiling - mid.z) / size.z,
             bottom=(bottom - mid.z) / size.z, w=inner_w / size.x, d=inner_d / size.y)
    rows.append(r)
    print("ARMOUR %-28s %s cx %+.3f cz %+.3f ceiling %+.3f bottom %+.3f inner w %.3f d %.3f | size %.2f %.2f %.2f "
          "inner/height w %.2f d %.2f waist %.2f" % (name, "solid%d" % solids, r["cx"], r["cz"], r["ceiling"], r["bottom"], r["w"], r["d"],
                                          size.x, size.y, size.z, inner_w / span, inner_d / span, r["waist"]))

if CYCLES:
    text = open(OUT, encoding="utf-8").read().split("\n")
    for r in rows:
        line = ("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), bottom = %.3f, w = %.3f, d = %.3f, waist = %.3f, front = 0, back = 0 },\n"
                % (r["name"], r["cx"], r["ceiling"], r["cz"], r["bottom"], r["w"], r["d"], r["waist"])).rstrip("\n")
        text = [line if ln.startswith("\t" + r["name"] + " =") else ln for ln in text]
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(text))
    print("changed", OUT, len(rows))
    sys.exit()

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Where the torso goes inside each armour model (art/tripo/armor_centre.py, Blender rays; do not edit).\n"
            "-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):\n"
            "-- centre = the barrel's middle (x, z) and the underside of its shoulders (y); bottom = its lowest point (y);\n"
            "-- w, d = the narrowest inner width and depth of the barrel.\n"
            "return {\n")
    for r in rows:
        f.write("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), bottom = %.3f, w = %.3f, d = %.3f, waist = %.3f, front = 0, back = 0 },\n"
                % (r["name"], r["cx"], r["ceiling"], r["cz"], r["bottom"], r["w"], r["d"], r["waist"]))
    f.write("}\n")
print("wrote", OUT, len(rows))
