import json, numpy as np
from PIL import Image
exec(open('mock3.py').read().split("A=bg.copy()")[0])
L=json.load(open('lobby_layout.json')); P=L['props']
sprites={n:np.array(Image.open(f'props/{n}.png').convert('RGBA')).astype(float) for n in P}
def scene(chars):
    img=bg.copy()
    items=[(d['sort_y_native'],'p',n) for n,d in P.items() if d['kind']=='ysort']+[(fy,'c',(fx,fy)) for fx,fy in chars]
    for sy,k,v in sorted(items,key=lambda t:t[0]):
        if k=='p':
            a=sprites[v]; x0,y0=P[v]['native_pos']; al=a[...,3:]/255; h,w=al.shape[:2]
            img[y0:y0+h,x0:x0+w]=img[y0:y0+h,x0:x0+w]*(1-al)+a[...,:3]*al
        else: put(img,ink,*v)
    a=sprites['chandelier']; x0,y0=P['chandelier']['native_pos']; al=a[...,3:]/255; h,w=al.shape[:2]
    img[y0:y0+h,x0:x0+w]=img[y0:y0+h,x0:x0+w]*(1-al)+a[...,:3]*al
    return img
img=scene([(170,190),(100,140),(250,112),(70,200)])
save(img,'lobby3_ysort_sofa_6x.png',170,150)
save(img,'lobby3_ysort_right_6x.png',280,140)
Image.fromarray(np.clip(img,0,255).astype(np.uint8)).resize((990,660),Image.NEAREST).save('lobby3_ysort_full_3x.png')
