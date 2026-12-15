"""Blender: bends each shoulder pad's outer overhang down round the arm (pad cycles 1-6, 2026-12-14: six rounds of
fit numbers in the game, judge 7-8 every time, "the outer edges stand away from the upper arms, gaps beneath them";
the pads are flared plates cut off the armour, their outer part reaching out past the arm whatever the fit).

The hinge: the arm's outer top corner as the game places the pad (HeroService: the cavity's middle over the arm's
middle, the outside PAD_MAX x the arm, so the arm is the pad's width / PAD_MAX, its top at the cavity's ceiling).
Every point further out than the hinge moves in and down (a shear): what reached out past the arm's face is pulled
in to KEEP_OUT of it and dropped DROP for each unit, so the plate turns down over the arm's shoulder. The points keep their UVs,
so the paint goes with them. The inner side (toward the neck, under the chest piece) is not touched.

Reads sets/<Set>/pad<l|r>/game/final_flare.fbx (the cut pad, saved there the first time from final.fbx), writes
final.fbx. Then: blender -b -P art/tripo/pad_centre.py (the cavity again), upload the 16 pads.
Run: blender -b -P art/tripo/pad_conform.py [-- Set ...]
"""
import glob
import os
import re
import shutil
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.append(os.path.join(os.path.dirname(HERE), "blender"))
import lib  # noqa: E402

PAD_MAX = 1.12     # (HeroService PAD_MAX, cycle 6)
KEEP_OUT = 0.3     # (what is left of the overhang past the arm's outer face)
DROP = 0.8         # (how far down a point goes for each unit it was out past the face)
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

CENTRES = {}
for m in re.finditer(r"(gear_pad\w+) = \{ centre = Vector3.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), w = ([-\d.]+), d = ([-\d.]+)",
                     open(os.path.join(ROOT, "src", "shared", "PadCentres.luau")).read()):
    CENTRES[m.group(1)] = [float(m.group(i)) for i in range(2, 7)]

for g in sorted(glob.glob(os.path.join(HERE, "sets", "*", "pad?", "game"))):
    parts = g.replace("\\", "/").split("/")
    s, kind = parts[-3], parts[-2]
    if want and s not in want:
        continue
    flare = os.path.join(g, "final_flare.fbx")
    if not os.path.exists(flare):
        shutil.copy(os.path.join(g, "final.fbx"), flare)
    key = "gear_%s_%s" % (kind, s.lower())
    cx, ceil, _cz, _w, _d = CENTRES[key]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=flare)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    allv = [v.co for o in meshes for v in o.data.vertices]
    lo = [min(v[i] for v in allv) for i in range(3)]
    hi = [max(v[i] for v in allv) for i in range(3)]
    size = [hi[i] - lo[i] for i in range(3)]
    mid = [(hi[i] + lo[i]) / 2 for i in range(3)]
    # (Blender x = -Roblox x; the hero's left arm on Blender +x: a left pad reaches out toward +x)
    out = 1 if kind == "padl" else -1
    centre_x = mid[0] - cx * size[0]
    zc = mid[2] + ceil * size[2]
    arm = size[0] / PAD_MAX
    u0 = arm / 2                    # (the hinge: the arm's outer face, from the cavity's middle)
    moved = 0
    for o in meshes:
        for v in o.data.vertices:
            u = out * (v.co.x - centre_x)
            e = u - u0
            if e <= 0:
                continue
            # (a shear, not an arc: an arc round the corner squashes the parts already hanging below the arm's top)
            nu = u0 + e * KEEP_OUT
            nz = v.co.z - e * DROP
            v.co.x = centre_x + out * nu
            v.co.z = nz
            moved += 1
        o.data.update()
    lib.export_fbx(os.path.join(g, "final.fbx"))
    print("CONFORM %-24s moved %d of %d points, arm %.3f, hinge %.3f" % (key, moved, len(allv), arm, u0),
          flush=True)
print("CONFORM DONE")
