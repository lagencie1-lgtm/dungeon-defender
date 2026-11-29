"""Defining-feature size at the run camera (coordinator 2026-11-29, from Astra's review: "make each tower's defining
feature big and separate: at least 12 px across at 720p, with 4 px gaps between overlapping features").
Called from tower_kit.finish_check() when HTD_FEATURES names an output folder; the builder exits afterwards.
The built tower, before its parts are joined, is drawn flat from the run camera (Config.RunCamera: 32 degrees down,
20.5 studs away, 70 degree field of view, 1280 x 720) at 8 turns round it. Each defining-feature group (FEATURES
below: the parts a kid should name the tower by) gets its own colour, everything else grey. Per turn and group:
  across   2 x the largest inscribed radius of the group's visible pixels (how thick its fattest part reads), px
  covered  the share of the group's pixels that other parts of the tower hide
  gap      per pair of groups, the nearest distance between their visible pixels, px (0 when they touch)
Out: the renders and key.json; scripts/feature_measure.py turns them into the numbers (per turn and medians), and
scripts/tower_rules.py gates them: median across >= 12 px for the smallest group, median gap >= 4 px for every pair.
HTD_FEATURES=<path ending in .names> just prints the mesh names (to write the patterns)."""
import json
import math
import os
import re

import bpy
from mathutils import Vector

# per kind: group name -> regular expression on the part's name, checked against every mesh before joining.
# (Ranger's archers are separate models added in the game, not in the builder; its group here is the roof and lookout.)
FEATURES = {
    "ballista": [("bow{w}", r"^(?P<w>W(?:-1|1)?)(Arm\d|Bow(?!Block)|Lamination|Lam\d|Curl|Cap|Lash|String)")],
    "storm": [("rune", r"^Rune(?!Stone|Cut|Diamond\dCut)"), ("orb", r"^Orb")],
    "flame": [("barrel{w}", r"^Barrel(?P<w>-1|1)?")],
    # (2026-11-29: Frost's defining parts are the crystals and level 3's floating diamond; the gems set in the silver
    # band are trims that the paintings also put right against the crystals, so they are not a feature group)
    "frost": [("crystals", r"^Shard"), ("diamond", r"^Diamond")],
    "ranger": [("roof", r"^(Roof|Rib|CrownSpike|CrownBase)")],
}
PITCH, DIST, FOV, W, H, TURNS = 32.0, 20.5, 70.0, 1280, 720, 8


def groups(kind):
    found = {}
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        for gname, pat in FEATURES.get(kind, []):
            m = re.match(pat, o.name)
            if m:
                key = gname.format(**{k: (v or "") for k, v in m.groupdict().items()})
                found.setdefault(key, []).append(o)
                break
    return found


def render(path, cam_loc, target):
    sc = bpy.context.scene
    cam = sc.camera
    cam.location = cam_loc
    cam.rotation_euler = (target - cam_loc).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def measure(kind, out):
    """renders only (Blender's Python has no OpenCV): <out dir>/full_<t>.png, alone_<t>.png and key.json; the
    numbers come from scripts/feature_measure.py"""
    if out.endswith(".names"):
        print("NAMES", sorted(o.name for o in bpy.context.scene.objects if o.type == "MESH"))
        raise SystemExit(0)
    os.makedirs(out, exist_ok=True)
    sc = bpy.context.scene
    g = groups(kind)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    names = sorted(g)
    palette = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (1, 0, 1), (0, 1, 1)]
    colours = {k: palette[i % len(palette)] for i, k in enumerate(names)}
    for o in meshes:
        o.color = (0.35, 0.35, 0.35, 1)
    for k, objs in g.items():
        for o in objs:
            o.color = colours[k] + (1,)
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "FLAT"
    sc.display.shading.color_type = "OBJECT"
    sc.display.render_aa = "OFF"
    sc.view_settings.view_transform = "Standard"
    sc.render.film_transparent = False
    sc.display.shading.background_type = "VIEWPORT"
    sc.display.shading.background_color = (0, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    cam_data = bpy.data.cameras.new("FeatureCam")
    cam_data.sensor_fit = "VERTICAL"
    cam_data.angle_y = math.radians(FOV)
    cam = bpy.data.objects.new("FeatureCam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    zs = [(o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box]
    target = Vector((0, 0, (min(zs) + max(zs)) / 2))
    feature = {o for objs in g.values() for o in objs}
    for t in range(TURNS):
        a = 2 * math.pi * t / TURNS
        p = math.radians(PITCH)
        loc = target + Vector((math.cos(p) * math.cos(a), math.cos(p) * math.sin(a), math.sin(p))) * DIST
        for o in meshes:
            o.hide_render = False
        render(os.path.join(out, f"full_{t}.png"), loc, target)
        for o in meshes:   # the feature parts alone, to see how much of them the rest hides
            o.hide_render = o not in feature
        render(os.path.join(out, f"alone_{t}.png"), loc, target)
    json.dump({"kind": kind, "turns": TURNS, "colours": colours, "groups": {k: [o.name for o in g[k]] for k in names},
               "camera": {"pitch": PITCH, "distance": DIST, "fov": FOV, "size": [W, H]}}, open(os.path.join(out, "key.json"), "w"), indent=1)
    print("FEATURE RENDERS", kind, out, names)
    raise SystemExit(0)
