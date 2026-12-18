from PIL import Image
from collections import Counter
import numpy as np
a=np.array(Image.open('grid_raw.png'))
p=a[:,:,:3][a[:,:,3]>0]
# kmeans via deterministic farthest point cluster center initialized by frequent quantized colors
q=Image.fromarray(p.reshape(1,-1,3)).quantize(colors=26,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
pal=np.array(q.getpalette()[:78]).reshape(-1,3)
for i in range(25):
  v=((p[:,None,:].astype(float)-pal[None,:,:])**2).sum(axis=2).argmin(axis=1)
  pal=np.array([p[v==j].mean(axis=0) if (v==j).any() else pal[j] for j in range(len(pal))])
v=((p[:,None,:].astype(float)-pal[None,:,:])**2).sum(axis=2).argmin(axis=1)
for j in np.argsort(np.bincount(v,minlength=len(pal)))[::-1]:
 print(chr(65+j), [int(v) for v in pal[j]],sum(v==j))
ids=((a[:,:,:3,None].transpose(0,1,3,2).astype(float)-pal[None,None,:,:])**2).sum(axis=3).argmin(axis=2)
print('      '+''.join(str(x//10) for x in range(54)));print('      '+''.join(str(x%10) for x in range(54)))
for y in range(41):
 print(f'{y:02}    '+''.join(chr(65+int(ids[y,x])) if a[y,x,3] else '.' for x in range(54)))
