"""Takes the loose specks off a small piece: only the biggest connected body of the painted mesh stays (the glow part is left alone).
Run: blender -b -P loose_specks.py -- in.fbx out.fbx [smallest share of the biggest body's area that may stay, default 0.03]"""
import os, sys
import bmesh, bpy
from mathutils import Matrix
a = sys.argv[sys.argv.index("--") + 1:]
share = float(a[2]) if len(a) > 2 else 0.03
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    if o.name.startswith("c_255"):
        continue
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    place = {}
    for v in bm.verts:                      # (a seam cuts the mesh but not the thing: points at one place count as one)
        place.setdefault(tuple(round(c, 5) for c in v.co), []).append(v)
    same = {v: l for l in place.values() for v in l}
    left, bodies = set(bm.faces), []
    while left:
        stack, body = [left.pop()], []
        while stack:
            f = stack.pop(); body.append(f)
            for v in f.verts:
                for w in same[v]:
                    for g in w.link_faces:
                        if g in left:
                            left.discard(g); stack.append(g)
        bodies.append((sum(f.calc_area() for f in body), body))
    bodies.sort(key=lambda b: -b[0])
    gone = [f for area, body in bodies[1:] if area < share * bodies[0][0] for f in body]
    print("SPECKS", os.path.basename(a[0]), len(bodies), "bodies,", len(gone), "faces taken off")
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(o.data); bm.free()
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(a[1]))
