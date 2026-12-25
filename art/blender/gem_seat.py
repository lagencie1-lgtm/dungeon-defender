"""Torn glow (2026-12-25, the 20 cycles): the glowing part of 50 pieces of gear was cut out of the model by brightness, so the
gem was a ragged neon patch and every painted highlight (plume, feathers, chain links) glowed as a splinter. Here the splinters go
back into the painted body with their own paint coordinates (looked up in the unsplit mesh), and a clean cut gem that fills the
painted setting takes the glow's place.
Run: blender -b -P gem_seat.py -- jobs.json      jobs: [{key, mesh, live, whole, paint, out, view, gems: [{shape, near, rx, rz, dx, dz, n}]}]
 mesh   the mesh to mend (art/cycles or the live one), live/whole: the live split mesh and the unsplit one it was cut from
 gems   shape round/hex/diamond/star/drop/orb (orb: c and r in the model's own studs); near = which torn patch (0 the biggest) or [x, z] as shares of the box; rx, rz in shares
        of the longest side (left out: read off the painted setting)"""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from mathutils.interpolate import poly_3d_calc
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return add(path)


def add(path):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(path))
    P = {}
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type == "MESH" and len(o.data.vertices):
            o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
            P[o.name.split(".")[0]] = o
    return P


def box(obs):
    v = np.array([p.co[:] for o in obs for p in o.data.vertices])
    return v.min(0), v.max(0)


def whole_uv(live, whole):
    """for every face of the live glow part: the paint coordinates its corners have in the unsplit mesh"""
    P = load(live)
    glow = P["c_255_255_255"]
    G = [[np.array(glow.data.vertices[v].co[:]) for v in f.vertices] for f in glow.data.polygons]
    pts = np.array([np.mean(f, axis=0) for f in G])
    lo, hi = box(P.values())
    W = add(whole)
    ob = max(W.values(), key=lambda o: len(o.data.vertices))
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.triangulate(bm, faces=bm.faces)
    me = bpy.data.meshes.new("whole"); bm.to_mesh(me); tree = BVHTree.FromBMesh(bm); bm.free()
    lo2, hi2 = box([ob]); uv = me.uv_layers.active.data
    # (the sets' chest pieces lost their sleeves after the split: their box is no measure, so the best of a few fits is taken)
    s = (hi2 - lo2) / (hi - lo)
    fits = [(np.ones(3), np.zeros(3)), (np.full(3, s.max()), None), (np.full(3, s[2]), None), (s, None)]
    best = None
    for k, off in fits:
        off = (lo2 + hi2) / 2 - (lo + hi) / 2 * k if off is None else off
        d = [tree.find_nearest(Vector(p * k + off))[3] for p in pts]
        q = float(np.mean(d)) / float((hi2 - lo2).max())
        if best is None or q < best[0]: best = (q, k, off)
    far, k, off = best
    out = []
    # (the glow part had been pushed out of the skin a little so it would not flicker: how far, corner by corner)
    push = []
    for v in glow.data.vertices:
        hit = tree.find_nearest(Vector(np.array(v.co[:]) * k + off))[0]
        d = (np.array(v.co[:]) * k + off - np.array(hit[:])) / k
        push.append(float(d @ np.array(v.normal[:])))
    for f, c in zip(G, pts):
        hit, _, i, _ = tree.find_nearest(Vector(c * k + off))
        q = me.polygons[i]
        a, b, c3 = [np.array(me.vertices[v].co[:]) for v in q.vertices]
        ua, ub, uc = [np.array(uv[l].uv[:]) for l in q.loop_indices]
        M = np.stack([b - a, c3 - a], axis=1)
        got = []
        for p in f:
            t = np.linalg.lstsq(M, p * k + off - a, rcond=None)[0]
            t = np.clip(t, -1.5, 2.5)
            got.append(tuple(ua + t[0] * (ub - ua) + t[1] * (uc - ua)))
        out.append(got)
    return out, far, push


def islands(me, size):
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 1e-4); bm.faces.ensure_lookup_table()
    seen, got = set(), []
    for f in bm.faces:
        if f.index in seen: continue
        st, g = [f], []; seen.add(f.index)
        while st:
            a = st.pop(); g.append(a)
            for e in a.edges:
                for h in e.link_faces:
                    if h.index not in seen: seen.add(h.index); st.append(h)
        ar = sum(a.calc_area() for a in g)
        got.append((ar, sum((a.calc_center_median() * a.calc_area() for a in g), Vector()) / max(ar, 1e-12), sum((a.normal * a.calc_area() for a in g), Vector()).normalized()))
    bm.free()
    return sorted(got, key=lambda q: -q[0])


def outline(shape, n):
    if shape == "diamond": return [(math.cos(i / 4 * math.tau), math.sin(i / 4 * math.tau)) for i in range(4)]
    if shape == "star": return [((1 if i % 2 == 0 else 0.5) * math.sin(-i / 10 * math.tau), (1 if i % 2 == 0 else 0.5) * math.cos(i / 10 * math.tau)) for i in range(10)]
    n = n or {"hex": 6, "round": 14, "drop": 12}[shape]
    if shape == "drop": return [(math.cos(i / n * math.tau) * abs(math.cos(i / n * math.tau)) ** 0.35, math.sin(i / n * math.tau)) for i in range(n)]
    off = 0.5 if shape == "hex" and n == 6 else 0
    return [(math.cos((i + off) / n * math.tau), math.sin((i + off) / n * math.tau)) for i in range(n)]


def paint_at(tree, me, px, o, d):
    hit, nor, idx, dist = tree.ray_cast(o, d)
    if hit is None: return None
    f = me.polygons[idx]
    w = poly_3d_calc([me.vertices[v].co for v in f.vertices], hit)
    uv = me.uv_layers.active.data
    u = sum(uv[l].uv[0] * k for l, k in zip(f.loop_indices, w)); v = sum(uv[l].uv[1] * k for l, k in zip(f.loop_indices, w))
    H, W = px.shape[:2]
    return hit, dist, px[int((v % 1) * (H - 1)), int((u % 1) * (W - 1)), :3]


def put_back(job, body, glow, uvs, push):
    """the glow's splinters back into the skin and into the painted body"""
    if len(uvs) != len(glow.data.polygons): raise SystemExit("%s: %d glow faces, live has %d" % (job["key"], len(glow.data.polygons), len(uvs)))
    if len(push) != len(glow.data.vertices): raise SystemExit("%s: other corners" % job["key"])
    back = [v.co - v.normal * d for v, d in zip(glow.data.vertices, push)]
    for v, q in zip(glow.data.vertices, back): v.co = q
    layer = glow.data.uv_layers.new(name=body.data.uv_layers.active.name)
    for f, q in zip(glow.data.polygons, uvs):
        for l, t in zip(f.loop_indices, q): layer.data[l].uv = t
    glow.data.materials.clear()
    for m in body.data.materials: glow.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT")
    glow.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()


def mend(job):
    uvs, far, push = whole_uv(job["live"], job["whole"]) if not job.get("ball") else (None, 0, [0])
    P = load(job["mesh"])
    body, glow = P["Body"], P["c_255_255_255"]
    lo, hi = box(P.values()); size = float((hi - lo).max())
    isl = islands(glow.data, size)
    gname, gmats = glow.data.name, list(glow.data.materials)
    if job.get("ball"): bpy.data.objects.remove(glow)          # (a loose ball beside the painted gem: it goes, nothing to put back)
    else: put_back(job, body, glow, uvs, push)
    body.name = "Body"
    for a in list(body.data.color_attributes): body.data.color_attributes.remove(a)      # (the game multiplies them into the paint)
    img = bpy.data.images.load(os.path.abspath(job["paint"])); W, H = img.size
    px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
    me = body.data
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
    tri = bpy.data.meshes.new("tri"); bm.to_mesh(tri); tree = BVHTree.FromBMesh(bm); bm.free()
    V, F, notes = [], [], []
    for g in job["gems"]:
        near = g.get("near", 0)
        if isinstance(near, int):
            _, c, n = isl[near]
        else:
            c = Vector((lo[0] + near[0] * (hi[0] - lo[0]), lo[1] - 1, lo[2] + near[1] * (hi[2] - lo[2]))); n = Vector((0, -1, 0))
            h = tree.ray_cast(c, Vector((0, 1, 0))); c = h[0]
        if g.get("flat", abs(n.y) > 0.8 and n.y < 0): n = Vector((0, -1, 0))
        if "n" in g and isinstance(g["n"], list): n = Vector(g["n"]).normalized()
        r = Vector((0, 0, 1)).cross(n).normalized(); u = n.cross(r)
        if g["shape"] == "orb":
            c = Vector(g["c"]) if "c" in g else c
            rx, ry, rz = [q * 1.07 for q in g["r"]]      # (in studs of the model, a hair over the painted ball)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=(0, 0, 0)); s = bpy.context.active_object
            b = len(V)
            V += [tuple(Vector((v.co.x * rx, v.co.y * ry, v.co.z * rz)) + c) for v in s.data.vertices]
            F += [[b + i for i in f.vertices] for f in s.data.polygons]
            bpy.data.objects.remove(s); continue
        N, reach = 60, g.get("reach", 0.16) * size
        grid = {}
        for i in range(-N, N + 1):
            for j in range(-N, N + 1):
                h = paint_at(tree, tri, px, c + r * (i / N * reach) + u * (j / N * reach) + n * size * 0.35, -n)
                if h: grid[i, j] = (h[1], h[2])
        mid = [grid[i, j][1] for i in range(-3, 4) for j in range(-3, 4) if (i, j) in grid]
        if not mid: raise SystemExit("no surface under the gem of " + job["key"])
        tone = np.median(np.array(mid), axis=0)
        ok = lambda k: k in grid and np.abs(grid[k][1] - tone).max() < g.get("tol", 0.20)
        start = min((k for k in grid if ok(k)), key=lambda k: k[0] ** 2 + k[1] ** 2)
        blob, st = {start}, [start]
        while st:
            i, j = st.pop()
            for k in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if k not in blob and ok(k): blob.add(k); st.append(k)
        xs, zs = np.array([k[0] for k in blob]) / N * reach, np.array([k[1] for k in blob]) / N * reach
        x0, x1, z0, z1 = np.percentile(xs, 1.5), np.percentile(xs, 98.5), np.percentile(zs, 1.5), np.percentile(zs, 98.5)
        found = ((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2)
        cx, cz = found[0] + g.get("dx", 0) * size, found[1] + g.get("dz", 0) * size
        if g.get("own"): cx, cz = g.get("dx", 0) * size, g.get("dz", 0) * size          # (own middle: from the patch's middle)
        grow = g.get("grow", 1.06)
        rx, rz = g["rx"] * size if "rx" in g else found[2] * grow, g["rz"] * size if "rz" in g else found[3] * grow
        if g["shape"] == "round" and not g.get("oval"): rx = rz = g.get("rx", 0) * size or (rx + rz) / 2
        fill = len(blob) / N / N * reach * reach / max(4 * found[2] * found[3], 1e-9)
        notes.append("mid %.3f,%.3f r %.3f,%.3f fill %.2f tone %s" % (cx / size, cz / size, rx / size, rz / size, fill, np.round(tone, 2)))
        m = c + r * cx + u * cz
        ring = outline(g["shape"], g.get("corners"))
        depth = []
        for a, b in ring + [(0, 0)]:
            h = tree.ray_cast(m + r * a * rx * 0.92 + u * b * rz * 0.92 + n * size * 0.35, -n)
            depth.append(h[3] if h[0] is not None else None)
        real = sorted(d for d in depth if d is not None)
        base = size * 0.35 - real[len(real) // 3]                       # (height of the setting under the gem, its upper part)
        small = min(rx, rz)
        b, k = len(V), len(ring)
        # (the painted gem under it is a dome: the cut gem's top clears its highest point, its rim follows the setting)
        inner = [tree.ray_cast(m + r * a * rx * t + u * q * rz * t + n * size * 0.35, -n)[3] for a, q in ring for t in (0.3, 0.6)]
        inner = [size * 0.35 - d for d in inner if d is not None]
        top = max(base + 0.42 * small * g.get("high", 1), sorted(inner)[int(len(inner) * 0.9)] + 0.06 * small)
        rim = [base if d is None else min(max(size * 0.35 - d, base - 0.1 * small), base + 0.4 * small) + 0.06 * small for d in depth[:k]]
        V += [tuple(m + r * a * rx + u * q * rz + n * (base - 0.5 * small)) for a, q in ring]
        V += [tuple(m + r * a * rx + u * q * rz + n * h) for (a, q), h in zip(ring, rim)]
        V += [tuple(m + r * a * rx * 0.64 + u * q * rz * 0.64 + n * top) for a, q in ring]
        for t in (0, 1):
            F += [[b + t * k + i, b + t * k + (i + 1) % k, b + (t + 1) * k + (i + 1) % k, b + (t + 1) * k + i] for i in range(k)]
        V.append(tuple(m + n * (top + 0.04 * small))); V.append(tuple(m - n * (0.5 * small - base)))
        F += [[b + 2 * k + i, b + 2 * k + (i + 1) % k, len(V) - 2] for i in range(k)] + [[b + (i + 1) % k, b + i, len(V) - 1] for i in range(k)]
    if V:
        gm = bpy.data.meshes.new(gname); gm.from_pydata(V, [], F); gm.uv_layers.new(name="UVMap")
        for q in gmats: gm.materials.append(q)
        bm = bmesh.new(); bm.from_mesh(gm); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(gm); bm.free()
        go = bpy.data.objects.new("c_255_255_255", gm); bpy.context.scene.collection.objects.link(go)
    for o in list(bpy.data.objects):
        if o.type != "MESH": bpy.data.objects.remove(o)
    lib.export_fbx(os.path.abspath(job["out"]))
    a, b2 = box([o for o in bpy.data.objects if o.type == "MESH"])
    print("SEATED", job["key"], "paint off %.4f" % far, "pushed out %.4f" % (max(push) / size), "torn", len(isl), "gems", len(job["gems"]), "box", "same" if np.abs(np.concatenate([a - lo, b2 - hi])).max() < size * 0.004 else "CHANGED %s %s" % (np.round(a - lo, 3), np.round(b2 - hi, 3)), "|".join(notes), flush=True)


for job in json.load(open(sys.argv[sys.argv.index("--") + 1], encoding="utf-8")):
    try:
        mend(job)
    except (SystemExit, Exception) as e:  # noqa: BLE001
        import traceback; print("FAILED", job["key"], str(e)[:300], traceback.format_exc().splitlines()[-2], flush=True)
