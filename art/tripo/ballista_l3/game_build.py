"""Blender: builds the game's tower_ballista_l3 from Tripo's GLB, to the same contract as the kit's level 3
(art/blender/tower_ballista_detail.py, TowerLife.client.luau):
  Body          the bastion, mounts and brackets (stays still)
  Skin_barrel   the first crossbow   (weapon 1, Muzzles[1]; turns, pulls and kicks)
  Skin_barrel2  the second crossbow  (weapon 2, Muzzles[2])
All three wear one texture, paint_tower_ballista_l3 (ArtService gives a Skin_ part its own paint only when one is
listed, so the old _barrel/_gold/_props paints must leave Art.luau). Built at game height (6.55 studs = Blender units),
base centred on the origin, front (banners) toward -Y like the kit. A crossbow is every loose piece wholly above the
cut height on its side of x = 0 (no piece joins the two; split_check.py). The paint is shrunk to 1024 (Roblox's max)
and vertex colours are dropped.
Run: blender -b -P game_build.py -- tripo.glb out.fbx [height 6.55] [cut 0.70] [turn -90]
Prints MUZZLE lines (game axes: x = -bx, y = bz, z = by) for TowerService LEVEL_LOOKS."""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = os.path.abspath(args[0]), os.path.abspath(args[1])
HEIGHT = float(args[2]) if len(args) > 2 else 6.55
CUT = float(args[3]) if len(args) > 3 else 0.70
TURN = math.radians(float(args[4]) if len(args) > 4 else -90)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
for o in list(bpy.context.scene.objects):
    if o is not body:
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = body.data
for a in list(me.color_attributes):   # (Roblox drops vertex colours anyway; keep the mesh plain)
    me.color_attributes.remove(a)
pts = [v.co.copy() for v in me.vertices]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])
s = HEIGHT / (hi.z - lo.z)
c, sn = math.cos(TURN), math.sin(TURN)
for v in me.vertices:
    x, y = (v.co.x - (lo.x + hi.x) / 2) * s, (v.co.y - (lo.y + hi.y) / 2) * s
    v.co = Vector((x * c - y * sn, x * sn + y * c, (v.co.z - lo.z) * s))
me.update()

# the paint: one texture, shrunk to 1024
img = None
for mat in me.materials:
    for n in (mat.node_tree.nodes if mat and mat.use_nodes else []):
        if n.type == "TEX_IMAGE" and n.image and any(l.to_socket.name == "Base Color" for l in n.outputs[0].links):
            img = n.image
paint = out[:-4] + "_paint.png"
img.scale(1024, 1024)
img.save_render(paint)

# the split: loose pieces wholly above the cut, by side
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
seen, side_of = set(), {}
cut_z = CUT * HEIGHT
for f in bm.faces:
    if f.index in seen:
        continue
    stack, island = [f], []
    seen.add(f.index)
    while stack:
        g = stack.pop()
        island.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index)
                    stack.append(h)
    zs = [v.co.z for g in island for v in g.verts]
    if min(zs) > cut_z:
        xm = sum(v.co.x for g in island for v in g.verts) / sum(len(g.verts) for g in island)
        for g in island:
            side_of[g.index] = 1 if xm < 0 else 2
bm.free()


def split(name, which):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for p in body.data.polygons:
        p.select = side_of.get(p.index) == which
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    part = [o for o in bpy.context.selected_objects if o is not body][0]
    part.name = part.data.name = name
    return part


# (separate both before renumbering: face indices change after the first separate, so tag first)
layer = body.data.attributes.new("weapon", "INT", "FACE")
for i, p in enumerate(body.data.polygons):
    layer.data[i].value = side_of.get(i, 0)
side_of = None
parts = {}
for name, which in (("Skin_barrel", 1), ("Skin_barrel2", 2)):
    side_of = {i: d.value for i, d in enumerate(body.data.attributes["weapon"].data)}
    parts[name] = split(name, which)
body.name = body.data.name = "Body"
for o in [body, *parts.values()]:
    if "weapon" in o.data.attributes:
        o.data.attributes.remove(o.data.attributes["weapon"])
    # each part's origin at its own bounding-box centre (Roblox puts a MeshPart's CFrame there; TowerLife turns it
    # about that point)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    o.data.calc_loop_triangles()
    print("PART", o.name, "tris", len(o.data.loop_triangles))

# muzzles: each crossbow's bolt tip = its front-most point (toward -Y), the same way the kit prints them
for name in ("Skin_barrel", "Skin_barrel2"):
    o = parts[name]
    ws = [o.matrix_world @ v.co for v in o.data.vertices]
    tip = min(ws, key=lambda p: p.y)
    ctr = sum(ws, Vector()) / len(ws)
    print("CENTRE", name, "%.2f %.2f %.2f" % (ctr.x, ctr.y, ctr.z))
    print("MUZZLE Vector3.new(%.2f, %.2f, %.2f)" % (-tip.x, tip.z, tip.y))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, path_mode="STRIP", object_types={"MESH"},
                         axis_forward="-Z", axis_up="Y")
print("EXPORTED", out, "paint", paint)
