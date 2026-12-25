"""Small shape faults of three map models (2026-12-25), the paint layout stays as it is.
  blender -b -P art/blender/map_fixes.py -- tower|furnace|dead in.fbx out.fbx
tower:   one stone hung in the air beside the broken wall, another lay across the doorway
furnace: the four flames stood in the air in front of the wall, now they burn inside the mouth
dead:    the last piece of the trunk was twisted like a sweet wrapper, now it runs straight"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keep_normals as K  # noqa: E402
import lib  # noqa: E402

what, src, out = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
o = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
K.stash(o.data)
bm = bmesh.new()
bm.from_mesh(o.data)
M, back = o.matrix_world.copy(), o.matrix_world.inverted()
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
for v in bm.verts:
    part.setdefault(root(key(v)), []).append(v)


def box(vs):
    co = [M @ v.co for v in vs]
    return [min(c[i] for c in co) for i in range(3)], [max(c[i] for c in co) for i in range(3)]


def near(b, lo, hi):
    return all(abs(p - q) < 0.02 for p, q in zip(b[0] + b[1], lo + hi))


def move(vs, how):
    for v in vs:
        v.co = back @ Vector(how(M @ v.co))


done = 0
if what == "tower":
    for vs in list(part.values()):
        b = box(vs)
        if near(b, [-4.574, 0.838, 19.051], [-2.794, 2.26, 20.292]):
            bmesh.ops.delete(bm, geom=vs, context="VERTS")
            done += 1
        elif near(b, [0.075, -4.495, 2.631], [3.428, -3.018, 3.86]):
            move(vs, lambda c: (3.428 - (3.428 - c.x) * 0.48, c.y, c.z))
            done += 1
elif what == "furnace":
    for vs in part.values():
        lo, hi = box(vs)
        if abs(lo[1] + 5.45) < 0.01 and abs(hi[1] + 5.1) < 0.01:
            side = 4.75 if lo[0] < -2 else -0.75  # one pair left, one pair right of the middle
            move(vs, lambda c: (c.x + side, c.y + 1.0, c.z - (2.05 if side > 0 else 2.5)))
            done += 1
elif what == "dead":
    vs = max(part.values(), key=lambda p: len(set(map(key, p))))
    at = sorted(set(map(key, vs)), key=lambda k: k[2])
    n = 12
    rings = [at[i : i + n] for i in range(0, len(at), n)]
    mid = lambda r: [sum(k[i] for k in r) / len(r) for i in range(3)]  # noqa: E731
    turn = lambda k, m: math.atan2(k[1] - m[1], k[0] - m[0])  # noqa: E731
    off = lambda a, b: abs((a - b + math.pi) % (2 * math.pi) - math.pi)  # noqa: E731
    now = {k: k for k in at}  # where each point goes
    pairs = [(key(e.verts[0]), key(e.verts[1])) for e in bm.edges]
    for low, top in zip(rings, rings[1:]):
        link = [(a, b) if a in top else (b, a) for a, b in pairs if (a in top and b in low) or (a in low and b in top)]
        mt, ml = mid(top), mid(low)
        ring = sorted(top, key=lambda k: turn(k, mt))
        place = {k: i for i, k in enumerate(ring)}
        cost = lambda s: sum(off(turn(ring[(place[a] + s) % n], mt), turn(now[b], ml)) for a, b in link) / len(link)  # noqa: E731
        s = min(range(n), key=cost)
        print("RINGS", len(link), "z %.1f" % mt[2], "turned by", s, "of 12, cost %.2f to %.2f" % (cost(0), cost(s)))
        for k, i in place.items():
            now[k] = ring[(i + s) % n]
    for v in vs:
        if now[key(v)] != key(v):
            v.co = back @ Vector(now[key(v)])
            done += 1
print("CHANGED", done)
bm.to_mesh(o.data)
bm.free()
if what != "dead":  # the straight trunk needs its own normals
    K.restore(o.data)
lib.export_fbx(os.path.abspath(out))
