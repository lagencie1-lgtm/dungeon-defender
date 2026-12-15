"""Blender: splits each set's armour (sets/<Set>/<chestplate|mail|tunic>/game/final_full.fbx, the whole Tripo armour) into the torso piece and its
two shoulder pads, so the game can put each pad on its UpperArm (it moves with the arm) instead of leaving it on the
torso, floating beside the arm (Lemp 2026-12-14: "the shoulder pads are still off the model").
The cut, per model: the body's outer half-width is measured at the chest below the pads (BAND_Z under the top);
every face above PAD_Z under the top whose middle is more than PAD_OUT times that half-width out from the middle is
a pad (left or right by its side). Faces keep their UVs, so the armour's paint (already uploaded) fits all three.
Writes, per set: sets/<Set>/<kind>/game/split/torso.fbx, pad_l.fbx, pad_r.fbx and split.json (the numbers);
pad_l/pad_r are named by Roblox side (Roblox x = -Blender x). Then copies them to the game models: the torso piece
to <kind>/game/final.fbx (gear_<kind>_<set>), the pads to padl/game/final.fbx and padr/game/final.fbx
(gear_padl_<set>, gear_padr_<set>; art/tripo/game_upload.py). Afterwards run armor_centre.py (the torso piece's inside).
Run: blender -b -P art/tripo/armour_split.py [-- Set ...]
"""
import glob
import json
import os
import shutil
import sys

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.join(os.path.dirname(HERE), "blender"))
import lib  # noqa: E402

BAND_Z = 0.68     # the belly band for the body's half-width (under the sleeves and pads): this share of the height under the top
PAD_Z = 0.72      # pads (and the sleeves under them) are above this share of the height under the top
PAD_OUT = 1.06    # and further out than this times the belly half-width

want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for path in sorted(glob.glob(os.path.join(HERE, "sets", "*", "*", "game", "final_full.fbx"))):
    parts = path.replace("\\", "/").split("/")
    s, kind = parts[-4], parts[-3]
    if kind not in ("chestplate", "mail", "tunic") or (want and s not in want):
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    allv = [v.co for o in meshes for v in o.data.vertices]
    top = max(v.z for v in allv)
    bot = min(v.z for v in allv)
    H = top - bot
    cx = (max(v.x for v in allv) + min(v.x for v in allv)) / 2
    band = [abs(v.x - cx) for v in allv if abs(v.z - (top - BAND_Z * H)) < 0.04 * H]
    half = max(band)
    zcut = top - PAD_Z * H
    out = os.path.join(os.path.dirname(path), "split")
    os.makedirs(out, exist_ok=True)
    counts = {}
    # the three pieces, each from a fresh copy of every mesh (body and glow), keeping only its faces
    for piece, keep in (("torso", lambda c: not (c.z > zcut and abs(c.x - cx) > half * PAD_OUT)),
                        ("pad_l", lambda c: c.z > zcut and (c.x - cx) > half * PAD_OUT),      # Roblox left = Blender +x
                        ("pad_r", lambda c: c.z > zcut and (c.x - cx) < -half * PAD_OUT)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath=path)
        n = 0
        for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            bm = bmesh.new()
            bm.from_mesh(o.data)
            # (the preview showed ragged edges where whole faces were taken: first cut the mesh along the three planes
            # of the cut, so every piece ends on a straight line; the UVs are cut with it)
            from mathutils import Vector
            for co, no in (((cx + half * PAD_OUT, 0, 0), (1, 0, 0)), ((cx - half * PAD_OUT, 0, 0), (1, 0, 0)),
                           ((0, 0, zcut), (0, 0, 1))):
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector(co),
                                       plane_no=Vector(no))
            gone = [f for f in bm.faces if not keep(f.calc_center_median())]
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            bm.to_mesh(o.data)
            n_here = len(bm.faces)
            bm.free()
            if n_here == 0:
                bpy.data.objects.remove(o)
            n += n_here
        counts[piece] = n
        lib.export_fbx(os.path.join(out, piece + ".fbx"))
    info = {"set": s, "kind": kind, "half": round(half, 4), "zcut": round(zcut, 4), "top": round(top, 4),
            "height": round(H, 4), "faces": counts}
    json.dump(info, open(os.path.join(out, "split.json"), "w"), indent=1)
    print("SPLIT", json.dumps(info), flush=True)
    shutil.copy(os.path.join(out, "torso.fbx"), os.path.join(os.path.dirname(path), "final.fbx"))
    for side in ("l", "r"):
        g = os.path.join(HERE, "sets", s, "pad" + side, "game")
        os.makedirs(g, exist_ok=True)
        shutil.copy(os.path.join(out, "pad_%s.fbx" % side), os.path.join(g, "final.fbx"))
