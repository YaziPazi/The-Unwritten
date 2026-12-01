from PIL import Image, ImageDraw
import numpy as np
src=Image.open('/mnt/user-data/uploads/4b567baa-image.jpg').convert('RGB'); print(src.size)
c=src.resize((853,480),Image.BOX)
P=c.quantize(colors=128,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:128*3]).reshape(-1,3).astype(np.uint8)
H,W=idx.shape
for _ in range(2):
    p=np.pad(idx,1,mode='edge')
    nb=np.stack([p[1+dy:H+1+dy,1+dx:W+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
    same=(nb==idx).sum(0); out=idx.copy()
    for y,x in zip(*np.where(same==0)):
        v,cn=np.unique(nb[:,y,x],return_counts=True)
        if cn.max()>=5: out[y,x]=v[cn.argmax()]
    idx=out
img=Image.fromarray(pal[idx]); img.save('bar_853.png')
g=img.resize((W*2,H*2),Image.NEAREST); d=ImageDraw.Draw(g)
for x in range(0,W,10): d.line((x*2,0,x*2,H*2),fill=(0,255,255) if x%100==0 else ((0,120,120) if x%50==0 else (0,55,55)))
for y in range(0,H,10): d.line((0,y*2,W*2,y*2),fill=(0,255,255) if y%100==0 else ((0,120,120) if y%50==0 else (0,55,55)))
for x in range(0,W,100):
  for y in range(0,H,100): d.text((x*2+2,y*2+2),f'{x},{y}',fill=(255,255,0))
g.save('grid.png')
g.crop((900,0,1706,560)).save('grid_paint.png'); g.crop((0,0,500,900)).save('grid_window.png')
