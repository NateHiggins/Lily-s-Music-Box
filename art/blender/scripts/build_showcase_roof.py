"""Orison roof observatory and Queens roofline fittings, in Godot metres.
Blender -b -P build_showcase_roof.py -- <review_dir>
City stock uses the city shell frame. Deck stock uses the local roof frame.
"""
from collections import defaultdict
from pathlib import Path
import json
import math
import shutil
import sys
import tempfile
import bmesh
import bpy
from mathutils import Matrix, Vector

here = Path(__file__).resolve().parent
root = here.parents[2]
sys.path.insert(0, str(here))
from fabrication_native_batch import material, partition, export

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = bpy.data.collections.new('Orison rooftop')
scene.collection.children.link(parts)
catalog = json.loads((root/'game/data/runtime_material_sets.json').read_text())['materials']
data=root/'game/data'
layout=json.loads((data/'orison_v2_blockout.json').read_text())
floor=next(l['y'] for l in layout['levels'] if l['id']=='ROOF')
assert abs(floor-19.2)<1e-4
stone,metal,brass,opal,glass,dark,wood = ('limestone','cast_iron','brass','milk_glass',
    'glass_drawn_expressive','arcade_terrazzo_dark','wood_dark')
swatches = {stone:(.63,.49,.32),metal:(.065,.082,.084),brass:(.71,.39,.105),
    opal:(1,.84,.54),glass:(.235,.355,.427),dark:(.13,.12,.12),wood:(.28,.115,.05)}
bins=defaultdict(lambda: ([],[]))
X,Y,Z=map(Vector,[(1,0,0),(0,1,0),(0,0,1)])
copper='copper_aged'
blue='enamel'
swatches.update({copper:(.11,.31,.27),blue:(.025,.08,.12)})
family='Dial'

def solid(key,points,faces):
    verts,polys=bins[family+'_'+key]
    offset=len(verts)
    verts.extend((x,-z,y) for x,y,z in points)
    polys.extend(tuple(offset+i for i in face) for face in faces)

def prism(key,ring,delta):
    n=len(ring)
    solid(key,ring+[p+delta for p in ring],
        [tuple(range(n)),tuple(reversed(range(n,2*n)))]+
        [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])

def bar(key,first,last,width,depth=None,along=None):
    p,q=Vector(first),Vector(last)
    axis=(q-p).normalized()
    u=axis.cross(along if along is not None else (Y if abs(axis.y)<.99 else Z)).normalized()
    v=axis.cross(u)
    assert u.length>.99
    prism(key,[p+u*width*x/2+v*(depth or width)*y/2 for x,y in
               [(-1,-1),(1,-1),(1,1),(-1,1)]],q-p)

def box(key,x,y,z,w,h,d):
    bar(key,(x,y-h/2,z),(x,y+h/2,z),w,d)

def turn(key,at,axis,profile,n=16):
    # Turned profiles are solid, closed at the ends.
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    pts=[Vector(at)+axis*h+r*(u*math.cos(math.tau*i/n)+v*math.sin(math.tau*i/n))
         for h,r in profile for i in range(n)]
    faces=[(i,(i//n)*n+(i+1)%n,(i//n)*n+(i+1)%n+n,i+n) for i in range(len(pts)-n)]
    solid(key,pts,faces+[tuple(range(n)),tuple(range(len(pts)-n,len(pts)))])

def disc(key,at,axis,r,h,n=24):
    turn(key,at,axis,[(-h/2,r),(h/2,r)],n)

def ring(key,at,axis,r,w,h,n=32):
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    loop=[Vector(at)+u*r*math.cos(math.tau*i/n)+v*r*math.sin(math.tau*i/n) for i in range(n)]
    for i,p in enumerate(loop): bar(key,loop[i-1],p,w,h,axis)


# Level azimuth ring at the telescope. Two half-tones on each compass point.
dial=Vector((-1.5,19.336,-10.2))
turn(blue,dial,Y,[(-.122,1.59),(-.037,1.59),(.006,1.51)],96)
for r,w in [(1.526,.04),(1.446,.018),(1.226,.025),(.996,.014),(.59,.018),(.24,.036)]:
    ring(brass,dial+Y*.008,Y,r,w,.012,96)
for i in range(120):
    a=math.tau*i/120
    d=Vector((math.sin(a),0,-math.cos(a)))
    o=dial+Y*.011
    bar(opal if i%10==0 else brass,o+d*1.418,o+d*(1.255 if i%5==0 else 1.346),
        .032 if i%5==0 else .012,.009)
    if i%5: continue
    tip=o+d*(1.178 if i%15==0 else .871 if i%10==0 else .511)
    for side,key in [(1,brass),(-1,copper)]:
        prism(key,[o+d*.19,o+d*.435+d.cross(Y)*side*(.106 if i%15==0 else .046),tip],Y*.006)
disc(brass,dial+Y*.018,Y,.193,.01,36)
# Copper-bound coping with riveted seam straps and inset lights.
family='Rim'
for center,along,length in [((0,19.47,-12.35),X,31.3),((0,19.47,11.65),X,31.3),
        ((-15.65,19.47,-.35),Z,23.61),((15.65,19.47,-.35),Z,23.61)]:
    c=Vector(center)
    across=along.cross(Y)
    n=round(length/1.96)
    for h,w,key in [(0,.348,copper),(.012,.19,metal),(.021,.039,brass)]:
        bar(key,c+Y*h-along*length*.5,c+Y*h+along*length*.5,w,.014)
    for j in range(n):
        p=c+along*length*((j+.5)/n-.5)
        bar(brass,p-across*.18+Y*.032,p+across*.18+Y*.032,.075,.014)
        for side in [-1,1]:
            disc(metal,p+Y*.043+across*.139*side,Y,.017,.012,8)
        if j%2==0:
            disc(brass,p+Y*.041,Y,.107,.058)
            disc(opal,p+Y*.076,Y,.083,.031)
            disc(metal,p+Y*.103,Y,.093,.024)
            disc(brass,p+Y*.118,Y,.057,.01)

# The original two bulkheads retain their doors, pipework and weather caps.
family='Hut'
for space in layout['spaces']:
    if space['id'] not in ('ROOF_PUBLIC_CORE','ROOF_SERVICE_CORE'): continue
    x0,z0,x1,z1=space['rect']
    for side in [-1,1]:
        for along,normal,at,length in [
                (X,Z*side,Vector(((x1+x0)/2,0,z0 if side<0 else z1)),x1-x0),
                (Z,X*side,Vector((x0 if side<0 else x1,0,(z0+z1)/2)),z1-z0)]:
            def course(key,u,y,w,h,depth,offset):
                p=at+along*u+Y*y+normal*offset
                bar(key,p-along*w/2,p+along*w/2,h,depth,normal)
            for y,h,w,key in [(21.82,.064,.17,brass),(21.96,.204,.161,blue),
                              (22.11,.092,.19,stone),(22.18,.044,.213,copper),(22.234,.043,.224,brass)]:
                course(key,0,y,length+w*2,h,w,w/2)
            for k in range(round(length/.295)):
                u=length*((k+.5)/round(length/.295)-.5)
                course(brass,u,21.96,.041,.173,.029,.173)
            for s in [-1,1]:
                u=s*(length/2-.123)
                course(stone,u,20.54,.5,2.54,.18,.082)
                for i in [-1,0,1]:
                    course(copper,u+i*.12,20.55,.056,2.135,.037,.18)
                for y,w,h,key in [(19.49,.55,.434,metal),(19.73,.563,.044,brass),
                                  (21.661,.535,.071,brass),(21.75,.594,.094,copper)]:
                    course(key,u,y,w,h,.223,.09)
            if normal.x==-1:
                door=0 if x0<0 else 3
                u=door-at.z
                for edge in [-1,1]:
                    course(copper,u+.677*edge,20.456,.169,2.338,.065,.104)
                    course(brass,u+.598*edge,20.456,.024,2.338,.054,.151)
                course(blue,u,21.604,1.617,.33,.091,.105)
                course(brass,u,21.744,1.68,.035,.043,.157)
                # Low louvres are backed by the existing sealed enclosure.
                for center in ([-2.39,2.39] if x0<0 else [1.734,3.38]):
                    course(metal,center,20.48,1.36,1.475,.077,.107)
                    for i in range(11):
                        course(copper,center,19.883+.119*i,1.192,.045,.082,.175)
                    for edge in [-1,1]:
                        course(brass,center+edge*.634,20.48,.033,1.42,.036,.166)
                continue
            for k in [-1,1]:
                u=k*(length*.5-.662)
                course(metal,u,20.91,.27,1.246,.093,.144)
                for j in [-1,0,1]:
                    course(opal,u+.074*j,20.94,.057,1.03-.197*abs(j),.044,.218)
                for y in (20.44,20.7,21.18,21.44):
                    course(brass,u,y,.289,.031,.103,.235)
            if length<4:
                for j in range(7):
                    course(copper,(j-3)*.19,20.53,.14,1.74-.256*abs(j-3),.065,.112)
                for y in [20.18,20.88]:course(brass,0,y,1.56,.041,.087,.151)
            if length>4:
                course(blue,0,20.52,length-2.03,1.44,.063,.152)
                for y in (19.8,19.886,21.15,21.24):
                    course(brass,0,y,length-2.04,.029,.036,.194)
                for k in [-1,1]:
                    for j in range(5):
                        course(copper,k*(length*.5-1.22-.123*j),20.52,.087,1.14-.151*j,.053,.201)

# Winged sun / radio tuning dial. The three rings repeat the arcade clock.
for sign in [-1,1]:
    p=Vector((1.6,20.52,sign*4.07))
    for r,w,key in [(.434,.03,opal),(.485,.024,copper),(.555,.025,brass)]:
        ring(key,p,Z,r,w,.038,48)
    for i in range(36):
        a=math.tau*i/36
        ray=Vector((math.sin(a),math.cos(a),0))
        bar(brass,p+ray*.334,p+ray*.412,.026 if i%3==0 else .011,.035,Z)
    for d in [-1,1]:
        for j in range(4):
            bar(brass if j else opal,p+X*d*.588+Y*(.165-.11*j),
                p+X*d*(1.886-.274*j)+Y*(.165-.11*j),.049,.035,Z)
    disc(brass,p,Z,.199,.05)
    disc(opal,p,Z,.148,.062)
# Head end insulators and storm instrument on the public bulkhead.
for i in range(5):
    x=3.68+i*.286
    box(metal,x,22.523,-3.51,.123,.377,.123)
    for j in range(3): disc(opal,(x,22.695+j*.073,-3.51),Y,.091,.049,12)
    if i:bar(copper,(x-.286,22.89,-3.51),(x,22.89,-3.51),.038)
mast=Vector((1.6,22.35,-3.16))
turn(brass,mast,Y,[(0,.245),(.38,.245),(.54,.124),(.604,.072),(2.433,.045)])
for side in [-1,1]:
    bar(metal,mast+X*side*1.34+Y*.081,mast+Y*1.64,.043)
    disc(copper,mast+X*side*1.34+Y*.084,Y,.119,.152)
for y in [.46,1.079,1.68,2.01,2.33]:
    disc(metal,mast+Y*y,Y,.112,.08)
disc(opal,mast+Y*2.66,Y,.092,.198)
disc(brass,mast+Y*2.77,Y,.114,.042)
family='Rotor'
disc(copper,(0,0,0),Y,.097,.28)
for i in range(3):
    a=i*math.tau/3
    d=Vector((math.sin(a),0,math.cos(a)))
    axis=d.cross(Y)
    bar(brass,(0,0,0),d*.678,.032)
    turn(copper,d*.68,axis,[(-.179,.04),(-.127,.127),(-.067,.163),(0,.18),(.012,.159),
                            (-.056,.139),(-.118,.092),(-.146,.03)],20)
    disc(brass,d*.68+axis*.011,axis,.18,.014,20)
# Concentric stays on the existing pressure vessel and an aviation lantern.
family='Tank'
for y,r in [(21.87,1.109),(22.019,1.109),(22.937,1.109),(23.106,1.135)]:
    ring(copper if y<22 else brass,(-8.6,y,-5.7),Y,r,.037,.058,56)
for i in range(12):
    a=math.tau*i/12
    p=Vector((-8.6+1.107*math.sin(a),22.019,-5.7+1.107*math.cos(a)))
    bar(brass,p,p+Y*.939,.022)
    for y in [0,.927]:disc(brass,p+Y*y,Y,.046,.072,10)
turn(metal,(-8.6,23.82,-5.7),Y,[(0,.237),(.131,.237),(.278,.101),(.42,.101)])
disc(opal,(-8.6,24.34,-5.7),Y,.102,.208)
disc(brass,(-8.6,24.47,-5.7),Y,.142,.065)

# City elevations and their assembly offsets use Blender XY. The deck's
# local frame is turned through 180 degrees relative to the street.
exterior=data/'orison_v2/exterior'
frame=json.loads((exterior/'street_frame.json').read_text())
offsets={r['id']:r.get('assembly_translation_m',[0,0,0]) for r in
         json.loads((exterior/'city_elevations.json').read_text())['buildings']}
buildings=json.loads((root/'art/blender/city_elevations_construction.json').read_text())['buildings']
lots={r['id'][5:]:r for r in buildings}
def seat(name,x,z):
    row=lots[name]
    dx,dz,h=offsets[row['id']]
    left,front,right,back=row['original_roof_rect']
    x0,x1=-(right+dx),-(left+dx)
    z0=front+dz+frame['source_threshold_z']-11.65
    assert x0<x<x1 and z0<z<z0+back-front,(name,x,z)
    return Vector((x,row['roof_height']+h+.26,z))

# Timber and steel sign trusses with stepped light boxes. Label3D carries type.
for name,x,z,normal,width in [('nw3',42.1,11.04,-X,7.52),('ne2',-37,12.63,X,5.65),
        ('far_s',4,-77,Z,15.4),('far_ne',-53,50,-Z,12.6)]:
    family='Sign'+name.replace('_','')
    at=seat(name,x,z)
    along=Y.cross(normal)
    def rail(key,u,y,w,h,d,v=0):
        p=at+Y*y+along*u+normal*v
        bar(key,p-along*w/2,p+along*w/2,h,d,normal)
    for i in [-1,0,1]:
        p=at+along*i*width*.415
        bar(metal,p-Y*.135,p+Y*3.18,.143)
        bar(metal,p-normal*1.62-Y*.13,p+Y*2.98,.103)
        box(stone,*(p-normal*1.62),.48,.36,.48)
        if i:bar(metal,p+Y*1.32,at+Y*.12,.071)
    rail(blue,0,2.45,width,1.83,.16)
    for y in (1.58,3.32):
        rail(brass,0,y,width+.11,.109,.204)
        for i in range(21):
            disc(opal,at+Y*y+normal*.129+along*width*(i-10)/21,normal,.039,.066,8)
    for i in range(3):
        rail(copper,0,3.46+i*.169,width*(.86-.176*i),.187,.162)
        rail(opal,0,3.46+i*.169,width*(.77-.163*i),.056,.054,.102)
    for side in [-1,1]:
        for j in range(3):
            rail(opal,(width/2-.111-.137*j)*side,2.45,.058,1.33-j*.264,.06,.098)
    if name=='nw3':
        for r in [1.18,.859,.484]:
            ring(brass,at+Y*4.11,normal,r,.065,.088)
        disc(opal,at+Y*4.11,normal,.21,.182)

# Riveted industrial monitors, furnace flues and aerial feeders break up flat
# rooflines around the active skyline, well below the scope's solar targets.
for name,x,z,axis in [('nw3',47,-3,X),('ne2',-39,26,Z),('far_s',-11,-80,X),
        ('far_ne',-68,51,X),('se2',-36,-34,Z),('back_e',-17,65,X)]:
    family='Works'+name.replace('_','')
    p=seat(name,x,z)
    v=axis.cross(Y)
    for k in range(-2,3):
        m=p+axis*.74*k
        bar(blue,m-Y*.124,m+Y*.684,.711,1.91,v)
        for s in [-1,1]:
            bar(copper,m+Y*1.14,m+Y*.673+s*v*1.067,.121,.74,axis)
            bar(glass,m+Y*.249+s*v*.959,m+Y*.578+s*v*.959,.57,.042,v)
    for k in [-1,1]:
        m=p+v*1.39+axis*k*1.31
        h=2.33+k*.529
        turn(metal,m,Y,[(-.166,.31),(.24,.31),(.38,.187),(h,.174)],12)
        for y in [.49,h-.44,h-.08]:disc(copper,m+Y*y,Y,.224,.112,12)
        turn(metal,m,Y,[(h,.181),(h+.18,.31),(h+.33,.3)],12)
    for k in [-1,1]:
        m=p-v*1.43+axis*k*1.644
        disc(metal,m+Y*1.4,Y,.047,3.05,10)
        for j in range(3):disc(brass,m+Y*(2.35+.23*j),Y,.097,.116,10)
    for j in range(3):
        for k in range(-5,5):
            def cable(t):
                return p-v*1.43+axis*t*.3288+Y*(2.24+.23*j+.11*(t/5)**2)
            bar(metal,cable(k),cable(k+1),.026)

# The bridge has its own engineering frame. Use the source upper-chord nodes
# directly, then bind to the existing bridge transform in the runtime.
family='Bridge'
bridge=json.loads((root/'art/blender/city_bridge_construction.json').read_text())
for label,point in bridge['nodes'].items():
    if not label.startswith('T'): continue
    x,y,z=point
    post=Vector((x,z+.49,-y))
    disc(metal,post+Y*.38,Y,.095,.87,8)
    disc(brass,post+Y*.8,Y,.267,.134,10)
    turn(opal,post,Y,[(.86,.156),(1.103,.362),(1.408,.321),(1.615,.116)],10)
    disc(metal,post+Y*1.616,Y,.176,.067,10)

for name,(verts,faces) in bins.items():
    family,key=name.split('_',1)
    mesh=bpy.data.meshes.new(name+'Stock')
    mesh.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_manifold for e in bm.edges),name
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj=bpy.data.objects.new(name+'Stock',mesh)
    spec=dict(catalog_key=key,normal=.16,pigment=.8,roughness=.5,tint=[1.,1.,1.,1.])
    part=partition(parts,name,[obj],spec,material(root,key,spec,catalog),Matrix.Identity(4),catalog)
    part.color=(*swatches[key],1.)
    bpy.data.objects.remove(obj,do_unlink=True)
    if family=='Rotor': part.location=(1.6,3.16,24.78)
bpy.ops.object.camera_add()
cam=bpy.context.object
scene.camera=cam
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='OBJECT'
scene.display.shading.show_cavity=True
scene.render.resolution_x,scene.render.resolution_y=1280,800
scene.render.image_settings.file_format='JPEG'
for view,pos,aim,lens in [
        ('bridge',(154,26,110),(143,9,103),36),
        ('entry',(-8,1,21),(-2,0,20.9),26),
        ('station',(1.65,12,20.88),(1.61,3.84,21.46),28),
        ('roof',(-11,11.8,24.78),(-.63,2.85,20.35),22),
        ('radio',(29,-9,22),(42,-11,22.5),42),
        ('dial',(-1.6,10.3,23),(-1.5,10.2,19.33),25),
        ('works',(-45,38,25),(-36,34,21.8),45)]:
    cam.location=pos
    cam.data.lens=lens
    cam.rotation_euler=(Vector(aim)-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(view+'.jpg'))
    if view=='station': bpy.ops.wm.save_as_mainfile(filepath=str(out/'observatory.blend'))
    bpy.ops.render.render(write_still=True)
for part in parts.objects: part.location=(0,0,0)
bpy.context.view_layer.update()
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    export(stage,'observatory',parts,material_names_only=True,save_native=False)
    shutil.copyfile(stage/'game/assets/props/observatory.glb',root/'game/showcase/observatory.glb')
