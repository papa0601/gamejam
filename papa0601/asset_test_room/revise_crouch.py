from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np, math,json,sys
from collections import deque
sys.dont_write_bytecode=True
from make_walk import S,W,H,PAL,blank,overlay,move,transform,near_arm,far_arm,near_leg,far_leg,torso,INK,NAVY,BLUE,MID,CREAM,LIGHT,LAV,SHADE,DARK,DEEP,ORANGE
ROOT=Path(__file__).resolve().parent;OUT=ROOT/'priority_gimmick_assets'
FONT=ImageFont.load_default(size=12);BG='#313949'
# Preserve the original visor and helmet shell as an articulated, unscaled component.
s=np.array(S);mask=Image.new('L',(W,H));ImageDraw.Draw(mask).polygon([(0,0),(63,0),(63,34),(54,38),(45,40),(27,40),(18,35),(12,31),(0,31)],fill=255)
head=s.copy();head[np.asarray(mask)==0]=0;head=Image.fromarray(head)
body=np.array(torso);body[np.asarray(mask)>0]=0;body=Image.fromarray(body)
def line(d,pts,col,w=1):d.line([(round(x),round(y)) for x,y in pts],fill=col,width=w)
def poly(d,pts,c):d.polygon([(round(x),round(y)) for x,y in pts],fill=c)
def ell(d,x,y,r,c):d.ellipse((round(x-r),round(y-r),round(x+r),round(y+r)),fill=c)
def limb(d,a,b,width,color):
    dx,dy=b[0]-a[0],b[1]-a[1];L=math.hypot(dx,dy) or 1;nx,ny=-dy/L,dx/L
    poly(d,[(a[0]+nx*width,a[1]+ny*width),(b[0]+nx*width,b[1]+ny*width),(b[0]-nx*width,b[1]-ny*width),(a[0]-nx*width,a[1]-ny*width)],color)
    return nx,ny

def crouched_leg(far,off,lift,bob):
    # Hips behind torso, knees far forward, ankles return beneath the hips.
    # A squat is a bent two-bone pose, not simply shortening the standing leg.
    im=blank();d=ImageDraw.Draw(im)
    hip=(29 if far else 19,73+bob)
    ax=(43 if far else 24)+off;ay=84-lift+(1 if far else 0)
    knee=(min(51,max(hip[0]+16,ax+9)),76+bob-max(0,lift//2))
    ankle=(ax,ay+1)
    base=LIGHT if far else CREAM;shade=DARK if far else SHADE
    limb(d,hip,knee,7.7,INK);ell(d,*knee,7,INK);limb(d,knee,ankle,5.7,INK)
    limb(d,hip,knee,6.3,base);ell(d,*knee,5.6,base);limb(d,knee,ankle,4.35,base)
    # Long crease below the angled thigh, contrasting with the shorter shin.
    vx,vy=knee[0]-hip[0],knee[1]-hip[1];norm=math.hypot(vx,vy);nx,ny=-vy/norm,vx/norm
    lower_a=(hip[0]+vx*.25+nx*4,hip[1]+vy*.25+ny*4);lower_b=(knee[0]-vx*.12+nx*4,knee[1]-vy*.12+ny*4)
    line(d,[lower_a,lower_b],shade,3)
    line(d,[(hip[0]+4,hip[1]-4),(knee[0]-4,knee[1]-4)],LAV if far else LIGHT)
    # Knee cuff bands wrap around the visible front of the flexed joint.
    x,y=knee;line(d,[(x-4,y-4),(x-1,y-5),(x+3,y-3),(x+5,y)],shade)
    line(d,[(x-4,y+1),(x-2,y+3),(x+1,y+3),(x+4,y+1)],DARK,2)
    line(d,[(x-3,y+3),(x+1,y+4),(x+3,y+3)],LAV)
    if not far:d.point((x+5,y+1),fill=ORANGE)
    # Preserve boot clusters rigidly; fabric may turn but boot shape isn't squashed.
    arr=np.array(far_leg if far else near_leg);arr[:84]=0
    overlay(im,move(Image.fromarray(arr),(off,-lift+(1 if far else 0))))
    return im

# Staggered alternating stride with grounded foot in every frame.
near_offsets=[7,2,-4,-9,-5,3];far_offsets=[-15,-8,-1,3,-3,-9]
near_lifts=[0,0,0,0,3,4];far_lifts=[0,3,4,0,0,0];bobs=[1,0,1,1,0,1]
armangles=[-32,-38,-42,-30,-24,-27]
frames=[]
for i in range(6):
    bob=bobs[i];im=blank()
    # Upper torso retains its height; pelvis is the pivot. Tilt farther to make the diagonal obvious.
    overlay(im,transform(far_arm,(45,43),(44,60+bob),-25+(i%3)*3,sx=.9,sy=.8))
    overlay(im,crouched_leg(True,far_offsets[i],far_lifts[i],bob))
    overlay(im,crouched_leg(False,near_offsets[i],near_lifts[i],bob))
    overlay(im,transform(body,(34,64),(23,73+bob),35,sx=.95,sy=.96))
    # Helmet pitches downward about its center; suit components have no global squash.
    overlay(im,transform(near_arm,(23,42),(23,57+bob),armangles[i],sx=.94,sy=.78))
    overlay(im,transform(head,(35,21),(38,40+bob),10))
    frames.append(im)
    print(i,im.getbbox())
# A preview only while tuning silhouette, leave current production sheet unchanged until validated.
cv=Image.new('RGB',(6*64*3,96*3+28),BG);d=ImageDraw.Draw(cv)
for i,im in enumerate(frames):
    x=i*64*3;big=im.resize((64*3,96*3),Image.Resampling.NEAREST);cv.paste(big,(x,22),big);d.text((x+8,4),f'Crouch {i+1}',fill='white',font=FONT)
cv.save(OUT/'crouch_revision_preview.png')
# Validate production frames: same colors, no isolated pixels, same baseline, 40px game clearance.
for i,im in enumerate(frames):
    a=np.asarray(im);m=a[:,:,3]>0
    assert set(np.unique(a[:,:,3]))=={0,255};assert set(map(tuple,a[m,:3]))<=PAL
    assert not(m[0].any() or m[-1].any() or m[:,0].any() or m[:,-1].any())
    assert im.getbbox()[3]==95 and (im.getbbox()[3]-im.getbbox()[1])*.5 <40
    seed=tuple(map(int,np.argwhere(m)[0]));q=deque([seed]);seen={seed}
    while q:
        y,x=q.popleft()
        for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
            yy,xx=y+dy,x+dx
            if 0<=yy<H and 0<=xx<W and m[yy,xx] and (yy,xx) not in seen:seen.add((yy,xx));q.append((yy,xx))
    assert len(seen)==m.sum(),(i,len(seen),m.sum())

# Keep original sheet just once for comparison, then replace the requested assets in-place.
production=OUT/'researcher_crouch_walk_sheet.png';backup=OUT/'researcher_crouch_walk_v1_sheet.png'
if not backup.exists():Image.open(production).save(backup)
old=Image.open(backup).convert('RGBA');sheet=Image.new('RGBA',(64*6,96))
for i,im in enumerate(frames):sheet.alpha_composite(im,(i*64,0))
sheet.save(production);cv.save(OUT/'crouch_contact.png')
seq=[]
for im in frames:
    bg=Image.new('RGB',(64,96),BG);d=ImageDraw.Draw(bg);d.line((0,95,63,95),fill='#56616F');bg.paste(im,(0,0),im);seq.append(bg.resize((256,384),Image.Resampling.NEAREST))
seq[0].save(OUT/'researcher_crouch_walk_preview.gif',save_all=True,append_images=seq[1:],duration=125,loop=0,disposal=2,optimize=False)

# Side-by-side posture comparison of standing, v1, and v2 at identical pixel scale.
compare=Image.new('RGB',(768,430),BG);d=ImageDraw.Draw(compare)
for i,(title,im) in enumerate([('STANDING',S),('PREVIOUS CROUCH',old.crop((3*64,0,4*64,96))),('REVISED CROUCH',frames[3])]):
    tile=Image.new('RGB',(64,96),BG);ImageDraw.Draw(tile).line((0,95,63,95),fill='#56616F');tile.paste(im,(0,0),im)
    compare.paste(tile.resize((256,384),Image.Resampling.NEAREST),(256*i,26));d.text((256*i+12,8),title,font=FONT,fill='white')
compare.save(OUT/'crouch_before_after.png')
# Refresh previous overview with the new animation pose, without touching other assets.
preview_path=OUT/'priority_assets_preview.png'
if preview_path.exists():
    montage=Image.open(preview_path).convert('RGB');tunnel=Image.open(OUT/'shelter_tunnel.png').convert('RGBA');demo=tunnel.copy();player=frames[2].resize((32,48),Image.Resampling.NEAREST);demo.alpha_composite(player,(80,14))
    big=demo.resize((600,186),Image.Resampling.NEAREST);bg=Image.new('RGB',big.size,BG);bg.paste(big,(0,0),big);montage.paste(bg,(16,245));montage.save(preview_path)
manifest_path=OUT/'manifest.json';meta=json.loads(manifest_path.read_text());entry=meta['character']['crouch'];heights=[im.getbbox()[3]-im.getbbox()[1] for im in frames]
entry['opaque_height_range_px']=[min(heights),max(heights)];entry['revision']='v3: 35 degree torso lean, separate helmet pitch, forward-bent knees and articulated gait; near shoulder lowered and helmet composited over arms. Original colors and boots.';entry['note']='At 0.5x display the visible height is 37–37.5 px, below the 40px shelter ceiling. Already crouched; do not additionally apply the legacy 0.55 visual squat multiplier unless intended. Collision remains independent.';entry['source_script']='../revise_crouch.py';entry['previous_sheet']='researcher_crouch_walk_v1_sheet.png';manifest_path.write_text(json.dumps(meta,indent=2),encoding='utf-8')
print('Replaced sheet:',sheet.size,'height range:',min(heights),max(heights))

