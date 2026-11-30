"""Clip check for the tower mastery banner (Config.TowerMastery): every tower look on every level placed as the game
places it (TowerService useModel: scaled to its LEVEL_LOOKS height, its bottom centre on the tower's spot), the 5 x 5
plinth (Base, 0.55 tall), and the banner placed as setMasteryMark places it (scaled to MarkHeight, its bottom centre at
the spot + MarkSpot, turned MarkYaw about the up axis). Reports, per look, whether any banner triangle crosses a tower
triangle, and the clearance (the smallest distance from the banner's surface points to the tower).
With "radii" in mark.json the banner is also slid out along its spot's direction (feet on the ground, y = 0) to each
radius in turn, and the smallest radius where nothing above "foot" studs crosses the look is reported per look
("clear_radius"): the foot's spike may stand in the footing's grass, the rest must stay clear.
Run: blender -b -P mastery_clip.py -- banner.fbx looks.json mark.json out.json
  looks.json: [[name, fbx, height], ...]   mark.json: {"height": h, "spot": [x, y, z] (game), "yaw": degrees, "sink": s}
Game (x, y, z) is Blender (-x, z, y); a turn about the game's up axis is the same turn about Blender's Z."""
import json
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
banner_fbx, looks, mark, out = args[0], json.load(open(args[1])), json.load(open(args[2])), args[3]


def load(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    objs = [o for o in set(bpy.data.objects) - before if o.type == "MESH"]
    bm = bmesh.new()
    for o in objs:
        m = bmesh.new()
        m.from_mesh(o.data)
        m.transform(o.matrix_world)
        tmp = bpy.data.meshes.new("tmp")
        m.to_mesh(tmp)
        bm.from_mesh(tmp)
        m.free()
    for o in set(bpy.data.objects) - before:
        bpy.data.objects.remove(o, do_unlink=True)
    return bm


def place(bm, height, feet_at, yaw=0.0):
    lo = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
    feet = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    k = height / (hi.z - lo.z)
    m = Matrix.Translation(feet_at) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(k, 4) @ Matrix.Translation(-feet)
    bm.transform(m)
    return bm


def game(x, y, z):
    return Vector((-x, z, y))


bpy.ops.wm.read_factory_settings(use_empty=True)
ban = place(load(banner_fbx), mark["height"], game(*mark["spot"]) - Vector((0, 0, mark.get("sink", 0.0))), mark["yaw"])
ban_tree = BVHTree.FromBMesh(ban)
# sample points on the banner's surface (vertices and face centres)
pts = [v.co.copy() for v in ban.verts] + [f.calc_center_median() for f in ban.faces]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])
res = {"banner_box_game": {"min": [-hi.x, lo.z, lo.y], "max": [-lo.x, hi.z, hi.y]}, "looks": {}}
# the plinth (Base): 5 x 5, from the ground to 0.55
plinth = bmesh.new()
bmesh.ops.create_cube(plinth, size=1.0)
bmesh.ops.scale(plinth, vec=(5, 5, 0.55), verts=plinth.verts)
bmesh.ops.translate(plinth, vec=(0, 0, 0.275), verts=plinth.verts)
for name, fbx, height in looks:
    if mark.get("spots"):   # (each look's own spot, game coordinates of the feet: TowerService LEVEL_LOOKS "Mark")
        ban.free()
        ban = place(load(banner_fbx), mark["height"], game(*mark["spots"][name]), mark["yaw"])
        ban_tree = BVHTree.FromBMesh(ban)
        feet_z = game(*mark["spots"][name]).z
        pts = [f.calc_center_median() for f in ban.faces if min(v.co.z for v in f.verts) > feet_z + mark.get("foot", 0.42)]
    tower = place(load(fbx), height, Vector((0, 0, 0)))
    tree = BVHTree.FromBMesh(tower)
    hits = ban_tree.overlap(tree)
    if mark.get("spots"):
        feet_z = game(*mark["spots"][name]).z
        ban.faces.ensure_lookup_table()
        hits = [h for h in hits if min(v.co.z for v in ban.faces[h[0]].verts) > feet_z + mark.get("foot", 0.42)]
    clear = min((tree.find_nearest(p)[3] for p in pts if tree.find_nearest(p)[0] is not None), default=99)
    # banner points inside the tower's footing (below 1.5 studs, within the tower's outline at that height): a
    # closed tower mesh contains them; a ray up from the point crossing the mesh an odd number of times
    inside = 0
    for p in pts:
        n, start = 0, p.copy()
        for _ in range(40):
            hit = tree.ray_cast(start, Vector((0, 0, 1)))
            if hit[0] is None:
                break
            n += 1
            start = hit[0] + Vector((0, 0, 1e-4))
        inside += n % 2
    tlo = Vector([min(v.co[i] for v in tower.verts) for i in range(3)])
    thi = Vector([max(v.co[i] for v in tower.verts) for i in range(3)])
    res["looks"][name] = {"crossing_triangles": len(hits), "points_inside": inside, "of_points": len(pts),
                          "clearance": round(clear, 3),
                          "tower_box_game": {"min": [-thi.x, tlo.z, tlo.y], "max": [-tlo.x, thi.z, thi.y]}}
    print("CLIP", name, json.dumps({k: v for k, v in res["looks"][name].items() if k != "tower_box_game"}), flush=True)
    if mark.get("radii"):
        # plant it on the look's footing: at each radius along the spot's direction the feet go on the highest surface
        # under the pole (rays down at the pole's middle and four corners), the spike and collar ("foot" studs) sunk in
        # the stones; the first radius where nothing above the foot crosses the look wins
        d = Vector((-mark["spot"][0], mark["spot"][2], 0)).normalized()
        foot = mark.get("foot", 0.45)
        sink = mark.get("sink", 0.0)
        res["looks"][name]["plant"] = None
        for r in mark["radii"]:
            c = d * r
            ground = 0.0
            for ox, oy in ((0, 0), (0.22, 0.22), (-0.22, 0.22), (0.22, -0.22), (-0.22, -0.22)):
                hit = tree.ray_cast(Vector((c.x + ox, c.y + oy, mark.get("footing_top", 1.6))), Vector((0, 0, -1)))   # (only the footing: from just above it)
                if hit[0] is not None:
                    ground = max(ground, hit[0].z)
            feet = c + Vector((0, 0, ground - sink))
            b2 = place(load(banner_fbx), mark["height"], feet, mark["yaw"])
            keep = set(f for f in b2.faces if min(v.co.z for v in f.verts) > feet.z + foot)
            bmesh.ops.delete(b2, geom=[f for f in b2.faces if f not in keep], context="FACES")
            n = len(BVHTree.FromBMesh(b2).overlap(tree)) if b2.faces else 0
            b2.free()
            if n == 0:
                # game coordinates of the feet: Blender (x, y, z) is game (-x, z, y)
                res["looks"][name]["plant"] = {"radius": r, "ground": round(ground, 3),
                                               "game": [round(-feet.x, 2), round(feet.z, 2), round(feet.y, 2)]}
                break
        print("PLANT", name, json.dumps(res["looks"][name]["plant"]), flush=True)
    tower.free()
pt = BVHTree.FromBMesh(plinth)
res["plinth_points_inside"] = sum(1 for p in pts if abs(p.x) < 2.5 and abs(p.y) < 2.5 and 0 <= p.z < 0.55)
res["foot_below_plinth_top"] = round(0.55 - lo.z, 3)
json.dump(res, open(out, "w"), indent=1)
print("CLIP DONE", out)
