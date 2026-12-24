"""The shared photo rig: checks a model and photographs it the same way for everybody.
Run: blender -b -P rig.py -- model.glb outdir [quick]
quick = only hero.png, sheet.png (4 views) and phone.png. Full adds 8 views, grey views and a bell swing view."""
import json, math, os, sys
import bpy
from mathutils import Vector, Matrix
a = sys.argv[sys.argv.index("--") + 1:]
src, out = os.path.abspath(a[0]), os.path.abspath(a[1]); quick = "quick" in a[2:]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
ms = [o for o in sc.objects if o.type == "MESH"]
dg = bpy.context.evaluated_depsgraph_get()
P = [o.matrix_world @ v.co for o in ms for v in o.data.vertices]
lo = Vector(min(p[i] for p in P) for i in range(3)); hi = Vector(max(p[i] for p in P) for i in range(3))
tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ms}
imgs = {i.name: list(i.size) for i in bpy.data.images if i.size[0]}
rep = dict(tris=tris, total_tris=sum(tris.values()), size=[round(x, 2) for x in hi - lo], floor=round(lo.z, 2),
           images=imgs, objects=[o.name for o in ms])
pr = []
if rep["total_tris"] > 20000: pr.append("over 20000 triangles")
if hi.x - lo.x > 7.6 or hi.y - lo.y > 7.6: pr.append("wider than 7.6")
if not 9 <= hi.z - lo.z <= 11: pr.append("height not between 9 and 11")
if abs(lo.z) > .05: pr.append("base not at z = 0")
if "Skin_bell" not in tris or "Body" not in tris or len(ms) != 2: pr.append("objects must be exactly Body and Skin_bell")
if len(imgs) != 1 or max(max(s) for s in imgs.values()) > 1024: pr.append("needs exactly one paint of at most 1024 px")
rep["problems"] = pr
json.dump(rep, open(os.path.join(out, "report.json"), "w"), indent=1); print("REPORT", json.dumps(rep))
for o in ms:                                             # matte, like the game's plain painted meshes
    for m in o.data.materials:
        b = m.node_tree.nodes.get("Principled BSDF") if m and m.node_tree else None
        if b:
            b.inputs["Roughness"].default_value = .85; b.inputs["Metallic"].default_value = 0
            for n in ("Emission Strength",):
                b.inputs[n].default_value = 0
            for n in ("Metallic", "Roughness", "Normal"):
                for l in list(b.inputs[n].links): m.node_tree.links.remove(l)
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 48
try: sc.eevee.use_raytracing = False
except Exception: pass
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.62, .74, .95, 1); bg.inputs[1].default_value = .62
def sun(rot, e, col, sh=True):
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = col; l.angle = math.radians(4); l.use_shadow = sh
    o = bpy.data.objects.new("s", l); o.rotation_euler = rot; sc.collection.objects.link(o); return o
lights = [sun((math.radians(48), 0, math.radians(-38)), 3.1, (1, .93, .8))]
gm = bpy.data.materials.new("ground"); gm.use_nodes = True
gb = gm.node_tree.nodes["Principled BSDF"]; gb.inputs["Roughness"].default_value = 1
bpy.ops.mesh.primitive_plane_add(size=400); g = bpy.context.object; g.data.materials.append(gm)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
key0 = lights[0].rotation_euler.copy()
def ground(c): gb.inputs["Base Color"].default_value = c
GREY, GRASS = (.42, .43, .45, 1), (.13, .24, .06, 1)
def shot(path, az, el, px, lens=60, fill=.8, w=None, h=None, target=5.0, dist=None):
    """az 0 = front (-Y), 90 = the model's side toward +X. The sun turns with the camera so each side is lit alike."""
    t = Vector((0, 0, target)); A = math.radians(az - 90); E = math.radians(el)
    cam.data.lens = lens
    d = dist or 11 / fill / (36 / lens)
    cam.location = t + Vector((math.cos(A) * math.cos(E), math.sin(A) * math.cos(E), math.sin(E))) * d
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    lights[0].rotation_euler = (key0.x, 0, key0.z + math.radians(az))
    sc.render.resolution_x = w or px; sc.render.resolution_y = h or px
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
j = lambda n: os.path.join(out, n)
ground(GREY); shot(j("hero.png"), 30, 18, 1100)
V = [("front", 0), ("right", 90), ("back", 180), ("left", 270)] + ([] if quick else [("fr", 45), ("br", 135), ("bl", 225), ("fl", 315)])
for n, az in V: shot(j(f"v_{n}.png"), az, 14, 700)
ground(GRASS); shot(j("phone.png"), 25, 33, 0, lens=35, w=844, h=390, target=3.5, dist=36)   # about the size in a run
if not quick:
    ground(GREY); shot(j("top.png"), 30, 55, 700)
    b = bpy.data.objects.get("Skin_bell")
    if b:
        keep = b.matrix_world.copy(); p = keep.translation.copy()
        b.matrix_world = Matrix.Translation(p) @ Matrix.Rotation(math.radians(22), 4, "Y") @ Matrix.Translation(-p) @ keep
        shot(j("swing.png"), 0, 10, 700); b.matrix_world = keep
    cl = bpy.data.materials.new("clay"); cl.use_nodes = True
    cl.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.5, .5, .5, 1)
    cl.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .9
    for o in ms:
        for i in range(len(o.data.materials)): o.data.materials[i] = cl
    for n, az in (("grey_front", 30), ("grey_back", 210)): shot(j(n + ".png"), az, 18, 700)
import numpy as np                                       # four views side by side
A = []
for n in ("front", "right", "back", "left"):
    im = bpy.data.images.load(j(f"v_{n}.png")); px = np.empty(len(im.pixels), "f"); im.pixels.foreach_get(px); A.append(px.reshape(700, 700, 4))
S = np.concatenate(A, 1); im = bpy.data.images.new("sheet", 2800, 700); im.pixels.foreach_set(S.ravel())
im.filepath_raw = j("sheet.png"); im.file_format = "PNG"; im.save()
