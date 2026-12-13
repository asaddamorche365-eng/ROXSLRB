import trimesh,numpy as np
s=trimesh.load('out/skate_park.glb'); tr=[]
for nd in s.graph.nodes_geometry:
    T,g=s.graph[nd]; m=s.geometry[g]; tr.append(trimesh.transform_points(m.vertices,T)[m.faces])
tr=np.vstack(tr)
def hits(x,z):
    a,b,c=tr[:,0],tr[:,1],tr[:,2]; d=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]); ok=np.abs(d)>1e-9; d=np.where(ok,d,1)
    u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/d; v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/d; w=1-u-v
    k=ok&(u>=0)&(v>=0)&(w>=0); return sorted(set(np.round(u[k]*a[k,1]+v[k]*b[k,1]+w[k]*c[k,1],0)),reverse=True)
for p in [(170,310),(150,260),(200,280),(130,330),(250,250),(170,180),(100,300),(300,300),(200,230)]: print(p,hits(*p))
