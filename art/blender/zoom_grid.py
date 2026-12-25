"""A close look at one stretch of a model with a grid, to read off where something belongs.
Run: blender -b -P zoom_grid.py -- out.png <z0> <z1> <half width> key=fbx=paint ...      rows: front, back, right side"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, z0, z1, hw, items = os.path.abspath(a[0]), float(a[1]), float(a[2]), float(a[3]), a[4:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def mat(path=None, c=(1, 0, 0.6)):
    m = bpy.data.materials.new("m"); m.use_nodes = True; m.diffuse_color = (*c, 1)
    if path:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(path))
        m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"]); m.node_tree.nodes.active = t
    return m
red, dim, glow = mat(), mat(c=(0.1, 0.5, 1)), mat(c=(0, 1, 0.2))
W, H = 2 * hw + 0.15, z1 - z0 + 0.12
def bar(x, z, w, h, m):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -4, z)); b = bpy.context.active_object; b.scale = (w, 0.01, h); b.data.materials.append(m)
for i, item in enumerate(items):
    key, fbx, paint = item.split("=")
    old = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    made = [o for o in bpy.data.objects if o not in old and o.type == "MESH" and len(o.data.vertices)]
    p = mat(paint)
    for o in made:
        o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
        o.data.materials.clear(); o.data.materials.append(p if o.name.startswith("Body") else glow)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(o.data)
        for co, no in (((0, 0, z0), (0, 0, -1)), ((0, 0, z1), (0, 0, 1)), ((hw, 0, 0), (1, 0, 0)), ((-hw, 0, 0), (-1, 0, 0))):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=True)
        bm.to_mesh(o.data); bm.free()
    for r, t in enumerate((Matrix(), Matrix.Rotation(math.pi, 4, "Z"), Matrix.Rotation(-math.pi / 2, 4, "Z"))):
        for o in made:
            c = o.copy(); sc.collection.objects.link(c)
            c.matrix_world = Matrix.Translation((i * W, 0, -r * H - z0)) @ t
        bar(i * W, -r * H + (z1 - z0) / 2, 0.006, z1 - z0, red)
        k = math.ceil(z0 * 10)
        while k / 10 <= z1:
            bar(i * W, -r * H + k / 10 - z0, 2 * hw, 0.003 if k % 5 else 0.009, dim); k += 1
    for o in made: o.hide_render = True
n = len(items)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; w, h = n * W, 3 * H
cam.data.ortho_scale = max(w, h); cam.location = (w / 2 - W / 2, -10, z1 - z0 + 0.06 - h / 2); cam.rotation_euler = (math.pi / 2, 0, 0)
sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
k = 2000 / max(w, h); sc.render.resolution_x, sc.render.resolution_y = int(w * k), int(h * k)
sc.view_settings.view_transform = "Standard"
sc.render.filepath = out; bpy.ops.render.render(write_still=True); print("SAVED", out)
