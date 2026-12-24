"""Outpost props and map gates built again without a Tripo model (2026-12-24, reviews/redo-20261224): real staves, single
shingles, fitted stones, joined crystals; the same size, place and front (-Y) as the pieces they stand in for.
Run: blender -b -P redo_props.py -- out.fbx <name>"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
import paint  # noqa: E402
import shapes as S  # noqa: E402
from paint import bevel, smooth  # noqa: E402

W = (1, 1, 1)
args = sys.argv[sys.argv.index("--") + 1:]
out, name = os.path.abspath(args[0]), args[1]
rnd = random.Random(17)
lib.reset()
paint.setup()
S.setup(rnd)
WOOD, DARK, IRON, GOLD = (0.62, 0.42, 0.24), (0.42, 0.28, 0.17), (0.40, 0.42, 0.48), (0.86, 0.64, 0.22)
SAND, PALE = (0.66, 0.60, 0.50), (0.78, 0.73, 0.62)
TAU = math.tau


def box(size, at, c, rot=(0, 0, 0), r=0.06, spread=0.08):
    o = lib.box("b", size, at, W, rotation=rot)
    return S.tone(bevel(o, r, 1) if r else o, c, spread)


def timber(a, b, w, c=DARK, spread=0.08):
    return S.tone(S.beam(a, b, w / 2, square=True), c, spread)


def pole(a, b, r, c=DARK, r1=None, verts=8):
    return S.tone(S.beam(a, b, r, r1, verts), c)


def ring(n, r0, r1, z0, z1, c, gap=0.03, tw=0.0, r=0.08, spread=0.12, wob=0.05, steps=2, sx=1.0, sy=1.0):
    for i in range(n):
        a = i / n * TAU + tw
        S.tone(S.wedge(a + gap / r1, a + TAU / n - gap / r1, r0, r1 + rnd.uniform(-wob, wob), z0,
                       z1 + rnd.uniform(-wob, wob) * 0.6, r, steps, sx=sx, sy=sy), c, spread)


def ball(at, r, c, scale=(1, 1, 1), seg=10):
    o = lib.sphere("s", r, at, W, segments=seg)
    o.scale = scale
    return S.tone(o, c, 0.05)


def lathe(profile, n, c, at=(0, 0, 0), spread=0.0, lean=(0, 0)):
    """a turned shape: (radius, height) from the foot up"""
    v = []
    for r, z in profile:
        v += [(math.cos(i / n * TAU) * r, math.sin(i / n * TAU) * r, z) for i in range(n)]
    f = [list(range(n)), [(len(profile) - 1) * n + i for i in range(n)]]
    for j in range(len(profile) - 1):
        f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
    o = S.mesh(v, f)
    o.location = at
    o.rotation_euler = (lean[0], lean[1], 0)
    return S.tone(smooth(o, 50), c, spread)


def pyramid_roof(half, z0, z1, rows, c, per=5, thick=0.16):
    """four sides of overlapping shingles, the outer ones cut along the roof's ridges"""
    for side in range(4):
        a = side * math.pi / 2
        for row in range(rows):
            t0, t1 = row / rows - (0.0 if row == 0 else 0.05), min(0.985, (row + 1) / rows)
            m = max(2, round(per * (1 - t0)))
            for i in range(m):
                def p(u, t, lift):
                    w = half * (1 - t)
                    return (-w + 2 * w * u, -w, z0 + (z1 - z0) * t + lift)
                g = 0.012
                u0, u1 = i / m + g, (i + 1) / m - g
                j = rnd.uniform(-0.03, 0.02)
                lo, hi = t0 + j, t1
                v = [p(u0, lo, 0.05), p(u1, lo, 0.05), p(u1, hi, -0.05), p(u0, hi, -0.05),
                     p(u0, lo, 0.05 + thick * 1.5), p(u1, lo, 0.05 + thick * 1.5), p(u1, hi, 0.03), p(u0, hi, 0.03)]
                o = S.mesh(v, [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], thick * 0.3)
                o.rotation_euler = (0, 0, a)
                S.tone(o, c, 0.14)
    under = lib.cone("under", half * 1.40, (z1 - z0) * 0.985, (0, 0, (z0 + z1) / 2 - 0.1), W, vertices=4)
    under.rotation_euler = (0, 0, math.pi / 4)
    paint.paint(under, None, tuple(x * 0.4 for x in c))
    for side in range(4):       # ridge caps
        a = side * math.pi / 2 + math.pi / 4
        r = half * 1.43
        pole((math.cos(a) * r, math.sin(a) * r, z0 + 0.15), (0, 0, z1 + 0.15), thick * 0.95, tuple(x * 0.8 for x in c), thick * 0.7, 6)


if name == "keep_barrel":
    n = 12
    prof = ((0.0, 0.98), (0.6, 1.1), (1.2, 1.14), (1.8, 1.1), (2.42, 0.98))
    for i in range(n):
        a0, a1 = i / n * TAU + 0.012, (i + 1) / n * TAU - 0.012
        v = []
        for z, r in prof:
            for rr in (r - 0.16, r):
                v += [(math.cos(a) * rr, math.sin(a) * rr, z) for a in (a0, a1)]
        f = [[0, 1, 3, 2], [16, 17, 19, 18]]
        for j in range(4):
            k = j * 4
            f += [[k, k + 1, k + 5, k + 4], [k + 2, k + 3, k + 7, k + 6], [k, k + 2, k + 6, k + 4], [k + 1, k + 3, k + 7, k + 5]]
        S.tone(S.mesh(v, f, 0.03), WOOD, 0.14)
    paint.paint(lib.cylinder("In", 0.92, 2.1, (0, 0, 1.1), W, vertices=16), None, (0.22, 0.14, 0.09))
    for i in range(5):
        x = (i - 2) * 0.35
        box((0.33, 2 * math.sqrt(max(0.05, 0.83 ** 2 - (abs(x) + 0.12) ** 2)), 0.1), (x, 0, 2.24), WOOD, r=0.03, spread=0.14)
    paint.paint(lib.cylinder('LidBed', 0.9, 0.06, (0, 0, 2.18), W, vertices=16), None, (0.40, 0.26, 0.15))
    for z, r in ((0.42, 1.09), (0.98, 1.16), (1.46, 1.16), (2.0, 1.09)):
        lathe(((r, z - 0.1), (r + 0.05, z - 0.07), (r + 0.05, z + 0.07), (r, z + 0.1)), 20, IRON)
        for i in range(4):
            a = i / 4 * TAU + z
            ball((math.cos(a) * (r + 0.05), math.sin(a) * (r + 0.05), z), 0.055, (0.62, 0.63, 0.68), seg=6)
elif name == "keep_crate":
    for i in range(4):
        z = 0.32 + i * 0.45
        for s in (-1, 1):
            box((1.72, 0.14, 0.42), (0, s * 0.88, z), WOOD, spread=0.14, r=0.035)
            box((0.14, 1.72, 0.42), (s * 0.88, 0, z), WOOD, spread=0.14, r=0.035)
        box((0.42, 1.8, 0.12), (-0.675 + i * 0.45, 0, 1.92), WOOD, spread=0.14, r=0.035)
    paint.paint(lib.box("In", (1.62, 1.62, 1.8), (0, 0, 0.95), W), None, (0.2, 0.13, 0.08))
    for x in (-1, 1):
        for y in (-1, 1):
            box((0.32, 0.32, 2.0), (x * 0.88, y * 0.88, 1.0), DARK, r=0.05)
    for s in (-1, 1):
        for z in (0.14, 1.9):
            box((1.5, 0.24, 0.27), (0, s * 0.92, z), DARK, r=0.045)
            box((0.24, 1.5, 0.27), (s * 0.92, 0, z), DARK, r=0.045)
        timber((-0.72, s * 0.96, 0.3), (0.72, s * 0.96, 1.74), 0.22, DARK)
        timber((s * 0.96, -0.72, 0.3), (s * 0.96, 0.72, 1.74), 0.22, DARK)
elif name == "keep_coal":
    for y in (-1.25, 1.25):
        for z in (0.2, 0.55):
            box((3.3, 0.2, 0.33), (0, y, z), WOOD, spread=0.12)
    for x in (-1.55, 1.55):
        for z in (0.2, 0.55):
            box((0.2, 2.5, 0.33), (x, 0, z), WOOD, spread=0.12)
        for y in (-1.25, 1.25):
            box((0.36, 0.36, 1.05), (x, y, 0.52), DARK)
    paint.paint(lib.box("Dust", (3.0, 2.3, 0.5), (0, 0, 0.3), W), None, (0.10, 0.10, 0.13))

    def lump(x, y, z, r):
        o = lib.box("l", (r * 1.7, r * 1.45, r * 1.35), (x, y, z), W,
                    rotation=(rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(0, 3)))
        for v in o.data.vertices:
            v.co = [c * rnd.uniform(0.62, 1.12) for c in v.co]
        bevel(o, r * 0.24, 1)
        g = rnd.uniform(0.17, 0.33)
        paint.paint(o, None, (g, g * 1.04, g * 1.25))
    for i in range(9):
        a = i / 9 * TAU
        lump(math.cos(a) * 1.05, math.sin(a) * 0.75, 0.75, rnd.uniform(0.42, 0.6))
    for i in range(5):
        a = i / 5 * TAU + 0.3
        lump(math.cos(a) * 0.5, math.sin(a) * 0.36, 1.25, rnd.uniform(0.45, 0.6))
    lump(-0.1, 0.05, 1.75, 0.55)
    lump(-2.0, -1.35, 0.25, 0.36)
    lump(1.15, -1.75, 0.22, 0.32)
    pole((1.35, -0.75, 1.25), (1.75, -1.25, 3.0), 0.1, WOOD)      # the shovel, its blade standing in the coal in plain sight
    timber((1.5, -1.45, 3.02), (2.0, -1.05, 3.02), 0.2, WOOD)
    o = lib.box("Blade", (0.95, 0.1, 1.05), (1.17, -0.55, 0.98), W, rotation=(0.28, 0.22, -0.6))
    paint.paint(bevel(o, 0.05, 1), None, (0.70, 0.73, 0.80))
elif name == "keep_lantern":
    dark = (0.30, 0.31, 0.36)
    ring(6, 0.05, 0.62, 0, 0.32, SAND, r=0.06, wob=0.02)
    ring(5, 0.05, 0.46, 0.32, 0.62, PALE, r=0.05, tw=0.4, wob=0.02)
    timber((0, 0, 0.5), (0, 0, 6.35), 0.42, DARK)
    box((0.58, 0.58, 0.2), (0, 0, 6.42), WOOD)
    lathe(((0.36, 0.0), (0.02, 0.32)), 4, IRON, (0, 0, 6.5))
    timber((-0.35, 0, 5.95), (1.65, 0, 5.95), 0.3, WOOD)
    timber((0.1, 0, 5.0), (0.95, 0, 5.85), 0.22, DARK)
    S.coil((0, 0, 5.5), 0.31, 3, 0.055)
    pole((1.3, 0, 5.9), (1.3, 0, 5.5), 0.05, IRON, verts=6)
    lathe(((0.55, 5.18), (0.5, 5.28), (0.1, 5.56)), 6, dark, (1.3, 0, 0))
    lathe(((0.34, 4.42), (0.42, 4.75), (0.38, 5.2)), 6, (1.0, 0.76, 0.28), (1.3, 0, 0))
    for i in range(6):
        a = i / 6 * TAU
        pole((1.3 + math.cos(a) * 0.38, math.sin(a) * 0.38, 4.38), (1.3 + math.cos(a) * 0.44, math.sin(a) * 0.44, 5.22), 0.05, dark, verts=5)
    lathe(((0.2, 4.2), (0.46, 4.3), (0.46, 4.42)), 6, dark, (1.3, 0, 0))
elif name == "keep_flowerbed":
    ring(14, 0.84, 1.03, 0, 0.62, SAND, gap=0.012, r=0.09, spread=0.14, wob=0.02, sx=3.9, sy=1.95)
    soil = lathe(((0.88, 0.0), (0.88, 0.42), (0.5, 0.62), (0.02, 0.68)), 20, (0.30, 0.20, 0.13))
    soil.scale = (3.9, 1.95, 1)

    def leaf(at, a, l, up):
        v, w = [], l * 0.3
        for t, k in ((0, 0.25), (0.45, 1.0), (1, 0.02)):
            y = t * l
            z = math.sin(t * 2.2) * up * l
            v += [(-w * k, y, z), (0, y, z - 0.03), (w * k, y, z)]
        o = S.mesh([(x, y, z + e) for e in (0, 0.05) for x, y, z in v],
                   [[0, 1, 4, 3], [1, 2, 5, 4], [3, 4, 7, 6], [4, 5, 8, 7], [9, 10, 13, 12], [10, 11, 14, 13], [12, 13, 16, 15],
                    [13, 14, 17, 16], [0, 3, 12, 9], [3, 6, 15, 12], [2, 5, 14, 11], [5, 8, 17, 14]])
        o.location, o.rotation_euler = at, (0, 0, a)
        S.tone(o, (0.36, 0.56, 0.22), 0.16)
    spots = ((-2.5, 0.1), (-1.6, -0.75), (-1.45, 0.8), (-0.55, 0.05), (0.35, -0.95), (0.4, 0.95), (1.3, -0.05), (2.0, 0.75),
             (2.15, -0.7), (2.85, 0.05))
    cols = ((0.96, 0.45, 0.58), (1.0, 0.80, 0.22), (0.97, 0.95, 0.90))
    for i, (x, y) in enumerate(spots):
        for k in range(6):
            leaf((x, y, 0.55), k / 6 * TAU + i, 0.72, 0.42)
        h = 1.12 + 0.2 * (i % 3)
        pole((x, y, 0.5), (x, y - 0.12, h), 0.06, (0.32, 0.5, 0.2), verts=5)
        tilt = (0.5, rnd.uniform(-0.2, 0.2), rnd.uniform(0, 1))
        for k in range(5):
            p = lib.sphere("p", 0.24, (0, 0, 0), W, segments=8)
            for v in p.data.vertices:
                v.co = (v.co.x * 1.1 + 0.25, v.co.y * 0.92, v.co.z * 0.36 + 0.08 * v.co.x)
            p.data.transform(Matrix.Rotation(k / 5 * TAU, 4, "Z"))
            p.location, p.rotation_euler = (x, y - 0.12, h), tilt
            S.tone(p, cols[i % 3], 0.05)
        ball((x, y - 0.17, h + 0.08), 0.15, (0.95, 0.62, 0.12) if i % 3 != 1 else (0.72, 0.36, 0.10), (1, 1, 0.8), 8)
elif name == "keep_banner":
    pole((-1.75, 0, 7.0), (1.75, 0, 7.0), 0.14, DARK, verts=10)
    for x in (-1.78, 1.78):
        ball((x, 0, 7.0), 0.25, GOLD)
    for x in (-1.1, 0, 1.1):
        lathe(((0.2, -0.16), (0.23, 0), (0.2, 0.16)), 10, GOLD, (x, 0, 7.0)).rotation_euler = (0, math.pi / 2, 0)

    def hem(t):
        return -0.42 * (1 - abs(2 * t - 1)) + 0.05 * math.sin(t * 9)
    S.cloth(-1.4, 1.4, 2.05, 6.98, -0.12, 3, 0.13, 0.1, hem, (0.25, 0.46, 0.84))
    # the gold hem follows the cloth's own lower edge
    v, m = [], 14
    for y in (-0.05, 0.15):
        for z in (0.0, 0.34):
            for i in range(m + 1):
                t = i / m
                v.append((-1.43 + 2.86 * t, -0.12 + math.sin(t * math.pi * 6) * 0.13 + math.sin(3) * 0.04 + y, 1.92 + hem(t) + z))
    f, q = [], m + 1
    for i in range(m):
        f += [[i, i + 1, q + i + 1, q + i], [2 * q + i, 2 * q + i + 1, 3 * q + i + 1, 3 * q + i], [i, i + 1, 2 * q + i + 1, 2 * q + i],
              [q + i, q + i + 1, 3 * q + i + 1, 3 * q + i]]
    f += [[0, q, 3 * q, 2 * q], [m, q + m, 3 * q + m, 2 * q + m]]
    S.tone(S.mesh(v, f), GOLD, 0)
    for s in (-1, 1):
        for r0, r1, y, c in ((0.88, 0.78, 0.34, GOLD), (0.46, 0.36, 0.40, (0.97, 0.86, 0.5))):
            c0 = lib.cone("Crest", r0, 0.14, (0, -0.07 + s * y * 0.75, 4.75), W, vertices=6, radius_top=r1)
            c0.rotation_euler = (math.radians(90) * -s, 0, 0)
            paint.paint(bevel(c0, 0.03, 1), None, c)
elif name == "keep_rack":
    for x in (-1.65, 1.65):
        box((0.46, 0.6, 3.1), (x, 0, 1.65), DARK, r=0.07)
        box((0.62, 0.95, 0.3), (x, 0, 0.15), DARK, r=0.07)
        lathe(((0.38, 0), (0.38, 0.12), (0.05, 0.36)), 4, IRON, (x, 0, 3.2)).rotation_euler = (0, 0, math.pi / 4)
    for z in (0.95, 2.35):
        box((3.5, 0.36, 0.36), (0, 0, z), WOOD, r=0.06)
        for x in (-1.65, 1.65):
            ball((x, -0.33, z), 0.1, GOLD, seg=8)
    for i, x in enumerate((-0.95, 0.0, 0.95)):
        y, w, zt = -0.32, 0.23, 2.45 * (1.0, 1.12, 0.96)[i] + 0.5
        v = []
        for z, ww in ((1.3, w), (zt, w * 0.92), (zt + 0.42, 0.0)):
            v += [(x - ww, y, z), (x, y - 0.1, z), (x + ww, y, z), (x, y + 0.1, z)] if ww else [(x, y, z)]
        f = [[0, 1, 2, 3]] + [[j, (j + 1) % 4, 4 + (j + 1) % 4, 4 + j] for j in range(4)] + [[4 + j, 4 + (j + 1) % 4, 8] for j in range(4)]
        paint.paint(S.mesh(v, f), None, (0.76, 0.80, 0.88))
        box((0.78, 0.22, 0.16), (x, y, 1.24), GOLD, r=0.04, spread=0)
        pole((x, y, 1.2), (x, y, 0.62), 0.09, (0.38, 0.22, 0.15))
        ball((x, y, 0.55), 0.13, GOLD, seg=8)
        box((0.56, 0.3, 0.14), (x, -0.36, 2.35), IRON, r=0.03)
elif name == "keep_ring":
    n = 24
    for i in range(n):
        if i % 6 == 0:
            continue
        a = i / n * TAU - TAU / n / 2
        S.tone(S.wedge(a + 0.008, a + TAU / n - 0.008, 3.98 + rnd.uniform(-0.04, 0.04), 4.98 + rnd.uniform(-0.07, 0.03), 0,
                       0.26 + rnd.uniform(-0.03, 0.03), 0.07), SAND, 0.14)
    for i in range(4):
        a = i / 4 * TAU
        S.tone(S.wedge(a - TAU / n / 2 + 0.006, a + TAU / n / 2 - 0.006, 3.88, 5.1, 0, 0.36, 0.08), PALE, 0.03)
        d = lib.cylinder("Rune", 0.3, 0.1, (math.cos(a) * 4.5, math.sin(a) * 4.5, 0.38), W, vertices=4)
        d.rotation_euler = (0, 0, a)
        paint.paint(bevel(d, 0.03, 1), None, (0.95, 0.93, 0.86))
    for a in (0, math.pi):
        paint.paint(S.wedge(a, a + math.pi, 4.02, 4.9, 0, 0.1, 0, 20), None, (0.25, 0.22, 0.17))
elif name == "keep_pedestal":
    ring(14, 2.6, 3.9, 0, 0.5, (0.52, 0.48, 0.41), r=0.09, wob=0.03)
    ring(11, 2.2, 3.4, 0.45, 1.36, SAND, r=0.09, wob=0.02, tw=0.13)
    lathe(((3.42, 1.0), (3.56, 1.05), (3.56, 1.2), (3.42, 1.26)), 32, GOLD)
    ring(10, 1.35, 3.42, 1.3, 1.6, PALE, r=0.06, wob=0.0, spread=0.08, gap=0.035)
    S.tone(bevel(lib.cylinder("Mid", 1.3, 0.3, (0, 0, 1.45), W, vertices=12), 0.06, 1), PALE, 0.02)
    paint.paint(lib.cylinder("In", 3.3, 1.4, (0, 0, 0.7), W, vertices=24), None, (0.27, 0.24, 0.2))
elif name == "keep_palisade":
    for z, h, d, ws in ((0.52, 1.05, 2.2, (2.1, 1.9, 2.0, 2.1, 1.85, 2.05)), (1.52, 0.95, 2.05, (1.0, 2.0, 2.05, 1.9, 2.0, 2.05, 1.0))):
        x = -6.0
        for w in ws:
            box((w - 0.03, d + rnd.uniform(-0.1, 0.06), h), (x + w / 2, 0.2, z), SAND, spread=0.13, r=0.13)
            x += w
    n = 11
    for i in range(n):
        x = -6.0 + (i + 0.5) * 12 / n
        r = 0.545 + rnd.uniform(-0.03, 0.03)
        h = 9.0 + rnd.uniform(-0.55, 0.55)
        lathe(((r * 1.03, 1.9), (r, 5.0), (r * 0.97, h - 0.05)), 9, (0.47, 0.31, 0.19), (x, 0, 0), 0.16)
        lathe(((r * 0.97, h - 0.05), (r * 0.9, h + 0.1), (0.03, h + 1.25)), 9, (0.82, 0.64, 0.42), (x, 0, 0), 0.08)
    for z in (4.2, 7.4):
        box((12.0, 0.5, 0.62), (0, 0.72, z), DARK, r=0.09)
    for z in (3.0, 7.9):
        box((12.0, 0.2, 0.36), (0, -0.6, z), IRON, r=0.05)
        for i in range(n):
            ball((-6.0 + (i + 0.5) * 12 / n, -0.72, z), 0.09, (0.66, 0.67, 0.72), seg=6)
elif name == "keep_watchtower":
    def side_box(size, at, a, c, r, spread):
        """a stone of one of the four walls (drawn for the front wall, then turned to its side)"""
        o = lib.box("s", size, (0, 0, 0), W)
        o.data.transform(Matrix.Translation(at))
        bevel(o, r, 1).rotation_euler = (0, 0, a)
        return S.tone(o, c, spread)
    for row in range(6):
        z0, z1 = row * 1.32, row * 1.32 + 1.29
        zm, h, k = (z0 + z1) / 2, z1 - z0, 4.3 - row * 0.05
        for side in range(4):
            a = side * math.pi / 2
            w = 2 * (k - 1.0) / 3
            for i in range(3):
                x = -(k - 1.0) + (i + 0.5) * w
                if i == 1 and row in (2, 3):     # the slit: a dark recess between two stones
                    for s in (-1, 1):
                        side_box(((w - 0.72) / 2, 1.0, h), (x + s * (w + 0.72) / 4, -k + 0.5, zm), a, SAND, 0.12, 0.12)
                else:
                    side_box((w - 0.04, 1.0 + rnd.uniform(-0.06, 0.06), h), (x, -k + 0.5, zm), a, SAND, 0.13, 0.13)
            cx, cy = (-1, 1)[side in (1, 2)], (-1, 1)[side in (2, 3)]
            lx, ly = (1.45, 1.1) if (row + side) % 2 else (1.1, 1.45)
            box((lx, ly, h), (cx * (k - lx / 2 + 0.14), cy * (k - ly / 2 + 0.14), zm), PALE, r=0.13, spread=0.06)
    paint.paint(lib.box("In", (7.2, 7.2, 7.8), (0, 0, 3.95), W), None, (0.13, 0.11, 0.10))
    for side in range(4):       # footing and cornice
        for i in range(4):
            for z, d, kk, h in ((0.3, 0.9, 4.65, 0.6), (8.2, 1.4, 4.75, 0.55)):
                side_box((2 * kk / 4 - 0.04, d, h), (-kk + (i + 0.5) * kk / 2, -kk + d / 2, z), side * math.pi / 2,
                         (0.56, 0.51, 0.43) if z < 1 else PALE, 0.1, 0.1)
    for i in range(9):
        box((1.05, 9.4, 0.4), (-4.24 + i * 1.06, 0, 8.75), WOOD, spread=0.13)
    for x in (-3.7, 3.7):
        for y in (-3.7, 3.7):
            timber((x, y, 8.8), (x, y, 15.3), 0.8, DARK)
            for dx, dy in ((-math.copysign(1.6, x), 0), (0, -math.copysign(1.6, y))):
                timber((x, y, 13.3), (x + dx, y + dy, 14.9), 0.4, DARK)
    for side in range(4):
        c, s = math.cos(side * math.pi / 2), math.sin(side * math.pi / 2)

        def at(x, y, z):
            return (x * c - y * s, x * s + y * c, z)
        timber(at(-4.0, -4.0, 10.7), at(4.0, -4.0, 10.7), 0.42, WOOD)
        timber(at(-4.3, -3.8, 15.1), at(4.3, -3.8, 15.1), 0.6, DARK)
        for i in range(6):
            x = -2.75 + i * 1.1
            timber(at(x, -4.0, 8.9), at(x, -4.0, 10.6), 0.34, WOOD)
    pyramid_roof(5.4, 15.1, 21.8, 5, (0.72, 0.48, 0.20), per=6, thick=0.3)
    pole((0, 0, 21.0), (0, 0, 25.0), 0.16, DARK)
    ball((0, 0, 25.0), 0.28, GOLD)
    v, f = [], []
    for y in (-0.06, 0.06):
        for i in range(7):
            t = i / 6
            w, zz, yy = 0.8 * (1 - t) + 0.03, 23.85 + 0.16 * math.sin(t * 6), y + 0.22 * math.sin(t * 6)
            v += [(0.1 + 3.0 * t, yy, zz - w), (0.1 + 3.0 * t, yy, zz + w)]
    for i in range(6):
        for o in (0, 14):
            f.append([o + 2 * i, o + 2 * i + 1, o + 2 * i + 3, o + 2 * i + 2])
        f += [[2 * i, 2 * i + 2, 16 + 2 * i, 14 + 2 * i], [2 * i + 1, 2 * i + 3, 17 + 2 * i, 15 + 2 * i]]
    S.tone(S.mesh(v, f), (0.25, 0.46, 0.84), 0)
elif name == "keep_field_mushrooms":
    red, vio = (0.82, 0.24, 0.20), (0.56, 0.36, 0.82)
    for x, y, h, r, c, lx, ly in ((-0.55, 0.1, 1.55, 0.78, red, 0.05, -0.12), (0.75, -0.15, 1.05, 0.6, vio, -0.1, 0.14),
                                  (0.35, 0.8, 1.3, 0.55, red, -0.12, 0.08), (-1.35, -0.45, 0.72, 0.42, vio, 0.12, -0.2),
                                  (0.0, -0.9, 0.55, 0.36, red, 0.2, 0.05), (1.45, 0.45, 0.6, 0.38, red, -0.1, 0.22),
                                  (-1.1, 0.85, 0.65, 0.36, vio, -0.15, -0.15)):
        lean = (lx, ly)
        lathe(((r * 0.42, 0), (r * 0.27, h * 0.25), (r * 0.22, h * 0.7), (r * 0.25, h)), 9, (0.93, 0.87, 0.74), (x, y, 0), 0.03, lean)
        lathe(((r * 0.2, h * 0.93), (r * 0.8, h - r * 0.12), (r * 0.98, h - r * 0.14)), 14, (0.86, 0.74, 0.60), (x, y, 0), 0.03, lean)
        lathe(((r * 0.95, h - r * 0.15), (r * 1.03, h - r * 0.04), (r * 0.97, h + r * 0.18), (r * 0.74, h + r * 0.48), (r * 0.4, h + r * 0.66),
               (0.03, h + r * 0.72)), 14, c, (x, y, 0), 0.04, lean)
        for k in range(7):
            a = k * 2.4 + x
            e = (0.0, 0.62, 0.62, 0.62, 0.84, 0.84, 0.84)[k]
            zz = h + r * (0.72 * math.sqrt(max(0, 1 - e * e)) + 0.02)
            s = ball((math.cos(a) * e * r, math.sin(a) * e * r, zz), r * (0.17 if k % 2 else 0.12), (0.98, 0.94, 0.82), (1, 1, 0.5), 7)
            bpy.context.view_layer.update()
            s.data.transform(s.matrix_world)
            s.scale, s.location, s.rotation_euler = (1, 1, 1), (x, y, 0), (lx, ly, 0)
    for k in range(9):
        a = k * 2.4
        x, y = math.cos(a) * (0.5 + k * 0.12), math.sin(a) * (0.4 + k * 0.08)
        for j in range(3):
            pole((x, y, 0), (x + math.cos(j * 2.1) * 0.16, y + math.sin(j * 2.1) * 0.16, 0.42), 0.055, (0.40, 0.58, 0.24), 0.01, 4)
elif name == "keep_field_bush":
    import foliage
    foliage.setup(rnd, 5)
    core = ((0, 0, 1.2, 1.15), (1.15, 0.2, 0.85, 0.85), (-1.1, 0.35, 0.8, 0.9), (0.45, -0.95, 0.75, 0.8), (-0.55, -0.85, 0.85, 0.8),
            (0.2, 1.1, 0.8, 0.85))
    for x, y, z, r in core:
        S.tone(foliage.clump((x, y, z), (r, r, r * 0.88), lobes=9, subdivisions=2), (0.22, 0.40, 0.16), 0.08)
        for k in range(17):      # broad single leaves lying over the clump
            t = (k + 0.5) / 17
            el, a = math.asin(1 - 1.25 * t), k * 2.4
            d = Vector((math.cos(el) * math.cos(a), math.cos(el) * math.sin(a), math.sin(el)))
            p = Vector((x + d.x * r * 1.2, y + d.y * r * 1.2, z + d.z * r * 1.06))
            if p.z < 0.1 or any((p - Vector((x2, y2, z2))).length < r2 * 0.9 for x2, y2, z2, r2 in core if (x2, y2) != (x, y)):
                continue
            l, w = 0.78, 0.3
            o = S.mesh([(0, 0, 0), (-w, l * 0.45, 0.05), (0, l * 0.45, -0.02), (w, l * 0.45, 0.05), (0, l, -0.12), (0, l * 0.45, -0.12)],
                       [[0, 2, 1], [0, 3, 2], [1, 2, 4], [2, 3, 4], [0, 1, 5], [0, 5, 3], [1, 4, 5], [3, 5, 4]])
            down = (Vector((0, 0, -1)) + d * d.z).normalized() if abs(d.z) < 0.98 else Vector((1, 0, 0))
            side = down.cross(d).normalized()
            o.matrix_world = Matrix((side, down, d)).transposed().to_4x4()
            o.location = p
            S.tone(o, tuple(v * (0.75 + 0.45 * max(0, d.z)) for v in (0.50, 0.68, 0.24)), 0.12)
    for x, y, z in ((0.95, -1.0, 1.35), (-1.25, -0.6, 1.35), (0.0, -0.75, 1.9), (1.75, 0.5, 1.15), (-0.7, 1.1, 1.45), (0.75, 1.15, 1.45), (-1.85, 0.6, 1.0)):
        for k in range(3):
            ball((x + math.cos(k * 2.1) * 0.15, y + math.sin(k * 2.1) * 0.15, z + 0.08 * k), 0.17, (0.86, 0.16, 0.20), seg=8)
elif name == "crystal_cluster":
    for i in range(9):
        a = i / 9 * TAU
        o = lib.box("r", (1.7, 1.35, 1.15), (math.cos(a) * 1.75, math.sin(a) * 1.75, 0.35), W, rotation=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), a))
        for v in o.data.vertices:
            v.co = [c * rnd.uniform(0.75, 1.1) for c in v.co]
        S.tone(bevel(o, 0.16, 1), (0.40, 0.34, 0.52), 0.15)
    S.tone(lib.cylinder("In", 1.7, 1.0, (0, 0, 0.5), W, vertices=10), (0.26, 0.21, 0.38))
    V, L, C = (0.60, 0.42, 0.92), (0.74, 0.60, 0.98), (0.45, 0.78, 0.96)
    for x, y, h, r, lx, ly, c in ((0, 0, 7.6, 1.05, 0.03, -0.05, V), (1.05, 0.3, 4.9, 0.72, -0.1, 0.32, L), (-1.05, -0.1, 5.4, 0.75, 0.05, -0.3, L),
                                  (0.25, -1.1, 3.9, 0.62, 0.38, 0.1, C), (-0.4, 1.1, 4.2, 0.66, -0.36, -0.1, V), (1.55, -0.75, 2.6, 0.45, 0.35, 0.5, C),
                                  (-1.6, -0.9, 2.5, 0.45, 0.4, -0.5, V)):
        S.crystal((x, y, 0.4), h, r, (lx, ly), x * 2, c)
elif name == "map_camp":
    log, cut = (0.44, 0.30, 0.19), (0.82, 0.64, 0.42)
    for side in (-1, 1):
        cx = side * 6.5
        for dx, dy, h in ((-0.95, -0.95, 11.0), (0.95, -0.95, 12.8), (-0.95, 0.95, 12.2), (0.95, 0.95, 10.6), (0, 0, 13.6)):
            x, r = cx - side * dx, 0.86
            lathe(((r * 1.08, 0), (r, 1.0), (r * 0.95, h)), 10, log, (x, dy, 0), 0.15)
            lathe(((r * 0.95, h), (r * 0.8, h + 0.25), (0.06, h + 1.7)), 10, cut, (x, dy, 0), 0.08)
        for z in (3.0, 8.3):
            S.coil((cx, 0, z), 1.98, 4, 0.17)
    pole((-8.4, 0, 10.2), (8.4, 0, 10.4), 0.72, log, 0.66, 11)
    for x, z in ((-8.45, 10.2), (8.45, 10.4)):
        lathe(((0.62, -0.06), (0.62, 0.06)), 11, cut, (x, 0, z)).rotation_euler = (0, math.pi / 2, 0)
    for x in (-5.4, 5.4):
        S.coil((x, 0, 10.3), 0.82, 4, 0.14, axis="x")

    def hem(t):
        return (0.0, -1.0, -0.2, -1.5, -0.5, -1.8, -0.6, -1.3, -0.1, -0.9, 0.3)[min(10, int(t * 10.01))]
    S.cloth(-3.1, 3.1, 5.6, 10.0, -0.95, 3, 0.22, 0.14, hem, (0.38, 0.52, 0.25), cols=10, rows=6)
    for x in (-2.6, -0.9, 0.9, 2.6):
        S.coil((x, -0.1, 10.3), 0.86, 2, 0.11, axis="x")
    bone = (0.93, 0.88, 0.74)
    for s in (-1, 1):       # the emblem, both sides
        y = -0.95 + (-0.32 if s < 0 else 0.42)
        o = lib.cylinder("Skull", 0.95, 0.12, (0, y, 8.1), W, vertices=10, rotation=(math.pi / 2, 0, 0))
        o.scale = (1.1, 0.9, 1)
        paint.paint(o, None, bone)
        paint.paint(lib.box("Jaw", (1.05, 0.12, 0.6), (0, y, 7.15), W), None, bone)
        for e in (-1, 1):
            paint.paint(lib.cylinder("Eye", 0.26, 0.2, (e * 0.4, y, 8.05), W, vertices=8, rotation=(math.pi / 2, 0, 0)), None, (0.14, 0.18, 0.1))
            pts = [(e * 0.85, 8.5), (e * 0.95, 7.9), (e * 2.0, 8.75)]
            S.tone(S.mesh([(px, y + d, pz) for d in (-0.06, 0.06) for px, pz in pts],
                          [[0, 1, 2], [3, 5, 4], [0, 3, 4, 1], [1, 4, 5, 2], [2, 5, 3, 0]]), bone, 0)
    for i in range(9):
        a = i / 9 * TAU
        box((0.95, 0.75, 0.75), (math.cos(a) * 1.55, -5 + math.sin(a) * 1.55, 0.3), (0.52, 0.51, 0.49), (0, rnd.uniform(-0.2, 0.2), a), 0.16, 0.15)
    for i in range(4):
        a = i / 4 * TAU + 0.3
        pole((math.cos(a) * 1.0, -5 + math.sin(a) * 1.0, 0.2), (0, -5, 1.0), 0.24, log)
    S.flame((0, -5, 0.35), 2.7, 1.2)
elif name == "map_gate":
    stone, lit, iron = (0.34, 0.28, 0.30), (0.46, 0.39, 0.40), (0.42, 0.40, 0.44)
    for z, w, d in ((0.0, 21, 8), (1.2, 18.6, 6.8)):
        n = 7
        for i in range(n):
            for s in (-1, 1):
                box((w / n - 0.05, d / 2 - 0.03, 1.15), (-w / 2 + (i + 0.5) * w / n, s * d / 4 + (0.0 if z < 1 else 0.2), z + 0.58), stone, spread=0.14, r=0.16)
    for side in (-1, 1):
        cx = side * 6.7
        for row in range(7):
            r0, z, m = 3.25 - row * 0.16, 2.3 + row * 1.92, 6
            for i in range(m):
                a = i / m * TAU + (row % 2) * TAU / m / 2
                o = S.wedge(a + 0.02, a + TAU / m - 0.02, 1.2, r0 + rnd.uniform(-0.1, 0.1), z, z + 1.86, 0.17, 2)
                o.location = (cx, 0.4, 0)
                S.tone(o, stone, 0.15)
        paint.paint(lib.cylinder("Core", 2.0, 13.4, (cx, 0.4, 9), W, vertices=12), None, (0.80, 0.26, 0.06))
        for i in range(8):
            a = i / 8 * TAU
            o = S.wedge(a + 0.02, a + TAU / 8 - 0.02, 0.6, 2.85, 15.7, 16.5, 0.14)
            o.location = (cx, 0.4, 0)
            S.tone(o, lit, 0.1)
        s = side
        S.tone(S.horn([(cx + s * 0.2, 0.4, 16.2), (cx + s * 0.9, 0.4, 17.6), (cx + s * 2.0, 0.4, 18.7), (cx + s * 3.1, 0.4, 19.4),
                       (cx + s * 3.7, 0.4, 20.4), (cx + s * 3.7, 0.4, 21.6)], 1.25), (0.90, 0.82, 0.66), 0.0)
        S.coil((cx + s * 0.35, 0.4, 16.7), 1.2, 2, 0.16)
    for i in range(7):           # the lintel: wedge stones, a step on top
        x = -4.2 + i * 1.4
        box((1.38, 4.4, 2.6 + (0.5 if i == 3 else 0)), (x, 0.4, 12.9), stone, (0, (x / 4.2) * 0.12, 0), spread=0.14, r=0.18)
    for i in range(4):
        box((2.4, 3.6, 0.9), (-3.6 + i * 2.4, 0.4, 14.55), lit, spread=0.1, r=0.14)
    for i in range(-2, 3):
        lathe(((0.45, 14.9), (0.3, 15.3), (0.03, 17.0)), 6, iron, (i * 1.9, 0.0, 0))
    for s in (-1, 1):            # the doorway: stone jambs, and a sheet of fire set back in it
        for row in range(5):
            box((1.0 + 0.3 * (row % 2), 2.6, 1.85), (s * (3.95 - 0.15 * (row % 2)), -0.1, 3.2 + row * 1.88), (0.42, 0.35, 0.36), spread=0.12, r=0.15)
    paint.paint(lib.box("Maw", (8.0, 0.5, 9.6), (0, 0.3, 7.0), W), None, (0.95, 0.38, 0.08))
elif name == "map_portal":
    g, pale, vio = (0.60, 0.57, 0.64), (0.74, 0.71, 0.78), (0.66, 0.36, 0.98)
    ring(16, 9.4, 11.5, 0, 0.95, (0.46, 0.43, 0.50), r=0.14, wob=0.06)
    ring(13, 5.5, 9.6, 0.5, 1.75, (0.54, 0.51, 0.58), r=0.12, wob=0.03, tw=0.1)
    ring(7, 0.1, 5.45, 0.5, 1.7, (0.50, 0.47, 0.54), r=0.12, wob=0.0, tw=0.2, gap=0.05)
    n, cz = 16, 11.0
    for i in range(n):
        a = i / n * TAU + TAU / n / 2
        key = i % 4 == 3
        o = S.wedge(a + 0.012, a + TAU / n - 0.012, 7.75 - 0.05 * key, 10.2 + (0.65 if key else rnd.uniform(-0.08, 0.08)),
                    -1.45 - 0.35 * key, 1.45 + 0.35 * key, 0.2, 3)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "X"))
        o.location = (0, 0, cz)
        S.tone(o, pale if key else g, 0.05 if key else 0.13)
    for i in range(4):          # the gems: front and back, on the four key stones
        a = (i * 4 + 3.5) / n * TAU + TAU / n / 2
        x, z = math.cos(a), math.sin(a)
        for y in (-1.8, 1.8):
            o = lib.cylinder("Socket", 1.0, 0.3, (x * 9.2, y, cz + z * 9.2), W, vertices=8, rotation=(math.pi / 2, 0, 0))
            paint.paint(bevel(o, 0.06, 1), None, (0.30, 0.25, 0.38))
            o = lib.cone("Gem", 0.78, 0.5, (x * 9.2, y * 1.22, cz + z * 9.2), W, vertices=8, radius_top=0.4)
            o.rotation_euler = (math.pi / 2 * (1 if y < 0 else -1), 0, 0)
            paint.paint(o, None, vio)
    for i in range(1, n, 4):    # small light stones between
        a = (i + 0.5) / n * TAU + TAU / n / 2
        for y in (-1.5, 1.5):
            o = lib.box("Rune", (0.55, 0.22, 1.25), (math.cos(a) * 9.0, y, cz + math.sin(a) * 9.0), W, rotation=(0, -a + math.pi / 2, 0))
            paint.paint(bevel(o, 0.05, 1), None, (0.78, 0.55, 1.0))
    for s in (-1, 1):
        for row, (w, d) in enumerate(((4.6, 4.6), (3.9, 4.1), (3.2, 3.7))):
            box((w, d, 1.45), (s * (7.6 + 0.3 * (2 - row)), 0, 2.35 + row * 1.45), g if row % 2 else pale, spread=0.08, r=0.2)
elif name == "map_rift":
    rock, pale = (0.38, 0.32, 0.52), (0.52, 0.45, 0.68)
    n = 13
    for i in range(n + 1):
        a = math.pi * i / n
        x, z = -math.cos(a) * 7.4, math.sin(a) * 14.2 + 0.8
        s = 3.7 - abs(i / n - 0.5) * 0.7 + rnd.uniform(-0.3, 0.3)
        t = math.atan2(math.cos(a) * 14.2, math.sin(a) * 7.4)
        o = lib.box("Arch", (3.55, 3.7 + rnd.uniform(-0.3, 0.4), s), (x, 0, z), W, rotation=(rnd.uniform(-0.08, 0.08), -t, rnd.uniform(-0.12, 0.12)))
        for v in o.data.vertices:
            v.co = [c * rnd.uniform(0.86, 1.1) for c in v.co]
        S.tone(bevel(o, 0.28, 1), rock if i % 3 else pale, 0.13)
    for i in range(9):
        x = -9 + i * 2.25
        if abs(x) >= 4.5:
            box((2.4, 2.2, 1.7), (x, rnd.uniform(-1.6, 1.6), 0.55), rock, (0.1, 0.15, rnd.uniform(0, 3)), 0.24, 0.15)
    for x, y, z, h, r, lean in ((-8.2, -1.4, 0.8, 3.6, 0.75, -0.45), (8.4, -1.3, 0.8, 4.0, 0.8, 0.45), (-7.0, 0.0, 12.0, 3.0, 0.62, -0.85),
                                (6.6, 0.0, 12.6, 3.2, 0.62, 0.75), (0.6, 0.0, 16.2, 3.4, 0.75, 0.1), (8.9, 0.6, 6.0, 2.4, 0.5, 1.25), (-8.9, 0.4, 5.6, 2.4, 0.5, -1.25)):
        S.crystal((x, y, z), h, r, (rnd.uniform(-0.15, 0.15), lean), x, S.CYAN if x > 0 else S.VIOLET)
        S.crystal((x * 0.96, y - 0.6, z), h * 0.6, r * 0.7, (0.35, lean * 1.25), x + 1, S.VIOLET if x > 0 else S.CYAN)
    # the rift: a sheet whose rim lies inside the stones
    m, v, f = 28, [(0, -0.15, 7.0), (0, 0.35, 7.0)], []
    for y in (-0.15, 0.35):
        v += [(math.cos(i / m * TAU) * 6.6, y, max(0.3, 7.0 + math.sin(i / m * TAU) * 7.6)) for i in range(m)]
    for i in range(m):
        j = (i + 1) % m
        f += [[0, 2 + i, 2 + j], [1, 2 + m + j, 2 + m + i], [2 + i, 2 + j, 2 + m + j, 2 + m + i]]
    paint.paint(S.mesh(v, f), None, (0.42, 0.16, 0.70))
else:                                     # defenders, the beacon, the lava spires
    import redo_towers  # noqa: E402
    redo_towers.build(name, globals())

for o in bpy.context.scene.objects:      # (a mesh without the paint mark would be left out of the bake)
    if o.type == "MESH" and not o.get("htd_paint"):
        print("UNPAINTED", o.name)
parts = paint.bake("redo_" + name, out[:-4] + "_paint.png", 1024)
print("TRIANGLES", lib.triangles(parts))
lib.export_fbx(out)
print("EXPORTED", out)
