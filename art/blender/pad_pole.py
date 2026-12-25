"""The pin hole on top of the new shoulder pads (the dome's innermost ring was never closed) shut, and the smudge round it painted
over. Run: blender -b -P pad_pole.py -- pad.fbx paint.png ... (pairs; both are rewritten; a paint already done is left alone)"""
import os, sys
import bpy, bmesh, numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
a = sys.argv[sys.argv.index("--") + 1:]
done = set()
for f, p in zip(a[::2], a[1::2]):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=os.path.abspath(f))
    o = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    bm = bmesh.new(); bm.from_mesh(o.data); bm.edges.ensure_lookup_table(); uv = bm.loops.layers.uv.active
    size = max(o.dimensions)
    # (the ring is a tube through the shell: two circles of very short edges, one outside, one inside)
    edges = [e for e in bm.edges if e.calc_length() * max(o.scale) < 0.0022 * size]
    loops, seen, short = [], set(), set(edges)
    for e in edges:
        if e in seen: continue
        st, g = [e], []; seen.add(e)
        while st:
            q = st.pop(); g.append(q)
            for v in q.verts:
                for h in v.link_edges:
                    if h in short and h not in seen: seen.add(h); st.append(h)
        loops.append(g)
    holes = [g for g in loops if len(g) >= 16]
    if not holes: print("NO HOLE", f, len(edges), [len(g) for g in loops][:9]); continue
    M = o.matrix_world
    top = max(holes, key=lambda g: (M @ g[0].verts[0].co).z)
    vs = {v for e in top for v in e.verts}; mid = sum((v.co for v in vs), Vector()) / len(vs)
    up = sorted(vs, key=lambda v: -(M @ v.co).z)[:len(vs) // 2]; pole = sum((v.co for v in up), Vector()) / len(up)       # (the outer skin's circle)
    H, W = 0, 0
    near = [q for v in vs for q in v.link_faces]
    img = bpy.data.images.load(os.path.abspath(p)); W, H = img.size
    px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
    r = 0.075 * size / max(M.to_scale())
    zone = [q for q in bm.faces if any((v.co - pole).length < r for v in q.verts)]
    if p not in done:
        done.add(p)
        spots = []                                             # (texel, how far from the pole) for every corner fan of the zone
        for q in zone:
            L = list(q.loops)
            for i in range(1, len(L) - 1):
                tri = [L[0], L[i], L[i + 1]]
                T = np.array([l[uv].uv[:] for l in tri]) * [W - 1, H - 1]; P3 = np.array([l.vert.co[:] for l in tri])
                D = np.array([T[1] - T[0], T[2] - T[0]]).T
                if abs(np.linalg.det(D)) < 1e-9: continue
                x0, y0 = np.floor(T.min(0)).astype(int) - 1; x1, y1 = np.ceil(T.max(0)).astype(int) + 2
                gx, gy = np.meshgrid(np.arange(max(x0, 0), min(x1, W)), np.arange(max(y0, 0), min(y1, H)))
                w = np.linalg.solve(D, np.stack([gx.ravel() - T[0][0], gy.ravel() - T[0][1]])); w0 = 1 - w.sum(0)
                pad = 1.2 / max(np.ptp(T, axis=0).max(), 1)
                ok = (w0 > -pad) & (w[0] > -pad) & (w[1] > -pad)
                pos = w0[:, None] * P3[0] + w[0][:, None] * P3[1] + w[1][:, None] * P3[2]
                d = np.linalg.norm(pos - np.array(pole), axis=1) / r
                for x, y, k, e in zip(gx.ravel(), gy.ravel(), ok, d):
                    if k: spots.append((x, y, e))
        S = np.array(spots); X, Y, d = S[:, 0].astype(int), S[:, 1].astype(int), S[:, 2]
        far = (d > 0.55) & (d < 1.0); tone = np.median(px[Y[far], X[far], :3], axis=0)
        k = np.clip((0.85 - d) / 0.45, 0, 1)[:, None]; k = k * k * (3 - 2 * k)
        px[Y, X, :3] = px[Y, X, :3] * (1 - k) + tone * k
        img.pixels.foreach_set(px.ravel()); img.filepath_raw = os.path.abspath(p); img.file_format = "PNG"; img.save()
    for g in holes:
        w = list({v for e in g for v in e.verts}); c = sum((v.co for v in w), Vector()) / len(w)
        if max((v.co - c).length for v in w) * max(o.scale) < 0.03 * size: bmesh.ops.pointmerge(bm, verts=w, merge_co=c)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6 * size)
    bm.to_mesh(o.data); bm.free()
    lib.export_fbx(os.path.abspath(f))
    print("CLOSED", os.path.basename(f), len(holes), "rings, painted", len(zone), "faces", np.round(tone, 2))
