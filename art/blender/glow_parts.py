"""Where a model's glowing stone sits against its body: x middle, how far it stands out in front and behind.
Run: blender -b -P glow_parts.py -- key=fbx ..."""
import os, sys
import bpy
from mathutils import Matrix
for item in sys.argv[sys.argv.index("--") + 1:]:
    key, fbx = item.split("=")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    P = {}
    for o in bpy.data.objects:
        if o.type == "MESH" and len(o.data.vertices):
            o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
            v = [p.co for p in o.data.vertices]
            P[o.name] = [(round(min(p[i] for p in v), 3), round(max(p[i] for p in v), 3)) for i in range(3)] + [len(v)]
    body = P.get("Body") or max(P.values(), key=lambda q: q[3])
    for n, q in P.items():
        print("PART", key, n, *q)
