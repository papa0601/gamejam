"""Finalize full grapple pickup and detachable launcher/hook sprites."""
from PIL import Image,ImageDraw
from pathlib import Path
from collections import deque
import numpy as np,json
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'grappling_hook';OUT.mkdir(exist_ok=True)
# The main suit palette + muted steel reel tones + cyan status pixels.
P=np.array([
 (14,31,62),(20,38,72),(32,53,91),(49,71,113),
 (50,61,81),(76,87,101),(91,103,117),(115,122,133),
 (147,137,145),(173,166,170),(195,181,177),(186,161,153),
 (224,202,187),(243,220,200),(243,227,213),
 (158,99,68),(240,137,46),(249,186,149),
 (8,143,158),(10,201,204),(52,233,237),(130,246,244)
],dtype=np.int16)
INK=(14,31,62,255)
def quant(a):
    a=a.copy();opaque=a[...,3]>=128;rgb=a[opaque,:3].astype(np.int32)
    ids=np.argmin(((rgb[:,None,:]-P[None,:,:])**2).sum(axis=2),axis=1)
    a[opaque,:3]=P[ids];a[opaque,3]=255;a[~opaque]=0
    return Image.fromarray(a,'RGBA')
def comps(im):
    a=np.asarray(im);m=a[...,3]>0;seen=np.zeros(m.shape,bool);sizes=[]
    for y,x in zip(*np.where(m)):
        if seen[y,x]:continue
        seen[y,x]=True;todo=deque([(int(y),int(x))]);size=0
        while todo:
            r,c=todo.popleft();size+=1
            for dy,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
                rr,cc=r+dy,c+dx
                if 0<=rr<m.shape[0] and 0<=cc<m.shape[1] and m[rr,cc] and not seen[rr,cc]:
                    seen[rr,cc]=True;todo.append((rr,cc))
        sizes.append(size)
    return sorted(sizes,reverse=True)
def pad(im,n):
    a=Image.new('RGBA',(im.width+2*n,im.height+2*n))
    a.alpha_composite(im,(n,n));return a
def split(full,splitx):
    w,h=full.size
    body=full.crop((0,0,splitx,h))
    head0=full.crop((splitx,0,w,h))
    box=head0.getbbox()
    head=head0.crop(box)
    # Cap the exposed back of the independent hook. Preserve the mounted
    # full item exactly; the cap is only needed when the head flies alone.
    a=np.array(head)
    ys=np.where(a[:,0,3]>0)[0]
    for y in ys:
        a[y,0]=INK
    # Add a small reflective steel receiver at center of the cap, in the same
    # palette, so the cable attachment point has a defined silhouette.
    if len(ys)>=5:
        a[ys[len(ys)//2],0]=(91,103,117,255)
    head=Image.fromarray(a,'RGBA')
    return body,head,box
full_raw=Image.open(ROOT/'grapple_grid_raw.png').convert('RGBA')
full=quant(np.array(full_raw))
# Keep the full pickup scaled as a whole so both separated compact components
# share exactly the same grid and scale, instead of normalizing individually.
# Keep crisp dark edges at the smaller scale by sampling on the same
# discrete grid, then redraw the reel as a few intentional pixel clusters.
# This avoids the busy, blended ring texture of a plain area downsample.
compact=quant(np.array(full.resize((48,23),Image.Resampling.NEAREST)))
d=ImageDraw.Draw(compact)
ivory=(243,220,200,255)
light=(224,202,187,255)
steel=(91,103,117,255)
dark=(50,61,81,255)
mid=(76,87,101,255)
d.ellipse((10,4,28,21),fill=INK)
d.ellipse((11,5,27,20),fill=ivory)
d.ellipse((12,6,26,19),fill=INK)
d.ellipse((13,7,25,18),fill=steel)
d.ellipse((14,8,24,17),fill=dark)
d.ellipse((15,9,23,16),fill=mid)
d.ellipse((16,10,22,15),fill=dark)
# Cable reel central hub, its retaining bracket, and one bright top cluster.
d.rectangle((20,10,28,14),fill=INK)
d.rectangle((21,11,27,13),fill=ivory)
d.point((25,12),fill=dark)
d.ellipse((16,9,22,15),fill=INK)
d.ellipse((17,10,21,14),fill=light)
d.point((19,12),fill=dark)
d.point((19,10),fill=ivory)
# Tiny fasteners remain clear at 1x instead of many speckled bolts.
d.point((12,7),fill=INK)
d.point((12,19),fill=INK)

variants=[('native',full,91,2,(9,43),(91,25)),('compact',compact,37,1,(4,17),(37,10))]
records={}
for variant,item,splitx,padding,grip,muzzle in variants:
    folder=OUT/variant;folder.mkdir(exist_ok=True)
    body,head,box=split(item,splitx)
    for name,im in [('grapple_item',item),('grapple_body',body),('grapple_head',head)]:
        file=pad(im,padding);file.save(folder/(name+'.png'))
        a=np.asarray(file);opaque=a[...,3]==255
        assert set(np.unique(a[...,3]))=={0,255}
        assert {tuple(v) for v in a[opaque,:3]}<={tuple(v) for v in P}
        assert not opaque[0,:].any() and not opaque[-1,:].any() and not opaque[:,0].any() and not opaque[:,-1].any()
        assert len(comps(file))==1,(variant,name,comps(file))
        print(variant,name,'content',im.size,'file',file.size,'components',comps(file))
    head_back=(0,muzzle[1]-box[1])
    records[variant]={
        'scale_relative_to_native':item.width/full.width,
        'padding':padding,
        'item':{'filename':variant+'/grapple_item.png','content_size':list(item.size),'grip_anchor_file_px':[grip[0]+padding,grip[1]+padding]},
        'body':{'filename':variant+'/grapple_body.png','content_size':list(body.size),'grip_anchor_file_px':[grip[0]+padding,grip[1]+padding],
                'muzzle_anchor_file_px':[muzzle[0]+padding,muzzle[1]+padding]},
        'head':{'filename':variant+'/grapple_head.png','content_size':list(head.size),'tether_anchor_file_px':[head_back[0]+padding,head_back[1]+padding]},
        'head_top_left_in_full_content_px':[splitx+box[0],box[1]],
        'split_x_in_full_content_px':splitx,
        'assembled_note':'Use full item when attached. Separate projectile has a manually capped back edge, so its first column may differ from the mounted item.'
    }
    records[variant]['body']['head_content_top_left_relative_to_body_file_px']=[splitx+box[0]+padding,box[1]+padding]
    records[variant]['body']['head_file_top_left_relative_to_body_file_px']=[splitx+box[0],box[1]]
# Each anchor refers to a coordinate inside the padded PNG, not an atlas.
manifest={'source':'Lunar Rescue Grappling Hook.png','native_pitch_estimate':11.25,'orientation':'right','palette':[list(map(int,p)) for p in P],
          'variants':records}
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
# Comparison: show three assets with their sizes and a compact pickup beside actor.
bg=(52,60,73)
z=4
preview=Image.new('RGB',(800,515),bg);d=ImageDraw.Draw(preview)
for variant,item,splitx,padding,grip,muzzle in variants:
    body,head,_=split(item,splitx)
    y=22 if variant=='native' else 280
    d.text((10,y-16),f'{variant.upper()}  | full pickup, launcher body, detachable head',fill=(232,236,244))
    actual_z=3 if variant=='native' else 5
    x=12
    for label,obj in [('Pickup',item),('Body',body),('Head',head)]:
        zoom=obj.resize((obj.width*actual_z,obj.height*actual_z),Image.Resampling.NEAREST)
        # Place body and head on a separate row when the source-resolution
        # pickup is wide. Keep labels attached to each individual sprite.
        if label=='Pickup':
            xx=x; yy=y+12
        elif variant=='native':
            xx=390 if label=='Body' else 695;yy=y+12
        else:
            xx=305 if label=='Body' else 550;yy=y+12
        preview.paste(zoom,(xx,yy),zoom)
        d.text((xx,yy+zoom.height+3),f'{label} {obj.width}x{obj.height}',fill=(232,236,244))
actor=Image.open(ROOT/'researcher_idle_96.png')
scene=Image.new('RGB',(300,114),bg)
scene.paste(actor,(6,8),actor)
scene.paste(compact,(80,55),compact)
scene.paste(full,(168,30),full)
scene=scene.resize((900,342),Image.Resampling.NEAREST)
d2=ImageDraw.Draw(scene);d2.text((14,7),'Character  |  compact pickup  |  native pickup',fill=(233,237,246))
scene.save(OUT/'scale_comparison.png')
preview.save(OUT/'sprite_preview.png')
