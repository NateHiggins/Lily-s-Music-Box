"""The Vantry automata. Blender 5.2 -b -P this_script -- review_directory
Coordinates in millimetres facing +Z in Godot. Assemblies have their own pivots.
Repeated components are instanced from one named stock by arcade_works.gd.
"""
from math import sin, cos, pi, atan2, hypot
import json
from pathlib import Path
import sys
import shutil
import tempfile

import bpy
import bmesh
from mathutils import Matrix, Vector

here = Path(__file__).resolve().parent
root = here.parents[2]
sys.path.insert(0, str(here))
from fabrication_native_batch import material, partition, export

out = Path(sys.argv[sys.argv.index("--")+1])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = bpy.data.collections.new("Automata")
scene.collection.children.link(parts)
catalog = json.loads((root/"game/data/runtime_material_sets.json").read_text())["materials"]
paint = {
    "gold":("brass","f5bb54"), "oak":("wood_dark","aa5330"),
    "ink":("bakelite_black","191725"), "ivory":("porcelain","ffe6b4"),
    "red":("porcelain","dd2538"), "jade":("porcelain","12897e"),
    "plum":("porcelain","5e2454"), "blue":("porcelain","203e63"),
    "lamp":("porcelain","ffce72"), "mint":("porcelain","55ffcf"),
    "silver":("brass","b7dbed"), "rose":("porcelain","ff7683")}
stock = {}
X,Y,Z=(1,0,0),(0,1,0),(0,0,1)
def pos(p):
    return Vector((p[0],-p[2],p[1]))
def part(name):
    global group
    group = name
def store_bm(b,k,p,axis=Z,edge=0,ang=0):
    if edge:
        bmesh.ops.bevel(b,geom=list(b.edges),offset=edge,segments=2,affect='EDGES',clamp_overlap=True)
    assert all(e.is_manifold for e in b.edges),group
    rot = Matrix.Rotation(ang,3,'Y') if ang else Matrix.Identity(3)
    if axis is not None: rot = rot @ pos(axis).to_track_quat('Z','Y').to_matrix()
    # Boxes start in Blender XYZ, other profiles are turned from +Z.
    if axis is None: rot = Matrix.Identity(3)
    b.transform(Matrix.Translation(pos(p)*.001) @ rot.to_4x4() @ Matrix.Scale(.001,4))
    bmesh.ops.remove_doubles(b,verts=list(b.verts),dist=0.000005)
    mesh=bpy.data.meshes.new(group)
    b.to_mesh(mesh)
    b.free()
    mesh.update()
    obj=bpy.data.objects.new(group,mesh)
    stock.setdefault(group+'_'+k,[]).append(obj)

def box(k,x,y,z,w,h,d,e=1,a=0):
    b=bmesh.new()
    bmesh.ops.create_cube(b,size=1)
    b.transform(Matrix.Rotation(-a,4,'Y') @ Matrix.Diagonal((w,d,h,1)))
    store_bm(b,k,(x,y,z),None,min(e,min(w,h,d)*.19))

def drum(k,x,y,z,r,d,axis=Z,r2=None,n=24):
    b=bmesh.new()
    bmesh.ops.create_cone(b,cap_ends=True,cap_tris=False,segments=n,radius1=r,
                          radius2=r if r2 is None else r2,depth=d)
    store_bm(b,k,(x,y,z),axis)

def orb(k,x,y,z,w,h,d,n=14):
    b=bmesh.new()
    bmesh.ops.create_uvsphere(b,u_segments=n,v_segments=max(6,n//2),radius=1.)
    b.transform(Matrix.Diagonal((w,d,h,1)))
    store_bm(b,k,(x,y,z),None)

def bar(k,a,b,width,depth,z,e=1):
    x,y=a
    u,v=b
    box(k,(x+u)/2,(y+v)/2,z,hypot(u-x,v-y),width,depth,e,atan2(v-y,u-x))

def rod(k,a,b,r,n=10):
    mid=(Vector(a)+Vector(b))*.5
    v=Vector(b)-Vector(a)
    drum(k,*mid,r,v.length,v.normalized(),n=n)

def arc(k,x,y,z,r,start,end,w,d,count):
    last=None
    for i in range(count+1):
        a=start+(end-start)*i/count
        pt=(x+r*cos(a),y+r*sin(a))
        if last: bar(k,last,pt,w,d,z,0)
        last=pt

def wheel(r,spokes,tyre):
    drum("ink",0,0,-3,r,8,n=36)
    drum(tyre,0,0,1,r*.91,3,n=36)
    drum("ink",0,0,3,r*.80,2,n=36)
    for i in range(spokes):
        a=2*pi*i/spokes
        bar("gold",(0,0),(r*.92*cos(a),r*.92*sin(a)),r*.115,4,5,0)
        drum("ivory",r*.86*cos(a),r*.86*sin(a),5,r*.045,3,n=8)
    drum("gold",0,0,7,r*.25,6)
    drum("ink",0,0,11,r*.12,4)

def base(k,w):
    box("ink",0,47,0,w,94,550,15)
    box("gold",0,94,0,w-10,14,534)
    box("oak",0,532,0,w-76,865,470,18)
    box(k,0,549,239,w-146,765,24,8)
    for s in (-1,1):
        box("gold",s*(w/2-58),530,226,24,849,60)
        for j in range(3):
            bar("gold",(0,235+j*82),(s*(w/2-100),410+j*82),12,10,256)
        drum("gold",s*235,832,261,49,24)
        drum("lamp",s*235,832,276,31,12)
    for r,z,c in [(124,254,"gold"),(109,258,"ink"),(56,264,"gold")]:
        drum(c,0,669,z,r,12,n=44)
    box("ink",0,669,272,9,62,9)
    box("gold",0,981,0,w+20,34,591,5)
    box("ink",0,1012,0,w+9,31,575,5)
    box(k,0,1294,-42,w,549,432,14)
    box("ink",0,1295,181,746,534,18,6)
    for s in [-1,1]:
        x=s*(w/2-25)
        box("gold",x,1300,194,54,572,186,6)
        box(k,x,1300,290,36,549,24,5)
        for y in [1056,1537]:
            drum("lamp",x,y,308,13,16)
    for y in [1034,1556]:
        box("gold",0,y,237,w,13,158)
    box("gold",0,1621,0,w+13,118,517,10)
    box("ink",0,1621,261,w-32,97,17,5)
    for i in range(-5,6): drum("lamp",i*70,1586,276,5,8,n=12)

# Paper Jam. Sloping desk between four cast-iron legs, a brass
# time-clock, two inkwells and a spring return below the apron.
part("Desk")
for s in (-1,1):
    for f in (-273,546):
        x=s*333
        drum("ink",x,399,f,23,776,Y,42)
        for y in (22,140,711): drum("gold",x,y,f,39,29,Y)
        drum("ink",x,12,f,46,24,Y)
    box("oak",s*335,550,137,38,45,820,4)
    bar("gold",(s*332,675),(0,396),24,23,-269)
box("ink",0,801,118,773,80,962,11)
box("red",0,852,601,787,113,38,12)
box("gold",0,803,622,780,10,10)
for s in (-1,1):
    drum("gold",s*278,851,626,37,16)
    drum("ink",s*278,851,636,25,15)
    box("gold",s*133,852,626,103,34,10)
    box("ink",s*133,852,632,76,8,4)
box("oak",0,1232,-376,798,876,133,21)
box("gold",0,1411,-307,766,466,28,11)
box("jade",0,1411,-288,740,441,24,10)
box("ink",0,1287,-269,675,94,20,8)
for i in range(-3,4):
    box("gold",i*92,1287,-256,3,82,6,0)
for s in (-1,1):
    for j in range(3):
        box("red",s*(315+j*23),1637-j*30,-366,21,157,166,4)
    for i in range(6): drum("lamp",s*350,1253+56*i,-265,10,23,n=12)
    for y,r,k in [(1510,78,"gold"),(1510,68,"ink"),(1510,54,"ivory")]:
        drum(k,s*260,y,-263+(78-r)*.65,r,14,n=36)
    for i in range(9):
        a=pi*i/8
        bar("red",(s*260+38*cos(a),1510+38*sin(a)),(s*260+49*cos(a),1510+49*sin(a)),3,4,-236,0)
for i in range(3): box(["ink","gold","red"][i],0,1674+i*21,-377,725-i*120,23,138,4)
drum("gold",0,1685,-316,110,82,n=48)
drum("ivory",0,1685,-266,96,22,n=48)
for j in range(12):
    a=j*pi/6
    bar("ink",(74*cos(a),1685+74*sin(a)),(88*cos(a),1685+88*sin(a)),6,5,-252,0)
part("Hand")
bar("red",(0,-9),(0,69),7,6,0)
drum("ink",0,0,4,9,6)
part("Deck")
# Plane coordinates relative to (354,255), 1.8 mm per simulation unit.
box("oak",0,0,-39,766,924,74,9)
box("ivory",0,0,-3,634,890,6)
for s in (-1,1):
    box("jade",s*345,0,3,54,922,86,6)
    box("gold",s*345,0,48,51,919,6)
    for j in range(-5,6): drum("ink",s*345,j*84,52,5,4,n=10)
    box("red",s*369,-315,12,32,77,52,9)
for i in range(-10,11): box("blue",0,i*39,.25,592,1,.5,0)
box("red",-249,0,.51,2,861,.55,0)
for i in range(-6,6): drum("ink",-265,i*49,1,6,1,n=12)
for i in range(3):
    arc("oak",110,9,.87,71+i*2,0,4+i*.5,1.7,.45,27)
def pp(x,y): return ((x-354)*1.8,(255-y)*1.8)
path=[(192,350),(192,94),(240,46),(470,46),(516,92),(516,470),(482,470),(482,109)]
for a,b in list(zip(path,path[1:]))+[((192,350),(250,397)),((482,350),(424,397))]:
    bar("jade",pp(*a),pp(*b),14,31,16)
    bar("gold",pp(*a),pp(*b),16,4,33)
    for p in (a,b): drum("gold",*pp(*p),19,9,40,n=12)
for i,s in enumerate([1,-1]):
    p=pp(192+290*i+s*38,290)
    q=pp(192+290*i+s*72,357)
    r=pp(192+290*i+s*16,346)
    for a,b in ((p,q),(q,r),(r,p)):
        bar("ink",a,b,18,26,15)
        bar("red",a,b,18,7,29)
    for a in (p,q,r):
        drum("gold",*a,21,13,41)
        drum("ink",*a,43,6,5)
for x,y in [(272,146),(402,146),(337,228)]:
    p=pp(x,y)
    for z,r,h,k in [(7,48,13,"ink"),(21,43,21,"gold"),(34,48,6,"red")]:
        drum(k,*p,z,r,h,n=36)
for s in (-1,1):
    p=pp(337-s*87,397)
    drum("gold",*p,8,22,16)
box("red",0,428,19,637,29,42,3)
box("ink",0,-429,0,638,46,5,4)
part("Cap")
drum("gold",0,0,0,50,12,n=40)
drum("jade",0,0,7,44,9,n=40)
drum("lamp",0,0,13,33,5,n=40)
for j in range(8): drum("ivory",39*cos(j*pi/4),39*sin(j*pi/4),14,3,6,n=10)
part("Stapler")
box("ink",60,0,9,147,27,14,5)
box("silver",64,-4,19,135,17,7,2)
box("red",59,5,30,144,20,18,4,.04)
box("red",121,-2,27,25,20,15,3)
drum("red",0,0,22,19,39)
drum("gold",0,0,43,10,5)
box("ink",0,0,46,15,3,2)
part("Marble")
orb("silver",0,0,0,14.4,14.4,14.4,24)
orb("lamp",-5,4,12,4,4,2)
part("Plunger")
drum("gold",0,-60,0,5,121,Y)
drum("red",0,-7,0,15,13,Y)
drum("red",0,-125,0,22,24,Y)
part("Spring")
for j in range(66):
    def spring(t): return (11*cos(t*pi/6),-t,11*sin(t*pi/6))
    rod("silver",spring(j),spring(j+1),1.65,6)

# A travelling puppet theatre with a driven apron.
part("Theatre")
base("jade",862)
for r,k in [(209,"gold"),(191,"red"),(175,"ink"),(143,"gold"),(134,"jade")]:
    drum(k,0,1669,185-r*.48,r,115,n=60)
for i in range(15):
    a=i*pi/14
    drum("lamp",182*cos(a),1669+182*sin(a),174,7,14,n=10)
for s in (-1,1):
    for i in range(3):
        x=s*(292+50*i)
        drum("gold",x,1635,60,22,360-50*i,Y)
        drum("red",x,1810-i*25,60,30,67,Y,2)
        orb("lamp",x,1843-i*25,60,10,12,10)
    for i in range(5):
        orb("red" if i%2 else "plum",s*(354-i*9),1432+i*19,285,15,137-i*18,24)
    rod("gold",(s*352,1298,272),(s*352,1554,272),10)
box("blue",0,1333,195,721,369,8)
drum("ivory",189,1410,201,76,4,n=44)
for i in range(22):
    x=i*33-346
    h=54+(i*71)%128
    box("ink",x,1180+h/2,206,33,h,9,0)
    for j in range(1,int(h/22)):
        box("lamp" if (i+j)%3 else "blue",x,1180+j*21,212,9,12,4,0)
for i in range(-4,5):
    orb("red",i*82,1550,280,54,44-abs(i)*2,28)
    orb("gold",i*82,1512+abs(i)*2,305,6,12,6)
for i in range(-7,8): drum("lamp",i*48,1053,303,8,14,n=12)
part("Cam")
wheel(41,7,"gold")
part("Slat")
box("oak",0,0,0,21,10,57)
box("gold",0,0,29,21,10,4)
drum("ink",0,0,32,3,2,n=8)
part("Doll")
drum("red",0,0,0,32,35,Y,12)
drum("gold",0,-15,0,33,4,Y)
for i in range(12):
    a=i*pi/6
    rod("plum",(13*cos(a),15,13*sin(a)),(31*cos(a),-14,31*sin(a)),2)
orb("ivory",2,41,0,27,25,23,24)
orb("ink",-10,54,-6,29,24,26)
for i in range(7):
    orb("ink",-26+6*i,32+i*6,11,11,12,12)
for i in (-1,1):
    x=10+i*10
    orb("ink",x,44,20-5*i,4,6,4)
    orb("lamp",x+1,46,23-5*i,1.5,2,1.5)
    orb("rose",x-2,36,20-4*i,4,2,2)
    orb("jade",-18+i*9,64,23,10,8,5)
orb("gold",-18,64,29,5,5,4)
orb("red",14,32,16,4,2,3)
part("Boot")
drum("ivory",0,-12,0,5,24,Y)
orb("ink",4,-24,0,12,6,8)
part("Arm")
drum("red",0,-10,0,5,20,Y)
orb("ivory",0,-23,0,7,7,7)
part("Note")
orb("gold",-5,0,0,12,8,8)
box("lamp",4,13,0,5,31,6)
bar("gold",(4,28),(17,21),7,6,0)
part("Snare")
drum("red",0,28,0,26,50,Y)
for j in [4,52]: drum("gold",0,j,0,28,8,Y)
for i in range(10):
    a=i*pi/5
    rod("ivory",(26*cos(a),7 if i%2 else 49,26*sin(a)),(26*cos(a+pi/5),49 if i%2 else 7,26*sin(a+pi/5)),1.6)
part("Stop")
drum("red",0,0,0,22,12,Y)
drum("lamp",0,6,0,18,3,Y)
part("Tenement")
base("plum",822)
for i in range(-4,5):
    h=90+(113*i)%160
    x=i*80
    box("blue",x,1679+h/2,-19,81,h,312)
    box("gold",x,1684+h,-19,84,12,325)
    for j in range(1,int(h/33)):
        for s in (-1,1): box("lamp" if (j+i+s)%4 else "ink",x+s*16,1678+j*33,141,14,19,9)
drum("gold",-180,1820,17,80,154,Y)
drum("red",-180,1934,17,95,80,Y,3)
for s in (-1,1):
    for i in range(3):
        x=s*(182+68*i)
        box("oak",x,1300,224,59,373,54)
        for j in range(6):
            box("blue",x,1156+j*58,253,36,42,6)
            box("gold",x,1132+j*58,259,47,6,18)
part("Pane")
box("gold",0,0,0,72,72,16)
box("ink",0,0,7,66,66,9)
for s in (-1,1):
    for t in (-1,1): box("lamp",s*15,t*15,13,26,26,5)
part("Blind")
box("jade",0,-31,0,63,62,5)
for j in range(5): box("blue",0,-7-j*12,3,56,5,5)
part("Terminus")
base("red",846)
for s in (-1,1):
    bar("gold",(0,1850),(s*450,1676),32,621,0)
    for i in range(6):
        x=34+i*69
        box("jade",s*x,1681+(420-x)*.19,0,64,(420-x)*.38,520)
    drum("gold",s*291,1402,218,19,184,Y)
    box("ink",s*291,1452,246,57,127,38)
    for j in [-1,1]: drum("red" if j==1 else "mint",s*291,1452+j*30,268,21,14)
for i in range(-16,17): box("oak",i*21,1210,244,13,16,106)
for z in [217,272]: box("silver",0,1221,z,713,11,14)
for j in range(9):
    x=(j-4)*74
    box("gold",x,1163,247,68,62,38)
    box("ink",x,1163,269,61,53,8)
part("Tram")
box("red",0,55,0,77,70,53,4)
box("ivory",0,70,0,78,38,54)
box("gold",0,92,0,87,9,64)
for i in (-1,0,1): box("blue",i*24,71,29,19,29,4)
for i in (-1,1):
    drum("ink",i*23,13,23,13,12)
    drum("gold",i*23,13,30,8,4)
    bar("gold",(0,96),(21*i,111),3,3,0)
    bar("gold",(0,126),(21*i,111),3,3,0)
    drum("lamp",i*28,32,29,5,7)
part("Tile")
box("ivory",0,0,0,10,10,10)
part("Pin")
drum("gold",0,0,0,7,6)
drum("lamp",0,0,4,5,4)
part("Passenger")
orb("ivory",0,12,0,6,6,6)
drum("red",0,0,0,8,17,Y,4)
drum("ink",0,17,0,8,3,Y)
drum("ink",0,20,0,5,6,Y)
part("Rotor")
wheel(24,5,"red")
part("Valve")
drum("silver",0,0,0,6,57,Y)
for y in [-25,25]: drum("gold",0,y,0,9,6,Y)
orb("lamp",0,30,0,7,7,7)

# Enamelled picture prism. The affine basis follows the points cut by
# the Mutoscope. Axes are 100 mm, pointing right and down on the board.
part("Shard")
b=bmesh.new()
verts=[b.verts.new(pos((x,y,z))) for z in [-1,1] for x,y in [(0,0),(100,0),(0,-100)]]
for face in [(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)]:
    b.faces.new([verts[i] for i in face])
store_bm(b,"gold",(0,0,0),None)
part("Envelope")
box("ivory",0,0,0,60,32,4)
for s in [-1,1]:bar("red",(0,-6),(s*29,14),2,2,3,0)
drum("gold",0,-5,5,5,3)
part("Shield")
for y in (-32,32):
    box("gold",0,y,0,101,4,5)
for s in [-1,1]:
    box("gold",s*49,0,0,4,64,5)
    drum("gold",s*34,0,0,6,6)
drum("gold",0,0,0,20,5)
drum("blue",0,0,3,16,4)
drum("lamp",0,0,6,6,4)
part("Keybed")
for s in [-1,1]:
    x=s*344
    for z,r,c in [(265,37,"ink"),(274,31,"gold"),(283,21,"red"),(287,13,"lamp")]:
        drum(c,x,948,z,r,9)
part("DeskTrim")
# Decorative paper clips, service bolts and graduated launch slot.
for i in range(11):
    x,y=pp(499,194+i*18)
    box("gold" if i in (6,7) else "ink",x,y,1,32 if i%5==0 else 19,3,1,0)
for s in [-1,1]:
    for j in range(5):
        x,y=pp(337+s*125,149+24*j)
        drum("gold",x,y,2,9,3,n=16)
        drum("red",x,y,4,5,3,n=12)
    for j in range(3):
        x,y=pp(337+s*70,68+j*13)
        for d in [-1,1]:bar("red",(x,y+9),(x+d*22,y-6),5,2,2)
for j in range(4):
    box("ink",0,305+j*12,1,114,3,1,0)

made={}
materials={}
from mathutils import Color
for name,objs in stock.items():
    key=name.split('_')[-1]
    cat,tone=paint[key]
    rgb=list(bytes.fromhex(tone))
    tint=[v/255 for v in rgb]
    spec=dict(catalog_key=cat,normal=.12,pigment=.8,roughness=.44,tint=tint)
    if key not in materials: materials[key]=material(root,key,spec,catalog)
    obj=partition(parts,name,objs,spec,materials[key],Matrix.Identity(4),catalog)
    obj.color=(*Color(tint).from_srgb_to_scene_linear(),1.)
    obj.hide_render=True
    made.setdefault(name.split('_')[0],[]).append(obj)
    for o in objs: bpy.data.objects.remove(o,do_unlink=True)
def show(name,x,y,z,angle=0):
    for orig in made[name]:
        o=orig.copy()
        scene.collection.objects.link(o)
        o.hide_render=False
        o.matrix_world=Matrix.Translation(pos((x,y,z))*.001) @ Matrix.Rotation(angle,4,'X')
for i,name in enumerate(["Desk","Theatre","Tenement","Terminus"]):
    show(name,i*1010-1515,0,0)
show("Deck",-1515,1043,146,-66*pi/180)
show("DeskTrim",-1515,1043,146,-66*pi/180)
for j in range(-3,4):show("Cam",-505+j*90,1138,261)
show("Doll",-717,1216,261)
show("Snare",-409,1186,261)
show("Tram",1490,1227,250)
for i in range(16): show("Pane",505+74*(i%4)-111,1412-74*(i//4),268)
bpy.ops.object.camera_add(location=(1.1,-7,3.6))
cam=scene.camera=bpy.context.object
cam.rotation_euler=(Vector((0,0,1))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'
cam.data.ortho_scale=4.5
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='OBJECT'
scene.display.shading.show_cavity=True
scene.render.resolution_x=1800
scene.render.resolution_y=1040
scene.render.image_settings.file_format='JPEG'
scene.render.filepath=str(out/'review.jpg')
bpy.ops.wm.save_as_mainfile(filepath=str(out/'works.blend'))
bpy.ops.render.render(write_still=True)
for o in parts.objects:o.hide_render=False
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    print(export(stage,'arcade_works',parts,material_names_only=True,save_native=False))
    shutil.copyfile(stage/'game/assets/props/arcade_works.glb',root/'game/showcase/arcade_works.glb')
