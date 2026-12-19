"""Blender: how far a tower look reaches toward the tower mastery banner's spot (TowerService LEVEL_LOOKS Mark).
The live Marks all lie along one direction from the tower's spot (game (-0.993, 0, 0.118)), at a radius that keeps the
banner clear of the look. For each look (scaled to its game height, its bottom centre on the spot) this prints the
look's reach along that direction: the farthest vertex inside the banner's lane (within `half` studs to either side)
between `foot` studs (the banner's spike may stand in the footing's grass, like art/blender/mastery_clip.py) and
`top` studs (the banner is Config.TowerMastery.MarkHeight 3.4 tall: an arm that swings out above it does not count).
A new look's Mark radius is its reach plus the margin the live looks keep (run this on a live look to read it:
1.0 to 1.1 studs on the Storm Obelisk and Flame Cannon looks, 2026-12-18).
Run: blender -b -P mark_reach.py -- looks.json out.json [half] [foot] [top]
  looks.json: [[name, fbx, height], ...]
Game (x, y, z) is Blender (-x, z, y)."""
import json
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
looks, out = json.load(open(args[0])), args[1]
half = float(args[2]) if len(args) > 2 else 1.0
foot = float(args[3]) if len(args) > 3 else 0.6
top = float(args[4]) if len(args) > 4 else 3.8
DIR = Vector((0.993, 0.118, 0.0)).normalized()   # game (-0.993, 0, 0.118)
SIDE = Vector((-DIR.y, DIR.x, 0.0))

result = {}
for name, fbx, height in looks:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=fbx)
    pts = []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            pts += [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    s = height / (hi.z - lo.z)
    mid = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    reach, width = 0.0, 0.0
    for p in pts:
        q = (p - mid) * s
        width = max(width, abs(q.x), abs(q.y))
        if foot <= q.z <= top and abs(q.dot(SIDE)) <= half:
            reach = max(reach, q.dot(DIR))
    # (also the look's highest point, in game axes from the bottom centre of its box: where a lobbed shot leaves from)
    tip = max(pts, key=lambda p: p.z)
    tip = (tip - mid) * s
    result[name] = {"reach": round(reach, 2), "half_width": round(width, 2), "height": height,
                    "top": [round(-tip.x, 2), round(tip.z, 2), round(tip.y, 2)]}
    print("REACH", name, result[name])
json.dump(result, open(out, "w"), indent=1)
