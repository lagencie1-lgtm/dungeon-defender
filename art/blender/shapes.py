"""Shapes for the props that are built again without a Tripo model (2026-12-24): fitted wedge stones, joined crystals,
draped moss, flames, coiled rope. Every part gets one plain tone; the painter adds the strokes (redo_paint.py)."""
import math

import bmesh
import bpy
from mathutils import Vector, noise

import lib
import paint

W = (1, 1, 1)
rnd = None
count = 0


def setup(generator):
    global rnd
    rnd = generator


def tone(o, c, spread=0.08):
    k = rnd.uniform(1 - spread, 1 + spread)
    return paint.paint(o, None, tuple(min(1.0, v * k) for v in c))


def mesh(verts, faces, round_=0.0, segments=1):
    global count
    count += 1
    me = bpy.data.meshes.new("T%d" % count)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("T%d" % count, me)
    bpy.context.scene.collection.objects.link(o)
    lib._paint(o, W)
    if round_:
        paint.bevel(o, round_, segments)
    return o


def wedge(a0, a1, r0, r1, z0, z1, round_=0.08, steps=2, lean=0.0, sx=1.0, sy=1.0):
    """a stone of a ring: from angle a0 to a1, radius r0 to r1 (sx, sy make the ring an oval)"""
    v, n = [], steps + 1
    for z, k in ((z0, 0.0), (z1, lean)):
        for r in (r0, r1):
            for i in range(n):
                a = a0 + (a1 - a0) * i / steps
                v.append((math.cos(a) * (r - k) * sx, math.sin(a) * (r - k) * sy, z))
    li, lo, hi, ho = 0, n, 2 * n, 3 * n
    f = [[li + i for i in range(n)] + [lo + i for i in reversed(range(n))],
         [hi + i for i in range(n)] + [ho + i for i in reversed(range(n))]]
    for i in range(steps):
        f.append([li + i, li + i + 1, hi + i + 1, hi + i])
        f.append([lo + i, lo + i + 1, ho + i + 1, ho + i])
    f.append([li, lo, ho, hi])
    f.append([li + steps, lo + steps, ho + steps, hi + steps])
    return mesh(v, f, round_)


def slab(points, z0, z1, round_=0.06):
    """a flat stone with any outline"""
    n = len(points)
    v = [(x, y, z0) for x, y in points] + [(x, y, z1) for x, y in points]
    return mesh(v, [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], round_)


def beam(a, b, r0, r1=None, verts=8, square=False, round_=0.0):
    """a pole (or a squared timber) from a to b"""
    a, b = Vector(a), Vector(b)
    d = b - a
    c = lib.cone("beam", r0 * (1.414 if square else 1), d.length, (0, 0, 0), W, vertices=4 if square else verts,
                 radius_top=(r1 if r1 is not None else r0) * (1.414 if square else 1))
    if square:
        for v in c.data.vertices:
            x, y = v.co.x, v.co.y
            v.co.x, v.co.y = (x - y) * 0.7071, (x + y) * 0.7071
        paint.bevel(c, round_ or r0 * 0.22, 1)
    else:
        paint.smooth(c, 50)
    c.rotation_mode = "QUATERNION"
    c.rotation_quaternion = d.to_track_quat("Z", "Y")
    c.location = (a + b) / 2
    return c


CYAN, VIOLET = (0.42, 0.80, 0.95), (0.66, 0.50, 0.94)


def crystal(at, h, r, lean=(0, 0), turn=0.0, c=CYAN, sides=6):
    """one solid crystal with a joined pointed tip, every facet its own light or dark tone"""
    v = []
    for z, k in ((0, 0.78), (h * 0.6, 1.0)):
        v += [(math.cos(i * math.tau / sides) * r * k, math.sin(i * math.tau / sides) * r * k, z) for i in range(sides)]
    v.append((r * 0.2, 0, h))
    f = [list(range(sides))] + [[i, (i + 1) % sides, sides + (i + 1) % sides, sides + i] for i in range(sides)]
    f += [[sides + i, sides + (i + 1) % sides, 2 * sides] for i in range(sides)]
    o = mesh(v, f)
    o.rotation_euler = (lean[0], lean[1], turn)
    o.location = at
    mats = []
    for k in (0.62, 0.82, 1.0, 1.22):
        mats.append(paint.flat(tuple(min(1.0, x * k + (0.08 if k > 1 else 0)) for x in c)))
    o.data.materials.clear()
    for m in mats:
        o.data.materials.append(m)
    for p in o.data.polygons:
        i = p.index - 1
        p.material_index = 0 if i < 0 else ((2, 0, 1, 3, 1, 0)[i % 6] if i < sides else (3, 1, 2, 3, 2, 1)[i % 6])
    o["htd_paint"] = True
    return o


def cluster(at, h, r, n=4, spread=1.0, colours=(CYAN, VIOLET)):
    """one big crystal and smaller ones leaning out of its foot"""
    x, y, z = at
    crystal((x, y, z - 0.1), h, r, (rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1)), rnd.uniform(0, 1), colours[0])
    a0 = rnd.uniform(0, 6)
    for i in range(n - 1):
        a = a0 + i / (n - 1) * math.tau + rnd.uniform(-0.25, 0.25)
        k = rnd.uniform(0.42, 0.68)
        lean = rnd.uniform(0.35, 0.6)
        d = r * 0.85 * spread
        crystal((x + math.cos(a) * d, y + math.sin(a) * d, z - 0.12), h * k, r * (0.45 + 0.4 * k),
                (-math.sin(a) * lean, math.cos(a) * lean), i, colours[(i + 1) % len(colours)])


def drape(at, size, drop=0.5, c=(0.40, 0.56, 0.22), sub=3):
    """a moss mat: lies flat on a stone's top (size x by y) and hangs over its edges in uneven tongues"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1.0, location=(0, 0, 0))
    o = bpy.context.active_object
    seed = rnd.uniform(0, 50)
    for v in o.data.vertices:
        n = v.co.normalized()
        a = math.atan2(n.y, n.x)
        r = 1 + 0.28 * noise.noise(Vector((math.cos(a) * 1.7 + seed, math.sin(a) * 1.7, 0)))
        flat = math.hypot(n.x, n.y)
        x, y = n.x * r, n.y * r
        z = 0.16 * max(n.z, -0.2) + 0.05 * noise.noise(Vector((x * 2.5, y * 2.5, seed)))
        over = max(0.0, flat * r - 0.86)
        hang = drop * min(1.0, over / 0.22) * (0.55 + 0.9 * abs(noise.noise(Vector((a * 1.9 + seed, 3.0, 0)))))
        k = 1.0 - 0.10 * min(1.0, over / 0.2)
        v.co = (x * k * size[0] / 2, y * k * size[1] / 2, z - hang)
    o.location = at
    lib._paint(o, W)
    return tone(paint.smooth(o, 60), c)


def flame(at, h, r):
    """three joined tongues of fire, red outside and yellow in the middle"""
    x, y, z = at
    for (dx, dy, k, c) in ((0, 0, 1.0, (1.0, 0.55, 0.12)), (0.45, 0.15, 0.68, (0.95, 0.33, 0.08)), (-0.42, 0.2, 0.6, (0.95, 0.36, 0.08)),
                           (0.05, -0.5, 0.55, (1.0, 0.82, 0.3))):
        rows, v, s = ((0, 0.55), (0.22, 1.0), (0.5, 0.72), (0.78, 0.32)), [], 6
        for t, w in rows:
            for i in range(s):
                a = i / s * math.tau
                v.append((math.cos(a) * r * w * 0.62 + 0.22 * r * math.sin(t * 5), math.sin(a) * r * w * 0.62, t * h * k))
        v.append((0.18 * r, 0, h * k))
        f = [list(range(s))]
        for j in range(3):
            f += [[j * s + i, j * s + (i + 1) % s, (j + 1) * s + (i + 1) % s, (j + 1) * s + i] for i in range(s)]
        f += [[3 * s + i, 3 * s + (i + 1) % s, 4 * s] for i in range(s)]
        o = mesh(v, f)
        o.location = (x + dx * r, y + dy * r, z)
        paint.paint(o, None, c)


def crack(at, length, width=0.2, thick=0.3, branch=True):
    """a glowing crack in a wall's front (faces -Y): a jagged strip that tapers at both ends, let into the stone"""
    x, y, z = at
    for part in range(2 if branch else 1):
        n = 6
        pts, px = [], x
        for i in range(n + 1):
            pts.append((px, z - length * i / n))
            px += rnd.uniform(0.08, 0.3) * length / 6 * (1 if i % 2 else -1) * 1.6
        v = []
        for (cx, cz), i in zip(pts, range(n + 1)):
            w = width * math.sin(math.pi * (i + 0.35) / (n + 0.7)) * rnd.uniform(0.75, 1.15)
            for yy in (y, y + thick):
                v += [(cx - w / 2, yy, cz), (cx + w / 2, yy, cz)]
        f = []
        for i in range(n):
            a, b = i * 4, (i + 1) * 4
            f += [[a, a + 1, b + 1, b], [a + 2, a + 3, b + 3, b + 2], [a, a + 2, b + 2, b], [a + 1, a + 3, b + 3, b + 1]]
        f += [[0, 1, 3, 2], [n * 4, n * 4 + 1, n * 4 + 3, n * 4 + 2]]
        paint.paint(mesh(v, f), None, (1.0, 0.56, 0.12))
        mid = pts[2]
        x, z, length, width = mid[0] + 0.02, mid[1], length * 0.5, width * 0.7
        x += 0.1


def rope(points, r=0.08):
    for a, b in zip(points, points[1:]):
        paint.paint(beam(a, b, r, verts=6), None, (0.80, 0.66, 0.42))


def coil(at, radius, turns, r=0.09, axis="z", squash=1.0):
    for k in range(turns):
        d = (k - (turns - 1) / 2) * r * 1.85
        loc = [at[0], at[1], at[2]]
        rot = (0, 0, 0)
        if axis == "z":
            loc[2] += d
        else:
            loc[0] += d
            rot = (0, math.pi / 2, 0)
        bpy.ops.mesh.primitive_torus_add(major_radius=radius, minor_radius=r, major_segments=14, minor_segments=5, location=loc, rotation=rot)
        o = bpy.context.active_object
        lib._paint(o, W)
        tone(paint.smooth(o, 60), (0.80, 0.66, 0.42))


def cloth(x0, x1, z0, z1, y, folds=3, depth=0.14, thick=0.08, hem=None, c=(0.3, 0.5, 0.86), cols=14, rows=7, jag=0.0):
    """a hanging cloth with soft folds; hem(t) moves its lower edge"""
    v = []
    for side in (0, 1):
        for j in range(rows + 1):
            for i in range(cols + 1):
                t, s = i / cols, j / rows
                top = z1
                low = z0 + (hem(t) if hem else 0)
                wave = math.sin(t * math.pi * 2 * folds) * depth * (0.25 + 0.75 * s) + math.sin(s * 3) * depth * 0.3
                v.append((x0 + (x1 - x0) * t, y + wave + side * thick, top + (low - top) * s))
    n = (cols + 1) * (rows + 1)
    f = []
    for j in range(rows):
        for i in range(cols):
            a = j * (cols + 1) + i
            f.append([a, a + 1, a + cols + 2, a + cols + 1])
            f.append([n + a, n + a + 1, n + a + cols + 2, n + a + cols + 1])
    for i in range(cols):
        for j in (0, rows):
            a = j * (cols + 1) + i
            f.append([a, a + 1, n + a + 1, n + a])
    for j in range(rows):
        for i in (0, cols):
            a = j * (cols + 1) + i
            f.append([a, a + cols + 1, n + a + cols + 1, n + a])
    return tone(paint.smooth(mesh(v, f), 60), c, 0.0)


def horn(path, r0):
    """a smooth horn along points"""
    n = len(path)
    s = 9
    v = []
    for k, p in enumerate(path):
        p = Vector(p)
        d = (Vector(path[min(k + 1, n - 1)]) - Vector(path[max(k - 1, 0)])).normalized()
        u = d.cross(Vector((0, 1, 0))).normalized()
        w = d.cross(u).normalized()
        r = r0 * (1 - k / (n - 1)) ** 0.8
        if k < n - 1:
            v += [p + u * math.cos(i / s * math.tau) * r + w * math.sin(i / s * math.tau) * r for i in range(s)]
        else:
            v.append(p)
    f = [list(range(s))]
    for k in range(n - 2):
        f += [[k * s + i, k * s + (i + 1) % s, (k + 1) * s + (i + 1) % s, (k + 1) * s + i] for i in range(s)]
    f += [[(n - 2) * s + i, (n - 2) * s + (i + 1) % s, (n - 1) * s] for i in range(s)]
    return paint.smooth(mesh(v, f), 60)


def pipe(path, radii, sides=10):
    """a smooth pipe along a path that lies in the x-z plane (its rings never twist)"""
    v, n = [], len(path)
    for k, p in enumerate(path):
        d = (Vector(path[min(k + 1, n - 1)]) - Vector(path[max(k - 1, 0)])).normalized()
        w = Vector((0, 1, 0))
        u = w.cross(d).normalized()
        v += [Vector(p) + (u * math.cos(i / sides * math.tau) + w * math.sin(i / sides * math.tau)) * radii[k] for i in range(sides)]
    f = [list(range(sides)), [(n - 1) * sides + i for i in range(sides)]]
    for k in range(n - 1):
        f += [[k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i] for i in range(sides)]
    return paint.smooth(mesh(v, f), 60)
