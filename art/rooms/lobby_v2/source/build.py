from PIL import Image
import numpy as np
raw=Image.open('raw_720.png')
P=raw.quantize(colors=96,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:96*3]).reshape(-1,3).astype(float)
# 1) remove orphans: pixel unlike all 8 neighbours, majority neighbour >=5
def deorphan(idx,passes=2):
    for _ in range(passes):
        H,W=idx.shape; p=np.pad(idx,1,mode='edge')
        nb=np.stack([p[1+dy:H+1+dy,1+dx:W+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
        same=(nb==idx).sum(0)
        out=idx.copy()
        ys,xs=np.where(same==0)
        for y,x in zip(ys,xs):
            v,c=np.unique(nb[:,y,x],return_counts=True)
            if c.max()>=5: out[y,x]=v[c.argmax()]
        idx=out
    return idx
before=idx.copy(); idx=deorphan(idx)
print('orphans fixed',(before!=idx).sum())
# 2) grade palette toward bar plum shadows
L=pal@[0.3,0.59,0.11]
w=np.clip((70-L)/70,0,1)[:,None]          # darks only
plum=np.array([1.0,0.68,1.05])             # bar shadow ratio (29,19,25 ~ plum)
graded=pal*(1-w*0.55)+ (L[:,None]*plum)*(w*0.55)
graded=np.maximum(graded, np.array([16,11,18])*w + pal*(1-w))  # lift crushed blacks
pal2=np.clip(graded,0,255).astype(np.uint8)
np.save('idx.npy',idx); np.save('pal.npy',pal2)
img=pal2[idx]; Image.fromarray(img).save('lobby_base_720.png')
Image.fromarray(img).resize((1440,960),Image.NEAREST).save('lobby_base_720_2x.png')
