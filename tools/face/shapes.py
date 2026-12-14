import numpy as np, math
# 2D shape builders (anchor-local metres). Mirrors the GDScript in godot/scripts/face.gd.
def ellipse(cx,cy,rx,ry,n=20,rings=4):
    t=[]
    def pt(k,i): 
        a=2*math.pi*i/n; f=k/rings
        return (cx+rx*f*math.cos(a),cy+ry*f*math.sin(a))
    for k in range(rings):
        for i in range(n):
            if k==0: t.append([(cx,cy),pt(1,i),pt(1,i+1)])
            else:
                t.append([pt(k,i),pt(k+1,i),pt(k+1,i+1)]); t.append([pt(k,i),pt(k+1,i+1),pt(k,i+1)])
    return t
def stroke(pts,hw):
    t=[]
    L=[];R=[]
    for i,p in enumerate(pts):
        a=pts[max(i-1,0)]; b=pts[min(i+1,len(pts)-1)]
        dx,dy=b[0]-a[0],b[1]-a[1]; l=math.hypot(dx,dy) or 1.0
        nx,ny=-dy/l,dx/l
        L.append((p[0]+nx*hw,p[1]+ny*hw)); R.append((p[0]-nx*hw,p[1]-ny*hw))
    for i in range(len(pts)-1):
        t.append([L[i],R[i],L[i+1]]); t.append([R[i],R[i+1],L[i+1]])
    return t
def curve(cx,cy,w,a,n=13):
    # a>0 smile (ends up), a<0 frown
    return [(cx+(-w/2+w*i/(n-1)), cy+a*(((2*i/(n-1)-1)**2)-0.5)) for i in range(n)]
def line(x0,y0,x1,y1): return [(x0,y0),(x1,y1)]
