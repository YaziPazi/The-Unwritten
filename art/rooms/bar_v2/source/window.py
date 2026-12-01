from PIL import Image
import numpy as np
from scipy import ndimage as ndi
im=np.array(Image.open('bar_853.png').convert('RGB')).astype(int)
x0,y0,x1,y1=5,65,125,200
reg=im[y0:y1,x0:x1]
r,g,b=reg[...,0],reg[...,1],reg[...,2]
blu=(b>r+12)&(b>=g)
glass=ndi.binary_fill_holes(ndi.binary_closing(blu,iterations=2))
# keep only the big component
lab,n=ndi.label(glass); s=ndi.sum(glass,lab,range(1,n+1)); glass=lab==(np.argmax(s)+1)
# don't touch spires: rows near bottom keep dark pixels
L=reg@[0.3,0.59,0.11]
# sky gradient sampled from the clean sky near bottom
H=y1-y0
top=np.array([38,44,74]); mid=np.array([62,72,104]); low=np.array([88,98,128])
sky=np.zeros_like(reg)
for yy in range(H):
    t=yy/(H-1)
    c=top*(1-t)*2+mid*t*2 if t<0.5 else mid*(1-t)*2+low*(t-0.5)*2
    if t<0.5: c=top+(mid-top)*(t/0.5)
    else: c=mid+(low-mid)*((t-0.5)/0.5)
    sky[yy,:]=c
# quantize gradient to 5 steps with 1px checker at band edges
steps=np.array([[38,44,74],[46,53,85],[54,62,95],[64,74,106],[78,88,118],[88,98,128]])
def nearest(c): return steps[np.argmin(((steps-c)**2).sum(1))]
q=np.zeros_like(sky)
bi=np.minimum((np.arange(H)/H*len(steps)).astype(int),len(steps)-1)
for yy in range(H):
    q[yy,:]=steps[bi[yy]]
    if yy>0 and bi[yy]!=bi[yy-1]:
        q[yy,::2]=steps[bi[yy-1]]
# blend region: bottom 22 rows keep original dark spires
keep=np.zeros_like(glass)
dark=(L<75)&(np.arange(H)[:,None]>H-21)
lab2,n2=ndi.label(dark); bottom=set(np.unique(lab2[-1]))-{0}
spire=np.isin(lab2,list(bottom))
new=reg.copy()
paint=glass&~spire
new[paint]=q[paint]
# soft wispy clouds (horizontal) in lower sky
rng=np.random.default_rng(3)
for (cy,cx,w) in [(H-30,20,40),(H-22,60,46),(H-48,70,30),(H-58,12,24)]:
    for dx in range(w):
        yy=cy+int(1.5*np.sin(dx/6)); xx=cx+dx
        if 0<=yy<H and 0<=xx<x1-x0 and paint[yy,xx]: new[yy,xx]=[96,106,136]
        if 0<=yy+1<H and 0<=xx<x1-x0 and paint[yy+1,xx] and dx%3: new[yy+1,xx]=[72,82,114]
# stars
for (sy,sx) in rng.integers([4,4],[H-50,x1-x0-4],size=(14,2)):
    if paint[sy,sx]: new[sy,sx]=[200,208,240]
# moon
moon=Image.open('moon_40_maj.png').convert('RGBA'); m=np.array(moon)
mx,my=29,42   # top-left inside region
for yy in range(m.shape[0]):
    for xx in range(m.shape[1]):
        if m[yy,xx,3] and glass[my+yy,mx+xx]: new[my+yy,mx+xx]=m[yy,xx,:3] if tuple(m[yy,xx,:3])!=(255,255,255) else (228,235,255)
# moon glow: two solid stepped rings
cy,cx=my+m.shape[0]/2,mx+m.shape[1]/2
yy,xx=np.mgrid[0:H,0:x1-x0]; d=np.hypot(yy-cy,xx-cx)
full=np.zeros((H,x1-x0),bool); full[my:my+m.shape[0],mx:mx+m.shape[1]]=m[...,3]>0
R=m.shape[1]/2
for rad,add in ((R+5,8),(R+2.5,8)):
    ring=paint&(d<rad)&~full
    new[ring]=np.minimum(new[ring]+add,255)
im[y0:y1,x0:x1]=new
Image.fromarray(im.astype(np.uint8)).save('bar_v1.png')
Image.fromarray(im.astype(np.uint8)).crop((0,55,130,215)).resize((780,960),Image.NEAREST).save('z_win2.png')
