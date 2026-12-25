"""Where an amulet's cord lies on every chest piece (2026-12-25, the 20 cycles: the cord was two loose sticks in front of the
chest). Rays from the front find the chest under a hanging curve from the collar down to the pendant; the points are written as
fractions of the armour's box (Roblox axes), so the game can stretch them with the armour onto every avatar.

Run: blender -b -P chest_cord.py -- look out.png <key>=<fbx>=<paint> ...      front views with a grid of the box's tenths
     blender -b -P chest_cord.py -- cord places.json out.luau preview.png <key>=<fbx>=<paint>[=<amulet fbx>=<amulet paint>] ...
places.json: {key: [pendant top z, cord half width at the collar, collar z]} in box fractions from the middle"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
mode = args.pop(0)
if mode == "cord":
    places, luau = json.load(open(args.pop(0))), args.pop(0)
out = args.pop(0)
STEP = 1.45
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def material(path):
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.abspath(path))
    m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    m.node_tree.nodes.active = t
    return m


def flat(c):
    m = bpy.data.materials.new("c")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
    m.diffuse_color = (*c, 1)
    return m


def load(fbx, paint):
    """the model's points in the world, its faces, and one object of it"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    made = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    for o in made:
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix()
        if o.name.startswith("Body") or len(made) == 1:
            o.data.materials.clear()
            o.data.materials.append(material(paint))
    v, f = [], []
    for o in made:
        n = len(v)
        v += [p.co.copy() for p in o.data.vertices]
        f += [[n + i for i in p.vertices] for p in o.data.polygons]
    lo = Vector([min(p[i] for p in v) for i in range(3)])
    hi = Vector([max(p[i] for p in v) for i in range(3)])
    return made, v, f, (lo + hi) / 2, hi - lo


def line(a, b, r, m):
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length, vertices=8, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = d.to_track_quat("Z", "Y")
    o.data.materials.append(m)
    return o


rows = []
steel = flat((0.95, 0.8, 0.4))
grid = flat((1, 0, 0.6))
for i, item in enumerate(args):
    key, fbx, paint, *pend = item.split("=")
    made, v, f, mid, size = load(fbx, paint)
    k = 1 / size.z          # (every chest drawn one unit tall)
    tree = BVHTree.FromPolygons(v, f)

    def hit(x, z):
        """the chest's surface in front of a spot given in box fractions from the middle"""
        p = tree.ray_cast(Vector((mid.x + x * size.x, mid.y - size.y * 2, mid.z + z * size.z)), Vector((0, 1, 0)))
        return p[0], p[1]
    shift = Matrix.Translation((i * STEP, 0, 0)) @ Matrix.Scale(k, 4) @ Matrix.Translation(-mid)
    extra = []
    if mode == "look":
        for t in range(-5, 6):
            w = 0.004 if t == 0 else 0.0015
            extra.append(line(Vector((-0.6 * size.x / size.z, -1, t / 10)), Vector((0.6 * size.x / size.z, -1, t / 10)), w, grid))
            extra.append(line(Vector((t / 10 * size.x / size.z, -1, -0.5)), Vector((t / 10 * size.x / size.z, -1, 0.5)), w, grid))
        for o in extra:
            o.matrix_world = Matrix.Translation((i * STEP, 0, 0)) @ o.matrix_world
        extra = []
    else:
        top, wide, collar = places[key][:3]
        x0 = places[key][3] if len(places[key]) > 3 else 0.0
        neck = places[key][4] if len(places[key]) > 4 else 0.455
        r = 0.0095 * size.z
        pts = []
        for side in (-1, 1):
            half = []
            for j in range(7):
                t = j / 6
                x = x0 + side * (0.012 + (wide - 0.012) * t ** 0.5)
                z = top + (collar - top) * t ** 1.15
                p, n = hit(x, z)
                half.append([x, z, p.y if p else None])
            ys = [h[2] for h in half if h[2] is not None]
            for h in half:
                if h[2] is None:
                    h[2] = ys[-1]
            # a cord pulled tight lies on the bumps, not in the dips between them
            for _ in range(3):
                for j in range(1, 6):
                    a, b = half[j - 1][2], half[j + 1][2]
                    half[j][2] = min(half[j][2], (a + b) / 2)
            pts.append([Vector((mid.x + x * size.x, y - r * 0.6, mid.z + z * size.z)) for x, z, y in half])
            # round the outside of the collar to the back of the neck: from the neck's middle outwards through the collar's wall
            last = pts[-1][-1]
            z = mid.z + size.z * neck
            rim = [tree.ray_cast(Vector((mid.x, mid.y, z)), Vector((math.sin(a), math.cos(a), 0)))[0] for a in [math.tau * q / 24 for q in range(24)]]
            rim = [q for q in rim if q and (q - Vector((mid.x, mid.y, z))).length < 0.36 * size.x]
            nx, ny = (min(q.x for q in rim) + max(q.x for q in rim)) / 2, (min(q.y for q in rim) + max(q.y for q in rim)) / 2
            for a in (1.35, 2.2, math.pi):       # (from the front, round one side)
                d = Vector((side * math.sin(a), -math.cos(a), 0))
                c, at = Vector((nx, ny, z)), None
                for _ in range(8):                      # (the outer face of the wall: the last hit close behind the first)
                    q = tree.ray_cast(c if at is None else at + d * 1e-4, d)[0]
                    if q is None or at is not None and (q - at).length > 0.13 * size.x or (q - c).length > 0.36 * size.x:
                        break
                    at = q
                if at is not None:
                    pts[-1].append(at + d * r * 0.6)
        p, n = hit(x0, top)
        # (2026-12-25, photos of the worn sets: the pendant hung upright in the air in front of a belly that falls back) it LIES
        # on the chest: of all leans that keep its back in front of the chest, the one with the least air behind it
        tall = float(places[key][5] if len(places[key]) > 5 else places.get("_pendant", 0.2)) * size.x
        spots = [(q * tall, hit(x0 + w, top - q * tall / size.z)[0]) for q in (0.05, 0.2, 0.35, 0.5, 0.65, 0.8, 0.95) for w in (-0.05, 0, 0.05)]
        spots = [(q, h.y) for q, h in spots if h]
        front, lean = min(((min(y - g * q for q, y in spots), g) for g in [n / 50 for n in range(-25, 26)]), key=lambda c: sum(y - c[0] - c[1] * q for q, y in spots))
        foot = Vector((mid.x + x0 * size.x, front + lean * tall, mid.z + top * size.z - tall))
        print("PENDANT", key, "lean", lean, "air", round(sum(y - front - lean * q for q, y in spots) / len(spots), 4), "upright", round(sum(y - min(y for _, y in spots) for _, y in spots) / len(spots), 4))
        rows.append((key, mid, size, pts, Vector((mid.x + x0 * size.x, front, mid.z + top * size.z)), r, foot))
        for half in pts:
            for a, b in zip(half, half[1:]):
                extra.append(line(a, b, r, steel))
        if pend:
            pm, pv, pf, pmid, psize = load(pend[0], pend[1])
            s = float(places[key][5] if len(places[key]) > 5 else places.get("_pendant", 0.2)) * size.x / psize.z
            m = Matrix.Translation((mid.x + x0 * size.x, front, mid.z + top * size.z)) @ Matrix.Rotation(math.atan(lean), 4, "X") @ Matrix.Translation((0, -psize.y * s * 0.45, -psize.z * s * 0.5)) @ Matrix.Scale(s, 4) @ Matrix.Translation(-pmid)
            for o in pm:
                o.matrix_world = shift @ m
    for o in made:
        o.matrix_world = shift
    for o in extra:
        o.matrix_world = shift @ o.matrix_world
n = len(args)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = n * STEP
scene.render.engine = "BLENDER_WORKBENCH"
s = scene.display.shading
s.light, s.color_type, s.show_cavity = "FLAT", "TEXTURE", False
scene.render.resolution_x, scene.render.resolution_y = n * 900, 780
scene.view_settings.view_transform = "Standard"
if scene.world is None:
    scene.world = bpy.data.worlds.new("w")
for tag, turn in (("", 0.0),) if mode == "look" else (("", 0.0), ("_side", 50.0), ("_back", 130.0)):
    bpy.context.view_layer.update()
    if turn:        # each chest turned about its own middle
        pass
    cam.location, cam.rotation_euler = ((n - 1) * STEP / 2, -20, 0), (math.pi / 2, 0, 0)
    scene.render.filepath = out[:-4] + tag + ".png"
    if turn:
        a = math.radians(turn)
        for o in scene.objects:
            if o.type == "MESH":
                c = o.matrix_world @ (sum((Vector(q) for q in o.bound_box), Vector()) / 8)
                i = round(c.x / STEP)
                p = Matrix.Translation((i * STEP, 0, 0))
                o.matrix_world = p @ Matrix.Rotation(a, 4, "Z") @ p.inverted() @ o.matrix_world
    bpy.ops.render.render(write_still=True)
if mode == "cord":
    with open(luau, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("-- Where an amulet's cord lies on each chest piece (art/blender/chest_cord.py; do not edit). Fractions of the armour's\n")
        fh.write("-- box from its middle, Roblox axes: left and right = the cord from the pendant up over the collar; hang = the ring's place, foot = where the pendant's lower end rests.\n")
        fh.write("return {\n")
        for key, mid, size, pts, hang, r, foot in rows:
            def V(p):
                q = p - mid
                return "Vector3.new(%.3f, %.3f, %.3f)" % (-q.x / size.x, q.z / size.z, q.y / size.y)
            fh.write("\t%s = { hang = %s, foot = %s,\n\t\t{ %s },\n\t\t{ %s } },\n" % (key, V(hang), V(foot), ", ".join(V(p) for p in pts[0]), ", ".join(V(p) for p in pts[1])))
        fh.write("}\n")
print("CORD DONE", len(rows))
