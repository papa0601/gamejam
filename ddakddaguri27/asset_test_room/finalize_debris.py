"""Final shared-palette throwable-debris sprites, preserving scale across pieces."""
import sys
sys.dont_write_bytecode=True
from pathlib import Path
from collections import deque
from PIL import Image,ImageDraw
import numpy as np,json
from recover_debris import ROOT,NAMES,extract_all,palette_candidates,PITCH

OUT=ROOT/'throwable_debris'
NATIVE=OUT/'native'
COMPACT=OUT/'compact'
NATIVE.mkdir(parents=True,exist_ok=True)
COMPACT.mkdir(parents=True,exist_ok=True)
# Shared, deliberate palette: dark navy outline matching the astronaut,
# cool alloy and muted charcoal, cream shielding, warm emissive accents.
PALETTE=np.array([
 (14,31,62),(25,31,48),(43,38,54),(55,51,66),(74,60,68),(98,87,93),
 (118,102,102),(127,115,128),(147,137,145),(173,166,170),
 (60,81,106),(91,109,131),(105,132,157),(138,153,169),
 (158,137,130),(186,161,153),(195,181,177),(224,202,187),(243,220,200),(243,227,213),
 (158,99,68),(171,82,47),(240,137,46),(244,167,55),(255,213,101),(249,186,149)
],dtype=np.int16)
def connected(arr):
    m=arr[...,3]>0
    seen=np.zeros(m.shape,bool)
    parts=[]
    for y,x in zip(*np.where(m)):
        if seen[y,x]:continue
        seen[y,x]=True;q=deque([(int(y),int(x))]);pts=[]
        while q:
            r,c=q.popleft();pts.append((r,c))
            for dy,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
                rr,cc=r+dy,c+dx
                if 0<=rr<m.shape[0] and 0<=cc<m.shape[1] and not seen[rr,cc] and m[rr,cc]:
                    seen[rr,cc]=True;q.append((rr,cc))
        parts.append(pts)
    return sorted(parts,key=len,reverse=True)
def quantize(arr):
    a=arr.copy()
    m=a[...,3]>=128
    rgb=a[...,:3][m].astype(np.int32)
    # no dithering: each native pixel takes exactly one palette color
    ids=np.argmin(((rgb[:,None,:]-PALETTE[None,:,:])**2).sum(axis=2),axis=1)
    a[...,:3][m]=PALETTE[ids]
    a[m,3]=255;a[~m]=0
    parts=connected(a)
    # Remove only detached tiny compression residues, never remove meaningful
    # connected cables, broken corners, or larger visible fragments.
    removed=0
    for comp in parts[1:]:
        if len(comp)<=2:
            for y,x in comp:a[y,x]=0
            removed+=len(comp)
    return a,removed

def pad_image(sprite,pad):
    w,h=sprite.size
    im=Image.new('RGBA',(w+pad*2,h+pad*2))
    im.alpha_composite(sprite,(pad,pad))
    return im

raws,recs=extract_all()
sprites=[]
half=[]
for i,a in enumerate(raws):
    arr,removed=quantize(a)
    sp=Image.fromarray(arr,'RGBA')
    w,h=sp.size
    # A second optional shared 0.5x scale, rather than per-object normalization.
    small=sp.resize((round(w*.5),round(h*.5)),Image.Resampling.BOX)
    shrunk,removed_small=quantize(np.asarray(small))
    sm=Image.fromarray(shrunk,'RGBA')
    sprites.append(sp);half.append(sm)
    filename=f'{i+1:02d}_{NAMES[i]}.png'
    pad_image(sp,2).save(NATIVE/filename)
    pad_image(sm,1).save(COMPACT/filename)
    recs[i].update(category=['small','medium','large'][i//4],
                   native_filename='native/'+filename,compact_filename='compact/'+filename,
                   native_size=list(sp.size),compact_size=list(sm.size),
                   native_opaque_pixels=int((arr[...,3]>0).sum()),
                   native_components=[len(c) for c in connected(arr)],
                   compact_components=[len(c) for c in connected(shrunk)],
                   removed_isolated_pixels=[removed,removed_small])

def atlas(images,cell,filename,key):
    cw,ch=cell
    sheet=Image.new('RGBA',(cw*4,ch*3))
    for i,im in enumerate(images):
        r,c=divmod(i,4)
        x=c*cw+(cw-im.width)//2;y=r*ch+(ch-im.height)//2
        sheet.alpha_composite(im,(x,y))
        recs[i][key]={'frame_index':i,'cell_rect':[c*cw,r*ch,cw,ch],
                      'content_rect':[x,y,im.width,im.height],
                      'origin_in_cell':[cw/2,ch/2]}
    sheet.save(OUT/filename)
    return sheet
atlas(sprites,(80,72),'throwable_debris_native.png','native_atlas')
atlas(half,(40,36),'throwable_debris_compact.png','compact_atlas')
manifest={'source': 'Twelve pixel-art space station debris pieces.png',
          'recovered_pitch':PITCH,'native_cell_size':[80,72],
          'compact_cell_size':[40,36],'compact_scale':.5,
          'palette':[list(map(int,c)) for c in PALETTE],
          'index_order':'left to right, top to bottom, zero-based',
          'size_notes':'Sizes preserve common source scale; no per-piece normalization. Mass/category metadata is visual only; gameplay mass not assigned.',
          'pieces':recs}
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')

# Review individual asset dimensions and compare relative sizes against the actor.
background=(52,60,73);zoom=3
preview=Image.new('RGB',(80*4*zoom, (72*zoom+22)*3),background)
d=ImageDraw.Draw(preview)
for i,sp in enumerate(sprites):
    r,c=divmod(i,4)
    x=c*80*zoom;y=r*(72*zoom+22)
    d.text((x+7,y+3),f'{i+1:02d} {NAMES[i]}  {sp.width} x {sp.height}',fill=(228,232,239))
    big=sp.resize((sp.width*zoom,sp.height*zoom),Image.Resampling.NEAREST)
    preview.paste(big,(x+(80*zoom-big.width)//2,y+22+(72*zoom-big.height)//2),big)
preview.save(OUT/'native_preview.png')

actor=Image.open(ROOT/'researcher_idle_96.png').convert('RGBA')
comp=Image.new('RGB',(80*5*zoom,106*zoom*2+48),background)
d=ImageDraw.Draw(comp)
for r,(name,items) in enumerate([('Native grid',sprites),('0.5x compact scale',half)]):
    y=r*(106*zoom+24)
    d.text((10,y+4),name,fill=(228,232,239))
    for c,im in enumerate([actor,items[0],items[3],items[5],items[10]]):
        x=c*80*zoom
        big=im.resize((im.width*zoom,im.height*zoom),Image.Resampling.NEAREST)
        comp.paste(big,(x+(80*zoom-big.width)//2,y+24+(106*zoom-big.height)//2),big)
comp.save(OUT/'scale_comparison.png')

for rec in recs:
    print(rec['id'],rec['name'],rec['native_size'],rec['compact_size'],rec['native_components'],rec['compact_components'],rec['removed_isolated_pixels'])
