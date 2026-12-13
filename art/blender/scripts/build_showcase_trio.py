"""Close-up parts for Harukiya. Blender 5.2 -b -P this_file -- review_directory.
Coordinates match the three existing asset builders in metres. Original
colliders, score, furniture transforms and all mechanism owners stay in Godot.
"""
from pathlib import Path
import tempfile
import ast, json, math, sys, shutil
from collections import defaultdict
import bpy, bmesh
from mathutils import Matrix, Vector
here = Path(__file__).resolve().parent
root = here.parents[2]
sys.path.insert(0, str(here))
from fabrication_native_batch import material, partition, export

out = Path(sys.argv[sys.argv.index('--')+1])
(out/'game/assets/props').mkdir(parents=True, exist_ok=True)
(out/'art/blender').mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
def collection(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c
source = collection('Individual stocks')
finished = collection('Performance parts')
catalog = json.loads((root/'game/data/runtime_material_sets.json').read_text())['materials']
slots = dict(Gold='brass', Nickel='nickel_plated', Pearl='porcelain',
             Black='bakelite_black', Walnut='wood_dark')
finishes = {k:dict(catalog_key=v, normal=.08, pigment=.8, roughness=.54, tint=[1.,1.,1.,1.]) for k,v in slots.items()}
mats = {k:material(root,k,f,catalog) for k,f in finishes.items()}
bins = defaultdict(list)
def stock(name, points, faces, bevel=0.):
    mesh = bpy.data.meshes.new("Stock_"+name)
    mesh.from_pydata([(x,-z,y) for x,y,z in points],[],faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel,segments=2,affect='EDGES',clamp_overlap=True)
    assert all(e.is_manifold for e in bm.edges),name
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj=bpy.data.objects.new("Stock_"+name,mesh)
    source.objects.link(obj)
    bins[name].append(obj)

def prism(name, outline, low, high, bevel=0.):
    n=len(outline)
    stock(name,[(x,y,z) for y in (low,high) for x,z in outline],
          [tuple(range(n)),tuple(reversed(range(n,2*n)))]+
          [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],bevel)

def block(name,x,y,z,w,h,d,edge=.0006):
    prism(name,[(x+i*w/2,z+j*d/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],y-h/2,y+h/2,edge)

def section(name, center, axis, profile, n=48, hollow=True):
    w=Vector(axis).normalized()
    u=w.orthogonal().normalized()
    v=w.cross(u)
    pts=[Vector(center)+w*y+r*(u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n))
         for y,r in profile for i in range(n)]
    faces=[]
    for j in range(len(profile) if hollow else len(profile)-1):
        k=(j+1)%len(profile)
        for i in range(n):
            t=(i+1)%n
            faces.append((j*n+i,j*n+t,k*n+t,k*n+i))
    if not hollow:
        faces += [tuple(range(n)),tuple(range(len(pts)-n,len(pts)))]
    stock(name,pts,faces)

def rod(name,a,b,r,n=10):
    delta=Vector(b)-Vector(a)
    section(name,a,delta,[(0,r),(delta.length,r)],n,False)

def rim(name,at,w,r,h,b=.003):
    section(name,at,w,[(-h/2,r-b),(-h/2,r-.0006),(0,r),(h/2,r-.0006),(h/2,r-b)])

# One bevelled lever per note. Low C is at the seated pianist's left.
for i in range(43):
    note=24+12*(i//7)+[0,2,4,5,7,9,11][i%7]
    left=.5-i/43-.00045
    right=.5-(i+1)/43+.00045
    l=left-(.0066 if i and (i-1)%7 in [0,1,3,4,5] else 0)
    r=right+(.0066 if i%7 in [0,1,3,4,5] and i<42 else 0)
    shape=[(left,-.505),(right,-.505)]
    if r!=right: shape += [(right,-.385),(r,-.385)]
    shape += [(r,-.305),(l,-.305)]
    if l!=left: shape += [(l,-.385),(left,-.385)]
    prism('Key_%d_Pearl'%note,shape,.639,.670,.00075)
    if i%7 in [0,1,3,4,5] and i<42:
        block('Key_%d_Black'%(note+1),right-.00045,.668,-.3445,.0126,.036,.077,.0012)

# Inlaid fan, stepped brass shoulders, key slip and fallboard escutcheon.
for s in [-1,1]:
    for j in range(4):
        block('Piano_Gold',s*(.467-j*.009),.947,-.3,.003,.36-j*.018,.005)
    for j in range(1,10):
        a=j*.142
        end=(s*.39*math.sin(a),.832+.27*math.cos(a),-.300)
        rod('Piano_Gold',(s*.065*math.sin(a),.832+.045*math.cos(a),-.300),end,.0021)
        rod('Piano_Pearl',end,(end[0],end[1],-.304),.006,12)
    for j in range(3):
        block('Piano_Gold',s*.271,.781+j*.011,-.30,.382-j*.04,.003,.006)
for y in [.610,.632,.706,.754,1.137]:
    block('Piano_Gold',0,y,-.527 if y<.65 else -.305 if y<.73 else -.30,.977,.003,.004)
for r in [.042,.061,.071]:
    rim('Piano_Gold',(0,.832,-.301),(0,0,1),r,.008,.0035)
rod('Piano_Black',(0,.832,-.298),(0,.832,-.306),.042,40)
rod('Piano_Pearl',(0,.832,-.306),(0,.832,-.310),.019,16)
block('Piano_Gold',0,.695,-.307,.052,.019,.006,.002)
rod('Piano_Black',(0,.696,-.309),(0,.696,-.311),.004,12)
# Mirror the authored, arched spruce plate's exact Catmull-Rom outline.
tree=ast.parse((here/'build_harukiya_bass.py').read_text())
half=next(ast.literal_eval(x.value) for x in tree.body if isinstance(x,ast.Assign)
          and getattr(x.targets[0],'id','')=='half')
p=[Vector(x) for x in half+[(-x,y) for x,y in reversed(half[1:-1])]]
edge=[]
for i in range(len(p)):
    a,b,c,d=(p[j%len(p)] for j in range(i-1,i+3))
    for t in (0,1/3,2/3):
        edge.append(.5*(2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
for frac,key,width in [(1,'Pearl',.008),(.974,'Black',.010),(.948,'Gold',.006)]:
    profile=[(frac-width,0),(frac,0),(frac,.0018),(frac-width,.0018)]
    points=[]
    for f,h in profile:
        for q in edge:
            x,y=Vector((0,.72))+(q-Vector((0,.72)))*f
            points.append((x,y,.107+.0756*(1-f)+h-.0006))
    n=len(edge)
    stock('Bass_'+key,points,[(j*n+i,j*n+(i+1)%n,((j+1)%4)*n+(i+1)%n,((j+1)%4)*n+i) for j in range(4) for i in range(n)])
for j in range(4):
    x=(j-1.5)*.022
    rim('Bass_Gold',(x,.517,.194),(0,0,1),.008,.005)
    rod('Bass_Nickel',(x,.517,.193),(x,.517,.20),.003)
for s in (-1,1):
    for y in (.349,.405,.461):
        rod('Bass_Gold',(0,y-.023,.192),(s*.014,y,.192),.0018)
        rod('Bass_Gold',(0,y+.023,.192),(s*.014,y,.192),.0018)
        rod('Bass_Pearl',(0,y,.192),(0,y,.194),.005)
# Unit speaking stock. Godot places each link between two moving samples.
rod('Wire_Nickel',(0,0,0),(0,1,0),.0012,12)

# New shell jackets, rolled edge trim, tension collars and resonant-head inlay.
for at,r,h,axis,count in [
    ((.18,.335,-.205),.3048,.4,(0,0,1),10),
    ((-.12,.925,-.245),.1524,.235,(0,.985,.174),6),
    ((.265,.945,-.235),.1778,.255,(0,.985,.174),8),
    ((.66,.57,.14),.2032,.36,(0,1,0),8),
    ((-.285,.645,.10),.1778,.14,(0,1,0),8)]:
    at=Vector(at)
    w=Vector(axis).normalized()
    u=w.cross(Vector((1,0,0))).normalized()
    v=w.cross(u)
    for s in (-1,1):
        rim('Kit_Gold',at+w*s*(h*.5+.015),w,r+.009,.004,.013)
        rim('Kit_Black',at+w*s*h*.30,w,r+.0025,.013)
        rim('Kit_Gold',at+w*s*h*.30,w,r+.0035,.004)
    rim('Kit_Gold',at,w,r+.002,.005)
    for j in range(count):
        a=j*math.tau/count
        mid=u*math.cos(a)+v*math.sin(a)
        rod('Kit_Gold',at+mid*r,at+mid*(r+.006),.016,16)
        rod('Kit_Black',at+mid*(r+.006),at+mid*(r+.008),.011,16)
        rod('Kit_Pearl',at+mid*(r+.008),at+mid*(r+.009),.005,10)
        for s in (-1,1):
            for k in (-1,1):
                b=a+k*.15
                end=u*math.cos(b)+v*math.sin(b)
                rod('Kit_Gold',at+mid*(r+.001)+s*w*h*.24,at+end*(r+.0015)+s*w*.006,.0018,8)
for r in [.264,.25,.114,.104]:
    rim('Kit_Black',(.18,.335,-.407),(0,0,1),r,.003,.005)
for i in range(24):
    q=Vector((math.cos(i*math.tau/24),math.sin(i*math.tau/24),0))
    a=Vector((.18,.335,-.407))
    rod('Kit_Gold',a+q*.121,a+q*(.224 if i%2==0 else .18),.0024)
# Removable actions mounted to the fallboard and the kit's hi-hat rod.
for spec in ("Celesta","Reed"):
    block(spec+"_Black",0,.958,-.314,.824,.282,.019,.005)
    for y in (.821,1.095):
        block(spec+"_Gold",0,y,-.331,.828,.012,.018,.002)
    for side in (-1,1):
        block(spec+"_Gold",side*.407,.958,-.331,.01,.27,.018,.002)
    for index in range(13):
        x=(6-index)*.059
        if spec=="Celesta":
            height=.214-index*.007
            block(f"Bell_{index}_Nickel",x,.958,-.342,.046,height,.014,.003)
            for y in (.958-height*.28,.958+height*.28):
                rod("Celesta_Gold",(x,y,-.323),(x,y,-.354),.0045,12)
        else:
            height=.225-abs(index-6)*.018
            for s in (-1,1):
                rod("Reed_Gold",(x+s*.012,.841,-.343),(x+s*.012,.841+height,-.343),.010,16)
                block("Reed_Black",x+s*.012,.872,-.353,.014,.009,.003)
rod("Jingle_Black",(-.66,1.025,.15),(-.66,1.056,.15),.016,20)
for y in (1.02,1.061):
    rim("Jingle_Gold",(-.66,y,.15),(0,1,0),.119,.007,.013)
for i in range(10):
    a=i*math.tau/10
    x,z=-.66+.112*math.cos(a),.15+.112*math.sin(a)
    rod("Jingle_Gold",(x,1.018,z),(x,1.065,z),.0025)
    for s in (-1,1):
        section("Jingle_Nickel",(x,1.04+s*.002,z),(0,s,0),
                [(0,.022),(.0015,.022),(.006,.008),(.006,.003),(.0045,.003),(.0045,.008)],20)
for name,objects in bins.items():
    k=name.split('_')[-1]
    partition(finished,name,objects,finishes[k],mats[k],Matrix.Identity(4),catalog)
source.hide_render=True
source.hide_viewport=True
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'trio.blend'))
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    result=export(stage,'trio',finished,save_native=False)
    shutil.copyfile(stage/'game/assets/props/trio.glb',root/'game/showcase/trio.glb')
    result['asset']='game/showcase/trio.glb'
    (out/'derivatives.json').write_text(json.dumps(result,default=str))
print('TRIO',len(bins),sum(len(o.data.polygons) for o in finished.objects))
