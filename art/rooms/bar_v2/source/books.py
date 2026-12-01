"""Hand-built book spines for the counter front (native 284x160 coords). v2 after critic."""
import random
Y0,Y1=111,132
X0,X1=49,284
RAMPS={ # light, mid, dark, deep ; muted and warm-leaning so they sit under the lamps
 'oxblood':[(140,60,48),(106,38,34),(74,24,28),(46,16,22)],
 'moss':   [(104,108,64),(76,80,48),(52,56,38),(32,34,28)],
 'slate':  [(92,96,96),(68,70,74),(48,48,54),(30,30,36)],      # was navy
 'ochre':  [(164,124,62),(124,88,42),(88,58,30),(56,36,22)],
 'plum':   [(112,70,96),(82,50,74),(58,34,54),(36,22,36)],
 'calf':   [(124,88,60),(94,64,44),(64,42,32),(40,26,22)],
 'sage':   [(96,104,84),(70,78,62),(48,54,46),(30,34,30)],      # was teal
 'umber':  [(106,54,40),(80,40,32),(56,28,26),(36,18,18)],
}
DARK={'oxblood','plum','umber','slate','moss'}
OCHRE=(196,150,74)
def light(x):
    d=min(abs(x-124),abs(x-156)); return max(0.5,0.92-d/170)
def shade(col,k):
    L=0.3*col[0]+0.59*col[1]+0.11*col[2]
    return [int((v*0.78+L*0.22)*k) for v in col]
def draw(ia,seed=11):
    rng=random.Random(seed); ia=ia.astype(int); H=Y1-Y0
    for y in range(Y0,Y1):
        for x in range(X0-3,X1): ia[y,x]=(18,10,10)
    for y in range(Y0-1,Y1+1):
        ia[y,X0-3]=(92,58,34); ia[y,X0-2]=(60,36,22); ia[y,X0-1]=(30,18,12)
    x=X0; run_left=0; ramp=None; band_y=None; booknum=0
    while x<X1-1:
        if run_left==0:
            name=rng.choice(list(RAMPS)); ramp=RAMPS[name]; run_left=rng.randint(3,5)
            band_y=Y1-rng.choice([5,6,7]) if (name in DARK and rng.random()<0.5) else None
        r=rng.random()
        # flat stack
        if r<0.06 and x+9<X1:
            sw=rng.choice([6,7,8]); n=rng.choice([3,4])
            for j in range(n):
                rp=RAMPS[rng.choice(list(RAMPS))]; k=light(x); yb=Y1-1-j*3; off=rng.choice([0,1])
                for xx in range(x+off,x+sw-1+off):
                    ia[yb,xx]=shade(rp[2],k); ia[yb-1,xx]=shade(rp[1],k); ia[yb-2,xx]=(14,8,8)   # dark line between books
                ia[yb-1,x+off]=shade(rp[0],k)
            x+=sw+1; continue
        # leaning book (stair-stepped), leaning right into the next one
        if r<0.10 and x+6<X1:
            w=3; h=H-5; k=light(x)
            for yy in range(Y1-h,Y1):
                off=(Y1-1-yy)//8
                for i in range(w):
                    col=ramp[0] if i==0 else (ramp[1] if i<w-1 else ramp[3])
                    ia[yy,x+off+i]=shade(col,k)
            x+=w+(h//8)+1; booknum+=1; run_left-=1; continue
        w=rng.choice([2,3,4,4,5,2])
        if x+w>X1: w=X1-x
        h=rng.choice([H,H-1,H-2,H-3,H-4,H-6]); top=Y1-h; k=light(x)*rng.choice([1.05,0.95,0.85])
        hi=(booknum%3==0)
        for yy in range(top,Y1):
            for i in range(w):
                if i==0: col=ramp[0] if hi else ramp[1]
                elif i==w-1: col=ramp[3]
                elif i==w-2 and w>=4: col=ramp[2]
                else: col=ramp[1]
                ia[yy,x+i]=shade(col,k)
            if yy<Y0+3:
                for i in range(w): ia[yy,x+i]=[int(v*0.62) for v in ia[yy,x+i]]
        ia[top,x+w-1]=shade(ramp[3],k)
        if band_y is not None and band_y>top+2:
            for i in range(w): ia[band_y,x+i]=shade(OCHRE,k)
        x+=w; booknum+=1; run_left-=1
        if rng.random()<0.15: x+=rng.choice([1,2])
    # sink the bottom rows toward the counter base (with a 1px checker transition)
    for y in range(Y1-4,Y1):
        f={Y1-4:0.92,Y1-3:0.82,Y1-2:0.72,Y1-1:0.6}[y]
        for xx in range(X0,X1):
            if y==Y1-4 and (xx+y)%2: continue
            ia[y,xx]=[int(v*f) for v in ia[y,xx]]
    return ia
