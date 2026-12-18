from pathlib import Path
import json, random
from PIL import Image,ImageDraw,ImageFont
import numpy as np

ROOT=Path(__file__).resolve().parent
OUT=ROOT/'platform_mass_variants'; OUT.mkdir(exist_ok=True)
BASE=json.loads((ROOT/'throwable_debris'/'manifest.json').read_text())['palette']
NAMES=['navy','ink','deep','shadow','brown','rustgray','smoke','steelviolet','gray','silver','blue','slate','steel','steel_hi','warmgray','tan','palegray','ivory','cream','white','rust','burnt','orange','amber','gold','peach']
P=dict(zip(NAMES,[tuple(v)+(255,) for v in BASE])); rng=random.Random(57)
def new(w,h):return Image.new('RGBA',(w,h))
def poly(d,pts,c):d.polygon(pts,fill=P[c])
def line(d,pts,c,w=1):d.line(pts,fill=P[c],width=w)
def rect(d,box,c):d.rectangle(box,fill=P[c])
def pt(d,x,y,c):d.point((x,y),fill=P[c])
def ellipse(d,box,c):d.ellipse(box,fill=P[c])

def deck(d,x0,x1,y=2,thick=5):
    # Flat continuous standable upper edge; all texture stays below it.
    rect(d,(x0,y,x1,y+thick-1),'ink')
    line(d,[(x0,y),(x1,y)],'palegray')
    line(d,[(x0+1,y+1),(x1-1,y+1)],'cream')
    line(d,[(x0+1,y+2),(x1-1,y+2)],'warmgray')
    if thick>=5:line(d,[(x0+1,y+3),(x1-1,y+3)],'shadow')
    for x in range(x0+8,x1,17):
        line(d,[(x,y+1),(x+2,y+1)],'white');pt(d,x+3,y+2,'smoke')

def bolt(d,x,y,hi='steel_hi'):
    pt(d,x,y,'ink');pt(d,x,y-1,hi)

def scuff(d,x,y,kind=0):
    if kind%3==0:line(d,[(x,y),(x+2,y),(x+3,y+1)],'warmgray')
    elif kind%3==1:line(d,[(x,y),(x+1,y+1)],'smoke')
    else:pt(d,x,y,'rustgray')

def cable(d,pts):
    line(d,pts,'ink',3);line(d,pts,'rust',1); x,y=pts[-1];pt(d,x,y,'orange')

# The first light deck is genuinely hollow: thin structural members over transparency.
def truss():
    im=new(96,24);d=ImageDraw.Draw(im);a,b=2,93
    # Uneven underside silhouette, deliberate empty triangular bays.
    for x0,x1,by in [(5,25,15),(25,45,17),(45,65,15),(65,90,14)]:
        line(d,[(x0,6),(x0+6,by),(x1,by-1),(x1-2,6)],'ink',4)
        line(d,[(x0+1,7),(x0+7,by-1),(x1-1,by-2),(x1-3,7)],'slate',2)
        line(d,[(x0+2,7),(x0+7,by-2),(x1-1,by-3)],'steel_hi')
        line(d,[(x0+6,by-1),(x1-3,7)],'ink',3)
        line(d,[(x0+6,by-2),(x1-4,7)],'steel')
    # Severed brackets and a small protruding cable.
    poly(d,[(3,5),(12,5),(10,10),(7,13),(4,11)],'ink')
    poly(d,[(4,5),(10,5),(8,9),(6,10)],'ivory')
    poly(d,[(86,5),(93,5),(91,11),(87,13),(84,11)],'ink')
    poly(d,[(87,5),(92,5),(90,10),(87,10)],'tan')
    for x,y in [(12,15),(32,17),(52,15),(74,14)]:
        rect(d,(x,y,x+3,y+2),'ink');line(d,[(x,y+1),(x+2,y+1)],'rust')
        pt(d,x+1,y+1,'orange')
    cable(d,[(46,16),(48,19),(53,20),(55,18)])
    deck(d,a,b,thick=5)
    return im

def solar():
    im=new(96,24);d=ImageDraw.Draw(im)
    # Panel face, thin rigid aluminum edge; open damaged support below.
    poly(d,[(0,4),(95,4),(95,11),(91,14),(77,14),(74,16),(60,15),(39,15),(36,13),(10,13),(6,11),(0,10)],'ink')
    rect(d,(1,5,94,10),'blue')
    for x in range(3,94,11):
        xe=min(x+8,93)
        rect(d,(x,6,xe,9),'navy');line(d,[(x,6),(xe,6)],'steel');line(d,[(x,8),(xe,8)],'blue')
        pt(d,x+1,7,'slate')
    for x0,x1,y in [(2,36,11),(40,76,12),(80,93,11)]:
        line(d,[(x0,y),(x1,y)],'silver');line(d,[(x0,y+1),(x1,y+1)],'smoke')
    # Crack with missing tile corner, interrupted metallic face.
    poly(d,[(35,5),(40,5),(39,8),(42,9),(39,12),(36,10),(37,8)],'ink')
    line(d,[(35,6),(37,8),(36,10)],'steel_hi')
    poly(d,[(72,9),(78,9),(80,12),(76,14),(73,12)],'deep');line(d,[(72,10),(76,12)],'rustgray')
    # Sparse lightweight mounts with open spaces between.
    for x,y in [(12,13),(47,14),(83,13)]:
        poly(d,[(x-2,y),(x+5,y),(x+3,y+4),(x+1,y+6),(x-1,y+4)],'ink')
        poly(d,[(x,y),(x+3,y),(x+2,y+4),(x+1,y+3)],'slate');pt(d,x+1,y+5,'rust')
    cable(d,[(65,14),(66,17),(71,19),(74,17),(77,18)])
    deck(d,0,95,thick=3)
    return im

def foil():
    im=new(96,24);d=ImageDraw.Draw(im);a,b=3,92
    # Thermal blanket hangs in torn sections from the thin top rail.
    strips=[[(4,6),(21,6),(20,10),(17,15),(15,14),(12,20),(10,15),(5,13)],
            [(24,6),(42,6),(40,11),(44,14),(37,13),(34,18),(32,14),(27,15)],
            [(48,6),(65,6),(66,11),(61,14),(59,21),(55,16),(52,17),(50,12)],
            [(68,6),(92,6),(89,13),(85,18),(81,16),(76,19),(77,13),(70,12)]]
    for i,pts in enumerate(strips):
        poly(d,pts,'ink');x=pts[0][0];r=pts[1][0]
        poly(d,[(x+1,7),(r-1,7),(r-3,10),(x+5,13),(x+2,11)],'palegray')
        poly(d,[(x+3,8),(r-3,7),(r-5,11),(x+6,12),(x+4,14)],'ivory')
        poly(d,[(x+5,8),(x+9,7),(x+7,12),(x+4,12)],'white')
        poly(d,[(x+7,13),(r-3,11),(r-6,14),(x+8,17)],'warmgray')
        line(d,[(x+4,14),(x+7,14),(x+9,12)],'silver')
        line(d,[(x+6,10),(x+8,11),(x+10,10)],'smoke')
        if i in (0,2):line(d,[(x+6,16),(x+7,18)],'tan');pt(d,x+7,19,'rust')
    # Thin exposed metal struts where the blanket is missing.
    for x in (22,44,66):line(d,[(x,6),(x+1,11)],'ink',3);line(d,[(x,7),(x+1,10)],'slate')
    deck(d,a,b,thick=4)
    for x in range(8,88,13):pt(d,x,5,'rustgray')
    return im

# Compose a continuous heavy object first; slicing afterward guarantees a seam-free join.
H=new(260,40);d=ImageDraw.Draw(H)
outline=[(0,5),(259,5),(259,17),(254,21),(251,27),(244,28),(244,32),(237,34),(232,33),(227,38),(211,38),(207,35),(199,36),(193,32),(183,33),(177,37),(165,37),(160,39),(139,39),(133,35),(118,35),(111,39),(99,38),(95,35),(84,36),(78,33),(68,35),(60,32),(52,34),(43,29),(37,34),(27,32),(23,27),(14,28),(9,22),(3,21),(0,14)]
poly(d,outline,'ink')
poly(d,[(1,6),(258,6),(256,16),(250,25),(243,27),(242,31),(232,32),(225,36),(213,36),(209,33),(198,34),(193,30),(181,31),(174,35),(163,35),(159,37),(140,37),(134,33),(117,33),(110,37),(101,36),(95,33),(85,34),(78,31),(68,33),(60,30),(52,32),(43,27),(37,32),(29,30),(24,25),(15,26),(10,20),(4,19)],'deep')
# Understructure: transverse ribs and compressed metal behind the panels.
for x in range(9,254,12):
    line(d,[(x,8),(x+2,20),(x+5,27)],'navy',3);line(d,[(x+1,9),(x+3,20)],'blue')
for x0,x1,y in [(11,38,25),(45,75,29),(90,114,32),(138,160,35),(173,195,30),(212,231,34),(235,245,29)]:
    line(d,[(x0,y),(x1,y)],'brown',2);line(d,[(x0+1,y+1),(x1-1,y+1)],'rust')
    for x in range(x0+4,x1,9):pt(d,x,y+1,'orange')

# LEFT: overlapped, buckled armor plating with thick bevels.
for x0,x1,bottom in [(3,30,24),(31,58,29),(59,81,26)]:
    poly(d,[(x0,7),(x1,7),(x1,18),(x1-3,bottom),(x0+6,bottom),(x0+1,bottom-5)],'ink')
    poly(d,[(x0+1,8),(x1-1,8),(x1-2,18),(x1-5,bottom-1),(x0+7,bottom-1),(x0+3,bottom-5)],'warmgray')
    poly(d,[(x0+2,9),(x1-2,9),(x1-4,17),(x1-7,bottom-4),(x0+7,bottom-4),(x0+4,bottom-6)],'palegray')
    line(d,[(x0+3,9),(x1-3,9)],'ivory');line(d,[(x0+4,10),(x0+5,bottom-6)],'cream')
    line(d,[(x0+7,bottom-3),(x1-6,bottom-3)],'smoke');line(d,[(x1-5,bottom-2),(x1-2,18)],'rustgray')
    for x,y in [(x0+5,12),(x1-6,12),(x0+10,bottom-5),(x1-8,bottom-5)]:bolt(d,x,y,'ivory')
# Battle damage / peeled section, cutouts & rivet plate.
poly(d,[(23,13),(28,13),(26,16),(28,18),(24,22),(21,21),(24,17)],'deep')
line(d,[(23,14),(25,15),(24,18),(22,20)],'tan')
poly(d,[(49,11),(55,9),(56,16),(53,21),(48,23),(45,22)],'smoke')
poly(d,[(50,12),(54,11),(54,16),(52,20),(48,21)],'silver')
line(d,[(48,23),(52,22),(55,18)],'rust')
rect(d,(63,12,75,20),'ink');rect(d,(64,13,74,19),'navy')
for x in range(65,74,3):line(d,[(x,14),(x,18)],'slate')
line(d,[(65,13),(73,13)],'steel_hi')
for x,y in [(10,18),(16,12),(35,22),(38,14),(57,24),(68,22),(73,10)]:scuff(d,x,y,x)

# CENTER: contained reactor chamber; wide ribbed cylinder and heat-shielded brackets.
poly(d,[(82,7),(177,7),(177,24),(172,30),(165,32),(96,32),(86,28),(82,19)],'ink')
poly(d,[(84,8),(175,8),(175,23),(170,28),(164,30),(97,30),(88,26),(84,19)],'shadow')
rect(d,(96,11,163,25),'navy');rect(d,(99,12,160,24),'blue')
# orange heat exchanger rails and cooler metal tube behind them
rect(d,(100,15,159,21),'brown');rect(d,(101,16,158,20),'rust')
line(d,[(101,17),(158,17)],'amber');line(d,[(103,18),(156,18)],'orange')
for x in [103,111,119,127,135,143,151,159]:
    poly(d,[(x-2,12),(x+2,12),(x+3,15),(x+3,23),(x+1,26),(x-2,25),(x-3,22),(x-3,15)],'ink')
    poly(d,[(x-1,13),(x+1,13),(x+2,16),(x+2,22),(x+1,24),(x-1,24),(x-2,22),(x-2,16)],'rustgray')
    line(d,[(x-1,14),(x-1,21)],'orange');pt(d,x,15,'gold');pt(d,x+1,22,'burnt')
# End clamps and mounting brackets.
for x in (96,164):
    poly(d,[(x-6,10),(x+4,10),(x+5,14),(x+5,25),(x+2,30),(x-4,30),(x-7,26),(x-7,15)],'ink')
    poly(d,[(x-5,11),(x+3,11),(x+3,25),(x+1,28),(x-4,28),(x-5,25)],'silver')
    line(d,[(x-4,12),(x+2,12)],'ivory');line(d,[(x-4,13),(x-4,25)],'steel_hi')
    line(d,[(x+2,14),(x+2,26)],'smoke');bolt(d,x-1,14);bolt(d,x-1,26)
# exposed underside piping
line(d,[(86,29),(92,32),(118,32),(121,35),(144,35),(149,32),(172,32),(178,28)],'ink',4)
line(d,[(86,29),(92,32),(118,32),(121,35),(144,35),(149,32),(172,32),(178,28)],'slate',2)
line(d,[(93,31),(118,31)],'steel_hi');line(d,[(122,34),(143,34)],'steel_hi');line(d,[(151,31),(170,31)],'steel_hi')
for x,y in [(111,33),(122,36),(143,36),(169,33)]:pt(d,x,y,'orange')

# RIGHT: dense propulsion assembly, manifold, ribbing, and a broken nozzle skirt.
poly(d,[(178,7),(258,7),(258,17),(251,23),(245,26),(240,29),(188,29),(181,24)],'ink')
poly(d,[(180,8),(256,8),(256,16),(249,22),(244,25),(239,27),(189,27),(183,23)],'slate')
rect(d,(187,11,239,24),'navy');rect(d,(188,12,236,22),'blue')
# Exhaust manifold and three chamber blocks; underbody heavy with few voids.
for x0,x1 in [(188,200),(202,214),(216,228)]:
    rect(d,(x0,11,x1,25),'ink');rect(d,(x0+1,12,x1-1,24),'shadow')
    rect(d,(x0+2,14,x1-2,22),'steel');line(d,[(x0+2,14),(x1-2,14)],'steel_hi')
    line(d,[(x0+2,17),(x1-2,17)],'navy');line(d,[(x0+2,20),(x1-2,20)],'rustgray')
    pt(d,x1-2,22,'orange')
# Curving reinforced pipes leading into right-hand taper.
for yo in (0,5):
    path=[(228,12+yo),(238,12+yo),(242,15+yo),(249,15+yo),(252,13+yo)]
    line(d,path,'ink',4);line(d,path,'steel',2);line(d,[(229,11+yo),(237,11+yo)],'steel_hi')
# bell/nozzle underneath: dark interior, thick segmented lip
poly(d,[(208,24),(232,24),(233,29),(239,33),(236,36),(208,36),(202,33),(206,29)],'ink')
poly(d,[(210,25),(230,25),(231,30),(236,33),(234,34),(210,34),(205,33),(208,29)],'brown')
poly(d,[(211,26),(229,26),(229,29),(233,32),(209,32),(211,29)],'slate')
line(d,[(210,27),(228,27)],'steel_hi');line(d,[(207,33),(235,33)],'rust');line(d,[(211,34),(232,34)],'orange')
rect(d,(211,32,232,33),'navy')
# Broken protective plates at the outer edge.
poly(d,[(240,7),(258,7),(258,15),(255,19),(249,21),(246,17),(242,16)],'ink')
poly(d,[(241,8),(257,8),(257,14),(254,17),(250,19),(247,16),(243,15)],'tan');poly(d,[(242,9),(256,9),(256,13),(253,16),(250,16),(247,14)],'ivory')
bolt(d,247,11,'cream');bolt(d,254,11,'cream')
# Overhang supports and burnt hardware; every major form joins the deck.
for x,y in [(17,24),(37,28),(64,29),(78,30),(94,31),(157,36),(182,28),(195,30),(243,26)]:
    rect(d,(x-1,y-2,x+2,y),'ink');line(d,[(x,y-1),(x+1,y-1)],'rust');pt(d,x+1,y,'orange')
# Coherent top decking across all three segments.
deck(d,0,259,thick=6)
for x in range(6,257,15):
    pt(d,x,6,'slate');pt(d,x+1,6,'smoke')
# Joint collars sit under the top but leave its traversal surface perfectly level.
for x in (82,178):
    rect(d,(x-2,7,x+2,19),'ink');rect(d,(x-1,8,x+1,17),'tan');line(d,[(x-1,8),(x-1,17)],'ivory');pt(d,x,11,'shadow');pt(d,x,16,'shadow')

# Export sheets, individual exact-size cells, and a ready assembled sprite.
lights=[('light_truss',truss(),2,94),('light_solar_panel',solar(),0,96),('light_thermal_foil',foil(),3,93)]
lightatlas=new(288,24)
meta={'palette_source':'throwable_debris/manifest.json','filter':'nearest','alpha':'binary','coordinate_convention':'x_end exclusive; collision y relative to cell, game coordinates assume 1:1 scale. No gameplay code modified.','light':{'cell_size':[96,24],'atlas':'light_platforms_sheet.png','pieces':[]},'heavy':{'cell_size':[96,40],'atlas':'heavy_platforms_sheet.png','assembled':'heavy_platform_260.png','assembled_size':[260,40],'assembled_collision':{'x_start':0,'x_end':260,'y':2,'width':260},'pieces':[]}}
for i,(name,img,a,b) in enumerate(lights):
    lightatlas.paste(img,(i*96,0));img.save(OUT/(name+'.png'))
    meta['light']['pieces'].append({'file':name+'.png','frame_index':i,'cell_rect':[96*i,0,96,24],'collision':{'x_start':a,'x_end':b,'y':2,'width':b-a}})
    assert np.all(np.array(img)[2,a:b,3]==255) and not np.array(img)[:2,:,3].any()
lightatlas.save(OUT/'light_platforms_sheet.png')
heavysheet=new(288,40);heavysheet.paste(H,(14,0));heavysheet.save(OUT/'heavy_platforms_sheet.png');H.save(OUT/'heavy_platform_260.png')
for i,(name,a,b) in enumerate([('heavy_armor_left',14,96),('heavy_reactor_middle',0,96),('heavy_engine_right',0,82)]):
    tile=heavysheet.crop((96*i,0,96*(i+1),40));tile.save(OUT/(name+'.png'))
    tile.crop((a,0,b,40)).save(OUT/(name+'_trimmed.png'))
    meta['heavy']['pieces'].append({'file':name+'.png','trimmed_file':name+'_trimmed.png','frame_index':i,'cell_rect':[96*i,0,96,40],'content_rect':[a,0,b-a,40],'collision':{'x_start':a,'x_end':b,'y':2,'width':b-a},'assembled_x':[0,82,178][i]})
    assert np.all(np.array(tile)[2,a:b,3]==255) and not np.array(tile)[:2,:,3].any()
assert np.all(np.array(H)[2,:,3]==255)
assert np.array_equal(np.array(heavysheet.crop((14,0,274,40))),np.array(H))
for png in OUT.glob('*.png'):
    im=Image.open(png).convert('RGBA');a=np.array(im);assert set(np.unique(a[:,:,3]))<={0,255};assert set(map(tuple,a[a[:,:,3]>0,:]))<=set(P.values())
(OUT/'manifest.json').write_text(json.dumps(meta,indent=2),encoding='utf-8')

# Inspection at nearest-neighbor scale, separated into light and heavy rows.
BG='#313949';FONT=ImageFont.load_default(size=12);cv=Image.new('RGB',(900,370),BG);d=ImageDraw.Draw(cv)
d.text((18,12),'LIGHT / independent cells, flat standable edge',font=FONT,fill='white')
for i,(name,im,a,b) in enumerate(lights):
    x=16+i*296;y=43;big=im.resize((288,72),Image.Resampling.NEAREST);cv.paste(big,(x,y),big)
    d.text((x+4,y+77),f'{name.replace("light_", "").replace("_"," ")}  /  {b-a}px',font=FONT,fill='#D6DDE9')
d.text((18,154),'HEAVY / three connected parts, 260px continuous surface',font=FONT,fill='white')
img=H.resize((780,120),Image.Resampling.NEAREST);cv.paste(img,(60,183),img)
for x,label in [(0,'ARMOR / 82px'),(82,'REACTOR / 96px'),(178,'ENGINE / 82px')]:
    d.text((60+3*x,312),label,font=FONT,fill='#D6DDE9')
    if x: d.line((60+3*x,307,60+3*x,301),fill='#8DBDC6')
cv.save(OUT/'platform_variants_preview.png')
print('Created',OUT,'Light lengths:',[b-a for _,_,a,b in lights],'Heavy:',[82,96,82])
