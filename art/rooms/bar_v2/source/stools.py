import numpy as np
STOOLS=[77,107,138,170,200,231]
def erase(ia):
    """Remove the old perspective stools: rebuild the counter front, rail and floor behind them."""
    ia=ia.astype(int)
    src_offsets=[250,256,262,252,259,265]
    for i,c in enumerate(STOOLS):
        x0,x1=c-9,c+10
        # counter front (book spines) and rail: copy a clean block from the stool-free right end
        so=src_offsets[i]; blk=ia[110:135,so:so+(x1-x0)].copy()
        if i%2: blk=blk[:,::-1]
        ia[110:135,x0:x1]=blk
        # floor: planks run horizontally, so continue each row from the clean span on the left
        for y in range(135,146):
            for x in range(x0,x1):
                ia[y,x]=ia[y,x-21]
    return ia
# palette: leather seat, dark wood, brass
OUT=(26,14,12); LEA=[(118,44,36),(88,30,26),(60,20,18)]; WOOD=[(92,58,34),(60,36,22),(38,22,14)]; BR=[(214,170,92),(150,108,52),(92,62,30)]
def rail(ia,x0=46,x1=284):
    for x in range(x0,x1):
        ia[132,x]=(128,92,46); ia[133,x]=(46,28,18)
    for x in range(x0+6,x1,24): ia[134,x]=(46,28,18); ia[135,x]=(30,18,12)   # brackets
    return ia
def draw(ia,c,top=119,floor=143):
    k=max(0.62,1-abs(c-140)/180)
    def px(x,y,col): ia[y,x]=[int(v*k) for v in col]
    L=c-6   # seat 13 wide
    # seat cushion: flat slab with rounded top corners, lit from the upper left
    for x in range(L+2,L+11): px(x,top,LEA[0] if x<L+9 else LEA[1])
    for x in range(L+1,L+12): px(x,top+1,LEA[1] if x>L+1 else LEA[0])
    px(L,top+1,OUT); px(L+12,top+1,OUT)
    for x in range(L,L+13): px(x,top+2,LEA[2])
    px(L,top+2,LEA[1])
    # brass studs along the seat edge
    for x in range(L+1,L+13,3): px(x,top+2,BR[1])
    # wooden seat rim
    for x in range(L+1,L+12): px(x,top+3,WOOD[1] if x>L+1 else WOOD[0])
    px(L+12,top+3,OUT); px(L,top+3,OUT)
    # outline: top edge dark above corners, right side darkest (shadow side)
    px(L+1,top,OUT); px(L+11,top,OUT); px(L+12,top+2,OUT)
    for x in range(L+1,L+12): px(x,top+4,OUT)
    # pedestal post (2 px: lit left, dark right)
    for y in range(top+5,floor-2):
        px(c-1,y,WOOD[0]); px(c,y,WOOD[1]); px(c+1,y,WOOD[2])
    # turned bulge on the post, under the seat and near the bottom
    for by in (top+6,floor-6):
        for y in (by,by+1):
            px(c-2,y,WOOD[0]); px(c-1,y,WOOD[0]); px(c,y,WOOD[1]); px(c+1,y,WOOD[2]); px(c+2,y,OUT)
    # brass foot ring, straight in side view
    fr=top+18
    for x in range(c-5,c+6): px(x,fr,BR[1] if x<c+2 else BR[2]); px(x,fr+1,WOOD[2])
    px(c-4,fr,BR[0])
    px(c-6,fr,OUT); px(c+6,fr,OUT); px(c-6,fr+1,OUT); px(c+6,fr+1,OUT)
    # base plate seen edge-on
    for x in range(c-5,c+6): px(x,floor-2,WOOD[0] if x<c else WOOD[1])
    for x in range(c-6,c+7): px(x,floor-1,WOOD[2])
    px(c-6,floor-2,OUT); px(c+6,floor-2,OUT)
    # contact shadow on the floor
    for x in range(c-8,c+9): ia[floor,x]=(np.array(ia[floor,x])*0.4).astype(int)
    for x in range(c-6,c+7): ia[floor+1,x]=(np.array(ia[floor+1,x])*0.6).astype(int)
    return ia
