"""Original clockwork city. Blender 5.2 -b -P this_file -- review_directory."""
from pathlib import Path
import sys, math
from mathutils import Vector
sys.path.insert(0, str(Path(__file__).resolve().parent))
from showcase_stage_stock import block, stock, section, rod, rim, prism, finish

Y = (0,1,0)
Z = (0,0,1)


def dial(name, x,y,z,r,depth=.006):
    rod(name,(x,y,z),(x,y,z+depth),r,24)


def tube(name,path,r):
    for a,b in zip(path,path[1:]):
        rod(name,a,b,r)


def sphere(name, at, radius, oval=1):
    section(name,at,Y,[(radius*oval*math.sin(i*.29),radius*math.cos(i*.29))
                      for i in range(-5,6)],16,False)


for sign in (-1,1):
    x=.032*sign
    sphere('Eyes_Pearl',(x,0,0),.029,1.28)
    arc=[(x,0)]+[(x+.016*math.cos(a*.2),.022*math.sin(a*.2)) for a in range(5,32)]
    n=len(arc)
    stock('Eyes_Black',[(a,b,z) for z in (.015,.031) for a,b in arc],
          [tuple(range(n)),tuple(reversed(range(n,2*n)))]+
          [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])


# Interchangeable miniature castings. Feet and bellows pivot at the sole.
O = (0,0,0)
X = (1,0,0)
for tag in ['Black','Pearl','Gold','Nickel']:
    block('Case'+tag+'_'+tag,0,0,0,1,1,1,.035)
    sphere('Ball'+tag+'_'+tag,O,.5)
    rod('Stem'+tag+'_'+tag,O,Y,.5,12)
    dial('Disc'+tag+'_'+tag,0,0,-.05,.5,.1)
for i in range(9):
    t = (i-4)*.32
    sphere('Lip_Black',(.36*math.sin(t),.23*(1-math.cos(t)),0),.045)
for s in [-1,1]:
    for i in range(5):
        sphere('Whiskers_Black',(s*(.08+i*.075),.013*i*i-.025*i,0),.108-i*.014,.8)
rod('Hat_Black',O,(0,.055,0),.46,32)
section('Hat_Black',O,Y,[(.04,.29),(.33,.28),(.405,.34),(.425,.325)],32,False)
rim('Hat_Pearl',(0,.15,0),Y,.299,.083,.02)
sphere('Mitt_Pearl',O,.19,.92)
for i in range(3):
    y=(i-1)*.114
    tip=(.36-.05*abs(i-1),1.35*y,0)
    rod('Mitt_Pearl',(.065,y,0),tip,.072)
    sphere('Mitt_Pearl',tip,.072)
    rod('Mitt_Black',(-.056,y*.42,.178),(.074,y*.65,.169),.009)
sphere('Mitt_Pearl',(.036,.18,0),.08)
rod('Mitt_Pearl',(-.067,.087,0),(.036,.18,0),.082)
rim('Mitt_Pearl',(-.16,0,0),X,.166,.086,.046)
for x in (0,.32):
    dial('Quaver_Pearl',x,0,0,.109,.057)
    block('Quaver_Pearl',x+.088,.235,.025,.042,.47,.05)
block('Quaver_Pearl',.248,.457,.025,.353,.108,.05)
rim('Hoop_Pearl',O,Z,.5,.045,.041)
# Pleated organ case and bell with turned collar, annular mouth and reed.
for y,w,h,d,mat in [(.09,1.46,.18,.64,'Black'),(.21,1.38,.08,.61,'Gold'),
                     (.59,1.29,.69,.52,'Nickel'),(.95,1.43,.1,.63,'Black'),
                     (1.026,1.49,.052,.67,'Pearl')]:
    block('Organ_'+mat,0,y,0,w,h,d,.014)
for s in [-1,1]:
    for j in range(3):
        x=s*(.505+j*.052)
        rod('Organ_Gold',(x,.26,.274),(x,.91,.274),.021)
        dial('Organ_Pearl',x,.132,.316,.018)
for j in range(11):
    x=(j-5)*.081
    block('Organ_Black',x,.585,.274,.065,.52,.038,.01)
    rod('Organ_Gold',(x,.39,.298),(x,.78,.298),.009)
section('Pipe_Gold',O,Y,[(0,.052),(.08,.056),(.12,.043),(.73,.045),(.84,.053),
    (.93,.072),(.975,.098),(1,.1),(1,.084),(.97,.08),(.89,.046),(.82,.032),(0,.034)],24)
for h in [.13,.68,.76]: rim('Pipe_Pearl',(0,h,0),Y,.052,.024,.012)
rod('Pipe_Black',(0,.82,0),(0,.855,0),.043)
block('Pipe_Black',0,.185,.044,.048,.063,.011)
for i in range(10):
    block('Bellows_'+('Pearl' if i%2 else 'Black'),0,(i+.5)/10,0,.82+i%2*.12,.1,.9,.009)
for i in range(12):
    a=i*math.pi/6
    x,y=math.sin(a),math.cos(a)
    rod('Wheel_Nickel',O,(x*.47,y*.47,0),.018)
    rod('Clock_Black',(.37*x,.37*y,.065),(.46*x,.46*y,.065),.017)
rim('Wheel_Black',O,Z,.5,.11,.054)
dial('Wheel_Gold',0,0,-.082,.084,.164)
dial('Clock_Pearl',0,0,-.04,.49,.1)
rim('Clock_Gold',O,Z,.515,.146,.046)
# Fluted gas standards, umbrella ribs and scalloped paper shades.
section('Standard_Black',O,Y,[(0,.16),(.08,.16),(.13,.112),(.48,.09),(.55,.05),
    (1.82,.038),(1.92,.079),(2,.068)],20,False)
for y,r in [(.12,.139),(.46,.105),(1.85,.07),(1.96,.09)]:
    rim('Standard_Gold',(0,y,0),Y,r,.047,.028)
section('Lantern_Pearl',O,Y,[(0,.12),(.06,.17),(.31,.225),(.5,.17),(.55,.125)],24,False)
for i in range(9):
    h=.045+i*.057
    rim('Lantern_Black',(0,h,0),Y,.227-abs(.31-h)*.238,.012,.012)
rod('Lantern_Black',(0,.544,0),(0,.608,0),.145,24)
for i in range(10):
    a=i*math.pi/5
    end=(.61*math.cos(a),0,.61*math.sin(a))
    rod('Parasol_Black',(0,.255,0),end,.014)
    sphere('Parasol_Pearl',end,.028)
section('Parasol_Nickel',O,Y,[(0,.6),(.165,.39),(.251,.13),(.26,.012)],20,False)
rod('Parasol_Black',(0,-.58,0),(0,.35,0),.02)
# Riveted tanks, hydrant, rotary handset and cast iron grille.
section('Tank_Nickel',O,Y,[(0,.43),(.1,.46),(.86,.46),(.89,.53),(1.14,.035)],24,False)
for y in [.05,.21,.68,.85]:
    rim('Tank_Black',(0,y,0),Y,.478,.035,.039)
for s in [-1,1]:
    for z in [-.26,.26]:
        rod('Tank_Black',(.28*s,-.48,z),(.21*s,.04,z),.037)
section('Plug_Black',O,Y,[(0,.21),(.08,.21),(.13,.144),(.63,.149),(.67,.18),
    (.74,.161),(.82,.086),(.85,.032)],24,False)
for y in [.1,.66]:
    rim('Plug_Pearl',(0,y,0),Y,.19,.038,.04)
rod('Plug_Nickel',(-.265,.415,0),(.265,.415,0),.09,16)
dial('Plug_Gold',0,.39,.1,.123,.123)
dial('Plug_Black',0,.39,.222,.066,.035)
for s in [-1,1]:
    section('Receiver_Black',(s*.23,0,0),Z,[(0,.068),(.08,.075),(.12,.1),(.17,.1)],20,False)
    rim('Receiver_Pearl',(s*.23,0,.157),Z,.106,.023,.012)
rod('Receiver_Black',(-.25,0,0),(.25,0,0),.038)
block('Grille_Black',0,0,0,1,.42,.074,.019)
for i in range(11):
    block('Grille_Nickel',(i-5)*.086,0,.043,.038,.37,.024,.005)

# Riveted sidewalk and chased hardware. One draw per finish per moving part.
block('Paver_Nickel',0,0,0,.488,.039,.39,.008)
block('Paver_Black',0,.019,0,.422,.009,.322,.003)
block('Paver_Gold',0,.024,0,.394,.007,.294,.002)
for side in [-1,1]:
    for z in [-.159,.159]:
        sphere('Paver_Pearl',(side*.219,.019,z),.011,.6)
rim('Passkey_Gold',O,Z,.072,.029,.021)
rod('Passkey_Nickel',(0,-.066,0),(0,-.311,0),.017)
for h in [-.099,-.202,-.237]:
    rim('Passkey_Pearl',(0,h,0),Y,.026,.012,.012)
for h,w in [(-.251,.069),(-.279,.052),(-.303,.074)]:
    block('Passkey_Gold',w*.5,h,0,w,.019,.022,.003)
# Chair pivots at the front rail. Frames cross at the central rivets.
for sign in [-1,1]:
    x=.205*sign
    for part in ['Seat','Scissor']:
        rod(part+'_Black',(x,0,0),(x,-.476,0),.028)
        sphere(part+'_Pearl',(x,-.467,0),.041,.79)
        dial(part+'_Gold',x,-.236,.022,.022)
    rod('Seat_Black',(x,0,0),(x,.437,0),.026)
    sphere('Seat_Gold',(x,.438,0),.033)
for part in ['Seat','Scissor']:
    rod(part+'_Nickel',(-.21,-.355,0),(.21,-.355,0),.017)
block('Seat_Black',0,.345,0,.45,.178,.071,.018)
block('Seat_Nickel',0,.345,.035,.395,.135,.014,.005)
for i in range(6):
    block('Slats_'+('Gold' if i%2 else 'Pearl'),0,0,(i+.5)*.059,.448,.037,.056,.007)
# Turned party horn, rain cups and scalloped pendant shades.
section('Cornet_Gold',O,Z,[(0,.032),(.14,.038),(.31,.055),(.38,.081),(.43,.136),
    (.454,.154),(.454,.138),(.411,.098),(.33,.05),(.25,.032),(0,.018)],24)
for z,r in [(.06,.045),(.266,.055),(.449,.161)]:
    rim('Cornet_Pearl',(0,0,z),Z,r,.018,.012)
dial('Cornet_Black',0,0,.313,.047)
section('Cup_Nickel',O,Y,[(0,.083),(.21,.115),(.23,.125),(.23,.109),(.024,.072),(.024,.03),(0,.03)],24)
rim('Cup_Pearl',(0,.226,0),Y,.127,.016,.018)
for i in range(5):
    block('Cup_Black',0,.045+i*.031,.092+i*.005,.063 if i%2==0 else .034,.009,.014)
section('Pendant_Gold',O,Y,[(0,.042),(.052,.094),(.071,.071),(.19,.047),(.22,.018)],16,False)
sphere('Pendant_Pearl',(0,-.082,0),.094,1.24)
rim('Pendant_Black',(0,.026,0),Y,.099,.026,.024)
# Flat printed sheet creases to form the two sides and pointed sail.
def fold(tag, outline, thickness):
    n=len(outline)
    stock(tag,[(x,y,z) for z in (-thickness,thickness) for x,y in outline],
          [tuple(range(n)),tuple(reversed(range(n,2*n)))]+
          [(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)])
fold('Hull_Pearl',[(-.31,.136),(-.17,0),(.17,0),(.31,.136),(0,.063)],.005)
fold('Sail_Gold',[(-.162,.018),(.162,.018),(0,.251)],.006)
for i in range(4):
    block('Sail_Black',0,.061+i*.038,.006,.183-.037*i,.009,.004)
block('Gazette_Pearl',0,0,0,.483,.324,.009,.003)
block('Gazette_Black',0,.109,.006,.433,.043,.006)
for i in range(6):
    for x in [-.111,.111]:
        block('Gazette_Black',x,.054-.034*i,.006,.188,.009,.005)

finish("ink_city")
