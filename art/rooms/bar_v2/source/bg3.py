import sys; sys.path.insert(0,'/home/claude/art/rooms/bar'); sys.path.insert(0,'/home/claude/art/rooms/bar_grok2')
from paintings import PAINTINGS
from paintings2 import NEW
PAINTINGS=dict(PAINTINGS,**NEW)
from PIL import Image, ImageFilter
import numpy as np
from moon_small import moon
K=3
src=Image.open('/home/claude/art/rooms/bar_grok2/bar_final_bg.png').convert('RGB')
w,h=284,160
small=src.resize((w,h),Image.BOX).filter(ImageFilter.UnsharpMask(radius=1,percent=90,threshold=2))
P=small.quantize(colors=128,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:128*3]).reshape(-1,3).astype(np.uint8)
for _ in range(3):
    p=np.pad(idx,1,mode='edge')
    nb=np.stack([p[1+dy:h+1+dy,1+dx:w+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
    same=(nb==idx).sum(0); out=idx.copy()
    for y,x in zip(*np.where(same==0)):
        if 2<x<42 and 20<y<62: continue     # keep the stars in the window
        v,c=np.unique(nb[:,y,x],return_counts=True)
        if c.max()>=4: out[y,x]=v[c.argmax()]
    idx=out
ia=pal[idx].astype(float)
from stools import erase, draw, STOOLS
ia=erase(ia).astype(float)
# --- warm light pools under the two pendant lamps (floor and counter top), stepped, dithered edge
yy,xx=np.mgrid[0:h,0:w]
for lx in (124,):
    for (y0,y1,ry,rx,add) in [(107,111,3,14,(26,16,4)),(134,160,9,17,(34,20,6))]:
        cy=(y0+y1)/2 if y1-y0<8 else 140
        d=((xx-lx)/rx)**2+((yy-cy)/ry)**2
        band=(yy>=y0)&(yy<y1)
        core=band&(d<0.45); edge=band&(d>=0.45)&(d<1)&((xx+yy)%2==0)
        ia[core]+=add; ia[band&(d>=0.45)&(d<1)]+=np.array(add)*0.5
ia=np.clip(ia,0,255).astype(int)
from stools import rail
import books
ia=books.draw(ia)
ia=rail(ia)
for c in STOOLS: ia=draw(ia,c)
ia=np.clip(ia,0,255).astype(np.uint8)
# --- paintings rendered natively at this size
F=[('lady',(505,73,540,118),True),('night_ship',(563,72,615,118),False),('willow',(642,73,693,115),False),
   ('ruined_tower',(721,77,765,121),False),('lighthouse_beam',(497,143,547,187),False),('kettle',(573,145,620,187),False),
   ('stag',(643,137,698,187),False),('cat',(723,152,759,190),False),('wine_grapes',(513,208,543,237),False),
   ('pear',(583,208,615,237),False),('mountains',(658,208,712,238),False)]
for name,(x0,y0,x1,y1),oval in F:
    X0,Y0=round(x0/K),round(y0/K); X1,Y1=round((x1+1)/K)-1,round((y1+1)/K)-1
    pw,ph=X1-X0+1,Y1-Y0+1
    a=np.array(PAINTINGS[name](pw,ph).convert('RGB')).astype(float)
    L=a@[0.3,0.59,0.11]; a=a*0.7+L[...,None]*0.3; a*=[1.0,0.9,0.74]; a*=(0.55 if name=='mountains' else 0.70 if name not in NEW else 0.98)
    m=np.ones((ph,pw),bool)
    if oval:
        y_,x_=np.mgrid[0:ph,0:pw]; m=((x_+0.5-pw/2)/(pw/2))**2+((y_+0.5-ph/2)/(ph/2))**2<=1
    a[0,:]*=0.5; a[:,0]*=0.5
    sub=ia[Y0:Y1+1,X0:X1+1]; sub[m]=np.clip(a,0,255).astype(np.uint8)[m]; ia[Y0:Y1+1,X0:X1+1]=sub
# --- the moon, hand-built at this size
# clear the old (downscaled) moon and its glow with a smooth stepped sky gradient
ii=ia.astype(int)
top=np.array([40,46,76]); bot=np.array([70,80,110])
steps=[top+(bot-top)*k/4 for k in range(5)]
for y in range(24,66):
    t=(y-24)/42; c=steps[min(4,int(t*5))]
    for x in range(6,37):
        if (x-21)**2+(y-45)**2<=16**2 and ii[y,x,2]>ii[y,x,0]+6 and ii[y,x].sum()>90: ii[y,x]=c
ia=ii.astype(np.uint8)
mo=np.array(moon(18)); mx,my=11,35
for y in range(mo.shape[0]):
    for x in range(mo.shape[1]):
        if mo[y,x,3]: ia[my+y,mx+x]=mo[y,x,:3]
# remove the gramophone and the quill pens from the right end of the counter (user request)
ia=ia.copy()
for y in range(86,107):
    for x in range(205,258): ia[y,x]=ia[y,x-50]
    for x in range(258,264): ia[y,x]=ia[y,264]
for y in range(82,86):
    for x in range(243,264): ia[y,x]=ia[y,x-30]
for y in (106,107,108):
    for x in range(205,264):
        ia[y,x]=(ia[y,x-58].astype(float)*0.85).astype(np.uint8)
# complete the cat painting's frame (top and right sides were lost in the downscale)
for x in range(238,255): ia[49,x]=(71,37,21)
for x in range(239,254): ia[50,x]=(57,35,12)
for y in range(49,66): ia[y,253]=(71,37,21); ia[y,254]=(53,24,13)
ia[49,254]=(40,22,14); ia[65,254]=(40,22,14)
for x in range(241,253): ia[51,x]=(26,10,11)
# remove the pendant lamp (shade, chain, glow and bottom finial) under the third lantern (user request).
# Only lamp-coloured pixels are replaced, so no rectangular patch edge; the candle beside it is kept.
ii=ia.astype(int)
wall=[ii[17+k,150:162] for k in range(8)]
for y in range(44,81):
    for x in range(147,164):
        if 162<=x and 68<=y: continue                       # the candle and its dish
        L=0.3*ii[y,x,0]+0.59*ii[y,x,1]+0.11*ii[y,x,2]
        if L>24 or (ii[y,x,0]-ii[y,x,2]>18 and L>16):
            sx=min(max(x-150,0),11); sx=sx-4 if 4<=sx<=6 else sx
            ii[y,x]=wall[(y-44)%8][sx]
# small brass candle holder under the kept candle
for x in range(161,167): ii[76,x]=(126,88,42) if x<164 else (92,62,30)
for x in range(162,166): ii[77,x]=(64,42,22)
ii[78,163]=(40,26,16); ii[78,164]=(40,26,16)
ia=ii.astype(np.uint8)
img=Image.fromarray(ia); img.save('bar_bg_native.png')
img.resize((w*K,h*K),Image.NEAREST).save('bar_bg_3x.png')
print(len(img.getcolors(1<<16)))
img.resize((w*4,h*4),Image.NEAREST).save('bar_bg_4x_view.png')
