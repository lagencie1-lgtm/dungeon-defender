"""Vertex colours that would tint a model in the game (Roblox multiplies them into the paint): lists every mesh whose colours are
not plain white. Run: blender -b -P vertex_colours.py -- list.json     list.json: {key: [fbx, ...]}"""
import json, os, sys
import bpy, numpy as np
for k, fs in json.load(open(sys.argv[sys.argv.index("--") + 1])).items():
    if not fs or not os.path.exists(fs[0]): continue
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=os.path.abspath(fs[0]))
    for o in bpy.data.objects:
        if o.type == "MESH" and len(o.data.color_attributes):
            for a in o.data.color_attributes:
                c = np.array([d.color[:3] for d in a.data])
                if len(c) and c.min() < 0.97: print("TINT", k, fs[0], o.name, a.name, "mean", np.round(c.mean(0), 2), "min", np.round(c.min(0), 2), "dark %.0f%%" % (100 * (c.max(1) < 0.3).mean()), flush=True)
