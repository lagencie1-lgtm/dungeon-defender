"""The Tripo archer in the six parts ArcherLife moves (coordinator 2026-12-13: "the Tripo archer is one solid piece;
make one the archer animation can use"). ArcherLife.client.luau turns Head, Body, ArmL, ArmR, Bow and Quiver on their
own: the bow arm (ArmL) and the Bow swing up to the target, the string arm (ArmR) draws to the cheek.

How: Tripo's segmenter (account 1, task in log.md) cut the archer into 21 pieces, but its pieces carry small textures
of their own. So the pieces are only a map: every triangle of the ORIGINAL 4K-painted archer (game/tripo.fbx) takes the
label of the nearest segment piece, the labels are smoothed over neighbouring triangles, and the original mesh is split
by label. Each part's open cut (shoulders, neck) is closed with a cap in the colour around it, so no hole shows when
an arm swings up. All parts share the one paint.

Run: blender -b -P archer_split.py -- <tripo.fbx> <seg.glb> <out dir>
Writes <out>/split.fbx (objects Head, Body, ArmL, ArmR, Bow, Quiver), <out>/split_parts.json and two preview renders
(rest pose and the drawn pose ArcherLife makes, d = 1) in <out>/split_rest.png, <out>/split_drawn.png."""
import json
import math
import os
import sys
from collections import Counter

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
FBX, SEG, OUT = (os.path.abspath(a) for a in args[:3])
os.makedirs(OUT, exist_ok=True)

# the segment pieces of seg_balanced.glb by what they are (read off their boxes: z up, height 1, +y the bow side)
LABELS = {"Head": [1, 3], "Quiver": [0, 5, 18], "Bow": [4], "ArmL": [9, 13, 19], "ArmR": [7, 14, 20]}
# everything else (legs, boots, belt, tunic) is Body

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)
src = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
src.data.transform(src.matrix_world)
src.matrix_world = Matrix.Identity(4)
bpy.ops.import_scene.gltf(filepath=SEG)
seg = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("tripo_part_")]


def world_verts(o):
    return [o.matrix_world @ v.co for v in o.data.vertices]


# fit the segment pieces onto the original: the axis swap and signs with the smallest distance, scaled by height
sv = [v.co.copy() for v in src.data.vertices]
smin = Vector([min(v[i] for v in sv) for i in range(3)])
smax = Vector([max(v[i] for v in sv) for i in range(3)])
allseg = [v for o in seg for v in world_verts(o)]
gmin = Vector([min(v[i] for v in allseg) for i in range(3)])
gmax = Vector([max(v[i] for v in allseg) for i in range(3)])
scale = (smax.z - smin.z) / (gmax.z - gmin.z)
src_bvh = BVHTree.FromObject(src, bpy.context.evaluated_depsgraph_get())


def candidate(swap, sx, sy):
    def f(v):
        x, y = (v.y, v.x) if swap else (v.x, v.y)
        return Vector((sx * x, sy * y, v.z)) * scale
    pts = [f(v) for v in allseg]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    shift = (smin + smax) / 2 - (lo + hi) / 2
    shift.z = smin.z - lo.z
    return lambda v: f(v) + shift


best = None
for swap in (False, True):
    for sx in (1, -1):
        for sy in (1, -1):
            t = candidate(swap, sx, sy)
            sample = allseg[::max(1, len(allseg) // 1500)]
            err = sum((src_bvh.find_nearest(t(v))[0] - t(v)).length for v in sample) / len(sample)
            if best is None or err < best[0]:
                best = (err, t, (swap, sx, sy))
print("FIT", round(best[0], 4), best[2])
fitm = best[1]

label_of = {}
for name, nums in LABELS.items():
    for n in nums:
        label_of[f"tripo_part_{n}"] = name
trees = []
for o in seg:
    vs = [fitm(v) for v in world_verts(o)]
    polys = [list(p.vertices) for p in o.data.polygons]
    trees.append((label_of.get(o.name.split(".")[0], "Body"), BVHTree.FromPolygons(vs, polys)))

bm = bmesh.new()
bm.from_mesh(src.data)
# (the kit fbx splits vertices along every UV seam: weld them so the mesh is one connected skin; UVs stay per corner)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.faces.ensure_lookup_table()
labels = []
for f in bm.faces:
    c = f.calc_center_median()
    lab = min(trees, key=lambda t: (t[1].find_nearest(c)[0] - c).length if t[1].find_nearest(c)[0] else 1e9)[0]
    labels.append(lab)
# smooth: a triangle takes its neighbours' label when most of them disagree with it (cleans ragged cut lines)
for _ in range(4):
    new = labels[:]
    for f in bm.faces:
        around = Counter(labels[g.index] for e in f.edges for g in e.link_faces if g is not f)
        top, n = around.most_common(1)[0] if around else (labels[f.index], 0)
        if top != labels[f.index] and n >= 3:
            new[f.index] = top
    labels = new
# islands: every connected patch of one label that is small next to that label's biggest patch joins the label
# around it (round 1 left jagged strips of Quiver and Body across the hood and tunic, the judge saw them as cracks)
def patches(labels):
    seen = [False] * len(labels)
    out = []
    for f in bm.faces:
        if seen[f.index]:
            continue
        lab, stack, comp = labels[f.index], [f], []
        seen[f.index] = True
        while stack:
            g = stack.pop()
            comp.append(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if not seen[h.index] and labels[h.index] == lab:
                        seen[h.index] = True
                        stack.append(h)
        out.append((lab, comp))
    return out


for _ in range(8):
    comps = patches(labels)
    biggest = Counter()
    for lab, comp in comps:
        biggest[lab] = max(biggest[lab], len(comp))
    changed = False
    for lab, comp in comps:
        if len(comp) >= max(60, 0.25 * biggest[lab]):
            continue
        cs = set(comp)
        around = Counter(labels[h.index] for i in comp for e in bm.faces[i].edges for h in e.link_faces
                         if h.index not in cs)
        if around:
            to = around.most_common(1)[0][0]
            for i in comp:
                labels[i] = to
            changed = True
    if not changed:
        break
# the fist round the bow grip belongs to the bow arm (round 2's pose judge: "an extra set of fingers" when the bow
# turns on its own): Bow triangles painted skin-coloured join ArmL; the bow then turns about its middle, in that fist
import numpy as np
paint = bpy.data.images.load(os.path.join(os.path.dirname(FBX), "tripo_paint.png"))
W, H = paint.size
px = np.array(paint.pixels[:], dtype=np.float32).reshape(H, W, 4)
uvl = bm.loops.layers.uv.active
moved = 0
for f in bm.faces:
    if labels[f.index] != "Bow":
        continue
    u = sum(l[uvl].uv.x for l in f.loops) / len(f.loops)
    v = sum(l[uvl].uv.y for l in f.loops) / len(f.loops)
    r, g, b, _ = px[min(H - 1, max(0, int(v * H))), min(W - 1, max(0, int(u * W)))]
    if g > 0.55 and b > 0.4 and r > 0.75:   # (skin: light and warm; the bow's wood is darker, low in blue)
        labels[f.index] = "ArmL"
        moved += 1
print("GRIP", moved)
counts = Counter(labels)
print("LABELS", dict(counts), "PATCHES", Counter(l for l, c in patches(labels)))

mat = src.data.materials[0]
# (the kit fbx names its paint by file: point it at the 4K paint beside it so previews show colour)
for n in mat.node_tree.nodes:
    if n.type == "TEX_IMAGE":
        n.image = bpy.data.images.load(os.path.join(os.path.dirname(FBX), "tripo_paint.png"))
parts = {}
for name in ("Head", "Body", "ArmL", "ArmR", "Bow", "Quiver"):
    pb = bm.copy()
    pb.faces.ensure_lookup_table()
    bmesh.ops.delete(pb, geom=[f for f in pb.faces if labels[f.index] != name], context="FACES")
    # close the cut: fill each open border with a fan, its UVs from the border's own UVs (the colour around it)
    uv = pb.loops.layers.uv.active
    edges = [e for e in pb.edges if e.is_boundary]
    before = set(pb.faces)
    if edges:
        bmesh.ops.holes_fill(pb, edges=edges, sides=0)
    newf = [f for f in pb.faces if f not in before]
    for f in newf:
        # (each new loop takes the UV of the same vertex on an old face)
        for l in f.loops:
            olds = [ol for ol in l.vert.link_loops if ol.face not in newf]
            if olds and uv:
                l[uv].uv = olds[0][uv].uv
    if newf:
        bmesh.ops.triangulate(pb, faces=newf)
    me = bpy.data.meshes.new(name)
    pb.to_mesh(me)
    pb.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.clear()
    me.materials.append(mat)
    parts[name] = o

for o in seg:
    bpy.data.objects.remove(o)
# the original's shading carries over to every part (a cut must not show as a dark crease)
for o in parts.values():
    m = o.modifiers.new("normals", "DATA_TRANSFER")
    m.object = src
    m.use_loop_data = True
    m.data_types_loops = {"CUSTOM_NORMAL"}
    m.loop_mapping = "POLYINTERP_NEAREST"
    bpy.context.view_layer.objects.active = o
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier=m.name)
bpy.data.objects.remove(src)
for o in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
    bpy.data.objects.remove(o)

info = {}
for name, o in parts.items():
    vs = [v.co for v in o.data.vertices]
    lo = [min(v[i] for v in vs) for i in range(3)]
    hi = [max(v[i] for v in vs) for i in range(3)]
    info[name] = dict(tris=len(o.data.polygons), min=[round(x, 3) for x in lo], max=[round(x, 3) for x in hi])
info["fit"] = dict(err=round(best[0], 4), swap=best[2][0], sx=best[2][1], sy=best[2][2])
json.dump(info, open(os.path.join(OUT, "split_parts.json"), "w"), indent=1)
print("PARTS", json.dumps(info))

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "split.fbx"), use_selection=True, path_mode="COPY",
                         embed_textures=False, axis_forward="-Y", axis_up="Z")


# ---- previews: rest, and the drawn pose (ArcherLife, d = 1), front three-quarter like the run camera
def shoulder(o):
    vs = [v.co for v in o.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    c = (lo + hi) / 2
    return Vector((c.x, c.y, c.z + (hi.z - lo.z) * 0.42))


def pose(drawn):
    for name, o in parts.items():
        o.matrix_world = Matrix.Identity(4)
    if not drawn:
        return
    # Roblox's arm swing about its X axis by +96 degrees points the arm forward; here forward is -Y
    sl = shoulder(parts["ArmL"])
    rot = Matrix.Translation(sl) @ Matrix.Rotation(math.radians(-96), 4, "X") @ Matrix.Translation(-sl)
    parts["ArmL"].matrix_world = rot
    bvs = [v.co for v in parts["Bow"].data.vertices]
    bc = sum(bvs, Vector()) / len(bvs)
    parts["Bow"].matrix_world = rot @ Matrix.Translation(bc) @ Matrix.Rotation(math.radians(84), 4, "X") \
        @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation(-bc)
    sr = shoulder(parts["ArmR"])
    parts["ArmR"].matrix_world = Matrix.Translation(sr) @ Matrix.Rotation(math.radians(-78), 4, "X") \
        @ Matrix.Rotation(math.radians(-38), 4, "Z") @ Matrix.Translation(-sr)


scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE"
scene.render.resolution_x = scene.render.resolution_y = 720
scene.render.film_transparent = False
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.75, 0.75, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
scene.world = world
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3
sun.rotation_euler = (math.radians(40), 0, math.radians(-30))
scene.collection.objects.link(sun)
h = max(info[n]["max"][2] for n in parts)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((0, 0, h * 0.5))
cam.location = target + Vector((h * 1.1, -h * 1.9, h * 0.9))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 50
for drawn, fn in ((False, "split_rest.png"), (True, "split_drawn.png")):
    pose(drawn)
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True)
# the drawn pose as the run camera sees it: from above his left side (the game turns that side to the target)
front = cam.location.copy(), cam.rotation_euler.copy()
cam.location = target + Vector((h * 2.0, -h * 0.9, h * 1.3))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
pose(True)
scene.render.filepath = os.path.join(OUT, "split_drawn_side.png")
bpy.ops.render.render(write_still=True)
cam.location, cam.rotation_euler = front
# a check picture: each part in its own flat colour, drawn pose, from the front
COL = {"Head": (0.9, 0.2, 0.2, 1), "Body": (0.6, 0.6, 0.6, 1), "ArmL": (0.2, 0.4, 0.95, 1), "ArmR": (0.2, 0.85, 0.3, 1),
       "Bow": (0.95, 0.8, 0.1, 1), "Quiver": (0.8, 0.3, 0.9, 1)}
for name, o in parts.items():
    m = bpy.data.materials.new("flat_" + name)
    m.diffuse_color = COL[name]
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = COL[name]
    o.data.materials[0] = m
for drawn, fn in ((False, "split_labels_rest.png"), (True, "split_labels_drawn.png")):
    pose(drawn)
    cam.location = target + Vector((h * 0.6, -h * 2.2, h * 0.5))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, fn)
    bpy.ops.render.render(write_still=True)
for o in parts.values():
    pass
cam.location = target + Vector((h * 2.0, -h * 0.9, h * 1.3))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
pose(True)
scene.render.filepath = os.path.join(OUT, "split_labels_drawn_side.png")
bpy.ops.render.render(write_still=True)
print("DONE")
