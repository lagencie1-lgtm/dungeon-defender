"""The Ballista at its three levels, built with the tower kit to match art/ref3d/tower_ballista_l1..l3.png.
Part list from the pictures:
  level 1  stone ring footing; a wooden trestle (two A-frame legs with cross timbers and brass bolts); a turntable hub;
           the weapon: a thick stock, a curved wooden bow with rope wrappings and its string, a big bolt with an iron
           head and red fletching
  level 2  as level 1, heavier: iron-shod leg feet, iron bow arms with brass caps, a brass crank wheel on the side
  level 3  a round stone bastion with crenellations and three red banners; two level-2 ballistae on top
The weapons are their own part ("Skin_barrel": the game kicks it back on every shot). Front = the bolt's aim.
Run: blender -b -P tower_ballista_detail.py -- out.fbx <1|2|3> [params.json]"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
args = sys.argv[sys.argv.index("--") + 1:]
out, level = args[0], int(args[1])
import sculpt as S  # noqa: E402
import tower_kit as K  # noqa: E402

FRONT = -75
rad = math.radians
IRON = (0.47, 0.42, 0.45)
ROPE = (0.93, 0.86, 0.68)
RED = (0.78, 0.16, 0.16)
CRIMSON = (0.7, 0.14, 0.17)
# round 4: the weapon's own colours, measured off the paintings' weapons (the stock's dark warm wood about 120, 62, 30;
# its darker rail and bolt; the iron arms of levels 2 and 3 a warm grey): the repaint leaves the weapon alone
# (weapon gate, round 4: the rendered weapon came out 7-12 L* darker and a little more saturated (b* 32 against 25)
# than the painting's weapon: lighter and a touch greyer)
WEAPON_WOOD = (0.58, 0.38, 0.27)
WEAPON_DARK = (0.42, 0.27, 0.19)
# (round 5 weapon gate: level 1's wooden bow is a warm mid brown in the painting, the weapon came out greyer and
# darker (Lab 34.5 15 21 against 38.8 24 28) with dark-wood arms)
BOW_WOOD = (0.66, 0.34, 0.16)
# (2026-11-27, round 2 of the phone-read order: the weapon is what makes the Ballista; it is 1.3 times bigger and
# raised, the wooden limbs a lighter warm wood with dark tips, the string a pale cream line, the bolt's iron tip larger)
BOW_WOOD_LIGHT = (0.86, 0.58, 0.32)
TIP_DARK = (0.22, 0.14, 0.1)
STRING_CREAM = (1.0, 0.95, 0.82)
STEEL = (0.72, 0.72, 0.76)
WEAPON_UP = 1.3
# (2026-11-30, level 3 weapons as painted: a chunky planked stock, dark steel crescent bows with big gold caps at the
# tips and the centre, a gold yoke under each stock; fewer, bigger parts read better on the phone)
L3W = level == 3 and os.environ.get("HTD_L3_WEAPON", "1") != "0"
STEEL_DARK = (0.4, 0.38, 0.42)
STEEL_EDGE = (0.7, 0.7, 0.74)
LAYOUT = []
BOWLINES = []
# round 2 (2026-11-24): the paintings' wood is a warm mid-dark brown (about 130, 72, 38), not the kit's pale pine
K.WOOD = (0.55, 0.32, 0.17)
K.WOOD_DARK = (0.38, 0.21, 0.11)

DEFAULTS = {
    1: dict(foot_r=2.9, foot_h=0.8, foot_n=10, leg_h=2.2, leg_spread=1.2, bow_w=4.4, stock=4.6, aim=40, pitch=14, bend=1.0, thick=1.3, roll=65),
    2: dict(foot_r=3.0, foot_h=0.8, foot_n=10, leg_h=2.4, leg_spread=1.3, bow_w=4.8, stock=5.0, aim=40, pitch=14, bend=1.0, thick=1.3, roll=65),
    # level 3: a wide squat crenellated bastion, two big ballistae side by side on it (coordinator 2026-11-24)
    3: dict(foot_r=4.4, foot_h=0.8, foot_n=12, wall_r=3.6, wall_h=2.5, bow_w=4.0, stock=4.2, aim=40, pitch=10, gap=1.9, bend=1.0, thick=1.2, roll=65),
}
P = dict(DEFAULTS[level])
saved = os.path.join(HERE, "params", f"tower_ballista_l{level}.json")
src = args[2] if len(args) > 2 and os.path.exists(args[2]) else saved
if os.path.exists(src):
    P.update(json.load(open(src)))
# round 4 (coordinator 2026-11-24, from the paintings): the weapon is the biggest thing, the stock about 1.3 times the
# trestle's height, tilted up about 15 degrees (level 3's sit nearly level on their cradles)
if level in (1, 2):
    P["stock"] = round(1.3 * (P["leg_h"] + 0.75), 3)
    P["pitch"] = float(os.environ.get("HTD_PITCH", P.get("pitch_fixed", 15)))   # (HTD_PITCH: the pitch sweep in tools/bal_cover.sh)
if os.environ.get("HTD_PARAMS_ONLY"):
    print("PARAMS " + json.dumps(P), flush=True)
    os._exit(0)
S.start()
K.SIZES["barrel"] = 512
K.GOLD_SMOOTH = True   # (the gold-trim rule, coordinator 2026-11-25)
A = rad(FRONT + P["aim"])
FWD = Vector((math.cos(A), math.sin(A), 0))
SIDE = Vector((-math.sin(A), math.cos(A), 0))


def place_all(objs, m):
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def l3_bow_strip(name, points, span, laminate=False):
    """(2026-11-29, idea from Astra, gpt-6-astra: one joined chamfered strip per limb, so the bow's edge is a clean
    sweep, not the scalloped edge of overlapping blocks.) Sizes per the coordinator: about twice the old iron
    cross-section, 1.19 x 0.84 studs at the middle tapering to 0.54 x 0.38 at the ends (at least 4 px at 720p)"""
    verts, faces = [], []
    section = ((-0.8, -1), (0.8, -1), (1, -0.8), (1, 0.8),
               (0.8, 1), (-0.8, 1), (-1, 0.8), (-1, -0.8))
    for i, p in enumerate(points):
        tangent = (points[min(i + 1, len(points) - 1)] - points[max(0, i - 1)]).normalized()
        normal = Vector((-tangent.y, tangent.x, 0))
        taper = max(0.0, 1.0 - abs(p.x) / (span / 2))
        width, height = 0.54 + 0.65 * taper, 0.38 + 0.46 * taper
        offset = 0.0
        if laminate:
            offset, width, height = height / 2 + 0.012, width * 0.5, 0.035
        for u, v in section:
            verts.append(tuple(p + normal * (u * width / 2) + Vector((0, 0, offset + v * height / 2))))
    faces.append(tuple(reversed(range(8))))
    for i in range(len(points) - 1):
        for j in range(8):
            faces.append((i * 8 + j, i * 8 + (j + 1) % 8,
                          (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j))
    faces.append(tuple((len(points) - 1) * 8 + j for j in range(8)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = K._link(name, mesh, (STEEL_EDGE if laminate else STEEL_DARK) if L3W else (BOW_WOOD if laminate else BOW_WOOD_LIGHT), tile=0.8)
    if not laminate and not L3W:
        # Dark tips use material slots on the same continuous shell.
        tip_mat = K.paint.material("_flat", TIP_DARK, 0.8)
        obj.data.materials.append(tip_mat)
        for face in mesh.polygons:
            if face.center.x < -span * 0.46 or face.center.x > span * 0.46:
                face.material_index = len(obj.data.materials) - 1
    return obj


def weapon(name, base, iron=False, scale=1.0, atlas="barrel", yaw_off=0.0, half_arc=100):
    """stock, bow, string and bolt, built at the origin pointing along +Y, then turned to the aim and tilted up.
    Round 2 (coordinator 2026-11-24, "a real bow with two arms, a string and a bolt on every level"): the bow is a big
    C at the FRONT of the stock (its middle ahead of the stock's nose, both arms sweeping back to the stock's middle),
    as thick as the paintings draw it; the string runs from both tips back to the notch at the stock's rear; the bolt
    lies on top, iron head out front, red fletching at the back"""
    before = set(bpy.context.scene.objects)
    LAMINATED = iron and level >= 3   # (2026-11-29: tried on level 2 too, its bow read as a grey hoop: both judges picked it but the bow rated 6.0 -> 4.7, reverted)
    scale *= WEAPON_UP if level < 3 else 1.0   # (level 3's pair at 1.2 lost the blind judge, 5 against 6: it keeps its size)
    st = P["stock"] * scale
    span = st * 0.9   # (round 4: the bow spans about 0.9 of the stock)
    # round 5 (coordinator 2026-11-24): the stock is a long slender beam (width about 0.12 of its length) with a groove
    # on top and the bolt lying in it, gold bands, a trigger block at the rear; small red fletching on the bolt's tail
    sw, sh = (0.2 * st, 0.15 * st) if L3W else (0.12 * st, 0.11 * st)
    ztop = sh / 2 + 0.04 * st          # top of the groove's rails
    with K.atlas(atlas):   # (2026-11-27: level 3's second weapon is its own part, "Skin_barrel2", so each one turns to its target)
        K.block(name + "Stock", (0, 0, 0), (sw, st, sh), WEAPON_WOOD, key=None, tile=1.2, bevel=0.04 * st)
        for e in ((-1, 1) if not L3W else ()):   # the groove: two rails along the top
            K.block(name + f"Rail{e}", (e * sw * 0.36, st * 0.02, sh / 2 + 0.02 * st), (sw * 0.28, st * 0.92, 0.05 * st), WEAPON_DARK, key=None, tile=1.0, bevel=0.01 * st)
        if L3W:   # one dark groove down the stock's top, the bolt lies in it
            K.block(name + "Groove", (0, st * 0.02, sh / 2 + 0.005 * st), (sw * 0.34, st * 0.92, 0.03 * st), WEAPON_DARK, key=None, tile=1.0, bevel=0.004 * st)
        for k in ((-0.3, 0.12, 0.42) if not L3W else (-0.28, 0.3)):   # gold bands round the stock
            K.block(name + f"Band{k}", (0, st * k, 0.01 * st), (sw * 1.18, 0.05 * st, sh * 1.22), K.BRASS, key=None, tile=0.6, bevel=0.01 * st)
        K.block(name + "Trigger", (0, -st * 0.45, -0.02 * st), (sw * 1.3, 0.12 * st, sh * 1.45), WEAPON_DARK, key=None, tile=0.8, bevel=0.02 * st)
        K.block(name + "TriggerPlate", (0, -st * 0.45, sh * 0.55), (sw * 1.34, 0.06 * st, 0.03 * st), K.BRASS, key=None, tile=0.6, bevel=0.005 * st)
        # round 5: the bow lies FLAT (the layout gate stays) but deeply curved, as painted: each arm leaves the stock's
        # nose sideways and sweeps back in a strong arc, the whole bow close to a half circle seen from above (arc
        # depth from the nose to the tips at least 0.4 of the span); arms thick at the centre (about 0.12 of the
        # span), tapering to the tips; the string from tip to tip, drawn back to the notch
        nose = st * 0.5
        # (a C a little past a half circle, +-100 degrees, like the paintings' bows: a flat arc cut at +-80 degrees reads
        # as an arc (sagitta >= 0.3 chord) from only 10 of 16 directions at 32 degrees, even drawn as a thin line)
        R = span / (2 * math.sin(rad(half_arc)))
        pts = []
        for k in range(17):
            th_ = rad(-half_arc + 2 * half_arc * k / 16)
            pts.append(Vector((R * math.sin(th_), nose - R * (1 - math.cos(th_)), ztop)))
        depth = nose - pts[0].y
        for i in range(len(pts) - 1):
            p0, p1 = pts[i], pts[i + 1]
            d = p1 - p0
            mid = (p0 + p1) / 2
            taper = 1.0 - 0.55 * abs(mid.x) / (span / 2)
            yaw = math.atan2(d.y, d.x)
            w_ = 0.18 * span * taper   # (round 5b: 1.5 times thicker, so the arc reads at phone size)
            if LAMINATED:
                continue   # level 3 uses one joined strip below
            elif iron:   # flat, tapered iron
                K.block(name + f"Arm{i}", tuple(mid), (d.length * 1.1, w_, w_ * 0.6), IRON, (0, 0, yaw), key=None, tile=0.8, bevel=0.02 * span)
            else:      # squared timber
                K.block(name + f"Arm{i}", tuple(mid), (d.length * 1.1, w_, w_ * 0.9), BOW_WOOD_LIGHT, (0, 0, yaw), key=None, tile=0.8, bevel=0.02 * span)
        if LAMINATED:
            # Conservative phone estimate, including 45-degree foreshortening.
            assert 0.38 * math.cos(rad(45)) * 26 >= 4, "L3 limb below 4px target"   # (1 stud ~ 26 px at 720p)
            l3_bow_strip(name + "Bow", pts, span)
            l3_bow_strip(name + "Lamination", pts[2:-2], span, laminate=True)
        if L3W:   # the gold block holding the bow at the stock's nose, as painted: big, with a dark pin
            K.block(name + "BowBlock", (0, nose, ztop), (0.3 * span, 0.2 * span, 0.22 * span), K.BRASS, key=None, bevel=0.03 * span)
        else:
            K.block(name + "BowBlock", (0, nose, ztop), (0.2 * span, 0.12 * span, 0.13 * span), K.BRASS if iron else WEAPON_DARK, key=None, bevel=0.02 * span)
        notch = (0, -st * 0.38, ztop + 0.01 * st)
        tips = (pts[0], pts[-1])
        if LAMINATED and not L3W:   # recurve: each tip flicks forward again in three short dark segments; the string hooks on the flick
            tips = []
            for e, (a_, b_) in ((-1, (pts[1], pts[0])), (1, (pts[-2], pts[-1]))):
                d0 = (b_ - a_).normalized()
                q = b_.copy()
                seg = (b_ - a_).length * 0.8
                for j in range(3):
                    dj = Matrix.Rotation(rad(28 * (j + 1)) * (-1 if e < 0 else 1), 3, "Z") @ d0
                    q2 = q + dj * seg
                    K.block(name + f"Curl{e}{j}", tuple((q + q2) / 2), (seg * 1.04, 0.54, 0.38), TIP_DARK, (0, 0, math.atan2(dj.y, dj.x)), key=None, tile=0.8, bevel=0.025)
                    q = q2
                tips.append(q)
        for tip in tips:
            if L3W:   # big gold caps on the tips (the painting's square gold blocks), the cream cord from them
                K.block(name + f"Cap{tip.x:.1f}", tuple(tip), (0.75, 0.75, 0.7), K.BRASS, key=None, tile=0.6, bevel=0.08)
                K.limb(name + f"String{tip.x:.1f}", tuple(tip), notch, 0.17, 0.17, STRING_CREAM, verts=8, end=False)
                continue
            if LAMINATED:   # iron tip caps; a pale cream cord three times the old one (coordinator; Astra wanted 0.16 studs)
                K.block(name + f"Cap{tip.x:.1f}", tuple(tip), (min(0.12 * span, 0.6), min(0.12 * span, 0.6), min(0.11 * span, 0.55)), IRON, key=None, tile=0.6, bevel=0.02 * span)
                K.limb(name + f"String{tip.x:.1f}", tuple(tip), notch, min(0.036 * st, 0.2), min(0.036 * st, 0.2), STRING_CREAM, verts=8, end=False)
                continue
            if iron:
                K.block(name + f"Cap{tip.x:.1f}", tuple(tip), (0.1 * span, 0.1 * span, 0.08 * span), TIP_DARK if level < 3 else K.BRASS, key=None, tile=0.6, bevel=0.015 * span)
            else:
                K.block(name + f"Lash{tip.x:.1f}", tuple(tip), (0.1 * span, 0.1 * span, 0.1 * span), TIP_DARK, key=None, bevel=0.015 * span)
            K.limb(name + f"String{tip.x:.1f}", tuple(tip), notch, (0.02 if level < 3 else 0.012) * st, (0.02 if level < 3 else 0.012) * st, STRING_CREAM if level < 3 else ROPE, verts=8 if level < 3 else 6, end=False)
        # the bolt in the groove, iron head out front, small red fletching at its tail
        zb = sh / 2 + 0.03 * st
        K.limb(name + "Bolt", (0, -st * 0.38, zb), (0, st * 0.6, zb), 0.025 * st, 0.025 * st, WEAPON_DARK, verts=6, end=False)
        K.cone(name + "Head", (0, st * (0.68 if level < 3 else 0.69), zb), (0.11 if L3W else 0.085) * st, 0.2 * st, STEEL, rot=(rad(-90), 0, 0), verts=4)
        for s_ in (-1, 1):
            K.block(name + f"Fletch{s_}", (s_ * 0.03 * st, -st * 0.3, zb + 0.035 * st), (0.012 * st, 0.13 * st, 0.07 * st), RED, (0, s_ * rad(32), 0), key=None, bevel=0.0)
    # the layout gate (docs/tower-pipeline.md "pose against the object's layout"): the bow's tips level with each
    # other and with the stock's top (within 15 degrees of its plane), mirror images left and right
    lt, rt = pts[0], pts[-1]
    plane = math.degrees(math.atan2(abs(lt.z - rt.z), abs(lt.x - rt.x)))
    sym = abs(lt.x + rt.x) + abs(lt.y - rt.y) + abs(lt.z - rt.z)
    LAYOUT.append({"weapon": name, "bow_plane_deg": round(plane, 1), "asymmetry": round(sym, 3), "span_over_stock": round(span / st, 2),
                   "arc_depth_over_span": round(depth / span, 2)})
    made = [o for o in set(bpy.context.scene.objects) - before]
    m = Matrix.Translation(base) @ Matrix.Rotation(A + rad(yaw_off) - rad(90), 4, "Z") @ Matrix.Rotation(rad(P["pitch"]), 4, "X")
    place_all(made, m)
    BOWLINES.append([list(m @ q) for q in pts])   # (the bow's centre line in the world, for scripts/bow_gate.py)
    return m @ Vector((0, st * (0.78 if level < 3 else 0.79), zb))   # (the bolt's iron head)


def trestle(base_z, h, spread, iron=False, scale=1.0):
    """round 5 (coordinator 2026-11-24, from the painting): two A-frames, one each side of the weapon, each of two square
    legs splayed fore and aft and meeting under the hub, a cross brace across the A low down, gold bolts at the
    joints; a top beam and a low tie join the two A-frames; a turntable hub on top"""
    side = spread * 0.75
    for s in (-1, 1):
        c = SIDE * (s * side)
        tops = []
        for f in (-1, 1):
            foot = c + FWD * (f * spread * 1.05)
            top = c + FWD * (f * 0.18 * scale)
            tops.append(top)
            K.limb(f"Leg{s}{f}{base_z:.1f}", (foot.x, foot.y, base_z), (top.x, top.y, base_z + h), 0.42 * scale, 0.38 * scale, K.WOOD, verts=4, end=False)   # (square beams, as painted)
            if iron:
                K.block(f"Shoe{s}{f}{base_z:.1f}", (foot.x, foot.y, base_z + 0.25), (0.6 * scale, 0.6 * scale, 0.5 * scale), IRON, key=None, tile=0.8, bevel=0.06)
        # the cross brace across the A, a third of the way up, with gold bolts at both legs
        t = 0.33
        q = [Vector((c.x, c.y, base_z)) + FWD * (f * spread * 1.05) for f in (-1, 1)]
        q = [qq.lerp(Vector((tp.x, tp.y, base_z + h)), t) for qq, tp in zip(q, tops)]
        mid = (q[0] + q[1]) / 2
        K.block(f"Cross{s}{base_z:.1f}", tuple(mid), ((q[1] - q[0]).length + 0.5 * scale, 0.34 * scale, 0.3 * scale), K.WOOD_DARK,
                (0, 0, A), key="wood_dark", tile=1.0, bevel=0.06)
        for qq in q:
            K.ball(f"Bolt{s}{qq.x:.1f}{base_z:.1f}", tuple(qq + SIDE * (s * 0.24 * scale)), 0.13 * scale, K.BRASS, seg=8)
        K.ball(f"TopBolt{s}{base_z:.1f}", tuple(c + SIDE * (s * 0.24 * scale) + Vector((0, 0, base_z + h * 0.88))), 0.14 * scale, K.BRASS, seg=8)
    # top beam and low tie between the two A-frames
    K.block(f"TopBeam{base_z:.1f}", (0, 0, base_z + h - 0.15 * scale), (0.4 * scale, side * 2 + 0.5 * scale, 0.32 * scale), K.WOOD_DARK,
            (0, 0, A), key="wood_dark", tile=1.0, bevel=0.06)
    K.block(f"Tie{base_z:.1f}", (0, 0, base_z + h * 0.2), (0.3 * scale, side * 2, 0.26 * scale), K.WOOD_DARK,
            (0, 0, A), key="wood_dark", tile=1.0, bevel=0.05)
    K.lathe(f"Hub{base_z:.1f}", [(0.9 * scale, base_z + h - 0.1), (0.95 * scale, base_z + h + 0.2), (0.6 * scale, base_z + h + 0.35)], K.WOOD_DARK, key="wood_dark", verts=16)
    for s in (-1, 1):
        K.block(f"Cheek{s}{base_z:.1f}", tuple(SIDE * (s * 0.45 * scale) + Vector((0, 0, base_z + h + 0.55 * scale))), (0.25 * scale, 0.7 * scale, 0.75 * scale),
                IRON if iron else K.WOOD_DARK, (0, 0, A + rad(90)), key=None, tile=0.8, bevel=0.08)
    return base_z + h + 0.75 * scale


K.stone_ring("Foot", 0, P["foot_r"], P["foot_h"], P["foot_n"], depth=1.1)
K.lathe("FootCore", [(P["foot_r"] - 0.9, 0), (P["foot_r"] - 0.9, P["foot_h"] - 0.02)], K.MORTAR)
K.grass(P["foot_r"] - 0.05, 22, h=0.75)
fz = P["foot_h"]
muzzles = []
if level in (1, 2):
    if level == 2:   # (coordinator 2026-11-24: level 2 stands on a raised timber platform, so it reads apart from level 1)
        # (round 4: 1.2 tall, not 0.6: at 0.6 levels 1 and 2 were the same height and overlapped 84 % on the phone)
        pw = P.get("plat_w", 3.6)   # (2026-11-26: wider, so level 2 reads apart from level 1 at phone size)
        K.block("Platform", (0, 0, fz + 0.6), (pw, pw, 1.2), K.WOOD, (0, 0, A), key="wood_dark", tile=1.2, bevel=0.1)
        for k in range(4):
            q = FWD * ((pw / 2 - 0.25) * (1 if k % 2 else -1)) + SIDE * ((pw / 2 - 0.25) * (1 if k < 2 else -1))
            K.block(f"PlatformCap{k}", (q.x, q.y, fz + 1.22), (0.5, 0.5, 0.14), K.BRASS, (0, 0, A), key=None, bevel=0.03)
        fz += 1.2
    top = trestle(fz, P["leg_h"], P["leg_spread"], iron=(level == 2))
    # (2026-11-26: level 2's weapon larger than level 1's, so at phone size the weapon is the biggest readable thing)
    muzzles.append(weapon("W", Vector((0, 0, top)), iron=(level == 2), scale=P.get("wscale", 1.0) if level == 2 else 1.0, half_arc=P.get("half_arc", 100)))
    if level == 2:
        # round 5 (coordinator 2026-11-24, as painted): a small gold gear with teeth beside the stock's pivot, about a
        # third of the trestle's height across, on the side the camera sees, with two crank handles on its axle
        # (2026-11-29, coordinator: at half phone size a judge mixed up levels 1 and 2. The painting's level 2 mark is the
        # brass gear with its crank: now 1.5 times larger, thicker, on BOTH sides (the camera sees a tower from any
        # side), with a heavy crank, so level 2 has a round brass shape level 1 never has)
        r = 1.5 * (P["leg_h"] + 0.75) / 4.3
        for side_ in (-1, 1):
            c = side_ * SIDE * (P["leg_spread"] * 0.75 + 0.55) - FWD * 0.15 + Vector((0, 0, top - 0.45))   # (outside the A-frame)
            ax = Matrix.Translation(c) @ Matrix.Rotation(rad(90), 4, Vector((FWD.x, FWD.y, 0)))
            g = K.lathe(f"Gear{side_}", [(0.0, -0.18), (r, -0.18), (r, 0.18), (0.0, 0.18)], K.BRASS, key="brass", verts=24)
            g.matrix_world = ax
            for k in range(10):   # the teeth, fewer and bigger
                a_ = k * math.pi / 5
                d = FWD * math.cos(a_) + Vector((0, 0, math.sin(a_)))
                K.block(f"Tooth{side_}{k}", tuple(c + d * (r + 0.1)), (0.3, 0.36, 0.26), K.BRASS, (0, 0, 0), key="brass", tile=0.5, bevel=0.04)
            K.ball(f"GearHub{side_}", tuple(c + side_ * SIDE * 0.2), r * 0.35, K.BRASS, seg=10)
            K.limb(f"Axle{side_}", tuple(c - side_ * SIDE * 0.5), tuple(c + side_ * SIDE * 0.6), 0.12, 0.12, IRON, verts=8)
            e = c + side_ * SIDE * 0.6
            bar0, bar1 = e + Vector((0, 0, r * 1.05)), e - Vector((0, 0, r * 1.05))
            K.limb(f"CrankBar{side_}", tuple(bar0), tuple(bar1), 0.12, 0.12, IRON, verts=6)
            for q in (bar0, bar1):   # the two handles
                K.limb(f"Handle{side_}{q.z:.1f}", tuple(q), tuple(q + side_ * SIDE * 0.4), 0.1, 0.1, IRON, verts=6)
                K.ball(f"Knob{side_}{q.z:.1f}", tuple(q + side_ * SIDE * 0.48), 0.2, K.BRASS, seg=8)
else:
    # the bastion: cut stone wall, crenellations, a wooden deck, three red banners
    K.stone_wall("Wall", fz, fz + P["wall_h"], P["wall_r"] * 1.18, P["wall_r"], 4, 13, depth=0.5)   # (wide at the foot, as painted)
    top = fz + P["wall_h"]
    K.lathe("Deck", [(P["wall_r"] - 0.3, top - 0.05), (P["wall_r"] - 0.3, top + 0.15)], K.WOOD_DARK, key="wood_dark", verts=24)
    for i in range(8):
        a = rad(FRONT + 22.5 + i * 45)
        K.block(f"Merlon{i}", K.at(a, P["wall_r"] - 0.1, top + 0.45), (1.2, 0.7, 0.95), K.STONE, (0, 0, a + rad(90)), key=None, tile=1.2, bevel=0.14)
    for k, da in enumerate((-40, 0, 40)):
        K.banner(FRONT + da, P["wall_r"] + 0.05, top - 0.05, 1.1 if da else 1.4, 1.8 if da else 2.4, field=CRIMSON, trim=K.BRASS, mark=K.BRASS)
    for s in (-1, 1):
        base = SIDE * (s * P["gap"]) + Vector((0, 0, top + 0.15))
        before = set(bpy.context.scene.objects)
        t2 = trestle(top + 0.15, 1.3, 0.55, iron=True, scale=0.8)   # (round 4: raised so stocks and bows clear the merlons)
        place_all([o for o in set(bpy.context.scene.objects) - before], Matrix.Translation((base.x, base.y, 0)))
        for e in (-1, 1):   # the gold arched cradle each weapon sits in
            if L3W:   # (2026-11-30: the painting's big gold yoke cheeks either side of the stock, with a dark pivot pin)
                q = Vector((base.x, base.y, t2 - 0.25)) + SIDE * (e * 0.62)
                K.block(f"Cradle{s}{e}", tuple(q), (0.36, 1.3, 1.35), K.BRASS, (0, 0, A), key="brass", tile=0.6, bevel=0.14)
                K.ball(f"Pin{s}{e}", tuple(q + SIDE * (e * 0.2) + Vector((0, 0, 0.2))), 0.26, WEAPON_DARK, seg=10)
                continue
            q = Vector((base.x, base.y, t2 - 0.35)) + SIDE * (e * 0.42)
            K.block(f"Cradle{s}{e}", tuple(q), (0.22, 0.9, 1.1), K.BRASS, (0, 0, A), key="brass", tile=0.6, bevel=0.1)
        muzzles.append(weapon(f"W{s}", Vector((base.x, base.y, t2)), iron=True, scale=P.get("wscale", 1.4), atlas="barrel" if s < 0 else "barrel2",
                              # (2026-11-27: at the run camera the two parallel deep bows read as one halo ring:
                              # the weapons splay apart and the bows are shallower, so each reads as a crossbow)
                              yaw_off=P.get("splay", 0.0) * s, half_arc=P.get("half_arc", 100)))

for g in LAYOUT:
    ok = (g["bow_plane_deg"] <= 15 and g["asymmetry"] < 0.02 and 0.8 <= g["span_over_stock"] <= 1.0
          and g["arc_depth_over_span"] >= 0.4)   # (round 5: a deep arc, close to a half circle)
    print("LAYOUT %s %s" % ("ok" if ok else "FAIL", g))
    if not ok:
        raise SystemExit("ballista layout gate failed: %s" % g)
json.dump(BOWLINES, open(os.path.abspath(out)[:-4] + "_bow.json", "w"))
for m in muzzles:
    print("MUZZLE Vector3.new(%.2f, %.2f, %.2f)" % (-m.x, m.z, m.y))
if level != 2:   # (level 2 decluttered lost the blind judge, 5 = 5, before preferred: it keeps its parts)
    K.declutter()   # (2026-11-27, busy-detail round)
if not os.environ.get("HTD_FAST"):
    K.cull_hidden()
K.finish_check()
if os.environ.get("HTD_FAST"):
    import lib
    lib.export_fbx(os.path.abspath(out))
    print("EXPORTED", out)
else:
    K.bake_atlases(f"tower_ballista_l{level}", out, budget=9000)
