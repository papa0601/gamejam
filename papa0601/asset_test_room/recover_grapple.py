from PIL import Image,ImageDraw
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parent
src=ROOT/'Lunar Rescue Grappling Hook.png'
a=np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
key=(a[:,:,1]>a[:,:,0]+12)&(a[:,:,1]>a[:,:,2]+8)&(a[:,:,1]>a[:,:,0]*1.3)&(a[:,:,1]>a[:,:,2]*1.17)
yy,xx=np.where(~key);l,t,r,b=xx.min(),yy.min(),xx.max()+1,yy.max()+1
q=a[t:b,l:r];k=key[t:b,l:r]
pitch=11.25
nw,nh=round((r-l)/pitch),round((b-t)/pitch)
def boundaries(img,axis,count):
    length=img.shape[axis];d=np.linalg.norm(np.diff(img,axis=axis),axis=2)
    s=np.r_[0,d.clip(0,100).sum(axis=1-axis),0]
    s=np.maximum.reduce([s,np.roll(s,1)*.88,np.roll(s,-1)*.88]);s=np.sqrt(s)
    s/=max(1,np.percentile(s,95))
    p=length/count;cost={0:(0,[])}
    for j in range(1,count+1):
        target=j*p;next_cost={}
        for pos in ([length] if j==count else range(max(1,round(target-10)),min(length-1,round(target+10))+1)):
            best=None
            for prev,(score,path) in cost.items():
                step=pos-prev
                if not 7<=step<=16:continue
                v=score+s[pos]-.12*(step-p)**2-.005*(pos-target)**2
                if best is None or v>best[0]:best=(v,path+[pos])
            if best:next_cost[pos]=best
        cost=next_cost
    return [0]+cost[length][1]
xb=boundaries(q,1,nw);yb=boundaries(q,0,nh)
arr=np.zeros((nh,nw,4),dtype=np.uint8)
for y,(ya,y2) in enumerate(zip(yb,yb[1:])):
    for x,(xa,x2) in enumerate(zip(xb,xb[1:])):
        sub=q[ya:y2,xa:x2];fg=~k[ya:y2,xa:x2]
        if fg.mean()<.45:continue
        ya2,xa2=round((y2-ya)*.22),round((x2-xa)*.22)
        mid=sub[ya2:len(sub)-ya2,xa2:sub.shape[1]-xa2];midfg=fg[ya2:len(sub)-ya2,xa2:sub.shape[1]-xa2]
        pix=mid[midfg] if midfg.any() else sub[fg]
        arr[y,x,:3]=np.round(np.median(pix,axis=0)).clip(0,255);arr[y,x,3]=255
print('native size',nw,nh,'x boundaries near joint:',[(i,int(l+v)) for i,v in enumerate(xb) if 1020<l+v<1370])
im=Image.fromarray(arr)
im.save(ROOT/'grapple_grid_raw.png')
z=8
out=Image.new('RGB',(nw*z+34,nh*z+30),(65,72,85))
zoom=im.resize((nw*z,nh*z),Image.Resampling.NEAREST);out.paste(zoom,(28,24),zoom)
d=ImageDraw.Draw(out)
for x in range(0,nw,5):
    d.line((28+x*z,24,28+x*z,24+nh*z),fill=(110,117,130),width=1);d.text((28+x*z,5),str(x),fill='white')
for y in range(0,nh,5):
    d.line((28,24+y*z,28+nw*z,24+y*z),fill=(110,117,130),width=1);d.text((3,24+y*z),str(y),fill='white')
out.save(ROOT/'grapple_grid_preview.png')
