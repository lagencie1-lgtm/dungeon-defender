"""Closes the holes between a roof's shingles from below: small dark boards lie right under them, in the paint of a shadowed shingle.
Run: blender -b -P roof_patch.py -- in.fbx out.fbx paint.png"""
import os, sys
import bmesh, bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
a = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
o = next(o for o in bpy.data.objects if o.type == "MESH")
o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
me = o.data
img = bpy.data.images.load(os.path.abspath(a[2])); W, H = img.size; px = np.array(img.pixels[:]).reshape(H, W, 4)
v = np.array([p.co[:] for p in me.vertices]); lo, hi = v.min(0), v.max(0); tall = hi[2] - lo[2]
tree = BVHTree.FromPolygons([p.co for p in me.vertices], [p.vertices for p in me.polygons])
uvs = me.uv_layers.active.data
bm = bmesh.new(); bm.from_mesh(me); uv = bm.loops.layers.uv.active
for side in (-1, 1):
    ys = np.linspace(lo[1] + 0.08 * tall, hi[1] - 0.08 * tall, 90)
    # the roof's slope: hits from the side and above, the plane through most of them
    pts = []
    for y in ys[::4]:
        for z in np.linspace(lo[2] + 0.45 * tall, lo[2] + 0.85 * tall, 30):
            h = tree.ray_cast(Vector((side * 3, y, z + 2.0)), Vector((-side * 3, 0, -2.0)).normalized())
            if h[0] is not None: pts.append(h[0][:])
    pts = np.array(pts)
    for _ in range(8):
        A = np.c_[pts[:, 0], pts[:, 1], np.ones(len(pts))]; c = np.linalg.lstsq(A, pts[:, 2], rcond=None)[0]
        off = pts[:, 2] - A @ c; keep = np.abs(off - np.median(off)) < max(0.02, 1.5 * np.std(off))
        if keep.all(): break
        pts = pts[keep]
    n = Vector((-c[0], -c[1], 1)).normalized()
    down = Vector((n.z * side, 0, -n.x * side)).normalized(); down = (down - n * down.dot(n)).normalized(); along = n.cross(down)
    x0 = side * 0.02; top = Vector((x0, 0, c[0] * x0 + c[2]))
    step = 0.006; S, T = np.arange(0.06, 0.62, step), np.arange(lo[1] + 0.06, hi[1] - 0.06, step)
    deep = np.full((len(S), len(T)), np.nan)
    for i, s in enumerate(S):
        for j, t in enumerate(T):
            q = top + down * s + Vector((0, t, 0)); h = tree.ray_cast(q + n * 0.5, -n)
            deep[i, j] = 9 if h[0] is None else 0.5 - h[3]            # (above the plane: positive)
    lower = -np.nanpercentile(np.where(np.abs(deep) < 0.05, deep, np.nan), 3)
    hole = (deep < -lower - 0.012) & (deep < 5)
    # only holes with roof on every side: a hole that runs to the edge is the end of the roof
    seen = np.zeros_like(hole); found = 0
    for i in range(len(S)):
        for j in range(len(T)):
            if not hole[i, j] or seen[i, j]: continue
            stack, cells = [(i, j)], []; seen[i, j] = True
            while stack:
                p, q = stack.pop(); cells.append((p, q))
                for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    r, w = p + d[0], q + d[1]
                    if 0 <= r < len(S) and 0 <= w < len(T) and hole[r, w] and not seen[r, w]: seen[r, w] = True; stack.append((r, w))
            cs = np.array(cells)
            if len(cs) < 3 or cs[:, 0].min() == 0 or cs[:, 0].max() == len(S) - 1 or cs[:, 1].min() == 0 or cs[:, 1].max() == len(T) - 1 or len(cs) > 900: continue
            s0, s1, t0, t1 = S[cs[:, 0].min()] - 0.02, S[cs[:, 0].max()] + 0.02, T[cs[:, 1].min()] - 0.02, T[cs[:, 1].max()] + 0.02
            depth = -lower - 0.004; found += 1
            corner = [top + down * s + Vector((0, t, 0)) + n * depth for s, t in ((s0, t0), (s0, t1), (s1, t1), (s1, t0))]
            # the paint of the darkest red shingle bit near the hole
            mid = sum(corner, Vector()) / 4; best = None
            for p in me.polygons:
                if (p.center - mid).length < 0.12:
                    u = np.mean([uvs[l].uv[:] for l in p.loop_indices], 0); col = px[int(u[1] % 1 * H) % H, int(u[0] % 1 * W) % W, :3]
                    if col[0] > 2.4 * col[1] and 0.2 < col[0] < 0.7 and (best is None or abs(col[0] - 0.42) < best[0]): best = (abs(col[0] - 0.42), u)
            f = bm.faces.new([bm.verts.new(p) for p in corner]); f.normal_update()
            if f.normal.dot(n) < 0: f.normal_flip()
            for l in f.loops: l[uv].uv = best[1] if best else (0, 0)
            print("PATCH side", side, "at", tuple(round(x, 2) for x in mid), "cells", len(cs), "paint", best and best[1].round(3))
    print("SIDE", side, "slope", [round(x, 2) for x in c], "under", round(lower, 3), "holes", found)
bm.to_mesh(me); bm.free()
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(a[1]))
