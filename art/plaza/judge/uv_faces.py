"""Blender: writes each face's UV triangle and its height (0 = bottom, 1 = top) as JSON, for texture masks by height.
  blender -b -P uv_faces.py -- model.fbx out.json"""
import json
import sys

import bpy

f, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f)
rows = []
zs = []
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in objs:
    for v in o.data.vertices:
        zs.append((o.matrix_world @ v.co).z)
lo, hi = min(zs), max(zs)
for o in objs:
    me = o.data
    uv = me.uv_layers.active.data
    for p in me.polygons:
        z = sum((o.matrix_world @ me.vertices[i].co).z for i in p.vertices) / len(p.vertices)
        rows.append([round((z - lo) / (hi - lo), 4), [[uv[li].uv.x, uv[li].uv.y] for li in p.loop_indices]])
json.dump(rows, open(out, "w"))
print("FACES", len(rows))
