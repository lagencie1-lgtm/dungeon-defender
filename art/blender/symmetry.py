"""How far a model that should be mirror-symmetric is turned or tilted (2026-12-25, the 20 cycles: four chest pieces sat a few
degrees turned on the hero, the emblem beside the middle). Finds the mirror plane that maps the model best onto itself.
  yaw    degrees the model's middle plane is turned round the upright axis (seen from above, + = its front turned to +x)
  roll   degrees it leans sideways
  off    how far the plane is from the middle of the box, share of the width
  miss   how badly the two halves differ, share of the size (over 0.02: not a symmetric model, ignore the angles)
Run: blender -b -P symmetry.py -- <key>=<fbx> ...            prints SYM lines
     blender -b -P symmetry.py -- fix <in.fbx> <out.fbx> <yaw> <roll> [z:dx,z:dx ...]     turns a model straight (paint and
         parts stay); z:dx slides the front sideways, dx at height z (shares of the box): an emblem put beside the middle"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:]


def load(fbx):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            o.data.transform(o.matrix_world)
            o.parent = None
            o.matrix_world = Matrix()
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.vertices)]


def points(objs, n):
    """points spread evenly over the surface"""
    rnd, tri, area = random.Random(1), [], []
    for o in objs:
        me = o.data
        me.calc_loop_triangles()
        for t in me.loop_triangles:
            tri.append([me.vertices[i].co for i in t.vertices])
            area.append(t.area)
    out = []
    for a, b, c in rnd.choices(tri, area, k=n):
        u, v = rnd.random(), rnd.random()
        if u + v > 1:
            u, v = 1 - u, 1 - v
        out.append(a + (b - a) * u + (c - a) * v)
    return out


def measure(objs):
    cloud = points(objs, 12000)
    lo = Vector([min(p[i] for p in cloud) for i in range(3)])
    hi = Vector([max(p[i] for p in cloud) for i in range(3)])
    size, mid = hi - lo, (lo + hi) / 2
    big = max(size)
    tree = KDTree(len(cloud))
    for i, p in enumerate(cloud):
        tree.insert(p, i)
    tree.balance()
    probe = cloud[:900]

    def cost(yaw, roll, off):
        n = Vector((math.cos(yaw) * math.cos(roll), math.sin(yaw) * math.cos(roll), math.sin(roll)))
        d = n.dot(mid) + off * size.x
        s = 0.0
        for p in probe:
            s += min(tree.find(p - 2 * (n.dot(p) - d) * n)[2], 0.08 * big)
        return s / len(probe) / big
    best = min(((cost(math.radians(y), 0.0, o), math.radians(y), 0.0, o) for y in range(-24, 25, 3) for o in (-0.06, -0.03, 0, 0.03, 0.06)))
    step = [math.radians(2), math.radians(2), 0.02]
    while step[0] > math.radians(0.12):
        moved = False
        for i in range(3):
            for s in (-1, 1):
                q = list(best[1:])
                q[i] += s * step[i]
                c = cost(*q)
                if c < best[0] - 1e-7:
                    best, moved = (c, *q), True
        if not moved:
            step = [k / 2 for k in step]
    return best, size


if args[0] == "fix":
    src, out, yaw, roll = args[1], args[2], math.radians(float(args[3])), math.radians(float(args[4]))
    objs = load(src)
    # the plane's normal back onto x
    n = Vector((math.cos(yaw) * math.cos(roll), math.sin(yaw) * math.cos(roll), math.sin(roll)))
    turn = n.rotation_difference(Vector((1, 0, 0))).to_matrix().to_4x4()
    for o in objs:
        o.data.transform(turn)
    if len(args) > 5:
        slide = sorted(tuple(map(float, q.split(":"))) for q in args[5].split(","))
        v = [p.co for o in objs for p in o.data.vertices]
        lo, hi = [min(p[i] for p in v) for i in range(3)], [max(p[i] for p in v) for i in range(3)]
        size, mid = [b - a for a, b in zip(lo, hi)], [(a + b) / 2 for a, b in zip(lo, hi)]
        for p in v:
            x, y, z = ((p[i] - mid[i]) / size[i] for i in range(3))
            d = slide[0][1] if z <= slide[0][0] else slide[-1][1]
            for (z0, d0), (z1, d1) in zip(slide, slide[1:]):
                if z0 <= z <= z1:
                    t = (z - z0) / (z1 - z0)
                    d = d0 + (d1 - d0) * t * t * (3 - 2 * t)
            f = max(0.0, min(1.0, (0.08 - y) / 0.3))          # (all of it in front, nothing behind the middle)
            e = max(0.0, min(1.0, (0.36 - abs(x)) / 0.22))    # (nothing at the sides)
            p.x += d * size[0] * f * f * (3 - 2 * f) * e * e * (3 - 2 * e)
    sys.path.append(os.path.dirname(os.path.abspath(__file__)))
    import lib
    lib.export_fbx(os.path.abspath(out))
    print("FIXED", out)
else:
    for item in args:
        key, fbx = item.split("=", 1)
        try:
            (c, yaw, roll, off), size = measure(load(fbx))
            print("SYM %-34s miss %.4f yaw %6.1f roll %5.1f off %6.3f  size %.2f %.2f %.2f" % (
                key, c, math.degrees(yaw), math.degrees(roll), off, *size), flush=True)
        except Exception as e:  # noqa: BLE001
            print("SYM", key, "failed", e, flush=True)
