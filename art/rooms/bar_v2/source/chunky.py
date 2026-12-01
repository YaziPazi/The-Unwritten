import sys; sys.path.insert(0,'/home/claude/art/rooms/bar'); sys.path.insert(0,'.')
from paintings import PAINTINGS
from paintings2 import NEW
PAINTINGS=dict(PAINTINGS,**NEW)
from PIL import Image, ImageDraw
import numpy as np
K=int(sys.argv[1])          # pixel size: 2 or 3
src=Image.open('bar_final_bg.png').convert('RGB'); W,H=src.size
w,h=round(W/K),round(H/K)
small=src.resize((w,h),Image.BOX)
P=small.quantize(colors=96,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:96*3]).reshape(-1,3).astype(np.uint8)
for _ in range(2):
    p=np.pad(idx,1,mode='edge')
    nb=np.stack([p[1+dy:h+1+dy,1+dx:w+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
    same=(nb==idx).sum(0); out=idx.copy()
    for y,x in zip(*np.where(same==0)):
        v,c=np.unique(nb[:,y,x],return_counts=True)
        if c.max()>=5: out[y,x]=v[c.argmax()]
    idx=out
img=Image.fromarray(pal[idx])
# re-render the paintings natively at this size (they read best small)
F=[('lady',(505,73,540,118),True),('night_ship',(563,72,615,118),False),('willow',(642,73,693,115),False),
   ('ruined_tower',(721,77,765,121),False),('lighthouse_beam',(497,143,547,187),False),('kettle',(573,145,620,187),False),
   ('stag',(643,137,698,187),False),('cat',(723,152,759,190),False),('wine_grapes',(513,208,543,237),False),
   ('pear',(583,208,615,237),False),('dusk_ruins',(658,208,712,238),False)]
for name,(x0,y0,x1,y1),oval in F:
    X0,Y0=round(x0/K),round(y0/K); X1,Y1=round((x1+1)/K)-1,round((y1+1)/K)-1
    pw,ph=X1-X0+1,Y1-Y0+1
    a=np.array(PAINTINGS[name](pw,ph).convert('RGB')).astype(float)
    L=a@[0.3,0.59,0.11]; a=a*0.65+L[...,None]*0.35; a*=[1.0,0.9,0.72]; a*=(0.72 if name not in NEW else 0.95)
    m=np.ones((ph,pw),bool)
    if oval:
        yy,xx=np.mgrid[0:ph,0:pw]; m=((xx+0.5-pw/2)/(pw/2))**2+((yy+0.5-ph/2)/(ph/2))**2<=1
    a[0,:]*=0.5; a[:,0]*=0.5
    ia=np.array(img); sub=ia[Y0:Y1+1,X0:X1+1]; sub[m]=np.clip(a,0,255).astype(np.uint8)[m]; ia[Y0:Y1+1,X0:X1+1]=sub; img=Image.fromarray(ia)
# moon: crack-preserving downscale of the canonical moon, centred where the big one was
exec(open('moon.py').read().split('res=[]')[0])
f=0.4/K*1.0
o=down(f*1.0,'prio'); mrgba=np.array(pal_m:=[(0,0,0,0),(63,63,134,255),(111,116,200,255),(169,184,242,255),(228,235,255,255),(228,235,255,255)],np.uint8)[o]
ia=np.array(img)
cxm,cym=(5+29+27.5)/K,(65+42+27)/K
my,mx=round(cym-o.shape[0]/2),round(cxm-o.shape[1]/2)
for yy in range(o.shape[0]):
    for xx in range(o.shape[1]):
        if mrgba[yy,xx,3]: ia[my+yy,mx+xx]=mrgba[yy,xx,:3]
img=Image.fromarray(ia)
img.save(f'bar_bg_px{K}.png')
img.resize((w*K,h*K),Image.NEAREST).save(f'bar_bg_px{K}_full.png')
print(K,img.size,len(img.getcolors(1<<16)),o.shape)
