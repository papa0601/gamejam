"""Pixel-perfect Penrose jump VFX sprites. All source coordinates are native pixels."""
from PIL import Image,ImageDraw
import math
import numpy as np
from pathlib import Path

ROOT=Path(__file__).resolve().parent
EMPTY=(0,0,0,0)
# The suit's warm orange/cool blue tones, plus small brighter VFX accents.
# Effects have an independent palette; no modification to the actor textures.
WARM=((255,233,194,255),(249,186,149,255),(240,137,46,255),(158,99,68,255))
COOL=((217,232,247,255),(132,172,229,255),(59,107,171,255),(24,64,123,255))
DARK=((163,157,207,255),(104,97,147,255),(57,55,95,255),(20,38,72,255))
def blank(w,h):return Image.new('RGBA',(w,h),EMPTY)
def dot(im,x,y,c): im.putpixel((x,y),c)
def points(d, pts, color): d.polygon(pts,fill=color)
def particle(index,colors):
    im=blank(16,16);d=ImageDraw.Draw(im)
    hi,mid,base,shadow=colors
    if index==0:
        d.rectangle((7,7,8,8),fill=base)
        dot(im,7,7,hi)
    elif index==1:
        points(d,[(7,5),(9,7),(9,8),(7,10),(5,8),(5,7)],base)
        points(d,[(7,6),(8,7),(7,9),(6,8)],mid)
        dot(im,7,7,hi)
    elif index==2:
        # Four point spark with thin rays and a 3-by-3 bright center.
        points(d,[(7,1),(8,5),(10,7),(14,8),(10,9),(8,11),(7,14),(6,11),(4,9),(1,8),(4,7),(6,5)],base)
        d.line((7,3,7,12),fill=mid)
        d.line((3,8,12,8),fill=mid)
        d.rectangle((6,7,8,9),fill=hi)
    elif index==3:
        # Asymmetric energy shard, pointed upper-right.
        points(d,[(3,12),(5,7),(12,3),(11,7),(8,13),(5,14)],shadow)
        points(d,[(4,11),(6,7),(11,4),(10,8),(7,12),(5,13)],base)
        points(d,[(6,9),(10,5),(9,8),(7,11),(5,12)],mid)
        dot(im,10,5,hi)
    elif index==4:
        # Long motion streak: tail fades by narrowing into isolated pixels.
        points(d,[(1,13),(5,8),(12,2),(14,2),(13,5),(7,10),(4,12)],base)
        points(d,[(5,9),(12,3),(13,3),(12,5),(7,9)],mid)
        d.line((9,7,13,3),fill=hi)
        dot(im,1,14,shadow)
    elif index==5:
        # Broken fragment; sparse asymmetry reads as debris.
        points(d,[(6,4),(11,6),(12,10),(8,12),(4,9),(4,6)],shadow)
        points(d,[(6,5),(10,6),(10,9),(7,10),(5,8)],base)
        d.line((6,5,9,6),fill=mid)
        dot(im,6,6,hi)
        dot(im,12,4,mid);dot(im,3,12,base)
    return im

particles=blank(96,48)
for r,palette in enumerate((WARM,COOL,DARK)):
    for i in range(6):
        particles.alpha_composite(particle(i,palette),(i*16,r*16))
particles.save(ROOT/'penrose_particles.png')

def ellipse_pixels(rx,ry,start,span,thickness,col,highlight=None,drop=0):
    """A clean broken ellipse arc; one-pixel samples, binary transparency."""
    im=blank(48,48)
    cx=cy=23.5
    for y in range(48):
        for x in range(48):
            dx=x-cx;dy=y-cy
            q=math.hypot(dx/rx,dy/ry);a=math.degrees(math.atan2(dy/ry,dx/rx))%360
            rel=(a-start)%360
            if rel>span:continue
            distance=abs(q-1)*min(rx,ry)
            if distance>thickness/2:continue
            # Diminishing shockwave dissolves as intentional pixel gaps.
            if drop and (int(rel/8)+int(x/4)+int(y/3))%(drop+3)<drop:continue
            color=col
            if highlight and (rel>span*.65 or (distance<.25 and thickness>2)):
                color=highlight
            dot(im,x,y,color)
    return im
def charge(i):
    # A warm energy branch and a dim blue-violet counter-branch orbit.
    im=blank(48,48)
    a=i*60-42
    im.alpha_composite(ellipse_pixels(19,11,a,154,2.1,WARM[2],WARM[0]))
    im.alpha_composite(ellipse_pixels(19,11,a+180,136,1.5,COOL[2],COOL[1]))
    im.alpha_composite(ellipse_pixels(14,8,a+75,78,1.4,DARK[1],DARK[0]))
    # Condensing motes lead the two arcs.
    for phase,radius,col in [(a+166,20,WARM[0]),(a+326,20,COOL[1])]:
        rad=math.radians(phase)
        x=round(23.5+radius*math.cos(rad));y=round(23.5+11*math.sin(rad))
        if 1<=x<47 and 1<=y<47:ImageDraw.Draw(im).rectangle((x,y,x+1,y+1),fill=col)
    return im
def burst(i):
    # Expanding broken shockwave; progressively thinner and lower contrast.
    rx=[6,9,13,17,20,22][i]
    ry=[4,6,8,10,12,13][i]
    thick=[3.4,3,2.7,2.0,1.5,1][i]
    col=[WARM[1],WARM[2],WARM[2],WARM[2],WARM[3],WARM[3]][i]
    hi=[WARM[0],WARM[0],WARM[1],WARM[1],None,None][i]
    im=blank(48,48)
    im.alpha_composite(ellipse_pixels(rx,ry,-10+i*7,153,thick,col,hi,max(0,i-3)))
    im.alpha_composite(ellipse_pixels(rx,ry,180+i*7,163,thick,col,hi,max(0,i-3)))
    # First three frames have a second, cold recoil branch.
    if i<3:
        im.alpha_composite(ellipse_pixels(rx+2,ry+2,188,70,1.4,COOL[2],COOL[0]))
    return im
rings=blank(48*6,48*2)
for i in range(6):
    rings.alpha_composite(charge(i),(i*48,0))
    rings.alpha_composite(burst(i),(i*48,48))
rings.save(ROOT/'penrose_rings.png')

# A compact, aligned integer-scale inspection grid.
scale=3
cell=48*scale
preview=Image.new('RGB',(cell*6+20,560),(37,43,55))
d=ImageDraw.Draw(preview)
d.text((10,8),'Particles  |  warm / cool / dim extraction  |  16 x 16',fill=(239,240,244))
for r in range(3):
    for i in range(6):
        x=10+i*cell
        y=26+r*56
        tile=particles.crop((16*i,16*r,16*(i+1),16*(r+1))).resize((48,48),Image.Resampling.NEAREST)
        d.rectangle((x,y,x+cell-1,y+55),outline=(67,75,90))
        preview.paste(tile,(x+(cell-48)//2,y+4),tile)
d.text((10,209),'Charge orbit  |  6 rotating frames (48 x 48)',fill=(239,240,244))
d.text((10,379),'Burst shockwave  |  6 expanding frames (48 x 48)',fill=(239,240,244))
for r,y in [(0,227),(1,397)]:
    for i in range(6):
        x=i*cell+10
        tile=rings.crop((48*i,48*r,48*(i+1),48*(r+1))).resize((cell,cell),Image.Resampling.NEAREST)
        d.rectangle((x,y,x+cell-1,y+cell-1),outline=(67,75,90))
        preview.paste(tile,(x,y),tile)
preview.save(ROOT/'penrose_vfx_preview.png')

# In-context mock-up, not part of the actual game: charge, launch, and ascent.
jump=Image.open(ROOT/'researcher_jump_sheet.png')
def actor(index):return jump.crop((index*64,0,(index+1)*64,96))
def stamp(im,part,pos,size=None):
    if size:part=part.resize(size,Image.Resampling.NEAREST)
    im.alpha_composite(part,(pos[0]-part.width//2,pos[1]-part.height//2))
def p(r,col):return particles.crop((col*16,r*16,(col+1)*16,(r+1)*16))
demo=Image.new('RGB',(144*3*3,168*3+28),(16,22,34))
for st,label,actor_idx in [(0,'CHARGE',2),(1,'RELEASE',3),(2,'ASCENT',5)]:
    scene=Image.new('RGBA',(144,168),(16,22,34,255));dd=ImageDraw.Draw(scene)
    dd.line((0,147,143,147),fill=(49,59,77,255))
    y=[51,39,6][st];x=40
    if st==0:
        stamp(scene,charge(2),(72,108),(96,96))
        for xx,yy,c,col in [(37,103,0,1),(99,98,1,0),(55,81,2,1),(89,133,0,2),(31,131,2,0),(111,123,0,0)]:
            stamp(scene,p(c,col),(xx,yy))
        scene.alpha_composite(actor(actor_idx),(x,y))
        stamp(scene,p(0,0),(92,109))
    elif st==1:
        stamp(scene,burst(3),(72,130),(144,144))
        # Two clear branches: dim extraction sinks, warm release points up.
        for xx,yy,c,col in [(42,143,2,3),(32,153,2,1),(104,151,2,4),(49,82,0,4),(91,89,0,2),(111,121,0,3),(23,126,1,1),(87,48,1,1)]:
            stamp(scene,p(c,col),(xx,yy))
        scene.alpha_composite(actor(actor_idx),(x,y))
        stamp(scene,p(0,2),(70,137))
    else:
        # Sparse after-trail of warm motes and cool motion streaks.
        for xx,yy,c,col in [(53,122,0,4),(88,122,1,4),(66,139,0,1),(86,149,2,3),(75,114,0,3),(45,102,0,0),(98,89,1,2),(56,145,2,0),(100,139,0,0)]:
            stamp(scene,p(c,col),(xx,yy))
        scene.alpha_composite(actor(actor_idx),(x,y))
    demo.paste(scene.convert('RGB').resize((432,504),Image.Resampling.NEAREST),(st*432,28))
    ImageDraw.Draw(demo).text((st*432+12,8),label,fill=(240,244,250))
demo.save(ROOT/'penrose_vfx_demo.png')
for name,im in [('particles',particles),('rings',rings)]:
    a=np.array(im);assert set(np.unique(a[...,3]))=={0,255};print(name,im.size,len(np.unique(a[a[...,3]>0,:3],axis=0)))

