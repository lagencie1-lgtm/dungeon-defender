"""Writes a model as a Roblox text mesh (version 1.01) so Studio can show it from its own content folder without an upload
(scripts/asset_gallery.py --trials). Run: blender -b -P mesh_text.py -- model.fbx out.mesh [glow.mesh]   (prints SIZE x y z)
With glow.mesh the glowing part (c_255_255_255) becomes its own file, like an uploaded model's; prints BODY and GLOW: size, middle"""
import sys

import bpy

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
glow = (sys.argv[sys.argv.index("--") + 1:] + [None])[2] if len(sys.argv[sys.argv.index("--") + 1:]) > 2 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
tris, pts, shiny = [], [], []
for o in bpy.context.scene.objects:
    if o.type != "MESH" or not len(o.data.vertices):
        continue
    m, me = o.matrix_world, o.data
    nm = m.to_3x3().inverted().transposed()
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data if me.uv_layers.active else None   # (a gem part has no paint: it gets the white corner)
    for t in me.loop_triangles:
        for li in t.loops:
            p = m @ me.vertices[me.loops[li].vertex_index].co
            n = (nm @ me.corner_normals[li].vector).normalized()
            # Blender (x, y, z up) to Roblox (-x, z up, y): the front is -Z, like an uploaded model's
            tris.append(((-p.x, p.z, p.y), (-n.x, n.z, n.y), uv[li].uv[:] if uv else (0.001, 0.999)))
            pts.append(tris[-1][0]); shiny.append(o.name.startswith("c_255"))
lo = [min(p[i] for p in pts) for i in range(3)]
hi = [max(p[i] for p in pts) for i in range(3)]
mid = [(a + b) / 2 for a, b in zip(lo, hi)]


def write(path, tris):
    q = [t[0] for t in tris]
    a, b = [min(p[i] for p in q) for i in range(3)], [max(p[i] for p in q) for i in range(3)]
    m = [(x + y) / 2 for x, y in zip(a, b)]
    with open(path, "w", newline="\n") as f:
        f.write("version 1.01\n%d\n" % (len(tris) // 3))
        for p, n, uv in tris:
            f.write("[%.5f,%.5f,%.5f][%.4f,%.4f,%.4f][%.5f,%.5f,0]" % (*[c - d for c, d in zip(p, m)], *n, uv[0], uv[1]))
    return [round(y - x, 4) for x, y in zip(a, b)] + [round(c - d, 4) for c, d in zip(m, mid)]


if glow and any(shiny):
    print("GLOW", *write(glow, [t for t, s in zip(tris, shiny) if s]))
    print("BODY", *write(out, [t for t, s in zip(tris, shiny) if not s]))
else:
    write(out, tris)
print("SIZE", *[round(b - a, 4) for a, b in zip(lo, hi)], "TRIS", len(tris) // 3)
