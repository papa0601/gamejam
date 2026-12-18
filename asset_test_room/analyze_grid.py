from PIL import Image
import numpy as np
from collections import Counter
im=np.asarray(Image.open('Retro lunar researcher sprite.png')).astype(float)
bg=(im[:,:,1]>130)&(im[:,:,1]>im[:,:,0]*1.55)&(im[:,:,1]>im[:,:,2]*1.55)
ys,xs=np.where(~bg);print('bbox',xs.min(),ys.min(),xs.max(),ys.max())
# Difference between adjacent colors, sum on axes
for axis in [0,1]:
 d=np.linalg.norm(np.diff(im,axis=axis),axis=2)
 a=d.sum(axis=1-axis)
 # inspect most probable periodicity and phase
 for name,p in [('strong',a),('edge only',np.sum(d>40,axis=1-axis))]:
  v=p-np.mean(p); n=len(v)
  freqs=np.arange(8,17,0.025)
  z=np.array([np.abs(np.dot(v,np.exp(-2j*np.pi*np.arange(n)/f))) for f in freqs]);ix=np.argsort(z)[-8:][::-1]
  print(axis,name,[(round(freqs[i],3),round(z[i])) for i in ix])
 print('top peaks:', sorted(np.argsort(a)[-50:].tolist()))
