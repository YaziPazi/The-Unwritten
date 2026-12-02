from PIL import Image, ImageFilter
import numpy as np
src=Image.open('/mnt/user-data/uploads/a14cf4c9-image.jpg').convert('RGB')
S=0.32; w,h=round(src.width*S),round(src.height*S)
sm=src.resize((w,h),Image.BOX).filter(ImageFilter.UnsharpMask(1,80,2))
P=sm.quantize(colors=128,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
idx=np.array(P); pal=np.array(P.getpalette()[:128*3]).reshape(-1,3).astype(np.uint8)
for _ in range(3):
    p=np.pad(idx,1,mode='edge')
    nb=np.stack([p[1+dy:h+1+dy,1+dx:w+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
    same=(nb==idx).sum(0); out=idx.copy()
    for y,x in zip(*np.where(same==0)):
        v,c=np.unique(nb[:,y,x],return_counts=True)
        if c.max()>=4: out[y,x]=v[c.argmax()]
    idx=out
Image.fromarray(pal[idx]).save('lib_raw_native.png'); print(w,h)
