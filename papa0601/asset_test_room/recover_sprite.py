from PIL import Image
import numpy as np
from pathlib import Path
from collections import Counter

HERE=Path(__file__).resolve().parent
im=np.asarray(Image.open(HERE/'Retro lunar researcher sprite.png').convert('RGB')).astype(np.float32)
bg=(im[:,:,1]>135)&(im[:,:,1]>im[:,:,0]*1.5)&(im[:,:,1]>im[:,:,2]*1.5)
ys,xs=np.where(~bg);x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
def boundaries(axis,lo,hi,count):
    d=np.linalg.norm(np.diff(im,axis=axis),axis=2)
    strength=(d.clip(0,100)).sum(axis=1-axis)
    strength=np.r_[0,strength,0]
    strength=np.maximum.reduce([strength,np.roll(strength,1)*.92,np.roll(strength,-1)*.92])
    strength=np.sqrt(strength)
    strength/=np.percentile(strength[lo:hi],95)
    pitch=(hi-lo)/count
    costs={lo:(0,[])}
    for k in range(1,count+1):
        next_costs={}
        for pos in ([hi] if k==count else range(max(lo+1,round(lo+k*pitch-15)),min(hi,round(lo+k*pitch+15))+1)):
            best=None
            for prev,(score,seq) in costs.items():
                length=pos-prev
                if not 8<=length<=16:continue
                s=score+strength[pos]-.12*(length-pitch)**2-.0007*(pos-(lo+k*pitch))**2
                if best is None or s>best[0]:best=(s,seq+[pos])
            if best:next_costs[pos]=best
        costs=next_costs
    return np.array([lo]+costs[hi][1])
xb=boundaries(1,x0,x1,54)
yb=boundaries(0,y0,y1,94)
print(xb.tolist(),yb.tolist())
arr=np.zeros((len(yb)-1,len(xb)-1,4),dtype=np.uint8)
for row,(a,b) in enumerate(zip(yb,yb[1:])):
    for col,(c,d) in enumerate(zip(xb,xb[1:])):
        sa,sb=a+int((b-a)*.2),b-int((b-a)*.2)
        sc,sd=c+int((d-c)*.2),d-int((d-c)*.2)
        sub=im[sa:sb,sc:sd]
        non=~bg[sa:sb,sc:sd]
        if non.mean()<.5:continue
        arr[row,col,:3]=np.median(sub[non],axis=0)
        arr[row,col,3]=255
Image.fromarray(arr).save(HERE/'grid_raw.png')
p=Image.fromarray(arr).resize((54*10,94*10),Image.Resampling.NEAREST)
p.save(HERE/'grid_preview.png')
