"""Removes the vertex colours of many models in one go (Roblox multiplies them into the paint; a part joined to one without colours
turns black). Geometry, UVs and part names stay.
Run: blender -b -P strip_all_colours.py -- out_dir|same a.fbx b.fbx ..."""
import os, sys
import bpy
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.append(HERE)
import lib
a = sys.argv[sys.argv.index("--") + 1:]
for f in a[1:]:
    f = os.path.abspath(f)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
    n = 0; tris = 0
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        tris += len(o.data.polygons)
        for ca in list(o.data.color_attributes): o.data.color_attributes.remove(ca); n += 1
    out = f if a[0] == "same" else os.path.join(os.path.abspath(a[0]), os.path.basename(f))
    if n or out != f: lib.export_fbx(out)
    print("STRIPPED", os.path.basename(f), n, "layers", tris, "faces", flush=True)
