"""Turns a whole model about its upright middle axis. Run: blender -b -P turn_all.py -- in.fbx out.fbx <degrees>"""
import math, os, sys
import bpy
from mathutils import Matrix
src, dst, deg = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    m = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = Matrix()
    o.data.transform(Matrix.Rotation(math.radians(float(deg)), 4, "Z") @ m)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(dst))
print("TURNED", deg)
