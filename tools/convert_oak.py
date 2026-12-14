import numpy as np,trimesh
V=np.load('oak_v.npy'); C=np.load('oak_c.npy').astype(float)
# ground: a sloped plane fitted to the lowest points; the trunk stands at x -3.25, z -5.4
low=np.zeros(len(V),bool)
q=np.floor(V[:,[0,2]]).astype(int); key=q[:,0]*1000+q[:,1]; o=np.lexsort((V[:,1],key)); first=np.r_[True,key[o][1:]!=key[o][:-1]]; mins=V[o][first]
mins=mins[mins[:,1]<-3.3]; A=np.c_[mins[:,0],mins[:,2],np.ones(len(mins))]
for it in range(3):
    co=np.linalg.lstsq(A,mins[:,1],rcond=None)[0]; good=np.abs(A@co-mins[:,1])<.3; A,mins=A[good],mins[good]
h=V[:,1]-(V[:,0]*co[0]+V[:,2]*co[1]+co[2])
tx,tz=-3.25,-5.4; r=np.hypot(V[:,0]-tx,V[:,2]-tz)
# pale, colourless points are sky noise from the scan
mx=C[:,:3].max(1); mn=C[:,:3].min(1); pale=(mx>165)&((mx-mn)<45)
keep=((h>.45)|((r<1.3)&(h>0)))&~pale; V,C=V[keep],C[keep]
base=tx*co[0]+tz*co[1]+co[2]
S=13.0/(V[:,1].max()-base); V=(V-[tx,base,tz])*S*[-1,1,-1]   # lean away from the courtyard
size=.22
while True:
    q=np.floor(V/size).astype(np.int64); _,inv,n=np.unique(q,axis=0,return_inverse=True,return_counts=True); inv=inv.ravel()
    good=n>=3
    if good.sum()<=42000: break
    size*=1.07
P=np.zeros((len(n),3)); K=np.zeros((len(n),3))
for a in range(3): P[:,a]=np.bincount(inv,V[:,a])/n; K[:,a]=np.bincount(inv,C[:,a])/n
P,K=P[good],K[good]; N=len(P); rng=np.random.default_rng(3)
a=rng.normal(size=(N,3)); a/=np.linalg.norm(a,axis=1)[:,None]; b=np.cross(a,rng.normal(size=(N,3))); b/=np.linalg.norm(b,axis=1)[:,None]
R=size*1.25; tri=np.stack([P+a*R,P+(-.5*a+.866*b)*R,P+(-.5*a-.866*b)*R],1).reshape(-1,3)
K=np.clip(K*1.05*rng.uniform(.85,1.12,(N,1)),0,255)
col=np.c_[np.repeat(K,3,0),np.full(3*N,255)].astype(np.uint8)
m=trimesh.Trimesh(tri,np.arange(3*N).reshape(-1,3),vertex_colors=col,process=False)
m.export('out/oak.glb'); print('splats',N,'size',round(size,3),'extent',m.bounds.round(1).tolist())
