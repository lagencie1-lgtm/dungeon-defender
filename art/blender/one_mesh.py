"""All parts of a tower as one mesh for painting (they share one paint): blender -b -P one_mesh.py -- in.fbx out.fbx"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402

a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
print("PARTS", [(o.name, len(o.data.polygons)) for o in obs])
bpy.ops.object.select_all(action="DESELECT")
for o in obs:
    for q in o.data.uv_layers:
        q.name = "UVMap"
    o.select_set(True)
body = next((o for o in obs if o.name == "Body"), obs[0])
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = "Body"
lib.export_fbx(os.path.abspath(a[1]))
