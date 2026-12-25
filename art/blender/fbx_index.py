"""Triangles and size of many FBX files, to find which local file a live model was uploaded from (scripts/live_sources.py).
Run: blender -b -P fbx_index.py -- list.txt out.json"""
import json
import os
import sys

import bpy

lst, out = sys.argv[sys.argv.index("--") + 1:][:2]
got = json.load(open(out)) if os.path.exists(out) else {}
for n, path in enumerate(open(lst, encoding="utf-8").read().split("\n")):
    if not path or path in got:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try:
        bpy.ops.import_scene.fbx(filepath=path)
    except Exception as e:  # noqa: BLE001
        got[path] = None
        continue
    tris, lo, hi, parts = 0, [1e9] * 3, [-1e9] * 3, []
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not len(o.data.vertices):
            continue
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        parts.append(o.name)
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3):
                lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
    got[path] = {"tris": tris, "size": [round(b - a, 4) for a, b in zip(lo, hi)], "parts": parts}
    if n % 50 == 0:
        json.dump(got, open(out, "w"))
json.dump(got, open(out, "w"))
print("INDEXED", len(got))
