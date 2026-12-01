"""Hand-built book spines for the counter front (native 284x160). v3: varied colours and per-book designs."""
import random
Y0,Y1=111,132
X0,X1=49,284
def ramp(base):   # build a 5-tone hue-shifted ramp from a base mid colour
    r,g,b=base
    hi2=(min(255,int(r*1.45+18)),min(255,int(g*1.38+14)),min(255,int(b*1.15+6)))   # warmer highlight
    hi =(min(255,int(r*1.2+8)), min(255,int(g*1.18+6)), min(255,int(b*1.08+4)))
    dk =(int(r*0.68),int(g*0.66),int(b*0.78+4))                                      # cooler shadow
    dp =(int(r*0.42),int(g*0.40),int(b*0.55+4))
    if b>r:   # cool books: warm the highlights toward the lamp gold
        g_=(230,190,110)
        hi2=tuple(int(a*0.62+c*0.38) for a,c in zip(hi2,g_)); hi=tuple(int(a*0.8+c*0.2) for a,c in zip(hi,g_))
    if 0.3*r+0.59*g+0.11*b>140: hi2=hi   # pale books: no extra highlight step
    return [hi2,hi,base,dk,dp]
COLS={'crimson':(128,32,36),'emerald':(34,96,64),'royal':(46,62,120),'mustard':(156,120,36),
      'violet':(92,52,112),'teal':(32,98,104),'vellum':(186,164,124),'ebony':(40,32,38),
      'tan':(140,98,62),'rust':(146,62,34),'forest':(52,72,40),'rose':(150,74,86),'ink':(30,40,72),'olive':(104,100,44)}
GOLD=[(244,206,120),(204,156,70),(132,92,40)]
CREAM=[(232,216,176),(196,176,134)]
def light(x):
    d=min(abs(x-124),abs(x-156)); return max(0.45,0.72-d/260)
def put(ia,x,y,col,k): ia[y,x]=[int(v*k) for v in col]
def book(ia,x,w,top,R,style,rng,k):
    # rounded spine: highlight on the left, deep shadow on the right
    for yy in range(top,Y1):
        for i in range(w):
            if i==0: c=R[1]
            elif i==1 and w>=5: c=R[0]
            elif i==w-1: c=R[4]
            elif i==w-2 and w>=4: c=R[3]
            else: c=R[2]
            put(ia,x+i,yy,c,k)
    # headband at the top
    hb=rng.choice([(168,40,40),(220,210,180),(60,90,60),R[0]])
    for i in range(1,w-1): put(ia,x+i,top,hb,k)
    put(ia,x,top,R[3],k); put(ia,x+w-1,top,R[4],k)
    h=Y1-top
    if style=='ribbed':          # raised bands: highlight row over a shadow row, gold dots between
        n=4 if h>=18 else 3
        for j in range(n):
            by=top+2+j*(h-4)//n
            for i in range(w-1): put(ia,x+i,by,R[0],k); put(ia,x+i,by+1,R[4],k)
        for j in range(n-1):
            my=top+2+j*(h-4)//n+(h-4)//(2*n)+1
            put(ia,x+w//2,my,GOLD[0],k)
    elif style=='label':         # a cream title label with tiny lettering
        ly=top+4; lh=4
        for yy in range(ly,ly+lh):
            for i in range(1,w-1): put(ia,x+i,yy,CREAM[0] if i<w-2 else CREAM[1],k)
        for yy in (ly+1,ly+2):
            for i in range(1,w-1):
                if (i+yy)%2==0 and i<w-2: put(ia,x+i,yy,(70,50,40),k)
        for i in range(w-1): put(ia,x+i,ly-1,GOLD[1],k); put(ia,x+i,ly+lh,GOLD[2],k)
        for i in range(w-1): put(ia,x+i,Y1-4,GOLD[1],k)
    elif style=='tooled':        # gold diamonds down the centre with rules top and bottom
        cx=x+w//2
        for i in range(w-1): put(ia,x+i,top+2,GOLD[0],k); put(ia,x+i,Y1-3,GOLD[1],k)
        for cy in range(top+5,Y1-5,5):
            put(ia,cx,cy-1,GOLD[0],k); put(ia,cx,cy+1,GOLD[2],k)
            if w>=4: put(ia,cx-1,cy,GOLD[0],k); put(ia,cx+1,cy,GOLD[1],k)
            else: put(ia,cx,cy,GOLD[1],k)
    elif style=='banded':        # cloth binding with two coloured stripes
        sc=rng.choice([(200,170,90),(180,60,50),(210,200,170),(60,110,90)])
        for yy in (top+3,top+4,Y1-5):
            for i in range(w-1): put(ia,x+i,yy,sc if yy!=top+4 else [int(v*0.7) for v in sc],k)
    elif style=='vellum':        # pale vellum with a dark title box
        for yy in range(top+5,top+9):
            for i in range(1,w-1): put(ia,x+i,yy,(78,44,30) if i<w-2 else (54,30,22),k)
        put(ia,x+w//2,top+6,GOLD[0],k)
    elif style=='clasp':         # metal corner caps and a clasp
        for i in range(w): put(ia,x+i,top+1,GOLD[2],k); put(ia,x+i,Y1-2,GOLD[2],k)
        put(ia,x+w-2,top+h//2,GOLD[0],k); put(ia,x+w-2,top+h//2+1,GOLD[2],k)
        put(ia,x+w-1,top+h//2,GOLD[1],k)
def draw(ia,seed=21):
    rng=random.Random(seed); ia=ia.astype(int); H=Y1-Y0
    for y in range(Y0,Y1):
        for x in range(X0-3,X1): ia[y,x]=(18,10,10)
    for y in range(Y0-1,Y1+1):
        ia[y,X0-3]=(92,58,34); ia[y,X0-2]=(60,36,22); ia[y,X0-1]=(30,18,12)
    names=list(COLS); last=None; x=X0
    while x<X1-2:
        r=rng.random(); k=light(x)
        if r<0.05 and x+10<X1:      # flat stack
            sw=rng.choice([7,8,9])
            for j in range(rng.choice([3,4])):
                R=ramp(COLS[rng.choice(names)]); yb=Y1-1-j*3; off=rng.choice([0,1])
                for xx in range(x+off,x+sw-1+off):
                    put(ia,xx,yb,R[3],k); put(ia,xx,yb-1,R[1] if xx==x+off else R[2],k); ia[yb-2,xx]=(14,8,8)
                put(ia,x+off+sw//2,yb-1,GOLD[1],k)
            x+=sw+1; continue
        w=rng.choice([3,4,4,5,5,5,6])
        if x+w>X1: w=X1-x
        if w<3: break
        name=rng.choice([n for n in names if n!=last]); last=name
        R=ramp(COLS[name])
        h=rng.choice([H,H,H-1,H-2,H-3,H-5])
        style=rng.choice(['ribbed','label','tooled','banded','vellum' if name=='vellum' else 'ribbed','clasp','plain'])
        book(ia,x,w,Y1-h,R,style,rng,k*rng.choice([1.0,0.93,0.86]))
        # shadow under the counter lip on the top rows
        for yy,f in ((Y0,0.4),(Y0+1,0.5),(Y0+2,0.75)):
            for i in range(w): ia[yy,x+i]=[int(v*f) for v in ia[yy,x+i]]
        x+=w
        dark=0.3*COLS[name][0]+0.59*COLS[name][1]+0.11*COLS[name][2]<60
        if rng.random()<0.1 or dark: x+=1
    for y,f in ((Y1-2,0.8),(Y1-1,0.5)):
        for xx in range(X0,X1): ia[y,xx]=[int(v*f) for v in ia[y,xx]]
    return ia
