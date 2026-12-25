"""The guard carried two shields grown into each other in a V (2026-12-25, the 20 cycles). The outer one, whose painted front is whole,
stays; the inner one goes, the outer one gets its own rim and back. blender -b -P guard_shield.py -- in.fbx out.fbx"""
import math, os, sys
import bmesh, bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib, keep_normals
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
o = next(o for o in bpy.data.objects if o.type == "MESH"); me = o.data
me.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
for c in list(me.color_attributes): me.color_attributes.remove(c)
tree = BVHTree.FromPolygons([p.co for p in me.vertices], [p.vertices for p in me.polygons])
# the outer shield's plane (read from a depth picture of the model): it looks to the front left and a little up
N = Vector((0.827, -0.562, 0)).normalized(); S = Vector((0, 0, 1)).cross(N).normalized(); U = N.cross(S)
C = Vector((0.83, -0.154, 1.33)) + S * 0.01 + U * 0.08 + N * 0.03; N = (N + U * 0.14).normalized(); U = N.cross(S)
K = 72; out = []
for k in range(K):               # how far its rim reaches in every direction
    t = math.tau * k / K; d = S * math.cos(t) + U * math.sin(t); r = 0.74
    while r > 0.4:
        h = tree.ray_cast(C + d * r + N * 1.5, -N)[0]
        if h and abs((h - C).dot(N)) < 0.09: break
        r -= 0.004
    out.append(r)
out = np.array(out); print("RIM", out.round(2))
t = np.arange(K) * math.tau / K; F = np.c_[np.ones(K), np.cos(t), np.sin(t), np.cos(2 * t), np.sin(2 * t)]; w = np.ones(K)
for _ in range(12):              # a calm oval through it, stray spots do not count
    q = np.linalg.lstsq(F * w[:, None], out * w, rcond=None)[0]; w = 1 / (1 + (np.abs(out - F @ q) / 0.015) ** 2)
RIM = F @ q; print("OVAL", RIM.min().round(3), RIM.max().round(3)); R = RIM.max()
rad = lambda x, y: float(np.interp(math.atan2(y, x) % math.tau, np.append(t, math.tau), np.append(RIM, RIM[0])))
front = set()
for i in np.arange(-R - 0.03, R + 0.03, 0.008):
    for j in np.arange(-R - 0.03, R + 0.03, 0.008):
        if math.hypot(i, j) > rad(i, j): continue
        h, n, f, _ = tree.ray_cast(C + S * i + U * j + N * 1.5, -N)
        if h and (h - C).dot(N) > -0.05: front.add(f)
keep_normals.stash(me); bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); uv = bm.loops.layers.uv.active
keep = {f for f in bm.faces if f.index in front}
near = [f for f in bm.faces if f not in keep and 0.5 < f.calc_center_median().z < 2.2 and max(p.co.x for p in f.verts) > 0.66]
bmesh.ops.bisect_plane(bm, geom=list({e for f in near for e in f.edges} | {p for f in near for p in f.verts} | set(near)), plane_co=(0.715, 0, 0), plane_no=(1, 0, 0))
shield = []
import numpy as np
_im = bpy.data.images.load(os.path.abspath(a[2])); _w, _h = _im.size; _px = np.array(_im.pixels[:]).reshape(_h, _w, 4)


def gold_at(f):               # (the inner shield's rim over the arm: gold, the arm is grey mail)
    q = sum((l[uv].uv for l in f.loops), Vector((0, 0))) / len(f.loops); c = _px[int(q.y * _h) % _h, int(q.x * _w) % _w]
    return c[0] - c[2] > 0.17


for f in bm.faces:
    c = f.calc_center_median(); d = (c - C).dot(N); r = (c - C - N * d).length
    if f in keep: continue
    inner = (c.x > 0.715 or c.x > 0.6 and c.z > 1.72 and r < R + 0.12 and d < -0.02 and gold_at(f)) and 0.55 < c.z < 2.1 and c.y > -0.62                       # (the side shield, and what stands behind the outer one)
    fore = c.y < -0.27 and c.x > 0.48 and 0.6 < c.z < 2.05 and r < R + 0.05 and d > -0.2
    if inner or fore: shield.append(f)
open_before = {e for e in bm.edges if e.is_boundary}       # (the seams of the paint: open too, but no holes)
print("KEEP front", len(front), "DELETE", len(shield), "of", len(bm.faces))
bmesh.ops.delete(bm, geom=shield, context="FACES")
if "holes" not in a:
    rim = [e for e in bm.edges if e.is_boundary and e not in open_before and (e.verts[0].co - C).dot(N) < -0.13]
    got = bmesh.ops.holes_fill(bm, edges=rim, sides=0)["faces"]
    for f in got:
        for l in f.loops:
            k = next((k for k in l.vert.link_loops if k.face != f), None)
            if k: l[uv].uv = k[uv].uv
    print("CLOSED", len(got))
# the rim's side and the back
bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()


def spot(p):
    f = tree.ray_cast(p + N * 0.6, -N)[2]; l = me.uv_layers.active.data
    return sum((l[k].uv for k in me.polygons[f].loop_indices), Vector((0, 0))) / 3


gold = spot(C - S * 0.47 + U * 0.05); wood = spot(C - S * 0.3 + U * 0.03); rows = []
for r, d in ((-0.03, 0.02), (0.004, -0.02), (0.004, -0.09), (-0.02, -0.115), (-0.10, -0.115), (-0.11, -0.09)):
    rows.append([bm.verts.new(C + N * d + (S * math.cos(math.tau * k / K) + U * math.sin(math.tau * k / K)) * (RIM[k] + r)) for k in range(K)])
for q, p in zip(rows, rows[1:]):
    for k in range(K):
        f = bm.faces.new((q[k], p[k], p[(k + 1) % K], q[(k + 1) % K]))
        for l in f.loops: l[uv].uv = gold
f = bm.faces.new(rows[-1][::-1])
for l in f.loops: l[uv].uv = wood
bmesh.ops.triangulate(bm, faces=[f])
SH = Vector((-0.05, 0.0, 0))
mine = {l for q in rows for l in q}
for i in front: pass
bm.to_mesh(me); bm.free(); me.update(); keep_normals.restore(me)
print("NOW", len(me.polygons), "faces")
lib.export_fbx(os.path.abspath(a[1]))
