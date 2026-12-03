"""Blender: triangles, size and texture sizes of a model. Run: blender -b -P measure.py -- model.fbx|glb"""
import sys
import bpy
from mathutils import Vector
src = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
(bpy.ops.import_scene.fbx if src.lower().endswith(".fbx") else bpy.ops.import_scene.gltf)(filepath=src)
dg = bpy.context.evaluated_depsgraph_get()
tris, lo, hi = 0, Vector((1e9,) * 3), Vector((-1e9,) * 3)
for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    me = o.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    tris += len(me.loop_triangles)
    for v in me.vertices:
        p = o.matrix_world @ v.co
        lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
    print("MESH", o.name, len(me.loop_triangles), [m.name for m in o.data.materials])
for im in bpy.data.images:
    print("IMAGE", im.name, tuple(im.size))
print("TRIS", tris, "SIZE", tuple(round(x, 3) for x in (hi - lo)), "LO", tuple(round(x, 3) for x in lo))
