import sys; sys.path.insert(0,'scripts')
import numpy as np, cv2
from PIL import Image
from quiet_lining import raster
d=np.load('tools/look/hw_split.npz'); n=1024
old=np.asarray(Image.open('art/cycles/gear_helm_hearthwatch_paint.png').convert('RGB').resize((n,n))).copy()
new=np.asarray(Image.open('tools/redo/gear_helm_hearthwatch_shell_paint.png').convert('RGB'))
c=d['corners'].mean(1); pl=d['plume']==1
r=np.hypot(c[:,0],c[:,1]); z=c[:,2]; az=np.degrees(np.abs(np.arctan2(c[:,0],-c[:,1])))
lim=np.where(z<1.12,.405,np.where(z<1.27,.375,np.where(z<1.42,.33,.36)))
pl=pl|((az>105)&(c[:,1]>0)&(z>.6)&(z<1.75)&(r>lim)&(np.abs(c[:,0])<.25))
# red bits of the crest above belong to it too

P=raster(d['uv'],pl,n)>0
S=raster(d['uv'],~pl,n)>0
out=new.copy()
# feather: old paint, helmet scraps on it filled with the red round them
hsv=cv2.cvtColor(old,cv2.COLOR_RGB2HSV).astype(int)
red=((hsv[...,0]<9)|(hsv[...,0]>171))&(hsv[...,1]>135)
ratio=old[...,1]/np.maximum(old[...,0],1.0)
red=red&(ratio<.42)&~((ratio>.3)&(old[...,0]<150))
bad=P&~red
bad=cv2.dilate(cv2.morphologyEx(bad.astype(np.uint8),cv2.MORPH_OPEN,np.ones((2,2),np.uint8)),np.ones((5,5),np.uint8)).astype(bool)&P
print('feather texels',P.sum(),'cleaned',bad.sum())
# where the helmet's colours lie on the feather: take the paint of the mirrored place on its other, clean half
pos=np.zeros((n,n,3),np.float32); tris=np.where(pl)[0]
for t in tris:
    q=np.stack([d['uv'][t][:,0]*n-.5,(1-d['uv'][t][:,1])*n-.5],1); lo=np.floor(q.min(0)).astype(int)-1; hi=np.ceil(q.max(0)).astype(int)+2
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1])); a0,b0,c0=q
    D=(b0[1]-c0[1])*(a0[0]-c0[0])+(c0[0]-b0[0])*(a0[1]-c0[1])
    if abs(D)<1e-9: continue
    u=((b0[1]-c0[1])*(X-c0[0])+(c0[0]-b0[0])*(Y-c0[1]))/D; v=((c0[1]-a0[1])*(X-c0[0])+(a0[0]-c0[0])*(Y-c0[1]))/D; w1=1-u-v
    m=(u>-.35)&(v>-.35)&(w1>-.35)&(X>=0)&(Y>=0)&(X<n)&(Y<n)
    P3=u[...,None]*d['corners'][t][0]+v[...,None]*d['corners'][t][1]+w1[...,None]*d['corners'][t][2]
    pos[Y[m],X[m]]=P3[m]
f=old.astype(np.float32); fill=f.copy()
has=np.abs(pos).sum(2)>0
good=P&~bad&has; gy,gx=np.where(good); G=pos[gy,gx]; by,bx=np.where((bad|(cv2.dilate(bad.astype(np.uint8),np.ones((5,5),np.uint8))>0)&~S)&has)
mid=np.median(G[:,0]); print('middle',mid)
for i in range(0,len(by),400):
    q=pos[by[i:i+400],bx[i:i+400]].copy(); q[:,0]=2*mid-q[:,0]
    k=((q[:,None]-G[None])**2).sum(2).argmin(1); fill[by[i:i+400],bx[i:i+400]]=f[gy[k],gx[k]]
g=cv2.GaussianBlur(fill,(0,0),.8); fill=np.where(bad[...,None],g,fill)
only=P&~S
grow=cv2.dilate(P.astype(np.uint8),np.ones((7,7),np.uint8)).astype(bool)&~S
# white dots along the seams of the shell
o=out.astype(int); med=cv2.medianBlur(out,21).astype(int)
wh=S&(((o.min(2)>135)&(o.max(2)-o.min(2)<45))|((o[...,2]-med[...,2]>16)&(o.max(2)-o.min(2)<62)&(med.max(2)<175)&(med[...,2]>35)))&(raster(d['uv'],(c[:,1]<-.55)&(z>1.1)&(z<1.4),n)==0)
wh=cv2.dilate(wh.astype(np.uint8),np.ones((3,3),np.uint8)).astype(bool)&S
print('white dots',wh.sum())
g0=out.astype(np.float32); w0=(S&~wh).astype(np.float32)
for k in (1.5,3,6,12):
    g=cv2.GaussianBlur(w0,(0,0),k); q=cv2.GaussianBlur(g0*w0[...,None],(0,0),k)/np.maximum(g,1e-6)[...,None]
    t=wh&(g>.15); out[t]=q[t].astype(np.uint8); wh=wh&~t
f2=np.where((bad)[...,None],fill,f)
src=np.where(P[...,None],f2,fill); near=cv2.dilate(bad.astype(np.uint8),np.ones((5,5),np.uint8))>0; src=np.where((near&~P)[...,None],fill,src)
out[only|grow]=src[only|grow].clip(0,255).astype(np.uint8)
Image.fromarray(out).save('tools/look/gear_helm_hearthwatch_new.png')
dbg=out.copy(); dbg[only]=(255,0,255); dbg[P&S]=(0,255,255); dbg[bad&P]=(0,255,0); Image.fromarray(dbg).save('tools/look/hw_dbg.png'); print('P&S',(P&S).sum())
