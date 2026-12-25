"""Gear pieces built again without a Tripo model (2026-12-24, reviews/redo-20261224): forearm, thigh and shin guards for the
faction sets (one tapered shell, clean plates, one big emblem), swords, staffs and wrenches with true blades, stones and jaws.
Same size, grip and front (-Y) as the pieces they stand in for (HeroService fits guards by their outside box).
Run: blender -b -P redo_gear.py -- out.fbx <gear_bracer_suncrest | gear_staff | ...>"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
import paint  # noqa: E402
import shapes as S  # noqa: E402
from paint import bevel, smooth  # noqa: E402

W = (1, 1, 1)
args = sys.argv[sys.argv.index("--") + 1:]
out, name = os.path.abspath(args[0]), args[1]
rnd = random.Random(5)
lib.reset()
paint.setup()
S.setup(rnd)
TAU = math.tau
FRONT = -math.pi / 2


def flat(o, c):
    return paint.paint(o, None, c)


def lathe(profile, n, c, at=(0, 0, 0), sm=True):
    v = []
    for r, z in profile:
        v += [(math.cos(i / n * TAU) * r, math.sin(i / n * TAU) * r, z) for i in range(n)]
    f = [list(range(n)), [(len(profile) - 1) * n + i for i in range(n)]]
    for j in range(len(profile) - 1):
        f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
    o = S.mesh(v, f)
    o.location = at
    return flat(smooth(o, 50) if sm else o, c)


def outline(points, y0, y1, c, round_=0.0):
    """a flat shape in the X-Z plane, from y0 (front) to y1"""
    n = len(points)
    v = [(x, y, z) for y in (y0, y1) for x, z in points]
    return flat(S.mesh(v, [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], round_), c)


def gem(x, y, z, r, c, sides=6, depth=0.6, stretch=1.0):
    """a cut stone on the front: a flat table and sloping facets"""
    v = [(x + math.cos(i / sides * TAU + TAU / 4) * r * k, yy, z + math.sin(i / sides * TAU + TAU / 4) * r * k * stretch)
         for k, yy in ((1.0, y), (0.55, y - r * depth)) for i in range(sides)]
    f = [list(range(sides)), [sides + i for i in range(sides)]] + [[i, (i + 1) % sides, sides + (i + 1) % sides, sides + i] for i in range(sides)]
    o = S.mesh(v, f)
    o.data.materials.clear()
    for k in (0.7, 0.9, 1.1, 1.28):
        o.data.materials.append(paint.flat(tuple(min(1.0, q * k) for q in c)))
    for p in o.data.polygons:
        p.material_index = 2 if p.index < 2 else (3, 2, 0, 0, 1, 3)[(p.index - 2) % 6]
    o["htd_paint"] = True
    return o


# ---- the sets' colours and emblems -----------------------------------------------------------------------------------
SETS = {   # shell, plate, trim, strap, stone, emblem
    "brambleguard": ((0.24, 0.26, 0.12), (0.42, 0.46, 0.18), (0.72, 0.52, 0.24), (0.40, 0.25, 0.15), (0.95, 0.93, 0.80), "leaf"),
    "cinderforge": ((0.20, 0.16, 0.17), (0.36, 0.27, 0.27), (0.80, 0.42, 0.18), (0.42, 0.22, 0.15), (0.96, 0.94, 0.92), "ember"),
    "hearthwatch": ((0.36, 0.36, 0.40), (0.66, 0.16, 0.14), (0.78, 0.55, 0.26), (0.42, 0.25, 0.15), (0.97, 0.94, 0.88), "hearth"),
    "lanternwood": ((0.30, 0.18, 0.12), (0.88, 0.62, 0.20), (0.96, 0.76, 0.32), (0.50, 0.29, 0.16), (1.0, 0.93, 0.66), "lantern"),
    "moonstone": ((0.18, 0.24, 0.42), (0.30, 0.40, 0.64), (0.80, 0.80, 0.84), (0.20, 0.26, 0.46), (0.92, 0.95, 1.0), "moon"),
    "riftkeeper": ((0.26, 0.15, 0.34), (0.50, 0.32, 0.62), (0.88, 0.68, 0.80), (0.36, 0.18, 0.42), (0.72, 0.34, 0.95), "rift"),
    "rimewarden": ((0.16, 0.32, 0.62), (0.52, 0.72, 0.94), (0.82, 0.87, 0.94), (0.14, 0.30, 0.66), (0.90, 0.97, 1.0), "frost"),
    "suncrest": ((0.68, 0.36, 0.14), (0.95, 0.88, 0.76), (0.92, 0.66, 0.22), (0.52, 0.27, 0.15), (1.0, 0.97, 0.90), "sun"),
}


def emblem(kind, y, z, r, trim, plate, stone):
    dark = tuple(q * 0.45 for q in plate)
    if kind == "sun":
        pts = []
        for i in range(16):
            a, k = i / 16 * TAU + TAU / 4, (1.0 if i % 2 == 0 else 0.58) * (1.0 if i % 4 == 0 else 0.86 if i % 2 == 0 else 1.0)
            pts.append((math.cos(a) * r * k, z + math.sin(a) * r * k))
        outline(pts, y - 0.035, y + 0.05, trim, 0.008)
        o = lib.cylinder("disc", r * 0.5, 0.05, (0, y - 0.04, z), W, vertices=14, rotation=(math.pi / 2, 0, 0))
        flat(o, tuple(min(1, q * 1.12) for q in trim))
        gem(0, y - 0.06, z, r * 0.34, stone, 8, 0.4)
    elif kind == "moon":
        pts = [(math.cos(a) * r, z + math.sin(a) * r) for a in [0.9 + i / 12 * 4.6 for i in range(13)]]
        pts += [(r * 0.36 + math.cos(a) * r * 0.72, z + math.sin(a) * r * 0.72) for a in [5.0 - i / 9 * 3.75 for i in range(10)]]
        outline([(x * 1.0 - r * 0.1, q) for x, q in pts], y - 0.05, y + 0.05, trim, 0.01)
        gem(r * 0.32, y - 0.01, z, r * 0.36, stone, 6, 0.6)
    elif kind == "rift":
        outline([(0, z + r * 1.25), (r * 0.8, z), (0, z - r * 1.25), (-r * 0.8, z)], y - 0.03, y + 0.05, trim, 0.012)
        outline([(0, z + r * 0.98), (r * 0.62, z), (0, z - r * 0.98), (-r * 0.62, z)], y - 0.045, y + 0.05, dark, 0.0)
        gem(0, y - 0.04, z, r * 0.6, stone, 4, 0.5, 1.5)
    elif kind == "ember":
        outline([(0, z + r), (r * 0.9, z), (0, z - r), (-r * 0.9, z)], y - 0.03, y + 0.05, trim, 0.015)
        outline([(0, z + r * 0.72), (r * 0.64, z), (0, z - r * 0.72), (-r * 0.64, z)], y - 0.045, y + 0.05, (0.95, 0.45, 0.10), 0.0)
        gem(0, y - 0.045, z, r * 0.44, stone, 4, 0.5, 1.1)
    elif kind == "hearth":
        outline([(-r * 0.8, z + r * 0.9), (r * 0.8, z + r * 0.9), (r * 0.8, z), (0, z - r * 1.1), (-r * 0.8, z)], y - 0.03, y + 0.05, trim, 0.015)
        outline([(0, z + r * 0.8), (r * 0.28, z + r * 0.3), (r * 0.5, z + r * 0.42), (r * 0.46, z - r * 0.15), (0, z - r * 0.65), (-r * 0.46, z - r * 0.15),
                 (-r * 0.42, z + r * 0.25), (-r * 0.18, z + r * 0.2)], y - 0.05, y + 0.05, (0.98, 0.66, 0.22), 0.0)
        gem(0, y - 0.05, z - r * 0.12, r * 0.24, stone, 6, 0.5)
    elif kind == "lantern":
        outline([(-r * 0.62, z + r * 0.45), (0, z + r * 1.0), (r * 0.62, z + r * 0.45)], y - 0.06, y + 0.05, trim, 0.01)
        outline([(-r * 0.48, z + r * 0.42), (r * 0.48, z + r * 0.42), (r * 0.42, z - r * 0.62), (-r * 0.42, z - r * 0.62)], y - 0.04, y + 0.05, stone, 0.0)
        for x in (-0.46, 0.0, 0.46):
            outline([(r * (x - 0.07), z + r * 0.45), (r * (x + 0.07), z + r * 0.45), (r * (x * 0.9 + 0.07), z - r * 0.65), (r * (x * 0.9 - 0.07), z - r * 0.65)],
                    y - 0.058, y + 0.05, trim, 0.0)
        outline([(-r * 0.6, z - r * 0.6), (r * 0.6, z - r * 0.6), (r * 0.45, z - r * 0.92), (-r * 0.45, z - r * 0.92)], y - 0.06, y + 0.05, trim, 0.01)
    elif kind == "leaf":
        half = ((0, 1.15), (0.2, 0.82), (0.5, 0.86), (0.42, 0.42), (0.85, 0.36), (0.6, -0.05), (0.78, -0.32), (0.34, -0.5), (0.12, -0.72), (0.07, -1.1))
        pts = [(x * r, z + q * r) for x, q in half] + [(-x * r, z + q * r) for x, q in reversed(half[1:])]
        outline(pts, y - 0.045, y + 0.05, trim, 0.0)
        outline([(-0.05 * r, z + 0.85 * r), (0.05 * r, z + 0.85 * r), (0.07 * r, z - r), (-0.07 * r, z - r)], y - 0.058, y + 0.05, tuple(min(1, q * 1.25) for q in trim), 0.0)
    elif kind == "frost":
        for i in range(3):
            a = i / 3 * math.pi + TAU / 4
            dx, dz = math.cos(a), math.sin(a)
            w = r * 0.12
            outline([(dx * r - dz * w, z + dz * r + dx * w), (dx * r + dz * w, z + dz * r - dx * w), (-dx * r + dz * w, z - dz * r - dx * w),
                     (-dx * r - dz * w, z - dz * r + dx * w)], y - 0.045 - i * 0.003, y + 0.05, (0.95, 0.98, 1.0), 0.0)
            for s in (-1, 1):
                for t in (-1, 1):
                    b = a + t * 0.85
                    px, pz = s * dx * r * 0.5, z + s * dz * r * 0.5
                    ex, ez = px + s * math.cos(b) * r * 0.36, pz + s * math.sin(b) * r * 0.36
                    nx, nz = -(ez - pz) * 0.26, (ex - px) * 0.26
                    outline([(px + nx, pz + nz), (px - nx, pz - nz), (ex - nx * 0.8, ez - nz * 0.8), (ex + nx * 0.8, ez + nz * 0.8)], y - 0.05, y + 0.05, (0.95, 0.98, 1.0), 0.0)
        gem(0, y - 0.05, z, r * 0.26, (0.45, 0.78, 1.0), 6, 0.6)


def guard(kind, which):
    shell, plate, trim, strap, stone, sign = SETS[which]
    H, X, Y, prof = {   # height, half width, half depth, (height share: width share)
        "bracer": (0.8, 0.26, 0.26, ((0, 0.86), (0.25, 0.86), (0.6, 0.95), (1, 1.0))),
        "greave": (1.0, 0.35, 0.34, ((0, 0.84), (0.2, 0.83), (0.5, 0.95), (0.75, 0.93), (1, 1.0))),
        "cuisse": (0.9, 0.45, 0.39, ((0, 0.86), (0.4, 0.93), (0.75, 1.0), (1, 0.99))),
    }[kind]
    X, Y = X - 0.045, Y - 0.05

    def P(a, z, off=0.0):
        t = min(1, max(0, z / H))
        for (z0, k0), (z1, k1) in zip(prof, prof[1:]):
            if t <= z1:
                u = (t - z0) / (z1 - z0)
                k = k0 + (k1 - k0) * (3 * u * u - 2 * u ** 3)
                break
        c, s = math.cos(a), math.sin(a)
        e = 2 / 2.7
        x, y = math.copysign(abs(c) ** e, c), math.copysign(abs(s) ** e, s)
        return Vector((x * (X * k + off), y * (Y * k + off), z))

    def patch(a0, a1, lo, hi, off, thick, c, n=16, m=4, ridge=0.0):
        """a plate lying on the shell between two angles; lo and hi give its edges by angle (measured from the front)"""
        full = a1 - a0 > TAU - 0.01
        lo = lo if callable(lo) else (lambda q, k=lo: k)
        hi = hi if callable(hi) else (lambda q, k=hi: k)
        v, cols = [], n if full else n + 1
        for side in (0, 1):
            for j in range(m + 1):
                for i in range(cols):
                    a = a0 + (a1 - a0) * i / n
                    q = (a - FRONT + math.pi) % TAU - math.pi
                    z = lo(q) + (hi(q) - lo(q)) * j / m
                    edge = (0.72 if m == 4 and full else 0.45) if side and (j in (0, m) or (not full and i in (0, n))) else 1.0     # (rounded edges)
                    bump = ridge * max(0.0, 1 - abs(q) / 0.8) if side else 0.0
                    v.append(P(a, z, off + (thick * edge + bump if side else 0)))
        k = cols * (m + 1)
        f = []
        for j in range(m):
            for i in range(n):
                p, r = j * cols + i, j * cols + (i + 1) % cols
                f += [[p, r, r + cols, p + cols], [k + p, k + r, k + r + cols, k + p + cols]]
        for i in range(n):
            for j in (0, m):
                p, r = j * cols + i, j * cols + (i + 1) % cols
                f.append([p, r, k + r, k + p])
        if not full:
            for j in range(m):
                for i in (0, n):
                    p = j * cols + i
                    f.append([p, p + cols, k + p + cols, k + p])
        return flat(smooth(S.mesh(v, f), 42), c)

    def rivet(q, z, off, r=0.02):
        p = P(FRONT + q, z, off)
        o = lib.sphere("r", r, p, W, segments=6)
        flat(o, tuple(min(1, k * 1.2) for k in trim))

    A = (FRONT - math.pi, FRONT + math.pi)
    slant = 0.07 if kind == "bracer" else 0.0
    top = (lambda q: H - 0.005 - slant * (0.5 - 0.5 * math.cos(q))) if slant else (lambda q: H - 0.005)
    patch(*A, 0.0, top, -0.035, 0.035, shell, n=28, m=5)                       # the shell: open at both ends
    rim = 0.075 * (1.15 if kind == "cuisse" else 1)
    patch(*A, 0.0, rim, -0.045, 0.072, trim, n=28, m=4)                        # rolled rims
    patch(*A, lambda q: top(q) - rim, top, -0.045, 0.074, trim, n=28, m=4)
    y_at = lambda z, off=0.0: P(FRONT, z, off).y
    if kind == "bracer":
        patch(FRONT - 1.0, FRONT + 1.0, lambda q: 0.10 + 0.05 * abs(q), lambda q: top(q) - 0.10 - 0.04 * abs(q), 0.0, 0.035, plate, m=5, ridge=0.012)
        for s in (-1, 1):       # the plate's gold edges
            patch(FRONT + s * 1.0 - 0.09, FRONT + s * 1.0 + 0.09, 0.08, lambda q: top(q) - 0.08, 0.0, 0.055, trim, n=2, m=5)
        for z in (0.20, 0.52):
            patch(FRONT + 1.08, FRONT + TAU - 1.08, z - 0.035, z + 0.035, 0.0, 0.03, strap, n=18, m=1)
            for q in (1.35, -1.35):
                rivet(q, z, 0.035, 0.022)
        emblem(sign, y_at(0.38, 0.047), 0.385, 0.165, trim, plate, stone)
    elif kind == "greave":
        patch(FRONT - 1.15, FRONT + 1.15, lambda q: 0.09 + 0.03 * abs(q), lambda q: 0.66 - 0.10 * abs(q), 0.0, 0.035, plate, m=6, ridge=0.03)
        patch(FRONT - 0.07, FRONT + 0.07, 0.09, 0.62, 0.05, 0.03, trim, n=2, m=5)        # the shin's ridge
        patch(FRONT - 1.2, FRONT + 1.2, lambda q: 0.56 + 0.10 * abs(q) ** 1.3, lambda q: 0.90, 0.035, 0.04, plate, m=4, ridge=0.02)   # the knee plate over it
        patch(FRONT - 1.24, FRONT + 1.24, lambda q: 0.53 + 0.10 * abs(q) ** 1.3, lambda q: 0.585 + 0.10 * abs(q) ** 1.3, 0.035, 0.055, trim, m=1, ridge=0.02)
        for z in (0.24, 0.47):
            patch(FRONT + 1.2, FRONT + TAU - 1.2, z - 0.04, z + 0.04, 0.0, 0.032, strap, n=18, m=1)
            for q in (1.42, -1.42):
                rivet(q, z, 0.036, 0.026)
            b = P(FRONT + math.pi, z, 0.04)        # one buckle at the back of each strap
            o = lib.box("Buckle", (0.13, 0.03, 0.12), b, W)
            flat(bevel(o, 0.012, 1), trim)
            flat(lib.box("Hole", (0.07, 0.035, 0.06), b, W), tuple(q * 0.6 for q in strap))
        emblem(sign, y_at(0.735, 0.10), 0.735, 0.15, trim, plate, stone)
    else:
        def point(depth, base):
            return lambda q: base - depth * max(0.0, 1 - abs(q) / 1.05)
        for s in (-1, 1):        # side plates, overlapping downwards
            for k in range(3):
                z = 0.20 + k * 0.17
                patch(FRONT + s * 1.75 - 0.75, FRONT + s * 1.75 + 0.75, z - 0.04, z + 0.16, 0.01 * k, 0.035, plate, n=10, m=2)
                patch(FRONT + s * 1.75 - 0.75, FRONT + s * 1.75 + 0.75, z - 0.055, z - 0.02, 0.01 * k, 0.045, trim, n=10, m=1)
        patch(FRONT - 1.05, FRONT + 1.05, point(0.16, 0.30), 0.60, 0.02, 0.045, plate, m=5, ridge=0.015)       # the front shield
        patch(FRONT - 1.08, FRONT + 1.08, point(0.16, 0.265), point(0.16, 0.325), 0.02, 0.065, trim, m=1, ridge=0.015)
        patch(*A, 0.62, 0.74, 0.02, 0.045, strap, n=28, m=2)                                                    # the belt
        b = P(FRONT + math.pi, 0.68, 0.07)
        flat(bevel(lib.box("Buckle", (0.2, 0.04, 0.17), b, W), 0.015, 1), trim)
        flat(lib.box("Hole", (0.11, 0.045, 0.09), b, W), tuple(q * 0.6 for q in strap))
        for q in (0.75, -0.75, 1.5, -1.5, 2.3, -2.3):
            rivet(q, 0.68, 0.065, 0.026)
        emblem(sign, y_at(0.42, 0.075), 0.43, 0.155, trim, plate, stone)


# ---- shoulder pads (2026-12-25, the 20 cycles: the cut Tripo pads were torn and black in front) ----------------------------
# One closed cap round the blocky upper arm: the arm is 1 x 1 x 1.17, its top at z = 0, its middle at x = y = 0. Built for
# the right arm (outward = -x); the left one is its mirror image with the same paint. PadCentres gets the arm's box.
PAD_STYLE = {   # lames under the dome, pointed edges, standing collar at the neck side, something on top
    "brambleguard": (2, 0.10, False, "leaves"), "cinderforge": (1, 0.0, True, None), "hearthwatch": (2, 0.05, False, None),
    "lanternwood": (1, 0.12, False, None), "moonstone": (2, 0.09, True, None), "riftkeeper": (2, 0.07, True, "crystals"),
    "rimewarden": (1, 0.08, True, "ice"), "suncrest": (1, 0.0, True, None)}


def pad(which):
    shell, plate, trim, strap, stone, sign = SETS[which]
    lames, point, collar, top = PAD_STYLE[which]
    if which == "lanternwood":
        trim = (0.58, 0.33, 0.16)       # (the brown hem of its cape)
    OUT, CROWN = math.pi, 0.25

    def P(a, s, off=0.0):
        """a point of the cap: s < 0 down the arm's side (studs), 0 to 1 over the crown"""
        th = max(0.0, min(1.0, s)) * math.pi / 2
        n = 5.0 - 2.0 * math.sin(th)
        ca, sa = math.cos(a), math.sin(a)
        ex = 2 / n
        ux, uy = math.copysign(abs(ca) ** ex, ca), math.copysign(abs(sa) ** ex, sa)
        k, up = math.cos(th) ** 0.8, math.sin(th) ** 0.9
        side = 0.5 - 0.5 * ux * k                                               # (1 outside, 0 at the neck: the shoulder falls away outwards)
        rx = 0.53 + (0.05 if ca < 0 else 0.0) + max(0.0, -s) * (0.16 if ca < 0 else 0.0)       # (flares a little outside)
        ry = 0.545 + max(0.0, -s) * 0.09
        lean = 0.10 * math.sin(th)
        up *= 1.25 - 0.45 * side
        return Vector((ux * (rx * k + off * max(0.15, math.cos(th))) + lean, uy * (ry * k + off * max(0.15, math.cos(th))), min(s, 0.0) + CROWN * up + off * math.sin(th)))

    def patch(a0, a1, lo, hi, off, thick, c, n=36, m=6, edge=0.55):
        full = a1 - a0 > TAU - 0.01
        lo = lo if callable(lo) else (lambda q, k=lo: k)
        hi = hi if callable(hi) else (lambda q, k=hi: k)
        v, cols = [], n if full else n + 1
        for side in (0, 1):
            for j in range(m + 1):
                for i in range(cols):
                    a = a0 + (a1 - a0) * i / n
                    q = (a - OUT + math.pi) % TAU - math.pi
                    s = lo(q) + (hi(q) - lo(q)) * j / m
                    rim = edge if side and (j == 0 or (j == m and hi(q) < 0.98) or (not full and i in (0, n))) else 1.0
                    v.append(P(a, s, off + (thick * rim if side else 0)))
        k = cols * (m + 1)
        f = []
        for j in range(m):
            for i in range(n):
                p, r = j * cols + i, j * cols + (i + 1) % cols
                f += [[p, r, r + cols, p + cols], [k + p, k + r, k + r + cols, k + p + cols]]
        for i in range(n):
            for j in (0, m):
                p, r = j * cols + i, j * cols + (i + 1) % cols
                f.append([p, r, k + r, k + p])
        if not full:
            for j in range(m):
                for i in (0, n):
                    p = j * cols + i
                    f.append([p, p + cols, k + p + cols, k + p])
        return flat(smooth(S.mesh(v, f), 42), c)

    def rivet(q, s, off, r=0.026):
        o = lib.sphere("r", r, P(OUT + q, s, off), W, segments=6)
        flat(o, tuple(min(1, k * 1.2) for k in trim))

    def tip(q, wide=1.0):          # a soft point in the middle of the outside
        return max(0.0, 1 - abs(q) / wide)
    A = (OUT - math.pi, OUT + math.pi)
    reach = 1.95                    # (the lames: from the chest's edge round the outside to the back)
    dark = tuple(q * 0.72 for q in plate)
    low = [-0.30 - 0.15 * i for i in range(lames + 1)]
    # the lames, the lowest first, each one under the plate above it
    for i in range(lames, 0, -1):
        off = 0.075 - 0.035 * i
        edge = lambda q, b=low[i]: b - point * tip(q)
        patch(OUT - reach, OUT + reach, edge, lambda q, b=low[i - 1]: b + 0.08, off, 0.045, dark if i % 2 else plate, m=3)
        patch(OUT - reach - 0.03, OUT + reach + 0.03, lambda q, e=edge: e(q) - 0.012, lambda q, e=edge: e(q) + 0.055, off, 0.066, trim, m=1, edge=0.8)
        for q in (1.55, -1.55):
            rivet(q, low[i] + 0.11, off + 0.05)
    # the dome, all round; at the neck side it ends on the chest piece's shoulder
    inner = lambda q: 0.5 - 0.5 * math.cos(min(math.pi, max(0.0, abs(q) - 1.35) * 1.9))      # (0 outside, 1 at the neck side)
    edge = lambda q: (low[0] - point * tip(q)) * (1 - inner(q)) - 0.02 * inner(q)
    patch(*A, edge, 0.9999, 0.06, 0.055, plate, n=44, m=10)
    patch(*A, lambda q: edge(q) - 0.015, lambda q: edge(q) + 0.105, 0.06, 0.09, trim, n=44, m=2, edge=0.75)
    if collar:                      # the raised band that keeps blows off the neck
        def arch(x0, x1, h, w, c, r):
            pts = [(-w, -0.10)]
            for i in range(17):
                t = math.pi - i / 16 * math.pi
                pts.append((math.copysign(abs(math.cos(t)) ** 0.62, math.cos(t)) * w, math.sin(t) ** 0.62 * h))
            pts.append((w, -0.10))
            v = [(x, y, z) for x in (x0, x1) for y, z in pts]
            n = len(pts)
            o = S.mesh(v, [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], r, 2)
            return flat(o, c)
        arch(0.36, 0.62, 0.43, 0.60, trim, 0.035)
        arch(0.43, 0.56, 0.455, 0.622, plate, 0.015)
    # the set's sign on the outside
    before = set(bpy.context.scene.objects)
    z = -0.045
    emblem(sign, 0.0, 0.0, 0.225, trim, plate, stone)
    made = [o for o in bpy.context.scene.objects if o not in before]
    spot = P(OUT, z, 0.115)
    from mathutils import Matrix
    turn = Matrix.Translation((spot.x - 0.012, 0, z)) @ Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Rotation(math.radians(-7), 4, "X")
    bpy.context.view_layer.update()
    for o in made:
        o.matrix_world = turn @ o.matrix_world
    for q in (0.95, -0.95):
        rivet(q, low[0] + 0.15, 0.115)
    def spike(q, at, h, r, c, stand=0.55):
        """a crystal growing out of the dome at angle q (0 outside) and height at (0 to 1 over the crown), leaning with it"""
        foot, tipp = P(OUT + q, at, 0.05), P(OUT + q, at, 0.4)
        d = (tipp - foot).normalized() * (1 - stand) + Vector((0, 0, stand))
        o = S.crystal((0, 0, 0), h, r, (0, 0), q, c)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = d.to_track_quat("Z", "Y")
        o.location = foot
    if top == "crystals":
        c = (0.62, 0.28, 0.88)
        for q, at, h, r in ((0.0, 0.62, 0.52, 0.125), (0.75, 0.50, 0.36, 0.10), (-0.75, 0.50, 0.40, 0.105), (0.35, 0.36, 0.22, 0.07), (-0.4, 0.34, 0.24, 0.07), (1.9, 0.80, 0.34, 0.09), (-1.9, 0.80, 0.30, 0.09)):
            spike(q, at, h, r, c)
    elif top == "ice":
        c = (0.50, 0.80, 0.98)
        for q, at, h, r in ((0.0, 0.64, 0.46, 0.13), (0.8, 0.52, 0.30, 0.10), (-0.8, 0.52, 0.30, 0.10)):
            spike(q, at, h, r, c)
    elif top == "leaves":           # broad leaves lying over the crown, points outwards
        for a, size, lift in ((0.95, 0.9, 0.0), (-0.95, 0.9, 0.0), (0.0, 1.0, 0.02)):
            half = ((0.0, 0.0), (0.09, 0.10), (0.17, 0.24), (0.13, 0.30), (0.17, 0.42), (0.08, 0.54), (0.0, 0.70))
            v, f = [], []
            for t in (0.0, 0.028):
                for x, d in half:
                    for k in (-1, 0, 1):
                        px, py = k * x * size, d * size
                        ang = OUT + a
                        X, Y = 0.24 + math.cos(ang) * py - math.sin(ang) * px, math.sin(ang) * py + math.cos(ang) * px
                        # down onto the dome: the cap's height above this spot
                        best = min((P(OUT + i * 0.1, j / 24, 0.118) for i in range(-31, 32) for j in range(0, 25)), key=lambda p: (p.x - X) ** 2 + (p.y - Y) ** 2)
                        v.append((X, Y, best.z + lift + t + (0.022 if k == 0 else 0.0)))
            n = len(half) * 3
            for t in (0, n):
                for i in range(len(half) - 1):
                    for k in (0, 1):
                        p = t + i * 3 + k
                        f.append([p, p + 1, p + 4, p + 3])
            for i in range(len(half) - 1):
                for k in (0, 2):
                    p = i * 3 + k
                    f.append([p, p + 3, n + p + 3, n + p])
            flat(S.mesh(v, f), tuple(min(1, q * (1.2 if a else 1.45)) for q in plate))


# ---- sleeves (2026-12-25, the 20 cycles: the upper arm wore the forearm's guard a second time, so the arm read as two boxes with
# their rims standing out). What shows between shoulder pad and forearm guard, 1 x 1 x 1.17 like the blocky arm: plate sets get
# lames, mail sets a mail sleeve, cloth sets a folded sleeve. It narrows to the elbow, so the forearm guard's rim goes over it.
SLEEVE_STYLE = {"cinderforge": "lames", "riftkeeper": "lames", "suncrest": "lames", "hearthwatch": "mail", "moonstone": "mail", "rimewarden": "mail",
                "brambleguard": "cloth", "lanternwood": "cloth"}


def sleeve(which):
    shell, plate, trim, strap, stone, sign = SETS[which]
    style = SLEEVE_STYLE[which]
    H = 1.17
    if which == "lanternwood":
        trim = (0.58, 0.33, 0.16)

    def P(a, z, off=0.0, fold=0.0):
        t = min(1.0, max(0.0, z / H))
        k = 0.405 + 0.055 * min(1.0, t / 0.35) ** 0.8                 # (half width: 0.405 at the elbow, 0.46 from a third up)
        c, s_ = math.cos(a), math.sin(a)
        e = 2 / 4.6
        k += off + fold * math.sin(3 * a + 5.0 * t + 0.6) * (1 - t) ** 0.4
        return Vector((math.copysign(abs(c) ** e, c) * k, math.copysign(abs(s_) ** e, s_) * k, z))

    def tube(lo, hi, off, thick, c, n=40, m=2, edge=0.5, fold=0.0, closed=False):
        """a band round the arm; lo and hi give its edges by angle from the front; closed: a solid plug, no inside"""
        lo = lo if callable(lo) else (lambda q, k=lo: k)
        hi = hi if callable(hi) else (lambda q, k=hi: k)
        v = []
        for side in ((1,) if closed else (0, 1)):
            for j in range(m + 1):
                for i in range(n):
                    a = i / n * TAU
                    q = (a - FRONT + math.pi) % TAU - math.pi
                    rim = edge if j in (0, m) else 1.0
                    v.append(P(a, lo(q) + (hi(q) - lo(q)) * j / m, off + (thick * rim if side else 0), fold))
        k, f = n * (m + 1), []
        for j in range(m):
            for i in range(n):
                p, r = j * n + i, j * n + (i + 1) % n
                f.append([p, r, r + n, p + n])
                if not closed:
                    f.append([k + p, k + r, k + r + n, k + p + n])
        if closed:
            f += [list(range(n)), [m * n + i for i in range(n)]]
        else:
            for i in range(n):
                for j in (0, m):
                    p, r = j * n + i, j * n + (i + 1) % n
                    f.append([p, r, k + r, k + p])
        return flat(smooth(S.mesh(v, f), 40), c)

    def rivet(q, z, off, r=0.028):
        flat(lib.sphere("r", r, P(FRONT + q, z, off), W, segments=6), tuple(min(1, k * 1.2) for k in trim))
    under = {"lames": tuple(q * 0.62 for q in plate), "mail": tuple(0.55 + 0.25 * q for q in shell), "cloth": tuple(q * 0.95 for q in plate)}[style]
    tube(0.0, H, 0.0, 0.0, under, m=14, edge=1.0, fold=0.012 if style == "cloth" else 0.0, closed=True)
    if style == "lames":            # the higher plate lies over the lower one, each with its bright edge and a soft point outside
        dip = lambda q: 0.035 * max(0.0, 1 - abs(abs(q) - math.pi / 2) / 0.9)
        for i, (z, off) in enumerate(((0.10, 0.004), (0.36, 0.014), (0.62, 0.024), (0.88, 0.034))):
            low = lambda q, z=z: z - dip(q)
            tube(low, lambda q, z=z: z + 0.30, off - 0.02, 0.036, plate, m=3, edge=0.8)
            tube(lambda q, l=low: l(q) - 0.012, lambda q, l=low: l(q) + 0.045, off - 0.02, 0.05, trim, m=1, edge=1.0)
            for q in (0.0, math.pi):
                rivet(q, z + 0.105, off + 0.012)
    else:
        tube(0.05, 0.15, -0.01, 0.036, trim, m=3, edge=0.55)                     # the hem
        tube(0.40, 0.52, -0.01, 0.034, strap, m=3, edge=0.6)                     # one strap with its buckle in front
        b = P(FRONT, 0.46, 0.028)
        flat(bevel(lib.box("Buckle", (0.19, 0.035, 0.17), b, W), 0.015, 1), tuple(min(1, k * 1.1) for k in trim))
        flat(lib.box("Hole", (0.10, 0.04, 0.085), b, W), tuple(q * 0.6 for q in strap))
        for q in (0.8, -0.8, 2.4, -2.4):
            rivet(q, 0.46, 0.022, 0.024)


# ---- weapons ----------------------------------------------------------------------------------------------------------
def blade(stations, c, edge, groove, fuller=0.0):
    """a blade along +Z. stations: (z, middle x, half width, half thickness); a flat, two true bevels and a sunk groove"""
    v = []
    for z, x, w, t in stations:
        q = w * 0.62
        g = min(w * 0.24, 0.12) if fuller else w * 0.12
        d = t * (1 - fuller) if fuller else t * 1.1
        v += [(x - w, 0, z), (x - q, -t, z), (x - g, -t, z), (x, -d, z), (x + g, -t, z), (x + q, -t, z), (x + w, 0, z),
              (x + q, t, z), (x + g, t, z), (x, d, z), (x - g, t, z), (x - q, t, z)]
    n = 12
    f = [list(range(n)), [(len(stations) - 1) * n + i for i in range(n)]]
    kinds = []
    for j in range(len(stations) - 1):
        for i in range(n):
            f.append([j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i])
            kinds.append(1 if i in (0, 5, 6, 11) else 2 if i in (2, 3, 8, 9) else 0)
    o = S.mesh(v, f)
    o.data.materials.clear()
    for col in (c, edge, groove if fuller else c):
        o.data.materials.append(paint.flat(col))
    for p in o.data.polygons:
        p.material_index = 0 if p.index < 2 else kinds[p.index - 2]
    o["htd_paint"] = True
    return o


def wrap(z0, z1, r, c, turns, squash=1.0):
    """a grip wound with leather: overlapping slanted turns"""
    flat(lib.cylinder("core", r * 0.86, z1 - z0, (0, 0, (z0 + z1) / 2), W, vertices=12), tuple(q * 0.45 for q in c))
    h = (z1 - z0) / turns
    for i in range(turns):
        z = z0 + (i + 0.5) * h
        o = lathe(((r * 0.88, -h * 0.5), (r * 1.02, -h * 0.34), (r * 1.04, h * 0.2), (r * 0.9, h * 0.5)), 12, tuple(q * (1.0 + 0.1 * (i % 2)) for q in c), (0, 0, z))
        o.rotation_euler = (0.0, 0.16, 0)


def sword(kind, c, edge, groove, metal, grip, stone):
    if kind == "long":
        g0, g1, L, gw = 0.32, 1.12, 4.6, 0.62
        lathe(((0.02, 0), (0.17, 0.07), (0.2, 0.18), (0.13, 0.3), (0.1, 0.34)), 10, metal)
        wrap(g0, g1, 0.125, grip, 7)
        blade([(1.2, 0, 0.27, 0.085), (2.6, 0, 0.25, 0.08), (3.75, 0, 0.225, 0.07), (4.2, 0, 0.13, 0.05), (4.6, 0, 0.006, 0.006)], c, edge, groove, 0.55)
        lathe(((0.24, 1.36), (0.2, 1.46)), 4, tuple(q * 0.6 for q in metal)).scale = (1.35, 0.7, 1)
        half = ((0.0, 1.02), (0.28, 1.08), (0.5, 1.0), (0.62, 1.12), (0.52, 1.24), (0.3, 1.3), (0.2, 1.46), (0.0, 1.5))
    elif kind == "great":
        g0, g1, L, gw = 0.42, 1.75, 6.6, 0.97
        lathe(((0.02, 0), (0.22, 0.09), (0.27, 0.24), (0.17, 0.4), (0.13, 0.46)), 10, metal)
        wrap(g0, g1, 0.16, grip, 10)
        blade([(1.85, 0, 0.42, 0.12), (2.5, 0, 0.44, 0.12), (4.4, 0, 0.41, 0.11), (5.6, 0, 0.38, 0.1), (6.1, 0, 0.24, 0.07), (6.6, 0, 0.008, 0.008)], c, edge, groove, 0.5)
        half = ((0.0, 1.6), (0.4, 1.68), (0.75, 1.5), (0.97, 1.72), (0.82, 1.92), (0.5, 1.98), (0.3, 2.3), (0.0, 2.55))
    else:   # a curved single edge
        g0, g1, L, gw = 0.24, 0.98, 3.4, 0.44
        lathe(((0.02, 0), (0.14, 0.06), (0.16, 0.14), (0.1, 0.26)), 10, metal)
        wrap(g0, g1, 0.115, grip, 6)
        st = []
        for i in range(10):
            t = i / 9
            z = 1.05 + 2.35 * t
            st.append((z, 0.30 * math.sin(t * 2.5) - 0.28 * t * t + 0.02, (0.17 + 0.07 * math.sin(t * 2.6)) * (1 if t < 0.72 else max(0.02, (1 - t) / 0.28) ** 0.7), 0.055 * (1 - 0.75 * t ** 3) + 0.003))
        n = 6
        v = []
        for z, x, w, t in st:       # a thick spine at -x, the bevel running out to the edge at +x
            v += [(x - w, -t * 0.7, z), (x - w * 0.45, -t, z), (x + w, 0, z), (x + w * 0.999, 0.002, z), (x - w * 0.45, t, z), (x - w, t * 0.7, z)]
            v[-3 - 0] = v[-3]
        f, kinds = [list(range(n)), [(len(st) - 1) * n + i for i in range(n)]], []
        for j in range(len(st) - 1):
            for i in range(n):
                f.append([j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i])
                kinds.append((0, 1, 1, 1, 0, 2)[i])
        o = S.mesh(v, f)
        o.data.materials.clear()
        for col in (c, edge, tuple(q * 0.6 for q in groove)):
            o.data.materials.append(paint.flat(col))
        for p in o.data.polygons:
            p.material_index = 0 if p.index < 2 else kinds[p.index - 2]
        o["htd_paint"] = True
        half = ((0.0, 0.9), (0.26, 0.93), (0.42, 0.84), (0.46, 0.98), (0.3, 1.08), (0.15, 1.16), (0.0, 1.22))
    pts = list(half) + [(-x, z) for x, z in reversed(half[1:-1])]
    d = 0.17 if kind != "great" else 0.21
    outline(pts, -d, d, metal, 0.035)
    zg = {"long": 1.2, "great": 1.86, "twin": 1.03}[kind]
    rg = {"long": 0.13, "great": 0.2, "twin": 0.09}[kind]
    for s in (-1, 1):
        o = gem(0, -d - 0.005, zg, rg, stone, 6, 0.6)
        if s > 0:
            o.rotation_euler = (0, 0, math.pi)


def staff(which):
    wood, gold, stone = {"": ((0.44, 0.27, 0.16), (0.92, 0.68, 0.24), (0.72, 0.86, 0.98)), "lanternwood": ((0.40, 0.21, 0.13), (0.95, 0.72, 0.26), (0.96, 0.94, 0.86)),
                         "cinderforge": ((0.27, 0.20, 0.20), (0.86, 0.42, 0.14), (0.88, 0.89, 0.94)), "hearthwatch": ((0.46, 0.15, 0.13), (0.82, 0.56, 0.24), (0.95, 0.92, 0.84)),
                         "moonstone": ((0.20, 0.27, 0.47), (0.84, 0.84, 0.88), (0.88, 0.94, 1.0))}[which]
    thick = which in ("lanternwood", "cinderforge")      # (side by side the live ones won: "expressive twisted wood, substantial claws")
    n = 14 if thick else 10
    v, rows = [], 40 if thick else 26
    for j in range(rows + 1):       # the shaft: straight, tapered, a soft twist cut into it
        z = 0.2 + 4.3 * j / rows
        for i in range(n):
            a = i / n * TAU
            r = (0.155 - 0.02 * j / rows) * (1 + 0.13 * math.cos(2 * a - z * 3.2) * (0 if which == "moonstone" else 1))
            wx = wy = 0.0
            if thick:                   # two thick strands wound round each other, the whole staff a little crooked
                r = 0.215 * (1 + 0.24 * math.cos(2 * a - z * 3.4)) * (1.06 - 0.03 * z)
                wx, wy = 0.05 * math.sin(z * 2.1), 0.04 * math.sin(z * 1.7 + 1)
            v.append((math.cos(a) * r + wx, math.sin(a) * r + wy, z))
    f = [list(range(n)), [rows * n + i for i in range(n)]]
    for j in range(rows):
        f += [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for i in range(n)]
    o = flat(smooth(S.mesh(v, f), 60), wood)
    if which == "cinderforge":      # glowing veins follow the twist
        for s in (0, 1):
            pts = [(math.cos(z * 1.7 + math.pi / 2 + s * math.pi) * 0.155 + 0.05 * math.sin(z * 2.1), math.sin(z * 1.7 + math.pi / 2 + s * math.pi) * 0.155 + 0.04 * math.sin(z * 1.7 + 1), z) for z in [0.5 + 0.2 * k for k in range(20)]]
            for a, b in zip(pts, pts[1:]):
                flat(S.beam(a, b, 0.028, verts=5), (1.0, 0.52, 0.12))
    lathe(((0.02, 0), (0.15, 0.05), (0.23, 0.18), (0.21, 0.36), (0.16, 0.42)) if not thick else ((0.02, 0), (0.2, 0.05), (0.31, 0.2), (0.29, 0.42), (0.22, 0.5)), 12, gold)
    for z in () if not thick else (1.55, 3.0):
        lathe(((0.2, z - 0.13), (0.305, z - 0.09), (0.305, z + 0.09), (0.2, z + 0.13)), 14, gold, (0.05 * math.sin(z * 2.1), 0.04 * math.sin(z * 1.7 + 1), 0))
    for z in (1.3, 2.1, 3.3) if not thick else ():
        lathe(((0.15, z - 0.09), (0.195, z - 0.06), (0.195, z + 0.06), (0.15, z + 0.09)), 14, gold)
    if which == "hearthwatch":
        wrap(2.2, 3.2, 0.165, (0.62, 0.18, 0.14), 6)
    lathe(((0.13, 4.3), (0.24, 4.36), (0.27, 4.5), (0.2, 4.62), (0.24, 4.74), (0.34, 4.86), (0.2, 4.95)), 14, gold)
    if which == "moonstone":
        pts = [(math.cos(a) * 0.7, 5.5 + math.sin(a) * 0.7) for a in [2.2 + i / 22 * 5.0 for i in range(23)]]
        pts += [(math.cos(a) * 0.44, 5.62 + math.sin(a) * 0.46) for a in [7.25 - i / 16 * 5.1 for i in range(17)]]
        outline(pts, -0.13, 0.13, (0.90, 0.90, 0.92), 0.045)
        pts = [(math.cos(a) * 0.62, 5.5 + math.sin(a) * 0.62) for a in [2.75 + i / 14 * 3.9 for i in range(15)]]
        pts += [(math.cos(a) * 0.53, 5.56 + math.sin(a) * 0.55) for a in [6.65 - i / 14 * 3.9 for i in range(15)]]
        for s in (-1, 1):
            outline(pts, s * 0.145, s * 0.1, (0.34, 0.46, 0.74), 0.0)
        S.crystal((0, 0, 5.12), 1.05, 0.23, (0, 0), 0.3, stone)
        lathe(((0.2, 4.85), (0.24, 5.0), (0.14, 5.12)), 10, gold)
    else:
        claws = 3 if which != "hearthwatch" else 4
        for i in range(claws):
            a = i / claws * TAU + (FRONT + math.pi / claws)
            d = Vector((math.cos(a), math.sin(a), 0))
            path = [d * 0.2 + Vector((0, 0, 4.78)), d * 0.50 + Vector((0, 0, 4.95)), d * 0.69 + Vector((0, 0, 5.25)), d * 0.66 + Vector((0, 0, 5.6)), d * 0.5 + Vector((0, 0, 5.88))]
            flat(S.horn(path, 0.21 if thick else 0.125), gold)
        if which == "hearthwatch":
            o = lib.sphere("Orb", 0.47, (0, 0, 5.45), W, segments=18)
            flat(o, stone)
            lathe(((0.3, 4.9), (0.42, 5.04), (0.36, 5.14)), 14, gold)
            for i, (x0, y0, ln, sw) in enumerate(((0.17, -0.1, 1.55, 0.42), (0.1, 0.16, 1.2, 0.3))):      # two cloth tails swinging clear of the shaft
                v, m = [], 8
                for e in (-0.02, 0.02):
                    for k in range(m + 1):
                        t = k / m
                        w = 0.15 * (1 - 0.35 * t)
                        x = x0 + sw * math.sin(t * 1.5) + 0.04 * math.sin(t * 9)
                        z = 4.25 - ln * t
                        cut = 0.16 if k == m else 0
                        v += [(x, y0 + e - w, z + cut), (x + 0.03, y0 + e, z), (x, y0 + e + w, z + cut)]
                k0 = 3 * (m + 1)
                f = []
                for k in range(m):
                    for q in (0, 1):
                        p = k * 3 + q
                        f += [[p, p + 1, p + 4, p + 3], [k0 + p, k0 + p + 1, k0 + p + 4, k0 + p + 3]]
                    for q in (0, 2):
                        p = k * 3 + q
                        f.append([p, p + 3, k0 + p + 3, k0 + p])
                for p in (0, 1, 3 * m, 3 * m + 1):
                    f.append([p, p + 1, k0 + p + 1, k0 + p])
                flat(S.mesh(v, f), (0.78, 0.18, 0.14) if i == 0 else (0.62, 0.13, 0.11))
            lathe(((0.15, 4.12), (0.21, 4.17), (0.21, 4.29), (0.15, 4.34)), 14, gold)
        else:
            o = S.crystal((0, 0, 4.86), 1.34, 0.40, (0, 0), 0.26, stone)
            lathe(((0.3, 4.84), (0.36, 4.94), (0.3, 5.04)), 12, tuple(q * 0.7 for q in gold))


def wrench(which):
    metal, edge, gold, grip, stone = {"": ((0.44, 0.47, 0.53), (0.72, 0.76, 0.82), (0.86, 0.62, 0.24), (0.52, 0.27, 0.15), (0.96, 0.96, 0.98)),
                                      "suncrest": ((0.90, 0.66, 0.24), (0.98, 0.84, 0.46), (0.86, 0.58, 0.18), (0.55, 0.27, 0.14), (1.0, 0.97, 0.88)),
                                      "riftkeeper": ((0.60, 0.46, 0.72), (0.86, 0.76, 0.93), (0.84, 0.66, 0.80), (0.42, 0.16, 0.56), (0.70, 0.32, 0.95))}[which]
    lathe(((0.02, 0), (0.16, 0.04), (0.22, 0.14), (0.2, 0.28), (0.15, 0.33)), 12, gold)
    wrap(0.3, 1.45, 0.165, grip, 8)
    lathe(((0.17, 1.42), (0.22, 1.47), (0.22, 1.58), (0.17, 1.64)), 12, gold)
    if which == "riftkeeper":       # a crescent head, its tips closing over a violet stone
        neck = [(-0.13, 1.6), (0.13, 1.6), (0.17, 2.15), (-0.17, 2.15)]
        outer = [(math.cos(a) * 0.62, 2.72 + math.sin(a) * 0.66) for a in [2.15 + i / 20 * 5.13 - 0.0 for i in range(21)]]
        inner = [(math.cos(a) * 0.36, 2.84 + math.sin(a) * 0.40) for a in [7.2 - i / 16 * 5.0 for i in range(17)]]
        top = outer + inner
    else:
        neck = [(-0.14, 1.6), (0.14, 1.6), (0.19, 2.2), (-0.19, 2.2)]
        # an open end: an oval head with a straight, parallel gap a little to one side
        g = 0.21
        a0 = math.asin(g / 0.62)
        outer = [(math.sin(a) * 0.62, 2.68 - math.cos(a) * 0.66) for a in [-(math.pi - a0 * 1.25) + i / 20 * 2 * (math.pi - a0 * 1.25) for i in range(21)]]
        top = outer + [(g, 3.34), (g, 2.74), (0.11, 2.6), (-0.11, 2.6), (-g, 2.74), (-g, 3.34)]
    outline(neck, -0.12, 0.12, metal, 0.03)
    t = 0.17
    outline(top, -t, t, metal, 0.05)
    # bright inner lips and a raised plate on both faces
    if which != "riftkeeper":
        for s in (-1, 1):
            outline([(s * 0.215, 2.76), (s * 0.215, 3.32), (s * 0.17, 3.30), (s * 0.17, 2.78)], -t * 0.85, t * 0.85, edge, 0.0)
    for s in (-1, 1):
        zc = 2.28 if which != "riftkeeper" else 2.3
        o = lib.cylinder("Boss", 0.2, 0.08, (0, s * (t + 0.02), zc), W, vertices=12, rotation=(math.pi / 2, 0, 0))
        flat(bevel(o, 0.02, 1), gold)
        if which == "suncrest":
            pts = [(math.cos(i / 16 * TAU) * (0.3 if i % 2 == 0 else 0.17), zc + math.sin(i / 16 * TAU) * (0.3 if i % 2 == 0 else 0.17)) for i in range(16)]
            outline(pts, s * (t + 0.035), s * (t - 0.02), (0.98, 0.80, 0.34), 0.0)
        o = gem(0, -(t + 0.055), zc, 0.13 if which != "riftkeeper" else 0.19, stone, 6 if which != "riftkeeper" else 4, 0.6, 1.0 if which != "riftkeeper" else 1.35)
        if s > 0:
            o.rotation_euler = (0, 0, math.pi)


p = name.split("_")
kind, which = p[1], (p[-1] if p[-1] in SETS else "")
STEEL, EDGE, GROOVE = (0.66, 0.70, 0.77), (0.88, 0.91, 0.96), (0.42, 0.47, 0.56)
if kind in ("bracer", "greave", "cuisse"):
    guard(kind, which)
elif kind == "padr":
    pad(which)
elif kind == "sleeve":
    sleeve(which)
elif kind == "staff":
    staff(which)
elif kind == "wrench":
    wrench(which)
elif name == "gear_sword_long_moonstone":
    sword("long", (0.74, 0.78, 0.86), (0.93, 0.95, 1.0), (0.38, 0.47, 0.66), (0.82, 0.82, 0.86), (0.20, 0.27, 0.48), (0.88, 0.94, 1.0))
elif name == "gear_sword_great_hearthwatch":
    sword("great", STEEL, EDGE, GROOVE, (0.80, 0.55, 0.24), (0.56, 0.15, 0.12), (0.96, 0.93, 0.86))
elif name == "gear_sword_twin":
    sword("twin", STEEL, EDGE, GROOVE, (0.86, 0.62, 0.24), (0.48, 0.27, 0.16), (0.95, 0.95, 0.98))
elif name == "gear_sword_twin_hearthwatch":
    sword("twin", STEEL, EDGE, GROOVE, (0.80, 0.52, 0.22), (0.58, 0.15, 0.12), (0.96, 0.93, 0.86))
else:
    raise SystemExit("unknown piece " + name)

for o in bpy.context.scene.objects:
    if o.type == "MESH" and not o.get("htd_paint"):
        print("UNPAINTED", o.name)
parts = paint.bake("redo_" + name, out[:-4] + "_paint.png", 1024)
print("TRIANGLES", lib.triangles(parts))
co = [v.co for v in parts[0].data.vertices]
print("BOX", [round(f(c[i] for c in co), 2) for i in range(3) for f in (min, max)])
lib.export_fbx(out)
print("EXPORTED", out)
if kind == "padr":      # the left pad: the mirror image, wearing the same paint
    b = parts[0].data
    lo, hi = [min(v.co[i] for v in b.vertices) for i in range(3)], [max(v.co[i] for v in b.vertices) for i in range(3)]
    size, mid = [q - p for p, q in zip(lo, hi)], [(p + q) / 2 for p, q in zip(lo, hi)]
    for side, m in (("padr", 1), ("padl", -1)):         # (Roblox x = -Blender x; centre: the arm's middle and top in the pad's box)
        print("PADCENTRE gear_%s_%s = { centre = Vector3.new(%.3f, %.3f, %.3f), w = %.3f, d = %.3f }," % (
            side, which, m * mid[0] / size[0], -mid[2] / size[2], -mid[1] / size[1], 1 / size[0], 1 / size[1]))
    for v in b.vertices:
        v.co.x = -v.co.x
    b.flip_normals()
    b.update()
    left = out.replace("padr", "padl")
    lib.export_fbx(left)
    print("EXPORTED", left)
