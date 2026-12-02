import sys; sys.path.insert(0,'/home/claude/art/rooms/bar')
from paintings import PAINTINGS
from PIL import Image, ImageFilter
import numpy as np
src=Image.open('/home/claude/art/rooms/lobby640/lobby_base_720.png').convert('RGB')
S=0.458; w,h=round(720*S),round(480*S)     # 330x220 native, shown at 3x
small=src.resize((w,h),Image.BOX).filter(ImageFilter.UnsharpMask(radius=1,percent=80,threshold=2))
P=small.quantize(colors=128,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:128*3]).reshape(-1,3).astype(np.uint8)
for _ in range(3):
    p=np.pad(idx,1,mode='edge')
    nb=np.stack([p[1+dy:h+1+dy,1+dx:w+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
    same=(nb==idx).sum(0); out=idx.copy()
    for y,x in zip(*np.where(same==0)):
        v,c=np.unique(nb[:,y,x],return_counts=True)
        if c.max()>=4: out[y,x]=v[c.argmax()]
    idx=out
ia=pal[idx].astype(float)
# portrait frame on the right wall: original painting rendered at native size
x0,y0,x1,y1=round(659*S),round(91*S),round(690*S)-1,round(132*S)-1
pw,ph=x1-x0+1,y1-y0+1
a=np.array(PAINTINGS['willow'](pw,ph).convert('RGB')).astype(float)
L=a@[0.3,0.59,0.11]; a=(a*0.7+L[...,None]*0.3)*[1.0,0.9,0.74]*0.62
a[0,:]*=0.5; a[:,0]*=0.5
ia[y0:y1+1,x0:x1+1]=a
# --- luggage trolley: re-convert its area on its own so the left post, suitcases and base survive
from PIL import ImageEnhance
tx0,ty0,tx1,ty1=9,124,56,184
crop=src.crop((tx0/S,ty0/S,tx1/S,ty1/S)).resize((tx1-tx0,ty1-ty0),Image.BOX)
crop=ImageEnhance.Contrast(crop).enhance(1.35)
crop=ImageEnhance.Brightness(crop).enhance(1.15)
crop=crop.quantize(colors=20,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB')
ia[ty0:ty1,tx0:tx1]=np.array(crop)
# --- remove the desk chair: rebuild the desk front and the floor behind it
ia=np.clip(ia,0,255)
for y in range(108,123):
    for x in range(39,55): ia[y,x]=ia[y,x-12]
for y in range(123,127):
    for x in range(39,56): ia[y,x]=ia[y,x-17]
for y in range(127,132):
    for x in range(39,56): ia[y,x]=ia[y,x+16]
# line the desk edge and its floor shadow up into one straight row each (no 1 px steps)
for x in range(55,64): ia[112,x]=ia[112,x-20]
for x in range(49,56): ia[127,x]=ia[127,x-9]
ia=np.clip(ia,0,255).astype(np.uint8)
Image.fromarray(ia).save('lobby_native.png')
Image.fromarray(ia).resize((w*3,h*3),Image.NEAREST).save('lobby_3x.png')
print(w,h,(x0,y0,pw,ph))
