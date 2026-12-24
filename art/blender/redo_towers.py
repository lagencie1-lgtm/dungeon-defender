"""Defenders, the beacon and the lava spires built again without a Tripo model (2026-12-24). Called by redo_props.py, which
hands over its helpers (box, timber, pole, ring, ball, lathe, pyramid_roof). Front is -Y, foot on z = 0, the live size."""
import math

from mathutils import Matrix, Vector

import foliage
import lib
import paint
import shapes as S

W = (1, 1, 1)
TAU = math.tau


def build(name, g):
    box, timber, pole, ring, ball, lathe, roof, rnd = (g[k] for k in ("box", "timber", "pole", "ring", "ball", "lathe", "pyramid_roof", "rnd"))
    foliage.setup(rnd, 11)
    IRON, GOLD = g["IRON"], g["GOLD"]

    def root(path, radii, c, n=9):
        return S.tone(foliage.tube(path, radii, ring=n, ridges=4, ridge_depth=0.07), c, 0.05)

    def leaf(at, size, c, lobes=9):
        return S.tone(foliage.clump(at, size, lobes=lobes, subdivisions=2, bump=0.36), c, 0.12)

    def disc(at, r, thick, c, face=-1, n=20, spread=0.0):
        """a coin that faces the front (face -1) or the back (1)"""
        o = lathe(((r, 0), (r, thick * 0.75), (r * 0.93, thick)), n, c, (0, 0, 0), spread)
        o.rotation_euler = (math.pi / 2 * (1 if face < 0 else -1), 0, 0)
        o.location = at
        return o

    def flag(x0, x1, z0, z1, y, c, tail=0.35):
        return S.cloth(x0, x1, z0, z1, y, folds=1.2, depth=0.06, thick=0.07, hem=lambda t: tail * (1 - abs(2 * t - 1)), c=c)

    if name.startswith("tower_barricade_root"):
        kind = name.replace("tower_barricade_root", "").strip("_") or "oak"
        look = {"oak": dict(log=(0.58, 0.38, 0.21), post=(0.44, 0.29, 0.18), root=(0.50, 0.36, 0.23), end=(0.86, 0.70, 0.46), leaf=(0.36, 0.60, 0.20), h=6.2),
                "ancientrootwall": dict(log=(0.62, 0.17, 0.22), post=(0.46, 0.11, 0.18), root=(0.86, 0.81, 0.74), end=(0.88, 0.74, 0.62), leaf=(0.96, 0.62, 0.72), h=5.7),
                "ironoakwall": dict(log=(0.44, 0.29, 0.19), post=(0.36, 0.24, 0.17), root=(0.56, 0.34, 0.24), end=(0.80, 0.62, 0.40), leaf=(0.38, 0.62, 0.22), h=6.2),
                "scrapworks": dict(log=(0.55, 0.38, 0.24), post=(0.40, 0.28, 0.19), root=(0.47, 0.33, 0.22), end=(0.80, 0.64, 0.42), leaf=None, h=6.2)}[kind]
        scrap = kind == "scrapworks"
        # the wall: a wide span of logs (or planks) held by stout pairs of posts
        rows = 4
        for i in range(rows):
            z = 0.72 + i * 1.3
            if scrap:
                for s in (-1, 1):
                    box((10.4 + rnd.uniform(-0.3, 0.3), 0.42, 1.2), (rnd.uniform(-0.1, 0.1), s * 0.5, z), look["log"], (0, rnd.uniform(-0.025, 0.025), 0), 0.08, 0.16)
            else:
                pole((-5.75 + rnd.uniform(-0.1, 0.1), 0, z), (5.75 + rnd.uniform(-0.1, 0.1), 0, z), 0.74, look["log"], verts=12)
                for s in (-1, 1):
                    o = lathe(((0.66, 0), (0.66, 0.06), (0.60, 0.09)), 12, look["end"])
                    o.rotation_euler = (0, s * math.pi / 2, 0)
                    o.location = (s * 5.84, 0, z)
        for s in (-1, 1):
            for y in (-1.25, 1.25):
                h = look["h"] + (0 if y < 0 else -0.35)
                x = s * 4.75
                if scrap:
                    timber((x, y, 0), (x + s * 0.12, y, h), 1.35, look["post"])
                else:
                    pole((x, y, 0), (x, y, h), 0.80, look["post"], 0.72, 10)
                S.tone(S.beam((x, y, h - 0.02), (x, y, h + 1.0), 0.92 if not scrap else 0.85, 0.05, 10 if not scrap else 4), look["end"] if kind != "ancientrootwall" else look["post"], 0.05)
                for z in (1.5, h - 0.8):
                    lathe(((0.80, z - 0.2), (0.93, z - 0.16), (0.93, z + 0.16), (0.80, z + 0.2)), 12, GOLD if kind in ("ancientrootwall", "ironoakwall") else IRON, (x, y, 0))
        # one great root at each end: it rises from the ground, sweeps over the wall and grips the ground behind
        for s in (-1, 1):
            for f in (-1, 1):
                root([(s * 3.5, f * 3.5, -0.2), (s * 3.25, f * 2.7, 0.5), (s * 2.85, f * 1.75, 1.7), (s * 2.75, f * 1.25, 3.3), (s * 3.1, f * 1.0, 4.8), (s * 3.3, f * 0.3, 5.9), (s * 3.3, -f * 0.2, 6.0)],
                     [0.32, 0.55, 0.72, 0.68, 0.62, 0.55, 0.5], look["root"], 10)
                # two short round toes that sink into the ground beside it
                for dx, dy, r in ((1.0, 0.55, 0.42), (-0.85, 0.6, 0.38)):
                    root([(s * 3.2, f * 2.2, 0.95), (s * (3.2 + dx * 0.6), f * (2.6 + dy * 0.5), 0.5), (s * (3.2 + dx), f * (3.0 + dy), -0.05), (s * (3.2 + dx * 1.15), f * (3.1 + dy), -0.35)],
                         [r * 1.25, r * 1.1, r * 0.8, r * 0.5], look["root"], 9)
        # the shield (or the cog) in the middle, front and back
        for f in (-1, 1):
            y, z = f * 0.78, 3.0
            if scrap:
                for i in range(5):      # one broad striped plate
                    box((0.98, 0.16, 2.5), (-1.96 + i * 0.98, y * 0.98, z), (0.90, 0.72, 0.20) if i % 2 else (0.32, 0.33, 0.38), r=0.03, spread=0.03)
                for i in range(8):
                    a = i / 8 * TAU
                    box((0.5, 0.36, 0.55), (math.cos(a) * 1.5, y + f * 0.22, z + math.sin(a) * 1.5), (0.34, 0.36, 0.42), (0, -a + math.pi / 2, 0), 0.06, 0.04)
                disc((0, y, z), 1.42, 0.46, (0.38, 0.40, 0.46), f, 24)
                disc((0, y + f * 0.4, z), 0.82, 0.3, (0.92, 0.52, 0.24), f, 18)
                ball((0, y + f * 0.7, z), 0.4, (1.0, 0.66, 0.34), (1, 0.6, 1))
            else:
                bright = (0.98, 0.78, 0.22) if kind != "oak" else (0.88, 0.66, 0.24)
                disc((0, y, z), 1.6, 0.34, bright, f, 24)
                disc((0, y + f * 0.26, z), 1.24, 0.16, look["post"] if kind != "oak" else (0.34, 0.50, 0.26), f, 24)
                disc((0, y + f * 0.38, z), 0.62, 0.16, bright, f, 18)
                ball((0, y + f * 0.52, z), 0.42, bright, (1, 0.6, 1))
                for i in range(8):
                    a = (i + 0.5) / 8 * TAU
                    ball((math.cos(a) * 1.42, y + f * 0.34, z + math.sin(a) * 1.42), 0.11, (1.0, 0.9, 0.55), seg=6)
        if look["leaf"]:                # a broken strip of broad leaves along the top
            if kind == "ancientrootwall":        # blossom: many small lobed heads in three pinks, and single flowers on them
                pinks = ((0.98, 0.66, 0.76), (0.93, 0.50, 0.64), (1.0, 0.80, 0.86))
                for i in range(15):
                    x = -2.35 + (i % 8) * 0.67 + rnd.uniform(-0.1, 0.1)
                    leaf((x, (-0.45 if i < 8 else 0.45) + rnd.uniform(-0.1, 0.1), 5.45 + rnd.uniform(-0.1, 0.3)), (0.62, 0.6, 0.55), pinks[i % 3], 14)
                for i, (x, y, z) in enumerate(((-1.9, -1.0, 5.45), (-0.5, -1.05, 5.75), (1.0, -1.0, 5.4), (2.1, -1.0, 5.7), (-1.2, 1.0, 5.6), (0.7, 1.05, 5.5), (1.9, 1.0, 5.6))):
                    f = -1 if y < 0 else 1
                    for k in range(5):
                        t = k / 5 * TAU
                        ball((x + math.cos(t) * 0.26, y, z + math.sin(t) * 0.26), 0.2, (1.0, 0.90, 0.93), (1, 0.4, 1), 8)
                    ball((x, y + f * 0.08, z), 0.13, (1.0, 0.78, 0.25), (1, 0.7, 1), 8)
            for x, w, up in () if kind == "ancientrootwall" else ((-2.0, 1.0, 0.0), (-0.75, 1.15, 0.28), (0.75, 1.05, 0.12), (1.95, 0.85, -0.05), (4.4, 0.85, -0.55), (-4.4, 0.8, -0.65)):
                leaf((x, rnd.uniform(-0.12, 0.12) if abs(x) < 4 else 0, 5.35 + up), (w, 1.15 if abs(x) < 4 else 0.7, 0.85), look["leaf"], 10)
        else:
            for i in range(4):
                box((0.36, 1.5, 0.22), (-2.1 + i * 1.4, 0, 5.42), IRON, r=0.05)

    elif name == "tower_storm_l1_scrapworks":
        steel, orange, copper, cream = (0.30, 0.31, 0.37), (0.93, 0.46, 0.16), (0.88, 0.50, 0.26), (0.93, 0.87, 0.74)
        ring(8, 0.4, 2.65, 0, 0.55, steel, 0.03, TAU / 16, 0.07, 0.05, 0.0, 1)
        ring(8, 0.4, 2.25, 0.5, 0.85, (0.40, 0.42, 0.49), 0.0, TAU / 16, 0.05, 0.03, 0.0, 1)
        for i in range(8):
            a = i / 8 * TAU
            pole((math.cos(a) * 2.35, math.sin(a) * 2.35, 0.5), (math.cos(a) * 2.35, math.sin(a) * 2.35, 0.72), 0.16, (0.72, 0.74, 0.78), verts=6)
        lathe(((1.72, 0.8), (1.66, 1.6), (1.4, 2.5), (1.25, 2.75)), 16, steel)
        for i in range(4):               # four broad armour plates with dark seams between them
            a = -math.pi / 2 - math.pi / 4 + i * math.pi / 2
            S.tone(S.wedge(a + 0.1, a + math.pi / 2 - 0.1, 1.2, 2.02, 0.95, 2.42, 0.12, 6, 0.36), orange, 0.04)
            for t in (0.2, math.pi / 2 - 0.2):
                for z, r in ((1.18, 1.98), (2.2, 1.74)):
                    ball((math.cos(a + t) * r, math.sin(a + t) * r, z), 0.1, (0.98, 0.84, 0.5), seg=6)
        bolt = [(0.12, 0.62), (-0.42, -0.08), (-0.06, -0.08), (-0.2, -0.66), (0.42, 0.12), (0.06, 0.12), (0.34, 0.62)]
        for f in (0, math.pi):
            o = S.slab([(x * 1.02, y * 1.02) for x, y in bolt], 0, 0.16, 0.02)
            o.matrix_world = Matrix.Rotation(f, 4, "Z") @ Matrix.Translation((0, -1.80, 1.68)) @ Matrix.Rotation(math.pi / 2 - 0.24, 4, "X")
            paint.paint(o, None, (0.72, 0.46, 1.0))
        # the insulator: three cream ceramic skirts
        prof = [(1.15, 2.7)]
        for k in range(3):
            z, r = 2.75 + k * 0.32, 1.12 - k * 0.14
            prof += [(r, z), (r + 0.06, z + 0.09), (r - 0.24, z + 0.26), (r - 0.24, z + 0.31)]
        prof += [(0.5, 3.75), (0.42, 3.85)]
        lathe(prof, 18, cream)
        for s in (-1, 1):                # two copper horns round the spark
            o = S.pipe([(s * 0.5, 0, 2.98), (s * 1.05, 0, 3.0), (s * 1.5, 0, 3.22), (s * 1.74, 0, 3.7), (s * 1.70, 0, 4.2), (s * 1.42, 0, 4.58), (s * 1.05, 0, 4.72)], [0.30, 0.31, 0.31, 0.30, 0.28, 0.26, 0.23])
            S.tone(o, copper, 0.0)
            ball((s * 1.0, 0, 4.76), 0.40, (0.98, 0.62, 0.34), seg=12)
            lathe(((0.36, 0), (0.42, 0.05), (0.42, 0.2), (0.36, 0.25)), 12, steel, (s * 1.58, 0, 3.45))
        S.crystal((0, 0, 3.75), 1.25, 0.36, (0, 0), 0.3, (0.80, 0.52, 1.0))
        for k, (a, l) in enumerate(((0.9, 0.7), (-0.9, 0.7))):
            S.crystal((0, 0, 4.35), l, 0.15, (0, a), k, (0.90, 0.70, 1.0), 5)

    elif name == "tower_frost_l1_winterheart":
        stone, pale, rasp, gold, snow = (0.62, 0.60, 0.76), (0.74, 0.72, 0.86), (0.74, 0.10, 0.27), (0.92, 0.70, 0.30), (0.94, 0.96, 1.0)
        ring(12, 0.5, 3.75, 0, 0.72, stone, 0.05, 0.1, 0.1, 0.10, 0.08)
        ring(10, 0.5, 3.15, 0.68, 1.25, pale, 0.05, 0.3, 0.1, 0.08, 0.05)
        for k in range(3):
            ring(10, 1.2, 2.55 - k * 0.12, 1.2 + k * 1.05, 2.28 + k * 1.05, pale if k % 2 else stone, 0.03, k * 0.31, 0.08, 0.10, 0.03)
        for z, r in ((1.75, 2.72), (4.15, 2.42)):
            lathe(((r - 0.2, z - 0.2), (r, z - 0.17), (r, z + 0.17), (r - 0.2, z + 0.2)), 24, gold)
        ring(10, 0.4, 2.85, 4.4, 5.1, stone, 0.04, 0.2, 0.1, 0.08, 0.03)
        for a0 in (0, math.pi / 2, math.pi, -math.pi / 2):        # raspberry cloth between the gold bands
            wide = 0.55 if a0 == -math.pi / 2 else 0.34
            S.tone(S.wedge(a0 - wide, a0 + wide, 2.2, 2.66, 1.35 if a0 == -math.pi / 2 else 1.95, 4.45, 0.05, 6, 0.10), rasp, 0.03)
        y = -2.72
        for i in range(3):               # one big white snowflake on the banner
            a = i * math.pi / 3 + math.pi / 6
            d = Vector((math.cos(a), 0, math.sin(a)))
            c = Vector((0, y, 3.0))
            S.tone(S.beam(c - d * 0.95, c + d * 0.95, 0.10, square=True), snow, 0.0)
            for s in (-1, 1):
                for t in (-0.6, 0.6):
                    e = Vector((math.cos(a + t), 0, math.sin(a + t)))
                    S.tone(S.beam(c + d * s * 0.5, c + d * s * 0.5 + e * s * 0.4, 0.075, square=True), snow, 0.0)
        S.drape((0, 0, 5.12), (6.0, 6.0), 0.65, snow, 4)          # one smooth snow cap with a few overhangs
        S.crystal((0, 0, 4.95), 4.85, 1.18, (0.02, -0.03), 0.4, (0.93, 0.46, 0.76))
        for a, h, k in ((0.5, 2.5, 0.62), (2.4, 2.9, 0.68), (3.9, 2.1, 0.55), (5.3, 2.6, 0.6)):
            S.crystal((math.cos(a) * 1.0, math.sin(a) * 1.0, 4.95), h, k, (-math.sin(a) * 0.36, math.cos(a) * 0.36), a, (0.80, 0.50, 0.92) if k > 0.6 else (0.96, 0.58, 0.80))

    elif name == "tower_ballista_l3_scrapworks":
        wood, light, iron, red, cream, copper = (0.62, 0.44, 0.27), (0.78, 0.60, 0.38), (0.27, 0.28, 0.33), (0.80, 0.15, 0.13), (0.95, 0.88, 0.74), (0.92, 0.50, 0.22)
        ring(12, 0.5, 3.3, 0, 0.6, (0.58, 0.54, 0.50), 0.04, 0.1, 0.09, 0.10, 0.06)
        ring(14, 1.2, 2.72, 0.55, 3.05, light, 0.02, 0.05, 0.06, 0.12, 0.02, 1)
        for z in (0.95, 2.72):
            lathe(((2.65, z - 0.16), (2.86, z - 0.13), (2.86, z + 0.13), (2.65, z + 0.16)), 28, iron)
        ring(12, 0.3, 3.0, 3.0, 3.38, wood, 0.02, 0.2, 0.06, 0.08, 0.0)
        for i in range(8):               # the parapet
            a = (i + 0.5) / 8 * TAU
            S.tone(S.wedge(a - 0.24, a + 0.24, 2.52, 3.05, 3.35, 4.0, 0.08, 2), light if i % 2 else copper, 0.06)
        for a in (0, math.pi):           # a red and cream banner on the front and the back
            for k in range(4):
                b = a - math.pi / 2 - 0.40 + k * 0.2
                S.tone(S.wedge(b, b + 0.2, 2.6, 2.95, 1.12 + (0.22 if k in (1, 2) else 0.0), 3.1, 0.02, 2), red if k % 2 else cream, 0.02)
        for s in (-1, 1):                # one big cog on each flank
            o = lathe(((0.62, 0), (0.62, 0.22), (0.5, 0.26)), 18, iron)
            o.rotation_euler = (0, s * math.pi / 2, 0)
            o.location = (s * 2.72, 0, 1.85)
            for i in range(8):
                a = i / 8 * TAU
                box((0.24, 0.26, 0.26), (s * 2.84, math.cos(a) * 0.68, 1.85 + math.sin(a) * 0.68), iron, (a, 0, 0), 0.04, 0.0)
            ball((s * 2.98, 0, 1.85), 0.24, copper, (0.6, 1, 1))
        for s, z, y0 in ((-1, 4.45, 0.35), (1, 5.35, 0.0)):       # two crossbows, one higher than the other
            x = s * 1.18
            pole((x, 0.3, 3.3), (x, 0.3, z - 0.1), 0.36, wood, 0.28, 8)
            lathe(((0.55, 3.35), (0.55, 3.6), (0.4, 3.7)), 12, iron, (x, 0.3, 0))
            up = 0.12
            box((0.55, 3.7, 0.42), (x, y0 - 0.35, z + 0.1), wood, (-up, 0, 0), 0.08, 0.0)
            front = y0 - 1.75
            for d in (-1, 1):            # thick dark limbs
                S.tone(foliage.tube([(x, front, z + 0.42), (x + d * 0.6, front + 0.08, z + 0.46), (x + d * 1.1, front + 0.4, z + 0.48), (x + d * 1.42, front + 0.95, z + 0.46)],
                                    [0.27, 0.25, 0.20, 0.12], ring=8, ridges=1, ridge_depth=0.0), iron, 0.0)
                S.tone(S.beam((x + d * 1.4, front + 0.92, z + 0.46), (x, front + 2.2, z + 0.38), 0.05, verts=5), cream, 0.0)
            box((0.75, 0.42, 0.62), (x, front, z + 0.40), copper, r=0.09)
            S.tone(S.beam((x, front + 2.3, z + 0.42), (x, front - 0.75, z + 0.62), 0.10, verts=8), red, 0.0)
            S.tone(S.beam((x, front - 0.65, z + 0.62), (x, front - 1.25, z + 0.68), 0.28, 0.02, 6), (0.90, 0.93, 0.98), 0.0)

    elif name == "keep_beacon":
        a, b, shade, blue, dark = (0.80, 0.72, 0.58), (0.73, 0.65, 0.53), (0.60, 0.53, 0.46), (0.17, 0.30, 0.74), (0.42, 0.28, 0.17)
        # two gate legs of staggered stones, an arch of wedge stones, a storey over it, battlements
        for s in (-1, 1):
            for r in range(6):
                z, w = 0.75 + r * 1.3, 2.6 if r else 3.0
                deep = 7.0 if r else 7.6
                n = 3
                cuts = [-0.5, -0.5 + (0.30 if r % 2 else 0.40), 0.5 - (0.40 if r % 2 else 0.28), 0.5]
                for k in range(n):
                    y0, y1 = cuts[k] * deep, cuts[k + 1] * deep
                    box((w + rnd.uniform(-0.05, 0.05), y1 - y0 - 0.05, 1.27), (s * (3.55 - (0.0 if r else -0.1)), (y0 + y1) / 2, z), a if (r + k) % 2 else b, r=0.12, spread=0.06)
        for f in (-1, 1):
            n = 9
            for i in range(n):
                t0, t1 = math.pi * i / n + 0.02, math.pi * (i + 1) / n - 0.02
                o = S.wedge(t0, t1, 2.3, 3.15, -0.4, 0.4, 0.08, 2)
                o.rotation_euler = (math.pi / 2, 0, 0)
                o.location = (0, f * 3.35, 5.0)
                S.tone(o, (0.88, 0.68, 0.32) if i == n // 2 else shade, 0.05)
        for i in range(8):               # the vault behind the arch stones
            t0, t1 = math.pi * i / 8, math.pi * (i + 1) / 8
            o = S.wedge(t0, t1, 2.35, 2.75, -3.2, 3.2, 0.0, 2)
            o.rotation_euler = (math.pi / 2, 0, 0)
            o.location = (0, 0, 5.0)
            S.tone(o, shade, 0.06)
        box((9.9, 7.5, 0.6), (0, 0, 8.55), shade, r=0.14)
        for r in range(3):               # the upper storey: courses that break joint on every side
            z = 9.45 + r * 1.15
            for f in (-1, 1):
                for ax in (0, 1):
                    span = 8.6 if ax == 0 else 6.4
                    off = 3.2 if ax == 0 else 4.3
                    n = 4 if ax == 0 else 3
                    e = [0] + [(k + (0.0 if r % 2 else 0.35)) / n for k in range(1, n)] + [1]
                    for k in range(n):
                        u0, u1 = -span / 2 + e[k] * span, -span / 2 + e[k + 1] * span
                        size, at = (u1 - u0 - 0.05, 0.9, 1.12), ((u0 + u1) / 2, f * off, z)
                        if ax:
                            size, at = (0.9, u1 - u0 - 0.05, 1.12), (f * off, (u0 + u1) / 2, z)
                        box(size, at, a if (r + k) % 2 else b, r=0.1, spread=0.06)
        paint.paint(lib.box("core", (7.9, 5.8, 3.6), (0, 0, 10.6), W), None, (0.35, 0.30, 0.27))
        for f in (-1, 1):                # windows: a dark arch in a light frame
            for x in (-1.9, 1.9):
                box((1.35, 0.3, 1.9), (x, f * 3.62, 10.5), shade, r=0.12)
                box((0.85, 0.3, 1.4), (x, f * 3.70, 10.5), (0.16, 0.13, 0.20), r=0.1, spread=0)
            box((0.3, 1.35, 1.9), (f * 4.72, 0, 10.5), shade, r=0.12)
            box((0.3, 0.85, 1.4), (f * 4.80, 0, 10.5), (0.16, 0.13, 0.20), r=0.1, spread=0)
        box((9.9, 7.7, 0.55), (0, 0, 12.75), shade, r=0.14)
        for f in (-1, 1):
            for x in (-4.1, -1.37, 1.37, 4.1):
                box((1.6, 1.3, 1.5), (x, f * 3.25, 13.65), a, r=0.16, spread=0.07)
            box((1.3, 1.9, 1.5), (f * 4.25, 0, 13.65), b, r=0.16)
        # the lantern room: four corner posts, a clear view of the crystal, one whole roof
        lathe(((2.9, 13.0), (2.9, 13.5), (2.5, 13.8)), 8, dark)
        for i in range(4):
            t = i * math.pi / 2 + math.pi / 4
            x, y = math.cos(t) * 2.75, math.sin(t) * 2.75
            timber((x, y, 13.2), (x, y, 17.6), 0.5, dark)
            lathe(((0.36, 13.75), (0.44, 13.8), (0.44, 14.1), (0.36, 14.15)), 8, GOLD, (x, y, 0))
        for i in range(4):
            t = i * math.pi / 2 + math.pi / 4
            p, q = (math.cos(t) * 2.75, math.sin(t) * 2.75, 17.4), (math.cos(t + math.pi / 2) * 2.75, math.sin(t + math.pi / 2) * 2.75, 17.4)
            timber(p, q, 0.5, dark)
        before = set(o.name for o in __import__("bpy").context.scene.objects)
        roof(3.0, 17.4, 20.9, 5, blue, 6, 0.15)
        S.crystal((0, 0, 13.6), 3.7, 1.0, (0.0, 0.0), 0.5, (0.76, 0.40, 0.98))
        for t in (0.6, 2.7, 4.8):
            S.crystal((math.cos(t) * 0.8, math.sin(t) * 0.8, 13.6), 1.7, 0.5, (-math.sin(t) * 0.35, math.cos(t) * 0.35), t, (0.62, 0.36, 0.95))
        lathe(((0.34, 20.6), (0.5, 20.8), (0.3, 21.0), (0.42, 21.2), (0.02, 22.4)), 10, (0.95, 0.72, 0.25))
        for s in (-1, 1):                # two long blue banners
            x = s * 3.6
            pole((x - 1.15, -3.95, 8.05), (x + 1.15, -3.95, 8.05), 0.13, (0.92, 0.70, 0.28))
            flag(x - 0.95, x + 0.95, 3.7, 8.05, -4.05, (0.20, 0.36, 0.82), 0.9)
            box((0.55, 0.1, 0.55), (x, -4.14, 6.2), (0.96, 0.78, 0.32), (0, math.pi / 4, 0), 0.04)

    elif name == "map_magma_spires":
        rock, dark, hot = (0.52, 0.17, 0.15), (0.36, 0.11, 0.14), (0.95, 0.42, 0.12)
        cols = ((0.6, 0.8, 3.0, 20.0, 0.05), (-3.7, 0.2, 2.5, 14.2, -0.07), (3.9, -1.4, 2.4, 11.4, 0.09), (-1.0, -3.7, 2.5, 8.4, 0.02), (2.0, 4.4, 2.4, 9.8, 0.03),
                (-4.6, 4.0, 2.1, 6.2, -0.1), (5.9, 2.7, 1.9, 5.4, 0.12))
        for k, (x, y, r, h, lean) in enumerate(cols):
            n, tw = 6, rnd.uniform(0, 1)
            cap = rnd.uniform(0, TAU)
            v = []
            for z, m in ((-0.3, 1.12), (h * 0.45, 1.03), (h * 0.86, 0.95), (h, 0.74)):
                for i in range(n):
                    t = i / n * TAU + tw
                    rr = r * m * (0.92 + 0.14 * math.sin(i * 2.3 + k))
                    tip = -0.11 * h ** 0.7 * (1 - math.cos(t - cap)) if m < 0.9 else 0
                    v.append((x + math.cos(t) * rr + lean * z, y + math.sin(t) * rr, max(0.0, z) + tip))
            f = [list(range(n)), [3 * n + i for i in range(n)]]
            for j in range(3):
                f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
            S.tone(S.mesh(v, f, 0.16), rock if k % 2 == 0 else dark, 0.12)
        for i in range(9):               # broken blocks round the foot
            t = i / 9 * TAU + 0.2
            q = rnd.uniform(6.4, 7.4)
            s = rnd.uniform(1.5, 2.5)
            box((s, s * 0.85, s * 0.8), (math.cos(t) * q, math.sin(t) * q, s * 0.28), dark if i % 2 else rock, (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3)), 0.2, 0.1)
        for x, y, z, l in ((-0.9, -6.3, 5.2, 4.6), (3.7, -3.95, 6.6, 5.0)):
            S.crack((x, y, z), l, 0.42, 0.6)
        lathe(((6.4, 0.0), (6.2, 0.22)), 18, hot, spread=0.0)
    else:
        raise SystemExit("unknown piece " + name)
