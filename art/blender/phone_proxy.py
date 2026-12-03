"""Offline stand-in for the film's phone view of one tower level (2026-11-30, phone-scale detail pass): the model
with its paint, lit by a sun and sky like the game's daylight, seen from the run camera's angle (az -53, el 32, as
scripts/level_overlap.py), rendered so the tower is <px> pixels tall (4x supersampled, then shrunk like a phone's
screen does). Used to compare geometry rounds before they go to the PC for the Codex repaint and the real film.
Run: blender -b -P phone_proxy.py -- model.fbx|model.blend out.png [px=120] [paint_dir]
  paint_dir: take <name>_paint*.png from there instead of next to the model (only for a build of the same geometry)
  Test knobs (env): HTD_AZ/HTD_EL camera angle (turntables), HTD_SUN/HTD_SKY/HTD_SHADOW/HTD_SUN_ANGLE lighting,
  HTD_ROUGH gloss, HTD_BLUR blur the paint first, HTD_PARTS=1 also a part-id picture for scripts/proxy_parts.py
What it showed (2026-11-30, all 15 levels, kit paint): fine contrast 1.03x the paintings in soft daylight; fewer,
bigger, tighter footing and wall stones 1.03x (no change); the paint blurred 1.04x; a harsh sun with weak sky
1.19x, of which shadows are about half (1.11x without them). So the stand-in points at light and shadow, not at
small parts; the real film on the PC has to confirm it."""
import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = os.path.abspath(args[0]), os.path.abspath(args[1])
px = int(args[2]) if len(args) > 2 else 120
paint_dir = args[3] if len(args) > 3 else None
SS = 4
if src.endswith(".blend"):   # (a build saved with HTD_BLEND: same parts as its fbx, plus which part each face was)
    bpy.ops.wm.open_mainfile(filepath=src)
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=src)
stem = src[:-6] if src.endswith(".blend") else src[:-4]
if paint_dir:
    stem = os.path.join(os.path.abspath(paint_dir), os.path.basename(stem))
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in meshes:
    base = o.name.split(".")[0]
    mat = bpy.data.materials.new("m")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = float(os.environ.get("HTD_ROUGH", 0.85))
    if base.startswith("c_"):   # the game's glowing parts: a flat colour that glows
        r, g, b = (int(c) / 255 for c in base.split("_")[1:4])
        col = (r ** 2.2, g ** 2.2, b ** 2.2, 1)
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 1.0
    else:
        cands = [f"{stem}_paint_{base[5:]}.png" if base.startswith("Skin_") else "", f"{stem}_paint.png"]
        path = next(p for p in cands if p and os.path.exists(p))
        tex = nt.nodes.new("ShaderNodeTexImage")
        blur = float(os.environ.get("HTD_BLUR", "0"))   # (test: paint blurred, to split texture grain from geometry)
        if blur:
            from PIL import Image as _I, ImageFilter as _F
            tmp = out[:-4] + "_blur_" + os.path.basename(path)
            _I.open(path).convert("RGB").filter(_F.GaussianBlur(blur)).save(tmp)
            path = tmp
        tex.image = bpy.data.images.load(path)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    o.data.materials.clear()
    o.data.materials.append(mat)
lo = Vector((min(min((o.matrix_world @ Vector(c))[i] for c in o.bound_box) for o in meshes) for i in range(3)))
hi = Vector((max(max((o.matrix_world @ Vector(c))[i] for c in o.bound_box) for o in meshes) for i in range(3)))
center = (lo + hi) / 2
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = False
scene.cycles.device = "CPU"
scene.view_settings.view_transform = "Standard"
scene.render.film_transparent = True
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.62, 0.75, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = float(os.environ.get("HTD_SKY", 0.9))
scene.world = world
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = float(os.environ.get("HTD_SUN", 3.2))
sun.data.angle = math.radians(float(os.environ.get("HTD_SUN_ANGLE", 3)))
sun.data.use_shadow = os.environ.get("HTD_SHADOW", "1") != "0"
sun.rotation_euler = (math.radians(40), 0, math.radians(-20))
scene.collection.objects.link(sun)
az, el = math.radians(float(os.environ.get("HTD_AZ", -53))), math.radians(float(os.environ.get("HTD_EL", 32)))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
d = (hi - lo).length * 3
cam.location = center + Vector((math.cos(az) * math.cos(el) * d, math.sin(az) * math.cos(el) * d, math.sin(el) * d))
cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.clip_end = d * 3
# the tower's on-screen height at this angle: project the box corners
fwd = (center - cam.location).normalized()
up = cam.rotation_euler.to_matrix() @ Vector((0, 1, 0))
right = cam.rotation_euler.to_matrix() @ Vector((1, 0, 0))
corners = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
hs = [c.dot(up) for c in corners]
ws = [c.dot(right) for c in corners]
span_h = max(hs) - min(hs)
span_w = max(ws) - min(ws)
size_px = int(px * max(span_w, span_h) / span_h * 1.15)
cam.data.ortho_scale = max(span_w, span_h) * 1.15
scene.render.resolution_x = scene.render.resolution_y = size_px * SS
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
from PIL import Image  # noqa: E402
im = Image.open(out)
im.resize((size_px, size_px), Image.LANCZOS).save(out)
print("PROXY", out, size_px)
# HTD_PARTS=1: also <out>_ids.png (each part in its own flat colour, no smoothing, same frame) and <out>_ids.json, so
# scripts/proxy_parts.py can say which parts make the fine contrast
if os.environ.get("HTD_PARTS"):
    import json
    names = json.loads(scene.get("htd_parts", "{}"))
    for o in meshes:
        at_ = o.data.attributes.get("htd_part")
        vals = [0] * len(o.data.polygons)
        if at_:
            at_.data.foreach_get("value", vals)
        col = o.data.color_attributes.new("ids", "BYTE_COLOR", "CORNER")
        flat = []
        for poly, k in zip(o.data.polygons, vals):
            c = ((k % 256) / 255, (k // 256) / 255, 0.5, 1)
            flat += list(c) * poly.loop_total
        col.data.foreach_set("color_srgb", flat)
        o.data.color_attributes.active_color = col
    # (Cycles, one sample at each pixel's centre: no smoothing between parts; Workbench needs a GPU)
    idm = bpy.data.materials.new("ids")
    idm.use_nodes = True
    nt = idm.node_tree
    nt.nodes.clear()
    att = nt.nodes.new("ShaderNodeAttribute")
    att.attribute_name = "ids"
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(att.outputs["Color"], em.inputs["Color"])
    mo = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], mo.inputs["Surface"])
    for o in meshes:
        o.data.materials.clear()
        o.data.materials.append(idm)
    sun.data.energy = 0
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0
    scene.cycles.samples = 1
    scene.cycles.pixel_filter_type = "BOX"
    scene.cycles.filter_width = 0.01
    scene.cycles.max_bounces = 0
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = out[:-4] + "_ids.png"
    bpy.ops.render.render(write_still=True)
    json.dump({"names": names, "ss": SS}, open(out[:-4] + "_ids.json", "w"))
