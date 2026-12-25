"""Inspection picture (2026-12-25, the 20 cycles): models in a row, each from the front, the right, the back and above, flat paint,
with a line through the middle of its box, so anything turned, tilted or off its middle shows at once.
Run: blender -b -P line_up.py -- out.png <key>=<fbx>=<paint> ...      (rows: front, right side, back, top)"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
out, items = os.path.abspath(args[0]), args[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
STEP = 1.25


def mat(path=None, c=(1, 0, 0.6)):
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    m.diffuse_color = (*c, 1)
    if path:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.abspath(path))
        m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
        m.node_tree.nodes.active = t
    return m


red = mat()
for i, item in enumerate(items):
    key, fbx, *paint = item.split("=")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    made = [o for o in bpy.data.objects if o not in before and o.type == "MESH" and len(o.data.vertices)]
    for o in made:
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix()
        if paint and o.name.startswith("Body") or paint and len(made) == 1:
            o.data.materials.clear()
            o.data.materials.append(mat(paint[0]))
    v = [p.co for o in made for p in o.data.vertices]
    lo = Vector([min(p[k] for p in v) for k in range(3)])
    hi = Vector([max(p[k] for p in v) for k in range(3)])
    mid, size = (lo + hi) / 2, hi - lo
    fit = Matrix.Scale(1 / max(size), 4) @ Matrix.Translation(-mid)
    for row, turn in enumerate((Matrix(), Matrix.Rotation(-math.pi / 2, 4, "Z"), Matrix.Rotation(math.pi, 4, "Z"), Matrix.Rotation(math.pi / 2, 4, "X"))):
        for o in made:
            c = o if row == 3 else o.copy()
            if row < 3:
                scene.collection.objects.link(c)
            c.matrix_world = Matrix.Translation((i * STEP, 0, -row * STEP)) @ turn @ fit
        bpy.ops.mesh.primitive_cube_add(size=1, location=(i * STEP, -3, -row * STEP))
        b = bpy.context.active_object
        b.scale = (0.004, 0.004, 1.12)
        b.data.materials.append(red)
n = len(items)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(n, 4) * STEP
cam.location, cam.rotation_euler = ((n - 1) * STEP / 2, -20, -1.5 * STEP), (math.pi / 2, 0, 0)
scene.render.engine = "BLENDER_WORKBENCH"
s = scene.display.shading
s.light, s.color_type = "FLAT", "TEXTURE"
s.background_type = "VIEWPORT"
s.background_color = (0.45, 0.47, 0.5)
scene.render.resolution_x, scene.render.resolution_y = n * 320, 4 * 320
scene.view_settings.view_transform = "Standard"
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("LINED UP", n)
