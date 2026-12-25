"""Turns only the lowest part of a model about its own post (a stand whose feet are crooked under a straight body).
Run: blender -b -P turn_foot.py -- in.fbx out.fbx <degrees> <top share of the height that still turns> [x y of the post]"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector
src, dst, deg, share, *post = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
v = [p.co for o in obs for p in o.data.vertices]
lo, hi = min(p.z for p in v), max(p.z for p in v)
cut = lo + (hi - lo) * float(share)
ring = [p for p in v if cut < p.z < cut + (hi - lo) * 0.08]
if post:
    c = Vector((float(post[0]), float(post[1]), 0))
else:
    c = Vector(((min(p.x for p in ring) + max(p.x for p in ring)) / 2, (min(p.y for p in ring) + max(p.y for p in ring)) / 2, 0))
turn = Matrix.Translation(c) @ Matrix.Rotation(math.radians(float(deg)), 4, "Z") @ Matrix.Translation(-c)
n = 0
for o in obs:
    # whole loose pieces only, so nothing is twisted: a piece turns when its middle is below the cut
    me = o.data
    link = [[] for _ in me.vertices]
    for e in me.edges:
        a, b = e.vertices; link[a].append(b); link[b].append(a)
    seen = [False] * len(me.vertices)
    for i in range(len(me.vertices)):
        if seen[i]: continue
        stack, group = [i], []
        seen[i] = True
        while stack:
            k = stack.pop(); group.append(k)
            for j in link[k]:
                if not seen[j]: seen[j] = True; stack.append(j)
        z = [me.vertices[k].co.z for k in group]
        whole = max(z) <= cut
        for k in group:
            if whole or me.vertices[k].co.z <= cut:
                me.vertices[k].co = turn @ me.vertices[k].co; n += 1
print("TURNED", n, "points about", tuple(round(x, 3) for x in c), "of", len(v))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(dst))
