"""Blender: shortens a helm's scarf (2026-12-15, back rounds 5-8: Hearthwatch 8-9, "on the second avatar a broad,
mostly plain flap covers the upper-back plate detail": the helm grows with a big head and its red scarf hangs far down
the back). Every vertex below the helm's rim (HelmCentres rim: the lowest height its walls stand) is pulled up toward
the rim, KEEP of its distance kept, so the scarf ends at the collar on every head size. UVs and paint unchanged.
Run: blender -b -P art/tripo/helm_scarf.py -- <Set> [KEEP]   (writes final.fbx, the old one kept as final_longscarf.fbx)
"""
import os
import re
import shutil
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
args = sys.argv[sys.argv.index("--") + 1:]
SET = args[0]
KEEP = float(args[1]) if len(args) > 1 else 0.35
g = os.path.join(HERE, "sets", SET, "helm", "game")
src = os.path.join(g, "final_longscarf.fbx")
if not os.path.exists(src):
    shutil.copy(os.path.join(g, "final.fbx"), src)
line = [l for l in open(os.path.join(ROOT, "src", "shared", "HelmCentres.luau"), encoding="utf-8")
        if l.strip().startswith("gear_helm_%s " % SET.lower())][0]
rim = float(re.search(r"rim = (-?[0-9.]+)", line).group(1))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
ws = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
lo, hi = min(v.z for v in ws), max(v.z for v in ws)
cut = (lo + hi) / 2 + rim * (hi - lo)     # (the rim in Blender z: up)
moved = 0
for o in meshes:
    inv = o.matrix_world.inverted()
    for v in o.data.vertices:
        w = o.matrix_world @ v.co
        if w.z < cut:
            w.z = cut - (cut - w.z) * KEEP
            v.co = inv @ w
            moved += 1
bpy.ops.export_scene.fbx(filepath=os.path.join(g, "final.fbx"), use_selection=False, path_mode="COPY",
                         embed_textures=False, mesh_smooth_type="FACE")
print("SCARF %s rim %.3f keep %.2f moved %d of %d vertices, height %.3f -> %.3f" % (
    SET, rim, KEEP, moved, len(ws), hi - lo, hi - (cut - (cut - lo) * KEEP)))
