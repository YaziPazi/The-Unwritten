import cv2, numpy as np, json
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
S=0.458
hi=cv2.imread('/home/claude/art/rooms/lobby640/lobby_base_720.png')
nat=np.array(Image.open('lobby_native.png').convert('RGB')); NH,NW=nat.shape[:2]
GRAB={'armchair_l':(244,256,320,352),'armchair_r':(428,256,504,352),
      'tea_table':(328,316,414,386),'sofa':(284,372,456,454),'chandelier':(318,206,432,296)}
POLY={'trolley':[(31,129),(40,131),(48,137),(49,177),(15,177),(15,145),(20,137),(26,131)],'reception':[(274,100),(330,100),(330,190),(264,190),(258,184),(254,135),(258,124),(272,124)],
      'armchair_l':[(116,119),(140,119),(146,128),(149,148),(147,158),(118,158),(113,140),(112,126)],
      'armchair_r':[(208,119),(231,119),(235,128),(234,148),(230,158),(205,158),(202,145),(204,128)],
      'desk_left':[(22,100),(30,100),(31,96),(34,96),(35,100),(59,100),(60,97),(63,97),(64,100),(67,101),(67,123),(22,123)],
      'lamp_desk':[(70,95),(80,95),(80,104),(77,105),(77,124),(80,127),(70,127),(73,124),(73,105),(70,104)],
      'plant_fire':[(80,75),(92,75),(95,84),(91,96),(82,96),(78,84)],
      'plant_bl':[(4,176),(16,176),(22,184),(21,198),(16,208),(5,208),(1,198),(2,184)]}
masks={}
for n,(x0,y0,x1,y1) in GRAB.items():
    m=np.zeros(hi.shape[:2],np.uint8); bgd=np.zeros((1,65)); fgd=np.zeros((1,65))
    cv2.grabCut(hi,m,(x0,y0,x1-x0,min(y1,hi.shape[0]-2)-y0),bgd,fgd,6,cv2.GC_INIT_WITH_RECT)
    fg=np.where((m==1)|(m==3),1.0,0.0).astype(np.float32)
    nm=cv2.resize(fg,(NW,NH),interpolation=cv2.INTER_AREA)>0.5
    box=np.zeros_like(nm); box[int(y0*S):int(np.ceil(y1*S)),int(x0*S):int(np.ceil(x1*S))]=True
    nm&=box; nm=ndi.binary_fill_holes(nm)
    lab,k=ndi.label(nm)
    if k>1:
        sz=ndi.sum(nm,lab,range(1,k+1)); nm=lab==(np.argmax(sz)+1)
    masks[n]=nm
CLIP={}
for n,poly in CLIP.items():
    im=Image.new('L',(NW,NH),0); ImageDraw.Draw(im).polygon(poly,fill=255,outline=255); masks[n]&=np.array(im)>0
for n,poly in POLY.items():
    im=Image.new('L',(NW,NH),0); ImageDraw.Draw(im).polygon(poly,fill=255,outline=255)
    pm=np.array(im)>0
    masks[n]=(masks[n]|pm) if n in masks else pm
out={}; tiles=[]
for n,m in masks.items():
    ys,xs=np.where(m); X0,Y0,X1,Y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1
    rgba=np.zeros((Y1-Y0,X1-X0,4),np.uint8); rgba[...,:3]=nat[Y0:Y1,X0:X1]; rgba[...,3]=m[Y0:Y1,X0:X1]*255
    Image.fromarray(rgba).save(f'props/{n}.png')
    out[n]={'native_pos':[int(X0),int(Y0)],'size':[int(X1-X0),int(Y1-Y0)],'sort_y_native':int(Y1-1),
            'kind':'overhead' if n=='chandelier' else 'ysort'}
    t=Image.new('RGBA',(X1-X0,Y1-Y0),(255,0,255,255)); t.alpha_composite(Image.fromarray(rgba)); tiles.append(t.resize(((X1-X0)*5,(Y1-Y0)*5),Image.NEAREST))
json.dump(out,open('props/props.json','w'),indent=1)
rows=[tiles[:6],tiles[6:]]
sheet=Image.new('RGB',(max(sum(t.width+6 for t in r) for r in rows),sum(max(t.height for t in r)+6 for r in rows)),(30,30,30)); y=0
for r in rows:
    x=0
    for t in r: sheet.paste(t,(x,y)); x+=t.width+6
    y+=max(t.height for t in r)+6
sheet.save('props_sheet.png')
