"""The hero put together in Blender exactly as the game dressed it: every worn piece in the box the game gave it (the WORN lines the
photo rig writes, test/gallery). Pictures from any side, and a check of where an under piece comes through the piece over it.
Run by scripts/dress.py: blender -b -P dress.py -- job.json
job: {parts: [{key, obj, size, cf(12), fbx, paint, color, glow}], shots: [{out, from, to, fov, w, h}], hide: [regex],
      poke: [[outer regex, inner regex]]}      (Roblox axes: x right, y up, z back; Blender = -x, z, y)"""
import json, math, os, re, sys
import bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

job = json.load(open(sys.argv[sys.argv.index("--") + 1]))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def B(p):
    return Vector((-p[0], p[2], p[1]))


def mat(path, c, glow=False):
    m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.85; b.inputs["Specular IOR Level"].default_value = 0.15
    if path:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(path), check_existing=True)
        nt.links.new(t.outputs[0], b.inputs["Base Color"])
    else:
        b.inputs["Base Color"].default_value = (*[q ** 2.2 for q in c], 1)
    if glow:
        b.inputs["Emission Color"].default_value = (*[q ** 2.2 for q in c], 1); b.inputs["Emission Strength"].default_value = 1.2
    return m


cache, parts = {}, []
for n, p in enumerate(job["parts"]):
    if any(re.search(h, p["key"]) for h in job.get("hide", [])):
        continue
    if p.get("fbx"):
        k = (p["fbx"], p["obj"])
        if k not in cache:
            old = set(bpy.data.objects)
            bpy.ops.import_scene.fbx(filepath=os.path.abspath(p["fbx"]))
            got = [o for o in bpy.data.objects if o not in old and o.type == "MESH"]
            for o in got:
                o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix(); o.hide_render = True
                name = "glow" if o.name.startswith("c_255") else "Body"
                cache.setdefault((p["fbx"], name), []).append(o.data)
        ms = cache.get(k)
        if not ms:
            print("NO PART", p["key"], p["obj"]); continue
        pts = np.array([v.co for m in ms for v in m.vertices]); lo, hi = pts.min(0), pts.max(0)
        mid, raw = (lo + hi) / 2, np.maximum(hi - lo, 1e-6)
        # mesh point -> share of the box in Roblox axes -> the game's box -> the world -> Blender
        s = p["size"]
        S = Matrix.Diagonal((s[0] / raw[0], s[2] / raw[1], s[1] / raw[2], 1)) @ Matrix.Translation(-Vector(mid))
        obs = [bpy.data.objects.new("%d_%s" % (n, p["key"]), m.copy()) for m in ms]
    else:
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object
        s = p["size"]; S = Matrix.Diagonal((s[0], s[2], s[1], 1)); obs = [o]; o.name = "%d_%s" % (n, p["key"])
        o.data.transform(Matrix.Diagonal((s[0], s[2], s[1], 1))); S = Matrix()
        bv = o.modifiers.new("b", "BEVEL"); bv.width = min(s) * 0.18; bv.segments = 4
        dg = bpy.context.evaluated_depsgraph_get(); o.data = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear()
    c = p["cf"]; R = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
    T = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))       # Roblox -> Blender
    M = Matrix.Translation(B(c[:3])) @ (T @ R @ T.transposed()).to_4x4() @ S
    m = mat(p.get("paint"), p.get("color", (0.98, 0.9, 0.45)), p.get("glow"))
    for o in obs:
        if o.name not in sc.collection.objects and o.name not in bpy.context.collection.objects:
            sc.collection.objects.link(o)
        o.matrix_world = M; o.data.materials.clear(); o.data.materials.append(m)
        for q in o.data.polygons: q.material_index = 0
        parts.append((p["key"], o))
bpy.context.view_layer.update()

world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.45, 0.55, 1); world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
for d, e in (((0.5, 0.75, -0.75), 3.0), ((-0.7, -0.5, -0.5), 1.0)):
    l = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(l)
    l.data.energy = e; l.data.angle = 0.1; l.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
for q in job.get("shots", []):
    f, t = B(q["from"]), B(q["to"])
    cam.location = f; cam.rotation_euler = (t - f).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(q.get("fov", 45)); cam.data.clip_start = 0.02
    sc.render.resolution_x, sc.render.resolution_y = q.get("w", 700), q.get("h", 800)
    sc.render.filepath = os.path.abspath(q["out"]); bpy.ops.render.render(write_still=True)
    print("SHOT", q["out"])


def tree(rx):
    v, f = [], []
    for k, o in parts:
        # (limbs: the right one alone, so that the rays go to the middle of one leg or arm)
        if re.search(rx, k) and (o.matrix_world.translation.x < -0.2 or not re.search("greave|cuisse|boot|shoe|bracer|sleeve|pad", k)):
            n = len(v); v += [o.matrix_world @ p.co for p in o.data.vertices]; f += [[n + i for i in q.vertices] for q in o.data.polygons]
    return (BVHTree.FromPolygons(v, f), np.array(v)) if f else (None, None)


# round the outer piece, rays from outside to its middle line: where the inner piece is met first although the outer one stands
# close behind it (0.12), it comes through
for a, b in job.get("poke", []):
    (ta, va), (tb, vb) = tree(a), tree(b)
    if ta is None or tb is None:
        print("POKE", a, b, "missing"); continue
    lo, hi = va.min(0), va.max(0); mid = (lo + hi) / 2; r = 3 * max(hi[0] - lo[0], hi[1] - lo[1])
    seen = bad = 0; most = 0; where = []
    for z in np.linspace(lo[2] + 0.01, hi[2] - 0.01, 40):
        for i in range(72):
            w = i / 72 * 2 * math.pi; d = Vector((math.cos(w), math.sin(w), 0)); s = Vector((mid[0], mid[1], z)) + d * r
            ha = ta.ray_cast(s, -d, r); hb = tb.ray_cast(s, -d, r)
            if ha[0] is None: continue
            seen += 1
            if hb[0] is not None and hb[3] < ha[3]:
                bad += 1; g = ha[3] - hb[3]; most = max(most, g); where.append(z)
    print("POKE %s through %s: %.1f%% of the view, up to %.3f, heights %s" % (b, a, 100 * bad / max(seen, 1), most,
          "%.2f..%.2f of %.2f..%.2f" % (min(where), max(where), lo[2], hi[2]) if where else "-"))
