"""Blender: turns Tripo's GLB into the tower kit's form, so the review scripts (render_match, parts_render,
turntable16, phone_proxy) take it like a live tower: one mesh "Body" with its colour texture as <name>_paint.png, base
centred at the origin, scaled to the live model's height, Z up. Also writes an uncompressed GLB of the same mesh.
Run: blender -b -P glb_to_kit.py -- tripo.glb out_dir name height [turn_deg]
(turn_deg about Z so the painted front faces -Y like the kit towers: Tripo's came out facing +X, so -90)"""
import math
import os
import sys

import bpy
from mathutils import Vector

src, out_dir, name, height = sys.argv[sys.argv.index("--") + 1:][:4]
height = float(height)
turn = math.radians(float(sys.argv[sys.argv.index("--") + 1:][4])) if len(sys.argv[sys.argv.index("--") + 1:]) > 4 else 0.0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
for o in list(bpy.context.scene.objects):
    if o is not body:
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
pts = [body.matrix_world @ v.co for v in body.data.vertices]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])
s = height / (hi.z - lo.z)
c, sn = math.cos(turn), math.sin(turn)   # (the turn on the vertices: a glTF import's object rotation is a quaternion)
for v in body.data.vertices:
    x, y = (v.co.x - (lo.x + hi.x) / 2) * s, (v.co.y - (lo.y + hi.y) / 2) * s
    v.co = Vector((x * c - y * sn, x * sn + y * c, (v.co.z - lo.z) * s))
body.name = body.data.name = "Body"
# the colour texture, saved where the kit's scripts look for it
img = None
for mat in body.data.materials:
    for n in mat.node_tree.nodes if mat and mat.use_nodes else []:
        if n.type == "TEX_IMAGE" and n.image and any(l.to_socket.name == "Base Color" for l in n.outputs[0].links):
            img = n.image
img = img or next((i for i in bpy.data.images if i.size[0] > 0), None)
os.makedirs(out_dir, exist_ok=True)
paint = os.path.abspath(os.path.join(out_dir, name + "_paint.png"))
img.save_render(paint)   # (the GLB's texture is packed: save() wrote nothing)
if not os.path.exists(paint):
    raise SystemExit("texture not saved")
bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, name + ".fbx"), use_selection=False, path_mode="STRIP",
                         axis_forward="-Z", axis_up="Y")
bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + "_plain.glb"), export_format="GLB")
me = body.data
me.calc_loop_triangles()
print("KIT", name, "tris", len(me.loop_triangles), "texture", tuple(img.size), "scale", round(s, 4),
      "size", tuple(round(x * s, 3) for x in (hi - lo)))
