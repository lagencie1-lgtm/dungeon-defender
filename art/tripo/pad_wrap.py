"""Blender: wraps each shoulder pad round the blocky upper arm (pad cycle 7, 2026-12-14). Six rounds of fit numbers
scored 7-8 ("the outer edges stand away from the arm, gaps beneath them"); the close-ups (pad_preview.py, PAD_CLOSE)
showed why: the pads cut off the armour are thin domed plates with no room for the arm inside, so on the game's
placement most of the pad is INSIDE the arm box and only its dome and the tips of its plates come out through the
arm's sides, as loose pieces with the arm between them.

The wrap, like layered clothing on its cage: the pad placed on a 1 x 1.17 x 1 arm as the game places it (HeroService
with the cut pad's cavity, art/tripo/pad_centres_flare.luau), and every point inside the arm box (plus MARGIN) pushed
out to the box's nearest face, its top or a side, MARGIN off it. The painted outside stays where it was; what was
buried comes to lie flat on the arm's top and down its sides, so the pad is a cap round the arm with no gaps.

Reads sets/<Set>/pad<l|r>/game/final_flare.fbx (the cut pad), writes final.fbx and src/shared/PadCentres.luau (the
arm box, which HeroService fits to the arm 1:1: PAD_ROOM 1, no outside cap, PAD_LIFT 0). Then upload the 16 pads.
Run: blender -b -P art/tripo/pad_wrap.py [-- Set ...]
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

ARM = (1.0, 1.17, 1.0)   # (the blocky upper arm: width, length, depth)
ROOM, MOST, COVER, DROP, LIFT = 1.04, 1.12, 0.5, 0.9, -0.04   # (HeroService PAD_ROOM, PAD_MAX, PAD_COVER, PAD_DROP, PAD_LIFT in cycle 6)
MARGIN = 0.04            # (off the arm, a share of its width; 0.03 in the first wrap)
INNER = 0.3              # (the inner skin's share of the margin)
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

CENTRES = {}
ROWS = []
for m in re.finditer(r"(gear_pad\w+) = \{ centre = Vector3.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), w = ([-\d.]+), d = ([-\d.]+)",
                     open(os.path.join(HERE, "pad_centres_flare.luau")).read()):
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
    cx, ceil, cz, w, d = CENTRES[key]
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
    size = [hi[i] - lo[i] for i in range(3)]   # (Blender x across, y depth, z up)
    mid = [(hi[i] + lo[i]) / 2 for i in range(3)]
    # the game's fit (HeroService attachGear, pad branch), as the arm's size in the pad's own units
    k = min(max(ARM[0] * ROOM / (w * size[0]), 0.2), ARM[0] * MOST / size[0])
    kz = min(max(ARM[2] * ROOM / (d * size[1] * k), min(0.6, ARM[2] * MOST / (size[1] * k))), ARM[2] * MOST / (size[1] * k))
    ky = min(max(ARM[1] * COVER / (size[2] * k), 1), 1.5)
    ky = min(ky, ARM[1] * DROP / (size[2] * k))
    hx = ARM[0] / k / 2
    hy = ARM[2] / (k * kz) / 2
    ax = mid[0] - cx * size[0]             # (Roblox x = -Blender x)
    ay = mid[1] + cz * size[1]
    top = mid[2] + ceil * size[2] - LIFT * ARM[1] / (k * ky)   # (the arm's top: the ceiling sits LIFT into it)
    mx, my, mz = MARGIN * 2 * hx, MARGIN * 2 * hy, MARGIN * ARM[0] / (k * ky)
    moved = 0
    for o in meshes:
        for v in o.data.vertices:
            px, py, pz = v.co.x - ax, v.co.y - ay, v.co.z - top
            ix, iy, iz = hx + mx - abs(px), hy + my - abs(py), mz - pz   # (how far inside each face, with the margin)
            if ix <= 0 or iy <= 0 or iz <= 0:
                continue
            # (the first wrap put the pad's outer and inner skins on the same spot, black flickering patches: a point
            # whose face looks out goes MARGIN off the arm, one whose face looks in only INNER of that, under it)
            best = min(ix, iy, iz)
            n = v.normal
            if best == iz:
                v.co.z += iz - (0 if n.z > 0 else (1 - INNER) * mz)
            elif best == ix:
                sx = 1 if px >= 0 else -1
                v.co.x += sx * (ix - (0 if n.x * sx > 0 else (1 - INNER) * mx))
            else:
                sy = 1 if py >= 0 else -1
                v.co.y += sy * (iy - (0 if n.y * sy > 0 else (1 - INNER) * my))
            moved += 1
        o.data.update()
    lib.export_fbx(os.path.join(g, "final.fbx"))
    # (the arm box it was wrapped round, as fractions of the wrapped pad's own box, Roblox axes: the game fits that box
    # to the arm 1:1; a ray-measured cavity, pad_centre.py, would size the wrapped pad by its new box, not the arm's)
    allv = [v.co for o in meshes for v in o.data.vertices]
    lo = [min(v[i] for v in allv) for i in range(3)]
    hi = [max(v[i] for v in allv) for i in range(3)]
    size = [hi[i] - lo[i] for i in range(3)]
    mid = [(hi[i] + lo[i]) / 2 for i in range(3)]
    ROWS.append((key, -(ax - mid[0]) / size[0], (top - mid[2]) / size[2], (ay - mid[1]) / size[1], 2 * hx / size[0],
                 2 * hy / size[1]))
    print("WRAP %-24s moved %d of %d points; arm %.3f x %.3f in pad units (pad %.3f x %.3f x %.3f)" % (
        key, moved, len(allv), 2 * hx, 2 * hy, size[0], size[1], size[2]), flush=True)
with open(os.path.join(ROOT, "src", "shared", "PadCentres.luau"), "w", encoding="utf-8", newline="\n") as f:
    f.write("-- Where the upper arm goes inside each shoulder pad: the arm box each pad was wrapped round\n")
    f.write("-- (art/tripo/pad_wrap.py; do not edit). Fractions of the model's box size, from the box middle, Roblox axes\n")
    f.write("-- (x right, y up, z back): centre = the arm's middle (x, z) and its top (y); w, d = its width and depth.\n")
    f.write("return {\n")
    for r in ROWS:
        f.write("\t%s = { centre = Vector3.new(%.3f, %.3f, %.3f), w = %.3f, d = %.3f },\n" % r)
    f.write("}\n")
print("WRAP DONE")
