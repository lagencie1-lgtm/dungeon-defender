"""Blender: can the crossbows be cut off for the shooting animation? Lists the mesh's loose parts (separate pieces)
with their size and height, and how many triangles sit above the parapet. Run: blender -b -P split_check.py -- model.fbx"""
import sys
import bpy
src = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
o = [x for x in bpy.context.scene.objects if x.type == "MESH"][0]
bpy.context.view_layer.objects.active = o
o.select_set(True)
H = max((o.matrix_world @ v.co).z for v in o.data.vertices)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.separate(type="LOOSE")
bpy.ops.object.mode_set(mode="OBJECT")
parts = []
for p in bpy.context.selected_objects:
    zs = [(p.matrix_world @ v.co) for v in p.data.vertices]
    lo = [min(c[i] for c in zs) for i in range(3)]
    hi = [max(c[i] for c in zs) for i in range(3)]
    parts.append((len(p.data.polygons), lo, hi))
parts.sort(key=lambda t: -t[0])
print("PARTS", len(parts), "height", round(H, 2))
top = [t for t in parts if t[1][2] > 0.70 * H]
cross = [t for t in parts if t[1][2] <= 0.70 * H < t[2][2]]
for side, f in (("left (x<0)", lambda t: (t[1][0] + t[2][0]) < 0), ("right (x>0)", lambda t: (t[1][0] + t[2][0]) >= 0)):
    g = [t for t in top if f(t)]
    print("TOP", side, "pieces", len(g), "tris", sum(t[0] for t in g))
print("STRADDLE pieces crossing 70%% height: %d, tris %d" % (len(cross), sum(t[0] for t in cross)))
for n, lo, hi in cross:
    print("PART straddle tris %6d  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (n, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
for n, lo, hi in []:
    print("PART tris %6d  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (n, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
