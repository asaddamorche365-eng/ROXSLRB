# source: "Fort island in the park" glb -> godot/assets/models/fort_island.glb (edit paths)
import trimesh,numpy as np
s=trimesh.load('/mnt/user-data/uploads/fort_island_in_the_park__1_.glb'); R=trimesh.transformations.rotation_matrix(np.pi/2,[0,1,0])
out=trimesh.Scene(); n=0; done={}
for nd in s.graph.nodes_geometry:
    T,g=s.graph[nd]; m=s.geometry[g].copy(); name=m.visual.material.name
    if name not in ('wall','GRASS','nord_grass'): continue
    m.apply_transform(R@T)
    c=m.triangles_center; keep=np.hypot(c[:,0],c[:,2])<(5.6 if name!='GRASS' else 9)
    # the stepping stones lay in the water in front of the stairs
    keep&=~((c[:,2]>4.6)&(c[:,1]<.5))
    if not keep.any(): continue
    m.update_faces(keep); m.remove_unreferenced_vertices()
    mat=m.visual.material
    if name not in done:
        for a in ('baseColorTexture','normalTexture','metallicRoughnessTexture','occlusionTexture','emissiveTexture'):
            t=getattr(mat,a,None)
            if t is not None: t=t.copy(); t.thumbnail((1024,1024)); setattr(mat,a,t)
        mat.normalTexture=None; mat.metallicRoughnessTexture=None; mat.occlusionTexture=None
        if name=='nord_grass': mat.alphaMode='MASK'; mat.alphaCutoff=.45
        done[name]=mat
    m.visual.material=done[name]; out.add_geometry(m,node_name=f'{name}_{n}',geom_name=f'{name}_{n}'); n+=1
out.export('fort_island.glb'); print(n,out.bounds.round(2).tolist())
