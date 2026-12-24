def join(name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in PARTS[name]: o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[name][0]; bpy.ops.object.join()
    o = bpy.context.object; o.name = o.data.name = name; return o
body, bell = join("Body"), join("Skin_bell")
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
print("TRIS", tris(body), tris(bell))
from collections import Counter
C = Counter()
for o in (body, bell):
    for p in o.data.polygons: C[o.data.materials[p.material_index].name] += len(p.vertices) - 2
print("BYMAT", dict(C))
both = [body, bell]
for o in both: o.select_set(True)
from mathutils.bvhtree import BVHTree                    # faces nobody can ever see get no room in the picture
def tree(obs):
    V, F = [], []
    for o in obs:
        k = len(V); V += [v.co.copy() for v in o.data.vertices]; F += [[i + k for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)
DIR = []
for i in range(220):
    z = 1 - (i + .5) / 220 * 1.3; a = i * 2.39996; r = math.sqrt(max(0, 1 - z * z)); DIR.append(Vector((r * math.cos(a), r * math.sin(a), z)))
nh = 0
for o, tr in ((body, tree([body])), (bell, tree([bell]))):
    hid = o.data.attributes.new("hid", "INT", "FACE"); me = o.data
    for p in me.polygons:
        c = p.center; pts = [c] + [c.lerp(me.vertices[i].co, .8) for i in p.vertices]; see = False
        for q in pts:
            q = q + p.normal * .012
            for d in DIR:
                if d.dot(p.normal) > .05 and tr.ray_cast(q, d)[0] is None:
                    if d.z < 0 and q.z / -d.z < 3: continue
                    see = True; break
            if see: break
        if not see or me.attributes['under'].data[p.index].value: hid.data[p.index].value = 1; nh += 1
print("HIDDEN FACES", nh, "of", len(body.data.polygons) + len(bell.data.polygons))
def pick(f):
    for o in both:
        A = o.data.attributes
        for p in o.data.polygons: p.select = f(A["own"].data[p.index].value, A["hid"].data[p.index].value)
        for e in o.data.edges: e.select = False
        for v in o.data.vertices: v.select = False
bpy.context.view_layer.objects.active = body
bpy.context.tool_settings.mesh_select_mode = (False, False, True)
pick(lambda own, hid: not own and not hid); bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.smart_project(angle_limit=math.radians(64), island_margin=0, area_weight=.6, correct_aspect=True, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
pick(lambda own, hid: not hid); bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
for o in both:                                        # give the parts the eye rests on more of the picture
    uv = o.data.uv_layers[0].data; w = o.data.attributes["uvw"].data; h = o.data.attributes["hid"].data
    for p in o.data.polygons:
        for li in p.loop_indices: uv[li].uv = uv[li].uv * w[p.index].value if not h[p.index].value else (0, 0)
KEEP = {o.name: np.array([c for l in o.data.uv_layers[0].data for c in l.uv], "f") for o in both}
def stats():
    A = 0; grid = np.zeros((2048, 2048), "i4"); N = 2048; who = np.zeros((N, N), 'i4'); pair = Counter()
    for o in both:
        uv = o.data.uv_layers[0].data
        for p in o.data.polygons:
            if o.data.attributes["hid"].data[p.index].value: continue
            q = np.array([uv[i].uv[:] for i in p.loop_indices]) * N
            A += abs(sum(q[i][0] * q[(i + 1) % len(q)][1] - q[(i + 1) % len(q)][0] * q[i][1] for i in range(len(q)))) / 2 / N / N
            lo = np.maximum(np.floor(q.min(0)).astype(int), 0); hi = np.minimum(np.ceil(q.max(0)).astype(int), N)
            yy, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]] + .5; c = q.mean(0); ins = np.ones(xx.shape, bool)
            for i in range(len(q)):
                a_, b_ = q[i], q[(i + 1) % len(q)]; e_ = b_ - a_; L_ = np.hypot(*e_)
                if L_ < 1e-6: continue
                sg = np.sign(e_[0] * (c[1] - a_[1]) - e_[1] * (c[0] - a_[0])); ins &= (e_[0] * (yy - a_[1]) - e_[1] * (xx - a_[0])) / L_ * sg > .6
            G_ = grid[lo[1]:hi[1], lo[0]:hi[0]]; W_ = who[lo[1]:hi[1], lo[0]:hi[0]]
            for m_ in W_[ins & (G_ > 0)]: pair[(int(m_), p.material_index + 100 * (o is bell))] += 1
            G_ += ins; W_[ins] = p.material_index + 100 * (o is bell)
    print([(a, b, c) for (a, b), c in pair.most_common(8)], [m.name for m in body.data.materials], [m.name for m in bell.data.materials])
    return round(A, 3), int((grid > 1).sum())
def pack(shape, method, margin):
    for o in both: o.data.uv_layers[0].data.foreach_set("uv", KEEP[o.name])
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="ANY", scale=True, margin_method=method, margin=margin, shape_method=shape)
    bpy.ops.object.mode_set(mode="OBJECT")
best = None
for opt in (("CONCAVE", "FRACTION", .0022), ("CONCAVE", "FRACTION", .0026)):
    pack(*opt); f, ov = stats(); print("PACK", opt, "fill", f, "overlap px", ov)
    k = f - min(.3, ov / 4000)
    if best is None or k > best[0]: best = (k, opt)
pack(*best[1]); print("PACK chosen", best)
img = bpy.data.images.new("bake", BAKE, BAKE, alpha=False)
for m in MATS.values():
    n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; m.node_tree.nodes.active = n
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -.01)); fl = bpy.context.object
fl.data.materials.append(MATS["dark"]); 
sc.render.engine = "CYCLES"; sc.cycles.samples = SAMP; sc.cycles.use_denoising = False
try:
    pf = bpy.context.preferences.addons["cycles"].preferences
    for k in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
        try: pf.compute_device_type = k
        except Exception: continue
        pf.get_devices()
        if any(d.type == k for d in pf.devices):
            for d in pf.devices: d.use = d.type == k
            sc.cycles.device = "GPU"; print("GPU", k); break
except Exception as e: print("cpu", e)
sc.view_settings.view_transform = "Standard"
bpy.ops.object.select_all(action="DESELECT")
for o in both: o.select_set(True)
bpy.context.view_layer.objects.active = body
fl.data.materials[0] = MATS["dark"].copy(); [fl.data.materials[0].node_tree.nodes.remove(n) for n in list(fl.data.materials[0].node_tree.nodes) if n.type == "TEX_IMAGE"]
sc.render.bake.margin = 20
bpy.ops.object.bake(type="EMIT", margin=20, use_clear=True)
img.filepath_raw = os.path.join(HERE, "bake_raw.png"); img.file_format = "PNG"; img.save()
bpy.data.objects.remove(fl)
px = np.empty(BAKE * BAKE * 4, "f"); img.pixels.foreach_get(px); em = px.reshape(BAKE, BAKE, 4)[..., :3].max(2) == 0
k = 12; ok = np.argwhere(em[::k, ::k][:-2, :-2]); spot = None                 # an unpainted corner of the picture
for y, x in ok * k:
    if y > 12 and x > 12 and em[y - 12:y + 13, x - 12:x + 13].all(): spot = Vector(((x + .5) / BAKE, (y + .5) / BAKE)); break
print("SPOT", spot)
for o in both:
    for p in o.data.polygons:
        if o.data.attributes["hid"].data[p.index].value:
            for li in p.loop_indices: o.data.uv_layers[0].data[li].uv = spot
import subprocess                                       # brush filter + downscale outside Blender (PIL, numpy)
subprocess.run(["python", os.path.join(HERE, "brush.py")], check=True)
paint = bpy.data.images.load(os.path.join(HERE, "paint.png")); paint.name = "bell_tower_paint"; paint.pack()
fm = bpy.data.materials.new("paint"); fm.use_nodes = True; nt = fm.node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = paint
nt.links.new(t.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"]); nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = .9
for o in both:
    o.data.materials.clear(); o.data.materials.append(fm)
    for p in o.data.polygons: p.material_index = 0
    for n in ("loc", "edge", "rnd", "uvw", "own", "hid", "under"): o.data.attributes.remove(o.data.attributes[n])
bell.data.transform(Matrix.Translation(-PIVOT)); bell.location = PIVOT       # origin = the point it swings around
bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "model.glb"), export_format="GLB", export_yup=True, export_image_format="AUTO", use_selection=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "model.blend"))
