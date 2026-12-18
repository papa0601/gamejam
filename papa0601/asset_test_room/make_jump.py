"""12-frame jump on the same 64x96, 18-color pixel rig as the walk."""
from pathlib import Path
from collections import deque
import sys
sys.dont_write_bytecode=True
from make_walk import (W,H,S,PAL,blank,move,overlay,transform,leg_pose,
                       far_arm,near_arm,far_leg,near_leg,torso)
from PIL import Image,ImageDraw
import numpy as np

ROOT=Path(__file__).resolve().parent
# Each row: label, body compression, near arm angle, far arm angle,
# near foot (offset, lift, knee flex, hip offset),
# far foot (offset, lift, knee flex, hip offset),
# preview-only jump height, displayed duration (ms).
# The game itself moves the sprite with physics: no world-space trajectory
# is burned into the source sheet.
poses=[
 ('Idle',        0,  0,   0, ( 0, 0, 0, 0), ( 0, 0, 0, 0),  0,150),
 ('Anticipate',  3, 10,  10, ( 1, 0, 3, 1), (-1, 0, 3,-1),  0, 80),
 ('Crouch',      8, 20,  14, ( 1, 0, 7, 2), (-1, 0, 6,-2),  0,100),
 ('Push off',    0,-60, -23, ( 2, 0, 1, 1), (-2, 1, 1,-1),  2, 70),
 ('Rise',        0,-78, -26, (10, 7, 5, 2), (-8, 4, 3,-2), 15, 80),
 ('Tuck',        0,-68, -20, (15,12, 5, 2),(-12, 7, 4,-2), 30, 80),
 ('Apex',        0,-50, -11, (16,13, 4, 2),(-13, 9, 4,-2), 36,100),
 ('Fall',        0,-32,   3, (11, 7, 4, 2), (-9, 5, 3,-2), 28, 80),
 ('Pre-land',    0,-16,  -6, ( 4, 1, 2, 1), (-3, 1, 2,-1), 13, 80),
 ('Impact',      4,-28, -12, ( 1, 0, 4, 1), (-1, 0, 3,-1),  0, 60),
 ('Compress',    8,-14,   4, ( 1, 0, 7, 2), (-1, 0, 6,-2),  0, 90),
 ('Recover',     3, -5,   0, ( 0, 0, 2, 1), ( 0, 0, 2,-1),  0,110),
]
frames=[]
for i,(label,bob,nearang,farang,n,f,height,ms) in enumerate(poses):
    if i==0:
        canvas=S.copy()
    else:
        canvas=blank()
        # Background arm first, then limbs, rebuilt fixed torso/backpack,
        # and front sleeve. No interpolation creates new colors.
        overlay(canvas,transform(far_arm,(45,43),(45-max(0,round((-farang-14)*.35)),43+bob),farang))
        overlay(canvas,leg_pose(far_leg,f[0],f[1],bob,f[2],f[3],True))
        overlay(canvas,leg_pose(near_leg,n[0],n[1],bob,n[2],n[3]))
        overlay(canvas,move(torso,(0,bob)))
        overlay(canvas,transform(near_arm,(23,42),(23,42+bob),nearang))
    frames.append(canvas)

def validate(im,i):
    a=np.asarray(im);alpha=a[...,3];m=alpha==255
    assert set(np.unique(alpha))=={0,255}
    assert {tuple(v) for v in a[m,:3]}<=PAL
    assert not m[0,:].any() and not m[-1,:].any(), ('y clip',i)
    assert not m[:,0].any() and not m[:,-1].any(), ('x clip',i)
    seed=tuple(map(int,np.argwhere(m)[0]));q=deque([seed]);seen={seed}
    while q:
        r,c=q.popleft()
        for dr,dc in [(1,0),(-1,0),(0,1),(0,-1)]:
            rr,cc=r+dr,c+dc
            if 0<=rr<H and 0<=cc<W and m[rr,cc] and (rr,cc) not in seen:
                seen.add((rr,cc));q.append((rr,cc))
    assert len(seen)==m.sum(),('disconnected',i,len(seen),m.sum())
    print(i+1,poses[i][0],im.getbbox(),'opaque pixels',int(m.sum()))
sheet=Image.new('RGBA',(W*len(frames),H))
for i,im in enumerate(frames):
    validate(im,i)
    sheet.alpha_composite(im,(i*W,0))
sheet.save(ROOT/'researcher_jump_sheet.png')
# Frame-by-frame sheet: positions in the real 64x96 game assets.
scale=4
background=(76,84,98)
contact=Image.new('RGB',(W*scale*4,(H*scale+24)*3),background)
for i,im in enumerate(frames):
    tile=Image.new('RGB',(W,H),background)
    ImageDraw.Draw(tile).line((0,95,63,95),fill=(117,125,139))
    tile.paste(im,(0,0),im)
    y=(i//4)*(H*scale+24)+24;x=(i%4)*W*scale
    contact.paste(tile.resize((W*scale,H*scale),Image.Resampling.NEAREST),(x,y))
    ImageDraw.Draw(contact).text((x+7,y-18),f'{i+1:02}  {poses[i][0]}',fill=(244,245,247))
contact.save(ROOT/'researcher_jump_contact.png')
# The GIF demonstrates an example physics trajectory separately from
# the actual asset, with duration tuned for visual anticipation and impact.
preview=[]
pw,ph=80,140
base=ph-1
for i,im in enumerate(frames):
    label,*rest=poses[i]
    height=poses[i][-2]
    tile=Image.new('RGB',(pw,ph),background)
    d=ImageDraw.Draw(tile);d.line((0,base,pw-1,base),fill=(117,125,139))
    tile.paste(im,((pw-W)//2,ph-H-height),im)
    preview.append(tile.resize((pw*4,ph*4),Image.Resampling.NEAREST))
preview.append(preview[0].copy())
durations=[p[-1] for p in poses]+[220]
preview[0].save(ROOT/'researcher_jump_preview.gif',save_all=True,append_images=preview[1:],duration=durations,loop=0,disposal=2,optimize=False)

