"""The glowing stone of 13 weapons was a ball stuck at one fixed spot, beside the blade or in the jaw's gap (2026-12-25, the 20
cycles). Here it becomes a cut stone in the setting the weapon already has (the guard's boss, the gear's hub, the moon's middle),
on both faces, half sunk into the metal. Run: blender -b -P set_stones.py -- in.fbx out.fbx <key>"""
import math, os, sys
import bpy, bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# key: middle x, height z, half width, half height, corners  (read off art/blender/zoom_grid.py, model units)
STONES = {
    "gear_sword_twin_brambleguard": (0.0, 1.175, 0.060, 0.060, 8), "gear_sword_twin_cinderforge": (0.088, 1.256, 0.068, 0.068, 8),
    "gear_sword_twin_lanternwood": (0.0, 1.195, 0.068, 0.068, 8), "gear_sword_twin_moonstone": (-0.15, 1.264, 0.072, 0.072, 8),
    "gear_sword_twin_riftkeeper": (-0.10, 1.264, 0.070, 0.125, 6), "gear_sword_twin_rimewarden": (0.056, 1.296, 0.045, 0.045, 6),
    "gear_sword_twin_suncrest": (0.0, 1.284, 0.088, 0.135, 10),
    "gear_wrench_brambleguard": (-0.317, 2.117, 0.070, 0.070, 8), "gear_wrench_cinderforge": (0.060, 2.370, 0.072, 0.072, 8),
    "gear_wrench_hearthwatch": (-0.078, 2.420, 0.085, 0.085, 8), "gear_wrench_lanternwood": (0.170, 2.248, 0.060, 0.060, 8),
    "gear_wrench_moonstone": (-0.075, 1.845, 0.050, 0.050, 8), "gear_wrench_rimewarden": (-0.035, 1.913, 0.045, 0.045, 6),
}
src, dst, key = sys.argv[sys.argv.index("--") + 1:]
cx, cz, rx, rz, n = STONES[key]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(src))
P = {}
for o in bpy.data.objects:
    if o.type == "MESH" and len(o.data.vertices):
        o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix(); P[o.name] = o
body, glow = P["Body"], P["c_255_255_255"]
bm = bmesh.new(); bm.from_mesh(body.data); tree = BVHTree.FromBMesh(bm)
v, f, seat = [], [], []
for s in (-1, 1):          # front, back
    ys = []
    for i in range(9):     # the setting's surface under the stone: its middle and eight spots round it
        a = i / 8 * math.tau
        k = 0 if i == 8 else 0.7
        hit = tree.ray_cast(Vector((cx + math.cos(a) * rx * k, s * 5, cz + math.sin(a) * rz * k)), Vector((0, -s, 0)))[0]
        if hit: ys.append(s * hit.y)
    ys.sort()
    if not ys:
        raise SystemExit("nothing under the stone " + key)
    y = ys[len(ys) * 2 // 3]              # (on the upper part of the setting, so its rim shows no gap)
    seat.append(round(s * y, 3))
    b, h = len(v), min(rx, rz)
    for k, up in ((1.0, -0.6 * h), (1.0, 0.12 * h), (0.62, 0.5 * h)):
        v += [(cx + math.cos(i / n * math.tau + math.pi / n) * rx * k, s * (y + up), cz + math.sin(i / n * math.tau + math.pi / n) * rz * k) for i in range(n)]
    for j in (0, 1):
        for i in range(n):
            q = [b + j * n + i, b + j * n + (i + 1) % n, b + (j + 1) * n + (i + 1) % n, b + (j + 1) * n + i]
            f.append(q if s < 0 else q[::-1])
    top = [b + 2 * n + i for i in range(n)]
    low = [b + i for i in range(n)]
    f += [top, low[::-1]] if s < 0 else [top[::-1], low]
me = bpy.data.meshes.new(glow.data.name)
me.from_pydata(v, [], f)
me.uv_layers.new(name="UVMap")
for m in glow.data.materials: me.materials.append(m)
glow.data = me
bm2 = bmesh.new(); bm2.from_mesh(me); bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces); bm2.to_mesh(me)
import lib
lib.export_fbx(os.path.abspath(dst))
print("STONES", key, "seats", seat)
