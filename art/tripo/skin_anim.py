"""Blender: a short clip of a game-ready tower (game/final.fbx + its paint) doing what TowerLife does in the game:
the weapon part (Skin_barrel / Skin_roof) turns toward a target, pulls back, kicks and settles; then turns to a
second target and shoots again. Frames go to <out_dir>/f_###.png (the caller makes the GIF).
Run: blender -b -P skin_anim.py -- final.fbx paint.png out_dir [px]"""
import math
import os
import sys

import bpy
from mathutils import Vector

src, paint, out = [os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:][:3]]
px = int(sys.argv[sys.argv.index("--") + 4]) if len(sys.argv) > sys.argv.index("--") + 4 else 420
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in meshes:
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
img = bpy.data.images.load(paint)
mat = bpy.data.materials.new("paint")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.85
for o in meshes:
    o.data.materials.clear()
    o.data.materials.append(mat)
weapons = sorted((o for o in meshes if o.name.startswith("Skin_")), key=lambda o: o.name)
allv = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
H = max(p.z for p in allv) - min(p.z for p in allv)
zmin = min(p.z for p in allv)

# each weapon: yaw toward a target, pull back along its aim, kick forward, settle (springy, like TowerLife); a second
# weapon (Ballista 3's other crossbow) aims at its own targets and fires a beat later
N = 48
TARGETS = [(-25, 20), (20, -20)]
for wi, part in enumerate(weapons):
    base_rot = part.rotation_euler.copy()
    base_loc = part.location.copy()
    a1, a2 = TARGETS[wi % 2]
    for f in range(N):
        t = (f / (N - 1) - 0.08 * wi) % 1.0
        yaw = math.radians(a1) if t < 0.5 else math.radians(a2)
        prev = 0 if (f / (N - 1) < 0.5 and wi == 0 and t < 0.5 and f < N // 2) else (math.radians(a2) if t < 0.5 else math.radians(a1))
        local = (t % 0.5) / 0.5
        turn = 1 - math.exp(-9 * local) * math.cos(10 * local)
        cur = prev + (yaw - prev) * min(1, turn)
        s = local - 0.45
        kick = 0.0
        if -0.12 < s < 0:
            kick = -0.35 * (1 - abs(s + 0.06) / 0.06) if abs(s + 0.06) < 0.06 else 0
        elif s >= 0:
            kick = 0.3 * math.exp(-14 * s) * math.cos(22 * s)
        aim = Vector((math.sin(cur), -math.cos(cur), 0))
        part.rotation_euler = (base_rot.x, base_rot.y, base_rot.z + cur)
        part.location = base_loc + aim * kick
        part.keyframe_insert("rotation_euler", frame=f + 1)
        part.keyframe_insert("location", frame=f + 1)

sc = bpy.context.scene
sc.frame_start, sc.frame_end = 1, N
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
d = max(H, 6) * 2.0
cam.location = Vector((-d * 0.55, -d * 0.8, zmin + H * 0.5 + d * 0.5))
cam.rotation_euler = (Vector((0, 0, zmin + H * 0.45)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 40
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.2
sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
sc.collection.objects.link(sun)
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.65, 0.68, 0.72, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sc.world = world
sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = sc.render.resolution_y = px
sc.render.film_transparent = False
sc.view_settings.view_transform = "Standard"
sc.render.filepath = os.path.join(out, "f_###")
bpy.ops.render.render(animation=True)
print("FRAMES", out)
