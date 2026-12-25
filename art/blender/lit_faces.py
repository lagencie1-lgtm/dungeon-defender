"""Faces that point outwards but are lit as if they pointed inwards. Their normals were stored before the faces were
turned over, so a clean trunk still looks dark and twisted. Every loose piece with such a face gets fresh smooth normals.
Meant for simple hand-built models; the thin slivers of a dense model don't need it.
blender -b -P lit_faces.py -- in.fbx out.fbx"""
import math, os, sys
import bpy
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
SHARP = math.cos(math.radians(60))
for o in bpy.data.objects:
    if o.type != "MESH":
        continue
    me = o.data
    place = [tuple(round(c, 3) for c in v.co) for v in me.vertices]
    parent = {p: p for p in place}

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in me.edges:
        parent[find(place[e.vertices[0]])] = find(place[e.vertices[1]])
    normals = [n.vector.copy() for n in me.corner_normals]
    wrong = {find(place[p.vertices[0]]) for p in me.polygons
             if sum(normals[l].dot(p.normal) for l in p.loop_indices) < 0}
    around = {}
    for p in me.polygons:
        for v in p.vertices:
            around.setdefault(place[v], []).append(p)
    for p in me.polygons:
        if find(place[p.vertices[0]]) not in wrong:
            continue
        for l, v in zip(p.loop_indices, p.vertices):
            n = Vector()
            for q in around[place[v]]:
                if q.normal.dot(p.normal) > SHARP:
                    n += q.normal * q.area
            normals[l] = n.normalized()
    if wrong:
        me.normals_split_custom_set(normals)
    left = sum(1 for p in me.polygons if sum(me.corner_normals[l].vector.dot(p.normal) for l in p.loop_indices) < 0)
    print("LIT", src, o.name, "pieces smoothed anew:", len(wrong), "faces still wrong:", left)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(out))
