"""Blender: fixes a skin's kit (game/tripo.fbx, textured) before tower_game.py (Lemp 2026-12-08, Scrapworks Ballista):
  drop    removes floating pieces: parts of the mesh (vertices welded by position) that touch nothing else, more than
          `gap` studs from the main body, and small (under 4 % of the vertices) - Tripo makes them from painted details
          it can't attach (the ring bow's end caps of Ballista 2)
  centre  moves the weapon (every loose piece wholly above `cut` x height, the same rule tower_game.py uses) so its bounds centre
          sits over the platform's centre
Run: blender -b -P skin_fix.py -- tripo.fbx out.fbx <drop|centre|both> [cut] [gap]
Writes out.fbx with the texture packed next to it as before (path_mode COPY, embed)."""
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:]
src, out, mode = os.path.abspath(args[0]), os.path.abspath(args[1]), args[2]
cut = float(args[3]) if len(args) > 3 else 0.55
gap = float(args[4]) if len(args) > 4 else 0.12
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
o = [x for x in bpy.context.scene.objects if x.type == "MESH"][0]
bpy.context.view_layer.objects.active = o
o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bm = bmesh.new()
bm.from_mesh(o.data)
bm.verts.ensure_lookup_table()

# components: edges plus vertices at the same spot (Tripo splits the surface at UV seams)
parent = list(range(len(bm.verts)))


def find(a):
    while parent[a] != a:
        parent[a] = parent[parent[a]]
        a = parent[a]
    return a


def union(a, b):
    a, b = find(a), find(b)
    if a != b:
        parent[a] = b


for e in bm.edges:
    union(e.verts[0].index, e.verts[1].index)
spot = {}
for v in bm.verts:
    k = (round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4))
    if k in spot:
        union(v.index, spot[k])
    else:
        spot[k] = v.index
comps = {}
for v in bm.verts:
    comps.setdefault(find(v.index), []).append(v)
order = sorted(comps.values(), key=len, reverse=True)
zs = [v.co.z for v in bm.verts]
H = max(zs) - min(zs)
print("components", len(order), "biggest", [len(c) for c in order[:5]], "height %.2f" % H)

if mode in ("drop", "both"):
    total = len(bm.verts)
    main = order[0]
    kd = KDTree(len(main))
    for i, v in enumerate(main):
        kd.insert(v.co, i)
    kd.balance()
    # grow "attached" outward: a piece counts as attached when it comes within `gap` of anything already attached
    attached = [main]
    rest = order[1:]
    changed = True
    trees = [kd]
    while changed:
        changed = False
        keep = []
        for c in rest:
            near = min(min(t.find(v.co)[2] for v in c[:: max(1, len(c) // 200)]) for t in trees)
            if near <= gap:
                attached.append(c)
                t = KDTree(len(c))
                for i, v in enumerate(c):
                    t.insert(v.co, i)
                t.balance()
                trees.append(t)
                changed = True
            else:
                keep.append(c)
        rest = keep
    drop = [c for c in rest if len(c) < 0.04 * total]
    for c in drop:
        lo = Vector([min(v.co[i] for v in c) for i in range(3)])
        hi = Vector([max(v.co[i] for v in c) for i in range(3)])
        print("DROP %d verts lo %s hi %s" % (len(c), tuple(round(x, 2) for x in lo), tuple(round(x, 2) for x in hi)))
    bmesh.ops.delete(bm, geom=[v for c in drop for v in c], context="VERTS")
    bm.verts.ensure_lookup_table()

if mode in ("centre", "both"):
    # the weapon: loose pieces (by edges only, as tower_game.py) wholly above the cut
    bm.verts.ensure_lookup_table()
    seen, weapon = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        st, isl = [v], []
        seen.add(v.index)
        while st:
            a = st.pop()
            isl.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    st.append(b)
        # (env MIN_TOP as in tower_game.py: the piece must also reach this fraction of the height)
        if min(p.co.z for p in isl) >= cut * H and max(p.co.z for p in isl) >= float(os.environ.get("MIN_TOP", "0")) * H:
            weapon += isl
    frame = [v for v in bm.verts if cut * H - 0.08 * H <= v.co.z < cut * H]
    wc = sum((v.co for v in weapon), Vector()) / len(weapon)
    fc = sum((v.co for v in frame), Vector()) / len(frame)
    # (the weapon's bounds centre, not its mean: the long bolt would pull the mean forward)
    wlo = Vector([min(v.co[i] for v in weapon) for i in range(3)])
    whi = Vector([max(v.co[i] for v in weapon) for i in range(3)])
    wb = (wlo + whi) / 2
    # frame top: its bounds centre in XY
    flo = Vector([min(v.co[i] for v in frame) for i in range(3)])
    fhi = Vector([max(v.co[i] for v in frame) for i in range(3)])
    fb = (flo + fhi) / 2
    # target: the platform's centre (the base ring's bounds centre), where the player expects the turning weapon
    # (Lemp: "the ballista is not centralized in the middle of the tower platform")
    base = [v for v in bm.verts if v.co.z < min(zs) + 0.08 * H]
    blo = Vector([min(v.co[i] for v in base) for i in range(3)])
    bhi = Vector([max(v.co[i] for v in base) for i in range(3)])
    bb = (blo + bhi) / 2
    print("platform centre", tuple(round(x, 2) for x in bb))
    d = Vector((bb.x - wb.x, bb.y - wb.y, 0))
    print("CENTRE weapon %d verts bounds-centre %s mean %s; frame top bounds-centre %s mean %s; move %s" % (
        len(weapon), tuple(round(x, 2) for x in wb), tuple(round(x, 2) for x in wc), tuple(round(x, 2) for x in fb),
        tuple(round(x, 2) for x in fc), tuple(round(x, 2) for x in d)))
    for v in weapon:
        v.co += d

bm.to_mesh(o.data)
bm.free()
o.data.update()
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, path_mode="COPY", embed_textures=True, object_types={"MESH"},
                         axis_forward="-Z", axis_up="Y")
print("EXPORTED", out)
