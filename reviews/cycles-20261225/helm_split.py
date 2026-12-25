"""split the Hearthwatch helm's plume from its shell: writes shell-only fbx and face flags"""
import bpy,sys,os,bmesh,math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0,os.path.abspath('art/blender'))
import lib
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.abspath('art/cycles/gear_helm_hearthwatch.fbx'))
obs=[o for o in bpy.data.objects if o.type=='MESH']; o=max(obs,key=lambda q:len(q.data.vertices))
bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
m=o.data; P=[v.co for v in m.vertices]
# shell radius by height, taken where the plume never is: turned 60-120 degrees from the front (sides)
print('OBJ',[ (q.name,len(q.data.vertices),tuple(round(x,2) for x in q.dimensions)) for q in obs])
import collections
cx=0.0
prof=collections.defaultdict(list)
for f in m.polygons:
    c=f.center; a=math.degrees(math.atan2(c.x,-c.y)); 
    prof[round(c.z,1)].append((round(a),round(math.hypot(c.x,c.y),2)))
for z in sorted(prof):
    b=[r for a,r in prof[z] if abs(a)>150]; s=[r for a,r in prof[z] if 60<abs(a)<120]
    print('Z',z,'back',sorted(b)[:: max(1,len(b)//8)] if b else '', 'side',sorted(s)[:: max(1,len(s)//6)] if s else '')
kill=[]
for f in m.polygons:
    c=f.center; a=abs(math.degrees(math.atan2(c.x,-c.y))); r=math.hypot(c.x,c.y)
    if a>110 and c.y>0 and 0.60<c.z<1.42 and r>(0.47 if c.z<1.2 else 0.40): kill.append(f.index)
flag=np.zeros(len(m.polygons),int); flag[kill]=1
m.calc_loop_triangles()
uv=m.uv_layers[0].data
np.savez('tools/look/hw_split.npz',uv=np.array([[tuple(uv[i].uv) for i in t.loops] for t in m.loop_triangles]),plume=np.array([flag[t.polygon_index] for t in m.loop_triangles]),corners=np.array([[tuple(P[i]) for i in t.vertices] for t in m.loop_triangles]))
bm=bmesh.new(); bm.from_mesh(m); bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm,geom=[bm.faces[i] for i in kill],context='FACES'); bm.to_mesh(m); bm.free()
print('KILL',len(kill),'of',len(flag))
lib.export_fbx(os.path.abspath('tools/redo/gear_helm_hearthwatch_shell.fbx'))
