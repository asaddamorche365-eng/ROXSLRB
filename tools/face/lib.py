import json,struct,numpy as np,io
from PIL import Image
base='/home/claude/roxslrb/godot/assets/models/'
def load(n):
    d=open(base+f'skin_{n}.glb','rb').read()
    l=struct.unpack('<I',d[12:16])[0]
    j=json.loads(d[20:20+l]); o=20+l; bl=struct.unpack('<I',d[o:o+4])[0]; b=d[o+8:o+8+bl]
    return j,b
def acc(j,b,i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]
    ct={5126:'f4',5123:'u2',5121:'u1',5125:'u4'}[a['componentType']]
    nc={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    off=bv.get('byteOffset',0)+a.get('byteOffset',0)
    return np.frombuffer(b,dtype=ct,count=a['count']*nc,offset=off).reshape(a['count'],nc)
def tex(j,b,mat):
    m=j['materials'][mat]['pbrMetallicRoughness']
    t=m.get('baseColorTexture')
    if not t: return None,m.get('baseColorFactor')
    im=j['images'][j['textures'][t['index']]['source']]
    bv=j['bufferViews'][im['bufferView']]
    return Image.open(io.BytesIO(b[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGBA'),m.get('baseColorFactor')
def prims(n):
    j,b=load(n); out=[]
    for mi,m in enumerate(j['meshes']):
        for p in m['primitives']:
            at=p['attributes']
            P=acc(j,b,at['POSITION']); J=acc(j,b,at['JOINTS_0']); W=acc(j,b,at['WEIGHTS_0'])
            dom=J[np.arange(len(J)),W.argmax(1)]
            UV=acc(j,b,at['TEXCOORD_0']) if 'TEXCOORD_0' in at else None
            N=acc(j,b,at['NORMAL']) if 'NORMAL' in at else None
            T,fac=tex(j,b,p['material'])
            out.append(dict(mesh=mi,mat=p['material'],P=P,dom=dom,UV=UV,N=N,tex=T,fac=fac,idx=acc(j,b,p['indices']) if 'indices' in p else None))
    return out
