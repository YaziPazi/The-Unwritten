import sys; sys.path.insert(0,'/home/claude/art/rooms/bar')
from paintings import PAINTINGS
from paintings2 import NEW
PAINTINGS=dict(PAINTINGS,**NEW)
from PIL import Image, ImageDraw
import numpy as np
base=Image.open('bar_v1.png').convert('RGB')
# small fix: leftover shard triangle in window
a=np.array(base).astype(int)
pass
base=Image.fromarray(a.astype(np.uint8))
F=[('lady',(505,73,540,118),True),('night_ship',(563,72,615,118),False),('willow',(642,73,693,115),False),
   ('ruined_tower',(721,77,765,121),False),('lighthouse_beam',(497,143,547,187),False),('kettle',(573,145,620,187),False),
   ('stag',(643,137,698,187),False),('cat',(723,152,759,190),False),('open_book',(513,208,543,237),False),
   ('pear',(583,208,615,237),False),('dusk_ruins',(658,208,712,238),False)]
for name,(x0,y0,x1,y1),oval in F:
    w,h=x1-x0+1,y1-y0+1
    p=PAINTINGS[name](w,h).convert('RGB')
    a=np.array(p).astype(float)
    rng=np.random.default_rng(len(name)*7+w)
    # painterly jitter: copy a neighbouring pixel into ~18% of pixels (broken brush edges)
    ys,xs=np.where(rng.random((h,w))<0.18)
    for y,x in zip(ys,xs):
        dy,dx=rng.integers(-1,2,2); yy,xx=min(max(y+dy,0),h-1),min(max(x+dx,0),w-1); a[y,x]=a[yy,xx]
    # varnish: slight desaturation + warm tint + vignette, like old oil under amber light
    L=a@[0.3,0.59,0.11]; a=a*0.65+L[...,None]*0.35; a*=[1.0,0.9,0.72]; a*=(0.72 if name not in NEW else 0.95)
    yy,xx=np.mgrid[0:h,0:w]; v=1-0.35*(((xx-w/2)/(w/2))**2+((yy-h/2)/(h/2))**2)/2
    v=np.where(v>0.93,1.0,np.where(v>0.86,0.88,0.77)); a*=v[...,None]
    p=Image.fromarray(np.clip(a,0,255).astype(np.uint8))
    m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m)
    (d.ellipse if oval else d.rectangle)((0,0,w-1,h-1),fill=255)
    q=np.array(p).astype(float); mm=np.array(m)>0
    sh=np.zeros_like(mm)
    sh[0,:]=True; sh[:,0]=True
    # for oval: shadow on the upper-left rim of the ellipse
    if oval:
        er=np.roll(mm,1,0)&np.roll(mm,1,1); sh=mm&~er
    q[sh&mm]*=0.45
    if y0>200:   # lower row: warm candle glow at the bottom edge
        q[-2:,:]=np.clip(q[-2:,:]*[1.25,1.1,0.9]+[18,8,0],0,255); q[-3,::2]=np.clip(q[-3,::2]*[1.15,1.05,0.95]+[10,4,0],0,255)
    base.paste(Image.fromarray(q.astype(np.uint8)),(x0,y0),m)
    # inner shadow: top and left edge 1px darker (frame casts shadow, light from upper left... shadow falls lower-right inside? keep top edge)
base.save('bar_v2.png')
base.crop((480,50,790,260)).resize((930,630),Image.NEAREST).save('z_paint.png')
