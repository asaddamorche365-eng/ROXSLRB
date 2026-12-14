import math
from shapes import *
RIG={
 'boy':dict(face=['mesh_6','mesh_5'],head_y=1.166,eye=(0.115,1.30),erx=0.068,ery=0.066,lid=(0.996,0.996,0.996),ink=(0.13,0.12,0.16),inner=(0.62,0.13,0.2),
            mouth=(0.0,1.178),mw=0.07,patch=(0.05,0.026),hw=0.0065,zr=0.004),
 'furry':dict(face=['mesh_0'],head_y=1.33,eye=(0.048,1.486),erx=0.036,ery=0.033,lid=(0.926,0.776,0.835),ink=(0.22,0.1,0.16),inner=(0.62,0.15,0.25),
            mouth=(0.0,1.422),mw=0.05,patch=(0.035,0.018),hw=0.0042,zr=0.005),
 'girl':dict(face=['mesh_5','mesh_1','mesh_2'],head_y=1.33,eye=(0.065,1.505),erx=0.026,ery=0.034,lid=(0.843,0.56,0.41),ink=(0.02,0.012,0.014),inner=(0.3,0.05,0.08),
            mouth=(0.0,1.4125),mw=0.07,patch=(0.05,0.016),hw=0.0035,zr=0.011),
}
def eye_parts(r):
    rx,ry=r['erx'],r['ery']; hw=r['hw']
    P={}
    # lid hangs from the top edge: origin (0,ry) -> ellipse centred (0,-ry) (anchor-local with y up from eye centre; node origin at top)
    P['lid']=ellipse(0,0,rx*1.1,ry*1.12,24)           # centred on eye; blink scales about top in-engine
    P['closed']=stroke(curve(0,-0.2*ry,rx*1.7,0.55*ry),hw)
    P['happy']=stroke(curve(0,0.1*ry,rx*1.7,-0.9*ry),hw*1.2)
    P['cross']=stroke(line(-rx*0.7,-ry*0.7,rx*0.7,ry*0.7),hw)+stroke(line(-rx*0.7,ry*0.7,rx*0.7,-ry*0.7),hw)
    P['lidline']=stroke(line(-rx*0.95,0,rx*0.95,0),hw)
    P['brow_angry']=stroke(line(-rx*1.0,ry*1.45,rx*1.1,ry*1.95),hw*1.3)
    P['brow_sad']=stroke(line(-rx*1.0,ry*1.95,rx*1.1,ry*1.45),hw*1.3)
    P['brow_up']=stroke(curve(0,ry*2.0,rx*1.6,-0.4*ry),hw*1.3)
    return P
def mouth_parts(r):
    w=r['mw']; hw=r['hw']
    P={}
    P['patch']=ellipse(0,0,r['patch'][0],r['patch'][1],20)
    P['smile']=stroke(curve(0,0,w,0.35*w),hw)
    P['frown']=stroke(curve(0,-0.02*w,w*0.8,-0.3*w),hw)
    P['flat']=stroke(line(-w*0.4,0,w*0.4,0),hw)
    # grin: filled half ellipse below a straight lip line
    g=[]
    n=14
    for i in range(n):
        a0=math.pi*i/n; a1=math.pi*(i+1)/n
        g.append([(0,0),(w*0.5*math.cos(a0),-w*0.42*math.sin(a0)),(w*0.5*math.cos(a1),-w*0.42*math.sin(a1))])
    P['grin_fill']=g
    P['grin_line']=stroke(line(-w*0.5,0,w*0.5,0),hw)
    P['o']=ellipse(0,0,w*0.17,w*0.24,16)
    P['pucker']=ellipse(0,0,w*0.12,w*0.14,14)
    return P
# mood -> (eyes, brows, mouth)
MOODS={
 'neutral':('open',None,None),
 'happy':('happy',None,'grin'),
 'smile':('open',None,'smile'),
 'calm':('closed',None,'smile'),
 'shy':('half',None,'smile'),
 'angry':('open','angry','frown'),
 'sad':('open','sad','frown'),
 'surprise':('open','up','o'),
 'kiss':('happy',None,'pucker'),
 'dizzy':('cross',None,'o'),
}
