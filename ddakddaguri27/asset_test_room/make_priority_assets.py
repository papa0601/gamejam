from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
from collections import deque
import math,json,sys
import numpy as np
sys.dont_write_bytecode=True
from make_walk import S, W,H,PAL,blank,overlay,move,transform,near_arm,far_arm,near_leg,far_leg,torso,INK,NAVY,BLUE,MID,CREAM,LIGHT,LAV,SHADE,DARK,DEEP,ORANGE
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'priority_gimmick_assets';OUT.mkdir(exist_ok=True)
FONT=ImageFont.load_default(size=12);BG='#313949'

def write_sheet(frames,path):
    w,h=frames[0].size;sheet=Image.new('RGBA',(w*len(frames),h))
    for i,im in enumerate(frames):sheet.alpha_composite(im,(i*w,0))
    sheet.save(path);return sheet

def gif_preview(frames,path,delay,scale=4,bg=BG):
    seq=[]
    for im in frames:
        tile=Image.new('RGB',im.size,bg);tile.paste(im,(0,0),im);seq.append(tile.resize((im.width*scale,im.height*scale),Image.Resampling.NEAREST))
    seq[0].save(path,save_all=True,append_images=seq[1:],duration=delay,loop=0,disposal=2,optimize=False)

def validate_char(im):
    a=np.asarray(im);m=a[:,:,3]>0
    assert set(np.unique(a[:,:,3]))=={0,255}
    assert set(map(tuple,a[m,:3])) <= PAL
    assert not m[0].any() and not m[-1].any() and not m[:,0].any() and not m[:,-1].any()
    seed=tuple(map(int,np.argwhere(m)[0]));q=deque([seed]);seen={seed}
    while q:
        y,x=q.popleft()
        for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
            yy,xx=y+dy,x+dx
            if 0<=yy<H and 0<=xx<W and m[yy,xx] and (yy,xx) not in seen:seen.add((yy,xx));q.append((yy,xx))
    assert len(seen)==m.sum(),(len(seen),m.sum())

# The current jump art already has distinct in-air and impact poses. Use exact source pixels.
jump=Image.open(ROOT/'researcher_jump_sheet.png').convert('RGBA')
# For a held jump, the extended pre-land is easier to read as falling than the almost identical tucked fall.
jump_indices=[4,6,8,9];jump_names=['rise','apex','fall','land'];jump_frames=[]
for name,index in zip(jump_names,jump_indices):
    im=jump.crop((index*64,0,(index+1)*64,96));validate_char(im);im.save(OUT/f'jump_{name}.png');jump_frames.append(im)
write_sheet(jump_frames,OUT/'researcher_jump_4_sheet.png');gif_preview(jump_frames,OUT/'researcher_jump_4_preview.gif',[100,180,110,100])

# Articulated crouch gait: preserve the original helmet, backpack, front panel, boot art.
Y,X=np.indices((H,W));s=np.array(S)
# Helmet lower outline is overlapped by the collar; keep it above the new lowered torso.
mask=Image.new('L',(W,H));ImageDraw.Draw(mask).polygon([(0,0),(63,0),(63,34),(54,38),(45,40),(27,40),(18,35),(12,31),(0,31)],fill=255)
head=s.copy();head[np.asarray(mask)==0]=0;head=Image.fromarray(head)
body=np.array(torso);body[(np.asarray(mask)>0)]=0;body=Image.fromarray(body)

def ellipse(d,x,y,r,c):d.ellipse((x-r,y-r,x+r,y+r),fill=c)
def line(d,pts,col,w=1):d.line([(round(x),round(y)) for x,y in pts],fill=col,width=w)
def poly(d,pts,c):d.polygon([(round(x),round(y)) for x,y in pts],fill=c)

def bent_leg(far,offset,lift,bob):
    part=far_leg if far else near_leg; im=blank();d=ImageDraw.Draw(im)
    # Both knee joints stay clearly bent, rather than shrinking the complete sprite.
    hx=(39 if far else 27);hy=73+bob;ax=(43 if far else 24)+offset;ay=84-lift+(1 if far else 0)
    kx=min(51,max(hx+6,ax+5));ky=max(hy+3,ay-4)
    # Draw thick pressurized material around the knee and short shin.
    pts=[(hx,hy),(kx,ky),(ax,ay+1)]
    line(d,pts,INK,13);ellipse(d,kx,ky,6,INK);line(d,pts,LIGHT if far else CREAM,10);ellipse(d,kx,ky,4,LIGHT if far else CREAM)
    # Fabric folds and shadow on the lower edges of a bent knee.
    line(d,[(hx-3,hy+3),(kx-3,ky+3),(ax-3,ay+1)],DARK if far else SHADE,3)
    line(d,[(kx-3,ky+2),(kx+2,ky+2),(kx+4,ky)],DARK)
    line(d,[(kx-2,ky-2),(kx+2,ky-2)],SHADE)
    if not far: d.point((kx+3,ky+2),fill=ORANGE)
    arr=np.array(part);arr[:84]=0;overlay(im,move(Image.fromarray(arr),(offset,-lift+(1 if far else 0))))
    return im

# At 0.5x game display scale, the whole 64x96 canvas stays unchanged while
# the bent astronaut occupies at most ~36 px from foot to top.
near_offsets=[11,5,-1,-8,-5,5];far_offsets=[-16,-9,0,5,-1,-9]
near_lifts=[0,0,0,0,3,4];far_lifts=[0,3,4,0,0,0];bobs=[1,0,1,1,0,1]
angles=[-58,-66,-72,-58,-46,-50]
crouch=[]
for i in range(6):
    bob=bobs[i];im=blank()
    # Forward lean achieved at the waist; the helmet stays its original dimensions.
    overlay(im,transform(far_arm,(45,43),(41,60+bob),-48+((i+3)%6-2)*3,sx=.88,sy=.76))
    overlay(im,bent_leg(True,far_offsets[i],far_lifts[i],bob))
    overlay(im,bent_leg(False,near_offsets[i],near_lifts[i],bob))
    overlay(im,transform(body,(34,64),(30,77+bob),12,sx=.96,sy=.75))
    overlay(im,move(head,(2,23+bob)))
    overlay(im,transform(near_arm,(23,42),(24,62+bob),angles[i],sx=.89,sy=.75))
    crouch.append(im)
    print('crouch',i,im.getbbox())
# Save prototypes for visual QA before enforcing validation.
write_sheet(crouch,OUT/'researcher_crouch_walk_sheet.png');gif_preview(crouch,OUT/'researcher_crouch_walk_preview.gif',125)
cv=Image.new('RGB',(6*64*3,96*3+28),BG);d=ImageDraw.Draw(cv)
for i,im in enumerate(crouch):
    x=i*64*3;big=im.resize((64*3,96*3),Image.Resampling.NEAREST);cv.paste(big,(x,22),big);d.text((x+8,4),f'Crouch {i+1}',fill='white',font=FONT)
cv.save(OUT/'crouch_contact.png')
for i,im in enumerate(crouch):
    validate_char(im);assert (im.getbbox()[3]-im.getbbox()[1])*.5 < 40

# Environment art matches the previously used wreckage colors, not the bright solid portal treatment.
base=json.loads((ROOT/'throwable_debris'/'manifest.json').read_text())['palette']
pnames=['navy','ink','deep','shadow','brown','rustgray','smoke','steelviolet','gray','silver','blue','slate','steel','steel_hi','warmgray','tan','palegray','ivory','cream','white','rust','burnt','orange','amber','gold','peach']
P=dict(zip(pnames,[tuple(x)+(255,) for x in base]));P.update({'deepteal':(18,83,103,255),'teal':(8,143,158,255),'aqua':(10,201,204,255),'bright':(52,233,237,255),'ice':(130,246,244,255),'blueblack':(10,16,32,255)})
def new(w,h):return Image.new('RGBA',(w,h))
def r(d,b,c):d.rectangle(b,fill=P[c])
def p(d,pts,c):d.polygon(pts,fill=P[c])
def l(d,pts,c,w=1):d.line(pts,fill=P[c],width=w)
def dot(d,x,y,c):d.point((x,y),fill=P[c])
def rivet(d,x,y,hi='silver'):
    dot(d,x,y,'ink');dot(d,x,y-1,hi)

# Shelter: 180x40 clear inner size, outer roof reaches 62px above floor.
# The transparent areas at both sides are intentional open ends; wall is background art.
tunnel=new(200,62);d=ImageDraw.Draw(tunnel)
r(d,(10,22,189,61),'blueblack')
# Dim back-wall cladding; no foreground elements in the 180x40 traversable area.
for x0,x1,drop in [(11,43,0),(45,81,1),(83,118,2),(120,156,0),(158,188,1)]:
    p(d,[(x0,23),(x1,23+drop),(x1,59),(x0+1,60)],'ink')
    l(d,[(x0+1,25),(x1-1,25+drop)],'shadow');l(d,[(x0+1,26),(x0+1,58)],'deep')
    l(d,[(x0+4,55),(x1-3,55)],'deep');l(d,[(x0+5,58),(x1-3,58)],'shadow')
    rivet(d,x0+3,29,'rustgray');rivet(d,x1-3,54,'rustgray')
# Flattened structural seams and occasional warm inspection lamps in the background.
for x in (18,65,134,178):
    r(d,(x,28,x+6,31),'deep');l(d,[(x+1,29),(x+5,29)],'rust');dot(d,x+3,29,'orange')
for x,y in [(22,42),(55,46),(91,37),(127,44),(165,40)]:
    l(d,[(x,y),(x+3,y-2),(x+6,y-2)],'shadow');l(d,[(x+3,y),(x+5,y-1)],'deep')
# Lower shadow and faded back brace, still behind the player.
for x in (14,51,88,125,162):
    l(d,[(x,34),(x+9,41),(x+9,49)],'deep',2);l(d,[(x+1,34),(x+10,41)],'shadow')
# Bent outer roof silhouette, horizontal underside at y=21 despite pressed dents above.
p(d,[(0,14),(6,9),(22,6),(42,5),(52,7),(70,5),(81,7),(94,9),(107,9),(121,5),(141,4),(149,6),(167,4),(187,7),(194,10),(199,14),(199,23),(193,27),(190,25),(190,21),(9,21),(9,25),(6,27),(0,24)],'ink')
p(d,[(1,15),(7,10),(22,8),(42,7),(52,9),(70,7),(81,9),(94,11),(107,11),(121,7),(141,6),(149,8),(167,6),(187,9),(193,12),(198,15),(198,22),(193,25),(191,24),(191,20),(8,20),(8,24),(6,25),(1,23)],'shadow')
# Individually buckled outer metal plates with readable weathering.
for x0,x1,y0,y1 in [(8,38,10,8),(40,72,8,9),(74,105,9,12),(107,139,10,7),(141,168,8,7),(170,191,8,11)]:
    p(d,[(x0,y0),(x1-2,y1),(x1,14),(x1-3,18),(x0+1,18),(x0-1,15)],'ink')
    p(d,[(x0+1,y0+1),(x1-3,y1+1),(x1-1,14),(x1-4,17),(x0+2,17),(x0,15)],'warmgray')
    l(d,[(x0+2,y0+1),(x1-4,y1+1)],'ivory');l(d,[(x0+2,y0+2),(x0+1,15)],'palegray')
    l(d,[(x0+2,17),(x1-4,17)],'rustgray')
    rivet(d,x0+5,14,'cream');rivet(d,x1-6,15,'silver')
# Dents and exposed cables, kept out of the interior.
for x,y in [(32,11),(61,11),(87,13),(115,12),(151,10),(179,13)]:
    l(d,[(x,y),(x+3,y+2),(x+7,y+2)],'smoke');l(d,[(x+2,y),(x+5,y+1)],'palegray')
for x in (19,53,97,130,165):
    r(d,(x,18,x+4,20),'navy');l(d,[(x+1,19),(x+3,19)],'rust')
    dot(d,x+2,19,'orange')
# True ceiling edge; the full 180x40 opening starts at y=22.
l(d,[(10,21),(189,21)],'steel');l(d,[(11,20),(188,20)],'ink')
# Reinforced mouth rims sit OUTSIDE the clear passage, so there is no visual obstruction.
for x0 in (1,191):
    p(d,[(x0,14),(x0+7,14),(x0+7,23),(x0+5,26),(x0,23)],'ink')
    p(d,[(x0+1,15),(x0+6,15),(x0+6,23),(x0+4,24),(x0+1,22)],'tan')
    l(d,[(x0+2,16),(x0+5,16)],'cream');l(d,[(x0+2,18),(x0+5,18)],'rust')
    dot(d,x0+3,20,'orange')
tunnel.save(OUT/'shelter_tunnel.png')

# Connectors fit the existing light deck plane y=2. Left and right are exact mirror variants.
left=new(16,20);d=ImageDraw.Draw(left)
p(d,[(2,2),(15,2),(15,10),(12,12),(8,12),(8,16),(4,16),(4,13),(2,13),(0,11),(0,7),(2,6)],'ink')
p(d,[(3,3),(14,3),(14,9),(11,11),(7,11),(7,15),(5,15),(5,12),(3,12),(1,10),(1,8),(3,7)],'slate')
r(d,(5,3,14,5),'ivory');l(d,[(6,4),(13,4)],'cream');l(d,[(5,6),(14,6)],'warmgray')
r(d,(6,7,13,9),'navy');r(d,(7,7,12,8),'deepteal');dot(d,8,7,'aqua')
p(d,[(1,8),(4,7),(5,8),(5,11),(3,12),(1,10)],'steel');dot(d,2,8,'steel_hi');dot(d,3,10,'rust')
r(d,(5,13,7,15),'rust');dot(d,6,14,'orange');rivet(d,13,8,'steel_hi')
right=left.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
left.save(OUT/'platform_join_left.png');right.save(OUT/'platform_join_right.png')
write_sheet([left,right],OUT/'platform_join_ends_sheet.png')

# Linked seam replaces both loose fittings. 2 equal-size frames, same alpha, subtle glow changes.
def seam(f):
    im=new(24,20);d=ImageDraw.Draw(im)
    p(d,[(0,4),(3,2),(20,2),(23,4),(23,9),(20,12),(17,12),(16,15),(13,16),(10,16),(7,15),(6,12),(3,12),(0,9)],'ink')
    p(d,[(1,4),(4,3),(19,3),(22,4),(22,9),(19,11),(16,11),(15,14),(13,15),(10,15),(8,14),(7,11),(4,11),(1,9)],'slate')
    r(d,(3,2,20,3),'palegray');l(d,[(4,3),(19,3)],'cream');l(d,[(2,5),(21,5)],'warmgray')
    r(d,(3,7,20,9),'navy');r(d,(5,7,18,8),'deepteal');l(d,[(6,7),(17,7)],'aqua' if f==0 else 'bright')
    r(d,(10,4,13,14),'ink');r(d,(11,5,12,13),'teal' if f==0 else 'aqua');l(d,[(11,6),(11,12)],'bright' if f==0 else 'ice')
    for x in [4,19]:rivet(d,x,7,'steel_hi');dot(d,x,10,'orange')
    dot(d,12,15,'aqua' if f==0 else 'bright')
    return im
seams=[seam(i) for i in range(2)];write_sheet(seams,OUT/'platform_join_seam_sheet.png')
gif_preview(seams,OUT/'platform_join_seam_preview.gif',220,5)

# Energy cell: compact recoverable power cartridge, readable at 24x24 with modest cyan pulse.
def cell(f):
    im=new(24,24);d=ImageDraw.Draw(im)
    p(d,[(7,1),(16,1),(16,3),(19,3),(21,6),(21,18),(19,21),(16,21),(16,22),(7,22),(7,21),(4,21),(2,18),(2,6),(4,3),(7,3)],'ink')
    p(d,[(8,2),(15,2),(15,4),(18,4),(20,6),(20,18),(18,20),(15,20),(15,21),(8,21),(8,20),(5,20),(3,18),(3,6),(5,4),(8,4)],'slate')
    r(d,(5,4,18,6),'ivory');l(d,[(5,4),(18,4)],'cream');l(d,[(6,6),(17,6)],'warmgray')
    r(d,(5,17,18,20),'warmgray');l(d,[(5,17),(18,17)],'ivory');l(d,[(6,19),(17,19)],'rust');dot(d,17,19,'orange')
    r(d,(6,7,17,16),'navy');r(d,(7,8,16,15),'deepteal')
    center=['teal','aqua','aqua'][f];hi=['aqua','bright','ice'][f]
    for i in range(3):
        y=8+i*3;r(d,(8,y,15,y+1),center);l(d,[(8,y),(13,y)],hi);dot(d,15,y,'teal')
    dot(d,8,8,'ice' if f==2 else 'bright');rivet(d,4,10,'steel_hi');rivet(d,19,14,'steel_hi')
    # Contacts stay dim, allowing the cell to read as a collectible without a giant halo.
    r(d,(9,2,14,3),'rust');l(d,[(10,2),(13,2)],'orange');r(d,(9,20,14,21),'rustgray')
    return im
cells=[cell(i) for i in range(3)];write_sheet(cells,OUT/'energy_cell_sheet.png');gif_preview(cells,OUT/'energy_cell_preview.gif',[180,150,180],6)

# Attach connectors to actual light assets for a precise alignment test.
platformdir=ROOT/'platform_mass_variants'
truss=Image.open(platformdir/'light_truss.png').convert('RGBA')
solar=Image.open(platformdir/'light_solar_panel.png').convert('RGBA')
# Individual physical deck extent truss [2,94); solar [0,96). Positions show detached and then joined states.
# Anchor coordinates refer to the boundary, not the alpha bbox.
scene_sep=new(224,28);scene_join=new(224,28)
for scene,pa,pb in [(scene_sep,8,122),(scene_join,8,102)]:
    scene.alpha_composite(truss,(pa,2));scene.alpha_composite(solar,(pb,2))
    # Outer fittings: attach top y=2 of each platform to fitting anchor y=2.
    scene.alpha_composite(left,(pa+2-6,2));scene.alpha_composite(right,(pb+96-9,2))
    if scene is scene_sep:
        scene.alpha_composite(right,(pa+94-9,2));scene.alpha_composite(left,(pb-6,2))
    else:
        scene.alpha_composite(seams[1],(pa+94-12,2))
# Compact montage verifies leg poses and the physical 40px tunnel clearance at game scale.
cv=Image.new('RGB',(1000,650),BG);d=ImageDraw.Draw(cv)
d.text((16,9),'JUMP / 64 x 96 per frame',font=FONT,fill='white')
for i,im in enumerate(jump_frames):
    x=18+i*245;y=30;big=im.resize((128,192),Image.Resampling.NEAREST);cv.paste(big,(x,y),big);d.text((x+136,y+83),jump_names[i].upper(),font=FONT,fill='#D7E6ED')
d.text((16,225),'SHELTER / 180 x 40 clear interior — player shown at game scale 0.5',font=FONT,fill='white')
# actual game-scale mockup, player standing on lower edge within the inside.
scene=tunnel.copy();scaled=crouch[2].resize((32,48),Image.Resampling.NEAREST);scene.alpha_composite(scaled,(80,14))
big=scene.resize((600,186),Image.Resampling.NEAREST);cv.paste(big,(16,245),big)
for i,im in enumerate(cells):
    big=im.resize((96,96),Image.Resampling.NEAREST);cv.paste(big,(650+i*110,286),big)
d.text((650,255),'ENERGY CELL / 24 x 24',font=FONT,fill='white')
d.text((16,447),'PLATFORM CONNECTORS / before and after snapping together',font=FONT,fill='white')
for i,(sc,label) in enumerate([(scene_sep,'OPEN'),(scene_join,'LINKED')]):
    big=sc.resize((672,84),Image.Resampling.NEAREST);cv.paste(big,(24,466+i*85),big);d.text((720,492+i*85),label,font=FONT,fill='#D7E6ED')
cv.save(OUT/'priority_assets_preview.png')
# Separate clean preview for the new tunnel (without astronaut).
cv=Image.new('RGB',(640,220),BG);im=tunnel.resize((600,186),Image.Resampling.NEAREST);cv.paste(im,(20,23),im);ImageDraw.Draw(cv).text((20,4),'SHELTER TUNNEL / 200 x 62 outer, 180 x 40 inner',fill='white',font=FONT);cv.save(OUT/'shelter_tunnel_preview.png')

meta={'character':{'frame_size':[64,96],'origin_file_px':[32,95],'game_display_scale_observed':.5,'jump':{'file':'researcher_jump_4_sheet.png','frame_order':jump_names,'source_frame_indices':jump_indices,'note':'Fall uses original pre-land pose for a clear falling silhouette. Original 12-frame sheet is retained unchanged.'},'crouch':{'file':'researcher_crouch_walk_sheet.png','frames':6,'frame_ms':125,'opaque_height_range_px':[min(i.getbbox()[3]-i.getbbox()[1] for i in crouch),max(i.getbbox()[3]-i.getbbox()[1] for i in crouch)],'note':'Already crouched pose. At 0.5x height is ~35px. Do not additionally apply the legacy 0.55 visual squat multiplier unless desired; collision/physics tuning stays separate.'}},'shelter':{'file':'shelter_tunnel.png','outer_size':[200,62],'clear_interior_rect':[10,22,180,40],'floor_baseline_y':62,'note':'Rear wall/interior art; draw player in front. Outer lips beyond the clear width.'},'platform_connectors':{'end_sheet':'platform_join_ends_sheet.png','end_frame_size':[16,20],'order':['left','right'],'left_anchor':[6,2],'right_anchor':[9,2],'seam_sheet':'platform_join_seam_sheet.png','seam_frame_size':[24,20],'seam_frames':2,'seam_anchor':[12,2],'frame_ms':220,'note':'Match anchor to actual deck edge, flat top; hide paired end fittings when snapped and use seam as overlay. No collision change.'},'energy_cell':{'file':'energy_cell_sheet.png','frame_size':[24,24],'frames':3,'frame_ms':[180,150,180],'origin':[12,12]},'note':'No gameplay code modified. All art in this directory.'}
(OUT/'manifest.json').write_text(json.dumps(meta,indent=2),encoding='utf-8')
for im in [tunnel,left,right,*seams,*cells]:
    a=np.asarray(im);assert set(np.unique(a[:,:,3]))<={0,255};assert set(map(tuple,a[a[:,:,3]>0,:]))<=set(P.values())
assert tunnel.size==(200,62)
assert np.array_equal(np.array(seams[0])[:,:,3],np.array(seams[1])[:,:,3])
assert all(np.array_equal(np.array(cells[0])[:,:,3],np.array(im)[:,:,3]) for im in cells[1:])
print('All assets validated:',OUT)
