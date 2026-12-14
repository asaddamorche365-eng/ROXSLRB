import numpy as np
from lib import *
def zbuf(n,box,S=900,skip_non_head=True,only=None):
    x0,x1,y0,y1=box
    zb=np.full((S,S),-9.)
    for p in prims(n):
        if only is not None and p['mesh'] not in only: continue
        P=p['P']; idx=p['idx'].reshape(-1,3)
        if only is None and skip_non_head and (p['dom']==3).sum()<len(P)*0.5 and n!='furry': continue
        px=lambda v:((v[0]-x1)/(x0-x1)*(S-1), (y1-v[1])/(y1-y0)*(S-1))
        for t in idx:
            a,b,c=P[t]
            if max(a[2],b[2],c[2])< -0.05: continue
            A,B,C=px(a),px(b),px(c)
            mnx=int(max(0,min(A[0],B[0],C[0]))); mxx=int(min(S-1,max(A[0],B[0],C[0])+1))
            mny=int(max(0,min(A[1],B[1],C[1]))); mxy=int(min(S-1,max(A[1],B[1],C[1])+1))
            if mxx<mnx or mxy<mny: continue
            d=(B[1]-C[1])*(A[0]-C[0])+(C[0]-B[0])*(A[1]-C[1])
            if abs(d)<1e-9: continue
            yy,xx=np.mgrid[mny:mxy+1,mnx:mxx+1]
            l1=((B[1]-C[1])*(xx-C[0])+(C[0]-B[0])*(yy-C[1]))/d
            l2=((C[1]-A[1])*(xx-C[0])+(A[0]-C[0])*(yy-C[1]))/d
            l3=1-l1-l2
            ok=(l1>=-0.001)&(l2>=-0.001)&(l3>=-0.001)
            z=l1*a[2]+l2*b[2]+l3*c[2]
            sub=zb[mny:mxy+1,mnx:mxx+1]; ok&=z>sub; sub[ok]=z[ok]
    def at(x,y):
        i=int((y1-y)/(y1-y0)*(S-1)); j=int((x-x1)/(x0-x1)*(S-1)); return zb[i,j]
    return at
