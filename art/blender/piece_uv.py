"""Lists the loose pieces of a model with the texture triangles of each one.
blender -b -P piece_uv.py -- model.fbx out.json      (used by scripts/even_pieces.py and paint_box.py)
side: the triangle looks sideways, at: its middle as a share of the bounding box (Blender axes, front is low y)"""
import bpy, json, sys

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
pieces = []
for o in bpy.data.objects:
    if o.type != "MESH" or o.name.startswith("c_"):      # (the light part wears no paint)
        continue
    me = o.data
    me.transform(o.matrix_world)
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data
    low = [min(v.co[a] for v in me.vertices) for a in range(3)]
    high = [max(v.co[a] for v in me.vertices) for a in range(3)]
    parent = list(range(len(me.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    seen = {}
    for i, v in enumerate(me.vertices):
        k = tuple(round(c, 4) for c in v.co)
        if k in seen:
            parent[find(i)] = find(seen[k])
        else:
            seen[k] = i
    for e in me.edges:
        parent[find(e.vertices[0])] = find(e.vertices[1])
    groups = {}
    for t in me.loop_triangles:
        groups.setdefault(find(t.vertices[0]), []).append(t)
    for ts in groups.values():
        cs = [me.vertices[v].co for t in ts for v in t.vertices]
        pieces.append({
            "centre": [round(sum(c[a] for c in cs) / len(cs), 3) for a in range(3)],
            "uv": [[[round(x, 5) for x in uv[l].uv] for l in t.loops] for t in ts],
            "side": [abs(t.normal.z) < 0.7 for t in ts],
            "at": [[round((sum(me.vertices[v].co[a] for v in t.vertices) / 3 - low[a]) / (high[a] - low[a]), 4)
                    for a in range(3)] for t in ts],
        })
json.dump(pieces, open(out, "w"))
print("PIECES", len(pieces))
