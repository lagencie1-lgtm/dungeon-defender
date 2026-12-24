import bpy,math,os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree as Tree
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath('model.glb'))
def get(name):
    o=bpy.data.objects[name]
    return [o.matrix_world@v.co for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons]
v,f=get('Body');u,g=get('Skin_bell')
A=Tree.FromPolygons(v,f,all_triangles=True)
pivot=bpy.data.objects['Skin_bell'].matrix_world.translation.copy()
print('pivot',pivot)
def bounds(coords):
    return [tuple(round(fn(p[i] for p in coords),3) for i in range(3)) for fn in (min,max)]
count=0
for step in range(-88,89):
    angle=step/4
    rot=Matrix.Rotation(math.radians(angle),3,'Y')
    r=[rot@(p-pivot)+pivot for p in u]
    D=Tree.FromPolygons(r,g,all_triangles=True)
    hits=A.overlap(D)
    count+=len(hits)
    if hits:
        cp=[r[t] for a,b in hits for t in g[b]]
        print(angle,len(hits),bounds(cp))

print('177 positions tested. Total Body / Skin_bell intersections',count)
