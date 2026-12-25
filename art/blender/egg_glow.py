"""The glowing stone on a staff (2026-12-25, the 20 cycles: on the Rimewarden staff a small ball stuck to the big ice egg, on three others
the painted egg showed through the glowing one in white crumbs). blender -b -P egg_glow.py -- in.fbx out.fbx grow 1.05
or egg cx cy cz rx ry rz : a new egg there in place of the old glow"""
import os, sys
import bpy, numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
glow = [o for o in obs if o.name.startswith("c_255")]; name = glow[0].name
if a[2] == "grow":
    for o in glow:
        v = np.array([p.co[:] for p in o.data.vertices]); c = Vector((v.min(0) + v.max(0)) / 2)
        o.data.transform(Matrix.Translation(c) @ Matrix.Scale(float(a[3]), 4) @ Matrix.Translation(-c)); print("GROWN", o.name, c, np.ptp(v, 0))
else:
    q = [float(x) for x in a[3:9]]
    for o in glow: bpy.data.objects.remove(o)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1); o = bpy.context.active_object
    o.data.transform(Matrix.Translation(q[:3]) @ Matrix.Diagonal((*q[3:], 1))); o.name = name; print("EGG", q)
lib.export_fbx(os.path.abspath(a[1]))
