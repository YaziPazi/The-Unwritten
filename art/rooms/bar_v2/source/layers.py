from PIL import Image
import numpy as np, json
R='/home/claude/handoff/TheUnwritten/art/characters/'
bg=Image.open('bar_final_bg.png').convert('RGBA'); W,H=bg.size
# front layer: counter (from its back edge) + stools
front=Image.new('RGBA',(W,H),(0,0,0,0))
front.paste(bg.crop((136,320,W,432)),(136,320))
front.save('bar_front.png'); bg.save('bar_bg.png')
S=3
fade=Image.new('RGBA',(W,H),(0,0,0,0)); fa=np.zeros((H,W,4),np.uint8); fa[...,:3]=(10,5,6)
for i in range(28):
    fa[:,W-1-i,3]=int(200*(1-i/28)**1.5)
fade=Image.fromarray(fa); fade.save('bar_edge_fade.png')
def load(p): return Image.open(p).convert('RGBA')
def up(im): return im.resize((im.width*S,im.height*S),Image.NEAREST)
def feet(im):  # lowest opaque row, x centre of bbox
    a=np.array(im)[...,3]; ys=np.where(a.max(1)>0)[0]; xs=np.where(a.max(0)>0)[0]; return ys.max(), (xs.min()+xs.max())/2
bt=up(load(R+'bar_duo/frames/bartender_idle_south_00.png'))
sh=up(load(R+'bar_duo/frames/apprentice_idle_00.png'))
ink_sheet=load(R+'inky/hkm/inky_hkm_sheet.png'); ink=up(ink_sheet.crop((96,0,120,32)))
WARM=np.array([1.0,0.88,0.76])
def warm(im):
    a=np.array(im).astype(float); a[...,:3]*=WARM; return Image.fromarray(np.clip(a,0,255).astype(np.uint8))
bt,sh,ink=warm(bt),warm(sh),warm(ink)
def shadow(wc):   # contact shadow in 3x blocks, wc = width in character pixels
    hc=3; im=Image.new('RGBA',(wc,hc),(0,0,0,0))
    for y in range(hc):
        for x in range(wc):
            dx=(x+0.5-wc/2)/(wc/2); dy=(y+0.5-hc/2)/(hc/2)
            if dx*dx+dy*dy<=1: im.putpixel((x,y),(18,8,10,150))
    return im.resize((wc*S,hc*S),Image.NEAREST)
def place(canvas,im,fx,fy,shw=None):
    fyi,fxi=feet(im)
    if shw:
        s_=shadow(shw); canvas.alpha_composite(s_,(int(fx-s_.width/2),int(fy-s_.height/2)+1))
    canvas.alpha_composite(im,(int(fx-fxi),int(fy-fyi)))
FLOOR=440; BT=(300,360)
def scene(ink_x,shroom_x,name):
    im=bg.copy()
    place(im,bt,*BT)
    im.alpha_composite(front)
    place(im,sh,shroom_x,FLOOR,shw=22)
    place(im,ink,ink_x,FLOOR,shw=14)
    im.alpha_composite(fade)
    im.convert('RGB').resize((W*2,H*2),Image.NEAREST).save(name)
    return im
scene(700,150,'cast_full_2x.png')
im=scene(700,150,'_tmp.png')
# camera view 640x480 centred on the bartender
cx=max(0,min(W-640,300-320)); im.crop((cx,0,cx+640,480)).convert('RGB').resize((1280,960),Image.NEAREST).save('cast_camera_2x.png')
print('bartender visible px above counter:',320-(BT[1]-bt.height+ (bt.height-1-feet(bt)[0])))
json.dump({'room_size':[W,H],'char_scale':S,'floor_y':FLOOR,'counter_back_edge_y':320,'counter_x':[136,W],
 'bartender':{'feet':list(BT),'layer':'between bar_bg and bar_front','note':'stands on a raised step behind the counter so his waist is at the counter top'},
 'apprentice':{'feet':[150,FLOOR],'draw':'Inky always drawn in front of her'},'spawns':{'from_lobby':[800,FLOOR]},
 'exits':{'to_lobby':{'rect':[838,330,853,FLOOR],'target':'lobby','spawn':'from_bar'}},
 'walk_x':[12,841],
 'talk_zones':{'bartender':[240,300,360,FLOOR],'apprentice':[110,300,190,FLOOR]},
 'layers_back_to_front':['bar_bg.png','bartender','bar_front.png','contact shadows','apprentice','Inky','bar_edge_fade.png'],'character_modulate':[1.0,0.88,0.76],'exit_note':'the floor runs off the right edge into shadow (Hollow Knight style edge exit)'},open('bar_layout.json','w'),indent=1)
