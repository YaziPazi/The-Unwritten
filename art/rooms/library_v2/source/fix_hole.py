from PIL import Image
import numpy as np
ia=np.array(Image.open('loft_raw_native.png').convert('RGB')).astype(int)
# 1) close the hole: the floor (top surface and front face) continues across, copied from the right
for y in range(129,160):
    for x in range(118,178): ia[y,x]=ia[y,x+60]
# 2) a small framed hatch in the floor surface that the ladder goes down through
FR=(54,32,20); DK=(14,8,8)
for x in range(140,159): ia[129,x]=FR; ia[130,x]=FR
for x in range(141,158): ia[131,x]=DK; ia[132,x]=DK
ia[131,140]=FR; ia[132,140]=FR; ia[131,158]=FR; ia[132,158]=FR
for x in range(140,159): ia[133,x]=(np.array(ia[133,x])*0.6).astype(int)
# 3) the ladder: pokes up above the floor and continues down the floor's front face to the room below
L=[(150,100,58),(104,66,38),(66,40,24),(40,24,16)]
def rail(x):
    for y in range(114,160):
        ia[y,x]=L[0] if y<129 else L[1]; ia[y,x+1]=L[2] if y<129 else L[3]
    ia[113,x]=L[1]; ia[113,x+1]=L[2]          # rounded top
for x in (143,154): rail(x)
for y in (118,123,128,137,142,147,152,157):
    for x in range(145,154): ia[y,x]=L[1] if y<129 else L[2]
    for x in range(145,154): ia[y+1,x]=L[3]
# shadow of the ladder top on the back wall, light comes from the upper left
for y in range(115,128):
    for x in (145+11,):
        ia[y,x]=(np.array(ia[y,x])*0.7).astype(int)
Image.fromarray(np.clip(ia,0,255).astype(np.uint8)).save('loft_native.png')
# preview with Inky walking over the hatch and one beside the bed
im=Image.open('loft_native.png').convert('RGBA')
ink=Image.open('/home/claude/handoff/TheUnwritten/art/characters/inky/hkm/inky_hkm_sheet.png').convert('RGBA').crop((96,0,120,32))
a=np.array(ink)[...,3]; fy=np.where(a.any(1))[0].max()
for x in (112,165): im.alpha_composite(ink,(x-12,129-fy))
im.convert('RGB').resize((284*6,160*6),Image.NEAREST).save('loft_preview_6x.png')
Image.open('loft_native.png').crop((110,100,190,160)).resize((720,540),Image.NEAREST).save('z_hatch.png')
