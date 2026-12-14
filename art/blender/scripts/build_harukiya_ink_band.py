"""Original counter players. Blender 5.2 -b -P this_file -- review_directory."""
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


# Stepped till with typewriter keys, fluted cheeks and a rising annunciator.
for y,w,h,d,mat in [(.025,.48,.05,.365,'Black'),(.072,.458,.052,.35,'Gold'),
                     (.115,.46,.037,.35,'Black'),(.19,.42,.13,.18,'Black'),
                     (.267,.442,.028,.21,'Gold'),(.321,.385,.09,.16,'Black')]:
    block('Till_'+mat,0,y,min(0,(d-.35)*.42),w,h,d,.007)
block('Drawer_Black',0,.074,.1,.436,.05,.17,.004)
block('Drawer_Nickel',0,.074,.188,.407,.034,.009)
for x in [-.15,-.075,0,.075,.15]:
    dial('Drawer_Gold',x,.074,.192,.012)
for s in [-1,1]:
    for i in range(4):
        x=s*(.146+.014*i)
        rod('Till_Gold',(x,.143,.036),(x,.242,.02),.005)
    dial('Till_Gold',s*.143,.317,.01,.028)
    for j in range(6):
        x=s*(.011+j*.024)
        rod('Till_Nickel',(x,.193,.026),(x,.24-(j*.004),.026),.003)
for line in range(3):
    for col in range(9-line):
        x=(col-4+line*.5)*.044
        y=.157+.029*line
        z=.153-.05*line
        key='Keys'+str((col+line)%3)
        rod(key+'_Gold',(x,.117,z),(x,y,z),.006)
        rod(key+'_Black',(x,y-.005,z),(x,y,z),.018,18)
        rod(key+'_Pearl',(x,y,z),(x,y+.004,z),.015,18)
block('Flag_Gold',0,.39,-.063,.198,.074,.015,.004)
block('Flag_Black',0,.39,-.053,.187,.065,.009)
for x in (-.073,.073):
    rod('Flag_Gold',(x,.29,-.063),(x,.36,-.063),.005)

# Die-cut pupils with a wedge of negative space. Local origin between the eyes.
for sign in (-1,1):
    x=.032*sign
    sphere('Eyes_Pearl',(x,0,0),.029,1.28)
    arc=[(x,0)]+[(x+.016*math.cos(a*.2),.022*math.sin(a*.2)) for a in range(5,32)]
    n=len(arc)
    stock('Eyes_Black',[(a,b,z) for z in (.015,.031) for a,b in arc],
          [tuple(range(n)),tuple(reversed(range(n,2*n)))]+
          [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])

# The gossiping glasses, with silver rims, cut facets and loose ice.
for name,profile in [('Coupe',[(0,.061),(.009,.064),(.015,.02),(.03,.009),(.114,.008),
                             (.128,.047),(.167,.094),(.18,.097)]),
                     ('Tall',[(0,.051),(.018,.055),(.196,.063),(.211,.063)])]:
    section(name+'_Nickel',(0,0,0),Y,profile,24,False)
    h,r=profile[-1]
    rim(name+'_Black',(0,h,0),Y,r+.002,.008,.004)
    rod(name+'_Pearl',(0,h,0),(0,h+.002,0),r-.005,24)
    for i in range(10):
        a=i*math.tau/10
        rod(name+'_Pearl',*((math.cos(a)*b,y,math.sin(a)*b) for y,b in profile[-3:-1]),.002)
for x in (-.022,.019):
    tag='Ice' if x<0 else 'IceEcho'
    block(tag+'_Gold',x,.216,x*.7,.038,.036,.034,.005)
    block(tag+'_Pearl',x,.232,x*.7,.032,.007,.029,.003)
rim('Ripple_Black',(0,0,0),Y,.05,.002,.002)
sphere('Cherry_Pearl',(.064,.203,.016),.0048)
for i in range(6):
    block('Slip'+str(i)+'_Pearl',0,-.012,0,.082,.025,.004,.001)
    block('Slip'+str(i)+'_Black',0,-.012,.0024,.052,.003,.001,0.)
sphere('Cherry_Black',(.07,.196,0),.019)
tube('Cherry_Gold',[(.07,.2,0),(.064,.23,0),(.08,.246,0)],.002)

# Pressurised bottle in a nickel cage and a hinged bird-like spout.
section('Soda_Black',(0,0,0),Y,[(0,.081),(.023,.09),(.23,.087),(.27,.075),(.31,.03),(.35,.026)],24,False)
for y,r in [(.02,.091),(.228,.09),(.321,.039),(.348,.043)]:
    rim('Soda_Nickel',(0,y,0),Y,r,.018,.006)
for i in range(12):
    a=i*math.tau/12
    rod('Soda_Nickel',(.088*math.sin(a),.02,.088*math.cos(a)),(.087*math.sin(a+.44),.23,.087*math.cos(a+.44)),.004)
sphere('Spout_Nickel',(0,0,0),.038)
tube('Spout_Nickel',[(0,.008,0),(.066,.035,0),(.105,.038,0),(.139,.024,0)],.012)
rod('Spout_Black',(-.008,.03,0),(-.096,-.013,0),.009)
for x,y in [(0,0),(.054,.017)]:
    dial('Note_Pearl',x,y,0,.014)
    block('Note_Pearl',x+.011,y+.035,0,.006,.071,.007)
rod('Note_Pearl',(.011,.071,0),(.065,.088,0),.005)
for i in range(7):
    sphere('Note_Pearl',(.046*math.cos(i*2),i*.031-.136,.022*math.sin(i*2)),.004+i*.0008)

# Notched tray, cigarette, a curling ribbon and a tiny smoke dancer.
section('Tray_Nickel',(0,0,0),Y,[(0,.09),(.038,.115),(.046,.108),(.046,.085),(.012,.077),(.012,.012)],28)
rod('Tray_Black',(0,0,0),(0,.014,0),.084,24)
for i in range(12):
    a=i*math.pi/6
    rod('Tray_Black',(.09*math.cos(a),.043,.09*math.sin(a)),(.114*math.cos(a),.043,.114*math.sin(a)),.004)
for i in range(8):
    rod('Paper%d_'%i+('Gold' if i<2 else 'Pearl'),(0,0,0),(-.018,0,0),.006,12)
sphere('Coal_Gold',(0,0,0),.007)
tube('Vapour_Pearl',[(.018*math.sin(i*.63),i*.009,0) for i in range(16)],.0038)
section('Spirit_Pearl',(0,0,0),Y,[(0,.044),(.06,.012),(.096,.021),(.102,.011)],16,False)
sphere('Spirit_Pearl',(0,.125,0),.022)
for s in (-1,1):
    tube('Spirit_Pearl',[(0,.09,0),(.04*s,.105,0),(.064*s,.155,0)],.005)
    tube('Spirit_Pearl',[(0,.02,0),(.023*s,-.03,0),(.019*s,-.084,0)],.005)

# Fan and wall lamps, with matched stepped escutcheons.
rod('Pendant_Gold',(0,0,0),(0,-.185,0),.016)
for i in range(3):
    rod('Pendant_Black',(0,-i*.013,0),(0,-i*.013-.014,0),.09-.014*i,24)
section('Motor_Nickel',(0,0,0),Y,[(-.077,.055),(-.042,.099),(.032,.094),(.044,.081)],24,False)
for i in range(5):
    a=i*math.tau/5
    outline=[(x*math.cos(a)-z*math.sin(a),x*math.sin(a)+z*math.cos(a))
             for x,z in [(.065,-.025),(.35,-.068),(.412,-.036),(.42,.041),(.36,.073),(.065,.025)]]
    prism('Blades_Nickel',outline,-.008,.008,.003)
    rod('Blades_Gold',(.1*math.cos(a),.009,.1*math.sin(a)),(.378*math.cos(a),.009,.378*math.sin(a)),.006)
dial('Lamp_Gold',0,0,0,.09,.035)
rod('Lamp_Gold',(0,0,0),(0,0,.14),.016)
section('Lamp_Pearl',(0,.006,.14),Y,[(0,.04),(.06,.068),(.2,.111),(.22,.098)],10,False)
for i in range(10):
    a=i*math.tau/10
    rod('Lamp_Black',(.038*math.cos(a),0,.14+.038*math.sin(a)),(.11*math.cos(a),.209,.14+.11*math.sin(a)),.005)

# A paper licence in a countertop frame. The portrait conducts from the oval.
block('Permit_Black',0,.196,0,.336,.392,.043,.007)
block('Permit_Gold',0,.198,.025,.31,.369,.012,.002)
block('Permit_Pearl',0,.198,.033,.30,.359,.01,.002)
block('Permit_Black',0,.014,0,.36,.028,.166,.005)
dial('Permit_Nickel',0,.198,.039,.107,.006)
for i in range(3):
    block('Permit_Black',0,.053+i*.012,.04,.2-i*.024,.003,.003)
sphere('Maestro_Black',(0,.216,0),.061,1.03)
section('Maestro_Black',(0,.106,0),Y,[(0,.066),(.035,.078),(.066,.036)],20,False)
rod('Maestro_Black',(0,.262,0),(0,.32,0),.052,20)
rod('Maestro_Black',(0,.26,0),(0,.267,0),.083,20)
for s in (-1,1):
    sphere('Maestro_Pearl',(s*.014,.161,.06),.014,.72)
tube('Baton_Black',[(0,0,0),(.052,-.013,0),(.078,.026,.006)],.012)
sphere('Baton_Pearl',(.078,.026,.006),.016)
rod('Baton_Pearl',(.075,.019,.006),(.13,.124,.006),.004)
# A pair of spats under each unoccupied seat.
section('Shoe_Gold',(0,.2,0),Y,[(-.20,.045),(-.16,.034),(-.133,.018),(.0,.021)],16,False)
sphere('Shoe_Pearl',(0,.036,.038),.044,.75)
block('Shoe_Black',0,.009,.039,.095,.018,.126,.006)
# Hat band, fringe, articulated gaiters and a pair of ivory blade inlays.
rod("Spirit_Black",(0,.131,0),(0,.14,0),.023,18)
rod("Spirit_Pearl",(0,.135,0),(.018,.176,0),.004)
for x in range(-3,4):
    rod("Spirit_Pearl",(x*.011,.009,0),(x*.014,-.017,0),.003)
for sign in (-1,1):
    sphere("Spirit_Pearl",(.064*sign,.155,0),.008)
    sphere("Spirit_Pearl",(.022*sign,-.084,0),.008)
    for i in range(4):
        dial("Till_Pearl",sign*(.135+i*.021),.123,.174,.004)
rod("Shoe_Gold",(0,.184,0),(0,.251,-.035),.019)
for y in (.069,.083,.098):
    rod("Shoe_Black",(0,y,0),(0,y+.007,0),.030,14)
for i in range(5):
    a=i*math.tau/5
    for sign in (-1,1):
        rod("Blades_Pearl",(.15*math.cos(a)-sign*.013*math.sin(a),-.01,.15*math.sin(a)+sign*.013*math.cos(a)),
                           (.349*math.cos(a)-sign*.038*math.sin(a),-.01,.349*math.sin(a)+sign*.038*math.cos(a)),.005)
rim("Motor_Gold",(0,-.061,0),Y,.086,.013,.004)
for i in range(7):
    dial("Motor_Black",.009*(i-3),-.047+.001*(i-3)**2,.078,.004)
for i in range(3):
    block("Till_Gold",0,.032+i*.008,.183,.435-i*.014,.003,.003)
for x in (-.1,.1):
    dial("Flag_Pearl",x,.39,-.055,.007)
rod("Spout_Pearl",(.122,.03,0),(.15,.021,0),.015)
for i in range(5):
    rim("Soda_Gold",(0,.064+i*.018,0),Y,.089,.006,.002)
for sign in (-1,1):
    tube("Maestro_Nickel",[(0,.137,.07),(.039*sign,.158,.05),(.018*sign,.117,.067)],.004)
for x in (-.139,.139):
    for y in (.045,.339):dial("Permit_Gold",x,y,.04,.005)
finish("ink_band")
