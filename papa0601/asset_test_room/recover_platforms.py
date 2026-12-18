"""Recover six walkable wreckage platforms using the debris set's pixel scale."""
import sys
sys.dont_write_bytecode=True
from pathlib import Path
import json
from collections import deque
from PIL import Image,ImageDraw
import numpy as np
from recover_debris import boundaries
ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/'Six Floating Wreckage Platform Assets.png'
A=np.asarray(Image.open(SOURCE).convert('RGB')).astype(np.float32)
H,W=A.shape[:2]
KEY=(A[:,:,1]>A[:,:,0]+12)&(A[:,:,1]>A[:,:,2]+8)&(A[:,:,1]>A[:,:,0]*1.3)&(A[:,:,1]>A[:,:,2]*1.17)
PITCH=4.04
NAMES=['maintenance_walkway','shielding_deck','girder_truss','power_harvest_deck','corridor_floor','structural_bridge']
OUT=ROOT/'platform_debris'
OUT.mkdir(exist_ok=True)
NATIVE=OUT/'native';NATIVE.mkdir(exist_ok=True)
COMPACT=OUT/'compact';COMPACT.mkdir(exist_ok=True)
debris_manifest=json.loads((ROOT/'throwable_debris'/'manifest.json').read_text())
PALETTE=np.array(debris_manifest['palette'],dtype=np.int16)
def raw_extract(i):
    r,c=divmod(i,2)
    y0,y1=round(r*H/3),round((r+1)*H/3)
    x0,x1=round(c*W/2),round((c+1)*W/2)
    yy,xx=np.where(~KEY[y0:y1,x0:x1])
    l,t,rr,b=xx.min()+x0,yy.min()+y0,xx.max()+x0+1,yy.max()+y0+1
    img=A[t:b,l:rr];key=KEY[t:b,l:rr]
    nw,nh=round((rr-l)/PITCH),round((b-t)/PITCH)
    xb=boundaries(img,1,nw);yb=boundaries(img,0,nh)
    arr=np.zeros((nh,nw,4),dtype=np.uint8)
    coverage=np.zeros((nh,nw),dtype=np.float32)
    for y,(ya,yb_) in enumerate(zip(yb,yb[1:])):
        for x,(xa,xb_) in enumerate(zip(xb,xb[1:])):
            sub=img[ya:yb_,xa:xb_];m=~key[ya:yb_,xa:xb_]
            coverage[y,x]=m.mean()
            if m.mean()<.26:continue
            mid=sub[1:-1,1:-1];midm=m[1:-1,1:-1]
            samples=mid[midm] if midm.any() else sub[m]
            arr[y,x,:3]=np.round(np.median(samples,axis=0)).clip(0,255)
            arr[y,x,3]=255 if m.mean()>=.46 else 128
    # Recover slender hanging wires when they form a connected path to
    # foreground. Keep normal opaque cells first, then extend at most 2 steps
    # into low-coverage cells; lone green-spill pixels remain transparent.
    strong=arr[...,3]==255
    weak=arr[...,3]==128
    active=strong.copy()
    for _ in range(2):
        p=np.pad(active,1)
        neighbors=p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:]
        active |= weak&neighbors
    arr[~active]=0;arr[active,3]=255
    return arr,[int(v) for v in (l,t,rr,b)]
def parts(a):
    m=a[...,3]>0
    seen=np.zeros(m.shape,bool);groups=[]
    for y,x in zip(*np.where(m)):
        if seen[y,x]:continue
        q=deque([(int(y),int(x))]);seen[y,x]=True;group=[]
        while q:
            r,c=q.popleft();group.append((r,c))
            for dy,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
                rr,cc=r+dy,c+dx
                if 0<=rr<m.shape[0] and 0<=cc<m.shape[1] and not seen[rr,cc] and m[rr,cc]:
                    seen[rr,cc]=True;q.append((rr,cc))
        groups.append(group)
    return sorted(groups,key=len,reverse=True)
def quantize(a,drop_tiny=True):
    a=a.copy()
    m=a[...,3]>=128
    rgb=a[...,:3][m].astype(np.int32)
    ids=np.argmin(((rgb[:,None,:]-PALETTE[None,:,:])**2).sum(axis=2),axis=1)
    a[...,:3][m]=PALETTE[ids]
    a[m,3]=255;a[~m]=0
    removed=0
    if drop_tiny:
        for group in parts(a)[1:]:
            if len(group)<=2:
                for y,x in group:a[y,x]=0
                removed+=len(group)
    return a,removed
def repair_cables(im):
    # Thin hanging wires may lose a 1–4 px segment during thresholding.
    # Preserve the source dangling fragments by joining close disconnected
    # components with a deliberate dark one-pixel cable, instead of leaving
    # visibly floating specks below their intended attachment point.
    a=np.array(im)
    groups=parts(a)
    if len(groups)<=1:return im,0
    repaired=0
    while len(groups)>1:
        main=np.asarray(groups[0])
        best=None
        for group in groups[1:]:
            comp=np.asarray(group)
            distances=np.abs(main[:,None,:]-comp[None,:,:]).sum(axis=2)
            q,j=np.unravel_index(distances.argmin(),distances.shape)
            distance=distances[q,j]
            if best is None or distance<best[0]:best=(distance,main[q],comp[j],group)
        dist,p,q,group=best
        # The source contains no intentionally independent floating objects.
        # A distant minute residue is removed instead of inventing a long wire.
        if dist>5:
            for y,x in group:a[y,x]=0
        else:
            b=Image.fromarray(a,'RGBA')
            ImageDraw.Draw(b).line((int(p[1]),int(p[0]),int(q[1]),int(q[0])),fill=(14,31,62,255),width=1)
            a=np.array(b)
            repaired+=1
        groups=parts(a)
    return Image.fromarray(a,'RGBA'),repaired

def pad(im,p):
    b=Image.new('RGBA',(im.width+p*2,im.height+p*2));b.alpha_composite(im,(p,p));return b
def top_profile(im):
    a=np.asarray(im);m=a[...,3]==255
    ys=np.array([np.flatnonzero(m[:,x])[0] if m[:,x].any() else im.height for x in range(im.width)])
    return ys
def collision(im):
    # Flat center deck is identified separately from jagged decorative ends.
    # x_end is exclusive, y marks the top edge in content coordinates.
    prof=top_profile(im);w=im.width
    middle=prof[round(w*.16):round(w*.84)]
    top=int(np.argmax(np.bincount(middle)))
    # Find a longest contiguous horizontal strip with surface variation <=1
    # around the dominant central deck level; trim the broken edges.
    good=np.abs(prof-top)<=1
    lo=max(1,round(w*.06));hi=min(w-1,round(w*.94))
    good[:lo]=False;good[hi:]=False
    runs=[];start=None
    for x,v in enumerate(np.r_[good,False]):
        if v and start is None:start=x
        elif not v and start is not None:runs.append((start,x));start=None
    l,r=max(runs,key=lambda p:p[1]-p[0])
    return dict(x_start=int(l),x_end=int(r),y=top,width=int(r-l),surface_variation=int(prof[l:r].max()-prof[l:r].min()))
def normalize_deck(im):
    # Flat upper metal edge should have a single, clear collision surface.
    # The source center top plane is straight; tiny one-pixel chroma or
    # quantization irregularities are restored on the collision interval.
    a=np.array(im);col=collision(im);top=col['y'];l,r=col['x_start'],col['x_end']
    profile=top_profile(im)
    outline=(14,31,62)
    for x in range(l,r):
        p=profile[x]
        if p<top:a[p:top,x]=0
        if p>top:
            a[top:p,x,:3]=outline;a[top:p,x,3]=255
    return Image.fromarray(a,'RGBA')
def make():
    native=[];compact=[];records=[]
    for i,name in enumerate(NAMES):
        raw,bbox=raw_extract(i)
        arr,removed=quantize(raw)
        im=normalize_deck(Image.fromarray(arr,'RGBA'))
        im,rep_native=repair_cables(im)
        nw,nh=im.size
        small0=im.resize((round(nw*.5),round(nh*.5)),Image.Resampling.BOX)
        small,removed_s=quantize(np.asarray(small0))
        sm=normalize_deck(Image.fromarray(small,'RGBA'))
        sm,rep_small=repair_cables(sm)
        native.append(im);compact.append(sm)
        ncol=collision(im);scol=collision(sm)
        fname=f'{i+1:02d}_{name}.png'
        pad(im,2).save(NATIVE/fname);pad(sm,1).save(COMPACT/fname)
        rec={'id':i+1,'name':name,'category':['short','medium','long'][i//2],
             'source_bbox':bbox,'native_filename':'native/'+fname,'compact_filename':'compact/'+fname,
             'native_size':list(im.size),'compact_size':list(sm.size),
             'native_content_collision':ncol,'compact_content_collision':scol,
             'native_file_collision':{**ncol,'x_start':ncol['x_start']+2,'x_end':ncol['x_end']+2,'y':ncol['y']+2},
             'compact_file_collision':{**scol,'x_start':scol['x_start']+1,'x_end':scol['x_end']+1,'y':scol['y']+1},
             'native_components':[len(g) for g in parts(np.asarray(im))],
             'compact_components':[len(g) for g in parts(np.asarray(sm))],
             'removed_small_fragments':[removed,removed_s],'repaired_cables':[rep_native,rep_small]}
        records.append(rec)
    return native,compact,records

def atlas(images,records,cell,align,name,key):
    cw,ch=cell;sheet=Image.new('RGBA',(cw*2,ch*3))
    for i,im in enumerate(images):
        r,c=divmod(i,2);col=collision(im)
        x=c*cw+(cw-im.width)//2;y=r*ch+align-col['y']
        assert y>=r*ch and y+im.height<=(r+1)*ch,(i,y,im.height,ch)
        sheet.alpha_composite(im,(x,y))
        records[i][key]={'frame_index':i,'cell_rect':[c*cw,r*ch,cw,ch],
                         'content_rect':[x,y,im.width,im.height],
                         'collision_in_cell':{'x_start':x+col['x_start']-c*cw,'x_end':x+col['x_end']-c*cw,'y':align,'width':col['width']},
                         'collision_in_atlas':{'x_start':x+col['x_start'],'x_end':x+col['x_end'],'y':r*ch+align,'width':col['width']}}
    sheet.save(OUT/name)

def preview(images,records,variant,cell):
    z=3 if variant=='native' else 5
    cw,ch=cell; header=20
    out=Image.new('RGB',(cw*2*z,(ch*z+header)*3),(52,60,73));d=ImageDraw.Draw(out)
    for i,im in enumerate(images):
        r,c=divmod(i,2);x0=c*cw*z;y0=r*(ch*z+header)
        x=x0+(cw-im.width)*z//2;y=y0+header+(ch-im.height)*z//2
        zoom=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST)
        out.paste(zoom,(x,y),zoom)
        col=records[i][variant+'_content_collision']
        d.text((x0+5,y0+4),f"{i+1:02d}  {NAMES[i]}  {im.width} x {im.height}  |  usable: {col['width']} px",fill=(230,234,243))
        # Separate collision guide, 2 px above the sprite's actual top row.
        gy=y+col['y']*z-2
        d.line((x+col['x_start']*z,gy,x+col['x_end']*z-1,gy),fill=(92,225,228),width=1)
    out.save(OUT/(variant+'_preview.png'))

native,compact,records=make()
atlas(native,records,(192,48),4,'platform_debris_native.png','native_atlas')
atlas(compact,records,(96,24),2,'platform_debris_compact.png','compact_atlas')
manifest={'source':SOURCE.name,'nominal_pitch':PITCH,'palette_source':'throwable_debris/manifest.json',
          'native_cell_size':[192,48],'compact_cell_size':[96,24],'compact_scale':.5,
          'index_order':'left to right, top to bottom, zero-based','collision_description':'Recommended horizontal one-way platform edge; x_start inclusive, x_end exclusive. Coordinates are relative to indicated content, padded PNG, or atlas cell.',
          'pieces':records}
(OUT/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
preview(native,records,'native',(192,48))
preview(compact,records,'compact',(96,24))
# Comparison with actor at the same pixel scale.
actor=Image.open(ROOT/'researcher_idle_96.png').convert('RGBA')
z=3;comp=Image.new('RGB',(200*3*z,150*2*z+48),(52,60,73));d=ImageDraw.Draw(comp)
for r,group in enumerate([native,compact]):
    y=r*(150*z+24)
    d.text((8,y+4),['Native grid','0.5x compact scale'][r],fill=(232,236,244))
    for c,i in enumerate([0,2,4]):
        im=group[i];col=collision(im)
        x=c*200*z+(200-im.width)*z//2;ground=y+24+101*z
        zz=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST)
        comp.paste(zz,(x,ground-col['y']*z),zz)
        aa=actor.resize((actor.width*z,actor.height*z),Image.Resampling.NEAREST)
        comp.paste(aa,(c*200*z+(200-actor.width)*z//2,ground-95*z),aa)
comp.save(OUT/'scale_comparison.png')
for rec in records:print(rec['name'],rec['native_size'],rec['compact_size'],rec['native_content_collision'],rec['compact_content_collision'],rec['native_components'],rec['compact_components'])
