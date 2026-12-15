"""Blender: a preview, before any upload, of each set's armour on a blocky R15 body (2 x 1.6 x 1 torso, 1-stud limbs),
fitted with the game's numbers (HeroService): the old one-piece armour (shoulders over 3/4 of the arms) next to the
split armour (art/tripo/armour_split.py: the chest piece over the torso only, ARMOUR_TORSO 1.06; each shoulder pad on
its upper arm, PAD_WIDTH 1.3, PAD_DEPTH 1.2, PAD_DROP 0.7, PAD_LIFT 0.1; the bracers replacing the forearms).
Per set: before (3/4 front), after (3/4 front), after from behind, after with the right arm raised forward (an attack:
the pad and the bracer go with the arm). Writes reviews/gear_fit/pads_preview.png.
Run: blender -b -P art/tripo/pad_preview.py -- <centres_full.luau> <centres_split.luau>, then
python art/tripo/pad_preview.py sheet (Blender's Python has no PIL)
(the ArmorCentres measured on the whole armours and on the chest pieces, art/tripo/armor_centre.py)
"""
import math
import os
import re
import sys


HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "reviews", "gear_fit", "pads_preview.png")
TMP = os.path.join(ROOT, "reviews", "gear_fit", "_frames", "pads")
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SETS = [("Brambleguard", "tunic"), ("Cinderforge", "chestplate"), ("Hearthwatch", "mail"), ("Lanternwood", "tunic"),
        ("Moonstone", "mail"), ("Riftkeeper", "chestplate"), ("Rimewarden", "mail"), ("Suncrest", "chestplate")]
if args == [] and sys.argv[1:] == ["sheet"]:
    from PIL import Image, ImageDraw
    T = 380
    sheet = Image.new("RGB", (T * 4, (T + 26) * len(SETS) + 30), (30, 30, 34))
    d = ImageDraw.Draw(sheet)
    for j, lab in enumerate(("before: one piece", "after: pads on the arms", "after, from behind", "after, arm raised (attack)")):
        d.text((j * T + 8, 8), lab, fill=(255, 230, 150))
    for i, (s, _) in enumerate(SETS):
        for j, view in enumerate(("before", "after", "back", "attack")):
            p = os.path.join(TMP, "%s_%s.png" % (s, view))
            sheet.paste(Image.open(p).convert("RGB"), (j * T, 30 + i * (T + 26) + 26))
        d.text((8, 30 + i * (T + 26) + 6), s, fill=(240, 240, 240))
    sheet.save(OUT)
    print("WROTE", OUT)
    sys.exit(0)
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402


def centres(path):
    out = {}
    for m in re.finditer(r"(gear_\w+) = \{ centre = Vector3.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), bottom = ([-\d.]+),"
                         r" w = ([-\d.]+), d = ([-\d.]+), waist = ([-\d.]+)", open(path).read()):
        out[m.group(1)] = {"cy": float(m.group(3)), "bottom": float(m.group(5)), "waist": float(m.group(8))}
    return out


FULL, SPLIT = centres(args[0]), centres(args[1])
SETS = [("Brambleguard", "tunic"), ("Cinderforge", "chestplate"), ("Hearthwatch", "mail"), ("Lanternwood", "tunic"),
        ("Moonstone", "mail"), ("Riftkeeper", "chestplate"), ("Rimewarden", "mail"), ("Suncrest", "chestplate")]
BRACER_OUTER_OF = {"Rimewarden": 0.93, "Moonstone": 0.93, "Riftkeeper": 0.93}
BRACER_FLIP = {"Riftkeeper"}
REACH_OF = {"Lanternwood": 0.65}

# the body: Blender z up, -y front, the hero's left arm on +x (Roblox x = -Blender x)
PARTS = {"Head": ((0, 0, 5.2), (1.2, 1.2, 1.2)), "UpperTorso": ((0, 0, 3.8), (2, 1, 1.6)),
         "LowerTorso": ((0, 0, 2.8), (2, 1, 0.4)), "LeftUpperLeg": ((0.5, 0, 2.0), (1, 1, 1.2)),
         "RightUpperLeg": ((-0.5, 0, 2.0), (1, 1, 1.2)), "LeftLowerLeg": ((0.5, 0, 0.85), (1, 1, 1.1)),
         "RightLowerLeg": ((-0.5, 0, 0.85), (1, 1, 1.1)), "LeftFoot": ((0.5, 0, 0.15), (1, 1, 0.3)),
         "RightFoot": ((-0.5, 0, 0.15), (1, 1, 0.3)), "LeftUpperArm": ((1.5, 0, 4.015), (1, 1, 1.17)),
         "RightUpperArm": ((-1.5, 0, 4.015), (1, 1, 1.17)), "LeftLowerArm": ((1.5, 0, 2.905), (1, 1, 1.05)),
         "RightLowerArm": ((-1.5, 0, 2.905), (1, 1, 1.05)), "LeftHand": ((1.5, 0, 2.23), (1, 1, 0.3)),
         "RightHand": ((-1.5, 0, 2.23), (1, 1, 0.3))}
COLOURS = {"Head": (0.95, 0.8, 0.25), "LeftHand": (0.95, 0.8, 0.25), "RightHand": (0.95, 0.8, 0.25),
           "UpperTorso": (0.15, 0.3, 0.55), "LowerTorso": (0.12, 0.2, 0.15)}


def mat(name, colour=None, image=None, glow=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Roughness"].default_value = 0.85
    if image:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(image, check_existing=True)
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    else:
        c = (*colour, 1)
        b.inputs["Base Color"].default_value = c
        if glow:
            b.inputs["Emission Color"].default_value = c
            b.inputs["Emission Strength"].default_value = 1.0
    return m


def body():
    out = {}
    bpy.ops.object.select_all(action="DESELECT")
    for n, (p, s) in PARTS.items():
        bpy.ops.mesh.primitive_cube_add(size=1, location=p)
        o = bpy.context.active_object
        o.name = n
        o.scale = s
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        o.data.materials.append(mat(n, COLOURS.get(n, (0.2, 0.2, 0.22))))
        out[n] = o
    return out


def load(path, paint):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    obs = [o for o in bpy.context.scene.objects if o not in before and o.type == "MESH"]
    # (world space into the mesh data, parents gone: the fitting below moves the mesh data)
    for o in obs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(mw)
    for o in [o for o in bpy.context.scene.objects if o not in before and o.type != "MESH"]:
        bpy.data.objects.remove(o)
    for o in obs:
        o.data.materials.clear()
        glow = o.name.startswith("c_")
        o.data.materials.append(mat("g", (1, 1, 1), None, True) if glow else mat("p", image=paint))
    return obs


def bounds(obs):
    vs = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return lo, hi


def transform(obs, m):
    for o in obs:
        o.data.transform(m)
        o.data.update()


def fit_box(obs, lo_t, hi_t):
    """scales and moves the pieces so their box is lo_t..hi_t (each axis on its own: the game's stretch)"""
    lo, hi = bounds(obs)
    s = [(hi_t[i] - lo_t[i]) / (hi[i] - lo[i]) for i in range(3)]
    m = Matrix.Translation(lo_t) @ Matrix.Diagonal((*s, 1)) @ Matrix.Translation(-lo)
    transform(obs, m)


def armour(s, kind, split):
    g = os.path.join(HERE, "sets", s, kind, "game")
    obs = load(os.path.join(g, "final.fbx" if split else "final_full.fbx"), os.path.join(g, "tripo_paint_1024.png"))
    c = (SPLIT if split else FULL)["gear_%s_%s" % (kind, s.lower())]
    lo, hi = bounds(obs)
    size = hi - lo
    # vertical: its shoulder ceiling 0.03 spans over the torso top (4.6), its bottom ARMOUR_DROP 1.04 spans under
    span = 2.0
    k = span * 1.04 / ((c["cy"] - c["bottom"]) * size.z)
    hz = size.z * k
    top = 4.6 + 0.03 * span + (0.5 - c["cy"]) * hz
    # across: the torso only (split) or over 3/4 of the arms; at least half the hips at its waist
    reach = 2 * 1.06 if split else 2 + 0.75 * REACH_OF.get(s, 0.75) / 0.75 * 1
    wx = size.x * k
    kx = min(max(reach / wx, 0.5 * 2 / (c["waist"] * wx)), 1.6)
    kx = max(kx, 0.75)
    w = wx * kx
    d = max(size.y * k, 1 * 1.08)
    fit_box(obs, Vector((-w / 2, -d / 2, top - hz)), Vector((w / 2, d / 2, top)))
    return obs


PADS = {}


def pad(s, side, arm):
    """the game's fit (HeroService, PadCentres): its inside 1.04 of the arm, at most 1.6 of the arm outside, at most
    0.9 of the arm tall, its inner ceiling 0.02 of the arm over the arm's top, its inside's middle over the arm's"""
    if not PADS:
        for m in re.finditer(r"(gear_pad\w+) = \{ centre = Vector3.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), w = ([-\d.]+), d = ([-\d.]+)",
                             open(os.path.join(ROOT, "src", "shared", "PadCentres.luau")).read()):
            PADS[m.group(1)] = [float(m.group(i)) for i in range(2, 7)]
    cx, cy, cz, w, d = PADS["gear_pad%s_%s" % (side, s.lower())]
    g = os.path.join(HERE, "sets", s, "pad" + side, "game")
    a = os.path.join(HERE, "sets", s, [k for k in ("chestplate", "mail", "tunic") if os.path.isdir(os.path.join(HERE, "sets", s, k))][0], "game")
    obs = load(os.path.join(g, os.environ.get("PAD_FILE", "final.fbx")), os.path.join(a, "tripo_paint_1024.png"))
    lo, hi = bounds(obs)
    size = hi - lo
    A = Vector((1, 1, 1.17))   # (the arm: Blender x, y, z)
    most, room = 3.0, 1.0   # (HeroService PAD_MAX, PAD_ROOM, pad cycle 7: the wrapped pads, their arm box 1:1)
    k = min(max(A.x * room / (w * size.x), 0.2), A.x * most / size.x)
    sx, sy, sz = size.x * k, size.y * k, size.z * k
    ky = min(min(max(A.z * 0.5 / sz, 1), 1.5), A.z * 0.9 / sz)   # (PAD_COVER 0.5, PAD_DROP 0.9)
    kz = min(max(A.y * room / (d * sy), 0.6), A.y * most / sy)
    sy, sz = sy * kz, sz * ky
    # where its inside's middle and ceiling go: over the arm's middle, on the arm's top
    p = arm.location
    ix = lo.x + (0.5 - cx) * size.x   # (Roblox x = -Blender x)
    iy = lo.y + (0.5 + cz) * size.y
    fx = (ix - lo.x) / size.x
    fy = (iy - lo.y) / size.y
    fz = 0.5 + cy
    top = p.z + A.z / 2   # (PAD_LIFT 0)
    x0 = p.x - fx * sx
    y0 = p.y - fy * sy
    z0 = top - fz * sz
    fit_box(obs, Vector((x0, y0, z0)), Vector((x0 + sx, y0 + sy, z0 + sz)))
    return obs


def bracer(s, arm):
    g = os.path.join(HERE, "sets", s, "bracer", "game")
    obs = load(os.path.join(g, "final.fbx"), os.path.join(g, "final_paint.png"))
    if s in BRACER_FLIP:
        transform(obs, Matrix.Rotation(math.pi, 4, "Y"))
    o = BRACER_OUTER_OF.get(s, 1.0)
    p = arm.location
    fit_box(obs, Vector((p.x - o / 2, -o / 2, p.z - 1.05 / 2)), Vector((p.x + o / 2, o / 2, p.z + 1.05 / 2)))
    arm.hide_render = True
    return obs


def render(path, az, el=18, centre=None, scale=6.6):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.device = "CPU"
    scene.view_settings.view_transform = "Standard"
    if not scene.world:
        w = bpy.data.worlds.new("w")
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.62, 0.75, 1)
        w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
        scene.world = w
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 3.2
        sun.rotation_euler = (math.radians(40), 0, math.radians(-20))
        scene.collection.objects.link(sun)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.data.type = "ORTHO"
    cam = scene.camera
    cam.data.ortho_scale = scale
    c = centre or Vector((0, 0, 3.1))
    a, e = math.radians(az), math.radians(el)
    cam.location = c + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * 20
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x = scene.render.resolution_y = 380
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def raise_arm(parts, gear):
    """the right arm (Blender -x) straight forward, turned at the shoulder; its pad and bracer with it"""
    pivot = Vector((-1.5, 0, 4.6))
    m = Matrix.Translation(pivot) @ Matrix.Rotation(-math.pi / 2, 4, "X") @ Matrix.Translation(-pivot)
    for n in ("RightUpperArm", "RightLowerArm", "RightHand"):
        parts[n].matrix_world = m @ parts[n].matrix_world
    transform(gear, m)


os.makedirs(TMP, exist_ok=True)
if os.environ.get("PAD_CLOSE"):
    # (pad cycle 7: the right shoulder up close, from the front and from the front-right, for the pad files named in
    # PAD_FILE; files <set>_<tag>_<view>.png)
    for s, kind in SETS:
        for view, az in (("front", -90), ("angle", -125)):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            parts = body()
            armour(s, kind, True)
            pad(s, "r", parts["RightUpperArm"])
            bracer(s, parts["RightLowerArm"])
            for n in ("UpperTorso", "LowerTorso"):
                parts[n].hide_render = True
            p = os.path.join(TMP, "%s_%s_%s.png" % (s, os.environ["PAD_CLOSE"], view))
            render(p, az, 8, centre=Vector((-1.3, 0, 4.0)), scale=2.4)
            print("SHOT", s, view, flush=True)
    sys.exit(0)
shots = []
for s, kind in SETS:
    for view in ("before", "after", "back", "attack"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        parts = body()
        if view == "before":
            armour(s, kind, False)
            for side in ("Left", "Right"):
                bracer(s, parts[side + "LowerArm"])
        else:
            armour(s, kind, True)
            right = pad(s, "r", parts["RightUpperArm"]) + bracer(s, parts["RightLowerArm"])
            pad(s, "l", parts["LeftUpperArm"])
            bracer(s, parts["LeftLowerArm"])
            if view == "attack":
                raise_arm(parts, right)
        for n in ("UpperTorso", "LowerTorso"):
            parts[n].hide_render = True   # (the armour replaces the torso)
        p = os.path.join(TMP, "%s_%s.png" % (s, view))
        render(p, {"before": -60, "after": -60, "back": 120, "attack": -125}[view])
        shots.append((s, view, p))
        print("SHOT", s, view, flush=True)

print("SHOTS DONE")
