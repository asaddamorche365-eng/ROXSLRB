import numpy as np, math, sys
from PIL import Image
from lib import *
from rig import *
import json,base64
GRID=json.load(open('face_depth.json'))
for _k,_g in GRID.items():
    _g['arr']=np.frombuffer(base64.b64decode(_g['z']),dtype='<i2').reshape(_g['h'],_g['w']).astype(float)/10000.0
def rast(P3,tris,box,S,img,zb,colfun):
    x0,x1,y0,y1=box
    sx=(S-1)/(x0-x1); sy=(S-1)/(y0-y1)
    for t in tris:
        a,b,c=P3[t] if not isinstance(t,np.ndarray) or t.shape==(3,) else t
        pass
def raster_tris(V,tris,box,S,img,zb,color=None,uv=None,tex=None,fac=(1,1,1),bias=0.0):
    x0,x1,y0,y1=box
    X=(V[:,0]-x1)/(x0-x1)*(S-1); Y=(y1-V[:,1])/(y1-y0)*(S-1); Z=V[:,2]
    for ti,t in enumerate(tris):
        i,j,k=t
        if max(Z[i],Z[j],Z[k])<-0.05: continue
        mnx=int(max(0,min(X[i],X[j],X[k]))); mxx=int(min(S-1,max(X[i],X[j],X[k])+1))
        mny=int(max(0,min(Y[i],Y[j],Y[k]))); mxy=int(min(S-1,max(Y[i],Y[j],Y[k])+1))
        if mxx<mnx or mxy<mny: continue
        d=(Y[j]-Y[k])*(X[i]-X[k])+(X[k]-X[j])*(Y[i]-Y[k])
        if abs(d)<1e-12: continue
        yy,xx=np.mgrid[mny:mxy+1,mnx:mxx+1]
        l1=((Y[j]-Y[k])*(xx-X[k])+(X[k]-X[j])*(yy-Y[k]))/d
        l2=((Y[k]-Y[i])*(xx-X[k])+(X[i]-X[k])*(yy-Y[k]))/d
        l3=1-l1-l2
        ok=(l1>=-0.001)&(l2>=-0.001)&(l3>=-0.001)
        z=l1*Z[i]+l2*Z[j]+l3*Z[k]+bias
        sub=zb[mny:mxy+1,mnx:mxx+1]; ok&=z>sub
        if not ok.any(): continue
        if color is not None:
            col=np.broadcast_to(np.array(color)*255,(*xx.shape,3))
        elif tex is not None:
            w,h=tex.shape[1],tex.shape[0]
            u=l1*uv[i,0]+l2*uv[j,0]+l3*uv[k,0]; v=l1*uv[i,1]+l2*uv[j,1]+l3*uv[k,1]
            col=tex[np.clip((v*h).astype(int),0,h-1),np.clip((u*w).astype(int),0,w-1)][...,:3]*np.array(fac)
        else:
            col=np.full((*xx.shape,3),128)
        sub[ok]=z[ok]; img[mny:mxy+1,mnx:mxx+1][ok]=col[ok].astype(np.uint8)
def base(n,box,S):
    img=np.full((S,S,3),95,np.uint8); zb=np.full((S,S),-9.)
    facez=np.full((S,S),-9.); dummy=np.zeros((S,S,3),np.uint8)
    for p in prims(n):
        P=p['P']
        if (p['dom']==3).sum()<len(P)*0.5 and n!='furry': continue
        tex=np.array(p['tex']) if p['tex'] is not None else None
        tris=p['idx'].reshape(-1,3)
        raster_tris(P,tris,box,S,img,zb,uv=p['UV'],tex=tex,fac=tuple(p['fac'][:3]) if p['fac'] else (1,1,1),color=None if tex is not None else tuple(p['fac'][:3]) if p['fac'] else (.5,.5,.5))
        if f"mesh_{p['mesh']}" in RIG[n]['face']:
            raster_tris(P,tris,box,S,dummy,facez,color=(0,0,0))
    return img,zb,facez
def overlay(img,zb,facez,box,S,r,mood,lid_close=0.0,off=0.006):
    x0,x1,y0,y1=box
    G=GRID[r['_id']]
    arr=G['arr']
    def zat(x,y):
        fx=(x-G['x0'])/G['step']-0.5; fy=(y-G['y0'])/G['step']-0.5
        fx=min(max(fx,0.0),G['w']-1.001); fy=min(max(fy,0.0),G['h']-1.001)
        i=int(fy); j=int(fx); ty=fy-i; tx=fx-j
        a=arr[i,j]*(1-tx)+arr[i,j+1]*tx; b=arr[i+1,j]*(1-tx)+arr[i+1,j+1]*tx
        return float(a*(1-ty)+b*ty)
    def draw(tris2d,ax,ay,sign,col,layer,ytrans=None):
        V=[];T=[]
        for t in tris2d:
            base_i=len(V)
            for (px,py) in t:
                y=ay+py
                if ytrans: y=ytrans(y)
                x=ax+sign*px
                V.append((x,y,zat(x,y)+off+layer*0.004))
            T.append((base_i,base_i+1,base_i+2))
        if not V: return
        raster_tris(np.array(V),T,box,S,img,zb,color=col,bias=0.0)
    E=eye_parts(r); M=mouth_parts(r)
    eyes,brows,mouth=MOODS[mood]
    ex,ey=r['eye']; ry=r['ery']
    for sign in (1,-1):
        ax=ex*sign; ay=ey
        top=ay+ry*1.12
        close={'open':lid_close,'half':0.55,'happy':1,'closed':1,'cross':1}[eyes]
        if close>0.02:
            yt=lambda y,top=top,c=close: top-(top-y)*c
            draw(E['lid'],ax,ay,sign,r['lid'],0,ytrans=yt)
            if eyes=='closed' or (eyes=='open' and close>0.85): draw(E['closed'],ax,ay,sign,r['ink'],1)
            elif eyes=='happy': draw(E['happy'],ax,ay,sign,r['ink'],1)
            elif eyes=='cross': draw(E['cross'],ax,ay,sign,r['ink'],1)
        if eyes=='half':
            draw(E['lidline'],ax,top-(2*ry*1.12)*0.55,sign,r['ink'],1)
        if brows: draw(E['brow_'+brows],ax,ay,sign,r['ink'],1)
    mx,my=r['mouth']
    if mouth:
        draw(M['patch'],mx,my,1,r['lid'],0)
        if mouth=='grin':
            draw(M['grin_fill'],mx,my+0.012,1,r['inner'],1); draw(M['grin_line'],mx,my+0.012,1,r['ink'],2)
        elif mouth in('o','pucker'): draw(M[mouth],mx,my,1,r['inner'],1)
        else: draw(M[mouth],mx,my,1,r['ink'],1)
BOX={'boy':(-0.2,0.2,1.1,1.5),'furry':(-0.14,0.14,1.37,1.61),'girl':(-0.15,0.15,1.33,1.62)}
if __name__=='__main__':
    names=sys.argv[1:] or ['boy','girl','furry']
    S=520
    for n in names:
        box=BOX[n]; img,zb,fz=base(n,box,S)
        moods=['neutral','happy','smile','calm','shy','angry','sad','surprise','kiss','dizzy']
        tiles=[]
        for m in moods:
            i2=img.copy(); z2=zb.copy()
            overlay(i2,z2,fz,box,S,dict(RIG[n],_id=n),m,lid_close=0.0)
            tiles.append(Image.fromarray(i2).resize((340,340)))
        sheet=Image.new('RGB',(340*5,340*2))
        for k,t in enumerate(tiles): sheet.paste(t,((k%5)*340,(k//5)*340))
        sheet.save(f'prev_{n}.png'); print(n,'saved')
