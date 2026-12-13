import json,struct,numpy as np
def load(path):
    d=open(path,'rb').read()
    l=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+l]); b=d[20+l+8:]
    return j,b
def mat(n):
    if 'matrix' in n: return np.array(n['matrix']).reshape(4,4).T
    T=np.eye(4);S=np.eye(4);R=np.eye(4)
    if 'translation' in n: T[:3,3]=n['translation']
    if 'scale' in n: S[0,0],S[1,1],S[2,2]=n['scale']
    if 'rotation' in n:
        x,y,z,w=n['rotation']
        R[:3,:3]=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
    return T@R@S
def acc(j,b,i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]
    ct={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a['componentType']]
    nc={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    isz=np.dtype(ct).itemsize*nc; stride=bv.get('byteStride',isz)
    o=bv.get('byteOffset',0)+a.get('byteOffset',0)
    out=np.empty((a['count'],nc),dtype=ct)
    for k in range(a['count']):
        out[k]=np.frombuffer(b,dtype=ct,count=nc,offset=o+k*stride)
    return out if nc>1 else out[:,0]
def parts(path):
    j,b=load(path); res={}
    def walk(i,M):
        n=j['nodes'][i]; M=M@mat(n)
        if 'mesh' in n:
            for pi,p in enumerate(j['meshes'][n['mesh']]['primitives']):
                P=acc(j,b,p['attributes']['POSITION']).astype(float)
                W=(M@np.c_[P,np.ones(len(P))].T).T[:,:3]
                idx=acc(j,b,p['indices']).astype(int).reshape(-1,3)
                uv=acc(j,b,p['attributes']['TEXCOORD_0']).astype(float) if 'TEXCOORD_0' in p['attributes'] else None
                res[n['name']+('' if pi==0 else f'#{pi}')]=dict(W=W,idx=idx,mat=p.get('material'),uv=uv)
        for c in n.get('children',[]): walk(c,M)
    for r in j['scenes'][0]['nodes']: walk(r,np.eye(4))
    return res
