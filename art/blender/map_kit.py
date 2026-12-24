"""The battle maps' building kit (2026-11-24, Lemp: "much more obstacles and environment", like Dungeon Defenders):
ruined walls, a gate arch over the lane, broken pillars, bridge parapets and one set piece per map, in three
themes that share the shapes and differ in paint:
  forest   pale mossy masonry          magma   dark basalt with lava seams and iron      crystal  violet rune stone, crystals
Pieces (front faces -Y, the long side runs along X, studs):
  wall      a ruined wall run, 14 long, stepping down from 5.5 to 2.5 high, rubble at its foot
  low       a low battlement, 12 long, 2.4 high with merlons (the rim of raised ground; a hero can jump it)
  arch      a gate over the lane: two piers 14 apart and a ring of arch stones, 15 high
  pillar    a broken column, 6.5 high, its top drum lying beside it
  bridge    a plank deck 15 x 16 with a stone parapet and end posts on each side (lies on the lane across a channel)
  set       the theme's own piece: a trilithon of standing stones / a fire brazier / a crystal cart on its rails
  face      a retaining wall for the edge of raised ground: 12 long, big stones from 1.5 below the ground, with a rim
            of flagstones on top (at 5.15, for ground raised 5; sink it by 1 for ground raised 4) that reaches 5.2
            studs back over the bevel of the terrain
  stairs    a flight of five steps that runs along a retaining wall, in front of its face: 6.5 long, 2.8 deep, from
            5 high at one end down to 1, with an outer cheek and a newel at the foot
  tower     (forest) the landmark: a broken keep tower 9 x 9, 21 high at its tall corner, an old tree grown up inside
            it, its crown over the top and its roots over the walls and down into the ground (about 28 high)
  pad       a build spot: a round of flat flagstones 7 across lying on the ground (blocks nothing)
  flags     four flat stones of a footpath, 4 along by 3 across (laid in a row along a route; blocks nothing)
  furnace   (magma) the landmark: a squat basalt furnace 12 x 9 with a glowing arched mouth, a chimney, and a slag
            trough 8 long out of its mouth
  hoist     (crystal) a timber loading hoist: two posts, a beam 4.5 out over an edge, a crate of crystals on its rope
Run: blender -b -P map_kit.py -- out.fbx <piece> <theme>
"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
import paint  # noqa: E402
from paint import bevel  # noqa: E402

W = (1, 1, 1)
args = sys.argv[sys.argv.index("--") + 1:]
out, piece, theme = os.path.abspath(args[0]), args[1], args[2]
rnd = random.Random({"forest": 11, "magma": 23, "crystal": 37}[theme] + len(piece))
lib.reset()
paint.setup()

THEMES = {
    "forest": {"stone": ("stone", (0.86, 0.9, 0.86), 6.0), "cap": ("leaves", (0.8, 1.0, 0.72), 2.0),
               "trim": ("wood_dark", W, 1.6), "glow": None},
    "magma": {"stone": ("basalt", (1.0, 0.94, 0.9), 6.0), "cap": ("iron", (0.8, 0.76, 0.74), 2.0),
              "trim": ("iron", (0.75, 0.72, 0.7), 1.6), "glow": (1.0, 0.45, 0.12)},
    "crystal": {"stone": ("rune_stone", (0.98, 0.96, 1.02), 6.0), "cap": ("t_cave_wall", (1.15, 1.12, 1.2), 3.0),
                "trim": ("wood_dark", (0.8, 0.78, 0.9), 1.6), "glow": (0.45, 0.9, 1.0)},
}
T = THEMES[theme]
n_made = 0

# KIT_PLAIN=1 (2026-12-24, "better without a new Tripo model"): the same pieces on the same footprint, but every stone in
# one plain tone (no tiled little stones on each stone), solid crystals, draped moss, tapered lava cracks let into the
# stone, nothing neon, a 1024 paint. The painter then adds the strokes (scripts/redo_paint.py).
PLAIN = os.environ.get("KIT_PLAIN") == "1"
import shapes  # noqa: E402
shapes.setup(rnd)
TONES = {"stone": (0.66, 0.62, 0.53), "basalt": (0.33, 0.28, 0.30), "rune_stone": (0.47, 0.40, 0.62), "t_cave_wall": (0.62, 0.55, 0.76),
         "iron": (0.40, 0.38, 0.40), "leaves": (0.40, 0.56, 0.22), "wood_dark": (0.45, 0.30, 0.18), "wood": (0.62, 0.43, 0.24),
         "bark": (0.40, 0.28, 0.18), "cloth": (0.80, 0.66, 0.42), "crystal": shapes.CYAN}
if PLAIN:
    if theme == "crystal":
        TONES["wood_dark"], TONES["wood"] = (0.52, 0.34, 0.24), (0.68, 0.46, 0.28)
    if theme == "magma":
        TONES["iron"] = (0.50, 0.46, 0.46)      # (the caps and treads: clearly paler than the basalt)
    _paint, _glow = paint.paint, paint.glow

    def plain(obj, key, tint=(1, 1, 1), scale=4.0):
        if key is None:
            return _paint(obj, None, tint)
        g = sum(tint) / 3 / (sum(T["stone"][1]) / 3 if key == T["stone"][0] else sum(T["cap"][1]) / 3 if key == T["cap"][0] else 1)
        g = max(0.8, min(1.2, g)) * rnd.uniform(0.92, 1.08)
        return _paint(obj, None, tuple(min(1.0, c * g) for c in TONES[key]))
    paint.paint = plain
    paint.glow = lambda obj, c: _paint(obj, None, tuple(min(1.0, v * 0.97) for v in c))


def stone(obj, kind="stone", shade=1.0):
    key, tint, scale = T[kind]
    return paint.paint(obj, key, tuple(c * shade for c in tint), scale)


def block(size, at, kind="stone", turn=0.0, tilt=(0, 0), round_=0.1):
    """one dressed stone: a bevelled box with a little shade variation so courses read as single stones"""
    global n_made
    n_made += 1
    b = lib.box(f"B{n_made}", size, at, W, rotation=(tilt[0], tilt[1], turn))
    if PLAIN and min(size) > 0.3:
        for v in b.data.vertices:       # (no two stones alike: each corner a little off, one now and then chipped)
            chip = 0.16 if rnd.random() < 0.07 else 0.0
            v.co = [c - math.copysign(min(chip, m * 0.2), c) + rnd.uniform(-0.03, 0.03) * min(1.4, min(size)) for c, m in zip(v.co, size)]
        round_ = min(round_ * 1.35, min(size) * 0.3)
    if round_ > 0:
        bevel(b, round_, 1)
    return stone(b, kind, rnd.uniform(0.9, 1.06))


def course_wall(length, thick, height_at, y=0.0, x0=None, gap=None, z0=0.0, big=1.0):
    """Masonry in courses: `height_at(x)` gives the ragged top line. `gap(x)` true leaves a hole (a doorway).
    `big` scales the stones (retaining walls are built of large blocks), `z0` is where the lowest course starts."""
    x0 = -length / 2 if x0 is None else x0
    z, row = z0, 0
    if PLAIN:
        big *= 1.22 if piece != "low" else 0.95
    while True:
        h = rnd.uniform(0.85, 1.05) * big
        x = x0 - (rnd.uniform(0.6, 1.2) * big if row % 2 else 0.0)
        any_stone = False
        while x < x0 + length:
            w = rnd.uniform(1.5, 2.5) * big
            mid = min(max(x + w / 2, x0), x0 + length)
            left, right = max(x, x0), min(x + w, x0 + length)
            if right - left > 0.5 and z + h * 0.6 < height_at(mid) and not (gap and gap(mid, z)):
                d = thick * rnd.uniform(0.94, 1.06)
                block((right - left - 0.04, d, h - 0.04), ((left + right) / 2, y + rnd.uniform(-0.05, 0.05), z + h / 2))
                any_stone = True
            x += w
        z += h
        row += 1
        if not any_stone or z > 20:
            break


def rubble(count, spread_x, spread_y, y0=0.0, kind="stone"):
    for _ in range(count):
        r = rnd.uniform(0.35, 0.8)
        block((r * 1.9, r * 1.4, r), (rnd.uniform(-spread_x, spread_x), y0 + rnd.uniform(-spread_y, spread_y), r * 0.42), kind,
              turn=rnd.uniform(0, 3), tilt=(rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25)), round_=0.12)


def moss(at, size):
    """a soft cap lying on top of stones (forest: moss; crystal: a crust of cave rock; magma: an iron cap plate)"""
    global n_made
    n_made += 1
    if theme == "magma":
        return block((size[0], size[1], 0.22), (at[0], at[1], at[2] + 0.05), "cap", round_=0.04)
    if PLAIN and theme == "forest":
        return shapes.drape((at[0], at[1], at[2] + 0.03), (size[0] * 1.25, size[1] * 1.2), drop=0.55 + rnd.uniform(0, 0.35))
    # two or three soft cushions that hang a little over the edge
    last = None
    for k in range(3):
        m = lib.sphere(f"M{n_made}_{k}", 1.0, (at[0] + rnd.uniform(-0.35, 0.35) * size[0], at[1] + rnd.uniform(-0.3, 0.3) * size[1],
                                                 at[2] - 0.12), W, segments=8)
        m.scale = (size[0] * rnd.uniform(0.32, 0.5), size[1] * rnd.uniform(0.4, 0.58), size[2] * rnd.uniform(1.4, 2.2))
        last = stone(m, "cap", rnd.uniform(0.85, 1.05))
    return last


def shard(at, height, radius, lean=(0.0, 0.0), glow=False):
    """a crystal (crystal theme) : a six-sided spike"""
    global n_made
    n_made += 1
    if PLAIN:
        return shapes.cluster(at, height, radius * 1.35, 4)
    c = lib.cone(f"S{n_made}", radius, height, (at[0], at[1], at[2] + height / 2), W, vertices=6, radius_top=radius * 0.12)
    c.rotation_euler = (lean[0], lean[1], rnd.uniform(0, 1))
    if glow:
        return paint.glow(c, T["glow"])
    return paint.paint(c, "crystal", (0.9, 1.0, 1.05), 2.0)


def seam(at, length):
    """a glowing lava crack (magma) on a wall's front face: three short strokes that zigzag downwards"""
    global n_made
    x, y, z = at
    if PLAIN:
        if piece in ("pillar", "low", "face") or piece == "arch" and z > 11:      # (a solid crack stood proud of a round or
            # thin wall, blind check round 1, and hung in the air under the arch's ring: the painter paints it instead)
            return None
        length = min(length * 1.1, z - 0.15) if piece in ("low", "pillar", "wall", "arch") else length * 1.1
        return shapes.crack((x, y - 0.03, z), length, 0.24, 0.35)
    angle = rnd.uniform(-0.5, 0.5)
    last = None
    for k in range(3):
        n_made += 1
        step = length * rnd.uniform(0.28, 0.4)
        angle = -angle * rnd.uniform(0.6, 1.2) + rnd.uniform(-0.25, 0.25)
        dx, dz = math.sin(angle) * step, -math.cos(angle) * step
        last = paint.glow(lib.box(f"G{n_made}", (0.13, 0.1, step + 0.08), (x + dx / 2, y, z + dz / 2), W, rotation=(0, -angle, 0)), T["glow"])
        x, z = x + dx, z + dz
    return last


def lamp(at, size):
    """on a post: a crystal cluster in a stone collar, or a fire in an iron cup"""
    x, y, z = at
    if theme == "crystal":
        stone(bevel(lib.cylinder("Collar", size * 0.85, size * 0.4, (x, y, z + size * 0.15), W, vertices=8), 0.06, 1), "cap")
        shapes.cluster((x, y, z + size * 0.3), size * 2.0, size * 0.42, 4)
    else:
        cup = lib.cone("Cup", size * 0.5, size * 0.75, (x, y, z + size * 0.35), W, vertices=8, radius_top=size * 0.95)
        paint.paint(bevel(cup, 0.05, 1), None, (0.24, 0.22, 0.25))
        paint.paint(lib.cylinder("Rim", size * 1.02, size * 0.2, (x, y, z + size * 0.72), W, vertices=8), None, (0.42, 0.38, 0.38))
        shapes.flame((x, y, z + size * 0.7), size * 2.1, size * 0.95)


def theme_touches(points, front=0.9):
    """the theme's own accents at a few given spots (x, y, z on top of stone)"""
    for i, (x, y, z) in enumerate(points):
        if theme == "forest":
            moss((x, y, z), (rnd.uniform(1.6, 2.6), rnd.uniform(1.4, 2.0), 0.28))
        elif theme == "magma":
            if i % 2 == 0:
                seam((x + rnd.uniform(-0.4, 0.4), y - front - 0.02, z - rnd.uniform(0.5, 1.0)), rnd.uniform(1.8, 2.6))
        else:
            shard((x, y, z - 0.2), rnd.uniform(1.2, 2.4), rnd.uniform(0.3, 0.5), (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)),
                  glow=(i % 3 == 0))


if PLAIN and piece == "pad":
    c = {"forest": (0.68, 0.62, 0.50), "magma": (0.47, 0.44, 0.45), "crystal": (0.50, 0.43, 0.66)}[theme]
    shapes.tone(bevel(lib.cylinder("Mid", 1.3, 0.3, (0, 0, 0.13), W, vertices=8), 0.08, 1), tuple(min(1, v * 1.18) for v in c))
    for r0, r1, n, h, tw in ((1.4, 2.4, 7, 0.27, 0.2), (2.5, 3.45, 11, 0.24, 0.0)):
        for i in range(n):
            a = i / n * math.tau + tw
            shapes.tone(shapes.wedge(a + 0.05 / r0, a + math.tau / n - 0.05 / r0, r0, r1 + rnd.uniform(-0.12, 0.08), 0,
                                     h + rnd.uniform(-0.03, 0.03), 0.08), c, 0.14)
    bed = {"forest": (0.27, 0.25, 0.14), "magma": (0.72, 0.25, 0.08), "crystal": (0.17, 0.14, 0.28)}[theme]
    paint.paint(lib.cylinder("Bed", 3.3, 0.12, (0, 0, 0.06), W, vertices=24), None, bed)
    if theme == "forest":
        for a, k in ((0.5, 1.0), (2.4, 0.8), (4.3, 1.1)):
            shapes.drape((math.cos(a) * 3.1, math.sin(a) * 3.1, 0.24), (1.2 * k, 0.9 * k), drop=0.2, sub=2)
elif PLAIN and piece == "flags":
    c = {"forest": (0.70, 0.64, 0.52), "magma": (0.47, 0.44, 0.45), "crystal": (0.50, 0.43, 0.66)}[theme]
    for pts in ([(-1.92, -1.25), (-0.95, -1.42), (-0.12, -1.3), (-0.02, -0.25), (-0.85, 0.02), (-1.85, -0.16)],
                [(0.02, -1.32), (1.1, -1.42), (1.88, -1.15), (1.93, -0.15), (1.0, 0.1), (0.13, -0.2)],
                [(-1.9, -0.03), (-0.85, 0.16), (-0.3, 0.0), (-0.12, 0.75), (-0.35, 1.38), (-1.3, 1.45), (-1.82, 1.12)],
                [(-0.17, -0.1), (0.12, -0.06), (1.0, 0.24), (1.02, 1.4), (0.2, 1.46), (-0.2, 1.36), (0.03, 0.75)],
                [(1.15, 0.22), (1.9, 0.0), (1.85, 1.15), (1.16, 1.4)]):
        shapes.tone(shapes.slab(pts, 0, 0.2 + rnd.uniform(-0.03, 0.02), 0.06), c, 0.13)
elif PLAIN and piece == "set" and theme == "magma":
    for i in range(6):
        a = i / 6 * math.tau
        shapes.tone(shapes.wedge(a + 0.02, a + math.tau / 6 - 0.02, 0.6, 1.85 + rnd.uniform(-0.06, 0.05), 0, 0.62, 0.12), TONES["basalt"], 0.14)
    for i in range(5):
        a = i / 5 * math.tau + 0.4
        shapes.tone(shapes.wedge(a + 0.02, a + math.tau / 5 - 0.02, 0.4, 1.35, 0.6, 1.15, 0.1), TONES["basalt"], 0.14)
    dark = (0.25, 0.23, 0.27)
    for i in range(3):
        a = i / 3 * math.tau + 0.5
        d = (math.cos(a), math.sin(a))
        paint.paint(shapes.beam((d[0] * 1.15, d[1] * 1.15, 1.05), (d[0] * 0.75, d[1] * 0.75, 2.5), 0.17, square=True), None, dark)
        paint.paint(shapes.beam((d[0] * 0.75, d[1] * 0.75, 2.45), (d[0] * 1.35, d[1] * 1.35, 3.5), 0.15, square=True), None, dark)
        paint.paint(bevel(lib.box("Foot", (0.55, 0.55, 0.2), (d[0] * 1.15, d[1] * 1.15, 1.2), W, rotation=(0, 0, a)), 0.05, 1), None, (0.36, 0.33, 0.36))
    bowl = lib.cone("Bowl", 0.75, 1.15, (0, 0, 2.95), W, vertices=12, radius_top=1.55)
    paint.paint(bevel(bowl, 0.08, 1), None, (0.30, 0.27, 0.31))
    for i in range(12):
        a = i / 12 * math.tau
        paint.paint(shapes.wedge(a, a + math.tau / 12, 1.32, 1.72, 3.4, 3.72, 0.05), None, (0.46, 0.42, 0.42))
    paint.paint(lib.cylinder("Bed", 1.35, 0.2, (0, 0, 3.55), W, vertices=12), None, (1.0, 0.50, 0.10))
    for i in range(8):
        a, r = i * 2.4, 0.42 * math.sqrt(i)
        import bpy
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(0.34, 0.44), location=(math.cos(a) * r, math.sin(a) * r, 3.72 + 0.1 * (i == 0)),
                                              rotation=(rnd.uniform(0, 3), rnd.uniform(0, 3), 0))
        o = bpy.context.active_object
        lib._paint(o, W)
        paint.paint(o, None, (0.20, 0.16, 0.18) if i % 3 else (0.92, 0.36, 0.08))
    shapes.flame((0, 0, 3.75), 0.88, 0.75)
elif PLAIN and piece == "set" and theme == "crystal":
    iron, wood, dark = (0.42, 0.42, 0.50), (0.68, 0.45, 0.26), (0.46, 0.30, 0.20)
    for i in range(5):
        shapes.tone(bevel(lib.box("Tie", (0.75, 3.3, 0.26), (-3.0 + i * 1.5, 0, 0.13), W, rotation=(0, 0, rnd.uniform(-0.05, 0.05))), 0.06, 1), dark, 0.12)
    for y in (-1.05, 1.05):
        paint.paint(bevel(lib.box("Rail", (7.5, 0.26, 0.28), (0, y, 0.4), W), 0.05, 1), None, iron)
    for x in (-1.15, 1.15):
        for y in (-1.15, 1.15):
            w = bevel(lib.cylinder("Wheel", 0.72, 0.3, (x, y * 1.12, 1.12), W, vertices=14, rotation=(math.pi / 2, 0, 0)), 0.06, 1)
            paint.paint(w, None, (0.34, 0.34, 0.42))
            paint.paint(lib.cylinder("Hub", 0.26, 0.42, (x, y * 1.12, 1.12), W, vertices=8, rotation=(math.pi / 2, 0, 0)), None, (0.78, 0.60, 0.30))
    for row in range(3):        # the tub: planks, wider at the top
        z, k = 1.45 + row * 0.5, 1.5 + row * 0.16
        for y in (-1, 1):
            shapes.tone(bevel(lib.box("Plank", (2 * k + 0.25, 0.2, 0.48), (0, y * (0.92 + row * 0.1), z), W, rotation=(-y * 0.2, 0, 0)), 0.05, 1), wood, 0.12)
            shapes.tone(bevel(lib.box("End", (0.2, 1.84 + row * 0.2, 0.48), (y * (k + 0.1), 0, z), W, rotation=(0, y * 0.3, 0)), 0.05, 1), wood, 0.12)
    for x in (-1, 1):
        for y in (-1, 1):
            paint.paint(shapes.beam((x * 1.55, y * 0.97, 1.15), (x * 2.0, y * 1.25, 2.75), 0.17, square=True), None, iron)
    for y in (-1, 1):
        paint.paint(bevel(lib.box("Lip", (4.1, 0.26, 0.2), (0, y * 1.22, 2.72), W), 0.05, 1), None, iron)
        paint.paint(bevel(lib.box("LipEnd", (0.26, 2.5, 0.2), (y * 1.95, 0, 2.72), W), 0.05, 1), None, iron)
    paint.paint(lib.box("Load", (3.6, 2.2, 0.3), (0, 0, 2.5), W), None, (0.24, 0.18, 0.40))
    for x, y, h, r, i in ((0, 0.1, 1.85, 0.46, 0), (-1.05, -0.25, 1.35, 0.38, 1), (1.05, 0.2, 1.45, 0.4, 1), (-0.5, 0.65, 1.2, 0.33, 0),
                          (0.5, -0.6, 1.1, 0.34, 1), (1.35, -0.55, 0.95, 0.28, 0), (-1.35, 0.55, 0.95, 0.28, 0)):
        shapes.crystal((x, y, 2.5), h, r, (-y * 0.35, x * 0.25), x + y, (shapes.CYAN, shapes.VIOLET)[i])
    rubble(3, 3.4, 1.6, kind="cap")
elif piece == "wall":
    def top(x):
        # tall at the left end, a bite out of the middle, low at the right end
        t = (x + 7) / 14
        return 5.6 - 3.0 * t - (1.1 if 0.42 < t < 0.6 else 0.0) + (0.5 if t < 0.12 else 0.0)
    course_wall(14, 1.8, top)
    # a buttress on the back at the tall end and a footing course in front
    block((1.6, 1.4, 3.4), (-5.6, 1.3, 1.7))
    block((1.9, 1.0, 1.6), (-5.6, 2.2, 0.8))
    for x in (-5.2, -1.6, 2.0, 5.4):
        block((3.3, 0.5, 0.5), (x, -1.05, 0.25), round_=0.08)
    rubble(7, 6.5, 1.0, y0=-1.9)
    rubble(3, 3.0, 0.6, y0=1.6)
    theme_touches([(-5.5, 0, 5.9), (-2.4, 0, 4.9), (2.6, 0, 3.6), (5.6, 0, 2.8)])
elif piece == "low":
    course_wall(12, 1.4, lambda x: 1.75)
    for i, x in enumerate((-5.1, -2.55, 0.0, 2.55, 5.1)):
        if not (theme == "forest" and i == 3):  # one merlon has fallen in the forest
            block((1.5, 1.5, 0.85), (x, 0, 2.2), round_=0.1)
    if theme == "forest":
        block((1.5, 1.4, 0.8), (3.2, -1.6, 0.4), turn=0.5, tilt=(0.2, 0.1))
    theme_touches([(-5.1, 0, 2.65), (0, 0, 2.65), (5.1, 0, 2.65)], front=0.75)
elif piece == "arch":
    half, pier = 8.6, 3.2   # pier centres; inner faces 14 apart
    for side in (-1, 1):
        course_wall(pier, pier, lambda x: 8.6, x0=side * half - pier / 2)
        block((pier + 0.7, pier + 0.7, 0.7), (side * half, 0, 0.35), round_=0.12)       # plinth
        block((pier + 0.5, pier + 0.5, 0.6), (side * half, 0, 8.7), round_=0.12)        # impost
    # the ring: 13 arch stones on a half circle whose feet stand on the imposts
    n, radius, spring = 13, half, 9.0
    for k in range(n):
        a = math.pi * (k + 0.5) / n
        tx, tz = -radius * math.sin(a), 0.62 * radius * math.cos(a)   # the curve's direction here
        block((math.hypot(tx, tz) * math.pi / n + 0.1, 2.6, 1.9), (radius * math.cos(a), 0, spring + radius * 0.62 * math.sin(a)),
              tilt=(0, -math.atan2(tz, tx)), round_=0.12)
    block((2.3, 2.9, 2.5), (0, 0, spring + radius * 0.62 + 0.3), round_=0.14)             # keystone
    rubble(5, 11.5, 1.2, y0=-2.6)
    if theme == "forest":
        rubble(2, 2.0, 0.5, y0=2.3)
    theme_touches([(-half, 0, 9.2), (half, 0, 9.2), (-3.5, 0, 14.4), (3.5, 0, 14.4)], front=1.65)
    if T["glow"]:
        # a lit keystone sign (magma: a lava rune; crystal: a crystal set in the keystone)
        paint.glow(lib.box("Key", (0.9, 0.2, 1.1), (0, -1.5, spring + radius * 0.62 + 0.3), W, rotation=(0, math.pi / 4, 0)), T["glow"])
elif piece == "pillar":
    block((3.0, 3.0, 0.7), (0, 0, 0.35), round_=0.12)
    block((2.5, 2.5, 0.5), (0, 0, 0.95), round_=0.1)
    z = 1.2
    for i in range(5):
        h = rnd.uniform(0.95, 1.15)
        d = lib.cylinder(f"Drum{i}", 1.0 - i * 0.02, h - 0.05, (rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04), z + h / 2), W, vertices=12)
        d.rotation_euler = (0, 0, rnd.uniform(0, 1))
        stone(bevel(d, 0.07, 1), "stone", rnd.uniform(0.92, 1.05))
        z += h
    # the broken top: a slanted stub, and the fallen drum beside the foot
    stub = lib.cylinder("Stub", 0.96, 0.7, (0.1, 0, z + 0.25), W, vertices=12)
    stub.rotation_euler = (0.22, 0.1, 0)
    stone(bevel(stub, 0.07, 1))
    fallen = lib.cylinder("Fallen", 0.98, 1.3, (2.6, -1.2, 0.95), W, vertices=12)
    fallen.rotation_euler = (math.pi / 2, 0, 0.7)
    stone(bevel(fallen, 0.07, 1), "stone", 0.95)
    rubble(4, 2.6, 2.4)
    theme_touches([(0.1, 0, z + 0.65), (2.6, -1.2, 1.9)], front=1.0)
elif piece == "bridge":
    # the deck lies on the road (0.12 thick, so walkers' feet stay on top); planks run across the lane
    for i in range(8):
        x = -7.0 + i * 2.0
        pl = lib.box(f"Plank{i}", (1.92, 15.2, 0.12), (x, rnd.uniform(-0.08, 0.08), 0.06), W)
        deck = {"forest": ("wood_dark", (1.25, 1.15, 1.0)), "magma": ("iron", (0.62, 0.58, 0.56)), "crystal": ("wood_dark", (1.0, 1.0, 1.25))}[theme]
        paint.paint(pl, deck[0], tuple(c * rnd.uniform(0.88, 1.0) for c in deck[1]), 2.4)
    for side in (-1, 1):
        y = side * 8.1
        course_wall(16, 1.1, lambda x: 2.1, y=y)
        block((16.6, 1.5, 0.35), (0, y, 2.3), "cap" if theme != "forest" else "stone", round_=0.08)   # coping
        for end in (-1, 1):
            block((1.7, 1.7, 3.3), (end * 8.3, y, 1.65), round_=0.12)
            block((2.0, 2.0, 0.4), (end * 8.3, y, 3.5), round_=0.1)
            if PLAIN and T["glow"]:
                lamp((end * 8.3, y, 3.7), 0.7)
            elif T["glow"]:
                paint.glow(lib.box(f"Lamp{side}{end}", (0.7, 0.7, 0.7), (end * 8.3, y, 4.05), W, rotation=(0, 0, math.pi / 4)), T["glow"])
            elif end == 1:
                moss((end * 8.3, y, 3.75), (1.6, 1.6, 0.25))
elif piece == "set":
    if theme == "forest":
        # a trilithon: two leaning standing stones and a lintel, a fallen third stone, moss
        for side, lean in ((-1, 0.05), (1, -0.07)):
            block((2.0, 1.5, 7.2), (side * 2.6, 0, 3.6), tilt=(0, lean), round_=0.22)
        block((7.8, 1.9, 1.4), (0, 0, 7.8), tilt=(0, 0.03), round_=0.22)
        block((1.8, 1.4, 5.6), (5.6, -1.6, 0.75), turn=0.5, tilt=(0, math.pi / 2 - 0.08), round_=0.22)
        rubble(4, 4.5, 2.0)
        for at, size in (((0, 0, 8.5), (5.5, 1.8, 0.3)), ((-2.6, 0, 7.2), (1.6, 1.4, 0.2)), ((5.6, -1.6, 1.55), (3.6, 1.4, 0.25))):
            moss(at, size)
    elif theme == "magma":
        # a fire brazier: a stepped basalt base, an iron bowl on three legs, glowing coals
        block((3.4, 3.4, 0.6), (0, 0, 0.3), round_=0.12)
        block((2.5, 2.5, 0.6), (0, 0, 0.9), round_=0.1)
        for i in range(3):
            a = i / 3 * math.pi * 2 + 0.3
            leg = lib.box(f"Leg{i}", (0.22, 0.22, 2.4), (math.cos(a) * 0.8, math.sin(a) * 0.8, 2.3), W, rotation=(math.sin(a) * 0.22, -math.cos(a) * 0.22, 0))
            paint.paint(leg, "iron", (0.7, 0.68, 0.66), 1.2)
        bowl = lib.cone("Bowl", 0.7, 1.0, (0, 0, 3.7), W, vertices=10, radius_top=1.55)
        paint.paint(bevel(bowl, 0.05, 1), "iron", (0.72, 0.7, 0.68), 1.4)
        rim = lib.cylinder("Rim", 1.62, 0.2, (0, 0, 4.2), W, vertices=10)
        paint.paint(rim, "iron", (0.85, 0.8, 0.74), 1.2)
        ash = lib.cylinder("Ash", 1.45, 0.12, (0, 0, 4.24), W, vertices=10)
        paint.paint(ash, None, (0.16, 0.13, 0.12))
        for i in range(9):
            a = i * 2.4
            r = 0.36 * math.sqrt(i)
            paint.glow(lib.sphere(f"Coal{i}", rnd.uniform(0.2, 0.3), (math.cos(a) * r, math.sin(a) * r, 4.36), W, segments=6), T["glow"])
    else:
        # a crystal cart: a wooden mine cart heaped with crystals on a short length of rail
        for y in (-1.0, 1.0):
            paint.paint(lib.box(f"Rail{y}", (7.5, 0.22, 0.22), (0, y, 0.33), W), "iron", (0.8, 0.8, 0.86), 1.4)
        for i in range(5):
            paint.paint(lib.box(f"Tie{i}", (0.6, 2.8, 0.22), (-3.0 + i * 1.5, 0, 0.11), W), "wood_dark", (0.85, 0.82, 0.9), 1.4)
        tub = lib.box("Tub", (3.6, 2.4, 1.6), (0, 0, 1.75), W)
        paint.paint(bevel(tub, 0.08, 1), "wood", (0.82, 0.74, 0.78), 1.6)
        for x in (-1.85, 1.85):
            paint.paint(lib.box(f"Band{x}", (0.14, 2.5, 1.7), (x, 0, 1.75), W), "iron", (0.75, 0.75, 0.82), 1.2)
        for y in (-1.25, 1.25):
            paint.paint(lib.box(f"LipX{y}", (3.8, 0.16, 0.18), (0, y, 2.6), W), "iron", (0.8, 0.8, 0.86), 1.2)
        for x in (-1.85, 1.85):
            paint.paint(lib.box(f"LipY{x}", (0.16, 2.6, 0.18), (x, 0, 2.6), W), "iron", (0.8, 0.8, 0.86), 1.2)
        heap = lib.sphere("Heap", 1.0, (0, 0, 2.35), W, segments=8)
        heap.scale = (1.6, 1.05, 0.5)
        paint.paint(heap, "crystal", (0.75, 0.85, 0.95), 2.0)
        for x in (-1.2, 1.2):
            for y in (-1.0, 1.0):
                wheel = lib.cylinder(f"Wheel{x}{y}", 0.55, 0.26, (x, y, 0.95), W, vertices=10, rotation=(math.pi / 2, 0, 0))
                paint.paint(wheel, "iron", (0.62, 0.62, 0.68), 1.0)
        for i in range(7):
            shard((rnd.uniform(-1.2, 1.2), rnd.uniform(-0.7, 0.7), 2.5), rnd.uniform(1.0, 2.0), rnd.uniform(0.3, 0.5),
                  (rnd.uniform(-0.45, 0.45), rnd.uniform(-0.45, 0.45)), glow=(i % 3 == 0))
        rubble(3, 3.6, 1.8, kind="cap")
elif piece == "face":
    # the wall itself, from below the ground up to just under the rim
    course_wall(12, 1.3, lambda x: 4.75, z0=-1.5, big=1.6)
    # the rim: a walk of flagstones lying on top, from a little in front of the wall to 5.2 studs behind it.
    # Terrain cannot stand upright: raised ground only reaches its full height 4 studs behind its edge (measured
    # in the terrain lab), so the rim covers that bevel and the raised floor ends in stone, not in a sloping lawn.
    for row, (y0, y1) in enumerate(((-0.95, 1.3), (1.3, 5.2))):
        x = -6.0 - (rnd.uniform(0.8, 1.6) if row else 0.0)
        while x < 6.0:
            w = rnd.uniform(2.4, 3.6)
            left, right = max(x, -6.0), min(x + w, 6.0)
            if right - left > 0.5:
                block((right - left - 0.05, y1 - y0 - 0.05, 0.55), ((left + right) / 2, (y0 + y1) / 2, 4.87 + rnd.uniform(-0.02, 0.02)),
                      "cap" if theme == "magma" else "stone", round_=0.08)
            x += w
    if theme == "forest":
        moss((rnd.uniform(-4, 4), 0.2, 5.15), (2.6, 1.6, 0.22))
        moss((rnd.uniform(-5, 5), -0.75, 2.4), (1.8, 0.5, 0.5))
    elif theme == "magma":
        seam((rnd.uniform(-3.5, 3.5), -0.69, rnd.uniform(3.2, 4.2)), rnd.uniform(2.2, 3.0))
    else:
        shard((rnd.uniform(-4, 4), -0.5, 5.0), rnd.uniform(1.2, 1.9), 0.38, (rnd.uniform(-0.2, 0.2), -0.25), glow=True)
elif piece == "stairs":
    # A flight that runs ALONG a retaining wall, in front of its face (6A: stairs run along a wall). The wall goes on
    # behind it unbroken; the top step arrives level with the wall's rim. Five steps from 5 down to 1, each 1.3 long
    # and 2.8 deep, an outer cheek, a newel at the foot. The origin is on the wall's line, at the middle of the flight.
    steps, rise, run, depth = 5, 1.0, 1.3, 2.8
    y_mid = -0.65 - depth / 2
    for i in range(steps):
        top = 5.0 - i * rise
        x = -2.6 + i * run
        if PLAIN:       # courses of stones up to the step, not one tall column
            z = -1.5
            while z < top - 0.15:
                h = min(1.08, top - 0.12 - z)
                block((run + 0.03, depth, h), (x + (0.0), y_mid, z + h / 2), round_=0.09)
                z += h + 0.02
        else:
            block((run + 0.04, depth, top + 1.5), (x, y_mid, (top - 1.5) / 2), round_=0.08)
        if theme != "forest" or PLAIN:
            # a paler tread on each step, so the stairs read as stairs on a dark map
            if PLAIN:
                t = bevel(lib.box(f"Tread{i}", (run + 0.02, depth + 0.02, 0.3), (x + 0.05, y_mid, top - 0.03), W), 0.08, 1)
                shapes.tone(t, ({"forest": (0.80, 0.75, 0.63), "magma": (0.56, 0.51, 0.50),
                                                                                  "crystal": (0.68, 0.61, 0.82)}[theme]), 0.05)
            else:
                block((run - 0.1, depth - 0.1, 0.14), (x, y_mid, top + 0.05), "cap", round_=0.03)
        # the outer cheek steps down with the flight
        if PLAIN:
            z, k = -1.5, i
            while z < top + 0.3:
                h = min(1.0 if k % 2 else 1.3, top + 0.35 - z)
                if h > 0.15:
                    block((run + 0.05, 0.6, h), (x, -0.65 - depth - 0.22, z + h / 2), round_=0.09)
                z += h + 0.02
                k += 1
            block((run + 0.12, 0.8, 0.3), (x, -0.65 - depth - 0.22, top + 0.48), "cap" if theme != "forest" else "stone", round_=0.08)
        else:
            block((run + 0.06, 0.55, top + 2.1), (x, -0.65 - depth - 0.22, (top + 0.6 - 1.5) / 2), "cap" if theme == "magma" else "stone", round_=0.08)
    if PLAIN:
        block((1.1, 1.1, 1.8), (-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, -0.6), round_=0.12)
        block((1.1, 1.1, 1.7), (-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, 1.15), round_=0.12)
        block((1.35, 1.35, 0.3), (-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, 2.1), "cap" if theme != "forest" else "stone", round_=0.08)
    else:
        block((1.1, 1.1, 2.2), (-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, 1.1), round_=0.12)   # newel at the foot
    if PLAIN and T["glow"]:
        lamp((-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, 2.2), 0.5)
    elif T["glow"]:
        paint.glow(lib.box("Lamp", (0.6, 0.6, 0.6), (-2.6 + steps * run - 0.1, -0.65 - depth - 0.1, 2.5), W, rotation=(0, 0, math.pi / 4)), T["glow"])
    if theme == "forest":
        moss((-2.4, -0.65 - depth - 0.2, 5.7), (1.2, 0.7, 0.2))
elif piece == "tower":
    # The map's landmark (Lemp's map audit, 2026-11-24: "one taller, root-wrapped keep tower that reads from the
    # spawn"): a square keep tower, broken from 21 high at its back-left corner down to 12 at its front-right, a door
    # in its front, slits, merlons on the high corner, and an old tree that grew up inside it: its crown over the top,
    # its roots over the broken walls and down their faces into the ground. 9 x 9 at the foot.
    import bpy
    from mathutils import Vector

    s, t = 4.5, 1.5            # half the outer size, wall thickness

    def top_at(x, y):
        h = 21.0 - 0.5 * (x + s) - 0.44 * (s - y)
        if y < 0 and 0.4 < x < 2.8:
            h -= 1.6               # a bite out of the front wall
        return h

    def gap_front(x, z):
        return (abs(x) < 1.35 and z < 4.9) or (-3.0 < x < -2.1 and 9.0 < z < 11.4)

    def gap_back(x, z):
        return 1.5 < x < 2.4 and 8.0 < z < 10.4

    def gap_left(y, z):
        return -0.45 < y < 0.45 and 12.0 < z < 14.6

    def tube(name, points, r0, r1, kind):
        """a tapering bent tube through `points` (roots, the trunk, branches)"""
        if PLAIN:       # one round ridged root with no joints
            import foliage as F
            F.setup(rnd, 11)
            pts = []
            for a, b in zip(points, points[1:]):
                pts += [tuple(Vector(a).lerp(Vector(b), t)) for t in (0, 0.5)]
            pts.append(points[-1])
            soft = [pts[0]] + [tuple((Vector(p) * 2 + Vector(q) + Vector(r)) / 4) for q, p, r in zip(pts, pts[1:], pts[2:])] + [pts[-1]]
            m = len(soft) - 1
            shapes.tone(F.tube(soft, [(r0 + (r1 - r0) * i / m) * rnd.uniform(0.92, 1.12) for i in range(m + 1)], ring=9, ridges=3, ridge_depth=0.10), (0.42, 0.29, 0.19), 0.05)
            return
        n = len(points) - 1
        for i in range(n):
            a, b = Vector(points[i]), Vector(points[i + 1])
            ra, rb = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
            c = lib.cone(f"{name}{i}", ra, (b - a).length + ra * 0.6, tuple((a + b) / 2), W, vertices=7, radius_top=rb)
            c.rotation_mode = "QUATERNION"
            c.rotation_quaternion = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
            paint.paint(c, kind[0], kind[1], kind[2])

    # the footing course, then the four walls in courses (front and back run along X, the sides between them)
    for x, y, w, d in ((0, -s, 2 * s + 0.8, 0.8), (0, s, 2 * s + 0.8, 0.8), (-s, 0, 0.8, 2 * s), (s, 0, 0.8, 2 * s)):
        block((w, d, 0.8), (x, y, 0.4), round_=0.1)
    course_wall(2 * s, t, lambda x: top_at(x, -s), y=-s + t / 2, gap=gap_front, big=1.15)
    course_wall(2 * s, t, lambda x: top_at(x, s), y=s - t / 2, gap=gap_back, big=1.15)
    # the side walls: built along X like the others, then turned a quarter round about the tower's axis
    before = set(bpy.context.scene.objects)
    for side in (-1, 1):
        course_wall(2 * s - 2 * t, t, lambda y, side=side: top_at(side * (s - t / 2), y), y=0, big=1.15,
                    gap=(lambda y, z: gap_left(y, z)) if side < 0 else None)
        for o in set(bpy.context.scene.objects) - before:
            if "_side" not in o:
                o["_side"] = side
        before = set(bpy.context.scene.objects)
    for o in bpy.context.scene.objects:
        side = o.get("_side")
        if side is not None:
            # a quarter turn (not a mirror, which would turn the faces inside out): x along the wall becomes y, and
            # the wall stands at x = side * (s - t/2)
            for v in o.data.vertices:
                x, y = v.co.x + o.location.x, v.co.y + o.location.y
                v.co.x, v.co.y = side * (s - t / 2) - y - o.location.x, x - o.location.y
    # a lintel over the door, a sill under the front slit
    block((3.6, 1.7, 0.9), (0, -s + t / 2, 5.35), round_=0.12)
    block((1.6, 1.7, 0.4), (-2.55, -s + t / 2, 8.8), round_=0.08)
    # merlons along the high corner: back wall from the left, left wall from the back
    for i, x in enumerate((-3.6, -1.4)):
        block((1.3, 1.6, 1.1), (x, s - t / 2, top_at(x, s) + (0.0 if PLAIN else 0.5)), round_=0.1)
    block((1.6, 1.3, 1.1), (-s + t / 2, 1.6, top_at(-s, 1.6) + (0.0 if PLAIN else 0.5)), round_=0.1)
    # the fallen stones of the broken corner, and a few at the foot all round
    for i in range(6):
        r = rnd.uniform(0.5, 0.95)
        block((r * 2.0, r * 1.5, r), (rnd.uniform(2.5, 6.8), rnd.uniform(-6.8, -2.0), r * 0.42), turn=rnd.uniform(0, 3),
              tilt=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)), round_=0.12)
    rubble(5, 6.0, 1.2, y0=6.0)
    # the tree inside: it grew out through the broken front-right corner, so the keep's high corner with its merlons
    # stays clear; a trunk that leans that way, three limbs, a crown in four clumps
    bark = ("bark", (0.72, 0.64, 0.56), 2.0)
    tube("Trunk", [(0, 0.6, 0.0), (0.4, 0.4, 5.5), (1.0, -0.2, 10.5), (2.1, -1.2, 14.5)], 1.6, 1.0, bark)
    for k, end in enumerate(((5.4, -3.4, 18.2), (2.6, -4.6, 19.0), (4.2, 0.6, 18.8))):
        tube(f"Limb{k}", [(2.0, -1.1, 14.0), ((2.0 + end[0]) / 2, (-1.1 + end[1]) / 2, 16.8), end], 0.8, 0.38, bark)
    # (the crown in lobed clumps with painted light and shadow bands, like the map's trees: tree_painted.py)
    import foliage
    foliage.setup(rnd, 11)
    crown = ((5.0, -3.2, 19.4, 3.3), (2.2, -4.2, 20.0, 3.0), (4.4, 0.6, 19.9, 3.1), (1.8, -1.2, 20.6, 3.0), (3.5, -1.8, 21.8, 3.5))
    for k, (x, y, z, r) in enumerate(crown if PLAIN else ((5.2, -3.6, 19.8, 3.0), (2.4, -4.8, 20.6, 2.7), (4.6, 0.8, 20.4, 2.8),
                                      (3.6, -1.8, 22.4, 3.1))):
        foliage.leaves(foliage.clump((x, y, z), (r * 1.05, r, r * 0.75), lobes=14), 0.5 + 0.15 * k,
                       (1.05, 1.1, 0.72), (0.52, 0.72, 0.66))
    # roots: from the trunk over the broken walls, down the outer faces (hugging the stone) and spreading into the
    # ground at the foot
    face = s + 0.22
    for k, pts in enumerate((
            [(1.6, -0.6, 11.5), (3.4, -2.6, 12.2), (face, -3.3, 11.4), (face, -3.0, 7.0), (face, -3.6, 3.0), (face + 0.6, -4.2, 0.4)],
            [(0.6, 0.4, 13.0), (-1.4, 1.8, 14.8), (-face, 2.4, 14.6), (-face, 2.0, 9.5), (-face, 2.8, 4.0), (-face - 0.6, 3.2, 0.4)],
            [(1.2, 0.6, 12.5), (1.8, 2.8, 14.4), (2.2, face, 14.2), (2.6, face, 8.5), (1.8, face, 3.6), (2.2, face + 0.6, 0.4)],
            [(1.4, -1.0, 10.0), (-0.4, -2.8, 10.2), (-1.2, -face, 9.6), (-1.4, -face, 6.6), (-1.2, -face, 1.6)],
            [(2.6, -1.8, 12.8), (face, -0.2, 12.6), (face, 1.4, 8.0), (face, 0.8, 3.4), (face + 0.6, 1.4, 0.4)])):
        tube(f"Root{k}", pts, 0.62, 0.3, bark)
        fx, fy, _ = pts[-1]
        for j, (dx, dy) in enumerate(((0.9, 0.5), (-0.4, 1.0))):
            tip = (fx + (1.2 if fx > 0 else -1.2) * abs(dx), fy + (1.2 if fy > 0 else -1.2) * abs(dy), 0.05)
            tube(f"Foot{k}_{j}", [(fx, fy, 0.5), tip], 0.32, 0.12, bark)
    # moss on the broken tops
    theme_touches([(-3.4, s - t / 2, top_at(-3.4, s) + 0.1), (3.6, -s + t / 2, top_at(3.6, -s) + 0.1),
                   (-s + t / 2, -2.0, top_at(-s, -2.0) + 0.1), (s - t / 2, 2.4, top_at(s, 2.4) + 0.1)], front=0.75)
elif piece == "pad":
    # A build spot you can recognise (research briefs: "valid ground must be obvious on a phone"; Lemp's map audit:
    # "a recognizable build position"): a round of flat flagstones 7 across, lying on the ground, a defender's
    # footprint. Nothing stands up from it (it blocks nothing, it only says "a defender goes here").
    paver = "cap" if theme == "magma" else "stone"
    block((2.9, 2.9, 0.16), (0, 0, 0.08), paver, turn=0.4, round_=0.05)
    for k in range(8):
        a = k / 8 * math.pi * 2 + rnd.uniform(-0.04, 0.04)
        r = 2.6 + rnd.uniform(-0.06, 0.06)
        block((2.05, 1.6, 0.14), (math.cos(a) * r, math.sin(a) * r, 0.07), paver, turn=a + math.pi / 2, round_=0.05)
    if theme == "forest":
        for k in range(3):
            a = k / 3 * math.pi * 2 + 0.5
            moss((math.cos(a) * 3.3, math.sin(a) * 3.3, 0.16), (0.9, 0.6, 0.12))
    elif theme == "crystal":
        shard((3.2, -1.0, 0.0), 0.9, 0.22, (0.2, 0.1), glow=True)
elif piece == "flags":
    # A footpath of flat stones (4 along X, 3 wide), laid in a row along a route (MapLayouts.Paths with Stones). Painted
    # earth beside the road merged with the road's own verge; light stones on the grass read as a path at once.
    paver = "cap" if theme == "magma" else "stone"
    for k, (x, y, w, d) in enumerate(((-1.0, -0.72, 1.75, 1.3), (1.0, -0.62, 1.6, 1.4), (-0.9, 0.72, 1.6, 1.35),
                                      (1.05, 0.68, 1.7, 1.25))):
        block((w + rnd.uniform(-0.12, 0.12), d + rnd.uniform(-0.1, 0.1), 0.13),
              (x + rnd.uniform(-0.08, 0.08), y + rnd.uniform(-0.06, 0.06), 0.065), paver, turn=rnd.uniform(-0.12, 0.12), round_=0.05)
elif piece == "furnace":
    # Magma's landmark (Lemp's map audit, 2026-11-24: "give one court a large furnace mouth with a visible lava
    # feed"): a squat basalt furnace 12 wide and 9 deep, a big arched mouth glowing in its front, iron bands, a
    # round chimney at the back left with an iron cap, and an iron trough that carries the molten slag out of the
    # mouth and away (the court's lava run continues it into the river). Front -Y; about 16 high to the chimney top.
    hw, hd, h = 6.0, 4.5, 7.5
    # the body: courses of big stones, a mouth cut in the front, a battered top course
    course_wall(2 * hw, 1.6, lambda x: h, y=-hd + 0.8, gap=lambda x, z: abs(x) < 2.6 and z < 2.6 + 2.0 * math.sqrt(max(0.0, 1 - (x / 2.6) ** 2)), big=1.3)
    course_wall(2 * hw, 1.6, lambda x: h, y=hd - 0.8, big=1.3)
    for side in (-1, 1):
        for k in range(4):
            block((1.6, 2 * hd - 3.2, 1.9), (side * (hw - 0.8), 0, 0.95 + k * 1.9), round_=0.12)
    block((2 * hw - 2.6, 2 * hd - 2.6, 0.9), (0, 0, h - 0.45), round_=0.14)      # the roof slab
    block((2 * hw + 0.6, 2 * hd + 0.6, 0.6), (0, 0, 0.3), round_=0.12)           # the plinth
    # the mouth: an arch of wedge stones over the opening, its inside glowing
    n, radius = 9, 2.85
    for k in range(n):
        a = math.pi * (k + 0.5) / n
        block((1.15, 1.9, 1.0), (radius * math.cos(a), -hd + 0.6, 2.6 + radius * 0.75 * math.sin(a)),
              tilt=(0, -(a - math.pi / 2) * 0.9), round_=0.1)
    paint.glow(lib.box("Mouth", (4.8, 0.3, 4.2), (0, -hd + 1.9, 2.3), W), T["glow"])
    paint.glow(lib.box("Coals", (4.4, 2.4, 0.5), (0, -hd + 2.4, 0.85), W), (1.0, 0.62, 0.2))
    # iron bands round the body
    for z in (2.2, 5.6):
        for y in (-hd - 0.02, hd + 0.02):
            block((2 * hw + 0.1, 0.18, 0.35), (0, y, z), "trim", round_=0.03)
    # the chimney: a round stack of stone rings at the back left, an iron cap with a faint glow under it
    for k in range(6):
        ring = lib.cylinder(f"Stack{k}", 1.6 - k * 0.06, 1.25, (-hw + 2.4, hd - 2.2, h + 0.6 + k * 1.25), W, vertices=12)
        stone(bevel(ring, 0.08, 1), "stone", rnd.uniform(0.9, 1.05))
    cap = lib.cylinder("Cap", 1.9, 0.35, (-hw + 2.4, hd - 2.2, h + 8.3), W, vertices=12)
    paint.paint(bevel(cap, 0.06, 1), "iron", (0.75, 0.72, 0.7), 1.2)
    paint.glow(lib.cylinder("Flue", 1.2, 0.2, (-hw + 2.4, hd - 2.2, h + 8.05), W, vertices=12), T["glow"])
    # the slag trough out of the mouth: iron sides, glowing slag in it, 8 long
    for side in (-1, 1):
        block((0.3, 8.2, 0.7), (side * 1.25, -hd - 4.0, 0.35), "trim", round_=0.04)
    block((2.8, 8.2, 0.25), (0, -hd - 4.0, 0.12), "trim", round_=0.03)
    # (the slag in lumps, the lava's own orange: one long glowing strip read as a yellow plank in the first film)
    for k in range(5):
        paint.glow(lib.box(f"Slag{k}", (1.9 - 0.2 * (k % 2), 1.35, 0.12), (rnd.uniform(-0.15, 0.15), -hd - 0.9 - k * 1.6, 0.42), W),
                   (1.0, 0.4, 0.1))
    rubble(5, 6.5, 1.0, y0=-hd - 1.4)
    theme_touches([(-4.0, -hd, h - 0.6), (4.2, -hd, h - 1.0), (0.0, -hd, h - 0.4)])
elif piece == "hoist":
    # The mine's loading hoist (Lemp's map audit: "make one terrace a recognizable loading platform ... add one
    # timber hoist"): two leaning timber posts and a beam that reaches out over the platform's edge (-Y), a pulley
    # at the beam's end, a rope with a crate of crystals hanging from it, a winch drum with a crank at the posts'
    # foot. About 9 high, reaching 4.5 out.
    timber = ("wood_dark", (1.15, 1.05, 1.0), 1.6)

    def beam(name, a, b, w=0.55):
        """a squared timber from a to b, built vertex by vertex (no object rotation to go wrong)"""
        import bmesh
        import bpy
        from mathutils import Vector
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized() * (w / 2)
        v = d.cross(u).normalized() * (w / 2)
        bm = bmesh.new()
        corners = [bm.verts.new(p + su * u + sv * v) for p in (a, b) for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
            bm.faces.new([corners[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return paint.paint(bevel(obj, 0.05, 1), *timber)

    for side in (-1, 1):
        beam(f"Post{side}", (side * 1.6, 1.0, 0.0), (side * 1.1, 0.4, 8.2), 0.7)
        beam(f"Brace{side}", (side * 1.6, 2.6, 0.0), (side * 1.25, 0.9, 5.0), 0.45)
        block((1.3, 1.3, 0.5), (side * 1.6, 1.0, 0.25), round_=0.08)                    # stone footings
    beam("Cross", (-1.5, 0.45, 7.6), (1.5, 0.45, 7.6), 0.55)
    beam("Jib", (0.0, 1.4, 8.1), (0.0, -4.6, 8.4), 0.6)                                  # the beam over the edge
    beam("Strut", (0.0, 0.5, 5.6), (0.0, -2.6, 8.2), 0.4)
    wheel = lib.cylinder("Pulley", 0.55, 0.3, (0.0, -4.3, 7.75), W, vertices=12, rotation=(0, math.pi / 2, 0))
    paint.paint(wheel, "iron", (0.8, 0.8, 0.86), 1.2)
    paint.paint(lib.cylinder("Rope", 0.07, 3.6, (0.0, -4.85, 5.75), W, vertices=6), "cloth", (0.85, 0.75, 0.6), 1.0)
    if PLAIN:
        shapes.rope([(0.0, 1.9, 1.9), (0.0, 0.95, 7.4), (0.0, -4.3, 8.32)], 0.08)
        shapes.coil((0.0, 1.9, 1.3), 0.62, 5, 0.09, axis="x")
        shapes.coil((0.0, -4.3, 7.75), 0.5, 1, 0.1, axis="x")
    else:
      paint.paint(lib.cylinder("Rope2", 0.07, 6.2, (0.0, -1.2, 4.6), W, vertices=6,
                             rotation=(math.atan2(3.1, 6.2), 0, 0)), "cloth", (0.85, 0.75, 0.6), 1.0)
    crate = lib.box("Crate", (1.9, 1.7, 1.4), (0.0, -4.85, 3.3), W)
    paint.paint(bevel(crate, 0.06, 1), "wood", (0.9, 0.82, 0.86), 1.4)
    for k in range(4):
        shard((rnd.uniform(-0.6, 0.6), -4.85 + rnd.uniform(-0.5, 0.5), 4.0), rnd.uniform(0.8, 1.4), rnd.uniform(0.25, 0.4),
              (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4)), glow=(k == 0))
    drum = lib.cylinder("Drum", 0.6, 2.4, (0.0, 1.9, 1.3), W, vertices=12, rotation=(0, math.pi / 2, 0))
    paint.paint(bevel(drum, 0.05, 1), "wood", (0.95, 0.85, 0.8), 1.4)
    for side in (-1, 1):
        block((0.4, 0.9, 1.6), (side * 1.35, 1.9, 0.8), "trim", round_=0.05)
    beam("Crank", (1.55, 1.9, 1.3), (1.9, 1.9, 0.4), 0.18)
elif piece == "cliff":
    # (magma, map beauty rim round, 2026-12-10) a basalt cliff, about 24 long and 9 deep: broad hexagonal columns in
    # three terraces (front 5-6 high, middle 10-12, a crown of 15-17 over the left half), so it reads as stepped
    # ledges from the battle camera and as a broad, broken crown from every side. Painted in flat planes: violet-
    # charcoal sides, warm plum broken tops, pale ash on a few wide ledges. Two lava cracks zigzag down front joints.
    # (v1, an even grid of thin posts: 4.4, "a bundle of posts"; v2, three masses of thin columns in red-mottled
    # basalt: 4.8, "organ pipes", "muddy mottling"; this v3: 4.9, still "a bundle of posts", paint 4)
    SIDE, TOP, ASH = (0.25, 0.22, 0.29), (0.46, 0.35, 0.40), (0.62, 0.58, 0.55)
    def col(x, y, r, h, ash=False):
        global n_made
        n_made += 1
        k = rnd.uniform(0.88, 1.12)
        c = lib.cone(f"Col{n_made}", r, h, (x, y, h / 2 - 0.8), W, vertices=6, radius_top=r * 0.98)
        c.rotation_euler = (rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), rnd.uniform(0, 1))
        bevel(c, 0.16, 1)
        paint.paint(c, None, tuple(v * k for v in SIDE))
        n_made += 1
        t = lib.cone(f"Cap{n_made}", r * 0.99, 0.55, (x, y, h - 0.55), W, vertices=6, radius_top=r * 0.8)
        t.rotation_euler = (rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), rnd.uniform(0, 1))
        bevel(t, 0.12, 1)
        paint.paint(t, None, tuple(v * k for v in (ASH if ash else TOP)))
    rows = (  # y, terrace height by x
        (-3.4, lambda x: 5.2 + (1.2 if -8 < x < 2 else 0.0)),
        (-0.6, lambda x: 10.5 + (1.5 if x < 1 else -2.5 if x > 7 else 0.0)),
        (2.2, lambda x: (16.5 if -9 < x < 0.5 else 12.0 if x < 6 else 8.0)),
        (4.8, lambda x: (14.0 if -8 < x < -1 else 10.0 if x < 5 else 6.5)),
    )
    front = []
    for ri, (y, terrace) in enumerate(rows):
        x = -12.0 + rnd.uniform(0, 1.2)
        while x < 12.0:
            r = rnd.uniform(1.6, 2.3)
            h = terrace(x) * rnd.uniform(0.93, 1.05)
            # a notch: one gap in the crown and the middle terrace
            if ri >= 1 and 1.5 < x < 3.8:
                h *= 0.62
            col(x, y + rnd.uniform(-0.3, 0.3), r, h, ash=(ri == 0 and rnd.random() < 0.5) or (ri == 1 and rnd.random() < 0.25))
            if ri == 0:
                front.append((x, r))
            x += r * 1.68
    # talus tucked into the foot
    for i in range(9):
        x = rnd.uniform(-11.5, 11.5)
        sx, sy, sz = rnd.uniform(1.4, 2.6), rnd.uniform(1.2, 2.0), rnd.uniform(0.6, 1.1)
        n_made += 1
        t = lib.box(f"Talus{n_made}", (sx, sy, sz), (x, -5.4 + rnd.uniform(-0.4, 0.4), sz * 0.25), W,
                    rotation=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3)))
        bevel(t, 0.15, 1)
        paint.paint(t, None, tuple(v * rnd.uniform(0.9, 1.15) for v in SIDE))
    # lava cracks in two front joints (between neighbouring front columns), zigzagging down to the foot
    joints = [(front[i][0] + front[i][1] * 0.84) for i in range(len(front) - 1)]
    for jx in (joints[1], joints[3]) if len(joints) > 3 else joints[:2]:
        seam((jx, -3.4 - 1.5, 4.4), 4.2)
elif piece == "outcrop":
    # (forest, map beauty rim round, 2026-12-10) a mossy rock outcrop about 16 across: three big rounded boulders
    # stacked into one mass with a smaller one beside it, moss cushions on the tops, an old tree root over the stones,
    # ferny bushes at its foot. Judged alone 4.75 ("cobblestone wallpaper", "clipped topiary"); v2 in broad flat
    # planes with an angular rock and fern fans judged lower (4.1), so this one stays.
    def boulder(name, size, at, tilt=(0, 0), shade=1.0):
        b = lib.sphere(name, 1.0, at, W, segments=9)
        b.scale = size
        b.rotation_euler = (tilt[0], tilt[1], rnd.uniform(0, 3))
        bevel(b, 0.05, 1)
        return paint.paint(b, "t_moss_rock", (shade, shade, shade), 6.0)
    boulder("Big", (5.2, 4.2, 4.6), (0.0, 0.6, 2.4), (0.08, -0.05), 1.0)
    boulder("Left", (3.6, 3.2, 3.0), (-4.6, -0.4, 1.5), (0.1, 0.12), 0.92)
    boulder("Right", (3.2, 3.0, 3.6), (4.4, 1.0, 1.9), (-0.08, 0.1), 0.96)
    boulder("Low", (2.0, 1.8, 1.4), (6.8, -2.4, 0.6), (0.2, 0.0), 0.88)
    boulder("Back", (3.0, 2.6, 2.4), (-1.6, 3.8, 1.4), (0.0, 0.1), 0.9)
    for at, size in (((0.2, 0.4, 6.8), (5.0, 4.0, 0.5)), ((-4.4, -0.2, 4.3), (3.2, 2.6, 0.4)),
                     ((4.3, 1.0, 5.3), (2.8, 2.6, 0.4)), ((6.8, -2.4, 1.9), (1.6, 1.4, 0.3))):
        moss(at, size)
    # a root crawling over the big boulder and down into the ground
    pts = [(-2.6, -1.8, 0.0), (-2.4, -1.2, 3.2), (-1.0, -0.6, 5.6), (1.2, 0.0, 6.6), (3.0, 0.8, 5.8), (3.8, 1.2, 4.6)]
    for k in range(len(pts) - 1):
        a, b = pts[k], pts[k + 1]
        mid = tuple((a[i] + b[i]) / 2 for i in range(3))
        d = [b[i] - a[i] for i in range(3)]
        length = math.sqrt(sum(v * v for v in d))
        seg = lib.cylinder(f"Root{k}", 0.42 - k * 0.045, length + 0.3, mid, W, vertices=7,
                           rotation=(0, math.acos(max(-1, min(1, d[2] / length))), math.atan2(d[1], d[0])))
        paint.paint(seg, "bark", (0.9, 0.85, 0.78), 1.6)
    for i in range(6):
        x = rnd.uniform(-7.5, 7.5)
        bush = lib.sphere(f"Fern{i}", 1.0, (x, -3.6 + rnd.uniform(-0.6, 0.6), 0.5), W, segments=8)
        bush.scale = (rnd.uniform(1.1, 1.7), rnd.uniform(0.9, 1.3), rnd.uniform(0.7, 1.0))
        paint.paint(bush, "leaves", (0.78, 0.95, 0.7), 2.0)
    rubble(5, 7.5, 1.0, y0=-3.0)
else:
    raise SystemExit("unknown piece " + piece)

size = {"wall": 512, "arch": 512, "bridge": 512, "face": 512, "tower": 1024, "furnace": 1024, "hoist": 512, "cliff": 1024, "outcrop": 1024}.get(piece, 256)
if PLAIN:
    size = 1024
parts = paint.bake(f"mapkit_{piece}_{theme}", out[:-4] + "_paint.png", size)
print("TRIANGLES", lib.triangles(parts))
lib.export_fbx(out)
print("EXPORTED", out)
