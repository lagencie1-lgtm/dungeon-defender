import bpy,math,os,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree as Tree
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath('model.glb'))
for ob in bpy.context.scene.objects:
    me=ob.data
    coords=[ob.matrix_world@v.co for v in me.vertices]
    verts=list(dict.fromkeys(tuple(v) for v in coords))
    ids={v:i for i,v in enumerate(verts)}
    remap=[ids[tuple(v)]for v in coords]
    faces=[tuple(remap[v]for v in f.vertices) for f in me.polygons]
    edge=collections.Counter()
    lookup=collections.defaultdict(set)
    for i,f in enumerate(faces):
        for n,t in enumerate(f):
            edge[f[n-1],t]+=1
            lookup[t].add(i)
    print(ob.name,'bad edge',sum(n!=1 or edge[b,a]!=1 for (a,b),n in edge.items()))
    todo=set(range(len(faces))); pieces=[];comp={};trees=[]
    while todo:
        own=set();queue=[todo.pop()]
        while queue:
            t=queue.pop();own.add(t);comp[t]=len(pieces)
            for v in faces[t]:
                more=lookup[v]&todo
                todo-=more;queue.extend(more)
        pieces.append(own)
    A=Tree.FromPolygons(verts,faces,all_triangles=True)
    links=set();vols=[]
    for a,b in A.overlap(A):
        if comp[a]!=comp[b]:links.add(comp[a]);links.add(comp[b])
    print('pieces',len(pieces))
    for k,c in enumerate(pieces):
        center=sum((Vector(verts[t]) for i in c for t in faces[i]),Vector())/(3*len(c))
        vol=0.
        for i in c:
            a,b,d=[Vector(verts[t])-center for t in faces[i]]
            vol+=a.dot(b.cross(d))/6
        if vol<=0 or k not in links:print(k,'volume',round(vol,5),'isolated',k not in links,center)
