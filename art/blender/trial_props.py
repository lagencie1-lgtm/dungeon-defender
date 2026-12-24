"""Rebuilt small props for the 2026-12-24 trial "better without a new Tripo model": the same pieces the blind check graded
lowest, built again from chunky bevelled parts (real wedge stones, single shingles, lumps of coal), 1024 px paint.
Run: blender -b -P trial_props.py -- out.fbx <well|coal|pad_crystal>"""
import math
import os
import random
import sys

import bpy
import bmesh

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
import paint  # noqa: E402
from paint import bevel, smooth  # noqa: E402

W = (1, 1, 1)
args = sys.argv[sys.argv.index("--") + 1:]
out, name = os.path.abspath(args[0]), args[1]
rnd = random.Random(7)
lib.reset()
paint.setup()
count = 0


def mesh(verts, faces, round_=0.0):
    global count
    count += 1
    me = bpy.data.meshes.new("T%d" % count)
    me.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("T%d" % count, me)
    bpy.context.scene.collection.objects.link(o)
    lib._paint(o, W)
    if round_:
        bevel(o, round_, 2)
    return o


def wedge(a0, a1, r0, r1, z0, z1, round_=0.08, steps=2, lean=0.0):
    """a stone of a ring: from angle a0 to a1, radius r0 to r1"""
    v, n = [], steps + 1
    for z, k in ((z0, 0.0), (z1, lean)):
        for r in (r0, r1):
            for i in range(n):
                a = a0 + (a1 - a0) * i / steps
                v.append((math.cos(a) * (r - k), math.sin(a) * (r - k), z))
    lo_in, lo_out, hi_in, hi_out = 0, n, 2 * n, 3 * n
    f = []
    f.append([lo_in + i for i in range(n)] + [lo_out + i for i in reversed(range(n))])
    f.append([hi_in + i for i in range(n)] + [hi_out + i for i in reversed(range(n))])
    for i in range(steps):
        f.append([lo_in + i, lo_in + i + 1, hi_in + i + 1, hi_in + i])
        f.append([lo_out + i, lo_out + i + 1, hi_out + i + 1, hi_out + i])
    f.append([lo_in, lo_out, hi_out, hi_in])
    f.append([lo_in + steps, lo_out + steps, hi_out + steps, hi_in + steps])
    return mesh(v, f, round_)


def beam(a, b, r0, r1=None, verts=8, key="wood_dark", tint=W, tile=1.6):
    from mathutils import Vector
    a, b = Vector(a), Vector(b)
    d = b - a
    c = lib.cone("beam", r0, d.length, (0, 0, 0), W, vertices=verts, radius_top=r1 if r1 is not None else r0)
    c.rotation_mode = "QUATERNION"
    c.rotation_quaternion = d.to_track_quat("Z", "Y")
    c.location = (a + b) / 2
    return paint.paint(smooth(c, 50), key, tint, tile)


def crystal(at, h, r, lean, turn, tint=(0.55, 0.95, 1.15)):
    """one solid six-sided crystal with a joined pointed tip"""
    v = []
    for z, k in ((0, 0.8), (h * 0.62, 1.0), (h, 0.0)):
        if k:
            v += [(math.cos(i * math.pi / 3) * r * k, math.sin(i * math.pi / 3) * r * k, z) for i in range(6)]
        else:
            v.append((r * 0.15, 0, z))
    f = [list(range(6))] + [[i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i] for i in range(6)] + [[6 + i, 6 + (i + 1) % 6, 12] for i in range(6)]
    o = mesh(v, f, 0.03)
    o.rotation_euler = (lean[0], lean[1], turn)
    o.location = at
    return paint.paint(o, "crystal", tint, 2.5)


if name == "well":
    for row, (z0, z1, n) in enumerate(((0, 0.8, 9), (0.8, 1.5, 9))):
        for i in range(n):
            a = (i + 0.5 * row) / n * math.tau
            s = wedge(a + 0.018, a + math.tau / n - 0.018, 1.62, 2.3 - 0.06 * row + rnd.uniform(-0.05, 0.05), z0, z1 - 0.03, 0.09)
            paint.paint(s, None, tuple(c * rnd.uniform(0.88, 1.08) for c in (0.6, 0.57, 0.53)))
    for i in range(8):      # the rim: wide flat stones that overhang
        a = i / 8 * math.tau + 0.2
        s = wedge(a + 0.02, a + math.tau / 8 - 0.02, 1.5, 2.48 + rnd.uniform(-0.05, 0.05), 1.5, 1.86, 0.1)
        paint.paint(s, None, tuple(c * rnd.uniform(0.95, 1.08) for c in (0.74, 0.7, 0.63)))
    for z in (0.4, 1.2):   # (no light through the joints)
        paint.paint(wedge(0, math.pi, 1.75, 2.1, z - 0.4, z + 0.35, 0, 12), None, (0.3, 0.28, 0.27))
        paint.paint(wedge(math.pi, math.tau, 1.75, 2.1, z - 0.4, z + 0.35, 0, 12), None, (0.3, 0.28, 0.27))
    paint.paint(lib.cylinder("Water", 1.62, 0.1, (0, 0, 0.95), W, vertices=24), None, (0.16, 0.42, 0.56))
    for x in (-1.98, 1.98):
        paint.paint(bevel(lib.box("Post", (0.46, 0.5, 3.5), (x, 0, 3.2), W), 0.07), "wood_dark", (1.15, 1.05, 1.0), 2.2)
        for y in (-1, 1):   # braces under the roof
            beam((x, 0.1 * y, 3.7), (x, 1.05 * y, 4.75), 0.13, verts=6, tint=(1.2, 1.1, 1.0))
    beam((-2.55, 0, 3.75), (2.55, 0, 3.75), 0.2, verts=10, key="wood", tile=1.6)
    for k in range(5):      # rope wound round the spindle, the rope and the bucket on it
        bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.075, major_segments=12, minor_segments=6,
                                         location=(-0.3 + k * 0.15, 0, 3.75), rotation=(0, math.pi / 2, 0))
        o = bpy.context.active_object
        lib._paint(o, W)
        paint.paint(o, None, (0.8, 0.66, 0.42))
    beam((0, -0.25, 3.75), (0, -0.25, 2.95), 0.07, verts=6, key=None, tint=(0.8, 0.66, 0.42))
    beam((2.55, 0, 3.75), (2.85, 0, 3.2), 0.1, verts=6, key="iron")      # the crank
    beam((2.8, 0, 3.2), (3.2, 0, 3.2), 0.1, verts=6, key="wood")
    b = lib.cone("Bucket", 0.36, 0.72, (0, -0.25, 2.3), W, vertices=12, radius_top=0.48)
    paint.paint(smooth(b), "wood", (1.05, 0.95, 0.85), 1.3)
    for z, r in ((2.1, 0.42), (2.52, 0.48)):
        paint.paint(lib.cylinder("Hoop", r, 0.1, (0, -0.25, z), W, vertices=12), "iron", W, 1.0)
    for y in (-0.44, 0.44):
        beam((0, -0.25 + y, 2.6), (0, -0.25, 3.0), 0.04, verts=5, key="iron")
    # a gable roof of single thick shingles, three rows a side
    for side in (-1, 1):
        pitch = math.atan2(1.55, 1.95)
        paint.paint(lib.box("Under", (5.7, 2.3, 0.1), (0, side * 1.0, 5.3), W, rotation=(-side * pitch, 0, 0)), None, (0.3, 0.2, 0.13))
        pitch = math.atan2(1.55, 1.95)
        for row in range(4):
            t = row / 4
            n = 6
            for i in range(n):
                x = (i - (n - 1) / 2) * 0.98 + (0.22 if row % 2 else -0.12)
                y, z = side * (2.0 * (1 - t) - 0.18), 4.62 + 1.6 * t
                s = bevel(lib.box("Sh", (1.0, 0.86, 0.17), (x, y, z + rnd.uniform(-0.02, 0.03)), W,
                                  rotation=(-side * (pitch - 0.14), rnd.uniform(-0.02, 0.02), rnd.uniform(-0.03, 0.03))), 0.06)
                paint.paint(s, None, tuple(c * rnd.uniform(0.86, 1.1) for c in (0.36, 0.47, 0.25)))
        for x in (-2.4, 2.4):
            beam((x, side * 2.05, 4.42), (x, 0, 6.05), 0.13, verts=6, tint=(1.15, 1.05, 1.0))
    paint.paint(bevel(lib.box("Ridge", (6.1, 0.42, 0.3), (0, 0, 6.2), W), 0.09), "wood_dark", (1.2, 1.1, 1.0), 2.0)
elif name == "coal":
    # a low timber bunk heaped with angular coal, a shovel stuck in it
    for y in (-1.25, 1.25):
        paint.paint(bevel(lib.box("Side", (3.3, 0.2, 0.62), (0, y, 0.36), W), 0.05), "wood", (0.95, 0.9, 0.85), 1.8)
    for x in (-1.55, 1.55):
        paint.paint(bevel(lib.box("End", (0.2, 2.5, 0.62), (x, 0, 0.36), W), 0.05), "wood", (0.95, 0.9, 0.85), 1.8)
        for y in (-1.25, 1.25):
            paint.paint(bevel(lib.box("Peg", (0.34, 0.34, 0.95), (x, y, 0.47), W), 0.06), "wood_dark", (1.15, 1.05, 1.0), 1.6)
    paint.paint(lib.cylinder("Dust", 1.0, 0.5, (0, 0, 0.3), W, vertices=10), None, (0.13, 0.13, 0.16)).scale = (1.45, 1.15, 1)

    def lump(x, y, z, r):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(x, y, z), rotation=(rnd.uniform(0, 3), rnd.uniform(0, 3), rnd.uniform(0, 3)))
        o = bpy.context.active_object
        for v in o.data.vertices:
            v.co *= rnd.uniform(0.82, 1.15)
        lib._paint(o, W)
        bevel(o, r * 0.12, 1)
        g = rnd.uniform(0.17, 0.27)
        paint.paint(o, None, (g, g * 1.02, g * 1.2))
    for i in range(12):
        a = i / 12 * math.tau
        lump(math.cos(a) * 1.1, math.sin(a) * 0.82, 0.68, rnd.uniform(0.34, 0.42))
    for i in range(6):
        a = i / 6 * math.tau + 0.3
        lump(math.cos(a) * 0.58, math.sin(a) * 0.45, 1.05, rnd.uniform(0.36, 0.45))
    lump(0.05, 0, 1.42, 0.45)
    lump(-2.0, -1.4, 0.24, 0.3)
    lump(1.0, -1.75, 0.2, 0.24)
    beam((0.55, -0.55, 1.15), (1.35, -1.0, 2.95), 0.1, verts=8, key="wood", tint=(1.1, 1.0, 0.85), tile=1.2)
    beam((1.17, -1.24, 2.98), (1.53, -0.76, 2.92), 0.1, verts=6, key="wood", tint=(1.1, 1.0, 0.85), tile=1.2)
    s = bevel(lib.box("Blade", (0.72, 0.1, 0.85), (0.42, -0.5, 0.98), W, rotation=(0.24, 0.4, 0.5)), 0.04)
    paint.paint(s, "iron", (1.25, 1.25, 1.3), 1.2)
elif name == "pad_crystal":
    c = bevel(lib.cylinder("Mid", 1.35, 0.36, (0, 0, 0.18), W, vertices=8), 0.09)
    paint.paint(c, None, (0.52, 0.46, 0.68))
    for r0, r1, n, h, tw in ((1.45, 2.45, 7, 0.32, 0.2), (2.55, 3.5, 11, 0.28, 0.0)):
        for i in range(n):
            a = i / n * math.tau + tw
            s = wedge(a + 0.05 / r0, a + math.tau / n - 0.05 / r0, r0, r1 + rnd.uniform(-0.12, 0.1), 0, h + rnd.uniform(-0.03, 0.03), 0.08)
            g = rnd.uniform(0.92, 1.25)
            paint.paint(s, None, (0.42 * g, 0.36 * g, 0.56 * g))
    paint.paint(lib.cylinder("Bed", 3.35, 0.14, (0, 0, 0.07), W, vertices=24), None, (0.17, 0.14, 0.28))
    for a, h in ((0.5, 1.0), (2.7, 0.85), (4.6, 1.1)):
        for k, (da, dr, m) in enumerate(((0, 0, 1.0), (0.13, 0.12, 0.62), (-0.12, 0.05, 0.5))):
            crystal((math.cos(a + da) * (3.35 + dr), math.sin(a + da) * (3.35 + dr), 0.0), h * m, 0.2 * (0.6 + 0.4 * m),
                    (-math.sin(a) * 0.35, math.cos(a) * 0.35), k)
else:
    raise SystemExit("unknown piece " + name)

parts = paint.bake("trial_" + name, out[:-4] + "_paint.png", 1024)
print("TRIANGLES", lib.triangles(parts))
lib.export_fbx(out)
print("EXPORTED", out)
