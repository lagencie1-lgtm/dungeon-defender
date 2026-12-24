import bpy, math, os, numpy as np, random, bmesh
from mathutils import Vector, Matrix
from math import sin,cos,pi,sqrt,exp
V=Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(517)
R=rng.uniform
def rgb(h):return np.array(list(bytes.fromhex(h)),float)
def clamp(a):return np.clip(a,0,1)
def mix(a,b,x):return a+(b-a)*clamp(x)[...,None]
def ga(a,w):return np.exp(-(a/w)**2)
def fract(x):return x-np.floor(x)
def noise(x,y,n,m,seed):
    a=np.random.default_rng(seed).uniform(-1,1,(m+2,n+2))
    u=x*n;v=y*m;i=u.astype(int);j=v.astype(int)
    return ((1-fract(u))*a[j,i]+fract(u)*a[j,i+1])*(1-fract(v))+((1-fract(u))*a[j+1,i]+fract(u)*a[j+1,i+1])*fract(v)
tiles={}
pixels=np.ones((1024,1024,4),'f')
def tile(name,X,Y,W,H,colors,style,seed=1):
    w,h=W-8,H-8
    tiles[name]=(X+4.5,Y+4.5,w-1,h-1)
    y,x=np.mgrid[0:h,0:w]/np.array([h-1,w-1])[:,None,None]
    a,b,c=map(rgb,colors.split())
    n=lambda i,j,k:noise(x,y,i,j,k+43*seed)
    t=n(9,8,2); fine=n(w//3,h//3,3);q=n(22,16,6)
    u=x+.009*q+.003*fine;v=y+.012*t+.004*q
    edge=np.minimum(u,1-u)
    if style in ('wood','tile'):
        warp=x+.03*np.sin(y*8+seed*3+x*6)+.018*n(5,5,11)+.004*q
        for k in range(2):
            X0=.2+.6*((seed*.83+k*.3)%1);Y0=.23+.53*((seed*.32+k*.56)%1)
            d=np.hypot((x-X0)*1.5,y-Y0)
            warp+=.07*ga(d,.14)*np.sin((x-X0)*18)
        grain=noise(clamp(warp),y,29,5,8+seed)
        s=fract(8*warp+.22*grain+.07*t)
        lines=ga(s-.43,.052)*clamp(.65+n(10,6,9))-.55*ga(s-.53,.06)
        val=.5+.09*t+.042*q+.05*grain+.025*fine-.18*lines-.16*ga(edge,.08)+.12*ga(edge-.105,.034)
        val+=.08*np.cos(x*7-3.1)
        if style=='wood':
            val+=.10*y-.28*ga(y,.18)-.35*ga(1-y,.17)+.16*ga(y-.065,.019)+.13*ga(y-.947,.017)
            val-=.085*ga(v-.16,.052)+.126*ga(v-.79,.053)
            # lifted splinters, ridged knots, dark chisel nicks
            for xx,yy,sz in [(.29,.335,.078),(.718,.675,.048)]:
                yy+=(seed-3)*.07
                d=np.hypot((u-xx+.12*(y-yy))/sz,(v-yy)/(.46*sz))
                val+=.115*ga(d-1.2,.22)-.22*ga(d-.87,.16)-.14*ga(d,.44)
                val-=.16*ga(x-xx-.028*np.sin(y*42),.012)*ga(y-yy,.099)
            for xx,yy,sz in [(.12,.23,.033),(.13,.74,.05),(.92,.62,.024),(.89,.43,.042),(.88,.31,.013)]:
                sy=y-yy+.01*t
                val+=.24*ga((u-xx)+.55*sy,.015)*ga(sy,sz)
                val-=.2*ga((u-xx)+.55*sy-.025,.01)*ga(sy,sz*.77)
            val+=.095*ga(edge-.098,.041)*clamp(t+.69)
            val+=.115*ga(edge-.093,.012)*clamp(.65+n(8,9,23))
            val-=.114*ga(s-.65,.072)*clamp(t+.32)
            val+=.08*ga(s-.72,.036)*clamp(.42+t)
            val-=.16*ga(s-.44,.022)*clamp(.6+t)
        else:
            val+=.16*(1-y)-.51*ga(1-y,.47)-.36*ga(y,.043)+.225*ga(v-.090,.029)-.19*ga(edge,.081)
            val+=.138*ga(edge-.128,.025)*clamp(.5+t)
            val+=.09*ga(s-.37,.084)*clamp(.42+q)
            val-=.195*ga(y-.64,.13)
            val+=.105*ga(v-.194,.144)*clamp(.65+n(4,4,50))+.14*ga(v-.083,.012)*clamp(.63+q)
            val+=.005*grain+.085*n(5,3,7)
    if style=='stone':
        r=np.minimum(edge,np.minimum(v,1-v))
        val=.52+.23*(y-.5)+.095*t+.045*q+.085*n(4,4,0)+.02*fine-.31*ga(r,.074)+.15*ga(r-.121,.051)+.159*ga(v-.865,.071)-.09*ga(v-.22,.19)
    if style in ('brass','bell'):
        ang=x*2*np.pi
        z=y+.002*q+.001*fine
        def spot(pos,width):return ga(fract(x-pos+.5)-.5,width)
        val=.455+.12*np.cos(ang*3+.4)+.065*np.cos(ang*7-.2)+.04*t+.022*q+.016*fine
        for pos in [.006,.257,.508,.755]:
            val+=.32*spot(pos+.008*t+.02*(y-.5),.035)+.065*spot(pos-.029+.005*q,.008)-.115*spot(pos+.085,.042)
        if style=='brass':
            val+=.19*y-.30*ga(z,.14)+.13*ga(z-.81,.065)-.13*ga(z-1,.05)
        else:
            val+=.09*np.cos(ang*4)+.12*y
            val+=np.interp(z,[0,.03,.045,.066,.094,.1,.13,.16,.2,.3,.48,.65,.79,.87,.94,1],[-.38,-.1,.14,.08,-.28,-.27,.1,-.04,.02,-.02,.04,.05,-.08,.1,-.18,-.34])
            for yy in [.096,.177,.228,.758,.817,.939]:
                val-=.22*ga(z-yy,.006)
                val+=.15*ga(z-yy-.009,.005)
    if name=='sea':val=.45+.21*y+.08*t+.14*ga(x-.25,.35)-.24*ga(y,.18)+.035*q
    if style=='leaf':val=.25+.52*y+.12*t+.16*ga(x-.52,.11)+.04*q
    if style=='bell':
        # shaded cut-metal pinstripes and radiating feathers on the waist
        lon=np.abs(fract((x-.0625)*2+.5)-.5)*np.pi
        z=y+.0015*q
        val-=.23*ga(lon,.56)*ga(z-.49,.2)
        for h in range(3):
            along=clamp((lon-.44)/(.96-h*.18))
            mid=.532-h*.068+(.107-.04*h)*along**1.7
            width=.031*(1-along**3)
            dist=np.maximum(np.maximum(.421-lon,lon-(1.4-.18*h))*.27,np.abs(z-mid)-width)
            val-=.27*ga(dist-.004,.007)
            val+=.34*clamp(-dist*430)+.16*ga(z-mid-.6*width,.006)*(dist<0)
        star=np.abs((lon-1.571)/.145)**.66+np.abs((z-.498)/.097)**.66
        val-=.25*ga(star-1,.105)
        val+=.32*clamp((1-star)*10)
        val+=.07*ga(z-.278,.006)
        val-=.167*ga(z-.266,.005)
        # small interrupted light strokes along the burnished rim
        val+=.18*ga(z-.047,.011)*clamp(.46+n(42,5,50))
        val-=.107*ga(z-.69,.091)
        val+=.118*ga(z-.605,.14)*clamp(.35+n(32,5,15))
        val-=.27*ga(z-.149,.022)*ga(fract(x*16+.5)-.5,.148)
        val+=.13*ga(z-.126,.006)*clamp(.69+t)
        val-=.15*ga(z-.01,.021)
        val+=.08*ga(z-.855,.025)*clamp(t+.68)
    col=mix(mix(a,b,2*val),c,2*val-1)
    pixels[Y:Y+H,X:X+W,:3]=np.pad(col/255,((4,4),(4,4),(0,0)),mode='edge')
tile('bell',0,0,1024,384,'78220e ed9226 fff39d','bell')
for i,col in enumerate(['38202a 924325 e7974a','352022 793b23 db773a','452126 a55329 f6b863','092235 087878 56ebcb','111f39 126772 3cdcc0','0a2439 0b8380 60f4cc']):
    tile(('w' if i<3 else 't')+str(i%3),128*i,384,128,384,col,'wood' if i<3 else 'tile',i+2)
for i,col in enumerate(['804338 d99360 ffe4a9','754036 cb8250 ffce8d','97513e e5a16f fff0bc','67382a b7653a ffd882']):
    tile('s'+str(i),768+128*(i%2),384+(i//2)*192,128,192,col,'stone',7+i)
for i,col in enumerate(['762209 ed9722 fff397','461d1d a35124 f8b541','251720 492426 995237','a26637 f3d697 fffad6','09222e 075966 27bfa9','434313 9dad25 ece94b','3f3612 75871a cfdf3e','41242a 6b3940 a55931']):
    tile(['gold','copper','deep','ivory','sea','lime','moss','iron'][i],256*(i%4),768+(i//4)*128,256,128,col,'leaf' if i in [5,6] else 'brass',i)
# PNG encoder to keep the painted sRGB values exact
import zlib,struct
def chunk(tag,b):
    return struct.pack('>I',len(b))+tag+b+struct.pack('>I',zlib.crc32(tag+b)&0xffffffff)
def savepaint():
    p=(np.clip(pixels[::-1,:,:3],0,1)*255+.5).astype('uint8')
    data=b''.join(b'\0'+row.tobytes() for row in p)
    open('paint.png','wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>2I5B',1024,1024,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(data,8))+chunk(b'IEND',b''))
savepaint()
mat=bpy.data.materials.new('Sunstruck');mat.use_nodes=True
nodes=mat.node_tree.nodes
bs=nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.92
im=nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(os.path.abspath('paint.png'));im.image.pack()
mat.node_tree.links.new(im.outputs['Color'],bs.inputs['Base Color'])
class Builder:
    def __init__(self):self.p=[];self.f=[];self.uv=[]
    def add(self,p):self.p.append(tuple(p));return len(self.p)-1
    def face(self,ids,m,uv):
        X,Y,w,h=tiles[m]
        self.f.append(ids)
        self.uv.extend([((X+w*min(1,max(0,s)))/1024,(Y+h*min(1,max(0,t)))/1024) for s,t in uv])
    def finish(self,name,pivot=(0,0,0)):
        me=bpy.data.meshes.new(name)
        me.from_pydata([V(p)-V(pivot) for p in self.p],[],self.f)
        me.update()
        uv=me.uv_layers.new(name='Paint')
        uv.data.foreach_set('uv',np.array(self.uv,dtype='f').ravel())
        bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        print(name,len(bm.faces),'open edges',sum(1 for e in bm.edges if not e.is_manifold))
        bm.to_mesh(me);bm.free();me.update()
        o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.location=pivot
        me.materials.append(mat)
        for f in me.polygons:f.use_smooth=True
        ns=[V((0,0,0)) for v in me.vertices]
        for f in me.polygons:
            for i in f.vertices:ns[i]+=f.normal*(f.area**.58)
        me.normals_split_custom_set_from_vertices([v.normalized() for v in ns])
        print(name,sum(len(f.vertices)-2 for f in me.polygons))
        return o
body=Builder();bell=Builder();B=body
def basis(axis,right=None):
    k=V(axis).normalized()
    if right is None:right=(1,0,0) if abs(k.x)<.94 else (0,1,0)
    j=k.cross(V(right)).normalized();i=j.cross(k)
    return i,j,k
def quad(a,b,c,d,m,x0=0,x1=1,y0=0,y1=1):
    B.face([a,b,c,d],m,[(x0,y0),(x1,y0),(x1,y1),(x0,y1)])
def lathe(p,profile,m='gold',n=12,axis=(0,0,1),start=-pi*.625,loop=False):
    i,j,k=basis(axis)
    out=[];ys=[];mm=[]
    for e,pr in enumerate(profile):
        z,r=pr[:2];y=pr[2] if len(pr)>2 else e/(len(profile)-1)
        out.append([B.add(V(p)+k*z+r*(cos(start+2*pi*a/n)*i+sin(start+2*pi*a/n)*j)) for a in range(n)])
        ys.append(y);mm.append(pr[3] if len(pr)>3 else m)
    for h in range(len(out) if loop else len(out)-1):
        a=out[h];b=out[(h+1)%len(out)]
        for t in range(n):quad(a[t],a[(t+1)%n],b[(t+1)%n],b[t],mm[h],t/n,(t+1)/n,ys[h],ys[(h+1)%len(out)])
    if not loop:
        for h in [0,-1]:B.face(out[h],mm[h],[(.496+.065*cos(2*pi*a/n),.58+.365*sin(2*pi*a/n)) for a in range(n)])
def stud(p,r,axis,m='gold',n=8):
    lathe(p,[(0,r,.12),(.45*r,.92*r,.54),(.78*r,.60*r,.85),(.91*r,.27*r,.94)],m,n,axis)
def band(p,r,h,m='gold',n=12,axis=(0,0,1)):
    b=min(h*.21,r*.2)
    lathe(p,[(-h/2,r-b),(-h/2+b,r),(h/2-b,r),(h/2,r-b)],m,n,axis)
def beam(a,b,w,d,m='w0',be=.08,right=None,scale=1,rough=0,mod=None):
    i,j,k=basis(V(b)-V(a),right);L=(V(b)-V(a)).length
    be=min(be,w*.31,d*.31,L*.30)
    e=be/L
    rings=[];Uvs=[]
    flip=int(abs(a[0]*133+a[1]*57+a[2]*25))
    for h,f in enumerate([0,e,1-e,1]):
        W=w*.5*(1+f*(scale-1));D=d*.5*(1+f*(scale-1))
        t=be*.67 if h in [0,3] else 0
        W-=t;D-=t;c=be-t*.69
        xy=[(-W+c,-D),(W-c,-D),(W,-D+c),(W,D-c),(W-c,D),(-W+c,D),(-W,D-c),(-W,-D+c)]
        ring=[];uv=[]
        for x,y in xy:
            pos=V(a)+k*(L*f)+i*x+j*y
            if rough:pos+=V([R(-rough,rough) for _ in range(3)])
            if mod:pos=mod(pos,x,y,f)
            ring.append(B.add(pos))
            uv.append((.5+.084*x/W,.64+.255*y/D) if m in ['gold','copper'] else (.5+.48*x/W,.5+.48*y/D))
        rings.append(ring);Uvs.append(uv)
    for h in range(3):
        q=rings[h];s=rings[h+1]
        for n in range(8):
            x0,x1=(.07,.93) if n%2==0 else (.93,1)
            if m in ['gold','copper','deep','ivory','iron','sea']:x0,x1=n/8,(n+1)/8
            v0,v1=[0,.08,.92][h],[.08,.92,1][h]
            if m.startswith('w'):
                if (flip+n//2)%2:x0,x1=1-x0,1-x1
                if (flip+n//2)%4>=2:v0,v1=1-v0,1-v1
                if L>4 and k.y>.9:
                    low=.02+.027*(flip%6);high=.98-.024*((flip+2)%5)
                    v0=low+v0*(high-low);v1=low+v1*(high-low)
            quad(q[n],q[(n+1)%8],s[(n+1)%8],s[n],m,x0,x1,v0,v1)
    for h in [0,-1]:B.face(rings[h],m,Uvs[h])
def block(x,y,z,w,d,h,m,be=.09,**kwargs):beam((x,y,z-h/2),(x,y,z+h/2),w,d,m,be,**kwargs)
def wood():return rng.choice(['w0','w0','w1','w2'])
def stone():return rng.choice(['s0','s0','s1','s2'])
def poly(p,xy,dep,axis,m,bev=.15,right=None):
    i,j,k=basis(axis,right);n=len(xy)
    rings=[]
    for z,sc in [(0,1),(dep*.65,1),(dep,1-bev)]:
        rings.append([B.add(V(p)+k*z+(i*x+j*y)*sc) for x,y in xy])
    for h in range(2):
        for t in range(n):
            l=(t+1)%n
            quad(rings[h][t],rings[h][l],rings[h+1][l],rings[h+1][t],m,t/n,l/n,h*.55,.6+h*.4)
    for h in [0,-1]:
        B.face(rings[h],m,[(.5+.45*x/max(abs(t[0]) for t in xy),.5+.45*y/max(abs(t[1]) for t in xy))for x,y in xy])
# Low coursed plinth
for h,(w,d,z,H,cnt) in enumerate([(6.83,6.43,.315,.63,6),(6.52,6.14,.866,.52,5)]):
    for side in (-1,1):
        widths=[R(.78,1.22) for _ in range(cnt)]
        x=-w/2
        for wi in widths:
            l=wi*w/sum(widths)
            block(x+l/2,side*(d/2-.49),z,l+.018,1,H,stone(),.149,rough=.038)
            x+=l
        l=(d-1.94)/4
        for t in range(4):block(side*(w*.5-.48),-1.5*l+t*l,z,.96,l+.02,H,stone(),.146,rough=.036)
block(0,0,.94,5.4,5.14,.32,'deep')
for t in range(9):beam((-.01+(.70*(t-4)),-3.,1.155),(.70*(t-4),3.,1.155),.71,.26,wood(),.055)
for s in [-1,1]:
    beam((-3.25,s*2.91,1.18),(3.25,s*2.91,1.18),.35,.35,'w1')
    beam((s*3.13,-2.87,1.18),(s*3.13,2.87,1.18),.35,.35,'w1')
# legs
for s in [-1,1]:
    for f in [-1,1]:
        a=V((s*2.82,f*2.51,1.21));b=V((s*2.67,f*1.89,6.99));k=(b-a).normalized()
        beam(a,b,.885,.85,wood(),.125,scale=.824)
        block(a.x,a.y,1.445,1.1,1.09,.51,'s2',.105,rough=.018)
        for t,w,h,m in [(.63,1.02,.37,'w1'),(.87,1.01,.22,'gold'),(4.6,.86,.24,'gold'),(5.04,.97,.59,'w1')]:
            beam(a+k*(t-h/2),a+k*(t+h/2),w,w,m,.06)
        for dr in [(s,0,0),(0,f,0)]:
            stud(a+k*.625+V(dr)*.483,.136,dr)
            stud(a+k*5+V(dr)*.46,.125,dr)
        beam((s*2.69,f*1.98,5.58),(s*2.7,f*.69,6.6),.42,.51,'w0',.075)
    beam((s*2.7,-2.53,6.58),(s*2.7,2.53,6.58),.75,.54,'w1',.08)
    beam((-3.26,s*1.69,6.82),(3.26,s*1.69,6.82),.54,.56,'w0',.085)
    for f in [-1,1]:
        beam((s*2.69,f*1.98,5.81),(s*1.78,f*2.02,6.72),.42,.4,'w2',.065,right=(0,1,0))
# bell and axle
pivot=(0,0,6.82)
for f in [-1,1]: band((0,f*1.36,6.82),.23,1.884,'w1',12,(0,1,0))
B=bell
profile=[(3.00,1.99,0),(3.07,2.035,.035),(3.17,2.03,.062),(3.295,1.91,.094),(3.326,1.826,.10),(3.41,1.82,.13),(3.56,1.645,.177),(3.63,1.61,.20),(3.72,1.55,.228),(4.18,1.365,.355),(4.8,1.236,.533),(5.48,1.166,.733),(5.55,1.17,.758),(5.64,1.22,.782),(5.73,1.208,.817),(5.79,1.14,.832),(5.98,1.045,.884),(6.13,.834,.94),(6.22,.525,.982),(6.22,.08,1,'copper'),(5.95,.08,.23,'copper'),(5.92,.55,.13,'copper'),(5.64,.94,.13,'copper'),(4.7,1,.09,'copper'),(3.83,1.23,.1,'copper'),(3.31,1.545,.21,'copper'),(3.05,1.81,.42,'copper'),(3.,1.86,.52,'copper')]
profile=[(z+max(0,6.2-z)*.054,r,*rest)for z,r,*rest in profile]
lathe((0,0,0),profile,'bell',40,loop=True)
band((0,0,6.228),.62,.21,'gold',20)
block(0,0,6.53,.61,.53,.73,'copper')
band(pivot,.43,.83,'gold',16,(0,1,0))
band((0,0,4.015),.15,4.19,'deep',10)
lathe((0,0,0),[(1.54,.133),(1.60,.301),(1.81,.474),(2.08,.492),(2.33,.327),(2.45,.145)],'gold',16)
band((0,0,1.986),.504,.138,'copper',16)
for f in [-1,1]:
    ax=(0,f,0)
    band((0,f*1.302,4.76),.74,.215,'copper',24,ax)
    band((0,f*1.411,4.76),.684,.155,'gold',24,ax)
    band((0,f*1.48,4.76),.571,.084,'sea',24,ax)
    star=[(0,.506),(.133,.142),(.452,0),(.133,-.142),(0,-.506),(-.133,-.142),(-.452,0),(-.133,.142)]
    poly((0,f*1.51,4.76),star,.092,ax,'ivory',.19)
for i in range(16):
    t=2*pi*i/16;ax=V((cos(t),sin(t),0))
    stud(ax*1.67+V((0,0,3.655)),.095,ax,'gold',6)
B=body
# roof carpentry
for f in [-1,1]:
    for s in [-1,1]:
        beam((0,f*2.18,8.842),(s*3.27,f*2.18,6.32),.429,.46,'w0',.09,right=(0,1,0))
        beam((s*.02,f*2.10,7.05),(s*1.29,f*2.10,7.76),.28,.33,'w2',.055,right=(0,1,0))
    beam((-2.76,f*2.15,6.84),(2.76,f*2.15,6.84),.54,.46,'w1',.065)
    beam((0,f*2.1,6.89),(0,f*2.1,8.95),.57,.58,'w0')
    ax=(0,f,0)
    band((0,f*2.45,7.10),.535,.29,'gold',12,ax)
    band((0,f*2.615,7.10),.377,.19,'sea',12,ax)
    stud((0,f*2.71,7.10),.228,ax)
    for s in [-1,1]:
        block(s*2.78,f*2.382,6.86,.61,.53,.69,'gold',.09)
        stud((s*2.78,f*2.63,6.86),.158,ax)
def roof(x):return 9.16-1.01*x+.122*x*x
def shingle(s,x,y,top,w,dz,m):
    bend=R(-.057,.057);tilt=R(-.08,.08)
    rings=[]
    for g,width,height,drop in [(0,.75,.19,.04),(.042,.94,.33,.017),(.11,1,.396,0),(.5,1,.365,0),(1,.94,.3,0)]:
        xx=x*(1-g)+top*g
        ring=[]
        for u,v in [(-.8,-1),(.8,-1),(1,-.54),(1,.6),(.75,1),(-.75,1),(-1,.6),(-1,-.54)]:
            yy=y+u*w*.5*width+bend*(1-g)
            zz=roof(xx)+dz+v*height*.5+.205*(abs(yy)/2.8)**4*(1-.82*g**2)+tilt*u*(1-g)-drop-.047*(u*u)
            ring.append(B.add((s*(xx-.032*u*u*(1-g)),yy,zz)))
        rings.append(ring)
    for h in range(4):
        for a in range(8):
            b=(a+1)%8
            x0,x1=[(.13,.87),(.87,.98),(.98,.85),(.96,.88),(.89,.11),(.12,.03),(.13,.02),(.02,.13)][a]
            ys=[.012,.076,.178,.614,1]
            quad(rings[h][a],rings[h][b],rings[h+1][b],rings[h+1][a],m,x0,x1,ys[h],ys[h+1])
    for h in [0,-1]:
        B.face(rings[h],m,[(.09,.01),(.91,.01),(.98,.025),(.98,.04),(.92,.069),(.08,.069),(.02,.04),(.02,.025)])
for s in [-1,1]:
    for row in range(3):
        far=[3.64,2.58,1.43][row];near=[1.87,.82,.133][row]
        count=[7,6,6][row]
        for t in range(count):
            w=[5.98,5.75,5.56][row]/count;y=(t-.5*(count-1))*w
            x=far+R(-.106,.102)
            dz=row*.135+R(-.036,.036)
            shingle(s,x,y,near,w+.105,dz,'t'+str(rng.randrange(3)))
    beam((s*3.22,-2.63,6.82),(s*3.22,2.63,6.82),.41,.4,'w0',.069)
beam((0,-2.76,9.36),(0,2.76,9.36),.746,.633,'w0',.145)
for f in [-1,1]:
    band((0,2.53*f,9.365),.54,.69,'gold',10,(0,1,0))
    stud((0,2.86*f,9.365),.241,(0,f,0),'gold')
lathe((0,0,0),[(9.53,.38),(9.71,.39),(9.81,.27),(9.85,.15),(10.39,.11),(10.51,.18),(10.74,.03)],'gold',10)
# spreading shoes, ironwood knee braces
for s in [-1,1]:
    for f in [-1,1]:
        a=V((s*1.57,f*2.72,1.21));b=V((s*2.88,f*2.26,3.36))
        beam(a,b, .56,.52,'w0',.08,right=(0,1,0),scale=.87)
        p=a.lerp(b,.48)
        beam(p-(b-a)*.10,p+(b-a)*.10,.62,.58,'gold',.045,right=(0,1,0))
        stud(p+V((0,f*.3,0)),.115,(0,f,0),'copper')
        a=V((s*3.00,f*1.14,1.21));b=V((s*2.74,f*2.45,3.27))
        beam(a,b,.54,.53,'w1',.084,scale=.89)
        p=a.lerp(b,.477)
        beam(p-(b-a)*.085,p+(b-a)*.085,.59,.58,'gold',.05)
        stud(p+V((s*.292,0,0)),.114,(s,0,0),'copper')
# front and back deck clasps
for f in [-1,1]:
    block(0,f*2.959,1.163,.595,.508,.514,'gold',.075)
    stud((0,f*3.185,1.153),.15,(0,f,0),'gold')
    for s in [-1,1]:
        block(s*3.103,f*2.615,1.155,.43,.478, .421,'w1',.074)
# fluttering swallowtail on the ridge pin
def pennant():
    rings=[]
    for h in range(13):
        t=h/12
        ring=[]
        for q,j in [(0,-1),(.5,-1),(1,-1),(1,1),(.5,1),(0,1)]:
            x=.04+1.98*t-.41*(1-abs(q*2-1))*t**4
            y=.21*sin(t*6.37)+j*.047+.061*q
            z=9.80+.657*q+.125*sin(5.8*t)+.21*t**4+.049*t*(q-.5)
            ring.append(B.add((x,y,z)))
        rings.append(ring)
    for h in range(12):
        for a in range(6):
            b=(a+1)%6;u=[0,.5,1,1,.5,0]
            quad(rings[h][a],rings[h][b],rings[h+1][b],rings[h+1][a],'t2' if h!=2 else 'ivory',u[a],u[b],.069+h/25,.069+(h+1)/25)
    for h in [0,-1]:B.face(rings[h],'sea',[(.5,.5)]*6)
pennant()
def sprig(p,theta,mult=1):
    for j in range(7):
        a=theta+R(-1.43,1.43)
        m=rng.choice(['moss','lime','lime'])
        d=V((cos(a),sin(a),0));w=V((-sin(a),cos(a),0))
        reach=mult*R(.25,.50);height=mult*R(.39,.81)
        v=V(p);tip=v+d*reach+V((0,0,height*R(.38,1.16)))
        if abs(tip.x)>3.735:tip.x=math.copysign(3.728-R(0,.044),tip.x)
        c=v.lerp(tip,.54)+V((0,0,.115*mult))
        half=w*mult*R(.123,.19)
        pts=[v,c+half,c+V((0,0,.075)),c-half,c-V((0,0,.081)),tip]
        ids=[B.add(t)for t in pts]
        for k in range(4):
            h=k+1;l=(k+1)%4+1
            for n in [0,5]:
                B.face([ids[n],ids[h],ids[l]],m,[(.5,0 if n==0 else .99),([0,.52,1,.41][k],.53),([0,.52,1,.41][l-1],.54)])
for f in [-1,1]:
    sprig((-1.87*f,3.19*f,.073),f*pi/2,1.28)
    sprig((1.10*f,3.17*f,.06),f*pi/2,.83)
    sprig((3.38*f,-1.17*f,.055),pi/2-f*pi/2,1.05)
    sprig((3.36*f,1.15*f,.07),pi/2-f*pi/2,1.10)
    sprig((3.25*f,2.28*f,.47),pi/2-f*pi/2,.76)
# low central rosettes at the ends of the deck
for s in [-1,1]:
    block(s*3.17,0,1.159,.449,.568,.446,'gold',.059)
    stud((s*3.375,0,1.162),.131,(s,0,0),'gold')
body.p=[(x,y,0 if z<.04 else z) for x,y,z in body.p]
body.finish('Body');bell.finish('Skin_bell',pivot)
bpy.ops.export_scene.gltf(filepath=os.path.abspath('model.glb'),export_format='GLB',export_materials='EXPORT',export_yup=True,export_image_format='AUTO',export_tangents=False)
