# draw.py: draws the skull and jaw of the Skull look (modules/visuals) from the BodyParts3D bones.
# Out: <part>.png     R bone, G the lamp's light, B rim in the ground's colour, A shape
#      <part>-relief.png  R depth, G eye sockets, B mouth, A front of the jaw
import sys,numpy as np,cv2
from scipy import ndimage as nd
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
sys.path.insert(0,sys.path[0]); from bones import load
model,out=sys.argv[1:3]; K=float(sys.argv[3]) if len(sys.argv)>3 else 1.
rng=np.random.default_rng(7)
PITCH=np.radians(29); PX=6.0*K              # seen from below; pixels per mm
c,s=np.cos(PITCH),np.sin(PITCH); Rm=np.array([[1,0,0],[0,c,s],[0,-s,c]])   # x right, y up, z to the viewer
O=np.array([0,1.600,.03])
def view(v): return (v-O)*1000@Rm.T
def nz(a): return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def blur(a,s): return cv2.GaussianBlur(a.astype(np.float32),(0,0),s*K)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def noise(sh,sc,seed):
    r=np.random.default_rng(seed); g=r.random((int(sh[0]/sc/K)+4,int(sh[1]/sc/K)+4)).astype(np.float32); return cv2.resize(g,(sh[1],sh[0]),interpolation=cv2.INTER_CUBIC)
class Part:
    def __init__(q,m,open_=None):
        v,n,f,t=m; q.v=view(v); q.n=n@Rm.T; q.f=f; q.t=t
        q.sc=rs.EmbreeScene(); TriangleMesh(q.sc,q.v.astype(np.float32),q.f.astype(np.int32))
    def hit(q,o,d,far=None):
        r=q.sc.run(o.astype(np.float32),d.astype(np.float32),output=1); return r['primID'],r['tfar'],r['u'],r['v']
    def seen(q,p,n,l):            # which of points p see the lamp l
        d=l-p; L=np.linalg.norm(d,axis=1); d=d/L[:,None]; i,t,_,_=q.hit(p+n*.25,d); return (i<0)|(t>L-.5),d,L
def draw(q,name,lamps,eyes=None,mouth=None):
    m=9 if name=='skull' else 13; lo=q.v.min(0)[:2]-m; hi=q.v.max(0)[:2]+m; W,H=[int(round((hi-lo)[k]*PX)) for k in(0,1)]

    X,Y=np.meshgrid(np.arange(W)+.5,np.arange(H)+.5); x=lo[0]+X/PX; y=hi[1]-Y/PX
    far=520.; o=np.stack([x*0,y*0,np.full_like(x,far)],-1).reshape(-1,3); tgt=np.stack([x,y,np.zeros_like(x)],-1).reshape(-1,3); d=nz(tgt-o)
    i,t,u,w=q.hit(o,d); ok=i>=0; F=q.f[i.clip(0)]; P=o+d*t[:,None]; P[~ok]=0
    N=nz(q.n[F[:,0]]*(1-u-w)[:,None]+q.n[F[:,1]]*u[:,None]+q.n[F[:,2]]*w[:,None]); g=nz(np.cross(q.v[F[:,1]]-q.v[F[:,0]],q.v[F[:,2]]-q.v[F[:,0]]))
    N=np.where((np.sum(N*-d,1)<0)[:,None],-N,N); tooth=(q.t[i.clip(0)]&ok).reshape(H,W)
    im=lambda a:a.reshape(H,W); A=im(ok).astype(np.float32); Z=im(np.where(ok,P[:,2],-120)); n=N.reshape(H,W,3)
    hs=np.zeros((H,W),bool); hs[::2,::2]=True; idx=np.flatnonzero(ok&hs.ravel()); p=P[idx]; nn=N[idx]
    back=lambda f:(lambda h,m:cv2.resize((cv2.GaussianBlur(h,(0,0),.8)/np.maximum(cv2.GaussianBlur(m,(0,0),.8),1e-3)),(W,H),interpolation=cv2.INTER_LINEAR)*A)(*[im(q)[::2,::2].astype(np.float32) for q in(f,ok.astype(float))])
    ao=np.zeros(len(idx)); R=28
    for k in range(R):
        r=rng.normal(size=(len(idx),3)); r=nz(nz(r)+nn*1.02); a,tt,_,_=q.hit(p+nn*.3,r); ao+=np.where(a<0,1,np.clip(tt/45,0,1)**.7)
    f=np.zeros(H*W); f[idx]=ao/R; AO=back(f)
    G=np.zeros(len(idx))
    for (l,pw,soft) in lamps:
        for k in range(6):
            see,dd,L=q.seen(p,nn,np.array(l)+rng.normal(size=3)*2.5); G+=see*np.clip(np.sum(dd*nn,1)*.8+.2,0,1)*pw/(L*L+soft)/6
    f=np.zeros(H*W); f[idx]=G; G=back(f)**1.6; G=G/(1+G)
    ny,nx,nZ=n[...,1],n[...,0],n[...,2]
    key=np.clip(n@nz(np.array([-.35,.55,.75])),0,1); side=np.clip(n@nz(np.array([.8,.1,.45])),0,1)
    form=(.30+.55*key+.15*side)*(.25+.75*AO)*A
    # ink: silhouettes inside the shape, creases, hollows
    zb=blur(Z,1.3); jump=np.maximum(0,blur(Z,3.2)-zb); step=np.hypot(cv2.Sobel(zb,cv2.CV_32F,1,0),cv2.Sobel(zb,cv2.CV_32F,0,1))*K/8
    nb=np.stack([blur(n[...,k],1.4) for k in range(3)],-1); lap=sum((blur(nb[...,k],4)-nb[...,k])*0 for k in range(3))
    div=(cv2.Sobel(nb[...,0].astype(np.float32),cv2.CV_32F,1,0)-cv2.Sobel(nb[...,1].astype(np.float32),cv2.CV_32F,0,1))*K/8     # >0 ridge, <0 valley
    wob=.75+.5*noise((H,W),26,3)
    ink=np.clip(smooth(.6,3.2,jump)+smooth(.045,.15,-div*wob)*.9+smooth(1.6,3.6,step)*.6,0,1)
    ridge=smooth(.022,.10,div*(.55+.9*noise((H,W),34,31)))*(1-ink)
    # engraving: strokes that run round the form, thick where light falls
    pq=P.reshape(H,W,3)
    def strokes(dir_,per,warp,seed,amount):       # thin lines that swell and break where `amount` says
        ph=pq@np.array(dir_)+warp*noise((H,W),90,seed)+.35*noise((H,W),24,seed+1); t=np.abs(((ph/per)%1)-.5)*2
        am=np.clip(amount*(.35+1.1*noise((H,W),30,seed+2)),0,1); return smooth(1-.50*am,1-.50*am+.30,t)*smooth(.05,.35,am)
    shine=smooth(.72,.98,key)*AO+.75*smooth(.80,.98,side)*AO
    form=(.55+.45*key)*(.18+.82*AO**1.25)*A
    bone=.10+.31*form+.05*smooth(.5,.9,key)+(1-tooth)*.15*strokes([.25,1,.5],1.15,3.2,5,shine)+.50*ridge*(.25+.75*key)
    bone+=tooth*(.05+.16*smooth(.72,.97,key)+.10*strokes([1,.08,.1],.8,.6,41,shine))
    bone*=1-.95*ink
    light=G*(.62+.75*strokes([.45,.75,-.7],1.7,2.6,15,G*1.5))*(1-.9*ink)+np.minimum(G*1.8,1)*ridge*1.1
    # rim: the ground's colour comes round the edge
    Ae=blur(A,1.0); ed=nd.distance_transform_edt(A>.5)/K; fres=np.clip(1-nZ,0,1)
    rim=smooth(.55,.95,fres+.55*(noise((H,W),70,21)-.5)+.25*(strokes([.6,1,.4],1.3,3,23,np.ones((H,W)))-.4)+.22*np.clip(-ny,0,1))*smooth(34,6,ed)*(1-smooth(4,2,ed))*(1-ink*.8)
    outl=smooth(3.4,1.6,ed)
    bone*=1-.95*outl; light*=1-.95*outl; rim=rim*(1-outl)*.95; bone*=1-.8*rim
    a=np.clip((Ae-.25)*2,0,1); 
    # spread the depth past the edge, so the relief does not fall off there
    di=nd.distance_transform_edt(A<.5,return_distances=False,return_indices=True); Zs=blur(blur(Z[di[0],di[1]],3*6),3*6*.7)      # soft steps: a steep one would fold over itself when it turns
    return dict(name=name,art=[np.clip(q0,0,1).astype(np.float32) for q0 in(bone,light,rim,a)],Z=Zs,raw=Z,A=A,P=P.reshape(H,W,3),x=x,y=y,tooth=tooth,at=(-lo[0]*PX,hi[1]*PX))
def main():
    up,lo=load(model); S=draw(Part(up),'skull',[((0,-52,34),1500,40),((-20,2,16),330,40),((20,2,16),330,40),((0,-8,20),220,20)]); J=draw(Part(lo),'jaw',[((0,-22,34),1100,220)])
    Z0,ZR=-70.,170.; dep=lambda q:((q['Z']-Z0)/ZR).clip(0,1)
    # sockets: behind a lid laid over their rim
    Zc=S['raw'].astype(np.float32); r0=int(19*PX); lid=cv2.GaussianBlur(cv2.morphologyEx(Zc,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r0+1,2*r0+1))),(0,0),2*K)
    e=np.hypot((np.abs(S['x'])-33)/27,(S['y']-14)/23)<1; eyes=blur((smooth(3,8,lid-Zc)*e),1.6)
    mouth=blur((S['raw']<44)&(np.abs(S['x'])<30)&(S['y']<-38)&(S['A']>.5)&~S['tooth'],.7)
    # the jaw's front: what lies before the skull when the mouth is shut
    m=lambda q:(q['at'][0],q['at'][1]); dx,dy=int(round(m(S)[0]-m(J)[0])),int(round(m(S)[1]-m(J)[1])); h,w=J['A'].shape
    pad=np.full((h+dy+50,max(S['raw'].shape[1],w+dx+50)),-999.); pad[:min(pad.shape[0],S['raw'].shape[0]),:S['raw'].shape[1]]=np.where(S['A']>.5,S['raw'],-999)[:pad.shape[0]]
    front=blur((np.where(J['A']>.5,J['raw'],J['Z'])>pad[dy:dy+h,dx:dx+w]).astype(np.float32),1.0)
    front*=smooth(-30,-37,J['y']).astype(np.float32)      # not the tips that go up behind the cheekbones
    for q,g,b in((S,eyes,mouth),(J,0*front,front)):
        ar=q['art']; al=ar[3]; pm=[ar[2],ar[1],ar[0]]
        cv2.imwrite(f"{out}/{q['name']}.png",(np.stack(pm+[al],-1)*255+.5).clip(0,255).astype(np.uint8),[cv2.IMWRITE_PNG_COMPRESSION,9])
        cv2.imwrite(f"{out}/{q['name']}-relief.png",cv2.resize((np.stack([b,g,dep(q)],-1)*255+.5).clip(0,255).astype(np.uint8),None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA),[cv2.IMWRITE_PNG_COMPRESSION,9])
        print(q['name'],al.shape[::-1],'the middle of the view at',[round(float(t),1) for t in q['at']],'px per mm',PX)
    return S,J
if __name__=='__main__': main()
