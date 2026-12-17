"""Blender: finishes a Tripo gear kit (game/tripo.fbx from glb_to_kit) for the game's gear contract (art/blender/gear.py):
- weapons are scaled to the live length in HeroService (handle at the bottom, pointing up +Z) and, when the Tripo
  shape is chunkier than the live one, slimmed across (X/Y) to the live width, so the hero's grip still fits;
- one small glowing part named c_255_255_255 is added back (white: the game tints it with the rarity colour or the
  weapon skin), placed on the model's surface by ray casts: the fuller on sword blades, the orb of the staff, the
  bowstring, a gem on the front (or back) of everything else.
Run: blender -b -P gear_finish.py -- in.fbx out.fbx <kind>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "blender"))
import lib  # noqa: E402

src, out, kind = sys.argv[sys.argv.index("--") + 1:][:3]
# live length (HeroService) and the widest the live model gets across (art/blender/gear.py), in studs
WEAPON = {"sword_long": (4.6, 1.25), "sword_great": (6.6, 1.95), "sword_twin": (3.4, 0.95), "staff": (6.2, 1.5),
          "bow": (4.6, 1.3), "wrench": (3.4, 1.25)}
# the gem for everything else: (relative height, side: -1 front -Y, +1 back +Y)
GEM = {"sword_twin": (0.44, -1), "wrench": (0.86, -1), "hat_wizard": (0.4, -1), "helm": (0.66, -1), "hood": (0.75, -1), "crown": (0.3, -1),
       "goggles": (0.5, -1), "chestplate": (0.62, -1), "tunic": (0.62, -1), "mail": (0.62, -1), "quiver": (0.86, -1),
       "pack": (0.55, 1), "bracer": (0.62, -1), "greave": (0.62, -1), "cuisse": (0.55, -1),
       "boot": (0.6, -1), "amulet": (0.45, -1)}  # (2026-12-17 boots and amulets, gear_sheets.py)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
body = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def bounds():
    vs = [body.matrix_world @ v.co for v in body.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return lo, hi


lo, hi = bounds()
if kind in WEAPON:
    length, width = WEAPON[kind]
    s = length / (hi.z - lo.z)
    across = max(hi.x - lo.x, hi.y - lo.y) * s
    k = min(1.0, width / across)
    body.scale = (s * k, s * k, s)
    bpy.ops.object.transform_apply(scale=True)
    lo, hi = bounds()
    print("SCALE length", round(length, 2), "slim", round(k, 3))
# base centred at the origin again (the slimming moved it)
c = (lo + hi) / 2
body.location -= Vector((c.x, c.y, lo.z))
bpy.ops.object.transform_apply(location=True)
lo, hi = bounds()
H = hi.z - lo.z
deps = bpy.context.evaluated_depsgraph_get()


def hit(origin, direction):
    ok, loc, normal, _i, _o, _m = bpy.context.scene.ray_cast(deps, origin, direction)
    return loc if ok else None


def slice_width(z):
    """the X extent of the mesh in a thin band at height z"""
    xs = [v.co.x for v in body.data.vertices if abs(v.co.z - z) < H * 0.02]
    return (max(xs) - min(xs)) if xs else 0.2


def painted_white():
    """the faces the painting colours near-white (the paintings mark the glowing gem, lens, emblem, plume or
    fletching that way): copied a hair outwards as the glow part, so it sits exactly on the painted gem"""
    import bmesh
    import numpy as np
    paint = os.path.join(os.path.dirname(os.path.abspath(src)), os.path.basename(src)[:-4] + "_paint.png")
    img = bpy.data.images.load(paint)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    top = float(px[..., :3].max())   # (the kit paint is darker than the painting: white is relative)
    uv = body.data.uv_layers.active.data
    cols = []
    for poly in body.data.polygons:
        u = sum(uv[i].uv.x for i in poly.loop_indices) / poly.loop_total
        v = sum(uv[i].uv.y for i in poly.loop_indices) / poly.loop_total
        cols.append((poly.index, px[min(h - 1, max(0, int(v * h))), min(w - 1, max(0, int(u * w))), :3]))
    # (white or silver sets - ice, marble, moon - paint whole parts near-white: then only the brightest, most neutral
    # faces count, and when even those are more than MAX_WHITE faces the gem is used instead, so a whole crown never
    # takes the rarity colour)
    MAX_WHITE = 300
    for lo_v, sat in ((0.86, 0.12), (0.93, 0.07), (0.97, 0.04)):
        keep = [i for i, (r, g, b) in cols if min(r, g, b) > top * lo_v and max(r, g, b) - min(r, g, b) < top * sat]
        print("WHITE candidates", len(keep), "of", len(cols), "at", lo_v)
        if len(keep) <= MAX_WHITE:
            break
    if len(keep) < 6 or len(keep) > MAX_WHITE:
        return None
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.faces.ensure_lookup_table()
    keep_set = set(keep)
    # drop specks: a kept face needs at least two kept neighbours
    def nb(f):
        return sum(1 for e in f.edges for o in e.link_faces if o is not f and o.index in keep_set)
    keep_set = {i for i in keep_set if nb(bm.faces[i]) >= 1}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep_set], context="FACES")
    for vert in bm.verts:
        vert.co += vert.normal * 0.012
    me = bpy.data.meshes.new("glow")
    bm.to_mesh(me)
    bm.free()
    for i in range(len(me.uv_layers) - 1, -1, -1):
        me.uv_layers.remove(me.uv_layers[i])
    me.materials.clear()
    obj = bpy.data.objects.new("glow", me)
    bpy.context.scene.collection.objects.link(obj)
    print("WHITE faces", len(keep_set))
    return obj


glows = []
if kind in ("sword_long", "sword_great"):  # (the curved twin blade gets a gem on its guard instead)
    # the fuller: short glowing segments down the middle of the blade on both flat faces, over its upper part (one per
    # height step, so it follows a curved blade). The flat faces are across the blade's thinner axis.
    z0, z1 = lo.z + H * 0.45, lo.z + H * 0.84
    n = 12
    step = (z1 - z0) / n

    def wide_at(z):
        band = [v.co for v in body.data.vertices if abs(v.co.z - z) < step]
        return min(max(v.x for v in band) - min(v.x for v in band), max(v.y for v in band) - min(v.y for v in band))             if len(band) >= 4 else 0, max(max(v.x for v in band) - min(v.x for v in band),
                                          max(v.y for v in band) - min(v.y for v in band)) if len(band) >= 4 else 0
    widths = sorted(wide_at(z0 + step * (i + 0.5))[1] for i in range(n))
    limit = widths[n // 2] * 1.3   # (skips the steps that reach into the guard)
    for i in range(n):
        z = z0 + step * (i + 0.5)
        band = [v.co for v in body.data.vertices if abs(v.co.z - z) < step]
        if len(band) < 4:
            continue
        ex, ey = max(v.x for v in band) - min(v.x for v in band), max(v.y for v in band) - min(v.y for v in band)
        cx, cy = (max(v.x for v in band) + min(v.x for v in band)) / 2, (max(v.y for v in band) + min(v.y for v in band)) / 2
        thin_x = ex < ey
        wide = ey if thin_x else ex
        if wide > limit:
            continue
        for side in (-1, 1):
            if thin_x:
                p = hit(Vector((side * 10, cy, z)), Vector((-side, 0, 0)))
                if p:
                    glows.append(lib.box("Fuller", (0.03, wide * 0.16, step * 1.02), (p.x + side * 0.012, cy, z), (1, 1, 1)))
            else:
                p = hit(Vector((cx, side * 10, z)), Vector((0, -side, 0)))
                if p:
                    glows.append(lib.box("Fuller", (wide * 0.16, 0.03, step * 1.02), (cx, p.y + side * 0.012, z), (1, 1, 1)))
elif kind == "staff" and not (glows.append(painted_white()) or glows[-1]):
    glows.pop()
    # the orb: a small glowing gem set into the front of the painted head (at most 5% of the staff long, so the
    # painted head stays the look; a whole white ball over it read as a plain ball - owner 2026-12-07)
    top = [v.co for v in body.data.vertices if v.co.z > hi.z - H * 0.12]
    ctr = sum(top, Vector()) / len(top)
    r = min(H * 0.025, max(max(abs(v.x - ctr.x) for v in top), max(abs(v.y - ctr.y) for v in top)) * 0.35)
    p = hit(Vector((ctr.x, -10, ctr.z)), Vector((0, 1, 0)))
    at = (p.x, p.y - r * 0.35, p.z) if p else (ctr.x, ctr.y, ctr.z)
    glows.append(lib.sphere("Orb", r, at, (1, 1, 1), segments=12))
    print("ORB r", round(r, 3), "front" if p else "centre")
elif kind == "bow":
    # the string: tip to tip, a hair behind the limbs
    vs = [v.co for v in body.data.vertices]
    a = max(vs, key=lambda v: v.z)
    b = min(vs, key=lambda v: v.z)
    mid = (a + b) / 2
    d = a - b
    string = lib.cylinder("String", 0.025, d.length, (mid.x, mid.y, mid.z), (1, 1, 1), vertices=6)
    string.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    glows.append(string)
white = painted_white() if kind in GEM and kind not in WEAPON else None
if white:
    glows.append(white)
elif kind in GEM and kind not in ("bracer", "greave", "cuisse", "boot", "amulet"):   # (a silver bracer whose gem is not painted white: no glow, not a blob)
    rel, side = GEM[kind]
    p = None
    # (a jaw or crown can be open at the centre line: try nearby heights, then the other side)
    for s2 in (side, -side):
        for dz in (0, -0.06, 0.06, -0.12, 0.12, -0.2, -0.3):
            z = lo.z + H * min(0.97, max(0.03, rel + dz))
            p = hit(Vector((0, s2 * 10, z)), Vector((0, -s2, 0)))
            if p:
                side = s2
                break
        if p:
            break
    r = 0.075 if kind in WEAPON else max(0.06, min(0.16, max(H, hi.x - lo.x) * 0.06))
    if p:
        glows.append(lib.sphere("Gem", r, (p.x, p.y + side * r * 0.35, p.z), (1, 1, 1), segments=10))
    else:
        print("GEM MISSED", kind)
# (after the glow is found on the full mesh) light pieces worn twice per hero (bracers: 2 per hero, 4 heroes on a
# phone) are collapsed to about this many triangles. The kit splits the mesh at every UV seam: welded first, the
# collapse keeps the UVs per corner and the 1024 paint fits as before (unwelded, the seams pull open: dark cracks).
TRIS = {"bracer": 2800, "greave": 2800, "cuisse": 2800, "boot": 2800, "amulet": 1600}
if kind in TRIS:
    import bmesh
    n = sum(len(p.vertices) - 2 for p in body.data.polygons)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(body.data)
    bm.free()
    bpy.context.view_layer.objects.active = body
    m = body.modifiers.new("dec", "DECIMATE")
    m.ratio = TRIS[kind] / n
    bpy.ops.object.modifier_apply(modifier=m.name)
    if body.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for poly in body.data.polygons:
        poly.use_smooth = True
    print("TRIS", n, "->", sum(len(p.vertices) - 2 for p in body.data.polygons))
for g in glows:
    lib._paint(g, (1, 1, 1))
if glows:
    # one glowing part, like paint.bake joins the parts of one colour
    bpy.ops.object.select_all(action="DESELECT")
    for g in glows:
        g.select_set(True)
    bpy.context.view_layer.objects.active = glows[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(glows) > 1:
        bpy.ops.object.join()
    g = bpy.context.active_object
    g.name = g.data.name = "c_255_255_255"
print("GLOW", kind, len(glows), "height", round(H, 3), "size", tuple(round(v, 3) for v in (hi - lo)))
lib.export_fbx(os.path.abspath(out))
