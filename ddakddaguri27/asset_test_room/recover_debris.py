from PIL import Image,ImageDraw
from pathlib import Path
import numpy as np
import json
from collections import Counter
ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/'Twelve pixel-art space station debris pieces.png'
A=np.asarray(Image.open(SOURCE).convert('RGB')).astype(np.float32)
H,W=A.shape[:2]
KEY=(A[:,:,1]>A[:,:,0]+12)&(A[:,:,1]>A[:,:,2]+8)&(A[:,:,1]>A[:,:,0]*1.3)&(A[:,:,1]>A[:,:,2]*1.17)
PITCH=4.04
NAMES=['ceramic_plate','steel_bracket','bent_pipe','power_component',
       'pressure_housing','hull_fragment','instrument_casing','broken_conduit',
       'alloy_beam','energy_module','machine_block','composite_shielding']
def boundaries(a,axis,count):
    length=a.shape[axis]
    dv=np.linalg.norm(np.diff(a,axis=axis),axis=2)
    strength=np.minimum(dv,100).sum(axis=1-axis)
    strength=np.r_[0,strength,0] # boundary position between adjacent pixels
    # Nearby gradients still constitute supporting evidence.
    strength=np.maximum.reduce([strength,np.roll(strength,1)*.66,np.roll(strength,-1)*.66])
    strength=np.sqrt(strength)
    strength/=max(1,np.percentile(strength,95))
    p=length/count
    # Optimize exact cell count, regularity and high-contrast grid boundaries.
    # Restrict to a small neighborhood of the shared nominal pixel pitch.
    costs={0:(0,[])}
    for k in range(1,count+1):
        target=k*p
        next_costs={}
        positions=[length] if k==count else range(max(1,round(target-4)),min(length-1,round(target+4))+1)
        for pos in positions:
            best=None
            for prev,(score,seq) in costs.items():
                step=pos-prev
                if step<3 or step>5:continue
                score2=score+strength[pos]-.42*(step-p)**2-.035*(pos-target)**2
                if best is None or score2>best[0]:best=(score2,seq+[pos])
            if best is not None:next_costs[pos]=best
        costs=next_costs
    return [0]+costs[length][1]

def extract_all():
    raws=[];records=[]
    for i,name in enumerate(NAMES):
        r,c=divmod(i,4)
        y0,y1=round(r*H/3),round((r+1)*H/3)
        x0,x1=round(c*W/4),round((c+1)*W/4)
        yy,xx=np.where(~KEY[y0:y1,x0:x1])
        l,t,rr,b=xx.min()+x0,yy.min()+y0,xx.max()+x0+1,yy.max()+y0+1
        q=A[t:b,l:rr];key=KEY[t:b,l:rr]
        nw,nh=round((rr-l)/PITCH),round((b-t)/PITCH)
        xb=boundaries(q,1,nw);yb=boundaries(q,0,nh)
        arr=np.zeros((nh,nw,4),dtype=np.uint8)
        for y,(ya,yb_) in enumerate(zip(yb,yb[1:])):
            for x,(xa,xb_) in enumerate(zip(xb,xb[1:])):
                sub=q[ya:yb_,xa:xb_]
                m=~key[ya:yb_,xa:xb_]
                if m.mean()<.46:continue
                # Prefer inner pixels to compressed/chroma-spill edges; if
                # the center is cut by the silhouette, use foreground only.
                mid=sub[1:-1,1:-1];midm=m[1:-1,1:-1]
                samples=mid[midm] if midm.any() else sub[m]
                color=np.median(samples,axis=0)
                arr[y,x,:3]=np.round(color).clip(0,255)
                arr[y,x,3]=255
        raws.append(arr)
        records.append({'id':i+1,'name':name,'source_bbox':[int(v) for v in (l,t,rr,b)],'recovered_size':[nw,nh]})
    return raws,records
def palette_candidates(raws):
    p=np.concatenate([a[a[...,3]>0,:3] for a in raws],axis=0).astype(float)
    # Shared global palette candidates, based on all objects at recovered grid.
    sample=p.astype(np.uint8)
    q=Image.fromarray(sample.reshape(1,-1,3)).quantize(colors=28,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
    pal=np.array(q.getpalette()[:84]).reshape(-1,3)
    for _ in range(16):
        v=((p[:,None,:]-pal[None,:,:])**2).sum(axis=2).argmin(axis=1)
        pal=np.array([p[v==j].mean(axis=0) if (v==j).any() else pal[j] for j in range(len(pal))])
    v=((p[:,None,:]-pal[None,:,:])**2).sum(axis=2).argmin(axis=1)
    return [(tuple(round(x) for x in pal[j]),int(sum(v==j))) for j in np.argsort(np.bincount(v,minlength=len(pal)))[::-1]]

if __name__=='__main__':
    raws,records=extract_all()
    for rec in records:print(rec)
    print('Palette candidates:',palette_candidates(raws))
    canvas=Image.new('RGB',(80*4*3,72*3*3),(65,72,85))
    for i,a in enumerate(raws):
        im=Image.fromarray(a);zoom=im.resize((im.width*3,im.height*3),Image.Resampling.NEAREST)
        r,c=divmod(i,4);x=(80*c+(80-im.width)//2)*3;y=(72*r+(72-im.height)//2)*3
        canvas.paste(zoom,(x,y),zoom)
    canvas.save(ROOT/'debris_grid_raw_preview.png')
