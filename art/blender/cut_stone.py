"""A stone that is a smooth ball gets cut faces like the stones of the other sets (80 flat faces, same place, same size).
blender -b -P cut_stone.py -- in.fbx out.fbx"""
import os, sys
import bpy, bmesh
from mathutils import Matrix, Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("c_255")]:
    me = o.data
    lo = Vector(min(v.co[i] for v in me.vertices) for i in range(3))
    hi = Vector(max(v.co[i] for v in me.vertices) for i in range(3))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    size = [max(abs(v.co[i]) for v in bm.verts) for i in range(3)]
    bmesh.ops.transform(bm, verts=bm.verts, matrix=Matrix.Translation((lo + hi) / 2) @ Matrix.Diagonal([(hi[i] - lo[i]) / 2 / size[i] for i in range(3)] + [1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    new = bpy.data.meshes.new(me.name)
    bm.to_mesh(new)
    bm.free()
    for m in me.materials:
        new.materials.append(m)
    new.polygons.foreach_set("use_smooth", [False] * len(new.polygons))
    if not new.uv_layers:
        new.uv_layers.new(name=me.uv_layers[0].name if me.uv_layers else "UVMap")
    o.data = new
    print("CUT", src, o.name, len(me.polygons), "->", len(new.polygons), "faces")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
lib.export_fbx(os.path.abspath(out))
