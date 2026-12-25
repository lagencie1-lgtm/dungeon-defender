"""The glow in a sword's groove (2026-12-25, the 20 cycles: the glow was a plain box laid into the groove, square where the groove ends
round or in a point, in broken steps on the Brambleguard blades; four blades had a slit one could look through and only a crumb of
glow at its foot). The groove, or slit, is measured with rays from both faces, the glow fills it exactly, half as deep as its rim.
Run: blender -b -P groove_glow.py -- in.fbx out.fbx"""
import os, sys
import bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
glow = [o for o in obs if o.name.startswith("c_255")]; body = next(o for o in obs if o not in glow); name = glow[0].name
for o in glow: bpy.data.objects.remove(o)
me = body.data; H = max(p.co.z for p in me.vertices)
tree = BVHTree.FromPolygons([p.co for p in me.vertices], [p.vertices for p in me.polygons])
XS = np.arange(-0.34, 0.3401, 0.01) * H / 4.6 * 0.8; I0 = len(XS) // 2


def face(z, s):
    """how far the blade's face stands from its middle plane along a height, on one side (nan: one looks through)"""
    out = []
    for x in XS:
        h = tree.ray_cast(Vector((x, -3 * s, z)), Vector((0, s, 0)))[0]
        out.append(np.nan if h is None else -h.y * s)
    return np.array(out)


rows = []
for z in np.arange(0.36 * H, 0.985 * H, 0.012 * H):
    r = [z]
    for s in (1, -1):
        y = face(z, s); near = y[I0 - 22:I0 + 23]
        c = np.nanmedian(y[I0 - 1:I0 + 2]) if not np.isnan(y[I0 - 1:I0 + 2]).all() else np.nan
        L, R = np.nanmax(np.append(y[I0 - 20:I0], -9)), np.nanmax(np.append(y[I0 + 1:I0 + 21], -9)); rim = min(L, R); floor = 0.0 if np.isnan(c) else c
        if rim < 0.03 or rim - floor < 0.018 * H / 4.6: r.append(None); continue
        half = floor + (rim - floor) * 0.5; deep = np.isnan(y) | (y < half)
        i = j = I0
        while i > 0 and deep[i - 1]: i -= 1
        while j < len(XS) - 1 and deep[j + 1]: j += 1
        r.append((XS[i] - 0.004, XS[j] + 0.004, floor, rim, np.isnan(c)))
    rows.append(r)
# the longest run of heights with a groove on the front
good = [r[1] is not None and r[2] is not None and r[1][1] - r[1][0] < 0.36 * H / 4.6 for r in rows]
best, i = (0, 0), 0
while i < len(good):
    j = i
    while j < len(good) and (good[j] or (j > i and any(good[j + 1:j + 7]))): j += 1       # (a thorn vine may lie across it)
    if j - i > best[1] - best[0]: best = (i, j)
    i = max(j, i + 1)
run = [r for r in rows[best[0]:best[1]] if r[1] and r[2]]
while len(run) > 4 and run[-1][0] - run[-3][0] > 0.03 * H: run.pop()               # (a crumb beyond the groove's end)
while len(run) > 4 and run[2][0] - run[0][0] > 0.03 * H: run.pop(0)
if "top" in a: run = [r for r in run if r[0] < float(a[a.index("top") + 1])]
print("GROOVE %.2f-%.2f of %.2f, %d heights, slit on %d" % (run[0][0], run[-1][0], H, len(run), sum(r[1][4] for r in run)))
z = np.array([r[0] for r in run])


def calm(v, n=2):
    v = np.array(v, float); v = np.array([np.median(v[max(0, i - n):i + n + 1]) for i in range(len(v))])
    return np.convolve(np.pad(v, 1, mode="edge"), [0.25, 0.5, 0.25], "valid")


xl = calm([max(r[1][0], r[2][0]) for r in run], 1); xr = calm([min(r[1][1], r[2][1]) for r in run], 1)
flF, riF, flB, riB = [calm([r[k][q] for r in run], 3) for k, q in ((1, 2), (1, 3), (2, 2), (2, 3))]
yF, yB = -(flF + (riF - flF) * 0.5), flB + (riB - flB) * 0.5
verts, faces = [], []
for k in range(len(z)):
    e = min(k, len(z) - 1 - k); m = (xl[k] + xr[k]) / 2; w = (xr[k] - xl[k]) / 2 * (0.45 if e == 0 else 0.8 if e == 1 else 1)      # (the ends run out in a blunt point)
    for x, y in ((m - w, yF[k]), (m + w, yF[k]), (m + w, yB[k]), (m - w, yB[k])): verts.append((x, y, z[k]))
for k in range(len(z) - 1):
    for q in range(4): faces.append((k * 4 + q, k * 4 + (q + 1) % 4, k * 4 + 4 + (q + 1) % 4, k * 4 + 4 + q))
faces += [(3, 2, 1, 0), tuple(len(verts) - 4 + q for q in range(4))]
m = bpy.data.meshes.new(name); m.from_pydata(verts, [], faces); m.update(); m.uv_layers.new(name="UVMap")
o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o)
print("GLOW width %.3f, recessed %.3f under the rim" % (np.median(xr - xl), np.median(riF + yF)))
if "plug" in a:      # (a hole through one side of the blade: closed with the other side's shape, every little face in the colour nearest to it) plug x0 x1 z0 z1
    x0, x1, z0, z1 = [float(q) for q in a[a.index("plug") + 1:a.index("plug") + 5]]; D = 0.012
    gx, gz = np.arange(x0, x1, D), np.arange(z0, z1, D); V, F, U = [], [], []; layer = me.uv_layers.active.data
    from mathutils.interpolate import poly_3d_calc
    for s in (1, -1):
        other, here = {}, {}
        for i, x in enumerate(gx):
            for j, zz in enumerate(gz):
                h = tree.ray_cast(Vector((-x, -3 * s, zz)), Vector((0, s, 0)))[0]
                if h: other[i, j] = Vector((x, h.y, zz))
                h, n, f, _ = tree.ray_cast(Vector((x, -3 * s, zz)), Vector((0, s, 0)))
                if h and (i, j) in other and abs(h.y - other[i, j].y) < 0.05:
                    q = me.polygons[f]; w = poly_3d_calc([me.vertices[k].co for k in q.vertices], h)
                    here[i, j] = sum((Vector(layer[l].uv) * c for l, c in zip(q.loop_indices, w)), Vector((0, 0)))
        gone = {k for k in other if k not in here}
        wide = {k for k in other if any((k[0] + u, k[1] + v) in gone for u in range(-2, 3) for v in range(-2, 3))}
        ids = {}
        for k in wide: ids[k] = len(V); V.append(other[k] + Vector((0, (0.004 if k in gone else 0.02) * s, 0)))
        keys = np.array(list(here)); spots = list(here.values())
        for i, j in wide:
            q = [ids.get(k) for k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            if None in q: continue
            F.append(q if s == 1 else q[::-1]); d = ((keys - (i, j)) ** 2).sum(1); near = np.argsort(d)[:1]; U.append(spots[near[0]])
    pm = bpy.data.meshes.new("plug"); pm.from_pydata(V, [], F); pm.update(); l = pm.uv_layers.new(name=me.uv_layers.active.name)
    for f in pm.polygons:
        for k in f.loop_indices: l.data[k].uv = U[f.index]
    po = bpy.data.objects.new("plug", pm); bpy.context.scene.collection.objects.link(po); pm.materials.append(me.materials[0] if me.materials else None)
    bpy.ops.object.select_all(action="DESELECT"); po.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body; bpy.ops.object.join()
    print("PLUG", len(V), "points")
if "uvat" in a:      # which spot of the paint lies at a place of the front: uvat x z
    x, zz = [float(q) for q in a[a.index("uvat") + 1:a.index("uvat") + 3]]
    h, _, i, _ = tree.ray_cast(Vector((x, -3, zz)), Vector((0, 1, 0))); q = me.polygons[i]; c = np.mean([me.uv_layers.active.data[k].uv[:] for k in q.loop_indices], 0); print("UVAT", c.round(4))
lib.export_fbx(os.path.abspath(a[1]))
