"""Blender: a headwear model fitted on a blocky Roblox-style head the way HeroService fits it (helms by their measured
inside, crowns on the bare head), rendered front, side and back at phone size, for the blind judge BEFORE a remake is
uploaded (gear fit cycle 8, 2026-12-14: uploads wait for Lemp's go).
Run: blender -b -P art/tripo/headwear_preview.py -- <final.fbx> <centres.luau> <key> <kind> <out.png>
Calibration (coordinator 2026-12-14): fbx "-" and kind "calhelm" or "calcrown" builds a known-perfect piece modelled
on this very head (a helm shell 10% off the head with a face opening; a crown band seated on the head) for the judge.
"""
import math
import re
import sys

import bpy
from mathutils import Vector

fbx, centres, key, kind, out = sys.argv[sys.argv.index("--") + 1:][:5]
text = open(centres, encoding="utf-8").read()
CAL = fbx == "-"
row = None if CAL else re.search(r"\b%s = \{ centre = Vector3.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), w = ([\d.]+), d = ([\d.]+)" % key, text)
back = None if CAL else re.search(r"\b%s = \{[^}]*back = ([-\d.]+)" % key, text)
back = float(back.group(1)) if back else 0
cx, ceil, cz, cw, cd = (float(v) for v in row.groups()) if row else (0, 0, 0, 1, 1)
rim = None if CAL else re.search(r"\b%s = \{[^}]*rim = ([-\d.]+)" % key, text)
rim = float(rim.group(1)) if rim else None
GREY = (0.55, 0.57, 0.62, 1)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
H = 1.2   # the head's size (studs), Roblox's classic head box
def box(name, size, loc, col):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = col
    o.data.materials.append(m)
    return o
# (Roblox's classic head is round seen from above: a cylinder with a rounded top and bottom)
bpy.ops.mesh.primitive_cylinder_add(radius=H / 2, depth=H, vertices=48, location=(0, 0, 0))
head = bpy.context.active_object
hm = bpy.data.materials.new("Head"); hm.use_nodes = True
hm.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.95, 0.8, 0.2, 1)
head.data.materials.append(hm)
bev = head.modifiers.new("b", "BEVEL"); bev.width = 0.2; bev.segments = 6
for x in (-0.22, 0.22):
    box("Eye", (0.1, 0.02, 0.16), (x, -H / 2 - 0.005, 0.1), (0.05, 0.05, 0.05, 1))
box("Mouth", (0.3, 0.02, 0.05), (0, -H / 2 - 0.005, -0.2), (0.05, 0.05, 0.05, 1))
box("Torso", (2, 1, 2), (0, 0, -H / 2 - 1), (0.1, 0.1, 0.12, 1))
top = H / 2   # (the HatAttachment height: the top of the head box)

def solid(name, col):
    o = bpy.context.active_object
    o.name = name
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = col
    o.data.materials.append(m)
    return o
if CAL and kind == "calhelm":
    # a round great helm made for this head: shell 10% off the head, rim at the jaw, a face slot cut out
    r = H / 2 * 1.1
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=H * 1.04, vertices=64, location=(0, 0, 0.04 * H))
    shell = solid("CalHelm", GREY)
    b = shell.modifiers.new("b", "BEVEL"); b.width = 0.1; b.segments = 6
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.mesh.primitive_cylinder_add(radius=H / 2 * 1.02, depth=H * 1.5, vertices=64, location=(0, 0, -0.245 * H))
    inner = bpy.context.active_object   # (its top 0.005 H above the head: a closed dome over it)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -H / 2, -0.02 * H))
    slot = bpy.context.active_object; slot.scale = (H * 0.72, H * 0.5, H * 0.5)
    for cut in (inner, slot):
        m = shell.modifiers.new("cut", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"
        bpy.context.view_layer.objects.active = shell
        bpy.ops.object.modifier_apply(modifier="cut")
        bpy.data.objects.remove(cut)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -r - 0.01, 0.38 * H))
    g = solid("c_gem", (1, 1, 1, 1)); g.scale = (0.12, 0.04, 0.12); g.rotation_euler = (0, math.radians(45), 0)
elif CAL and kind == "calcrown":
    # a crown band seated on this head's top: inner radius = head radius, sits 0.18 head heights down
    bpy.ops.mesh.primitive_cylinder_add(radius=H / 2 * 1.04, depth=0.26 * H, vertices=64, location=(0, 0, top - 0.06 * H))
    band = solid("CalCrown", (0.55, 0.12, 0.1, 1))   # (deep red-gold: not lost against the yellow head)
    bpy.ops.mesh.primitive_cylinder_add(radius=H / 2 * 0.99, depth=H, vertices=64, location=(0, 0, top - 0.06 * H))
    inner = bpy.context.active_object
    m = band.modifiers.new("cut", "BOOLEAN"); m.object = inner; m.operation = "DIFFERENCE"
    bpy.context.view_layer.objects.active = band
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(inner)
    for k in range(8):
        a = k * math.tau / 8
        bpy.ops.mesh.primitive_cone_add(radius1=0.11, depth=0.26, vertices=4,
                                        location=(math.sin(a) * H / 2 * 1.02, -math.cos(a) * H / 2 * 1.02, top + 0.2 * H))
        solid("CalPoint", (0.55, 0.12, 0.1, 1))
else:
    bpy.ops.import_scene.fbx(filepath=fbx)
    parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    import os
    paint = os.path.abspath(os.path.join(os.path.dirname(fbx), "final_paint.png"))
    if not os.path.exists(paint):   # (pieces in git keep only the 1024 texture)
        paint = os.path.abspath(os.path.join(os.path.dirname(fbx), "tripo_paint_1024.png"))
    for o in parts:
        for m in o.data.materials:
            if m and not m.name.startswith("c_") and os.path.exists(paint):
                m.use_nodes = True
                nt = m.node_tree
                tex = nt.nodes.new("ShaderNodeTexImage")
                tex.image = bpy.data.images.load(paint)
                nt.links.new(tex.outputs[0], nt.nodes["Principled BSDF"].inputs[0])
            elif m and m.name.startswith("c_"):
                m.use_nodes = True
                b = m.node_tree.nodes["Principled BSDF"]
                b.inputs[0].default_value = (1, 1, 1, 1)
                b.inputs["Emission Color"].default_value = (0.6, 0.85, 1, 1)
                b.inputs["Emission Strength"].default_value = 2
    def bounds():
        vs = [o.matrix_world @ v.co for o in parts for v in o.data.vertices]
        lo = Vector([min(v[i] for v in vs) for i in range(3)])
        hi = Vector([max(v[i] for v in vs) for i in range(3)])
        return lo, hi
    def transform(f):
        for o in parts:
            o.matrix_world = f @ o.matrix_world
    from mathutils import Matrix
    lo, hi = bounds()
    size = hi - lo
    mid = (lo + hi) / 2
    if kind == "crown":
        # (HeroService: by CROWN_INNER, its measured inner ring over the head's middle)
        width = min(max(H / 0.8 * 1.03, H * 0.95), H * 1.7)
        s = width / size.x
        transform(Matrix.Translation(-Vector((mid.x - cx * size.x, mid.y + cz * size.y, mid.z))))
        transform(Matrix.Scale(s, 4))
        h = size.z * s
        seat = top - 0.18 * H
        transform(Matrix.Translation((0, 0, seat - 0.1 * h + h / 2)))
    else:
        # (Roblox axes in the table: x = -Blender x, z = +Blender y)
        shell = Vector((mid.x - cx * size.x, mid.y + cz * size.y, mid.z + ceil * size.z))
        # (HeroService: an open-faced hood has no measured depth: twice its back wall's distance, else its width)
        w = cw * size.x
        d = cd * size.y if cd > 0 else (2 * back * size.y if back > 0 else w)
        nx, nz = H * 1.06 / w, H * 1.06 / d
        u = max(min(nx, nz), max(nx, nz) / 1.25)
        kx, kz = max(1, nx / u), max(1, nz / u)
        ky = 1
        if rim is not None and kind == "helm":   # (HeroService: stretched down until the rim reaches the head's bottom, at most 1.25)
            ky = min(max(1, H * 1.12 / ((ceil - rim) * size.z * u)), 1.25)
        elif rim is not None and kind == "hood":   # (HeroService HOOD_DROP: its collar on the shoulders)
            ky = min(max(1, H * 1.04 / ((ceil - rim) * size.z * u)), 1.25)
        transform(Matrix.Translation(-shell))
        transform(Matrix.Diagonal((u * kx, u * kz, u * ky, 1)))
        transform(Matrix.Translation((0, 0, top + 0.02 * H)))

cam = bpy.data.objects.new("C", bpy.data.cameras.new("C")); sc.collection.objects.link(cam); sc.camera = cam
sun = bpy.data.objects.new("S", bpy.data.lights.new("S", "SUN")); sc.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), 0, math.radians(-30)); sun.data.energy = 3.5
sc.world = bpy.data.worlds.new("W"); sc.world.color = (0.45, 0.55, 0.4)
sc.render.engine = "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = 360
sc.view_settings.view_transform = "Standard"
import os
tiles = []
for i, (ang, el) in enumerate(((20, 12), (90, 8), (180, 10))):
    a = math.radians(ang)
    target = Vector((0, 0, 0.3))
    cam.location = target + Vector((math.sin(a), -math.cos(a), math.tan(math.radians(el)))) * 5.0
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out.replace(".png", "_%d.png" % i)
    bpy.ops.render.render(write_still=True)
    tiles.append(sc.render.filepath)
print("TILES", ";".join(tiles))
