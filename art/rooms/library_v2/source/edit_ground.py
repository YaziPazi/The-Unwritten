from PIL import Image
import numpy as np
ia=np.array(Image.open('lib_raw_native.png').convert('RGB')).astype(int)
# --- square door: flat lintel instead of the pointed arch
for y in range(130,141):
    for x in range(15,45): ia[y,x]=ia[y-12,x]           # wall where the arch was
for y in range(141,151):
    for x in list(range(16,21))+list(range(39,44)): ia[y,x]=ia[y+20,x]   # straight frame posts
    for x in range(21,39): ia[y,x]=ia[y+14,x]                            # door panel up to the lintel
fr=np.array([78,46,26]); hi=np.array([118,72,38]); lo=np.array([40,24,16])
for x in range(15,45): ia[139,x]=hi; ia[140,x]=fr; ia[141,x]=lo        # lintel beam lit from above
# --- remove the bed (it lives upstairs now): low shelving continues down from above
for y in range(170,200):
    for x in range(63,136):
        c=ia[y-27,x]
        if c.sum()>420: c=ia[y-27,x-3]      # don't copy the candle flame down
        ia[y,x]=c
# kill the copied candle glow
for y in range(178,198):
    for x in range(108,128):
        if ia[y,x].sum()>200: ia[y,x]=ia[y,x-16]
# remove the duplicated blue ornament that the shelf copy brought down
for y in range(170,200):
    for x in range(63,136):
        r,g,b=ia[y,x]
        if b>r+8:
            for dx in (-5,5,-9,9):
                rr,gg,bb=ia[y,x+dx]
                if bb<=rr: ia[y,x]=ia[y,x+dx]; break
for y in range(175,185):
    for x in range(94,104):
        r,g,b=ia[y,x]
        if b>g+4: ia[y,x]=ia[y,x-10]
# --- one clean ladder from the floor to the ceiling hatch, drawn by hand so it reads as one object.
def lx(y): return 127+(y-100)*0.13
# 1) erase Grok's ladder (rows 100-200) with the background just to its right
orig=ia.copy()
for y in range(98,201):
    L0=int(round(lx(y)))
    for x in range(L0-2,L0+17): ia[y,x]=orig[y,x+19]
# 2) draw the new ladder: 2 px rails (lit left edge, shadow right edge), 2 px rungs every 7 rows
RL=[(150,92,52),(110,62,34)]; RRc=[(96,54,30),(62,34,20)]; OUT=(28,14,10)
RUNG_T=(124,72,40); RUNG_B=(58,30,18)
for y in range(15,201):
    L0=int(round(lx(y)))
    ia[y,L0-1]=OUT; ia[y,L0]=RL[0]; ia[y,L0+1]=RL[1]
    ia[y,L0+12]=RRc[0]; ia[y,L0+13]=RRc[1]; ia[y,L0+14]=OUT
    if y%7==3 and y<199:
        for x in range(L0+2,L0+12): ia[y,x]=RUNG_T; ia[y+1,x]=RUNG_B
# feet on the floor
for x in (int(round(lx(200)))-1, int(round(lx(200)))+12):
    ia[200,x]=OUT; ia[200,x+1]=OUT; ia[200,x+2]=OUT
# a soft shadow on the wall to the right of the ladder (light from the upper left)
for y in range(15,200):
    x=int(round(lx(y)))+15
    ia[y,x]=(ia[y,x]*0.6).astype(int)
# ceiling hatch the ladder disappears into
top_l=int(round(lx(14)))-1; top_r=int(round(lx(14)))+14
FR=(86,39,22); FRH=(118,57,36)
ia[15:22]=ia[15:22]  # (rails above the hatch are hidden by the opening)
for x in range(top_l-5,top_r+6): ia[9,x]=FRH; ia[10,x]=FR
for y in range(11,15):
    for x in range(top_l-4,top_r+5): ia[y,x]=(10,6,8)
    ia[y,top_l-5]=FR; ia[y,top_r+5]=FR
Image.fromarray(np.clip(ia,0,255).astype(np.uint8)).save('lib_native.png')
from PIL import ImageEnhance
ImageEnhance.Brightness(Image.open('lib_native.png')).enhance(1.6).crop((0,110,160,205)).resize((960,570),Image.NEAREST).save('z_ground_left.png')
