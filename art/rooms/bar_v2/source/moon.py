from PIL import Image
import numpy as np
src=np.array(Image.open('/home/claude/handoff/TheUnwritten/art/pause/sprites/moon_body_and_wedge.png').convert('RGBA'))[46:180,100:238]
H,W=src.shape[:2]
pal=[(0,0,0,0),(63,63,134,255),(111,116,200,255),(169,184,242,255),(228,235,255,255),(255,255,255,255)]
key={c:i for i,c in enumerate(pal)}
ix=np.vectorize(lambda *c:0)(0)
I=np.zeros((H,W),int)
for i,c in enumerate(pal): I[(src==c).all(-1)]=i
def down(f,mode):
    th,tw=int(round(H*f)),int(round(W*f))
    out=np.zeros((th,tw),int)
    for y in range(th):
        for x in range(tw):
            y0,y1=int(y/f),max(int(y/f)+1,int((y+1)/f)); x0,x1=int(x/f),max(int(x/f)+1,int((x+1)/f))
            b=I[y0:y1,x0:x1].ravel()
            cnt=np.bincount(b,minlength=6)
            if mode=='prio':
                if cnt[0]>=len(b)/2: out[y,x]=0
                elif cnt[0]>0 and cnt[0]>=len(b)/3: out[y,x]=0   # keep cracks open
                elif cnt[1]>0: out[y,x]=1
                else: out[y,x]=np.argmax(cnt[2:])+2
            else: out[y,x]=np.argmax(cnt)
    return out
res=[]
for f in (0.4,0.45):
    for m in ('maj','prio'):
        o=down(f,m); rgba=np.array(pal,np.uint8)[o]
        im=Image.fromarray(rgba); im.save(f'moon_{int(f*100)}_{m}.png')
        bg=Image.new('RGBA',im.size,(25,30,60,255)); bg.alpha_composite(im); res.append(bg.resize((im.width*6,im.height*6),Image.NEAREST))
sheet=Image.new('RGB',(sum(r.width+10 for r in res),max(r.height for r in res)),(0,0,0)); x=0
for r in res: sheet.paste(r,(x,0)); x+=r.width+10
sheet.save('moon_cands.png')
