"""A new bow for the split archer, held at its straight middle grip (Lemp 2026-12-13: "ranger is holding the bow on
the curvey wood, this need to be fixed"). Tripo's bow is lopsided: the fist sat where the upper curved limb begins,
and ArcherLife turned the bow about the middle of its box, so in the drawn pose the hand ended up on a limb as well.

Here Tripo's bow is replaced by one built in code, in its colours (the same paint, its wood and its string): a straight
grip through the fist, two even curved limbs above and below it with small recurved tips, and the string between the
tips. The bow is the same above and below the fist, and a tiny part "Grip" marks the middle of the fist: ArcherLife
turns the bow about that point, so the hand stays on the grip in every pose. Nothing else moves.

Run: blender -b -P bow_grip.py -- <split dir>   (reads split.fbx + split_paint.png, writes grip.fbx, grip_parts.json and
previews <split|grip>_<rest|drawn>_<front|side|34>.png: split = the bow as it was)"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

D = os.path.abspath(sys.argv[sys.argv.index("--") + 1])

# measured on Tripo's bow (z up, the bow side +X): the wood runs through the fist's middle at about (0.935, -0.80);
# both tips sit over (0.745, -0.668): the string side. The fist's own middle is z 1.315.
GRIP = Vector((0.935, -0.80, 1.315))   # (Tripo's bow at the finger scraps; the new grip is the fist: rebuild())
STRING_XY = Vector((0.745, -0.668, 0))
# Tripo's bow hung half a stud in front of the fist, held only by a few finger scraps (round 1 gave those to the bow
# arm). The new bow goes through the fist itself; its wood faces forward, its string back (clear of his side).
# (Lemp/coordinator 2026-12-13, option B: "turn the bow so its curve reads from the front at rest") the bow's plane is
# turned 45 degrees: wood forward and out, string back and in, so the curve shows from the front and from the side
N = Vector((0.7071, -0.7071, 0))   # from the string to the wood
HALF = 0.86            # half the bow's length (Tripo's: 0.94, its lower tip near the boots)
RISER = 0.13           # the straight grip, as a share of the half length
DEPTH = 0.29           # how far the limbs bend back towards the string side
R_GRIP, R_LIMB, R_TIP = 0.07, 0.068, 0.04   # (Tripo's bow is chunky: about 0.12 across its limbs)
R_STRING = 0.013   # (option B: thicker, so it reads on a phone)


def load(fn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(D, fn))
    parts = {}
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.name = o.name.split(".")[0]
        parts[o.name] = o
    for o in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)
    paint = bpy.data.images.load(os.path.join(D, "split_paint.png"))
    for o in parts.values():
        for m in o.data.materials:
            if m and m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == "TEX_IMAGE":
                        n.image = paint
    return parts


def box(o):
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    return lo, hi


def smooth(a, b, x):
    x = min(1.0, max(0.0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def build_bow(old):
    # the paint under Tripo's wood (mid upper limb) and under its string
    uv = old.data.uv_layers.active.data
    import numpy as np
    img = bpy.data.images.load(os.path.join(D, "split_paint.png"))
    W, H = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)

    def colour(p):
        c = sum((uv[i].uv for i in p.loop_indices), Vector((0, 0))) / len(p.loop_indices)
        return c, px[min(H - 1, int(c.y * H)), min(W - 1, int(c.x * W))][:3]
    # the wood: the median colour of the bow's limbs (away from the fist and the string)
    limbs = [colour(p) for p in old.data.polygons if abs(p.center.z - 1.3) > 0.25
             and (Vector((p.center.x, p.center.y, 0)) - STRING_XY).length > 0.06]
    med = np.median(np.array([c for _, c in limbs]), axis=0)
    wood_uv = min(limbs, key=lambda uc: float(np.abs(uc[1] - med).sum()))[0]
    print("WOOD", [round(float(x), 3) for x in med])
    string = min(old.data.polygons, key=lambda p: (p.center - Vector((STRING_XY.x, STRING_XY.y, 1.0))).length)
    string_uv = sum((uv[i].uv for i in string.loop_indices), Vector((0, 0))) / len(string.loop_indices)

    t = Vector((0, 0, 1))
    n = N
    w = t.cross(n)

    def centre(s):
        u = max(0.0, (abs(s) - RISER) / (1 - RISER))
        bend = 1.08 * u ** 1.5 - 0.38 * smooth(0.72, 1.0, u)   # the limb bends back, the tip flicks forward again
        return GRIP + t * (s * HALF) - n * (DEPTH * bend)

    def radius(s):
        a = abs(s)
        if a <= RISER:
            return R_GRIP
        u = (a - RISER) / (1 - RISER)
        return R_LIMB + (R_TIP - R_LIMB) * u

    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    SEG, RING = 72, 12
    rings = []
    for k in range(SEG + 1):
        s = -1 + 2 * k / SEG
        c = centre(s)
        tan = (centre(min(1, s + 0.01)) - centre(max(-1, s - 0.01))).normalized()
        nn = w.cross(tan).normalized()
        r = radius(s)
        ring = []
        for j in range(RING):
            a = 2 * math.pi * j / RING
            # a limb is wider than it is thick (flat across the bow), the grip round
            flat = 1.0 if abs(s) <= RISER else 0.75
            ring.append(bm.verts.new(c + nn * (math.cos(a) * r * flat) + w * (math.sin(a) * r)))
        rings.append(ring)
    faces = []
    for k in range(SEG):
        for j in range(RING):
            a, b = rings[k][j], rings[k][(j + 1) % RING]
            c, d = rings[k + 1][(j + 1) % RING], rings[k + 1][j]
            faces.append(bm.faces.new((a, b, c, d)))
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        faces.append(bm.faces.new(list(reversed(ring)) if flip else ring))
    for f in faces:
        for l in f.loops:
            l[uvl].uv = wood_uv
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("Bow")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(old.data.materials[0])
    # the string, tip to tip on the string side: its own part, so ArcherLife can hide it and draw it back to the hand
    top, bot = centre(0.985), centre(-0.985)
    sme = rod("String", bot, top, R_STRING, string_uv, old.data.materials[0])
    s_rgb = colour(string)[1]
    print("STRING_RGB", [round(float(x) * 255) for x in s_rgb])
    return me, sme, top, bot, s_rgb


def rod(name, a, b, r, uv, mat, sides=6):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    ax = (b - a).normalized()
    u = ax.orthogonal().normalized()
    v = ax.cross(u)
    rings = [[bm.verts.new(c + u * (math.cos(2 * math.pi * j / sides) * r) + v * (math.sin(2 * math.pi * j / sides) * r))
              for j in range(sides)] for c in (a, b)]
    fs = [bm.faces.new((rings[0][j], rings[0][(j + 1) % sides], rings[1][(j + 1) % sides], rings[1][j]))
          for j in range(sides)]
    fs.append(bm.faces.new(list(reversed(rings[0]))))
    fs.append(bm.faces.new(rings[1]))
    for f in fs:
        for l in f.loops:
            l[uvl].uv = uv
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if mat:
        me.materials.append(mat)
    return me


def marker(name, pos, mat):
    """A tiny closed piece that only marks a point for ArcherLife (ArtService makes it invisible): Grip in the bow
    fist, TipTop/TipBottom where the string ties on (inside the bow's tips), HandR in the string fist."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.015)
    bmesh.ops.translate(bm, verts=bm.verts, vec=pos)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


TIPS = {}


def fist(arm):
    """The bow fist: the closed hand at the bottom of the bow arm (behind the scraps), its middle."""
    vs = [v.co for v in arm.data.vertices if v.co.y > -0.5 and v.co.z < 1.25]
    return sum(vs, Vector()) / len(vs)


def drop_scraps(arm, old_bow):
    """The finger scraps that lay on Tripo's bow (in front of the fist) go with it."""
    from mathutils.kdtree import KDTree
    kd = KDTree(len(old_bow.data.vertices))
    for i, v in enumerate(old_bow.data.vertices):
        kd.insert(v.co, i)
    kd.balance()
    bm = bmesh.new()
    bm.from_mesh(arm.data)
    gone = [f for f in bm.faces if f.calc_center_median().y < -0.5 and kd.find(f.calc_center_median())[2] < 0.1]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(arm.data)
    bm.free()
    print("SCRAPS", len(gone))


def rebuild():
    global GRIP
    parts = load("split.fbx")
    old = parts["Bow"]
    GRIP = fist(parts["ArmL"])
    drop_scraps(parts["ArmL"], old)
    me, sme, top, bot, s_rgb = build_bow(old)
    bpy.data.objects.remove(old)
    bow = bpy.data.objects.new("Bow", me)
    bpy.context.scene.collection.objects.link(bow)
    parts["Bow"] = bow
    string = bpy.data.objects.new("String", sme)
    bpy.context.scene.collection.objects.link(string)
    parts["String"] = string
    TIPS.update(top=top, bot=bot)
    mat = me.materials[0]
    marks = [marker("Grip", GRIP, mat), marker("TipTop", top, mat), marker("TipBottom", bot, mat),
             marker("HandR", hand_of(parts["ArmR"]), mat)]
    lo, hi = box(bow)
    info = {"grip": list(GRIP), "tip_top": list(top), "tip_bottom": list(bot), "hand_r": list(hand_of(parts["ArmR"])),
            "string_rgb": [round(float(x) * 255) for x in s_rgb],
            "bow_box": [list(lo), list(hi)], "bow_tris": len(me.polygons)}
    json.dump(info, open(os.path.join(D, "grip_parts.json"), "w"), indent=1)
    print("BOW", json.dumps(info))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(filepath=os.path.join(D, "grip.fbx"), use_selection=True, path_mode="COPY",
                             embed_textures=False, axis_forward="-Z", axis_up="Y")   # (the project's FBX axes, as art/blender/lib.py)
    for o in marks:
        bpy.data.objects.remove(o)
    return parts, GRIP


def shoulder(o):
    # (from the mesh itself, whatever pose the part is in)
    vs = [v.co for v in o.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    c = (lo + hi) / 2
    return Vector((c.x, c.y, c.z + (hi.z - lo.z) * 0.42))


def ang(rx, ry, rz):
    """Roblox CFrame.Angles(rx, ry, rz) in degrees, here: Roblox X = Blender -X, Y = Blender Z, Z = Blender Y (forward
    is Roblox -Z = Blender -Y)."""
    return Matrix.Rotation(math.radians(-rx), 4, "X") @ Matrix.Rotation(math.radians(ry), 4, "Z") \
        @ Matrix.Rotation(math.radians(rz), 4, "Y")


def about(p, m):
    return Matrix.Translation(p) @ m @ Matrix.Translation(-p)


# ArcherLife's drawn pose (d = 1), Roblox degrees. OLD: what it does now (made for the earlier archer, whose arms hang
# straight down). NEW: found by search_pose() for this archer, whose bow arm already hangs forward a little.
OLD = {"ArmL": (96, 0, -8), "Bow": (-84, 90, 0), "ArmR": (78, -38, 10)}
POSE = dict(OLD)


def pose(parts, drawn, pivot, p=None):
    """The bow turns about `pivot`: the Grip marker for the new bow, the middle of its box for Tripo's (as a Roblox
    MeshPart does). The new bow's string (drawn): ArcherLife hides the String part and draws two strands from the tips
    to the string hand, as here."""
    p = p or POSE
    for o in parts.values():
        o.matrix_world = Matrix.Identity(4)
        o.hide_render = False
    v = bpy.data.objects.get("StringV")
    if v:
        bpy.data.objects.remove(v)
    if not drawn:
        return
    arm = about(shoulder(parts["ArmL"]), ang(*p["ArmL"]))
    parts["ArmL"].matrix_world = arm
    parts["Bow"].matrix_world = arm @ about(pivot, ang(*p["Bow"]))
    parts["ArmR"].matrix_world = about(shoulder(parts["ArmR"]), ang(*p["ArmR"]))
    if "String" in parts:
        parts["String"].hide_render = True
        bw = parts["Bow"].matrix_world
        hand = parts["ArmR"].matrix_world @ hand_of(parts["ArmR"])
        mat = parts["Bow"].data.materials[0]
        uv = parts["String"].data.uv_layers.active.data[0].uv.copy()
        bm = bmesh.new()
        for a, b in ((bw @ TIPS["top"], hand), (hand, bw @ TIPS["bot"])):
            tmp = rod("t", a, b, R_STRING * 1.4, uv, None)
            bm.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
        me = bpy.data.meshes.new("StringV")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mat)
        o = bpy.data.objects.new("StringV", me)
        bpy.context.scene.collection.objects.link(o)


def hand_of(o):
    vs = [v.co for v in o.data.vertices]
    zl, zh = min(v.z for v in vs), max(v.z for v in vs)
    hand = [v for v in vs if v.z < zl + (zh - zl) * 0.18]
    return sum(hand, Vector()) / len(hand)


def inside(pt, o, pad):
    lo, hi = box(o)
    return all(lo[i] - pad < pt[i] < hi[i] + pad for i in range(3))


def search_pose(parts, pivot):
    """1. the bow arm points ahead at shoulder height, turned in by phi, 2. the bow stands upright across the shot with
    its string towards him, 3. the string hand pulls the string back about 0.3 towards his face, not into his chest or
    head. phi is chosen for the best draw."""
    for o in parts.values():
        o.matrix_world = Matrix.Identity(4)
    sl, sr = shoulder(parts["ArmL"]), shoulder(parts["ArmR"])
    reach = (pivot - sl).length
    n0 = N
    t0 = Vector((0, 0, 1))
    hand = hand_of(parts["ArmR"])
    best = None
    for phi in [int(x) for x in os.environ.get("PHIS", "0,12,24").split(",")]:
        f = math.radians(phi)
        want = sl + Vector((-math.sin(f), -math.cos(f), 0)) * reach
        ba = None
        for rx in range(20, 111, 3):
            for ry in range(-60, 61, 3):
                for rz in range(-30, 31, 6):
                    d = (about(sl, ang(rx, ry, rz)) @ pivot - want).length
                    if ba is None or d < ba[0]:
                        ba = (d, (rx, ry, rz))
        arm = about(sl, ang(*ba[1]))
        bb = None
        for bx in range(-180, 180, 6):
            for by in range(-180, 180, 6):
                for bz in (-12, -6, 0, 6, 12):
                    m = (arm @ ang(bx, by, bz)).to_3x3()
                    e = (m @ t0 - Vector((0, 0, 1))).length + (m @ n0 - Vector((-math.sin(f), -math.cos(f), 0))).length
                    if bb is None or e < bb[0]:
                        bb = (e, (bx, by, bz))
        m = arm @ about(pivot, ang(*bb[1]))
        string_mid = m @ ((TIPS["top"] + TIPS["bot"]) / 2)
        target = string_mid + Vector((math.sin(f), math.cos(f), 0)) * 0.3 + Vector((0, 0, 0.06))
        br = None
        for rx in range(30, 131, 3):
            for ry in range(-70, 71, 3):
                for rz in range(-45, 46, 5):
                    h = about(sr, ang(rx, ry, rz)) @ hand
                    pen = (1.0 if inside(h, parts["Body"], 0.06) else 0) + (1.0 if inside(h, parts["Head"], 0.04) else 0)
                    d = (h - target).length + pen
                    if br is None or d < br[0]:
                        br = (d, (rx, ry, rz), h)
        cost = br[0] + 0.004 * phi
        row = {"phi": phi, "ArmL": ba[1], "Bow": bb[1], "ArmR": br[1], "grip_err": round(ba[0], 3),
               "bow_err": round(bb[0], 3), "hand_err": round(br[0], 3), "draw": round((br[2] - string_mid).length, 3),
               "cost": round(cost, 3)}
        print("TRY", json.dumps(row))
        if best is None or cost < best["cost"]:
            best = row
    print("POSE", json.dumps(best))
    POSE.update({"ArmL": best["ArmL"], "Bow": best["Bow"], "ArmR": best["ArmR"]})
    return best


def render(parts, tag, pivot):
    scene = bpy.context.scene
    eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = 720
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.75, 0.75, 1)
    scene.world = world
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(40), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    h = max(box(o)[1].z for o in parts.values())
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 50
    # the bow side is +X: front looks from -Y, side from +X, 3/4 between (the side the run camera sees when he aims)
    views = {"front": Vector((0, -h * 2.4, h * 0.45)), "side": Vector((h * 2.4, 0, h * 0.45)),
             "34": Vector((h * 1.7, -h * 1.7, h * 0.8))}
    target = Vector((0.2, -0.2, h * 0.48))
    for drawn in (False, True):
        pose(parts, drawn, pivot)
        for v, off in views.items():
            cam.location = target + off
            cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(D, "%s_%s_%s.png" % (tag, "drawn" if drawn else "rest", v))
            bpy.ops.render.render(write_still=True)


old = load("split.fbx")
lo, hi = box(old["Bow"])
if not os.environ.get("NO_OLD"): render(old, "split", (lo + hi) / 2)
parts, pivot = rebuild()
if os.environ.get("POSE"):
    POSE.update(json.loads(os.environ["POSE"]))
else:
    json.dump(search_pose(parts, pivot), open(os.path.join(D, "grip_pose.json"), "w"), indent=1)
if not os.environ.get("NO_RENDER"): render(parts, "grip", pivot)
print("DONE")
