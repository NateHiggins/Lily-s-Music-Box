"""Original 32x12 mechanical face strips and derived review GIFs, no source photos.
Run from the repository root. The game consumes only the structured planes.
Levels 0-4 are the display's spindle detents: 0 dark, 4 light, 1-3 held in
between (rows "." "-" "+" "*" "#"). The first seven strips are two-level.
"""
from pathlib import Path
import argparse, json, math
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/data/device/companion_face_reactions.json"
REVIEW = ROOT / "art/reviews/v2_companion_flipface_20261204"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--review-dir", type=Path, default=REVIEW)
REVIEW = parser.parse_args().review_dir
W, H = 32, 12

def blank(): return [[0] * W for _ in range(H)]
def dot(p,x,y):
    if 0 <= x < W and 0 <= y < H: p[y][x] = 1

def line(p,x0,y0,x1,y1):
    steps = max(abs(x1-x0),abs(y1-y0),1)
    for i in range(steps+1): dot(p,round(x0+(x1-x0)*i/steps),round(y0+(y1-y0)*i/steps))

def face(blink=False, wink=False, worried=False, yawning=False):
    p=blank()
    for x in (10,20):
        for dx in range(2):
            for y in ([4] if blink or (wink and x==10) else [3,4]): dot(p,x+dx,y)
    if yawning:
        for x,y in [(14,8),(15,7),(16,7),(17,8),(17,9),(16,10),(15,10),(14,9)]:dot(p,x,y)
    elif worried:
        line(p,12,8,19,8);dot(p,11,9);dot(p,20,9)
    else:
        for x,y in [(9,8),(22,8),(10,9),(11,9),(20,9),(21,9)]: dot(p,x,y)
        line(p,12,10,19,10)
    return p

def gear(p,cx,cy,phase):
    for i in range(16):
        a=i*math.tau/16
        r=3.0 if (i+phase)%4==0 else 2.0
        dot(p,round(cx+math.cos(a)*r),round(cy+math.sin(a)*r))
    dot(p,cx,cy)

def thought(phase):
    p=blank();gear(p,11,5,phase);gear(p,20,5,-phase)
    line(p,13,10,18,10)
    return p

def call(phase):
    p=face(worried=phase==2)
    for side in [-1,1]:
        x=15 if side==1 else 16
        if phase>=1:
            for y in range(3,7):dot(p,x+side*11,y)
        if phase>=2:
            line(p,x+side*13,2,x+side*14,3)
            line(p,x+side*14,3,x+side*14,6)
            dot(p,x+side*13,7)
    return p

def bulb(rays):
    p=blank()
    for a in range(24):
        t=a*math.tau/24;dot(p,round(15.5+math.cos(t)*3),round(4+math.sin(t)*3))
    line(p,14,7,14,8);line(p,17,7,17,8);line(p,14,9,17,9);line(p,15,11,16,11)
    line(p,14,4,15,6);line(p,17,4,16,6)
    if rays:
        for x,y in [(10,1),(8,4),(10,8),(21,1),(23,4),(21,8)]:dot(p,x,y)
    return p

def rain(phase):
    p=face(blink=phase==2)
    # Original bowler silhouette; a tiny urban rain pantomime, no copied actor.
    line(p,12,2,19,2);line(p,12,2,12,1);line(p,19,2,19,1);line(p,9,3,22,3)
    for x in (4,7,25,28):
        y=(x+phase*2)%8;dot(p,x,y);dot(p,x,y+1)
    return p

def stage_face(glance=0, wink=False, chin=0, crooked=False):
    # Eyes lead the gesture. Three-wide pupils remain legible at travel size.
    p = blank()
    for i, x in enumerate((7, 21)):
        x += glance
        if wink and i == 1:
            line(p, x - 1, 4 + chin, x + 2, 4 + chin)
            dot(p, x + 3, 3 + chin)
        else:
            for row in (2, 3, 4):
                line(p, x, row + chin, x + 2, row + chin)
    line(p, 9, 8 + chin, 12, 9 + chin)
    line(p, 13, 9 + chin, 19, 9 + chin)
    line(p, 20, 9 + chin, 23, 7 + chin if crooked else 8 + chin)
    if crooked: dot(p, 24, 6 + chin)
    return p

GLYPHS = ".-+*#"

def lv(p): return [[4 if x else 0 for x in row] for row in p]
def rows(p): return ["".join(GLYPHS[x] for x in row) for row in p]

# Grey-level strips from the flip-vane face brief (Lily, 2026-12-04).
def put(p,x,y,level):
    if 0 <= x < W and 0 <= y < H: p[y][x] = max(p[y][x], level)

def smile(p, level=4):
    for x,y in [(12,8),(13,9),(14,10),(15,10),(16,10),(17,10),(18,9),(19,8)]: put(p,x,y,level)

def arch_face(cheek=2, drop=None):
    p=blank()
    for left in (7,19):
        for dx,y in enumerate([6,5,4,4,5,6]):
            put(p,left+dx,y,4); put(p,left+dx,y+1,2)
    for x in (3,4,5,26,27,28):
        for y in (7,8): put(p,x,y,cheek)
    smile(p)
    if drop is not None:
        for y in range(1,drop): put(p,30,y,1)
        put(p,30,drop,2); put(p,30,drop+1,1)
    return p

HEART=[".##.##.","#######","#######",".#####.","..###..","...#..."]
def heart_face(halo):
    p=blank()
    for left in (7,18):
        cells={(left+x,2+y) for y,r in enumerate(HEART) for x,c in enumerate(r) if c=="#"}
        for x,y in cells: put(p,x,y,4)
        if halo:
            for x,y in cells:
                for dx in (-1,0,1):
                    for dy in (-1,0,1):
                        if (x+dx,y+dy) not in cells: put(p,x+dx,y+dy,halo)
    smile(p)
    return p

def squint(look=0):
    p=blank()
    for left in (7,19):
        for x in range(left,left+6):
            put(p,x,5,1); put(p,x,6,4)
        pupil={-1:left,0:left+2,1:left+5}[look]
        p[6][pupil]=0
    for x in range(14,18): put(p,x,10,4)
    return p

def shock(rays):
    p=blank()
    for cx in (10,21):
        for y in range(H):
            for x in range(W):
                d=math.hypot(x-cx,y-5.5)
                if 2.6<=d<=3.6: put(p,x,y,4)
                elif d<1.0: put(p,x,y,2)
    for x in (1,30):
        for y in range(2,7): put(p,x,y,rays)
        put(p,x,8,rays)
    for x,y in [(15,10),(16,10),(15,11),(16,11)]: put(p,x,y,3)
    return p

def spiral(phase):
    # Cleaner pinwheel: a bold full-light ring per eye with a quarter gap that
    # turns a quarter per frame, counter-rotating; one grey tile leads the gap.
    p=blank()
    for cx,turn in ((10,1),(21,-1)):
        gap=(phase*turn)%4
        for y in range(H):
            for x in range(W):
                d=math.hypot(x-cx,y-5.5)
                if 2.4<=d<=3.4:
                    q=int(((math.atan2(y-5.5,x-cx)+math.pi)/(math.pi/2)))%4
                    if q!=gap: put(p,x,y,4)
        put(p,cx,5,4); put(p,cx,6,4)
    for x in range(13,19): put(p,x,10,4)
    return p

def drowsy(breath):
    # Cleaner droop: one bold lid line per eye, the left a row lower, and one
    # grey row of half-open eye under it that closes on the out-breath.
    p=blank()
    for left,sag in ((7,1),(19,0)):
        for x in range(left,left+6):
            put(p,x,5+sag,4)
            if not breath: put(p,x,6+sag,2)
    for x in range(14,18): put(p,x,10,4)
    put(p,29,7-2*breath,4)
    return p

normal=face()
strips={
 "vaudeville_wink":[(stage_face(),250),(stage_face(glance=1),280),(stage_face(glance=1,wink=True,crooked=True),500),(stage_face(crooked=True),300),(stage_face(),250)],
 "clockwork_thought":[(normal,350)]+[(thought(i),400) for i in [0,1,2,3,0]]+[(normal,400)],
 "wireless_call":[(normal,350)]+[(call(i),350) for i in [1,2,1,0,1,2,1]]+[(normal,400)],
 "lamp_trim":[(normal,350),(bulb(False),400),(bulb(True),400),(bulb(False),350),(bulb(True),450),(normal,400)],
 "rain_hat":[(normal,350)]+[(rain(i),400) for i in [0,1,2,3]]+[(normal,400)],
 "catnap":[(normal,400),(face(yawning=True),500),(face(blink=True),500),(face(blink=True),500),(normal,400)],
 "good_side":[(stage_face(glance=-2),330),(stage_face(glance=-2,chin=1,crooked=True),380),(stage_face(wink=True,crooked=True),540),(stage_face(crooked=True),380),(stage_face(),300)],
}
grey={
 "happy_arch":[(normal,350),(arch_face(),900),(arch_face(cheek=1),500),(arch_face(),700),(normal,400)],
 "heart_eyes":[(normal,350),(heart_face(0),500),(heart_face(3),500),(heart_face(2),500),(heart_face(3),500),(heart_face(0),400),(normal,400)],
 "suspicious_squint":[(normal,350),(squint(0),600),(squint(-1),900),(squint(1),700),(squint(0),400),(normal,400)],
 "radial_shock":[(normal,250),(shock(4),700),(shock(2),300),(shock(4),400),(shock(0),500),(normal,400)],
 "spiral_dizzy":[(normal,300)]+[(spiral(i),250) for i in [0,1,2,3,0,1,2,3,0,1,2,3]]+[(normal,400)],
 "drowsy_drift":[(normal,400),(drowsy(0),900),(drowsy(1),900),(drowsy(0),900),(drowsy(1),900),(drowsy(0),700),(normal,400)],
 "polite_sweat":[(arch_face(),900)]+[(arch_face(drop=y),300) for y in range(1,7)]+[(arch_face(),600),(normal,400)],
}
SWEEP={"happy_arch":"centre","heart_eyes":"centre","radial_shock":"centre"}
strips={name:[(lv(p),ms) for p,ms in frames] for name,frames in strips.items()}
strips.update(grey)
normal=lv(normal)
SHADE=[(28,24,20),(76,68,52),(124,112,84),(174,160,120),(224,208,157)]
REVIEW.mkdir(parents=True,exist_ok=True)
document={"schema_version":1,"width":W,"height":H,"reactions":[]}
report={"evidence_class":"INERT","scope":"Original code-authored bit planes and derived GIF preview; not renderer verification","reactions":[]}
contact=Image.new("RGB",(W*10*3,H*10*math.ceil(len(strips)/3)),(28,24,20))
for index,(name,frames) in enumerate(strips.items()):
    changes=[];images=[]
    for n,(p,hold) in enumerate(frames):
        assert len(p)==H and all(len(row)==W for row in p)
        prev=frames[n-1][0] if n else normal
        changes.append(sum(a!=b for ra,rb in zip(prev,p) for a,b in zip(ra,rb)))
        im=Image.new("RGB",(W,H),(28,24,20));im.putdata([SHADE[level] for row in p for level in row]);images.append(im.resize((W*10,H*10),Image.Resampling.NEAREST))
    # Playback waits for actual tiles to settle, so no frame silently outruns hardware.
    clip={"id":name,"cooldown_ms":8000,"frames":[{"hold_ms":ms,"rows":rows(p)} for p,ms in frames]}
    if name in SWEEP: clip["sweep"]=SWEEP[name]
    document["reactions"].append(clip)
    images[0].save(REVIEW/(name+".gif"),save_all=True,append_images=images[1:],duration=[ms for _,ms in frames],loop=0,optimize=False)
    contact.paste(images[min(2,len(images)-1)],((index%3)*W*10,(index//3)*H*10))
    report["reactions"].append({"id":name,"frames":len(frames),"minimum_duration_ms":sum(ms for _,ms in frames),"maximum_transition_tiles":max(changes),"changed_tiles":changes})
OUT.write_text(json.dumps(document,indent=2)+"\n",encoding="utf-8",newline="\n")
contact.save(REVIEW/"contact_sheet.png")
(REVIEW/"generation.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8",newline="\n")
print(json.dumps(report,indent=2))
