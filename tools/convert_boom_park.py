#!/usr/bin/env python3
# convert_boom_park.py <original.glb> <out.glb> : merge meshes by material, full-resolution textures, cut out decal backgrounds
import json,struct,io,numpy as np
from PIL import Image
import sys
p,OUT=sys.argv[1],sys.argv[2]
# decal textures (graffiti, arrows, grass cards) have a black background instead of alpha
DECALS={'GraffitiSkatepark31_'+k for k in '27 28 20 22 37 18 16 40 38 50 33 63 32 62 19'.split()}
b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bin_=b[28+n:]
CT={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); c=NC[a['type']]
    off=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride') or dt.itemsize*c
    raw=np.frombuffer(bin_,np.uint8,(a['count']-1)*st+dt.itemsize*c,off)
    idx=(np.arange(a['count'])[:,None]*st+np.arange(dt.itemsize*c)[None,:])
    return raw[idx].tobytes() and np.frombuffer(raw[idx].tobytes(),dt).reshape(a['count'],c).astype(float if dt.kind=='f' else int)
def M(nd):
    if 'matrix' in nd: return np.array(nd['matrix'],float).reshape(4,4).T
    T=np.eye(4)
    if 'rotation' in nd:
        x,y,z,w=nd['rotation']; T[:3,:3]=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
    T[:3,:3]=T[:3,:3]*nd.get('scale',[1,1,1]); T[:3,3]=nd.get('translation',[0,0,0]); return T
groups={}
def walk(i,P):
    nd=j['nodes'][i]; W=P@M(nd)
    if 'mesh' in nd:
        for pr in j['meshes'][nd['mesh']]['primitives']:
            A=pr['attributes']; v=acc(A['POSITION'])@W[:3,:3].T+W[:3,3]
            nr=acc(A['NORMAL'])@np.linalg.inv(W[:3,:3]); nr/=np.maximum(np.linalg.norm(nr,axis=1),1e-9)[:,None]
            f=acc(pr['indices']).ravel() if 'indices' in pr else np.arange(len(v))
            if np.linalg.det(W[:3,:3])<0: f=f.reshape(-1,3)[:,::-1].ravel()
            mi=pr.get('material',0); mt=j['materials'][mi]; t=mt.get('pbrMetallicRoughness',{}).get('baseColorTexture',{})
            uv=acc(A[f"TEXCOORD_{t.get('texCoord',0)}"]) if f"TEXCOORD_{t.get('texCoord',0)}" in A else np.zeros((len(v),2))
            groups.setdefault(mi,[]).append((v,nr,uv,f))
    for c in nd.get('children',[]): walk(c,W)
for r in j['scenes'][j.get('scene',0)]['nodes']: walk(r,np.eye(4))
out=bytearray(); J=dict(asset={'version':'2.0','extras':j['asset']['extras']},scene=0,scenes=[{'nodes':[]}],nodes=[],meshes=[],materials=[],textures=[],images=[],samplers=[{}],accessors=[],bufferViews=[])
def view(d):
    while len(out)%4: out.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(out),'byteLength':len(d)}); out.extend(d); return len(J['bufferViews'])-1
def add(a,ct,typ,mm=False):
    d=dict(bufferView=view(a.astype(CT[ct]).tobytes()),componentType=ct,count=len(a),type=typ)
    if mm: d['min']=a.astype('<f4').min(0).tolist(); d['max']=a.astype('<f4').max(0).tolist()
    J['accessors'].append(d); return len(J['accessors'])-1
texmap={}
for mi,L in groups.items():
    mt=j['materials'][mi]; pbr=mt.get('pbrMetallicRoughness',{})
    nm={'pbrMetallicRoughness':{'baseColorFactor':pbr.get('baseColorFactor',[1,1,1,1]),'metallicFactor':0,'roughnessFactor':.9},'doubleSided':True,'name':mt.get('name','m')}
    if 'alphaMode' in mt: nm['alphaMode']=mt['alphaMode']
    if mt.get('name') in DECALS: nm['alphaMode']='MASK'; nm['alphaCutoff']=.5
    if 'baseColorTexture' in pbr:
        tx=j['textures'][pbr['baseColorTexture']['index']]; si=tx['source']
        key=(si,mt.get('name') in DECALS)
        if key not in texmap:
            v=j['bufferViews'][j['images'][si]['bufferView']]; o=v.get('byteOffset',0); im=Image.open(io.BytesIO(bin_[o:o+v['byteLength']])); im.load()
            q=io.BytesIO()
            if key[1]:
                a=np.array(im.convert('RGBA')); l=a[...,:3].max(2).astype(float); a[...,3]=np.clip((l-16)*10.6,0,255).astype(np.uint8); im=Image.fromarray(a)
            if im.convert('RGBA').getextrema()[3][0]<250: im.convert('RGBA').save(q,'PNG',optimize=True); mime='image/png'
            else: im.convert('RGB').save(q,'JPEG',quality=85); mime='image/jpeg'
            J['images'].append({'bufferView':view(q.getvalue()),'mimeType':mime}); J['textures'].append({'source':len(J['images'])-1,'sampler':0}); texmap[key]=len(J['textures'])-1
        nm['pbrMetallicRoughness']['baseColorTexture']={'index':texmap[key]}
    J['materials'].append(nm)
    off=np.cumsum([0]+[len(x[0]) for x in L])
    v=np.vstack([x[0] for x in L]); nr=np.vstack([x[1] for x in L]); uv=np.vstack([x[2] for x in L]); f=np.concatenate([x[3]+off[i] for i,x in enumerate(L)])
    J['meshes'].append({'primitives':[{'attributes':{'POSITION':add(v,5126,'VEC3',True),'NORMAL':add(nr,5126,'VEC3'),'TEXCOORD_0':add(uv,5126,'VEC2')},'indices':add(f[:,None],5125,'SCALAR'),'material':len(J['materials'])-1}]})
    J['nodes'].append({'mesh':len(J['meshes'])-1}); J['scenes'][0]['nodes'].append(len(J['nodes'])-1)
while len(out)%4: out.append(0)
J['buffers']=[{'byteLength':len(out)}]; js=json.dumps(J).encode(); js+=b' '*(-len(js)%4)
open(OUT,'wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(out))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(out),0x004E4942)+bytes(out))
print(len(J['meshes']),len(J['images']))
