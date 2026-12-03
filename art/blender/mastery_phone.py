"""Phone view for the tower mastery banners: a tower look on its plinth with the banner planted as setMasteryMark plants
it (Config.TowerMastery: MarkHeight, MarkSpot, MarkYaw), seen from the run camera (Config.RunCamera: 32 degrees down,
20.5 studs, aimed 3 up; the film's horizontal direction 0.6, 0, 0.8; Roblox's 70 degree field of view) on a phone-shaped
frame (2.16 : 1, 1280 x 592), the tower in the middle of the screen.
Run: blender -b -P mastery_phone.py -- out.png spec.json
  spec: {"tower": [fbx, height], "extras": [[fbx, [gx, gy, gz], yaw, height], ...],
         "banner": [fbx, height, [gx, gy, gz], yaw, sink] or null, "width": 1280, "height": 592}
Game (x, y, z) is Blender (-x, z, y)."""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
out, spec = os.path.abspath(args[0]), json.load(open(args[1]))


def game(x, y, z):
    return Vector((-x, z, y))


def load(path, height, feet_at, yaw=0.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(path))
    new = list(set(bpy.data.objects) - before)
    meshes = [o for o in new if o.type == "MESH"]
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    feet = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    k = height / (hi.z - lo.z)
    m = Matrix.Translation(feet_at) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(k, 4) @ Matrix.Translation(-feet)
    for o in new:
        if o.parent is None:
            o.matrix_world = m @ o.matrix_world
    stem = os.path.abspath(path)[:-4]
    for o in meshes:
        base = o.name.split(".")[0]
        mat = bpy.data.materials.new("m")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        if base.startswith("c_"):
            r, g, b = (int(c) / 255 for c in base.split("_")[1:4])
            img = bpy.data.images.new("c", 2, 2)
            img.pixels = [r ** 2.2, g ** 2.2, b ** 2.2, 1] * 4
            if not o.data.uv_layers:
                o.data.uv_layers.new()
        else:
            cands = [f"{stem}_{base.lower()}_paint.png", f"{stem}_paint_{base[5:]}.png" if base.startswith("Skin_") else "",
                     f"{stem}_paint.png"]
            img = bpy.data.images.load(next(p for p in cands if p and os.path.exists(p)))
        tex.image = img
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        mat.node_tree.nodes.active = tex
        o.data.materials.clear()
        o.data.materials.append(mat)


def solid(name, size, center, rgb):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.new(name, 2, 2)
    img.pixels = [rgb[0], rgb[1], rgb[2], 1] * 4
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
    mat.node_tree.nodes.active = tex
    o.data.materials.append(mat)
    o.data.uv_layers.new()


bpy.ops.wm.read_factory_settings(use_empty=True)
solid("Ground", (120, 120, 0.2), (0, 0, -0.1), (0.33, 0.27, 0.2))   # (the lane's brown earth)
solid("Base", (5, 5, 0.55), (0, 0, 0.275), (81 / 255, 74 / 255, 66 / 255))
tf, th = spec["tower"]
load(tf, th, Vector((0, 0, 0)))
for fbx, pos, yaw, h in spec.get("extras", []):
    load(fbx, h, game(*pos), yaw)
if spec.get("banner"):
    bf, bh, spot, yaw, sink = spec["banner"]
    load(bf, bh, game(*spot) - Vector((0, 0, sink)), yaw)

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
# (flat: the baked paint as it is, its light and occlusion already painted in, like the paintings; a soft cavity)
scene.display.shading.light = "FLAT"
scene.display.shading.color_type = "TEXTURE"
scene.display.shading.background_type = "VIEWPORT"
scene.display.shading.background_color = (0.55, 0.7, 0.85)
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = spec.get("width", 1280)
scene.render.resolution_y = spec.get("height", 592)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.sensor_fit = "VERTICAL"
cam.data.angle = math.radians(70)
pitch, dist, aim = math.radians(32), 20.5, 3.0
look = Vector((0.6, 0, 0.8))
eye_g = Vector((0, aim, 0)) - look * dist * math.cos(pitch) + Vector((0, dist * math.sin(pitch), 0))
cam.location = game(*eye_g)
target = game(0, aim, 0)
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("PHONE", out)
