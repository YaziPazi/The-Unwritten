from PIL import Image
import numpy as np
W,H=31,41
c=np.zeros((H,W,3),np.uint8)
sky=[(52,30,48),(70,38,52),(96,50,52),(128,70,52),(150,92,58)]
for y in range(H):
    band=min(4,int(y/26*5)) if y<26 else 4
    c[y,:]=sky[band]
# dithered band edges
for y in (5,10,15,20):
    for x in range(0,W,2): c[y,x+(y//5)%2 if x+(y//5)%2<W else x]=c[y-1,0]
# distant hills
for x in range(W):
    h=int(27+2*np.sin(x/4.0)+1*np.sin(x/1.7))
    c[h:,x]=(46,28,34)
# near hill
for x in range(W):
    h=int(31+((x-20)/7.0)**2) ; h=max(h,30)
    c[min(h,H):,x]=(30,19,26)
c[34:,:]=np.where(c[34:,:].sum(-1,keepdims=True)>100,(30,19,26),c[34:,:])
# lone tree at x~20 on the hill
tx,ty=20,31
c[ty-8:ty,tx]=(22,14,20)
for (dy,r) in [(-14,3),(-11,4),(-8,3)]:
    for y in range(ty+dy-r,ty+dy+r):
        for x in range(tx-r-1,tx+r+2):
            if (x-tx)**2/(r+1.5)**2+(y-(ty+dy))**2/r**2<=1: c[y,x]=(26,20,24)
# warm light rim on tree, left side (light from upper left)
for y in range(ty-17,ty-5):
    row=np.where((c[y]==(26,20,24)).all(-1))[0]
    if len(row): c[y,row[0]]=(70,40,40)
# little window light in a cottage
c[32:35,6:11]=(26,17,22); c[31,7:10]=(26,17,22); c[33,8]=(220,150,70)
Image.fromarray(c).save('painting_31x41.png')
base=Image.open('lobby_base_720.png').convert('RGB')
base.paste(Image.fromarray(c),(659,91))
base.save('lobby_base_720.png')
base.crop((640,76,710,146)).resize((560,560),Image.NEAREST).save('z_portrait.png')
