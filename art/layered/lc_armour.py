"""Layered clothing trial (gear fit cycle 7, coordinator 2026-12-14): one armour as a Roblox layered-clothing piece, so
Roblox itself fits it to every body (its WrapLayer deforms the mesh from the mannequin's cage onto the wearer's).
Tripo armour is shaped for a person, like Roblox's mannequin, so it is placed on the mannequin of Roblox's
Clothing_Cage_Template.blend (github.com/Roblox/avatar, Legacy/LayeredClothingDeveloperRelease):
  - scaled onto the mannequin's torso: shoulders on its shoulders, lower edge at its hips (measured from the cage)
  - every armour vertex inside the body pushed out to the body's surface (+2 % of the torso width), so nothing of the
    body shows through after Roblox deforms it
  - InnerCage = the template's inner cage (the mannequin); OuterCage = the template's outer cage with every vertex
    whose outward ray meets the armour moved onto the armour's outside (+0.03 studs): the next layer goes over it
Writes art/layered/<name>.fbx with <Name>, <Name>_InnerCage, <Name>_OuterCage, plus a preview render.
Run: blender -b -P art/layered/lc_armour.py -- <set> <kind>      e.g. -- Cinderforge chestplate
"""
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
TRIPO = os.path.join(os.path.dirname(HERE), "tripo")
SET, KIND = sys.argv[sys.argv.index("--") + 1:][:2]
NAME = SET + "Armour"

bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "template", "Clothing_Cage_Template.blend"))
inner = [o for o in bpy.data.objects if o.name.endswith("InnerCage")][0]
outer = [o for o in bpy.data.objects if o.name.endswith("OuterCage")][0]
cage_mw = inner.matrix_world.copy()
inner.name, inner.data.name = NAME + "_InnerCage", NAME + "_InnerCage"
outer.name, outer.data.name = NAME + "_OuterCage", NAME + "_OuterCage"
body = [v.co.copy() for v in inner.data.vertices]          # raw cage space: x right, y up, +z front, studs
body_tree = BVHTree.FromPolygons(body, [list(p.vertices) for p in inner.data.polygons])

# the mannequin's torso, from the cage (Roblox's mannequin: hips where the legs part, shoulders where the arms leave)
def across(y, xmax=0.7):
    xs = [v.x for v in body if abs(v.y - y) < 0.05 and abs(v.x) < xmax]
    return (min(xs), max(xs)) if xs else (0, 0)
HIPS = -0.5
SHOULDER = 1.52
ARM_MID = 0.85             # the middle of the upper arm, from the cage at shoulder height (arms at +-0.6..1.1)

# the armour, in the same space
bpy.ops.import_scene.fbx(filepath=os.path.join(TRIPO, "sets", SET, KIND, "game", "final.fbx"))
parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
to_raw = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))   # Blender z up, -y front -> y up, +z front
for o in parts:
    o.data.transform(to_raw @ o.matrix_world)
    o.matrix_world = Matrix.Identity(4)
bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
if len(parts) > 1:
    bpy.ops.object.join()
arm = bpy.context.active_object
arm.name = arm.data.name = NAME
vs = arm.data.vertices
lo = Vector([min(v.co[i] for v in vs) for i in range(3)])
hi = Vector([max(v.co[i] for v in vs) for i in range(3)])
size = hi - lo
# its shoulder top (ArmorCentres measure: rays from above beside the neck, the median)
tree = BVHTree.FromPolygons([v.co for v in vs], [list(p.vertices) for p in arm.data.polygons])
tops = []
for f in (0.18, 0.22, 0.26, 0.30):
    for side in (-1, 1):
        h = tree.ray_cast(Vector(((lo.x + hi.x) / 2 + side * f * size.x, hi.y + 1, (lo.z + hi.z) / 2)), Vector((0, -1, 0)))
        if h[0]:
            tops.append(h[0].y)
tops.sort()
shoulder = tops[len(tops) // 2]
# uniform: its width to the arms' middles; then up/down: its shoulders to its lower edge = the mannequin's to the hips
s = 2 * ARM_MID / size.x
ky = (SHOULDER - HIPS) / ((shoulder - lo.y) * s)
mid = Vector(((lo.x + hi.x) / 2, 0, (lo.z + hi.z) / 2))
for v in vs:
    p = v.co
    v.co = Vector(((p.x - mid.x) * s, SHOULDER + (p.y - shoulder) * s * ky, (p.z - mid.z) * s))
print("PLACE scale %.3f ky %.3f width %.2f" % (s, ky, size.x * s))

# nothing of the body through it: armour vertices inside the mannequin pushed out to its surface
def inside(tree_, p):
    n, q = 0, p.copy()
    for _ in range(30):
        h = tree_.ray_cast(q, Vector((0, 0, 1)))
        if not h[0]:
            break
        n += 1
        q = h[0] + Vector((0, 0, 1e-4))
    return n % 2 == 1
pushed = 0
for v in vs:
    if inside(body_tree, v.co):
        loc, nrm, _, _ = body_tree.find_nearest(v.co)
        v.co = loc + nrm.normalized() * 0.04
        pushed += 1
print("PUSHED", pushed, "of", len(vs))

# the outer cage onto the armour's outside
atree = BVHTree.FromPolygons([v.co for v in vs], [list(p.vertices) for p in arm.data.polygons])
oc = outer.data
oc.calc_normals_split() if hasattr(oc, "calc_normals_split") else None
moved = 0
for v in oc.vertices:
    n = v.normal.normalized()
    far, q = None, v.co.copy()
    for _ in range(12):
        h = atree.ray_cast(q, n, 1.0)
        if not h[0] or (h[0] - v.co).length > 1.0:
            break
        far = h[0]
        q = h[0] + n * 1e-3
    if far is not None:
        v.co = far + n * 0.03
        moved += 1
print("OUTER CAGE moved", moved, "of", len(oc.vertices))
arm.matrix_world = cage_mw
arm.parent = inner.parent

out = os.path.join(HERE, NAME + ".fbx")
bpy.ops.object.select_all(action="DESELECT")
for o in (arm, inner, outer):
    o.select_set(True)
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={"MESH", "EMPTY"}, path_mode="COPY",
                         embed_textures=True, bake_space_transform=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, NAME + ".blend"))
print("WROTE", out)
