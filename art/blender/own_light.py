"""Puts a model's own light part (c_255_255_255) back on a mended body: a flame or a sign that is better than a cut stone.
It is lifted a hair off the paint below it, so the two never flicker.
blender -b -P own_light.py -- body.fbx light_from.fbx out.fbx"""
import os, sys
import bpy
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

body, light, out = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(body))
for o in list(bpy.data.objects):
    if o.name.startswith("c_255"):
        bpy.data.objects.remove(o)
old = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(light))
for o in [o for o in bpy.data.objects if o not in old]:
    if not o.name.startswith("c_255"):
        bpy.data.objects.remove(o)
for o in bpy.data.objects:
    if o.type == "MESH" and o.name.startswith("c_255"):
        o.data.transform(o.matrix_world)
        o.parent, o.matrix_world = None, Matrix()
        o.data.transform(Matrix.Translation((0, -0.012, 0)))     # (-y is the front)
        o.name = "c_255_255_255"
print("LIGHT", [(o.name, len(o.data.polygons)) for o in bpy.data.objects if o.type == "MESH"])
lib.export_fbx(os.path.abspath(out))
