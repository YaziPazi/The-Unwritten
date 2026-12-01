from PIL import Image
import numpy as np, math
def moon(D=20):
    C=[(63,63,134),(111,116,200),(169,184,242),(228,235,255)]
    im=np.zeros((D+3,D+3,4),np.uint8)
    r=D/2; cx=cy=D/2
    def seg(p,q,pts):
        n=int(max(abs(q[0]-p[0]),abs(q[1]-p[1]))*D)+1
        for i in range(n+1):
            t=i/max(n,1); pts.add((round((p[0]+(q[0]-p[0])*t)*D-0.5),round((p[1]+(q[1]-p[1])*t)*D-0.5)))
    gap=set(); crack=set()
    for a,b in [((0.97,0.50),(0.62,0.53)),((0.62,0.53),(0.53,0.72)),((0.53,0.72),(0.50,1.0))]: seg(a,b,gap)
    gap|={(x-1,y) for (x,y) in gap}
    for a,b in [((0.50,0.0),(0.44,0.40)),((0.44,0.40),(0.60,0.53)),((0.44,0.40),(0.10,0.50)),((0.47,0.22),(0.88,0.36))]: seg(a,b,crack)
    for y in range(D):
        for x in range(D):
            u,v=(x+0.5)/D,(y+0.5)/D
            if (u-0.5)**2+(v-0.5)**2>0.25: continue
            wedge=(u>0.55 and v>0.55) or (u>0.6 and v>0.52)
            if (x,y) in gap: continue
            # light from upper left
            l=(-(u-0.5)*0.7-(v-0.5)*0.7)
            d=math.hypot(u-0.5,v-0.5)
            if d>0.43 and (u+v)>1.0: k=1
            elif l>0.12: k=3
            elif l>-0.18: k=2
            else: k=1
            if wedge and v<0.8 and k==1 and d<0.43: k=2
            if (u-0.16)**2/0.006+(v-0.47)**2/0.012<1: k=max(1,k-1)   # left crater
            if (u-0.68)**2+(v-0.17)**2<0.006: k=max(1,k-1)           # upper crater
            if (u-0.72)**2+(v-0.75)**2<0.005: k=max(1,k-1)           # wedge crater
            col=C[k]
            if (x,y) in crack: col=C[0]
            ox,oy=(2,2) if wedge else (0,0)
            im[y+oy,x+ox]=(*col,255)
    return Image.fromarray(im)
if __name__=='__main__':
    m=moon(20); m.save('moon20.png')
    bg=Image.new('RGBA',m.size,(46,53,85,255)); bg.alpha_composite(m); bg.resize((m.width*12,m.height*12),Image.NEAREST).save('moon20_12x.png')
