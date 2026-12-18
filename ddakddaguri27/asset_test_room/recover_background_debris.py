"""Recover the non-interactive background debris sprites on a shared 4.04px grid."""
import sys
sys.dont_write_bytecode=True
from pathlib import Path
import json
from collections import deque
from PIL import Image,ImageDraw
import numpy as np
from recover_debris import boundaries

ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/'Retro-futuristic debris fragment sheet.png'
A=np.asarray(Image.open(SOURCE).convert('RGB')).astype(np.float32)
H,W=A.shape[:2]
KEY=(A[:,:,1]>A[:,:,0]+12)&(A[:,:,1]>A[:,:,2]+8)&(A[:,:,1]>A[:,:,0]*1.3)&(A[:,:,1]>A[:,:,2]*1.17)
PITCH=4.04
NAMES=['circuit_board','edge_connector_board','wire_harness','ribbon_cable','curved_pipe','valve_pipes','vent_grille','broken_fan','thermal_foil','cracked_instrument','glass_cluster','bent_bracket']
OUT=ROOT/'background_debris';OUT.mkdir(exist_ok=True)
NATIVE=OUT/'native';NATIVE.mkdir(exist_ok=True)
COMPACT=OUT/'compact';COMPACT.mkdir(exist_ok=True)
prior=json.loads((ROOT/'throwable_debris'/'manifest.json').read_text())['palette']
# The station palette is shared, with subtle purple/copper PCB and blue-gray
# glass pigments retained instead of collapsing them to metallic blue.
BASE=np.array(prior+[[75,64,98],[114,82,111],[173,123,106],[64,100,110],[91,133,143],[145,174,178]],dtype=np.int16)
# Slightly muted backdrop tone: actual alpha is binary; render opacity can be
# adjusted in game independently, and each pixel remains a fixed palette index.
DIM=np.rint(BASE*.78+np.array([41,48,60])*.12).astype(np.uint8)
INK=tuple(map(int,BASE[0]))+(255,)
def groups(a):
    m=a[...,3]>0;seen=np.zeros(m.shape,bool);parts=[]
    for y,x in zip(*np.where(m)):
        if seen[y,x]:continue
        q=deque([(int(y),int(x))]);seen[y,x]=True;part=[]
        while q:
            y0,x0=q.popleft();part.append((y0,x0))
            for dy,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
                yy,xx=y0+dy,x0+dx
                if 0<=yy<m.shape[0] and 0<=xx<m.shape[1] and not seen[yy,xx] and m[yy,xx]:
                    seen[yy,xx]=True;q.append((yy,xx))
        parts.append(part)
    return sorted(parts,key=len,reverse=True)
def separate_labels(a,labels,coverage):
    # Maintain a one-cell transparent separation between distinct source
    # fragments; when their downsampled borders touch, trim the weaker cell.
    h,w=labels.shape
    for y in range(h):
        for x in range(w):
            if labels[y,x]==0:continue
            for dy,dx in [(0,1),(1,-1),(1,0),(1,1)]:
                yy,xx=y+dy,x+dx
                if 0<=yy<h and 0<=xx<w and labels[y,x] and labels[yy,xx] and labels[y,x]!=labels[yy,xx]:
                    if coverage[y,x]<coverage[yy,xx]:
                        labels[y,x]=0;a[y,x]=0
                    else:
                        labels[yy,xx]=0;a[yy,xx]=0
    return a

def raw_extract(i):
    r,c=divmod(i,4)
    y0,y1=round(r*H/3),round((r+1)*H/3);x0,x1=round(c*W/4),round((c+1)*W/4)
    yy,xx=np.where(~KEY[y0:y1,x0:x1]);l,t,rr,b=xx.min()+x0,yy.min()+y0,xx.max()+x0+1,yy.max()+y0+1
    img=A[t:b,l:rr];key=KEY[t:b,l:rr]
    nw,nh=round((rr-l)/PITCH),round((b-t)/PITCH)
    xb=boundaries(img,1,nw);yb=boundaries(img,0,nh)
    a=np.zeros((nh,nw,4),dtype=np.uint8)
    label_grid=np.zeros((nh,nw),dtype=np.int8)
    coverage=np.zeros((nh,nw),dtype=np.float32)
    if i==10:
        dummy=np.zeros((*key.shape,4),dtype=np.uint8);dummy[~key,3]=255
        source_labels=np.zeros(key.shape,dtype=np.int8)
        for j,part in enumerate(groups(dummy)[:3],1):
            for y,x in part:source_labels[y,x]=j
    for y,(ya,y2) in enumerate(zip(yb,yb[1:])):
        for x,(xa,x2) in enumerate(zip(xb,xb[1:])):
            sub=img[ya:y2,xa:x2];fg=~key[ya:y2,xa:x2]
            # Wire strands and thin foil have much smaller coverage than the
            # solid industrial debris. Keep weak samples only if connected.
            if i==10:
                local=source_labels[ya:y2,xa:x2]
                counts=np.bincount(local.ravel(),minlength=4)[1:]
                label=int(np.argmax(counts))+1
                fg=local==label
                if fg.mean()<.46:continue
                label_grid[y,x]=label
                coverage[y,x]=fg.mean()
            elif fg.mean()<.24:continue
            mid=sub[1:-1,1:-1];mf=fg[1:-1,1:-1]
            colors=mid[mf] if mf.any() else sub[fg]
            a[y,x,:3]=np.round(np.median(colors,axis=0)).clip(0,255)
            a[y,x,3]=255 if fg.mean()>=.46 else 128
    strong=a[...,3]==255;weak=a[...,3]==128
    for _ in range(2):
        p=np.pad(strong,1)
        strong|=weak&(p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:])
    a[~strong]=0;a[strong,3]=255
    if i==10:a=separate_labels(a,label_grid,coverage)
    return a,[int(v) for v in (l,t,rr,b)]
def quantize(a,dim=False):
    a=a.copy();m=a[...,3]>=128;pix=a[m,:3].astype(np.int32)
    ids=np.argmin(((pix[:,None,:]-BASE[None,:,:])**2).sum(axis=2),axis=1)
    a[m,:3]=(DIM if dim else BASE)[ids]
    a[m,3]=255;a[~m]=0
    return a
def repair(a,glass=False):
    a=a.copy();parts=groups(a)
    repaired=0;removed=0
    # The glass tile is intentionally three separate pieces. Preserve real
    # shards and do not connect them as if they were a torn cable.
    if glass:
        for p in parts:
            if len(p)<=2:
                for y,x in p:a[y,x]=0
                removed+=len(p)
        return a,repaired,removed
    while len(parts)>1:
        main=np.asarray(parts[0]);best=None
        for part in parts[1:]:
            cand=np.asarray(part)
            dist=np.abs(main[:,None,:]-cand[None,:,:]).sum(axis=2)
            ix,jx=np.unravel_index(dist.argmin(),dist.shape)
            step=dist[ix,jx]
            if best is None or step<best[0]:best=(int(step),main[ix],cand[jx],part)
        step,p,q,part=best
        if step<=4 and len(part)>1:
            im=Image.fromarray(a,'RGBA')
            ImageDraw.Draw(im).line((int(p[1]),int(p[0]),int(q[1]),int(q[0])),fill=INK,width=1)
            a=np.array(im);repaired+=1
        else:
            for y,x in part:a[y,x]=0
            removed+=len(part)
        parts=groups(a)
    return a,repaired,removed
def downsample_glass(a,size):
    # Resample each shard independently on the shared output canvas so
    # averaging cannot weld formerly separate transparent margins together.
    h,w=size[1],size[0]
    candidates=[]
    for comp in groups(a):
        b=np.zeros_like(a)
        for y,x in comp:b[y,x]=a[y,x]
        candidates.append(np.asarray(Image.fromarray(b,'RGBA').resize(size,Image.Resampling.BOX)))
    stacks=np.stack(candidates)
    masks=stacks[...,3].astype(np.int16)
    labels=np.argmax(masks,axis=0)+1
    cover=np.max(masks,axis=0)
    labels[cover<115]=0
    out=np.zeros((h,w,4),dtype=np.uint8)
    for i,im in enumerate(candidates,1):out[labels==i]=im[labels==i]
    out[labels>0,3]=255
    return separate_labels(out,labels,cover)

def pad(im,p):
    a=Image.new('RGBA',(im.width+p*2,im.height+p*2));a.alpha_composite(im,(p,p));return a

native=[];compact=[];records=[]
for i,name in enumerate(NAMES):
    raw,bbox=raw_extract(i)
    clean=quantize(raw)
    clean,rn,dn=repair(clean,i==10)
    sp=Image.fromarray(quantize(clean,dim=True),'RGBA')
    size=(round(sp.width/2),round(sp.height/2))
    reduced=downsample_glass(clean,size) if i==10 else np.asarray(Image.fromarray(clean,'RGBA').resize(size,Image.Resampling.BOX))
    cs=quantize(reduced)
    cs,rc,dc=repair(cs,i==10)
    sm=Image.fromarray(quantize(cs,dim=True),'RGBA')
    native.append(sp);compact.append(sm)
    fname=f'{i+1:02}_{name}.png'
    pad(sp,2).save(NATIVE/fname);pad(sm,1).save(COMPACT/fname)
    rec={'id':i+1,'name':name,'source_bbox':bbox,'native_filename':'native/'+fname,'compact_filename':'compact/'+fname,'native_size':list(sp.size),'compact_size':list(sm.size),
         'native_components':[len(g) for g in groups(np.asarray(sp))],'compact_components':[len(g) for g in groups(np.asarray(sm))],
         'repaired_gaps':[rn,rc],'removed_fragments':[dn,dc]}
    records.append(rec)
def atlas(images,cell,filename,key):
    cw,ch=cell;sheet=Image.new('RGBA',(cw*4,ch*3))
    for i,im in enumerate(images):
        r,c=divmod(i,4);x=c*cw+(cw-im.width)//2;y=r*ch+(ch-im.height)//2
        sheet.alpha_composite(im,(x,y))
        records[i][key]={'frame_index':i,'cell_rect':[c*cw,r*ch,cw,ch],'content_rect':[x,y,im.width,im.height]}
    sheet.save(OUT/filename)
atlas(native,(80,60),'background_debris_native.png','native_atlas')
atlas(compact,(40,30),'background_debris_compact.png','compact_atlas')

# The glass cluster can be scattered as independent parts, too.
for variant,assets,padding in [('native',native,2),('compact',compact,1)]:
    folder=OUT/'glass_shards'/variant;folder.mkdir(parents=True,exist_ok=True)
    full=np.asarray(assets[10])
    for j,g in enumerate(groups(full),1):
        a=np.zeros_like(full)
        for y,x in g:a[y,x]=full[y,x]
        im=Image.fromarray(a,'RGBA');im=im.crop(im.getbbox());pad(im,padding).save(folder/f'glass_shard_{j}.png')

(OUT/'manifest.json').write_text(json.dumps({'source':SOURCE.name,'nominal_pitch':PITCH,'native_cell_size':[80,60],'compact_cell_size':[40,30],
     'compact_scale':.5,'palette':[list(map(int,p)) for p in DIM],'reference_palette':'throwable_debris/manifest.json plus muted PCB/glass pigments',
     'presentation':'Palette is subdued for non-interactive background decoration; alpha is binary. Glass tile intentionally comprises multiple pieces.',
     'pieces':records},indent=2),encoding='utf-8')
for variant,assets,cell,z in [('native',native,(80,60),3),('compact',compact,(40,30),5)]:
    cw,ch=cell;top=19
    canvas=Image.new('RGB',(cw*4*z,(ch*z+top)*3),(36,43,56));d=ImageDraw.Draw(canvas)
    for i,im in enumerate(assets):
        r,c=divmod(i,4);x=c*cw*z;y=r*(ch*z+top)
        d.text((x+5,y+3),f'{i+1:02}  {NAMES[i]}  {im.width} x {im.height}',fill=(225,231,241))
        zz=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST)
        canvas.paste(zz,(x+(cw*z-zz.width)//2,y+top+(ch*z-zz.height)//2),zz)
    canvas.save(OUT/(variant+'_preview.png'))
for rec in records:print(rec['name'],rec['native_size'],rec['compact_size'],rec['native_components'],rec['compact_components'],rec['repaired_gaps'],rec['removed_fragments'])
