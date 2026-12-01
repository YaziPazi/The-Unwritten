from PIL import Image
import numpy as np, json
from scipy import ndimage as ndi
R='/home/claude/handoff/TheUnwritten/art/characters/'
bg=np.array(Image.open('bar_bg_native.png').convert('RGB')).astype(float); H,W=bg.shape[:2]
COUNTER_Y=107; FLOOR=147
# light map from the room itself: bright, warm emitters blurred
L=bg@[0.3,0.59,0.11]
emit=np.where(L>120,L,0)
lmap=ndi.gaussian_filter(emit,9)+ndi.gaussian_filter(L,14)*0.6
lmap=lmap/lmap.max()
LIGHTS=[(52,35),(109,35),(156,35),(268,35),(124,62),(156,62),(49,72),(200,72),(240,72)]
WARM=np.array([1.0,0.88,0.76]); RIM=np.array([255,196,120.])
def load(p): return np.array(Image.open(p).convert('RGBA')).astype(float)
def feet(a):
    al=a[...,3]>0; ys=np.where(al.any(1))[0]; xs=np.where(al.any(0))[0]; return ys.max(),(xs.min()+xs.max())//2
def light_char(a,ox,oy,occl_y=None,rim_on=True,dim=1.0):
    a=a.copy(); al=a[...,3]>0; h,w=al.shape
    ys,xs=np.where(al)
    # shading from the room light at each pixel
    gy=np.clip(ys+oy,0,H-1); gx=np.clip(xs+ox,0,W-1)
    f=np.clip(0.64+0.7*lmap[gy,gx],0.62,1.05)
    a[ys,xs,:3]*=WARM*f[:,None]*dim
    # feet sit in the floor's shadow
    fy,_=feet(a)
    low=al&(np.arange(h)[:,None]>fy-4); a[low,:3]*=0.85
    # counter occlusion (bartender)
    if occl_y is not None:
        for d,k in ((1,0.5),(2,0.5),(3,0.8)):
            r=occl_y-oy-d
            if 0<=r<h: a[r][al[r],:3]*=k
    # warm rim on the edge facing the nearest light (top edge always)
    cx,cy=ox+w/2,oy+h/2
    lx,ly=min(LIGHTS,key=lambda p:(p[0]-cx)**2+(p[1]-cy)**2)
    side=-1 if lx<cx else 1
    if not rim_on: return np.clip(a,0,255)
    sidee=al&~np.roll(al,-side,1)
    top_y=np.where(al.any(1))[0].min()
    rim=sidee&(np.arange(h)[:,None]<top_y+(fy-top_y)*0.5)
    a[rim,:3]=a[rim,:3]*0.55+RIM*0.45
    return np.clip(a,0,255)
def shadow(img,cx,fy,wc):
    for dy,hw in ((0,wc/2),(1,wc/2-2)):
        for x in range(int(cx-hw),int(cx+hw)+1):
            if 0<=x<W: img[fy+dy,x]=img[fy+dy,x]*0.3+np.array([12,6,8])*0.7
def paste(img,a,ox,oy):
    al=a[...,3]/255; h,w=al.shape
    sub=img[oy:oy+h,ox:ox+w]; sub[:]=sub*(1-al[...,None])+a[...,:3]*al[...,None]
bt=load(R+'bar_duo/frames/bartender_idle_south_00.png')
sh=load(R+'bar_duo/frames/apprentice_idle_00.png')
ink=load(R+'inky/hkm/inky_hkm_sheet.png')[0:32,96:120]
def scene(ink_x,sh_x,bt_x=100,bt_feet=120):
    img=bg.copy()
    fy,fx=feet(bt); ox,oy=bt_x-fx,bt_feet-fy
    paste(img,light_char(bt,ox,oy,occl_y=COUNTER_Y,rim_on=False),ox,oy)
    front=np.array(Image.open('bar_bg_native.png').convert('RGB')).astype(float)
    img[COUNTER_Y:144,45:]=front[COUNTER_Y:144,45:]
    # re-apply light pools are in bg already
    for a,x,wc,dm in ((sh,sh_x,22,0.83),(ink,ink_x,12,1.0)):
        fy,fx=feet(a); ox,oy=x-fx,FLOOR-fy
        shadow(img,x,FLOOR,wc)
        paste(img,light_char(a,ox,oy,dim=dm),ox,oy)
    return Image.fromarray(np.clip(img,0,255).astype(np.uint8))
im=scene(233,50)
im.resize((W*3,H*3),Image.NEAREST).save('bar3_full.png')
cam=im.crop((0,0,214,160)); cam.resize((214*6,160*6),Image.NEAREST).save('bar3_camera_6x.png')
cam.resize((642,480),Image.NEAREST).save('bar3_camera_1to1.png')
im.crop((150,0,284,160)).resize((134*6,960),Image.NEAREST).save('bar3_right_6x.png')
