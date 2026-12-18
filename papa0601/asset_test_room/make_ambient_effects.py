"""Native-pixel ambient debris and decorative animated fire/spark assets."""
from PIL import Image,ImageDraw
import numpy as np
from pathlib import Path
import json, math
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'ambient_effects';OUT.mkdir(exist_ok=True)
T=(0,0,0,0)
def rgba(r,g,b):return (r,g,b,255)
# Ambient metal palette, intentionally quieter than interactive debris.
INK=rgba(20,28,43);MID=rgba(64,76,93);STEEL=rgba(91,107,125)
LIGHT=rgba(149,144,145);CREAM=rgba(188,174,161);SHADOW=rgba(83,76,84)
COPPER=rgba(154,101,65);VIOLET=rgba(78,67,102);GLASS=rgba(69,111,120)
GLINT=rgba(143,176,177);WIRE=rgba(43,50,69)
FIRE_EDGE=rgba(117,55,43);FIRE_ORANGE=rgba(214,105,39)
FIRE_AMBER=rgba(240,162,57);FIRE_CORE=rgba(247,216,139);FIRE_TIP=rgba(255,231,184)
SPARK_DARK=rgba(68,79,122);SPARK_BLUE=rgba(102,170,209);SPARK_ICE=rgba(217,232,247)
def blank(w,h): return Image.new('RGBA',(w,h),T)
def poly(d,p,c):d.polygon(p,fill=c)
def line(d,p,c,width=1):d.line(p,fill=c,width=width)
def point(d,xy,c):d.point(xy,fill=c)
def tiny(i):
    im=blank(16,16);d=ImageDraw.Draw(im)
    if i==0: # jagged painted sheet
        poly(d,[(3,4),(12,2),(11,6),(14,9),(8,13),(6,10),(2,12),(4,7)],INK)
        poly(d,[(4,4),(11,3),(10,7),(12,9),(8,11),(6,9),(3,10),(5,7)],CREAM)
        line(d,[(4,9),(7,8),(8,10)],LIGHT)
        point(d,(8,5),SHADOW)
    elif i==1: # metal splinter
        poly(d,[(2,11),(6,4),(13,2),(12,8),(8,13),(4,14)],INK)
        poly(d,[(3,11),(7,5),(12,3),(11,7),(7,12),(4,13)],MID)
        line(d,[(6,10),(10,5)],STEEL)
        point(d,(12,3),LIGHT)
    elif i==2: # loose bolt
        poly(d,[(3,3),(8,2),(10,4),(9,6),(13,10),(13,12),(11,14),(6,8),(4,8),(2,6)],INK)
        poly(d,[(4,3),(7,3),(9,4),(8,6),(6,7),(3,6),(3,5)],LIGHT)
        line(d,[(8,7),(12,11)],STEEL,2)
        for x,y in [(9,8),(10,9),(11,10)]:line(d,[(x-1,y),(x+1,y-1)],MID)
    elif i==3: # hex nut with real center hole
        poly(d,[(5,3),(10,3),(13,6),(12,11),(9,13),(4,12),(2,8),(3,5)],INK)
        poly(d,[(5,4),(10,4),(12,6),(11,10),(9,12),(5,11),(3,8),(4,6)],STEEL)
        line(d,[(4,6),(5,4),(10,4)],LIGHT)
        poly(d,[(6,6),(9,6),(10,8),(9,10),(6,10),(5,8)],INK)
        poly(d,[(7,7),(8,7),(9,8),(8,9),(7,9),(6,8)],T)
    elif i==4: # washer
        d.ellipse((3,3,12,12),fill=INK)
        d.ellipse((4,4,11,11),fill=STEEL)
        d.arc((4,4,11,11),205,325,fill=LIGHT,width=1)
        d.ellipse((6,6,9,9),fill=T)
    elif i==5: # bent broken fastener
        line(d,[(3,11),(5,8),(8,9),(12,4)],INK,3)
        line(d,[(3,10),(5,7),(8,8),(12,3)],MID,2)
        line(d,[(6,7),(8,8),(10,6)],STEEL)
        point(d,(12,3),LIGHT); point(d,(13,2),LIGHT)
    elif i==6: # curved insulated wire, no stray pixels
        line(d,[(2,5),(5,3),(8,5),(8,9),(10,11),(13,10)],INK,3)
        line(d,[(2,5),(5,4),(7,6),(7,9),(10,11),(13,10)],WIRE,1)
        line(d,[(12,11),(14,12)],COPPER)
        line(d,[(2,4),(1,3)],COPPER)
    elif i==7: # forked loose cable
        line(d,[(2,11),(5,9),(8,8),(10,5),(12,3)],INK,3)
        line(d,[(2,11),(5,9),(8,8),(10,5),(12,3)],STEEL,1)
        line(d,[(8,8),(11,8),(14,6)],WIRE,2)
        line(d,[(12,3),(13,2)],COPPER)
        line(d,[(14,6),(14,5)],COPPER)
    elif i==8: # chipped glass
        poly(d,[(3,3),(11,2),(13,7),(9,13),(4,11),(2,8)],INK)
        poly(d,[(4,4),(10,3),(12,7),(8,12),(4,10),(3,8)],GLASS)
        line(d,[(4,4),(8,3),(7,7),(10,8)],GLINT)
        point(d,(5,10),STEEL)
    elif i==9: # PCB corner
        poly(d,[(2,4),(11,2),(13,8),(11,10),(7,11),(5,14),(3,11)],INK)
        poly(d,[(3,4),(10,3),(12,8),(10,9),(6,10),(5,12),(4,11)],VIOLET)
        line(d,[(4,5),(7,5),(8,7),(11,7)],COPPER)
        line(d,[(5,11),(7,9),(9,9)],COPPER)
        d.rectangle((6,5,8,7),fill=INK)
        point(d,(5,5),LIGHT);point(d,(10,4),COPPER)
    elif i==10: # rectangular exposed connector
        poly(d,[(3,4),(10,3),(13,6),(12,11),(5,13),(2,9)],INK)
        poly(d,[(4,5),(10,4),(12,6),(11,10),(5,12),(3,9)],CREAM)
        d.rectangle((4,6,8,9),fill=SHADOW)
        line(d,[(5,6),(5,8)],COPPER)
        line(d,[(7,6),(7,8)],COPPER)
        line(d,[(10,7),(10,10)],LIGHT)
    else: # little twisted foil strip
        poly(d,[(2,6),(6,2),(9,6),(13,4),(13,10),(9,13),(5,11),(3,14)],INK)
        poly(d,[(3,6),(6,3),(9,7),(12,5),(12,10),(9,12),(5,10),(3,12)],CREAM)
        poly(d,[(6,3),(6,7),(9,7),(8,10),(5,9),(3,6)],LIGHT)
        line(d,[(6,7),(8,10),(10,10)],SHADOW)
    return im

MICRO_NAMES=['painted_chip','alloy_splinter','bolt','hex_nut','washer','broken_fastener','curved_wire','split_cable','glass_chip','pcb_corner','connector','foil_strip']
micro=blank(64,48)
for i in range(12):micro.alpha_composite(tiny(i),((i%4)*16,(i//4)*16))
micro.save(OUT/'micro_debris_sheet.png')

# Ember and spark textures can also be emitted procedurally. These small
# sprites have no baked motion and no backgrounds.
embers=blank(48,8)
for i in range(6):
    tile=blank(8,8);d=ImageDraw.Draw(tile)
    if i==0:point(d,(3,3),FIRE_AMBER)
    elif i==1:d.rectangle((3,3,4,4),fill=FIRE_ORANGE);point(d,(3,3),FIRE_CORE)
    elif i==2:poly(d,[(3,1),(5,3),(4,5),(2,4)],FIRE_ORANGE);point(d,(3,3),FIRE_AMBER)
    elif i==3:line(d,[(2,5),(5,2)],FIRE_ORANGE,1);point(d,(5,2),FIRE_CORE)
    elif i==4:d.rectangle((3,3,4,4),fill=SPARK_BLUE);point(d,(3,3),SPARK_ICE)
    else:point(d,(3,3),SPARK_DARK);point(d,(4,3),SPARK_BLUE)
    embers.alpha_composite(tile,(8*i,0))
embers.save(OUT/'embers_sheet.png')

def mask_of(size,pts):
    m=Image.new('L',size);ImageDraw.Draw(m).polygon(pts,fill=255)
    return np.asarray(m)>0
def erode(m):
    p=np.pad(m,1)
    return m & p[:-2,1:-1]&p[2:,1:-1]&p[1:-1,:-2]&p[1:-1,2:]
def scale_poly(pts,anchor,sx,sy,shift=(0,0)):
    ax,ay=anchor
    return [(round(ax+(x-ax)*sx+shift[0]),round(ay+(y-ay)*sy+shift[1])) for x,y in pts]
def flame(size,pts,anchor,kind='vertical'):
    # Hard-edged, hand-shaped nested clusters; never blur or alpha-blend.
    a=np.zeros((size[1],size[0],4),dtype=np.uint8)
    shell=mask_of(size,pts)
    a[shell]=FIRE_EDGE
    inner=erode(shell)
    if kind=='small':
        # The 12x16 sprite needs a minimal outline at native size.
        a[inner]=FIRE_ORANGE
        core=mask_of(size,scale_poly(pts,anchor,.61,.63))&shell
        a[core]=FIRE_AMBER
        hot=mask_of(size,scale_poly(pts,anchor,.31,.34))&core
        a[hot]=FIRE_CORE
    else:
        a[inner]=FIRE_ORANGE
        core=mask_of(size,scale_poly(pts,anchor,.65,.66))&inner
        a[core]=FIRE_AMBER
        hot=mask_of(size,scale_poly(pts,anchor,.36,.38))&core
        a[hot]=FIRE_CORE
        highlight=mask_of(size,scale_poly(pts,anchor,.18,.21))&hot
        a[highlight]=FIRE_TIP
    return Image.fromarray(a,'RGBA')

# Eight deliberately different vertical flame silhouettes. Every frame is
# rooted near the same bottom-center pixel, suitable for surface overlays.
medium_pts=[
 [(5,29),(3,24),(4,19),(6,15),(7,19),(9,13),(8,7),(11,10),(13,2),(15,8),(14,12),(17,15),(18,9),(20,14),(19,19),(21,23),(19,28),(15,30),(8,30)],
 [(6,29),(3,25),(4,20),(8,13),(8,19),(11,13),(10,6),(12,9),(15,3),(16,8),(15,14),(18,17),(19,13),(21,19),(21,25),(18,29),(13,30),(8,30)],
 [(5,29),(3,25),(4,21),(5,17),(7,20),(10,14),(11,9),(10,4),(14,7),(15,2),(16,10),(17,15),(19,11),(20,18),(21,23),(19,28),(15,30),(8,30)],
 [(6,29),(4,25),(3,21),(6,15),(8,18),(9,11),(8,5),(11,9),(13,2),(14,8),(13,13),(16,14),(18,10),(19,16),(21,22),(20,27),(16,30),(8,30)],
 [(5,29),(3,24),(5,19),(7,14),(8,18),(9,12),(8,8),(11,9),(12,3),(14,6),(15,12),(17,10),(19,7),(19,14),(21,21),(20,26),(17,29),(11,30)],
 [(6,29),(3,25),(4,22),(7,18),(5,13),(8,15),(11,9),(12,3),(14,8),(14,13),(17,16),(19,11),(20,17),(21,23),(19,27),(15,30),(8,30)],
 [(5,29),(3,25),(5,20),(8,17),(7,11),(10,15),(12,8),(11,2),(14,5),(16,12),(17,16),(19,12),(21,18),(20,22),(21,26),(17,30),(8,30)],
 [(5,29),(3,24),(4,18),(7,14),(8,18),(11,12),(9,7),(12,10),(13,2),(15,7),(15,13),(18,16),(19,10),(20,16),(21,23),(19,28),(15,30),(8,30)],
]
medium=[flame((24,32),pts,(12,29)) for pts in medium_pts]
for frame in medium:
    for x in range(11,14):
        if frame.getpixel((x,30))[3]==0:frame.putpixel((x,30),FIRE_EDGE)
small=[]
for i,pts in enumerate(medium_pts):
    q=[(min(10,max(1,round(x*.5))),min(14,max(1,round(y*.49)))) for x,y in pts]
    small.append(flame((12,16),q,(6,14),'small'))
# Gas jets point to the right; the nozzle stays at x=1, y=8. Emitters may
# rotate this sprite with nearest-neighbor or use a shared mirrored texture.
jets=[]
for i in range(8):
    tip=[21,22,21,19,22,21,20,22][i]
    upper=[5,4,4,5,3,4,5,4][i]
    lower=[10,11,10,12,11,10,12,11][i]
    pts=[(1,7),(4,6),(7,upper),(10,3 if i in (2,5) else 4),(12,5),(15,upper),(17,6),(tip,7),(tip-2,8),(tip,9),(17,9),(14,lower),(11,10),(8,12 if i in(1,4,6) else 11),(5,10),(1,9)]
    jets.append(flame((24,16),pts,(2,8)))
# Buoyant/floating globs have centered rounded shapes rather than a fixed
# ground attachment. Small asymmetries rotate around the central core.
float_pts=[
 [(3,6),(4,3),(7,2),(10,3),(12,5),(13,8),(11,12),(8,13),(5,12),(2,9)],
 [(3,5),(6,3),(9,2),(12,4),(13,7),(12,11),(10,12),(7,13),(4,11),(2,8)],
 [(4,4),(7,2),(11,3),(12,6),(13,9),(11,12),(8,14),(5,12),(3,10),(2,7)],
 [(3,5),(5,3),(9,3),(12,5),(14,8),(12,11),(10,13),(6,13),(3,11),(2,8)],
 [(3,6),(5,3),(8,2),(12,4),(13,7),(12,10),(10,14),(6,13),(3,10),(2,8)],
 [(4,5),(5,3),(8,2),(11,4),(13,7),(13,10),(10,13),(6,12),(3,10),(2,7)],
 [(3,5),(6,2),(9,3),(12,4),(14,8),(12,11),(9,13),(5,13),(3,10),(2,7)],
 [(3,6),(5,3),(8,2),(10,3),(13,6),(13,9),(11,12),(8,13),(4,12),(2,9)],
]
floating=[flame((16,16),p,(8,8)) for p in float_pts]
# Discrete, non-damaging-looking electric crackle. Two quiet frames in each
# loop; bright branching arcs stay small and anchored near center.
sparks=[]
branches=[
 [[(8,8),(6,7),(7,4),(4,3)],[(8,8),(11,8),(12,6)]],
 [[(8,8),(9,5),(7,3),(8,1)],[(8,8),(5,9),(3,8),(1,10)],[(8,8),(11,9),(14,7)]],
 [[(8,8),(7,5),(4,4),(3,1)],[(8,8),(11,6),(13,7),(14,5)],[(8,8),(9,11),(7,13)]],
 [[(8,8),(6,6),(3,7)],[(8,8),(10,10),(12,11),(13,10)]],
 [[(7,8),(9,7),(11,8)]],
 [],
 [[(8,8),(7,7),(8,5)],[(8,8),(10,9)]],
 [],
]
for i,arms in enumerate(branches):
    im=blank(16,16);d=ImageDraw.Draw(im)
    for a in arms:
        line(d,a,SPARK_DARK,2 if i in(1,2) else 1)
        line(d,a,SPARK_BLUE,1)
    if arms:
        d.point((8,8),fill=SPARK_ICE)
        if i in (1,2):
            d.point((7,8),fill=SPARK_ICE);d.point((8,7),fill=SPARK_BLUE)
    sparks.append(im)

effects=[
 ('flame_small',small,(6,14),110,'upward, surface anchor'),
 ('flame_medium',medium,(12,30),100,'upward, surface anchor'),
 ('flame_jet',jets,(1,8),85,'right-facing nozzle, left-center anchor'),
 ('flame_floating',floating,(8,8),130,'floating, center anchor'),
 ('electric_spark',sparks,(8,8),75,'intermittent, center anchor'),
]
metadata={'micro_debris':{'filename':'micro_debris_sheet.png','cell_size':[16,16],'columns':4,'rows':3,'frames':MICRO_NAMES},
          'embers':{'filename':'embers_sheet.png','cell_size':[8,8],'frames':6},
          'animations':{},
          'usage':'Decorative only; no damage, collision, or physics assigned.'}
for name,frames,anchor,delay,notes in effects:
    w,h=frames[0].size
    sheet=blank(w*len(frames),h)
    for i,im in enumerate(frames):
        sheet.alpha_composite(im,(i*w,0))
        a=np.asarray(im);assert set(np.unique(a[...,3]))<={0,255}
    sheet.save(OUT/(name+'_sheet.png'))
    metadata['animations'][name]={'filename':name+'_sheet.png','frame_size':[w,h],'frame_count':len(frames),
        'anchor_px':list(anchor),'recommended_ms_per_frame':delay,'loop':True,'orientation':notes}
    # Transparent PNGs stay binary. GIFs are review-only, not game texture.
    view=[]
    for i,im in enumerate(frames):
        bg=Image.new('RGB',(w,h),(36,43,55));bg.paste(im,(0,0),im)
        view.append(bg.resize((w*8,h*8),Image.Resampling.NEAREST))
    view[0].save(OUT/(name+'_preview.gif'),save_all=True,append_images=view[1:],duration=delay,loop=0,disposal=2,optimize=False)
(OUT/'manifest.json').write_text(json.dumps(metadata,indent=2),encoding='utf-8')

# Contact-sheet review at integer zoom, keeping the full 8-frame sequence.
bg=(36,43,55);z=4
width=8*24*z+20
microheight=16*4*3+25
height=microheight+sum(24+frames[0].height*z for _,frames,_,_,_ in effects)+39
contact=Image.new('RGB',(width,height),bg);d=ImageDraw.Draw(contact)
d.text((10,6),'MICRO DEBRIS  |  12 cells, 16 x 16',fill=(230,236,245))
big=micro.resize((micro.width*3,micro.height*3),Image.Resampling.NEAREST)
contact.paste(big,(16,25),big)
d.text((260,6),'EMBERS  |  6 cells, 8 x 8',fill=(230,236,245))
big=embers.resize((embers.width*4,embers.height*4),Image.Resampling.NEAREST)
contact.paste(big,(260,25),big)
y=microheight
for name,frames,anchor,delay,notes in effects:
    w,h=frames[0].size
    d.text((10,y+3),f'{name}  |  {w}x{h}, 8 frames',fill=(230,236,245))
    for i,im in enumerate(frames):
        x=10+i*24*z
        big=im.resize((w*z,h*z),Image.Resampling.NEAREST)
        contact.paste(big,(x+(24-w)*z//2,y+23),big)
    y+=24+h*z
contact.save(OUT/'ambient_preview.png')
# A shared review GIF with each animation moving at the same 100ms duration.
# Individual GIFs retain their intended duration.
demo=[]
for i in range(8):
    b=Image.new('RGB',(460,220),bg);d=ImageDraw.Draw(b)
    x=10
    for name,frames,anchor,delay,notes in effects:
        im=frames[i];w,h=im.size
        scale=4
        big=im.resize((w*scale,h*scale),Image.Resampling.NEAREST)
        slot=80 if name!='flame_medium' and name!='flame_jet' else 100
        y=165-h*scale if name.startswith('flame_') and name not in ('flame_jet','flame_floating') else 110-h*scale//2
        b.paste(big,(x+(slot-w*scale)//2,y),big)
        d.text((x+2,185),name.replace('flame_',''),fill=(230,236,245))
        x+=slot
    demo.append(b)
demo[0].save(OUT/'ambient_loops.gif',save_all=True,append_images=demo[1:],duration=100,loop=0,disposal=2,optimize=False)
# Contextual review: attach the same transparent effect sprites to three
# existing pieces. Preview only; no game objects or collision logic modified.
board=Image.open(ROOT/'background_debris'/'native'/'01_circuit_board.png').convert('RGBA')
pipe=Image.open(ROOT/'background_debris'/'native'/'05_curved_pipe.png').convert('RGBA')
wire=Image.open(ROOT/'background_debris'/'native'/'03_wire_harness.png').convert('RGBA')
context=[]
def attach(dst,im,world,anchor):
    dst.alpha_composite(im,(int(world[0]-anchor[0]),int(world[1]-anchor[1])))
for i in range(8):
    image=Image.new('RGB',(486,174),bg)
    for col,(asset,label) in enumerate([(board,'Circuit fire'),(pipe,'Pipe jet'),(wire,'Wire arc')]):
        tile=Image.new('RGBA',(81,80),bg+(255,))
        x=(81-asset.width)//2;y=27
        if col==0:
            tile.alpha_composite(asset,(x,y))
            attach(tile,small[i],(x+52,y+5),(6,14))
        elif col==1:
            tile.alpha_composite(asset,(x,y))
            jet=jets[i].transpose(Image.Transpose.ROTATE_90)
            attach(tile,jet,(x+51,y+6),(8,22))
        else:
            tile.alpha_composite(asset,(x,y))
            attach(tile,sparks[i],(x+63,y+14),(8,8))
        # Everything stays at integer pixel scale.
        image.paste(tile.convert('RGB').resize((162,160),Image.Resampling.NEAREST),(col*162,14))
        ImageDraw.Draw(image).text((col*162+5,2),label,fill=(232,237,245))
    context.append(image)
context[0].save(OUT/'ambient_applied_preview.gif',save_all=True,append_images=context[1:],duration=100,loop=0,disposal=2,optimize=False)
print('micro',micro.size,'embers',embers.size)
for n,fs,p,d,notes in effects:print(n,fs[0].size,len(fs),'anchor',p)
