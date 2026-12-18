from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
from collections import Counter

HERE=Path(__file__).resolve().parent
a=np.asarray(Image.open(HERE/'grid_raw.png').convert('RGBA')).copy()
# The visor is repainted at native pixel resolution; this is not generative.
# Interior spans, excluding the original dark outline and helmet rim.
vis=np.zeros(a.shape[:2],dtype=bool)
spans=[
 (33,44),(31,45),(29,47),(28,49),(26,50),(25,50),(24,51),
 (23,51),(23,51),(22,51),(22,52),(21,52),(21,52),(21,52),
 (21,52),(21,52),(21,52),(21,52),(21,51),(21,51),(21,51),
 (22,50),(23,50),(24,49),(25,49),(26,47),(28,45),(31,39)
]
for y,(l,r) in enumerate(spans,8):
    vis[y,l:r+1]=True
original=a.copy()
a[vis,:3]=(20,38,72)
def cluster(points,rgb):
    mask=Image.new('L',(a.shape[1],a.shape[0]),0)
    ImageDraw.Draw(mask).polygon(points,fill=255)
    a[vis & (np.asarray(mask)>0),:3]=rgb
# Concave-shaped bands give the glass its curvature without obscuring the
# astronaut with features that might look like a face or hair.
cluster([(24,16),(27,11),(34,8),(45,7),(50,11),(53,18),(53,26),
         (50,30),(46,34),(39,35),(44,31),(47,27),(48,21),
         (47,16),(43,12),(36,11),(30,12)], (24,52,94))
cluster([(27,12),(33,8),(45,7),(50,11),(53,18),(53,26),
         (50,30),(46,34),(43,34),(47,30),(49,26),(50,20),
         (48,15),(44,11),(36,10),(31,11)], (24,64,123))
cluster([(48,13),(51,15),(53,19),(53,26),(50,30),(47,32),
         (49,27),(51,23),(51,18)], (59,107,171))
# Recover the angular white reflection from the original glass.
bright=(original[:,:,0]>178)&(original[:,:,1]>200)&(original[:,:,2]>215)
a[vis & bright,:3]=(217,232,247)
# Hand-picked fixed palette: no dithering, no gradients or blended alpha.
palette=np.array([
    (14,31,62),(20,38,72),(24,52,94),(32,53,91),(49,71,113),
    (24,64,123),(59,107,171),(217,232,247),
    (243,220,200),(224,202,187),(195,181,177),(173,166,170),
    (147,137,145),(127,115,128),(186,161,153),
    (240,137,46),(249,186,149),(158,99,68),
],dtype=np.int16)
def quantize(arr):
    out=arr.copy()
    opaque=out[:,:,3]>=128
    rgb=out[:,:,:3][opaque].astype(np.int32)
    ids=np.argmin(((rgb[:,None,:]-palette[None,:,:])**2).sum(axis=2),axis=1)
    out[:,:,:3][opaque]=palette[ids]
    out[~opaque]=0
    out[:,:,3][opaque]=255
    return out
a=quantize(a)
sprite=Image.fromarray(a,'RGBA')
native=Image.new('RGBA',(64,96))
native.alpha_composite(sprite,(5,1))
native.save(HERE/'researcher_idle_96.png')
# 64-square alternative: area resampling in premultiplied-alpha, snap each
# new sample back to our discrete palette, and threshold alpha.
compact=sprite.resize((36,62),Image.Resampling.BOX)
compact=Image.fromarray(quantize(np.asarray(compact).copy()),'RGBA')
small=Image.new('RGBA',(64,64))
small.alpha_composite(compact,(14,1))
small.save(HERE/'researcher_idle_64.png')
# Show both native canvases on a simple neutral backing at integer zoom.
scale=7
preview=Image.new('RGB',(64*scale*2+36,96*scale+60),(27,32,43))
d=ImageDraw.Draw(preview)
for i,(sp,title) in enumerate([(native,'64 x 96 - recovered grid'),(small,'64 x 64 - compact')]):
    x=i*(64*scale+18)
    zoom=sp.resize((sp.width*scale,sp.height*scale),Image.Resampling.NEAREST)
    y=40+(96-sp.height)*scale
    d.text((x+12,12),title,fill=(230,235,244))
    preview.paste(zoom,(x,y),zoom)
preview.save(HERE/'researcher_idle_comparison.png')
print('Palette:',len(Counter(map(tuple,a[a[:,:,3]>0,:3]))),'opaque colors')
print('Alpha:',np.unique(a[:,:,3]).tolist())
