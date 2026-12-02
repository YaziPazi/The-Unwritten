import json
from PIL import Image, ImageDraw
import numpy as np
P=json.load(open('props/props.json'))
foot={}
for n,d in P.items():
    if d['kind']!='ysort': continue
    x0,y0=d['native_pos']; w,h=d['size']; sy=d['sort_y_native']
    foot[n]=[[x0+1,int(sy-max(4,h*0.35)),x0+w-1,sy]]
foot['reception']=[[274,118,330,150],[254,145,330,191]]
foot['desk_left']=[[14,108,72,124]]   # merged with the wall and the lamp: no snag gaps
foot['armchair_gap']=[[145,145,156,158]]
L={'room_native_size':[330,220],'pixel_scale':3,'room_size_px':[990,660],'camera':'640x480 view = 213x160 native, scrolls both ways; snap to 3 px',
 'characters':'drawn at 3x (1 character pixel = 1 room pixel)',
 'walls':[[0,0,330,78],[0,78,14,138],[133,78,212,95],[0,0,4,220],[326,0,330,220],[0,218,330,220],[212,78,330,82]],
 'props_collision':foot,
 'wall_props_collision':{'clock':[274,78,303,85],'plant_back_r':[303,80,323,91],'plant_back_l':[11,78,33,89]},
 'doors':{'to_library':{'rect':[47,72,73,86],'target':'library','spawn':'from_lobby'},
          'to_bar':{'rect':[236,70,262,88],'target':'bar','spawn':'from_lobby'}},
 'locked_stairs':{'rect':[145,94,200,101],'message':'The staircase is roped off. Not yet...'},
 'spawns':{'start':[170,215],'from_library':[60,92],'from_bar':[249,92]},
 'props':P,'overhead':['chandelier'],
 'notes':'props/*.png are cut from lobby_native.png at native_pos; draw them y-sorted with the characters by sort_y_native. The background still contains them, so nothing needs filling behind.'}
json.dump(L,open('lobby_layout.json','w'),indent=1)
bg=Image.open('lobby_native.png').convert('RGBA'); ov=Image.new('RGBA',bg.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
for r in L['walls']: d.rectangle(r,fill=(120,120,120,90),outline=(200,200,200,200))
for v in list(foot.values()):
    for r in v: d.rectangle(r,fill=(255,40,40,80),outline=(255,60,60,255))
for r in L['wall_props_collision'].values(): d.rectangle(r,fill=(255,40,40,80),outline=(255,60,60,255))
for dd in L['doors'].values(): d.rectangle(dd['rect'],fill=(60,120,255,100),outline=(80,140,255,255))
d.rectangle(L['locked_stairs']['rect'],fill=(255,220,40,90),outline=(255,220,40,255))
for x,y in L['spawns'].values(): d.rectangle((x-1,y-1,x+1,y+1),fill=(0,255,0,255))
Image.alpha_composite(bg,ov).resize((990*2//1,660*2//1),Image.NEAREST).save('lobby3_debug.png')
