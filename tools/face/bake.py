import numpy as np, json, base64
from lib import *
from rig import *
REGION={'boy':(-0.22,0.22,1.12,1.47),'furry':(-0.11,0.11,1.37,1.58),'girl':(-0.12,0.12,1.36,1.60)}
STEP=0.003; PX=0.001
def depth_grid(n):
    x0,x1,y0,y1=REGION[n]
    W=int(round((x1-x0)/PX)); H=int(round((y1-y0)/PX))
    zb=np.full((H,W),-9.)
    for p in prims(n):
        if f"mesh_{p['mesh']}" not in RIG[n]['face']: continue
        V=p['P']; tris=p['idx'].reshape(-1,3)
        X=(V[:,0]-x0)/PX-0.5; Y=(V[:,1]-y0)/PX-0.5; Z=V[:,2]
        for i,j,k in tris:
            if max(Z[i],Z[j],Z[k])<0.0: continue
            mnx=int(max(0,np.floor(min(X[i],X[j],X[k])))); mxx=int(min(W-1,np.ceil(max(X[i],X[j],X[k]))))
            mny=int(max(0,np.floor(min(Y[i],Y[j],Y[k])))); mxy=int(min(H-1,np.ceil(max(Y[i],Y[j],Y[k]))))
            if mxx<mnx or mxy<mny: continue
            d=(Y[j]-Y[k])*(X[i]-X[k])+(X[k]-X[j])*(Y[i]-Y[k])
            if abs(d)<1e-12: continue
            yy,xx=np.mgrid[mny:mxy+1,mnx:mxx+1]
            l1=((Y[j]-Y[k])*(xx-X[k])+(X[k]-X[j])*(yy-Y[k]))/d
            l2=((Y[k]-Y[i])*(xx-X[k])+(X[i]-X[k])*(yy-Y[k]))/d
            l3=1-l1-l2
            ok=(l1>=-0.01)&(l2>=-0.01)&(l3>=-0.01)
            z=l1*Z[i]+l2*Z[j]+l3*Z[k]
            sub=zb[mny:mxy+1,mnx:mxx+1]; ok&=z>sub; sub[ok]=z[ok]
    # max-pool to STEP
    f=int(round(STEP/PX)); H3=H//f; W3=W//f
    g=zb[:H3*f,:W3*f].reshape(H3,f,W3,f).max(axis=(1,3))
    # window max by zr (square)
    r=max(1,int(round(RIG[n]['zr']/STEP)))
    def wmax(a,r):
        out=a.copy()
        for dy in range(-r,r+1):
            for dx in range(-r,r+1):
                sh=np.full_like(a,-9.)
                ys=slice(max(dy,0),a.shape[0]+min(dy,0)); yd=slice(max(-dy,0),a.shape[0]+min(-dy,0))
                xs=slice(max(dx,0),a.shape[1]+min(dx,0)); xd=slice(max(-dx,0),a.shape[1]+min(-dx,0))
                sh[yd,xd]=a[ys,xs]
                out=np.maximum(out,sh)
        return out
    g=wmax(g,r)
    # fill holes by dilation
    for _ in range(40):
        bad=g<-5
        if not bad.any(): break
        filled=wmax(g,1)
        g=np.where(bad,filled,g)
    g[g<-5]=0.1
    return g,W3,H3
out={}
for n in ['boy','girl','furry']:
    g,W,H=depth_grid(n)
    q=np.round(g*10000).astype('<i2')
    out[n]=dict(x0=REGION[n][0],y0=REGION[n][2],step=STEP,w=W,h=H,z=base64.b64encode(q.tobytes()).decode(),
      rig={k:(list(v) if isinstance(v,tuple) else v) for k,v in RIG[n].items()})
    print(n,W,H,'z range',g.min().round(3),g.max().round(3),'json kb',len(out[n]['z'])//1024)
json.dump(out,open('face_depth.json','w'),separators=(',',':'))
import os; print(os.path.getsize('face_depth.json')//1024,'KB')
