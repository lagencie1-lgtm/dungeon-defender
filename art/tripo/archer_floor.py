"""Where a Ranger look's archers can stand (TowerService LEVEL_LOOKS Archers): for each archer spot, a vertical ray
through the model finds every surface on that line; the lookout floor is the lowest surface above 30 % of the height with an open gap
of at least 1.5 studs above it (the window band), the eave is the next surface above (calibrated on the live looks:
5.3, 6.58, 7.67 as LEVEL_LOOKS says). The model is scaled to the
look's game height, its bottom centre at the origin, like TowerService useModel.
Run: blender -b -P archer_floor.py -- model.fbx height "x,z;x,z"   (game x, z of each spot)
Prints FLOOR <x> <z> floor <y> eave <y> hits [...]. Game (x, y, z) is Blender (-x, z, y)."""
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
path, height, spots = args[0], float(args[1]), [tuple(float(v) for v in s.split(",")) for s in args[2].split(";")]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=path)
bm = bmesh.new()
for o in bpy.data.objects:
    if o.type == "MESH":
        m = o.data.copy()
        m.transform(o.matrix_world)
        bm.from_mesh(m)
pts = [v.co for v in bm.verts]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])
k = height / (hi.z - lo.z)
c = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
for v in bm.verts:
    v.co = (v.co - c) * k
tree = BVHTree.FromBMesh(bm)
for gx, gz in spots:
    x, y = -gx, gz
    hits, z = [], -1.0
    while z < height + 1:
        h = tree.ray_cast(Vector((x, y, z)), Vector((0, 0, 1)), height + 2)
        if h[0] is None:
            break
        hits.append(round(h[0].z, 2))
        z = h[0].z + 0.02
    floor = eave = None
    for i, hz in enumerate(hits):
        above = hits[i + 1] if i + 1 < len(hits) else height
        if hz > height * 0.3 and above - hz >= 1.5:
            floor, eave = hz, above
            break
    print(f"FLOOR {gx} {gz} floor {floor} eave {eave} hits {hits}", flush=True)
