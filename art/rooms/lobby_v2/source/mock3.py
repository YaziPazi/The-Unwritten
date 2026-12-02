from PIL import Image
import numpy as np
from scipy import ndimage as ndi
R='/home/claude/handoff/TheUnwritten/art/characters/'
bg=np.array(Image.open('lobby_native.png').convert('RGB')).astype(float); H,W=bg.shape[:2]
L=bg@[0.3,0.59,0.11]
lmap=ndi.gaussian_filter(np.where(L>120,L,0),9)+ndi.gaussian_filter(L,14)*0.6; lmap/=lmap.max()
ink=np.array(Image.open(R+'inky/inky_udlr_sheet.png').convert('RGBA').crop((0,128,24,160))).astype(float)
def feet(a):
    al=a[...,3]>0; ys=np.where(al.any(1))[0]; xs=np.where(al.any(0))[0]; return ys.max(),(xs.min()+xs.max())//2
def lit(a,ox,oy):
    a=a.copy(); al=a[...,3]>0; ys,xs=np.where(al)
    f=np.clip(0.64+0.7*lmap[np.clip(ys+oy,0,H-1),np.clip(xs+ox,0,W-1)],0.62,1.05)
    a[ys,xs,:3]*=np.array([1.0,0.88,0.76])*f[:,None]
    # warm rim on both side edges of the upper body so Inky reads on the dark floor
    h=al.shape[0]; top=ys.min(); fy=ys.max()
    for side in (-1,1):
        e=al&~np.roll(al,-side,1); e&=(np.arange(h)[:,None]<top+(fy-top)*0.6)
        a[e,:3]=a[e,:3]*0.5+np.array([255,196,120.])*0.5
    t=al&~np.roll(al,1,0); a[t,:3]=a[t,:3]*0.5+np.array([255,196,120.])*0.5
    return np.clip(a,0,255)
def put(img,a,fx,fy):
    fyi,fxi=feet(a); ox,oy=fx-fxi,fy-fyi
    for dy,hw in ((0,6),(1,4)):
        for x in range(fx-hw,fx+hw+1): img[fy+dy,x]=img[fy+dy,x]*0.3+np.array([12,6,8])*0.7
    b=lit(a,ox,oy); al=b[...,3:]/255; h,w=al.shape[:2]
    img[oy:oy+h,ox:ox+w]=img[oy:oy+h,ox:ox+w]*(1-al)+b[...,:3]*al
def save(img,name,cx,cy):
    im=Image.fromarray(np.clip(img,0,255).astype(np.uint8))
    x0=max(0,min(W-214,cx-107)); y0=max(0,min(H-160,cy-80))
    im.crop((x0,y0,x0+214,y0+160)).resize((214*6,160*6),Image.NEAREST).save(name)
A=bg.copy(); put(A,ink,126,172); save(A,'lobby3_inky_armchair_6x.png',150,140)
B=bg.copy(); put(B,ink,168,184); B[178:208,131:209]=bg[178:208,131:209]; save(B,'lobby3_inky_sofa_6x.png',160,150)
Image.fromarray(bg.astype(np.uint8)).resize((W*4,H*4),Image.NEAREST).save('lobby3_full_4x.png')
