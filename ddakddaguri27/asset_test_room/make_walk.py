from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np, math

ROOT=Path(__file__).resolve().parent
W,H=64,96
S=Image.open(ROOT/'researcher_idle_96.png').convert('RGBA')
A=np.asarray(S)
PAL={tuple(p) for p in A[A[...,3]==255,:3]}
INK=(14,31,62,255)
NAVY=(20,38,72,255)
BLUE=(32,53,91,255)
MID=(49,71,113,255)
CREAM=(243,220,200,255)
LIGHT=(224,202,187,255)
LAV=(195,181,177,255)
SHADE=(173,166,170,255)
DARK=(147,137,145,255)
DEEP=(127,115,128,255)
ORANGE=(240,137,46,255)
def blank(): return Image.new('RGBA',(W,H),(0,0,0,0))
def paint(im,pts,color): ImageDraw.Draw(im).polygon(pts,fill=color)
def mask(pts):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(pts,fill=255); return m
def extract(pts):
    m=mask(pts); b=blank();b.paste(S,(0,0),m);return b
def move(im,xy):
    b=blank();b.paste(im,xy);return b
def overlay(dst,src,xy=(0,0)):
    dst.alpha_composite(src,xy)
def transform(im,src,dst,angle=0,sx=1,sy=1):
    # Inverse affine map; nearest-neighbor resampling only.
    theta=math.radians(angle);c=math.cos(theta);s=math.sin(theta)
    # image coordinates: positive angles make a hanging arm swing left.
    a,b,k,d=c/sx,s/sx,-s/sy,c/sy
    e=src[0]-a*dst[0]-b*dst[1];f=src[1]-k*dst[0]-d*dst[1]
    return im.transform((W,H),Image.Transform.AFFINE,(a,b,e,k,d,f),Image.Resampling.NEAREST)
def recolor(img,mapping):
    arr=np.array(img)
    orig=arr.copy()
    for old,new in mapping.items():
        ix=(orig[...,:3]==old[:3]).all(axis=2)&(orig[...,3]>0)
        arr[ix,:3]=new[:3]
    return Image.fromarray(arr)

NA=[(19,37),(25,37),(29,40),(32,43),(32,49),(30,53),(28,56),(26,59),(25,61),(26,64),(26,67),(24,70),(22,72),(18,72),(15,70),(13,68),(13,62),(12,59),(12,55),(13,51),(15,48),(16,43)]
FA=[(47,41),(51,41),(53,44),(53,50),(55,54),(56,58),(56,61),(58,63),(58,67),(56,70),(53,71),(51,70),(49,67),(50,62),(49,59),(48,54),(47,50)]
NL=[(25,61),(33,61),(38,63),(39,65),(38,68),(36,71),(35,75),(33,78),(31,82),(31,84),(34,86),(35,90),(35,94),(14,95),(13,89),(15,84),(17,81),(16,77),(16,72),(19,69),(24,68),(26,66)]
FL=[(35,62),(47,62),(51,64),(52,69),(51,74),(49,78),(48,81),(51,83),(54,85),(56,89),(56,94),(34,94),(34,85),(34,80),(35,75),(36,71),(38,68),(39,65)]
near_arm=extract(NA)
# The lower backpack silhouette intersects the original shoulder/arm mask.
# Keep those pixels on the fixed pack rather than moving them with the arm.
pack_edge={50:12,51:12,52:12,53:12,54:11,55:11,56:11,57:11,
           58:12,59:12,60:13,61:13,62:13,63:13}
arm_arr=np.array(near_arm)
for y,x in pack_edge.items():
    arm_arr[y,:x+1]=0
near_arm=Image.fromarray(arm_arr)
# Restore the far upper sleeve hidden behind the front plate; reuse the near
# arm shape at a narrowed width, then apply only existing darker suit colors.
far_arm=blank()
paint(far_arm,[(43,40),(48,40),(51,43),(52,48),(52,52),(54,56),(54,60),(55,63),(55,67),(53,69),(50,69),(47,67),(47,62),(48,59),(47,55),(45,52),(43,48)],INK)
paint(far_arm,[(44,41),(48,41),(50,44),(51,49),(51,53),(53,57),(53,60),(50,61),(48,58),(48,55),(46,51),(44,48)],LIGHT)
paint(far_arm,[(44,42),(46,42),(46,47),(48,52),(49,55),(49,57),(48,58),(47,54),(45,50),(44,47)],SHADE)
paint(far_arm,[(46,49),(48,48),(51,49),(51,50),(48,50),(47,51)],DARK)
paint(far_arm,[(48,55),(50,54),(52,55),(52,56),(50,56),(49,57)],SHADE)
paint(far_arm,[(49,60),(53,59),(53,61),(49,62)],NAVY)
paint(far_arm,[(49,62),(53,61),(54,63),(54,66),(53,68),(50,68),(48,66),(48,64)],LIGHT)
paint(far_arm,[(48,65),(50,67),(51,67),(51,68),(50,68),(48,67)],SHADE)
paint(far_arm,[(52,65),(53,64),(53,66),(52,67)],DARK)

near_leg=blank()
paint(near_leg,[(22,61),(35,61),(39,64),(37,70),(33,76),(19,76),(17,72),(19,66)],INK)
paint(near_leg,[(23,62),(34,62),(37,64),(35,69),(32,74),(20,74),(19,70),(21,65)],CREAM)
paint(near_leg,[(21,65),(23,68),(22,72),(24,75),(20,75),(19,70)],SHADE)
overlay(near_leg,extract(NL))
far_leg=blank()
paint(far_leg,[(36,61),(47,61),(51,65),(50,71),(47,76),(35,76),(34,72),(36,67)],INK)
paint(far_leg,[(37,62),(46,62),(49,65),(48,70),(45,75),(36,75),(35,72)],LIGHT)
paint(far_leg,[(36,65),(38,67),(36,71),(38,74),(35,75),(34,72)],SHADE)
overlay(far_leg,extract(FL))
# Tint the far leg only subtly to retain orange edge light and recognizable boot.
far_leg=recolor(far_leg,{CREAM:LIGHT,LAV:SHADE})

# Construct the small hidden section of torso and belt, then preserve all
# remaining pixels from the original master. Front chest panel is preserved.
torso=blank()
# Paint the concealed lower half of the life-support pack first. The two
# shell faces continue behind the swinging sleeve as one fixed object.
pack=blank()
paint(pack,[(6,47),(16,47),(18,49),(18,59),(17,62),(15,64),(10,64),
            (8,63),(6,61),(6,51),(5,49)],INK)
paint(pack,[(7,49),(13,49),(13,53),(12,54),(7,54)],MID)
paint(pack,[(14,49),(17,49),(17,53),(13,54),(13,51)],BLUE)
paint(pack,[(7,54),(12,54),(13,55),(13,60),(12,62),(9,62),(7,60)],CREAM)
paint(pack,[(7,59),(9,60),(12,60),(13,61),(12,62),(9,62),(7,60)],(186,161,153,255))
paint(pack,[(14,54),(17,53),(17,59),(16,62),(14,63),(13,62),(13,60),(14,58)],SHADE)
paint(pack,[(16,54),(17,54),(17,59),(16,61),(16,62),(15,62),(15,60)],DARK)
# Preserve all actually visible original pixels along the pack's lower face.
pack_pixels=np.array(S).copy()
pack_keep=np.zeros((H,W),dtype=bool)
for y,x in pack_edge.items():
    pack_keep[y,:x+1]=True
pack_pixels[~pack_keep]=0
overlay(pack,Image.fromarray(pack_pixels))
overlay(torso,pack)
paint(torso,[(20,38),(27,36),(40,39),(49,41),(51,46),(51,59),(49,64),(44,67),(28,67),(21,63),(17,55),(17,49),(19,43)],INK)
paint(torso,[(21,40),(27,38),(40,40),(48,43),(49,48),(49,59),(47,63),(43,65),(28,65),(22,61),(19,54),(19,49)],CREAM)
# Uncovered suit folds, side padding and the backpack strap behind the arm.
paint(torso,[(20,43),(22,41),(23,42),(21,46),(21,52),(24,58),(25,60),(23,62),(20,59),(18,54),(18,49)],SHADE)
paint(torso,[(24,40),(27,40),(31,46),(32,51),(30,55),(27,58),(24,57),(28,53),(29,50),(28,46)],BLUE)
paint(torso,[(25,41),(27,41),(30,47),(30,50),(29,53),(28,53),(29,50),(28,46)],MID)
paint(torso,[(19,58),(24,59),(29,60),(34,60),(34,63),(27,63),(22,62),(19,61)],INK)
paint(torso,[(21,59),(26,60),(32,61),(32,62),(26,62),(21,61)],BLUE)
# Reuse original untouched head, backpack, and visible torso. Exclude the
# arm masks, along with the legs below the pelvis.
orig=np.array(S).copy()
nmask=np.asarray(mask(NA))>0
fmask=np.asarray(mask(FA))>0
Y,X=np.indices((H,W))
keep=(Y<=61)&~nmask&~fmask
# restore helmet even where the near-arm cut meets the collar
keep |= (Y<=38)&(X>=17)&(X<=57)
# visible pelvic shell continues between the leg roots
keep |= (Y>=62)&(Y<=66)&(X>=26)&(X<=49)&~fmask&~nmask
keep &= ~((Y>=39)&(X>=50))
for y,x in pack_edge.items():
    keep[y,:x+1]=True
orig[~keep]=0
overlay(torso,Image.fromarray(orig))
# Preserve chest panel right perimeter, which the rough far-arm cut overlapped.
panel=(Y>=44)&(Y<=55)&(X>=34)&(X<=48)
orig=np.array(S).copy();orig[~panel]=0
overlay(torso,Image.fromarray(orig))

# Rowwise discrete deformation: the hip stays locked to the torso, the knee
# bends independently, and the boot moves as a rigid cluster, not a smear.
# Source rows from hip to ankle are mapped to integer target rows. No
# interpolated RGB is ever introduced.
def leg_pose(part,offset,lift,bob,flex,hip_dx,far=False):
    # Preserve the actual boot; redraw the fabric between hip and ankle
    # along a bent articulated path. The pixel boundaries are explicit.
    hx=(43 if far else 29)+hip_dx
    hy=63+bob
    ax=(43 if far else 24)+offset
    ay=84-lift+(1 if far else 0)
    ky=round(hy+(ay-hy)*.60)
    kx=round(hx+(ax-hx)*.49+flex*.72+1)
    tx=round(hx+(kx-hx)*.47)
    ty=round(hy+(ky-hy)*.47)
    sx=round(kx+(ax-kx)*.50)
    sy=round(ky+(ay-ky)*.55)
    foot=blank()
    old=np.array(part).copy()
    old[:84]=0
    overlay(foot,move(Image.fromarray(old),(offset,-lift+(1 if far else 0))))
    im=blank()
    pts=[(hx,hy,6),(tx,ty,8),(kx,ky,7),(sx,sy,7),(ax,ay+1,6)]
    def polyline_shape(pts,pad=0):
        return [(x-w+pad,y) for x,y,w in pts]+[(x+w-pad,y) for x,y,w in reversed(pts)]
    paint(im,polyline_shape(pts),INK)
    paint(im,polyline_shape([(hx,hy+1,6),(tx,ty,8),(kx,ky,7),(sx,sy,7),(ax,ay+1,6)],1),
          LIGHT if far else CREAM)
    shadow= DARK if far else SHADE
    paint(im,[(hx-5,hy+1),(tx-7,ty),(kx-6,ky),(sx-6,sy),(ax-5,ay+1),
              (ax-1,ay+1),(sx-3,sy),(kx-2,ky),(tx-3,ty),(hx-2,hy+1)],shadow)
    # Fabric fold on thigh, then the thicker pressure-suit knee cuff.
    if ty+1<ky:
        paint(im,[(tx-5,ty),(tx-2,ty+1),(tx+3,ty+1),(tx+5,ty),
                  (tx+5,ty+1),(tx+3,ty+2),(tx-2,ty+2),(tx-5,ty+1)],shadow)
    # Imply the accordion joint via two fixed-palette contour clusters.
    paint(im,[(kx-6,ky),(kx-3,ky+1),(kx+3,ky+1),(kx+6,ky),
              (kx+6,ky+2),(kx+2,ky+3),(kx-3,ky+3),(kx-6,ky+2)],DARK)
    if ky+3<ay:
        paint(im,[(sx-6,sy),(sx-2,sy+1),(sx+3,sy+1),(sx+6,sy),
                  (sx+6,sy+1),(sx+2,sy+2),(sx-2,sy+2),(sx-6,sy+1)],DEEP)
    # Small orange rim cluster above boot and a familiar scuff on near thigh.
    if not far:
        sc=(186,161,153,255)
        paint(im,[(tx+2,ty-1),(tx+4,ty-2),(tx+5,ty-1),(tx+3,ty+1),(tx+1,ty+1)],sc)
    paint(im,[(ax+5,ay-2),(ax+6,ay-2),(ax+6,ay),(ax+4,ay)],ORANGE if not far else (249,186,149,255))
    # Boot and ankle overlap; this prevents gaps during the lifted pose.
    overlay(im,foot)
    return im

def render_walk():
    # Near and far legs move in anti-phase. Both contact legs move back at a
    # consistent pace while the other one progresses through the swing.
    offsets=[8,3,-3,-8,-8,-4,2,7]
    lifts=[0,0,0,0,1,5,7,3]
    flexes=[0,0,1,1,2,4,5,3]
    bobs=[1,2,1,0,1,2,1,0]
    # Positive angles swing the hanging arm backwards; the near arm moves
    # opposite its corresponding leg.
    angles=[14,9,1,-10,-14,-9,1,10]
    frames=[]
    for i in range(8):
        k=(i+4)%8
        bob=bobs[i]
        canvas=blank()
        # Far arm behind backpack/torso. Original shoulder stays anchored.
        fa=transform(far_arm,(45,43),(45,43+bob),angles[k]*.9-5)
        overlay(canvas,fa)
        overlay(canvas,leg_pose(far_leg,offsets[k]-8,lifts[k],bob,flexes[k],-3,True))
        overlay(canvas,leg_pose(near_leg,offsets[i]+8,lifts[i],bob,flexes[i],3))
        overlay(canvas,move(torso,(0,bob)))
        na=transform(near_arm,(23,42),(23,42+bob),angles[i])
        overlay(canvas,na)
        frames.append(canvas)

    # Verify the actual frame data and keep all artifacts inside this directory.
    sheet=Image.new('RGBA',(W*8,H))
    for i,im in enumerate(frames):
        a=np.array(im);alpha=a[...,3]
        colors={tuple(p) for p in a[alpha==255,:3]}
        assert colors<=PAL, (i,colors-PAL)
        assert set(np.unique(alpha))<= {0,255}
        print(i+1, im.getbbox(),len(colors))
        sheet.alpha_composite(im,(i*W,0))
    sheet.save(ROOT/'researcher_walk_sheet.png')
    # Integer scaled, dark neutral background for timing inspection.
    zoom=5
    gif=[]
    contact=Image.new('RGB',(W*zoom*4,H*zoom*2+52),(76,84,98))
    for i,f in enumerate(frames):
        bg=Image.new('RGB',(W,H),(76,84,98))
        # Subtle one-pixel floor under the sprite, only in previews.
        ImageDraw.Draw(bg).line((0,95,63,95),fill=(117,125,139))
        bg.paste(f,(0,0),f)
        bg=bg.resize((W*zoom,H*zoom),Image.Resampling.NEAREST)
        gif.append(bg)
        col=i%4;row=i//4
        x=col*W*zoom;y=row*(H*zoom+26)+18
        contact.paste(bg,(x,y))
        ImageDraw.Draw(contact).text((x+8,y-16),f'{i+1}',fill=(220,230,244))
    gif[0].save(ROOT/'researcher_walk_preview.gif',save_all=True,append_images=gif[1:],duration=100,loop=0,disposal=2,optimize=False)
    contact.save(ROOT/'researcher_walk_contact.png')

if __name__ == "__main__":
    render_walk()
