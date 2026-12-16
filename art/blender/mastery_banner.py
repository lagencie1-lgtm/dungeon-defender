"""The tower mastery banners (Config.TowerMastery), built with the tower kit to match art/ref3d/mastery_veteran.png and
art/ref3d/mastery_champion.png. The game plants one on the plinth's corner of every tower that earned the tier.
Part list from the pictures (sizes in studs, measured off the pictures: picture height = 4.2 studs, MarkHeight):
  both      a squared wooden pole with a small iron spike and an iron collar at its foot; a short crossbar near the top,
            crossing in front of the pole and held by a riveted plate; a blue cloth banner hanging from the crossbar
            by three cloth tabs, each tied with a rope loop; a cream (veteran) or gold (champion) star over a chevron
  veteran   a dull brass cap with rivets; the cloth's foot torn into ragged strips, two shot holes, a long tear, a
            patch sewn on with big stitches (the scorch and the dust are paint)
  champion  a polished gold cap with a gold ball on top; gold caps on the crossbar's ends with a gold tassel hanging
            from each; a broad gold trim round the cloth; the cloth's foot cut as a clean swallowtail
The cloth faces -Y (the game's front); the pole stands at the origin, the spike's tip at z = 0, the cloth to +X.
Run: blender -b -P mastery_banner.py -- out.fbx <veteran|champion> [params.json]
HTD_FAST=1: no bake (outline fitting)."""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
import sculpt as S  # noqa: E402
import tower_kit as K  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
out, tier = args[0], args[1]
CHAMP = tier == "champion"
# the summoned units' rarity banners (scripts/unit_banner_art.py): the Champion's clean banner in the rarity's colour,
# silver fittings, the foot cut to one point, a faceted gem emblem (rare: one gem; epic: a big gem between two small)
RARITY = tier in ("rare", "epic")
CLEAN = CHAMP or RARITY
NAME = f"unit_banner_{tier}" if RARITY else f"mastery_{tier}"
rad = math.radians
rnd = random.Random(11 if CLEAN else 5)

BLUE = (0.2, 0.3, 0.78) if CHAMP else (0.3, 0.38, 0.72)        # (the veteran's blue is faded and dusty)
BLUE_DARK = (0.14, 0.2, 0.55)
EMBLEM = (0.9, 0.6, 0.2) if CHAMP else (0.95, 0.88, 0.72)      # gold or cream
WOOD = (0.62, 0.36, 0.22)
IRON = (0.42, 0.4, 0.42)
ROPE = (0.86, 0.68, 0.45)
DULL = (0.78, 0.6, 0.3)                                        # the veteran's dull dented brass
SILVER = (0.8, 0.82, 0.88)                                     # the rarity banners' polished silver
if tier == "rare":
    BLUE, BLUE_DARK = (0.22, 0.66, 0.95), (0.12, 0.42, 0.72)   # Items.Rarities Rare (70, 150, 255), brighter
    FACETS = ((0.97, 0.98, 1.0), (0.82, 0.86, 0.93), (0.62, 0.68, 0.8))
elif tier == "epic":
    BLUE, BLUE_DARK = (0.46, 0.17, 0.66), (0.3, 0.1, 0.46)     # Items.Rarities Epic (180, 90, 255), deeper
    FACETS = ((0.98, 0.95, 1.0), (0.86, 0.76, 0.96), (0.68, 0.55, 0.86))

DEFAULTS = dict(
    pole=0.34, pole_top=3.72, spike=0.3, collar_h=0.24, collar_w=0.4,
    cap_h=0.46, cap_w=0.46,
    bar_z=3.52, bar_h=0.22, bar_d=0.2, bar_left=0.3, bar_right=2.42,
    cloth_x0=0.36, cloth_x1=2.26, cloth_top=3.38, cloth_bottom=0.95, sag=0.07,
    star_z=2.62, star_r=0.44, chev_z=2.02, chev_w=0.98, chev_t=0.17, chev_h=0.36,
    tear_u=0.30, tear_top=1.51,   # (the tear and the patch measured off the picture)
    swallow=0.62,        # champion: how high the swallowtail's notch reaches above the cloth's corners
    ball_r=0.17,
)
P = dict(DEFAULTS)
saved = os.path.join(HERE, "params", f"{NAME}.json")
src = args[2] if len(args) > 2 and os.path.exists(args[2]) else saved
if os.path.exists(src):
    P.update(json.load(open(src)))
if os.environ.get("HTD_PARAMS_ONLY"):
    print("PARAMS " + json.dumps(P), flush=True)
    os._exit(0)
S.start()
K.GOLD_SMOOTH = CHAMP   # (the gold-trim rule, coordinator 2026-11-25: gold is a smooth flat colour)
GOLD = K.BRASS if CHAMP else (SILVER if RARITY else DULL)
MKEY, IKEY = (None, None) if RARITY else ("brass", "iron")   # (the kit's brass and iron textures ignore the tint: silver is a flat colour)
FRONT_Y = -1.0          # the cloth's face looks to -Y

W = P["cloth_x1"] - P["cloth_x0"]
CY = -P["pole"] / 2 - P["bar_d"] / 2 + 0.02     # the crossbar's (and the cloth's) plane, in front of the pole


def mesh_from(name, bm, color, key=None, tile=1.4, smooth=False):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        mesh.shade_smooth()
    return K._link(name, mesh, color, key, tile)


# --- pole ---------------------------------------------------------------------------------------------------------
def post(name, x0, x1, y0, y1, z0, z1, color, key, rows=8, wobble=0.012, bevel=0.035, tile=1.4):
    """a hand-cut squared timber: a box cut in rows, each row's corners nudged a little (no ruler-straight primitive),
    edges chamfered so they catch the light"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).z) > 0.5], cuts=rows,
                              use_grid_fill=True)
    for v in bm.verts:
        u = v.co.z + 0.5
        jx, jy = rnd.uniform(-wobble, wobble), rnd.uniform(-wobble, wobble)
        v.co.x = (x0 + x1) / 2 + v.co.x * (x1 - x0) + jx
        v.co.y = (y0 + y1) / 2 + v.co.y * (y1 - y0) + jy
        v.co.z = z0 + u * (z1 - z0)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > 1.0], offset=bevel, segments=1,
                    affect="EDGES", profile=0.5)
    return mesh_from(name, bm, color, key, tile)


s = P["pole"] / 2
post("Pole", -s, s, -s, s, P["spike"] + P["collar_h"] * 0.5, P["pole_top"], WOOD, "wood", rows=10)
# the foot: an iron collar and a four-sided spike
FOOT = GOLD if CLEAN else IRON   # (the champion's foot is gold too, as painted)
K.block("Collar", (0, 0, P["spike"] + P["collar_h"] / 2), (P["collar_w"], P["collar_w"], P["collar_h"]), FOOT, key=IKEY,
        tile=0.6, bevel=0.03)
for k, (dx, dy) in enumerate(((0, -1), (-1, 0))):   # rivets on the two faces the camera sees
    K.ball(f"CollarRivet{k}", (dx * (P["collar_w"] / 2 + 0.01), dy * (P["collar_w"] / 2 + 0.01), P["spike"] + P["collar_h"] / 2),
           0.045, FOOT, seg=8)
K.cone("Spike", (0, 0, P["spike"] / 2), P["collar_w"] * 0.42, P["spike"], FOOT, rot=(rad(180), 0, rad(45)), verts=4, key=IKEY,
       tile=0.6)

# the cap
cap_z0 = P["pole_top"] - 0.04
cap_h = P.get("champ_cap", 0.3) if CLEAN else P["cap_h"]   # (2026-11-30, Astra x3: the champion's cap had been cut to a thin washer under the ball; chunky as painted)
K.block("Cap", (0, 0, cap_z0 + cap_h / 2), (P["cap_w"], P["cap_w"], cap_h), GOLD, key=MKEY, tile=0.6, bevel=0.06)
K.block("CapLip", (0, 0, cap_z0 + 0.04), (P["cap_w"] + 0.06, P["cap_w"] + 0.06, 0.08), GOLD, key=MKEY, tile=0.6, bevel=0.03)
for k, (dx, dy) in enumerate(((0, -1), (-1, 0))):
    for j in (-1, 1):
        off = Vector((dy, -dx, 0)) * (j * P["cap_w"] * 0.28)
        K.ball(f"CapRivet{k}{j}", tuple(Vector((dx, dy, 0)) * (P["cap_w"] / 2 + 0.01) + off + Vector((0, 0, cap_z0 + cap_h * 0.55))),
               0.05, GOLD, seg=10)
if CLEAN:
    top = cap_z0 + cap_h
    K.lathe("FinialNeck", [(0.12, top - 0.01), (0.08, top + 0.07), (0.1, top + 0.1)], GOLD, verts=14)
    K.ball("Finial", (0, 0, top + 0.08 + P["ball_r"]), P["ball_r"], GOLD, seg=16)

# --- crossbar -------------------------------------------------------------------------------------------------------
bz = P["bar_z"]
post("Bar", -P["bar_left"], P["bar_right"], CY - P["bar_d"] / 2, CY + P["bar_d"] / 2, bz - P["bar_h"] / 2, bz + P["bar_h"] / 2,
     WOOD, "wood", rows=1, wobble=0.0, bevel=0.03)
# the riveted plate holding the bar to the pole
K.block("BarPlate", (0.02, CY - 0.02, bz), (0.42, P["bar_d"] + 0.08, P["bar_h"] + 0.12), GOLD, key=MKEY, tile=0.6, bevel=0.03)
K.ball("BarRivet", (0.02, CY - P["bar_d"] / 2 - 0.07, bz), 0.065, GOLD, seg=10)
if CLEAN:   # gold caps on the bar's ends, a tassel hanging from each
    for k, x in enumerate((-P["bar_left"], P["bar_right"])):
        K.block(f"BarEnd{k}", (x, CY, bz), (0.14, P["bar_d"] + 0.08, P["bar_h"] + 0.08), GOLD, key=MKEY, tile=0.6, bevel=0.035)
        cord_top, cord_bot = Vector((x, CY, bz - P["bar_h"] / 2 - 0.04)), Vector((x, CY, bz - 0.52))
        K.limb(f"Cord{k}", tuple(cord_top), tuple(cord_bot), 0.025, 0.025, GOLD, verts=6, end=False)
        K.ball(f"Knot{k}", tuple(cord_bot), 0.07, GOLD, seg=12)
        K.lathe(f"Tassel{k}", [(0.05, bz - 0.56), (0.1, bz - 0.68), (0.13, bz - 0.84), (0.12, bz - 0.86), (0.02, bz - 0.87)],
                GOLD, verts=14)
        bpy.data.objects[f"Tassel{k}"].location = (x, CY, 0)


# --- cloth ----------------------------------------------------------------------------------------------------------
NX, NZ = (18, 16) if CLEAN else (24, 16)   # (the torn foot needs the columns; fewer rows keep the bake under budget without decimating the emblem)
TAB_X = [P["cloth_x0"] + W * f for f in (0.16, 0.5, 0.84)]


def cloth_bottom(x):
    """where the cloth ends at x: veteran ragged strips, champion a swallowtail"""
    u = (x - P["cloth_x0"]) / W
    if RARITY:   # one point in the middle, the corners higher (a pennant)
        return P["cloth_bottom"] + P["swallow"] * abs(u - 0.5) * 2
    if CHAMP:
        return P["cloth_bottom"] + P["swallow"] * (1 - abs(u - 0.5) * 2)
    # ragged strips: long and short teeth, deterministic, the right side burnt shorter
    # (measured off the picture, scripts: the lowest cloth pixel every 12 px across the cloth, against the line the
    # champion's whole swallowtail corners make, 0.108 px down per px; u across the cloth, how much higher in studs)
    teeth = [(0.0, 0.0), (0.027, 0.0), (0.058, 0.028), (0.09, 0.112), (0.154, -0.073), (0.218, -0.143), (0.249, 0.165), (0.281, 0.219), (0.313, 0.294), (0.345, -0.28), (0.377, -0.188), (0.408, -0.117), (0.44, -0.084), (0.472, -0.107), (0.504, -0.074), (0.536, 0.018), (0.568, 0.059), (0.599, -0.069), (0.631, -0.261), (0.663, -0.229), (0.695, -0.204), (0.727, -0.151), (0.759, -0.135), (0.79, -0.064), (0.822, -0.019), (0.854, -0.037), (0.95, 0.142), (0.981, 0.204), (1.0, 0.235)]
    for (u0, a), (u1, b) in zip(teeth, teeth[1:]):
        if u <= u1:
            return P["cloth_bottom"] + a + (b - a) * (u - u0) / max(1e-6, u1 - u0)
    return P["cloth_bottom"] + teeth[-1][1]


def depth(x, z):
    """the cloth's folds: soft vertical folds, deeper toward the foot, plus the sag between the tabs at the top"""
    u = (x - P["cloth_x0"]) / W
    v = (P["cloth_top"] - z) / (P["cloth_top"] - P["cloth_bottom"])
    fold = P["sag"] * math.sin(u * math.pi * 3.0 + 0.6) * (0.35 + 0.65 * max(0.0, v))
    belly = 0.05 * math.sin(u * math.pi)
    return fold - belly


def top_edge(x):
    """the top edge dips a little between the tabs (it hangs from three points)"""
    d = min(abs(x - t) for t in TAB_X)
    return P["cloth_top"] - 0.09 * min(1.0, d / (W / 6)) ** 1.5


def hole(x, z):
    if CLEAN:
        return False
    for hx, hz, r in ((P["cloth_x0"] + W * 0.12, 1.78, 0.09), (P["cloth_x0"] + W * 0.17, 1.52, 0.05)):
        if (x - hx) ** 2 + (z - hz) ** 2 < r * r:
            return True
    # the long tear: a thin slit from the foot up
    if abs(x - (P["cloth_x0"] + W * P["tear_u"])) < W / NX * 0.55 and z < P["tear_top"]:
        return True
    return False


def surface(name, x0, x1, z_of, nx, nz, color, lift=0.0, thick=0.05, keep=lambda x, z: True, key=None, tile=1.2):
    # (key None: a flat colour with the bake's light and occlusion; the kit's cloth texture is cream and ignores the tint)
    """a cloth piece on the folded surface: columns from x0 to x1, each row from top_edge down to z_of(x); lift pushes it
    toward the viewer (emblems, trim). Solidified: a closed solid."""
    bm = bmesh.new()
    grid = {}
    for i in range(nx + 1):
        x = x0 + (x1 - x0) * i / nx
        zt, zb = top_edge(x), z_of(x)
        for j in range(nz + 1):
            z = zt + (zb - zt) * j / nz
            grid[i, j] = bm.verts.new((x, CY + depth(x, z) - lift, z))
    for i in range(nx):
        for j in range(nz):
            cx = x0 + (x1 - x0) * (i + 0.5) / nx
            cz = (grid[i, j].co.z + grid[i + 1, j + 1].co.z) / 2
            if keep(cx, cz):
                bm.faces.new((grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]))
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.normal_update()
    for f in bm.faces:   # faces look to -Y (front) before solidifying, so the thickness goes behind
        if f.normal.y > 0:
            f.normal_flip()
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)
    return mesh_from(name, bm, color, key, tile, smooth=True)


surface("Cloth", P["cloth_x0"], P["cloth_x1"], cloth_bottom, NX, NZ, BLUE, keep=lambda x, z: not hole(x, z))


def flat_shape(name, outline, color, lift, thick=0.035, key=None):
    """a flat emblem piece (star, chevron, patch) lying on the folded cloth: a fan from its middle, every point raised to
    the cloth's surface plus lift"""
    bm = bmesh.new()
    cx = sum(p[0] for p in outline) / len(outline)
    cz = sum(p[1] for p in outline) / len(outline)
    ring = []
    for k in range(2):   # an inner ring so the shape bends with the folds
        f = 0.5 if k == 0 else 1.0
        ring.append([bm.verts.new((cx + (x - cx) * f, 0, cz + (z - cz) * f)) for x, z in outline])
    mid = bm.verts.new((cx, 0, cz))
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((mid, ring[0][i], ring[0][j]))
        bm.faces.new((ring[0][i], ring[1][i], ring[1][j], ring[0][j]))
    for v in bm.verts:
        v.co.y = CY + depth(v.co.x, v.co.z) - lift
    bm.normal_update()
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)
    return mesh_from(name, bm, color, key, 1.0)


mid_x = P["cloth_x0"] + W * 0.5


def gem(name, cx, cz, hw, hh):
    """a faceted diamond (rhombus) gem: four facets from its middle, light upper left to dark lower right"""
    top, right, bottom, left, mid = (cx, cz + hh), (cx + hw, cz), (cx, cz - hh), (cx - hw, cz), (cx, cz)
    for k, (pts, shade) in enumerate((((left, top, mid), 0), ((top, right, mid), 1), ((left, mid, bottom), 1),
                                       ((mid, right, bottom), 2))):
        flat_shape(f"{name}{k}", list(pts), FACETS[shade], 0.05)


star = []
for k in range(10):
    a = rad(90 + k * 36)
    r = P["star_r"] * (1.0 if k % 2 == 0 else 0.42)
    star.append((mid_x + math.cos(a) * r, P["star_z"] + math.sin(a) * r))
# (lift 0.05: the coarse cloth grid sits up to 0.02 off the fold curve the emblem follows; at 0.03 an arm sank in)
if RARITY:
    if tier == "rare":
        gem("Gem", mid_x, P.get("gem_z", 2.12), P.get("gem_w", 0.44), P.get("gem_h", 0.68))
    else:
        gem("Gem", mid_x, P.get("gem_z", 2.3), P.get("gem_w", 0.32), P.get("gem_h", 0.52))
        for side in (-1, 1):
            gem(f"Gem{'L' if side < 0 else 'R'}", mid_x + side * W * 0.3, P.get("gem_z", 2.3) - 0.22, 0.17, 0.28)
else:
    flat_shape("Star", star, EMBLEM, 0.05)
cw, ct, ch, cz = P["chev_w"] / 2, P["chev_t"], P["chev_h"], P["chev_z"]
chev = [(mid_x - cw, cz + ch / 2), (mid_x, cz - ch / 2), (mid_x + cw, cz + ch / 2), (mid_x + cw, cz + ch / 2 - ct * 1.25),
        (mid_x, cz - ch / 2 - ct * 1.25), (mid_x - cw, cz + ch / 2 - ct * 1.25)]
# (a chevron is not convex: two halves, each a convex quad)
if not RARITY:
    flat_shape("ChevL", [chev[0], chev[1], chev[4], chev[5]], EMBLEM, 0.05)
    flat_shape("ChevR", [chev[1], chev[2], chev[3], chev[4]], EMBLEM, 0.05)

if CLEAN:
    # the gold trim: a band on both faces round the sides and the swallowtail foot (one solid each side)
    band = 0.12

    def trim_keep(x, z):
        return x < P["cloth_x0"] + band or x > P["cloth_x1"] - band or z < cloth_bottom(x) + band * 1.25

    for side, lift in (("F", 0.04), ("B", -0.08)):
        surface(f"Trim{side}", P["cloth_x0"] - 0.03, P["cloth_x1"] + 0.03, lambda x: cloth_bottom(x) - 0.03, NX + 4, NZ + 2,
                GOLD, lift=lift, thick=0.03, keep=trim_keep, key=None)
else:
    # the patch, sewn on with big stitches
    px, pz, pw, ph = P["cloth_x0"] + W * 0.855, 1.6, W * 0.24, 0.46
    patch = [(px - pw / 2, pz + ph / 2), (px + pw / 2, pz + ph / 2 - 0.03), (px + pw / 2 + 0.02, pz - ph / 2), (px - pw / 2, pz - ph / 2 + 0.02)]
    flat_shape("Patch", patch, (0.42, 0.47, 0.66), 0.025, thick=0.03)
    for k in range(8):
        t = k / 8
        if k < 4:
            x, z = patch[0][0] + (patch[1][0] - patch[0][0]) * (t * 2 + 0.12), pz + ph / 2
            x2, z2 = x, z - 0.08
        else:
            x, z = patch[0][0] + (patch[1][0] - patch[0][0]) * ((t - 0.5) * 2 + 0.12), pz - ph / 2
            x2, z2 = x, z + 0.08
        a = Vector((x, CY + depth(x, z) - 0.07, z + (0.04 if k < 4 else -0.04)))
        b = Vector((x2, CY + depth(x2, z2) - 0.07, z2))
        K.limb(f"Stitch{k}", tuple(a), tuple(b), 0.018, 0.018, ROPE, verts=5, end=False)

# --- tabs and rope loops ---------------------------------------------------------------------------------------------
for k, x in enumerate(TAB_X):
    # the cloth tab folded over the bar (front and back flaps and the fold on top)
    # (only below the bar: the rope covers the fold over it, as painted)
    tz0, tz1 = top_edge(x) - 0.04, bz - P["bar_h"] / 2 + 0.02
    K.block(f"TabF{k}", (x, CY - 0.05, (tz0 + tz1) / 2), (0.2, 0.05, tz1 - tz0), BLUE, key=None, tile=1.2, bevel=0.015)
    # the rope: a twisted loop wound round bar and tab (a torus, its tube as two strands)
    bm = bmesh.new()
    R, r, n_major, n_minor = (P["bar_d"] + 0.14) / 2, 0.05, 16, 6
    rings = []
    for i in range(n_major):
        a = 2 * math.pi * i / n_major
        c = Vector((x + 0.035 * math.sin(a * 2), CY + math.cos(a) * R, bz - 0.04 + math.sin(a) * R * 1.15))
        tangent = Vector((0, -math.sin(a), math.cos(a) * 1.15)).normalized()
        nrm = Vector((0, math.cos(a), math.sin(a))).normalized()
        bin_ = tangent.cross(nrm)
        rr = r * (1 + 0.18 * math.sin(a * 9))   # the twist's bumps
        rings.append([bm.verts.new(c + (nrm * math.cos(b) + bin_ * math.sin(b)) * rr)
                      for b in (2 * math.pi * j / n_minor for j in range(n_minor))])
    for i in range(n_major):
        for j in range(n_minor):
            a0, a1 = rings[i], rings[(i + 1) % n_major]
            bm.faces.new((a0[j], a1[j], a1[(j + 1) % n_minor], a0[(j + 1) % n_minor]))
    mesh_from(f"Rope{k}", bm, ROPE, "cloth_basket", 0.6, smooth=True)

K.finish_check()
if os.environ.get("HTD_FAST"):
    import lib
    lib.export_fbx(os.path.abspath(out))
    print("EXPORTED", out)
else:
    K.bake_atlases(NAME, out, budget=3600)   # (about a third of a tower look; one stands on every tower that earned it)
