"""One thin bowstring instead of two (trial 2026-12-24): the Tripo bows carry their own string (on the Moonstone bow a solid
slab) and the game's kit adds a second white one. Cuts the model's own string out between two heights, closes the cut and
puts one thin round string between the same two ends; the white extra string is dropped.
Run: blender -b -P bow_string.py -- in.fbx out.fbx x_min z_low z_high"""
import sys

import bmesh
import bpy
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
src, out, xmin, z0, z1 = a[0], a[1], float(a[2]), float(a[3]), float(a[4])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
for o in list(bpy.context.scene.objects):
    if o.type == "MESH" and o.name.startswith("c_"):
        bpy.data.objects.remove(o)
body = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bm = bmesh.new()
bm.from_mesh(body.data)
uv = bm.loops.layers.uv.active
gone = [f for f in bm.faces if all(v.co.x > xmin and z0 < v.co.z < z1 for v in f.verts)]
print("CUT", len(gone), "of", len(bm.faces))
low = [v.co for f in gone for v in f.verts if v.co.z < z0 + 0.15]
high = [v.co for f in gone for v in f.verts if v.co.z > z1 - 0.15]
p = sum(low, Vector()) / max(1, len(low)) if low else Vector((xmin + 0.05, 0, z0))
q = sum(high, Vector()) / max(1, len(high)) if high else Vector((xmin + 0.05, 0, z1))
tone = gone[len(gone) // 2].loops[0][uv].uv.copy()
bmesh.ops.delete(bm, geom=gone, context="FACES")
edge = [e for e in bm.edges if e.is_boundary and all(z0 - 0.3 < v.co.z < z1 + 0.3 and v.co.x > xmin - 0.1 for v in e.verts)]
made = bmesh.ops.holes_fill(bm, edges=edge, sides=0)["faces"]
for f in made:
    f.smooth = True
    for lo in f.loops:
        lo[uv].uv = tone
d = (q - p).normalized()
p, q = p - d * 0.2, q + d * 0.2
side = d.cross(Vector((0, 1, 0))).normalized()
up = d.cross(side)
import math  # noqa: E402
old = set(bm.faces)
rings = [[bm.verts.new(c + (side * math.cos(k * math.tau / 8) + up * math.sin(k * math.tau / 8)) * 0.022) for k in range(8)] for c in (p, q)]
for k in range(8):
    f = bm.faces.new((rings[0][k], rings[0][(k + 1) % 8], rings[1][(k + 1) % 8], rings[1][k]))
    f.smooth = True
    for lo in f.loops:
        lo[uv].uv = tone
bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f not in old])   # (the whole skin at once turned some of its faces inside out)
bm.to_mesh(body.data)
bm.free()
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE")
print("OK", [round(x, 2) for x in p], [round(x, 2) for x in q])
