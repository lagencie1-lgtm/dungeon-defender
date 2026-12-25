"""Blender: where the head goes INSIDE each headwear model (helm, hood, crown), measured with rays, so HeroService
can fit it like a Roblox rigid accessory: the inner ceiling of the shell on the top of the head, the inner walls
round the head. (PR 33 round 2, Lemp's crops: fitted by the WHOLE model's height and box, a plume, crest or scarf
made the shell too small and off centre; the head poked out at the front and below.)

Per model, from the middle of its box seen from above:
  ceiling  - a ray from far below straight up the middle: the first face it meets from inside (the shell's ceiling;
             a crown has no ceiling: its lowest edge is used, the head goes through it)
  walls    - rays out sideways from 30 % of the shell's height below the ceiling: left, right, front, back inner walls
             (an open face or open back meets nothing: that side is left open)
Writes src/shared/HelmCentres.luau, all as fractions of the model's box size from the box middle, Roblox axes
(x right, y up, z back; Roblox x = -Blender x, z = +Blender y: the importer turns the model
180 degrees, helm cycle 3: the Cinderforge helm sat off to one side; Blender z up, -y front).
Run: blender -b -P art/tripo/helm_centre.py
"""
import glob
import math
import os

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "src", "shared", "HelmCentres.luau")

jobs = []
for kind in ("helm", "hood", "crown"):
    base = os.path.join(HERE, "gear_" + kind, "game", "final.fbx")
    if os.path.exists(base):
        jobs.append(("gear_" + kind, kind, base))
    for path in sorted(glob.glob(os.path.join(HERE, "sets", "*", kind, "game", "final.fbx"))):
        s = path.split(os.sep)[-4]
        jobs.append(("gear_%s_%s" % (kind, s.lower()), kind, path))

# (2026-12-25, the 20 cycles: pieces turned straight, art/blender/symmetry.py) with "-- cycles" only the pieces in art/cycles
# are measured and only their lines in the table change
import sys  # noqa: E402
CYCLES = "cycles" in sys.argv
if CYCLES:
    jobs = []
    for path in sorted(glob.glob(os.path.join(ROOT, "art", "cycles", "gear_*.fbx"))):
        name = os.path.basename(path)[:-4]
        if name.split("_")[1] in ("helm", "hood", "crown"):
            jobs.append((name, name.split("_")[1], path))

rows = []
for name, kind, path in jobs:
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
    # the shell's horizontal middle: the middle of the widest ring (slices through the top 70 %)
    best = None
    for k in range(10, 70):
        z = hi.z - size.z * k / 100
        ring = [v for v in verts if abs(v.z - z) < size.z * 0.012]
        if len(ring) < 12:
            continue
        w = max(v.x for v in ring) - min(v.x for v in ring)
        if best is None or w > best[0]:
            best = (w, z, (max(v.x for v in ring) + min(v.x for v in ring)) / 2, (max(v.y for v in ring) + min(v.y for v in ring)) / 2)
    _, zr, cx, cy = best
    def measure(cx, cy):
        axis = Vector((cx, cy, 0))
        if kind == "crown":
            ceiling = min(v.z for v in verts if abs(v.x - cx) < size.x * 0.5)
            ceiling = lo.z
        else:
            hit = tree.ray_cast(Vector((cx, cy, lo.z - 1)), Vector((0, 0, 1)))
            ceiling = hit[0].z if hit[0] else hi.z
            # (the first face from below can be a scarf or cape under the shell: step up through faces until the hit is
            # within the shell's top 60 %)
            z0 = lo.z - 1
            for _ in range(8):
                hit = tree.ray_cast(Vector((cx, cy, z0)), Vector((0, 0, 1)))
                if not hit[0]:
                    break
                if hit[0].z >= hi.z - size.z * 0.6:
                    ceiling = hit[0].z
                    break
                z0 = hit[0].z + 1e-3
        probe_z = ceiling - (size.z * 0.3 if kind != "crown" else -size.z * 0.15)
        # A SOLID model (Tripo meshes are often closed: no hollow for the head) has no inside: the "ceiling" found is its
        # outer top and the "walls" its outer walls. Seen by counting faces on a ray straight up from the probe point: an
        # odd count means the point is inside the solid. Then the head goes into the solid: its top a shell's thickness
        # (SOLID_SHELL of the height) under the outer top, and the inner size a shell's thickness inside the outer size.
        count, z0 = 0, probe_z
        for _ in range(30):
            hh = tree.ray_cast(Vector((cx, cy, z0)), Vector((0, 0, 1)))
            if not hh[0]:
                break
            count += 1
            z0 = hh[0].z + 1e-4
        solid = kind != "crown" and count % 2 == 1
        if solid:
            top_hit = tree.ray_cast(Vector((cx, cy, hi.z + 1)), Vector((0, 0, -1)))
            outer_top = top_hit[0].z if top_hit[0] else hi.z
            ceiling = outer_top - size.z * 0.10
            probe_z = ceiling - size.z * 0.3
        walls = {}
        for key, d in (("left", Vector((-1, 0, 0))), ("right", Vector((1, 0, 0))), ("front", Vector((0, -1, 0))), ("back", Vector((0, 1, 0)))):
            if solid:
                # (from outside in: the outer wall, then a shell's thickness inside it)
                start = Vector((cx, cy, probe_z)) + d * max(size.x, size.y) * 2
                h = tree.ray_cast(start, -d, max(size.x, size.y) * 4)
                walls[key] = ((h[0] - Vector((cx, cy, probe_z))).length - size.z * 0.08) if h[0] else None
            else:
                h = tree.ray_cast(Vector((cx, cy, probe_z)), d, max(size.x, size.y) * 2)
                walls[key] = (h[0] - Vector((cx, cy, probe_z))).length if h[0] else None
                if CYCLES and key == "front" and not h[0]:     # (a T-shaped visor: the ray went out through the slot)
                    side = [tree.ray_cast(Vector((cx + k * size.x, cy, probe_z)), d, max(size.x, size.y) * 2)[0] for k in (-0.16, 0.16)]
                    side = [cy - q.y for q in side if q]
                    walls[key] = sum(side) / len(side) if side else None
        return ceiling, walls, solid
    # (cycle 2: the widest ring can be a plume's: the middle is then refined from the inner walls the rays find,
    # three times, so it is the middle of the space the head goes into)
    for _ in range(3):
        ceiling, walls, solid = measure(cx, cy)
        if walls["left"] and walls["right"]:
            cx += (walls["right"] - walls["left"]) / 2
        if walls["front"] and walls["back"]:
            cy += (walls["back"] - walls["front"]) / 2
    ceiling, walls, solid = measure(cx, cy)
    if solid and kind == "hood" and walls["front"] and walls["back"]:
        # (helm cycle 4, blind judge: "the face sits too deep inside the hood") a solid hood has a shallow face pocket
        # in front: the head goes forward until its face is at the pocket's back wall (2 % of the depth into it), so
        # the face shows in the opening. The pocket wall: rays from the front at three heights, the median first hit.
        probe = ceiling - size.z * 0.3
        hits = sorted(h[0].y for h in (tree.ray_cast(Vector((cx, lo.y - 1, probe + dz)), Vector((0, 1, 0)))
                                       for dz in (-0.1 * size.z, 0, 0.1 * size.z)) if h[0])
        if hits:
            depth = walls["front"] + walls["back"]
            pocket = hits[len(hits) // 2]
            cy = pocket + depth / 2 - 0.02 * size.y
            walls["front"] = walls["back"] = depth / 2
            print("POCKET", name, "wall %.3f" % ((pocket - lo.y) / size.y), "centre moved to %.3f" % ((cy - lo.y) / size.y))
    if not solid and kind == "helm" and walls["left"] and walls["right"] and walls["front"] and walls["back"]:
        # (cycle 8, preview judge: the remade Cinderforge helm 5/10, "head clips above the visor": its dome slopes down
        # in front, and the head's flat top reaches out to its edge) the ceiling is the LOWEST inner ceiling over a ring
        # round the middle, 0.7 of the way to the inner walls (rays straight up; a hit below the probe height, a visor
        # rim, does not count)
        probe = ceiling - size.z * 0.3
        low = ceiling
        for k in range(8):
            a = k * 3.14159 / 4
            rx = (walls["right"] if math.cos(a) > 0 else walls["left"]) * 0.7 * math.cos(a)
            ry = (walls["back"] if math.sin(a) > 0 else walls["front"]) * 0.7 * math.sin(a)
            h = tree.ray_cast(Vector((cx + rx, cy + ry, probe)), Vector((0, 0, 1)), size.z)
            if h[0] and h[0].z < low:
                low = h[0].z
        if low < ceiling:
            print("RING CEILING", name, "%.3f -> %.3f" % ((ceiling - mid.z) / size.z, (low - mid.z) / size.z))
            ceiling = low
    # (cycle 8b: with the ring ceiling the helm sits higher and "a strip of the head shows below the rim at the
    # sides and back") the rim: the lowest height where the back, left and right walls all still stand, rays from
    # outside in, stepping down from the probe; HeroService stretches the helm down to the head's bottom from it
    rim = None
    if kind == "helm" and walls["left"] and walls["right"] and walls["back"]:
        probe = ceiling - size.z * 0.3
        z = probe
        while z > lo.z:
            ok = True
            for d, wall in ((Vector((1, 0, 0)), walls["right"]), (Vector((-1, 0, 0)), walls["left"]), (Vector((0, 1, 0)), walls["back"])):
                c = Vector((cx, cy, z))
                h = tree.ray_cast(c + d * max(size.x, size.y) * 2, -d, max(size.x, size.y) * 4)
                if not h[0] or (h[0] - c).length > wall * 1.25:
                    ok = False
            if not ok:
                break
            rim = z
            z -= size.z * 0.01
    inner_w = (walls["left"] or 0) + (walls["right"] or 0) if walls["left"] and walls["right"] else None
    inner_d = (walls["front"] or 0) + (walls["back"] or 0) if walls["front"] and walls["back"] else None
    # Roblox axes: x = x, y = z, z = y (front is -z in Roblox and -y here; cycle 1 had z = -y: the Cinderforge helm
    # moved the wrong way and the back of the head poked out)
    r = dict(name=name, cx=-(cx - mid.x) / size.x, cz=(cy - mid.y) / size.y, ceiling=(ceiling - mid.z) / size.z,
             w=(inner_w / size.x) if inner_w else 0, d=(inner_d / size.y) if inner_d else 0,
             back=(walls["back"] / size.y) if walls["back"] else 0, front=(walls["front"] / size.y) if walls["front"] else 0,
             size=tuple(size), rim=((rim - mid.z) / size.z) if rim is not None else -0.5)
    rows.append(r)
    print("SOLID" if solid else "HOLLOW", end=" ")
    print("rim %+.3f" % r["rim"], end=" ")
    print("CENTRE %-30s cx %+.3f cz %+.3f ceiling %+.3f inner w %.3f d %.3f front %.3f back %.3f size %.2f %.2f %.2f"
          % (name, r["cx"], r["cz"], r["ceiling"], r["w"], r["d"], r["front"], r["back"], *size))

if CYCLES:
    text = open(OUT, encoding="utf-8").read().split("\n")
    for r in rows:
        line = ("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), w = %.3f, d = %.3f, front = %.3f, back = %.3f, rim = %.3f },\n"
                % (r["name"], r["cx"], r["ceiling"], r["cz"], r["w"], r["d"], r["front"], r["back"], r["rim"])).rstrip("\n")
        text = [line if ln.startswith("\t" + r["name"] + " =") else ln for ln in text]
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(text))
    print("changed", OUT, len(rows))
    sys.exit()

with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Where the head goes inside each headwear model (art/tripo/helm_centre.py, Blender rays; do not edit).\n"
            "-- Fractions of the model's box size, from the box middle, Roblox axes (x right, y up, z back):\n"
            "-- centre = the shell's middle (x, z) and its inner ceiling (y); w, d = the inner width and depth (0: open);\n"
            "-- front, back = from the middle to the inner front and back wall (0: open); rim = the lowest height its back and\n"
            "-- side walls still stand (y).\n"
            "return {\n")
    for r in rows:
        f.write("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), w = %.3f, d = %.3f, front = %.3f, back = %.3f, rim = %.3f },\n"
                % (r["name"], r["cx"], r["ceiling"], r["cz"], r["w"], r["d"], r["front"], r["back"], r["rim"]))
    f.write("}\n")
print("wrote", OUT, len(rows))
