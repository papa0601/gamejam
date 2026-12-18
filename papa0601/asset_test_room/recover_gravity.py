from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np, json
from collections import deque
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'gravity_tool'; OUT.mkdir(exist_ok=True)
SOURCE=ROOT/'Lunar gravity cargo tractor.png'
P=np.asarray(json.loads((ROOT/'grappling_hook'/'manifest.json').read_text())['palette'],dtype=np.int32)
a=np.asarray(Image.open(SOURCE).convert('RGB')).astype(np.float32)
key=(a[:,:,1]>a[:,:,0]+25)&(a[:,:,1]>a[:,:,2]+25)&(a[:,:,1]>a[:,:,0]*1.3)&(a[:,:,1]>a[:,:,2]*1.3)
yy,xx=np.where(~key); l,t,r,b=map(int,(xx.min(),yy.min(),xx.max()+1,yy.max()+1))
q=a[t:b,l:r];k=key[t:b,l:r]
# Infer the approximately 19px pitch independently in each axis, then align each grid boundary to the nearest dominant edge. Generated pixels are not perfectly uniform.
def bounds(axis,count):
    length=q.shape[axis];d=np.linalg.norm(np.diff(q,axis=axis),axis=2)
    s=np.r_[0,d.clip(0,100).sum(axis=1-axis),0]
    # Nearby equivalent boundary candidates receive similar reward.
    s=np.maximum.reduce([s,np.roll(s,1)*.9,np.roll(s,-1)*.9]);s=np.sqrt(s);s/=max(1,np.percentile(s,95))
    pitch=length/count;cost={0:(0,[])}
    for j in range(1,count+1):
        target=j*pitch; nxt={}
        positions=[length] if j==count else range(max(1,round(target-26)),min(length-1,round(target+26))+1)
        for x in positions:
            best=None
            for prev,(score,path) in cost.items():
                step=x-prev
                if not 12<=step<=27:continue
                v=score+s[x]-.038*(step-pitch)**2-.0009*(x-target)**2
                if best is None or v>best[0]:best=(v,path+[x])
            if best:nxt[x]=best
        cost=nxt
    return [0]+cost[length][1]
W,H=74,47
xb=bounds(1,W);yb=bounds(0,H)
raw=np.zeros((H,W,4),np.uint8)
for y,(ya,yz) in enumerate(zip(yb,yb[1:])):
    for x,(xa,xz) in enumerate(zip(xb,xb[1:])):
        region=q[ya:yz,xa:xz];fg=~k[ya:yz,xa:xz]
        if fg.mean()<.44:continue
        mx=round((xz-xa)*.23);my=round((yz-ya)*.23)
        mid=region[my:len(region)-my,mx:region.shape[1]-mx]; mf=fg[my:len(region)-my,mx:region.shape[1]-mx]
        rgb=np.median(mid[mf] if mf.any() else region[fg],axis=0)
        raw[y,x,:3]=P[np.argmin(((P-rgb)**2).sum(axis=1))];raw[y,x,3]=255
# Remove any isolated exterior pixel islands (all actual hardware is contiguous).
def clean(a):
    a=a.copy();m=a[:,:,3]>0;seen=np.zeros(m.shape,bool);groups=[]
    for y,x in zip(*np.where(m)):
        if seen[y,x]:continue
        group=[];todo=deque([(int(y),int(x))]);seen[y,x]=True
        while todo:
            yy,xx=todo.popleft();group.append((yy,xx))
            for dy in (-1,0,1):
                for dx in (-1,0,1):
                    y2,x2=yy+dy,xx+dx
                    if 0<=y2<m.shape[0] and 0<=x2<m.shape[1] and m[y2,x2] and not seen[y2,x2]:
                        seen[y2,x2]=True;todo.append((y2,x2))
        groups.append(group)
    for group in sorted(groups,key=len,reverse=True)[1:]:
        for y,x in group:a[y,x]=0
    return a
native=Image.fromarray(clean(raw))
compact=Image.fromarray(clean(np.array(native.resize((48,31),Image.Resampling.NEAREST))))
# Save a preliminary comparison for pixel inspection.
font=ImageFont.load_default(size=12)
cv=Image.new('RGB',(760,540),'#313949');d=ImageDraw.Draw(cv)
for name,im,px,py,z in [('native',native,16,30,6),('compact',compact,485,30,5)]:
    big=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST);cv.paste(big,(px,py),big)
    d.text((px,py-20),f'{name} {im.width} x {im.height}',fill='white',font=font)
cv.save(OUT/'gravity_grid_preview.png')
# grid crossing reference and original anchor locations (in content coordinates).
print('bbox',l,t,r,b,'grid',W,H)
print('anchors native grip and muzzle', [(int(np.searchsorted(xb,x-l,side='right')-1),int(np.searchsorted(yb,y-t,side='right')-1)) for x,y in [(310,710),(1490,450)]])
print('palette colors',len(set(map(tuple,np.array(native)[np.array(native)[:,:,3]>0,:3]))))
# Hand-tune the reduced sprite: maintain the two emitter pads and a clearly readable core.
ink=tuple(P[0])+(255,); navy=tuple(P[2])+(255,); blue=tuple(P[3])+(255,); teal=tuple(P[18])+(255,); aqua=tuple(P[19])+(255,); bright=tuple(P[20])+(255,); ice=tuple(P[21])+(255,); steel=tuple(P[6])+(255,); bevel=tuple(P[7])+(255,)
d=ImageDraw.Draw(compact)
# Core architecture is simplified into intentional solid pixel clusters.
d.ellipse((19,8,35,21),fill=ink)
d.ellipse((20,9,34,20),fill=navy)
d.ellipse((21,10,33,19),fill=teal)
d.ellipse((22,11,32,18),fill=ink)
d.ellipse((24,11,30,18),fill=aqua)
d.ellipse((25,12,29,17),fill=bright)
d.line((25,12,28,12),fill=ice)
# Structural brace fasteners and breaks in the outer cyan band.
for x,y in [(27,9),(21,14),(33,14),(27,19)]:
    d.rectangle((x-1,y-1,x+1,y+1),fill=ink); d.point((x,y),fill=bevel)
# Pad lengths/brightness are intentionally matched; dark border matches the rest of the tool.
for y in (9,19):
    d.rectangle((38,y-1,45,y+1),fill=ink)
    d.rectangle((39,y,44,y),fill=bright)
    d.point((39,y),fill=aqua)
# Restore the missing dark outer edge where the reduced grip meets transparency.
for x,y in [(1,11),(1,27),(1,28),(2,28),(2,29),(3,30),(9,29),(12,3),(35,24)]:
    if compact.getpixel((x,y))[3]:d.point((x,y),fill=ink)
# Core center and fixed pads may brighten when a gravity link is active without changing silhouette or anchors.
def energized(im):
    a=np.array(im);opaque=a[:,:,3]>0
    for fr,to in [(P[18],P[19]),(P[19],P[20]),(P[20],P[21])]:
        mask=opaque & (np.array(im)[:,:,:3]==fr).all(axis=2);a[mask,:3]=to
    return Image.fromarray(a)

def padded(im,n):
    p=Image.new('RGBA',(im.width+2*n,im.height+2*n));p.alpha_composite(im,(n,n));return p

records={}
for variant,im,n,grip,muzzle in [('native',native,2,(10,35),(73,21)),('compact',compact,1,(7,23),(47,14))]:
    folder=OUT/variant;folder.mkdir(exist_ok=True)
    idle=padded(im,n);active=padded(energized(im),n)
    for filename,img in [('gravity_item.png',idle),('gravity_body.png',idle),('gravity_body_active.png',active)]:
        img.save(folder/filename)
        a=np.array(img);mask=a[:,:,3]>0
        assert set(np.unique(a[:,:,3]))=={0,255}
        assert set(map(tuple,a[mask,:3])) <= set(map(tuple,P))
        assert not(mask[0,:].any() or mask[-1,:].any() or mask[:,0].any() or mask[:,-1].any())
        assert np.array_equal(a,clean(a))
    assert np.array_equal(np.array(idle)[:,:,3],np.array(active)[:,:,3])
    records[variant]={'content_size':list(im.size),'file_size':list(idle.size),'padding':n,'scale_relative_to_native':im.width/native.width,
        'item':f'{variant}/gravity_item.png','body':f'{variant}/gravity_body.png','active_body':f'{variant}/gravity_body_active.png',
        'grip_anchor_file_px':[grip[0]+n,grip[1]+n], 'muzzle_anchor_file_px':[muzzle[0]+n,muzzle[1]+n]}
    print(variant,records[variant])
manifest={'source':SOURCE.name,'orientation':'right','grid_pitch_estimate_px':19,'palette':P.tolist(),'variants':records,
    'notes':'Item and mounted body use the same silhouette, since both emitter prongs are fixed. Active is a palette-only variant. Coordinates are relative to the padded PNG, zero-based. Muzzle anchor at the midpoint of the fork tips; transparent gap intentional. Rotate around grip and transform muzzle with the body. Use nearest filtering. No projectile or separate detachable head.'}
(OUT/'tool_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
# Update the VFX manifest by preserving all previous effect metadata.
fxmanifest=OUT/'manifest.json'
if fxmanifest.exists():
    meta=json.loads(fxmanifest.read_text());meta['tool_assets_manifest']='tool_manifest.json';fxmanifest.write_text(json.dumps(meta,indent=2),encoding='utf-8')

# Clean presentation of both versions + active variant and comparison against the 96px actor.
bg='#313949';cv=Image.new('RGB',(800,490),bg);d=ImageDraw.Draw(cv)
for label,im,x,y,z in [('NATIVE / 74x47',native,20,35,5),('COMPACT / 48x31',compact,435,35,5),('ACTIVE / 48x31',energized(compact),435,230,5)]:
    big=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST);cv.paste(big,(x,y),big);d.text((x,y-19),label,fill='white',font=font)
actor=Image.open(ROOT/'researcher_idle_96.png').convert('RGBA')
for label,im,x,y in [('Player',actor,15,288),('Compact',compact,111,340),('Native',native,187,327)]:
    big=im.resize((im.width*2,im.height*2),Image.Resampling.NEAREST);cv.paste(big,(x,y),big)
# Separate actual-scale comparison avoids overlapping the main overview.
cv=Image.new('RGB',(800,420),bg);d=ImageDraw.Draw(cv)
for label,im,x,y,z in [('NATIVE / 74x47',native,20,35,5),('COMPACT / 48x31',compact,440,35,5),('ACTIVE / 48x31',energized(compact),440,235,5)]:
    big=im.resize((im.width*z,im.height*z),Image.Resampling.NEAREST);cv.paste(big,(x,y),big);d.text((x,y-19),label,fill='white',font=font)
cv.save(OUT/'gravity_sprite_preview.png')
compare=Image.new('RGB',(670,236),bg);d=ImageDraw.Draw(compare)
for label,im,x,y in [('96px character',actor,20,25),('Compact',compact,200,140),('Native',native,380,108)]:
    big=im.resize((im.width*2,im.height*2),Image.Resampling.NEAREST);compare.paste(big,(x,y),big);d.text((x,6),label,fill='white',font=font)
compare.save(OUT/'gravity_scale_comparison.png')
# Rebuild the earlier link preview using the FINAL gravity gun, not the old grappling proxy.
def loadframes(name):
    entry=meta['effects'][name]; im=Image.open(OUT/entry['file']).convert('RGBA');w,h=entry['frame_size']
    return [im.crop((i*w,0,(i+1)*w,h)) for i in range(entry['frames'])]
if fxmanifest.exists():
    fs={name:loadframes(name) for name in meta['effects']}
    idle=Image.open(OUT/'compact'/'gravity_body.png').convert('RGBA'); active=Image.open(OUT/'compact'/'gravity_body_active.png').convert('RGBA')
    debris=Image.open(ROOT/'throwable_debris'/'compact'/'07_instrument_casing.png').convert('RGBA')
    if max(debris.size)>26:
        factor=26/max(debris.size); debris=debris.resize(tuple(max(1,round(n*factor)) for n in debris.size),Image.Resampling.NEAREST)
    gunpos=(12,25); ax,ay=records['compact']['muzzle_anchor_file_px'];src=(gunpos[0]+ax,gunpos[1]+ay);dst=(180,src[1]);length=dst[0]-src[0]
    seq=[]
    for f in range(24):
        scene=Image.new('RGBA',(224,84)); scene.alpha_composite(active if f<16 else idle,gunpos)
        def blit(im,pos,anchor):scene.alpha_composite(im,(pos[0]-anchor[0],pos[1]-anchor[1]))
        if f<16:
            strip=Image.new('RGBA',(length,12))
            for x in range(0,length,32):strip.paste(fs['gravity_beam_tile'][f%8],(x,0))
            blit(strip,src,(0,5));blit(fs['gravity_muzzle'][f%8],src,(7,12));blit(fs['gravity_target_field'][f%8],dst,(20,20))
        blit(debris,dst,(debris.width//2,debris.height//2))
        if f<8:blit(fs['gravity_lock_on'][f],dst,(20,20))
        if f>=16:
            blit(fs['gravity_release'][f-16],src,(20,20));blit(fs['gravity_release'][f-16],dst,(20,20))
        bg=Image.new('RGB',(672,252),'#242B38');sc=scene.resize(bg.size,Image.Resampling.NEAREST);bg.paste(sc,(0,0),sc)
        draw=ImageDraw.Draw(bg);draw.text((12,9),'GRAVITY LINK / COMPACT WEAPON',fill='#A7C9D6',font=font)
        draw.text((12,229),'LOCK' if f<8 else 'PULL' if f<16 else 'RELEASE',fill='#EDF6FD',font=font)
        seq.append(bg)
    seq[10].save(OUT/'gravity_link_demo.png');seq[0].save(OUT/'gravity_link_demo.gif',save_all=True,append_images=seq[1:],duration=80,loop=0,disposal=2,optimize=False)
