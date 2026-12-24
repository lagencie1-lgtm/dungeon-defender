"""Writes a model as a Roblox text mesh (version 1.01) so Studio can show it from its own content folder without an upload
(scripts/asset_gallery.py --trials). Run: blender -b -P mesh_text.py -- model.fbx out.mesh   (prints SIZE x y z)"""
import sys

import bpy

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
tris, pts = [], []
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
            pts.append(tris[-1][0])
lo = [min(p[i] for p in pts) for i in range(3)]
hi = [max(p[i] for p in pts) for i in range(3)]
mid = [(a + b) / 2 for a, b in zip(lo, hi)]
with open(out, "w", newline="\n") as f:
    f.write("version 1.01\n%d\n" % (len(tris) // 3))
    for p, n, uv in tris:
        f.write("[%.5f,%.5f,%.5f][%.4f,%.4f,%.4f][%.5f,%.5f,0]" % (*[a - b for a, b in zip(p, mid)], *n, uv[0], uv[1]))
print("SIZE", *[round(b - a, 4) for a, b in zip(lo, hi)], "TRIS", len(tris) // 3)
