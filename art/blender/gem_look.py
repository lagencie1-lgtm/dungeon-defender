"""Close look at mended pieces: whole front, and the gem close up. blender -b -P gem_look.py -- out.png cols key=fbx=paint=r,g,b ..."""
import math, os, sys
import bpy
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, cols, items = a[0], int(a[1]), a[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def mat(path=None, c=(1, 0, 0.6)):
    m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree
    e = nt.nodes.new("ShaderNodeEmission"); nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    if path:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(path)); nt.links.new(t.outputs[0], e.inputs[0])
    else: e.inputs[0].default_value = (*c, 1)
    return m
for i, item in enumerate(items):
    key, fbx, paint, rgb = item.split("=")
    old = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    made = [o for o in bpy.data.objects if o not in old and o.type == "MESH" and len(o.data.vertices)]
    p, g = mat(paint), mat(c=[float(q) for q in rgb.split(",")])
    for o in made:
        o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
        o.data.materials.clear(); o.data.materials.append(g if o.name.startswith("c_255") else p)
    pts = [v.co for o in made for v in o.data.vertices]
    lo = Vector([min(q[k] for q in pts) for k in range(3)]); hi = Vector([max(q[k] for q in pts) for k in range(3)])
    size = max(hi - lo); mid = (lo + hi) / 2
    for r, t in enumerate([Matrix.Rotation(float(q), 4, "Z") for q in os.environ.get("TURN", "0,-0.6").split(",")]):
        for o in made:
            c = o.copy(); sc.collection.objects.link(c)
            c.matrix_world = Matrix.Translation(((i % cols) * 2.1 + r * 1.0, 0, -(i // cols) * 1.06)) @ Matrix.Scale(0.98 / size, 4) @ t @ Matrix.Translation(-mid)
    for o in made: o.hide_render = True
rows = (len(items) - 1) // cols + 1
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
w, h = cols * 2.1, rows * 1.06
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(w, h); cam.location = (w / 2 - 0.55, -20, 0.53 - h / 2); cam.rotation_euler = (math.pi / 2, 0, 0); cam.data.clip_end = 100
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.12, 0.13, 0.15)
k = 2000 / max(w, h); sc.render.resolution_x, sc.render.resolution_y = int(w * k), int(h * k)
sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True); print("SAVED", out)
