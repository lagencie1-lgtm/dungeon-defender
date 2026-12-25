"""One string per bow, from tip to tip (2026-12-25, the 20 cycles: every set bow had its own painted string AND a second glowing cord
a hand's width beside it that ran through the wood; the standard bow leaned over). The model's own string is cut out between the
tips, the glowing cord takes its exact place. Run: blender -b -P bow_string.py -- in.fbx out.fbx [upright]
 upright: turn the whole bow so that its string hangs straight (its handle stays where it was)"""
import math, os, sys
import bmesh, bpy, numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
a = sys.argv[sys.argv.index("--") + 1:]
THICK = 0.026                  # (the cord's radius; the bow is 4.6 high)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(a[0]))
obs = [o for o in bpy.data.objects if o.type == "MESH"]
for o in obs:
    o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
glow = [o for o in obs if o.name.startswith("c_255")]
body = next(o for o in obs if not o.name.startswith("c_255"))
name = glow[0].name if glow else "c_255_255_255"
if "upright" in a and glow:
    v = np.array([p.co[:] for p in glow[0].data.vertices]); z = v[:, 2]
    lo, hi = v[z < z.min() + 0.1].mean(0), v[z > z.max() - 0.1].mean(0)
    turn = math.atan2(hi[0] - lo[0], hi[2] - lo[2]); print("LEAN %.1f degrees" % math.degrees(turn))
    # (its own string is joined to the body again, so that the whole string is one and is cut out as one)
    h = np.array([p.co[:] for p in body.data.vertices]); mid = (h.min(0) + h.max(0)) / 2
    m = Matrix.Translation(mid) @ Matrix.Rotation(-turn, 4, "Y") @ Matrix.Translation(-Vector(mid))
    for o in obs: o.data.transform(m)
    bpy.ops.object.select_all(action="DESELECT"); glow[0].select_set(True); body.select_set(True); bpy.context.view_layer.objects.active = body; bpy.ops.object.join(); glow = []
for o in glow: bpy.data.objects.remove(o)
me = body.data
v = np.array([p.co[:] for p in me.vertices]); base = v.min(0); top = v.max(0)
tree = BVHTree.FromPolygons([p.co for p in me.vertices], [p.vertices for p in me.polygons])


def hits(y, z):
    x, out = top[0] + 1, []
    while len(out) < 4:
        h = tree.ray_cast(Vector((x, y, z)), Vector((-1, 0, 0)))[0]
        if h is None: break
        out.append(h.x); x = h.x - 1e-4
    return out


def string(z):
    """the free string at a height: its middle (x, y), its thickness, the middle of the air behind it"""
    got = [(y, h) for y in np.arange(-0.16, 0.161, 0.008) for h in [hits(y, z)] if len(h) > 1]
    got = [(y, h) for y, h in got if h[0] - h[1] < 0.16 and (len(h) == 2 or h[1] - h[2] > 0.035)]
    if not got: return None
    front = max(h[0] for _, h in got); got = [(y, h) for y, h in got if front - h[0] < 0.08]
    x = np.mean([(h[0] + h[1]) / 2 for _, h in got]); y = np.mean([y for y, _ in got])
    air = [(h[1] + h[2]) / 2 for _, h in got if len(h) > 2]
    return x, y, max(h[0] - h[1] for _, h in got), max(air) if air else x - 0.12, len(got) * 0.008


mid = (base[2] + top[2]) / 2
axis = [string(z) for z in np.arange(mid - 0.8, mid + 0.81, 0.1)]; axis = [q for q in axis if q]
X, WIDE = [float(np.median([q[i] for q in axis])) for i in (0, 4)]
ends = []
for d in (-1, 1):
    z = mid + d * 0.5
    while True:                                   # (as far as the string is free and runs on straight)
        q = string(z + d * 0.02)
        if q is None or abs(q[0] - X) > 0.07 or q[2] > 0.115 or q[4] > max(0.13, WIDE * 1.25): break
        z += d * 0.02
    ends.append(z - d * 0.01)
print("STRING x %.3f free from %.2f to %.2f of %.2f-%.2f" % (X, *ends, base[2], top[2]))
zs = np.arange(ends[0], ends[1] + 0.05, 0.05); air = []
for z in zs:
    q = string(float(z)); air.append(q[3] if q else X - 0.05)
line = lambda z: max(float(np.interp(z, zs, air)), X - 0.14)
bm = bmesh.new(); bm.from_mesh(me)
mine = lambda f: min(p.co.x for p in f.verts) > min(line(p.co.z) for p in f.verts) - 0.005 and f.calc_center_median().x > line(f.calc_center_median().z)
for z in ends:
    fs = [f for f in bm.faces if mine(f)]
    bmesh.ops.bisect_plane(bm, geom=list({e for f in fs for e in f.edges} | {p for f in fs for p in f.verts} | set(fs)), plane_co=(0, 0, z), plane_no=(0, 0, 1))
gone = [f for f in bm.faces if mine(f) and ends[0] < f.calc_center_median().z < ends[1]]
print("CUT", len(gone), "faces of", len(bm.faces))
bmesh.ops.delete(bm, geom=gone, context="FACES")
uv = bm.loops.layers.uv.active; stubs = []
for z in ends:
    rim = [e for e in bm.edges if e.is_boundary and all(abs(p.co.z - z) < 1e-3 and p.co.x > X - 0.14 for p in e.verts)]
    pts = np.array([p.co[:] for e in rim for p in e.verts]) if rim else np.array([[X, 0, z]])
    stubs.append(Vector(pts.mean(0))); print("  stub", len(rim), "edges at", pts.mean(0).round(3), "size", np.ptp(pts, 0).round(3))
    if rim:
        for f in bmesh.ops.holes_fill(bm, edges=rim, sides=0)["faces"]:
            for l in f.loops:
                o = next((k for k in l.vert.link_loops if k.face != f), None)
                if o: l[uv].uv = o[uv].uv
bm.to_mesh(me); bm.free()
d = (stubs[1] - stubs[0]).normalized(); p0, p1 = stubs[0] - d * 0.12, stubs[1] + d * 0.12
bpy.ops.mesh.primitive_cylinder_add(radius=THICK, depth=(p1 - p0).length, vertices=8, location=(p0 + p1) / 2)
s = bpy.context.active_object; s.rotation_mode = "QUATERNION"; s.rotation_quaternion = d.to_track_quat("Z", "Y"); bpy.context.view_layer.update()
s.data.transform(s.matrix_world); s.matrix_world = Matrix(); s.name = name
v = np.array([p.co[:] for p in me.vertices])
print("BOX before", (top - base).round(3), "after", np.ptp(v, 0).round(3))
lib.export_fbx(os.path.abspath(a[1]))
