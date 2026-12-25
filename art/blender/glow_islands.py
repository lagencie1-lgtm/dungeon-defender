"""The loose pieces of every model's glowing part (c_255_255_255): stray splinters of highlight glow in the game as torn neon
flecks, a real gem is one closed piece. Lists each piece and draws the model from the front and the back, glow in green.
Run: blender -b -P glow_islands.py -- out.png columns key=fbx=paint ...     (- for no picture)"""
import math, os, sys
import bpy, bmesh
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, cols, items = a[0], int(a[1]), a[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def mat(path=None, c=(1, 0, 0.6)):
    m = bpy.data.materials.new("m"); m.use_nodes = True; m.diffuse_color = (*c, 1)
    if path and os.path.exists(path):
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(path))
        m.node_tree.links.new(t.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"]); m.node_tree.nodes.active = t
    return m
glow = mat(c=(0, 1, 0.2))
for i, item in enumerate(items):
    key, fbx, paint = item.split("=")
    old = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    made = [o for o in bpy.data.objects if o not in old and o.type == "MESH" and len(o.data.vertices)]
    p = mat(paint, (0.5, 0.5, 0.5))
    for o in made:
        o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
        o.data.materials.clear(); o.data.materials.append(glow if o.name.startswith("c_255") else p)
    pts = [v.co for o in made for v in o.data.vertices]
    lo = Vector([min(q[k] for q in pts) for k in range(3)]); hi = Vector([max(q[k] for q in pts) for k in range(3)])
    size = max(hi - lo)
    for o in made:
        if not o.name.startswith("c_255"): continue
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 1e-4); bm.faces.ensure_lookup_table()
        seen, isl = set(), []
        for f in bm.faces:
            if f.index in seen: continue
            stack, got = [f], []
            seen.add(f.index)
            while stack:
                g = stack.pop(); got.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen: seen.add(h.index); stack.append(h)
            ar = sum(g.calc_area() for g in got)
            c = sum((g.calc_center_median() * g.calc_area() for g in got), Vector()) / max(ar, 1e-12)
            rim = sum(e.calc_length() for g in got for e in g.edges if len(e.link_faces) == 1)
            isl.append((ar / size ** 2, len(got), c, rim / size))
        isl.sort(key=lambda q: -q[0])
        print("GLOW", key, "pieces", len(isl), "area %.4f" % sum(q[0] for q in isl), " ".join("%.4f/%d/%.2f@%.2f,%.2f,%.2f" % (q[0], q[1], q[3], *[(q[2][k] - lo[k]) / size for k in range(3)]) for q in isl[:7]), flush=True)
        bm.free()
    if out == "-":
        for o in made: bpy.data.objects.remove(o)
        continue
    mid = (lo + hi) / 2
    for r, t in enumerate((Matrix(), Matrix.Rotation(math.pi, 4, "Z"))):
        for o in made:
            c = o.copy(); sc.collection.objects.link(c)
            c.matrix_world = Matrix.Translation(((i % cols) * 2.15 + r * 1.0, 0, -(i // cols) * 1.08)) @ Matrix.Scale(0.96 / size, 4) @ t @ Matrix.Translation(-mid)
    for o in made: o.hide_render = True
if out != "-":
    rows = (len(items) - 1) // cols + 1
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    w, h = cols * 2.15, rows * 1.08
    cam.data.type = "ORTHO"; cam.data.ortho_scale = max(w, h); cam.location = (w / 2 - 0.57, -20, 0.54 - h / 2); cam.rotation_euler = (math.pi / 2, 0, 0); cam.data.clip_end = 100
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "FLAT"; sc.display.shading.color_type = "TEXTURE"
    k = 2000 / max(w, h); sc.render.resolution_x, sc.render.resolution_y = int(w * k), int(h * k)
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True); print("SAVED", out)
