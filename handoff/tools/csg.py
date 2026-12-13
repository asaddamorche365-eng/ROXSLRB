import struct, math
def u32(d,p): return struct.unpack_from('<I',d,p)[0]
def decode(d):
    """Return list of hulls: (verts[list of (x,y,z)], tris[list of (a,b,c)], matrix or None)"""
    assert d[:6]==b'CSGPHS'
    ver=u32(d,6); p=11
    hulls=[]; cur=None; mats=[]
    n=len(d)
    ok_f=lambda v: math.isfinite(v) and abs(v)<1e6
    while p+8<=n:
        cnt=u32(d,p)
        nxt=u32(d,p+4) if p+8<=n else 0
        # vertex block
        if cnt>=9 and cnt%3==0 and nxt==4 and p+8+cnt*4<=n:
            fl=struct.unpack_from('<%df'%cnt,d,p+8)
            if all(ok_f(v) for v in fl):
                verts=[fl[i:i+3] for i in range(0,cnt,3)]
                cur={'v':verts,'t':None}; hulls.append(cur); p+=8+cnt*4; continue
        # index block
        if cur is not None and cur['t'] is None and cnt>=3 and cnt%3==0 and p+4+cnt*4<=n:
            idx=struct.unpack_from('<%dI'%cnt,d,p+4)
            if max(idx)<len(cur['v']):
                cur['t']=[idx[i:i+3] for i in range(0,cnt,3)]; p+=4+cnt*4; continue
        if cnt==16 and p+4+64<=n and cur is not None:
            cur['m']=struct.unpack_from('<16f',d,p+4); p+=4+64; continue
        p+=1
    return [h for h in hulls if h['t']]
if __name__=='__main__':
    import pickle
    ents=pickle.load(open('sstr_villa.pkl','rb'))
    for i in (11,22,3):
        hs=decode(ents[i]); print(i,len(ents[i]),'hulls',len(hs),[ (len(h['v']),len(h['t'])) for h in hs[:8]])
