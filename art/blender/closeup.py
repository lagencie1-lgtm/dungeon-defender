"""Close pictures of any model from any side: blender -b -P closeup.py -- out.png W job.json
job.json: [[fbx, paint, [r,g,b] of the glow, [[turn, pitch, zoom, x, z], ...]], ...]  one row per model; turn 0 = the front, 90 = its left,
pitch = looking down; zoom 1 = the whole model; x, z = the middle of the picture in shares of the model's biggest side."""
import json, math, os, sys
import bpy
from mathutils import Matrix, Vector
out, W, job = sys.argv[-3], int(sys.argv[-2]), json.load(open(sys.argv[-1]))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mat(path=None, c=(1, 0, 0.6)):
    m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.8
    if path:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(path)); nt.links.new(t.outputs[0], b.inputs["Base Color"])
        nt.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 0.45
    else:
        b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 0.8
    return m


cols = max(len(j[3]) for j in job)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.clip_end = 200
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun); sun.data.energy = 2.2
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.37, 0.42, 1)
sc.render.resolution_x = sc.render.resolution_y = W
tiles = []
for r, (fbx, paint, rgb, shots) in enumerate(job):
    old = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx))
    new = [o for o in bpy.data.objects if o not in old]
    made = [o for o in new if o.type == "MESH" and len(o.data.vertices)]
    p, g = mat(paint), mat(c=rgb)
    for o in made:
        w = o.matrix_world.copy(); o.parent = None; o.modifiers.clear(); o.matrix_world = w
        o.data.transform(w); o.matrix_world = Matrix()
        o.data.materials.clear(); o.data.materials.append(g if o.name.startswith("c_255") else p)
    pts = [v.co for o in made for v in o.data.vertices]
    lo = Vector([min(q[k] for q in pts) for k in range(3)]); hi = Vector([max(q[k] for q in pts) for k in range(3)])
    size, mid = max(hi - lo), (lo + hi) / 2
    for c, (turn, pitch, zoom, x, z) in enumerate(shots):
        t, e = math.radians(turn), math.radians(pitch)
        rot = Matrix.Rotation(-t, 4, "Z") @ Matrix.Rotation(math.pi / 2 - e, 4, "X")
        at = mid + Matrix.Rotation(-t, 4, "Z") @ Vector((x * size, 0, 0)) + Vector((0, 0, z * size))
        cam.matrix_world = Matrix.Translation(at) @ rot @ Matrix.Translation((0, 0, size * 10)); cam.data.clip_end = size * 30; cam.data.clip_start = size * 0.1
        cam.data.ortho_scale = size * 1.06 / zoom
        sun.matrix_world = Matrix.Rotation(-t, 4, "Z") @ Matrix.Rotation(math.radians(50), 4, "X") @ Matrix.Rotation(math.radians(-30), 4, "Y")
        f = "%s_%d_%d.png" % (out[:-4], r, c); sc.render.filepath = os.path.abspath(f); bpy.ops.render.render(write_still=True); tiles.append((r, c, f))
    for o in new:
        bpy.data.objects.remove(o)
print("TILES", json.dumps(tiles))
