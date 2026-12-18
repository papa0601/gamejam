from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import math, json

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'gravity_tool'
OUT.mkdir(exist_ok=True)
P={'deep':'#125367','dark':'#176A83','teal':'#089FAD','aqua':'#0AC9CC','bright':'#34E9ED','ice':'#82F6F4','white':'#DCFDF5','navy':'#142648'}
TAU=math.tau

def canvas(w,h): return Image.new('RGBA',(w,h))
def col(k): return P[k]
def point(d,x,y,k): d.point((int(x),int(y)),fill=col(k))
def line(d,pts,k,width=1): d.line([(round(x),round(y)) for x,y in pts],fill=col(k),width=width)
def poly(d,pts,k): d.polygon([(round(x),round(y)) for x,y in pts],fill=col(k))
def rect(d,b,k): d.rectangle(b,fill=col(k))
def arc(d,c,r,start,end,k):
    cx,cy=c
    n=max(2,math.ceil(abs(end-start)*r*1.25)); pts=[]
    for i in range(n+1):
        a=start+(end-start)*i/n; pts.append((round(cx+r*math.cos(a)),round(cy+r*math.sin(a))))
    line(d,pts,k)
def spark(d,x,y,k='ice',size=1):
    point(d,x,y,k)
    if size>0:
        line(d,[(x-size,y),(x+size,y)],k); line(d,[(x,y-size),(x,y+size)],k)
        point(d,x,y,'white')

# The repeating beam is periodic in x; the advancing phase makes features travel from right to left.
def beam(f):
    im=canvas(32,12); d=ImageDraw.Draw(im)
    for x in range(32):
        u=(x+4*f)%32
        y1=5+round(2*math.sin(TAU*u/32)); y2=6-round(3*math.sin(TAU*u/32))
        if u%8!=6: point(d,x,y1,'dark')
        if u%7<5: point(d,x,y2,'teal')
        point(d,x,5,'teal'); point(d,x,6,'deep')
        if (u%16) in (0,1,2,3,4,8,9): point(d,x,5,'bright')
        if (u%16) in (1,2): point(d,x,5,'white'); point(d,x,6,'aqua')
        if u in (6,7,22,23): point(d,x,3,'aqua')
        if u in (11,12,26): point(d,x,8,'ice')
        if u in (10,24): point(d,x,9,'dark')
        if u in (2,18): point(d,x,1,'teal')
    return im

# Emitter bloom: small animated focus at the center of the fixed prongs.
def muzzle(f):
    im=canvas(24,24); d=ImageDraw.Draw(im); x,y=7,12
    b=[0,1,2,1,0,1,2,1][f]
    arc(d,(x,y),5+b,-1.25,1.25,'teal')
    arc(d,(x,y),7+b,-0.9,0.9,'dark')
    poly(d,[(x-3,y),(x,y-3-b),(x+4+b,y),(x,y+3+b)],'aqua')
    poly(d,[(x-2,y),(x,y-2),(x+3+b,y),(x,y+2)],'ice')
    line(d,[(x-1,y),(x+6+b,y)],'white')
    for j in range(3):
        a=4+j*4; px=x+a; py=y+([-4,5,-2][j])
        if (f+j)%3!=0: point(d,px,py,'bright' if j==0 else 'teal')
    return im

# A target field wraps the debris. Segments rotate, chevrons close in toward the center.
def field(f):
    im=canvas(40,40); d=ImageDraw.Draw(im); cx=cy=20
    phase=f*TAU/8
    for j in range(3):
        a=j*TAU/3+phase
        arc(d,(cx,cy),15,a,a+0.72,'dark')
        arc(d,(cx,cy),14,a+0.12,a+0.66,'aqua')
        arc(d,(cx,cy),14,a+0.26,a+0.43,'ice')
        a+=0.63
        r=18-(f%4)
        p=(cx+r*math.cos(a),cy+r*math.sin(a))
        q=(cx+(r-4)*math.cos(a),cy+(r-4)*math.sin(a))
        line(d,[p,q],'bright'); point(d,round(p[0]),round(p[1]),'ice')
    # Sparse orbiting particles. Center stays clear for debris.
    for j in range(4):
        a=phase+j*TAU/4+0.4
        r=16+(j%2)
        point(d,round(cx+r*math.cos(a)),round(cy+r*math.sin(a)),'teal')
    return im

# Aim assistance is a separate UI overlay; no collision or gameplay semantics.
def marker(f):
    im=canvas(32,32); d=ImageDraw.Draw(im); r=12 + [1,1,0,0,0,0,1,1][f]; c=16
    for sx in (-1,1):
        for sy in (-1,1):
            x=c+sx*r; y=c+sy*r
            line(d,[(x-sx*4,y),(x,y),(x,y-sy*4)],'teal')
            line(d,[(x-sx*2,y),(x,y),(x,y-sy*2)],'ice')
            point(d,x,y,'white')
    for x,y in ((16,3),(3,16),(29,16),(16,29)):
        if f%4<2: point(d,x,y,'aqua')
    return im

# Lock-on pop: a contracting capture ring, then a central flash, then clear.
def lock(f):
    im=canvas(40,40); d=ImageDraw.Draw(im); c=(20,20)
    if f==7:return im
    r=[17,15,12,9,6,4,2][f]
    for j in range(4):
        a=j*TAU/4+0.25*f
        arc(d,c,r,a,a+0.8,'teal' if f>=5 else 'aqua')
        if f<5: arc(d,c,r-1,a+0.22,a+0.55,'ice')
    if 3<=f<=6: spark(d,20,20,'ice' if f<6 else 'teal',max(0,5-f))
    return im

# Release pulse: expanding fragments, no persistent glow; transparent terminal frame.
def release(f):
    im=canvas(40,40); d=ImageDraw.Draw(im)
    if f==7:return im
    radii=[3,6,9,12,15,17,18]; r=radii[f]; c=(20,20)
    if f<4:
        for j in range(4):
            a=j*TAU/4+0.25
            arc(d,c,r,a,a+0.7,'aqua' if f>=2 else 'ice')
    for j in range(8):
        if f>=5 and (j+f)%3==0:continue
        a=j*TAU/8+0.12*(j%2)
        rr=r-(j%3)
        x=round(20+rr*math.cos(a)); y=round(20+rr*math.sin(a))
        k=['ice','bright','aqua','teal','teal','dark','dark'][f]
        point(d,x,y,k)
        if f<5:
            tx=round(20+(rr-2)*math.cos(a));ty=round(20+(rr-2)*math.sin(a));line(d,[(tx,ty),(x,y)],k)
        if f<2 and j%2==0:point(d,x,y,'white')
    if f<2: spark(d,20,20,'ice',2-f)
    return im

specs={
    'gravity_beam_tile':(beam,(32,12),(0,5),80,True,'Tile along local +X; animation flows toward local -X, i.e. back to the player. Clip at desired length.'),
    'gravity_muzzle':(muzzle,(24,24),(7,12),80,True,'Attach at the field-emitter gap, rotate with aim.'),
    'gravity_target_field':(field,(40,40),(20,20),80,True,'Overlay around the center of grabbed debris; scale to fit larger targets.'),
    'gravity_target_marker':(marker,(32,32),(16,16),100,True,'Optional aim-assist UI overlay prior to lock.'),
    'gravity_lock_on':(lock,(40,40),(20,20),55,False,'Play once on successful attachment; final frame transparent.'),
    'gravity_release':(release,(40,40),(20,20),55,False,'Play once on release at the source, target, or both; final frame transparent.'),
}
meta={'palette':P,'orientation':'right','alpha':'binary','filter':'nearest','frame_layout':'horizontal, row-major, no gaps','effects':{},'note':'Visual effects only; no gameplay, physics or collision integration.'}
frames={}
for name,(fn,(w,h),anchor,delay,loop,note) in specs.items():
    fs=[fn(f) for f in range(8)]; frames[name]=fs
    sheet=canvas(w*8,h)
    for f,im in enumerate(fs):
        assert im.size==(w,h) and set(im.getchannel('A').getdata())<={0,255}
        sheet.paste(im,(w*f,0))
    sheet.save(OUT/(name+'_sheet.png'))
    meta['effects'][name]={'file':name+'_sheet.png','frame_size':[w,h],'frames':8,'anchor':list(anchor),'frame_ms':delay,'loop':loop,'notes':note}
    # Preview on a dark background (actual sprite sheets are transparent).
    gifs=[]
    for im in fs:
        bg=Image.new('RGB',(w*5,h*5),'#222936'); big=im.resize(bg.size,Image.Resampling.NEAREST); bg.paste(big,(0,0),big); gifs.append(bg)
    gifs[0].save(OUT/(name+'_preview.gif'),save_all=True,append_images=gifs[1:],duration=delay,loop=0,disposal=2,optimize=False)

(OUT/'manifest.json').write_text(json.dumps(meta,indent=2),encoding='utf-8')

# Static overview, show real frames at 3x. Beam uses three adjacent tiles to demonstrate seams.
font=ImageFont.load_default(size=12)
small=ImageFont.load_default(size=10)
BG='#242B38'
cv=Image.new('RGB',(850,520),BG); d=ImageDraw.Draw(cv)
d.text((20,14),'GRAVITY FIELD / PIXEL EFFECTS',fill='#EDF6FD',font=font)
for row,(name,spec) in enumerate(specs.items()):
    y=44+row*78
    d.text((18,y+10),name.replace('gravity_','').replace('_',' ').upper(),fill='#A7C9D6',font=font)
    d.text((18,y+28),f'{spec[1][0]}x{spec[1][1]}  /  {spec[3]}ms',fill='#8495A5',font=small)
    for idx,f in enumerate([0,2,4,6]):
        im=frames[name][f]
        if name=='gravity_beam_tile':
            tiled=canvas(64,12);tiled.paste(im,(0,0));tiled.paste(im,(32,0));im=tiled
            scale=2
        else:scale=2
        im=im.resize((im.width*scale,im.height*scale),Image.Resampling.NEAREST)
        x=170+idx*165
        cv.paste(im,(x,y),im)
    if row<5:d.line((12,y+76,838,y+76),fill='#35404D')
cv.save(OUT/'gravity_effects_preview.png')

# Attachment mockup with old launcher body as a clearly labeled proxy, not final gun art.
proxy=Image.open(ROOT/'grappling_hook'/'compact'/'grapple_body.png').convert('RGBA')
debris=Image.open(ROOT/'throwable_debris'/'compact'/'07_instrument_casing.png').convert('RGBA')
# Shrink debris only for preview, if unusually large.
if max(debris.size)>26:
    factor=26/max(debris.size);debris=debris.resize(tuple(max(1,round(n*factor)) for n in debris.size),Image.Resampling.NEAREST)
seq=[]
for f in range(24):
    scene=canvas(224,84)
    scene.paste(proxy,(12,30),proxy)
    # Fixed horizontal aim mockup. Muzzle at (50,41), target at (181,41).
    src=(50,41); dst=(181,41)
    def blit(im,pos,anchor):scene.alpha_composite(im,(pos[0]-anchor[0],pos[1]-anchor[1]))
    if f<16:
        strip=canvas(131,12)
        for x in range(0,131,32):strip.paste(frames['gravity_beam_tile'][f%8],(x,0))
        blit(strip,src,(0,5))
        blit(frames['gravity_muzzle'][f%8],src,(7,12))
        blit(frames['gravity_target_field'][f%8],dst,(20,20))
    blit(debris,dst,(debris.width//2,debris.height//2))
    if f<8:blit(frames['gravity_lock_on'][f],dst,(20,20))
    if f>=16:
        blit(frames['gravity_release'][f-16],src,(20,20));blit(frames['gravity_release'][f-16],dst,(20,20))
    bg=Image.new('RGB',(672,252),BG); sc=scene.resize(bg.size,Image.Resampling.NEAREST);bg.paste(sc,(0,0),sc)
    draw=ImageDraw.Draw(bg)
    draw.text((12,9),'GRAVITY LINK TEST  /  OLD LAUNCHER AS VISUAL PROXY',fill='#A7C9D6',font=font)
    draw.text((12,229),'LOCK' if f<8 else 'PULL' if f<16 else 'RELEASE',fill='#EDF6FD',font=font)
    seq.append(bg)
seq[10].save(OUT/'gravity_link_demo.png')
seq[0].save(OUT/'gravity_link_demo.gif',save_all=True,append_images=seq[1:],duration=80,loop=0,disposal=2,optimize=False)
print('Created',len(specs),'sprite sheets in',OUT)
