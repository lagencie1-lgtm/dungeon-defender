"""Blender: builds the game's tower model from a Tripo kit fbx (game/<label>.fbx from glb_to_kit: one mesh "Body", base
centred on the origin, front toward -Y, at the live LEVEL_LOOKS height), to the live tower kit's part contract
(TowerService LEVEL_LOOKS, TowerLife.client.luau, Config.TowerShots):
  Ballista / Flame   Body + Skin_barrel  (the weapon: turns toward the target, pulls and kicks; Flame's barrels turn
                                          together on one turret)
  Frost              Body + Skin_roof    (the crystal: rises and glows on the wind-up, Config.TowerShots.FrostCrystal)
  Storm / Ranger     Body only           (the Ranger's archers are their own model, placed by LEVEL_LOOKS Archers)
A moving part is every loose piece (Tripo meshes come in closed pieces) that lies wholly above `cut` (a fraction of the
height) and, when `box` is given, whose centre is inside that XY box (Blender units, kit axes). All parts wear one
paint (paint_<name>, and paint_<name>_<part> pointing at the same id: ArtService paints a Skin_ part only when it has
its own entry).
Run: blender -b -P tower_game.py -- kit.fbx out.fbx <kind> [cut] [part] [x0 x1 y0 y1]
Prints PART lines, MUZZLE (game axes: x = -bx, y = bz, z = by) and TOP, and writes out_preview.png (the moving part
tinted red) and out_parts.json."""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, kind = os.path.abspath(args[0]), os.path.abspath(args[1]), args[2]
cut = float(args[3]) if len(args) > 3 else None
pname = args[4] if len(args) > 4 else None
box = [float(a) for a in args[5:9]] if len(args) > 8 else None

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
for o in list(bpy.context.scene.objects):
    if o is not body:
        bpy.data.objects.remove(o, do_unlink=True)
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = body.data
for a in list(me.color_attributes):
    me.color_attributes.remove(a)
zs = [v.co.z for v in me.vertices]
H = max(zs) - min(zs)

parts = {}
plane = os.environ.get("CUT_MODE") == "plane"
if cut is not None and pname and plane:
    # a horizontal plane cut at cut * H: every face above it (and, with a box, whose centre is inside the XY box)
    # becomes the part; both open edges are capped so neither side looks hollow when the part moves
    bm = bmesh.new()
    bm.from_mesh(me)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector((0, 0, cut * H)), plane_no=Vector((0, 0, 1)))
    bm.faces.ensure_lookup_table()
    for seq in (bm.verts, bm.edges, bm.faces):
        for e in seq:
            e.select = False
    for f in bm.faces:
        c = f.calc_center_median()
        above = all(v.co.z >= cut * H - 1e-4 for v in f.verts)
        inside = not box or (box[0] <= c.x <= box[1] and box[2] <= c.y <= box[3])
        if above and inside:
            f.select_set(True)
    bm.to_mesh(me)
    bm.free()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.object.mode_set(mode="OBJECT")
    me.update()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = [o for o in bpy.context.scene.objects if o.type == "MESH" and o is not body]
    if new:
        part = new[0]
        part.name = part.data.name = pname
        parts[pname] = part
    for o in [body, *parts.values()]:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        edges = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z - cut * H) < 1e-3 for v in e.verts)]
        if edges:
            bmesh.ops.holes_fill(bm, edges=edges, sides=0)
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()
elif cut is not None and pname:
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    seen, pick = set(), set()
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, island = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            island.append(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        vs = [v.co for i in island for v in bm.faces[i].verts]
        if min(v.z for v in vs) < cut * H:
            continue
        # (env MIN_TOP: a piece must also reach this fraction of the height - keeps low flat deck planks on the body)
        if max(v.z for v in vs) < float(os.environ.get("MIN_TOP", "0")) * H:
            continue
        cx = sum(v.x for v in vs) / len(vs)
        cy = sum(v.y for v in vs) / len(vs)
        if box and not (box[0] <= cx <= box[1] and box[2] <= cy <= box[3]):
            continue
        pick.update(island)
    bm.free()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in me.polygons:
        p.select = p.index in pick
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = [o for o in bpy.context.scene.objects if o.type == "MESH" and o is not body]
    if new:
        part = new[0]
        part.name = part.data.name = pname
        parts[pname] = part
        if os.environ.get("SPLIT_X"):
            # two weapons side by side (Ballista 3): the part splits at x = 0 into <part> (x < 0, weapon 1) and
            # <part>2 (x >= 0, weapon 2), each aiming on its own in TowerLife (Lemp 2026-12-08)
            bpy.ops.object.select_all(action="DESELECT")
            part.select_set(True)
            bpy.context.view_layer.objects.active = part
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.separate(type="LOOSE")
            bpy.ops.object.mode_set(mode="OBJECT")
            bits = [o for o in bpy.context.scene.objects if o.type == "MESH" and o is not body]
            sides = {1: [], 2: []}
            for b in bits:
                ws = [b.matrix_world @ v.co for v in b.data.vertices]
                sides[1 if sum(p.x for p in ws) / len(ws) < 0 else 2].append(b)
            parts.clear()
            for side, name in ((1, pname), (2, pname + "2")):
                bpy.ops.object.select_all(action="DESELECT")
                for b in sides[side]:
                    b.select_set(True)
                bpy.context.view_layer.objects.active = sides[side][0]
                bpy.ops.object.join()
                j = bpy.context.view_layer.objects.active
                j.name = j.data.name = name
                parts[name] = j
body.name = body.data.name = "Body"

info = {"height": round(H, 3), "parts": {}}
for o in [body, *parts.values()]:
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    o.data.calc_loop_triangles()
    ws = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector([min(p[i] for p in ws) for i in range(3)])
    hi = Vector([max(p[i] for p in ws) for i in range(3)])
    info["parts"][o.name] = {"tris": len(o.data.loop_triangles), "lo": list(lo), "hi": list(hi)}
    print("PART", o.name, "tris", len(o.data.loop_triangles), "z %.2f-%.2f" % (lo.z, hi.z))


def game(p):
    return [round(-p.x, 2), round(p.z, 2), round(p.y, 2)]


allv = [o.matrix_world @ v.co for o in [body, *parts.values()] for v in o.data.vertices]
top = max(allv, key=lambda p: p.z)
info["top"] = game(top)
if parts:
    o = list(parts.values())[0]
    ws = [o.matrix_world @ v.co for v in o.data.vertices]
    ctr = sum(ws, Vector()) / len(ws)
    if os.environ.get("SPLIT_X"):
        # each crossbow's bolt tip: its front-most point (toward -Y), like ballista_l3/game_build.py
        tips = []
        for o in parts.values():
            ws = [o.matrix_world @ v.co for v in o.data.vertices]
            tips.append(min(ws, key=lambda p: p.y))
        info["muzzles"] = [game(t) for t in tips]
        print("MUZZLES", " ".join("Vector3.new(%.2f, %.2f, %.2f)" % tuple(game(t)) for t in tips))
        tip = tips[0]
    elif kind in ("Ballista", "FlameCannon"):
        # the weapon's two ends along its long flat axis (principal axis of the XY spread); the mouth is the end
        # given by `end` (env MUZZLE_END: "a" or "b", default the one toward -Y, the kit's front)
        cx, cy = ctr.x, ctr.y
        sxx = sum((p.x - cx) ** 2 for p in ws)
        syy = sum((p.y - cy) ** 2 for p in ws)
        sxy = sum((p.x - cx) * (p.y - cy) for p in ws)
        ang = 0.5 * math.atan2(2 * sxy, sxx - syy)
        ax = Vector((math.cos(ang), math.sin(ang), 0))
        proj = [(p - ctr).dot(ax) for p in ws]
        ends, spread = {}, {}
        for tag, sel in (("a", max(proj)), ("b", min(proj))):
            near = [p for p, t in zip(ws, proj) if abs(t - sel) < 0.35]
            ends[tag] = sum(near, Vector()) / len(near)
            spread[tag] = max((p - ends[tag]).length for p in near)
            print("END", tag, "game", game(ends[tag]), "spread %.2f" % spread[tag])
        # a bolt tip is narrow, a cannon's mouth wide
        narrow = "a" if spread["a"] < spread["b"] else "b"
        pick_end = os.environ.get("MUZZLE_END") or (narrow if kind == "Ballista" else ("b" if narrow == "a" else "a"))
        tip = ends[pick_end]
        info["ends"] = {k: game(v) for k, v in ends.items()}
        info["end"] = pick_end
    else:
        tip = Vector((0, 0, ctr.z))
    info["muzzle"] = game(tip)
    mark_at = tip
else:
    info["muzzle"] = [0.0, round(top.z * 0.9, 2), 0.0]
    mark_at = Vector((0, 0, top.z * 0.9))
print("MUZZLE Vector3.new(%.2f, %.2f, %.2f)" % tuple(info["muzzle"]), "TOP", info["top"], "HEIGHT %.2f" % H)

# preview: the moving part red, from the run camera's side (front-left, above)
for o in [body, *parts.values()]:
    o.color = (1, 0.15, 0.1, 1) if o in parts.values() else (0.8, 0.8, 0.8, 1)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.35, location=mark_at)
dot = bpy.context.active_object
dot.color = (0.1, 0.4, 1, 1)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
bpy.context.scene.collection.objects.link(cam)
d = max(H, 6) * 2.2
cam.location = Vector((-d * 0.55, -d * 0.75, H * 0.5 + d * 0.55))
cam.rotation_euler = (Vector((0, 0, H * 0.45)) - cam.location).to_track_quat("-Z", "Y").to_euler()
bpy.context.scene.camera = cam
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.color_type = "OBJECT"
sc.render.resolution_x = sc.render.resolution_y = 400
sc.render.filepath = out[:-4] + "_preview.png"
bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(cam, do_unlink=True)
bpy.data.objects.remove(dot, do_unlink=True)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, path_mode="STRIP", object_types={"MESH"},
                         axis_forward="-Z", axis_up="Y")
json.dump(info, open(out[:-4] + "_parts.json", "w"), indent=1)
print("EXPORTED", out)
