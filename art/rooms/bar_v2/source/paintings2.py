"""Five new original paintings for the Grok bar, setting-themed, low-key with one lit focal shape."""
import sys; sys.path.insert(0,'/home/claude/art/rooms/bar')
from paintings import Canvas, hx
import math, random

def ruined_tower(w,h):   # tower ruin under a small cracked moon
    c=Canvas(w,h,hx('#1a1626'))
    c.bands([hx('#14121f'),hx('#1d1a2e'),hx('#2a2440'),hx('#3a2f4a')],0,int(h*0.8))
    mx,my,r=int(w*0.3),int(h*0.28),max(4,w//9)
    c.ball(mx,my,r,[hx('#6f74c8'),hx('#a9b8f2'),hx('#e4ebff')])
    for i in range(r*2): c.px(mx-1+(i%3==0),my-r+i,hx('#3f3f86'))   # crack
    c.rect(0,int(h*0.82),w-1,h-1,hx('#0f0c14'))
    tx=int(w*0.62); tw=max(5,w//6)
    for y in range(int(h*0.3),int(h*0.84)):
        for x in range(tx,tx+tw):
            c.px(x,y,hx('#0f0c14'))
    # broken top
    for x in range(tx,tx+tw):
        for y in range(int(h*0.3),int(h*0.3)+((x*7)%5)): c.px(x,y,hx('#2a2440'))
    c.px(tx+tw//2,int(h*0.5),hx('#f0b050')); c.px(tx+tw//2,int(h*0.5)+1,hx('#b07030'))  # lit window
    for x in range(0,w):
        yy=int(h*0.8+2*math.sin(x/3.0))
        c.rect(x,yy,x,h-1,hx('#0f0c14'))
    return c.im

def night_ship(w,h):
    c=Canvas(w,h,hx('#141826'))
    c.bands([hx('#0f1220'),hx('#171c30'),hx('#222a44')],0,int(h*0.62))
    c.ball(int(w*0.78),int(h*0.2),max(2,w//14),[hx('#a9b8f2'),hx('#e4ebff')])
    c.rect(0,int(h*0.62),w-1,h-1,hx('#0d1018'))
    random.seed(4)
    for y in range(int(h*0.64),h,2):
        for x in range(random.randint(0,4),w,7):
            for k in range(3): c.px(x+k,y,hx('#1f2a3e'))
    # moon path on water
    mx=int(w*0.78)
    for y in range(int(h*0.64),h,2):
        for k in range(-1-(y-int(h*0.64))//6,2+(y-int(h*0.64))//6,2): c.px(mx+k,y,hx('#6a7aa8'))
    sx,sy=int(w*0.38),int(h*0.62)
    c.rect(sx-7,sy-1,sx+7,sy+1,hx('#08090f')); c.rect(sx-5,sy+2,sx+5,sy+2,hx('#08090f'))
    for y in range(sy-int(h*0.36),sy-1):
        c.px(sx,y,hx('#08090f'))
        span=(y-(sy-int(h*0.36)))//2
        for x in range(sx+1,sx+1+min(span,8)): c.px(x,y,hx('#c8b890') if x<sx+3 else hx('#8a7a60'))
    c.px(sx,sy-int(h*0.36)-1,hx('#f0b050'))
    return c.im

def lighthouse_beam(w,h):
    c=Canvas(w,h,hx('#121522'))
    c.bands([hx('#0e101c'),hx('#151a2a'),hx('#1d2336')],0,int(h*0.7))
    tx,ty=int(w*0.7),int(h*0.28)
    # beam
    for x in range(0,tx):
        spread=(tx-x)*0.25
        for y in range(int(ty-spread),int(ty+spread)+1):
            if (x+y)%2==0: c.px(x,y,hx('#3a3a46'))
    c.rect(0,int(h*0.72),w-1,h-1,hx('#0b0d16'))
    for x in range(int(w*0.55),w):
        c.rect(x,int(h*0.66)+(x%3==0),x,h-1,hx('#09080c'))   # rock
    for y in range(ty,int(h*0.67)):
        for x in range(tx-1,tx+2): c.px(x,y,hx('#cfc6b4') if (y//3)%2==0 else hx('#7a3030'))
    c.rect(tx-2,ty-3,tx+2,ty,hx('#ffd27a')); c.px(tx,ty-4,hx('#3a2a20'))
    for x in range(0,int(w*0.55),3): c.px(x,int(h*0.76),hx('#2a3150'))
    return c.im

def dusk_ruins(w,h):
    c=Canvas(w,h,hx('#2a1c22'))
    c.bands([hx('#1c1624'),hx('#2c1e2a'),hx('#4a2a28'),hx('#6a3a26')],0,int(h*0.75))
    random.seed(9); x=0
    while x<w:
        bw=random.randint(3,7); bh=random.randint(int(h*0.2),int(h*0.6))
        top=int(h*0.85)-bh
        c.rect(x,top,x+bw-1,h-1,hx('#120e14'))
        if random.random()<0.5: c.rect(x+bw//2,top-3,x+bw//2,top,hx('#120e14'))
        if random.random()<0.35: c.px(x+1,top+3,hx('#e0a050'))
        x+=bw+random.randint(0,2)
    return c.im

def library_nook(w,h):
    c=Canvas(w,h,hx('#1a1210'))
    cols=[hx('#5a2a24'),hx('#2a3a4a'),hx('#4a3a1e'),hx('#2a4030'),hx('#4a2238')]
    random.seed(2)
    for row,y0 in enumerate(range(2,int(h*0.7),max(6,h//4))):
        c.rect(0,y0+max(5,h//4)-1,w-1,y0+max(5,h//4)-1,hx('#120c0a'))
        x=1
        while x<w-1:
            bw=random.choice([1,2,2]); bh=random.randint(3,max(4,h//4-2))
            col=random.choice(cols)
            c.rect(x,y0+max(5,h//4)-1-bh,x+bw-1,y0+max(5,h//4)-2,col)
            x+=bw+ (1 if random.random()<0.2 else 0)
    # lamp pool on a desk
    lx,ly=int(w*0.5),int(h*0.78)
    for y in range(int(h*0.55),h):
        for x in range(w):
            d=math.hypot((x-lx)/1.6,y-ly)
            if d<h*0.28 and (x+y)%2==0: c.px(x,y,hx('#6a4426'))
    c.rect(2,int(h*0.86),w-3,int(h*0.86),hx('#3a2414'))
    c.rect(lx-1,int(h*0.72),lx+1,int(h*0.73),hx('#ffd27a')); c.px(lx,int(h*0.74),hx('#3a2a20')); c.rect(lx-1,int(h*0.85),lx+1,int(h*0.85),hx('#3a2a20'))
    return c.im

NEW={'ruined_tower':ruined_tower,'night_ship':night_ship,'lighthouse_beam':lighthouse_beam,'dusk_ruins':dusk_ruins,'library_nook':library_nook}

def open_book(w,h):   # a glowing open book on a dark lectern
    c=Canvas(w,h,hx('#16100e'))
    c.bands([hx('#120c0c'),hx('#1c1412'),hx('#241a14')],0,h)
    cx,cy=w//2,int(h*0.55); bw=int(w*0.36); bh=int(h*0.22)
    for x in range(-bw,bw+1):
        sag=int(abs(x)/bw*3)
        top=cy-bh+3-sag if x!=0 else cy-bh+4
        for y in range(top,cy+2-sag//2):
            col=hx('#e8d8b0') if x<0 else hx('#c8b48a')
            if y==top: col=hx('#fff2c8') if x<0 else hx('#e0cc9a')
            c.px(cx+x,y,col)
        if x%3==0 and abs(x)>2:
            for y in range(top+3,cy-1-sag//2,2): c.px(cx+x,y,hx('#a08a68'))
    c.rect(cx-bw-1,cy+2,cx+bw+1,cy+3,hx('#4a2a1a'))
    c.rect(cx-2,cy+4,cx+2,h-1,hx('#2a1810'))
    # glow motes above the pages
    for (dx,dy) in [(-5,-bh-3),(2,-bh-6),(6,-bh-2),(-1,-bh-9)]:
        c.px(cx+dx,cy+dy,hx('#ffd27a'))
    return c.im
NEW['open_book']=open_book
