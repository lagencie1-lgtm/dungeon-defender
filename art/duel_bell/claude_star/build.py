"""Bell Tower, built from zero: every part is made here from numbers, then painted by shaders baked into one picture.
Run: blender -b -P build.py [-- bakesize samples]"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, noise
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
BAKE = int(argv[0]) if argv else 2048
SAMP = int(argv[1]) if len(argv) > 1 else 24
random.seed(11)
U = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
PARTS = {"Body": [], "Skin_bell": []}
MATS = {}

def finish(bm, mat, warp=None, owner="Body", edge=None, tone=None, smooth=True, uvw=1.0, loc=None, own=False):
    """bmesh in part space -> object: keeps part space as 'loc', marks worn edges, then puts it in place with warp()."""
    me = bpy.data.meshes.new("p"); bm.loops.layers.uv.verify()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.verts.index_update(); bm.faces.index_update(); bm.to_mesh(me)
    n = len(me.vertices); ul = bm.faces.layers.int.get('und'); tg = [f[ul] if ul else 0 for f in bm.faces]
    w = me.attributes.new("under", "INT", "FACE"); w.data.foreach_set("value", [int(x) for x in tg])
    a = me.attributes.new("loc", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", [c for v in me.vertices for c in (loc(v.co) if loc else v.co)])
    e = me.attributes.new("edge", "FLOAT", "POINT")
    e.data.foreach_set("value", [edge.get(i, 0.0) if edge else 0.0 for i in range(n)])
    t = (U(0, 1), U(0, 1), U(0, 1)) if tone is None else tone
    r = me.attributes.new("rnd", "FLOAT_VECTOR", "POINT"); r.data.foreach_set("vector", list(t) * n)
    w = me.attributes.new("uvw", "FLOAT", "FACE"); w.data.foreach_set("value", [uvw] * len(me.polygons))
    w = me.attributes.new("own", "INT", "FACE"); w.data.foreach_set("value", [int(own)] * len(me.polygons))
    if warp:
        for v in me.vertices: v.co = warp(v.co.copy())
    for p in me.polygons: p.use_smooth = smooth
    me.materials.append(MATS[mat])
    # winding: outward
    b2 = bmesh.new(); b2.from_mesh(me); bmesh.ops.recalc_face_normals(b2, faces=b2.faces[:]); b2.to_mesh(me); b2.free()
    o = bpy.data.objects.new("p", me); sc.collection.objects.link(o); PARTS[owner].append(o); bm.free()
    return o

def untag(bm):
    for f in bm.faces: f.tag = False
def bevelled(size, cuts=(0, 0, 0), bev=.09, seg=2, jit=0.0, taper=None):
    """box with rounded edges; returns bm and the edge map (1 on the ridge of every bevel)."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper: v.co = taper(v.co)
        v.co += Vector((U(-jit, jit), U(-jit, jit), U(-jit, jit)))
    old = [f for f in bm.faces]
    r = bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=seg, profile=.6, affect="EDGES", clamp_overlap=True)
    bf = set(r["faces"])
    for ax in range(3):
        for k in range(cuts[ax]):
            c = (-.5 + (k + 1) / (cuts[ax] + 1)) * size[ax]
            no = Vector((0, 0, 0)); no[ax] = 1; co = Vector((0, 0, 0)); co[ax] = c
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    # ridge = vertices away from every flat side
    bm.verts.index_update(); bm.normal_update()
    ed = {}
    big = sorted(bm.faces, key=lambda f: -f.calc_area())
    for v in bm.verts:
        m = max((max(abs(c) for c in f.normal) for f in v.link_faces), default=1)
        ed[v.index] = 1.0 if m < .955 else 0.0
    untag(bm); return bm, ed

def frame(p0, p1, roll=0.0, up=Vector((0, 0, 1))):
    x = (p1 - p0).normalized()
    if abs(x.dot(up)) > .95: up = Vector((0, 1, 0))
    y = up.cross(x).normalized(); z = x.cross(y)
    m = Matrix((x, y, z)).transposed()
    return m @ Matrix.Rotation(roll, 3, "X")

def beam(p0, p1, w, h, w1=None, h1=None, mat="wood", bend=Vector((0, 0, 0)), roll=0, bev=.1, cuts=3, owner="Body", wob=.05, uvw=1, tone=None, seg=2):
    p0, p1 = Vector(p0), Vector(p1); L = (p1 - p0).length; w1 = w1 or w; h1 = h1 or h
    bm, ed = bevelled((L, w, h), (cuts, 0, 0), bev, seg)
    M = frame(p0, p1, roll); mid = (p0 + p1) / 2; s = U(0, 50); bend = Vector(bend)
    def f(c):
        t = c.x / L + .5
        c = Vector((c.x, c.y * (1 + (w1 / w - 1) * t), c.z * (1 + (h1 / h - 1) * t)))
        c += noise.noise_vector(Vector((c.x * .8 + s, c.y * 1.2, c.z * 1.2))) * wob
        return mid + M @ c + bend * (4 * t * (1 - t))
    return finish(bm, mat, f, owner, ed, uvw=uvw, tone=tone)

def lathe(prof, n, place, mat, owner="Body", edges=(), uvw=1, tone=None, wob=0.0, disc=False):
    """closed turned shape; prof = [(r, z)], first and last r = 0 or closed loop."""
    bm = bmesh.new(); rings = []
    ed = {}
    for k, (r, z) in enumerate(prof):
        if r < 1e-6: rings.append([bm.verts.new((0, 0, z))])
        else: rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in (2 * math.pi * i / n for i in range(n))])
    bm.verts.index_update()
    for k in edges:
        for v in rings[k]: ed[v.index] = 1.0
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            f = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            f = list(dict.fromkeys(f))
            if len(f) > 2: bm.faces.new(f)
    if disc:                                             # unrolled from the top: one round island
        lay = bm.loops.layers.uv.verify(); D = [0.]; q = prof[::-1]
        for (r0, z0), (r1, z1) in zip(q, q[1:]): D.append(D[-1] + math.hypot(r1 - r0, z1 - z0))
        R = {}
        for d, rg in zip(D[::-1], rings):
            for v in rg: R[v] = d
        for f in bm.faces:
            for l in f.loops:
                h = math.hypot(l.vert.co.x, l.vert.co.y) or 1; l[lay].uv = (l.vert.co.x / h * R[l.vert], l.vert.co.y / h * R[l.vert])
    s = U(0, 9)
    if callable(place): w = place
    else:
        M = Matrix(place) if not isinstance(place, Matrix) else place
        w = lambda c: M @ (c + noise.noise_vector(c * 1.1 + Vector((s, 0, 0))) * wob)
    return finish(bm, mat, w, owner, ed, uvw=uvw, tone=tone, own=disc)

def T(p, rot=(0, 0, 0), s=1): return Matrix.Translation(p) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Scale(s, 4)
def aim(p, d, s=1): return Matrix.Translation(p) @ Vector(d).to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Scale(s, 4)
def rivet(p, d, r=.13, owner="Body", mat="brass"):
    lathe([(0, -.04), (r, -.04), (r * .8, r * .55), (0, r * .9)], 6, aim(Vector(p), d), mat, owner, (3,), uvw=.8, tone=(.8, .5, .5), disc=True)

def tube(pts, r, mat, n=8, owner="Body", uvw=1, rs=None, tone=None, flat=1):
    pts = [Vector(p) for p in pts]; bm = bmesh.new(); lay = bm.loops.layers.uv.verify(); rings = []; d = 0; loc = {}; ds = []
    x = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if x is None: x = t.orthogonal()
        x = (x - t * x.dot(t)).normalized(); y = t.cross(x)          # carried along, so it never flips
        rr = r * (rs[min(i, len(rs) - 1)] if rs else 1); ring = []
        for k in range(n):
            a = 2 * math.pi * (k + .5) / n
            v = bm.verts.new(p + (x * math.cos(a) + y * math.sin(a) * flat) * rr); ring.append(v)
            loc[tuple(round(c, 5) for c in v.co)] = Vector((d, a, rr))
        rings.append(ring); ds.append(d)
        if i + 1 < len(pts): d += (pts[i + 1] - p).length
    wd = 2 * math.pi * r / n
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
            for l, uv in zip(f.loops, ((ds[i], k * wd), (ds[i], (k + 1) * wd), (ds[i + 1], (k + 1) * wd), (ds[i + 1], k * wd))): l[lay].uv = uv
    for rg, off in ((rings[0][::-1], -r * 2), (rings[-1], ds[-1] + r * 2)):
        f = bm.faces.new(rg)
        for k, l in enumerate(f.loops): l[lay].uv = (off + r * math.cos(k * 2 * math.pi / n), r * math.sin(k * 2 * math.pi / n))
    return finish(bm, mat, None, owner, None, uvw=uvw, tone=tone, own=True, loc=lambda c: loc.get(tuple(round(q, 5) for q in c), c))

def curve(ps, n):
    """smooth line through points (Catmull-Rom)"""
    ps = [Vector(p) for p in ps]; q = [ps[0] * 2 - ps[1]] + ps + [ps[-1] * 2 - ps[-2]]; o = []
    for i in range(1, len(q) - 2):
        for k in range(n):
            t = k / n; a, b, c, d = q[i - 1:i + 3]
            o.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return o + [ps[-1]]

exec(open(os.path.join(HERE, "paint.py")).read())        # MATS
exec(open(os.path.join(HERE, "tower.py")).read())        # the parts
exec(open(os.path.join(HERE, "bake.py")).read())         # join, unwrap, bake, export
