from PIL import Image
import numpy as np
a=np.array(Image.open('bar_v2.png').convert('RGB'))
cols,inv=np.unique(a.reshape(-1,3),axis=0,return_inverse=True)
print('colours before',len(cols))
pal=cols.astype(float); L=pal@[0.3,0.59,0.11]
w=np.clip((70-L)/70,0,1)[:,None]; plum=np.array([1.0,0.68,1.05])
g=pal*(1-w*0.2)+(L[:,None]*plum)*(w*0.2)
g=np.maximum(g,np.array([16,11,18])*w+pal*(1-w))
# protect the moon / window blues from grading (only grade warm or neutral darks)
blue=(pal[:,2]>pal[:,0]+15)
g[blue]=pal[blue]
out=np.clip(g,0,255).astype(np.uint8)[inv.ravel()].reshape(a.shape)
# orphan pass again
idx=inv.reshape(a.shape[:2]); H,W=idx.shape
p=np.pad(idx,1,mode='edge')
nb=np.stack([p[1+dy:H+1+dy,1+dx:W+1+dx] for dy in(-1,0,1) for dx in(-1,0,1) if dy or dx])
same=(nb==idx).sum(0); n=0
gcols=np.clip(g,0,255).astype(np.uint8)
for y,x in zip(*np.where(same==0)):
    if 60<x<130 and 60<y<200: continue      # leave stars in the window
    v,c=np.unique(nb[:,y,x],return_counts=True)
    if c.max()>=6: out[y,x]=gcols[v[c.argmax()]]; n+=1
print('orphans',n,'colours after',len(np.unique(out.reshape(-1,3),axis=0)))
Image.fromarray(out).save('bar_final_bg.png')
img=Image.fromarray(out)
q=img.quantize(colors=150,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
pal=q.getpalette()[:150*3]
moon=[(63,63,134),(111,116,200),(169,184,242),(228,235,255)]
for c in moon: pal+=list(c)
pal+= [0]*(768-len(pal))
pimg=Image.new('P',(1,1)); pimg.putpalette(pal)
q2=img.quantize(palette=pimg,dither=Image.Dither.NONE).convert('RGB')
print('final colours',len(q2.getcolors(1<<20)))
q2.save('bar_final_bg.png'); q2.resize((1706,960),Image.NEAREST).save('bar_final_bg_2x.png')
q2.crop((0,55,130,215)).resize((780,960),Image.NEAREST).save('z_win3.png')
q2.crop((480,50,790,260)).resize((930,630),Image.NEAREST).save('z_paint3.png')
F=[(505,73,540,118),(563,72,615,118),(642,73,693,115),(721,77,765,121),(497,143,547,187),(573,145,620,187),
   (643,137,698,187),(723,152,759,190),(513,208,543,237),(583,208,615,237),(658,208,712,238)]
q3=q2.copy(); src=Image.open('bar_v2.png').convert('RGB')
for (x0,y0,x1,y1) in F:
    q3.paste(src.crop((x0,y0,x1+1,y1+1)),(x0,y0))
wa=np.array(src.crop((5,65,125,200))).astype(int); qa=np.array(q3).copy()
bl=(wa[...,2]>wa[...,0]+10)
sub=qa[65:200,5:125]; sub[bl]=wa[bl]; qa[65:200,5:125]=sub; q3=Image.fromarray(qa.astype(np.uint8))
print('colours with protected art',len(q3.getcolors(1<<20)))
for (x0,y0,x1,y1) in F: print(len(src.crop((x0,y0,x1+1,y1+1)).getcolors(1<<16)),end=' ')
q3.save('bar_final_bg.png'); q3.resize((1706,960),Image.NEAREST).save('bar_final_bg_2x.png')
q3.crop((0,55,130,215)).resize((780,960),Image.NEAREST).save('z_win3.png')
q3.crop((480,50,790,260)).resize((930,630),Image.NEAREST).save('z_paint3.png')
