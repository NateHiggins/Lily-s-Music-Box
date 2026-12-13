"""After-hours Vantry Arcade. Blender 5.2 -b -P this_file -- review_dir
A reversible lining on the measured plaza. Source axes below are passage
x, height, z. Keep the shutter tracks, clock, swinging leaves and sky clear.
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
parts = bpy.data.collections.new('Signal gallery')
scene.collection.children.link(parts)
catalog = json.loads((root/'game/data/runtime_material_sets.json').read_text())['materials']
plan = json.loads((root/'art/data/arcade_plaza/roof_plan.json').read_text())
layout = json.loads((root/'art/data/arcade_plaza/source_plan.json').read_text())
span = plan['nave']
origin = layout['source_origin_blender_m']
a,b = [x+origin[0] for x in span['u_span_m']]
start,end = [v-origin[1] for v in span['v_span_m']]
count = math.ceil((end-start)/span['bay_max_m'])
pitch = (end-start)/count
centre = (a+b)/2
assert abs(centre-14)<.001 and count==15 and span['arch_segments']==12
stone,metal,brass,opal,glass,dark,wood = ('limestone','cast_iron','brass','milk_glass',
    'glass_drawn_expressive','arcade_terrazzo_dark','wood_dark')
swatches = {stone:(.63,.49,.32),metal:(.065,.082,.084),brass:(.71,.39,.105),
    opal:(1,.84,.54),glass:(.235,.355,.427),dark:(.13,.12,.12),wood:(.28,.115,.05)}
bins=defaultdict(lambda: ([],[]))
X,Y,Z=map(Vector,[(1,0,0),(0,1,0),(0,0,1)])
family='Hall'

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

# Bronze thresholds, two-tone terrazzo and an inlaid dial at the crossing.
cross=52.27333
for side in (-1,1):
    for offset,w,key in [(2.59,.24,dark),(2.42,.026,brass),(2.76,.024,brass),
                         (1.51,.036,dark),(1.46,.013,brass)]:
        box(key,14+side*offset,.001,48.2,w,.002,19.2)
    for i in range(24):
        disc(brass,(14+side*2.59,.003,39+i*.785),Y,.064,.002,4)
for r,w,key in [(1.32,.1,dark),(1.23,.022,brass),(.94,.016,dark),(.41,.036,brass)]:
    ring(key,(14,.002,cross),Y,r,w,.002,64)
for i in range(32):
    t=i*math.tau/32
    d=Vector((math.sin(t),0,math.cos(t)))
    mid=Vector((14,.002,cross))
    bar(brass,mid+d*(.98 if i%4==0 else 1.09),mid+d*1.17,.032,.002)
    if i%2==0:
        perp=d.cross(Y)
        prism(dark,[mid+d*.15,mid+d*.42+perp*.072,mid+d*(.89 if i%4==0 else .66),
                    mid+d*.42-perp*.072],Y*.002)
disc(brass,(14,.004,cross),Y,.159,.002,40)
disc(dark,(14,.006,cross),Y,.116,.002,40)

# Retain the weather skin and its structural ribs. Add riveted inner flanges,
# lattice spandrels and opal diamonds beneath alternate lights of the barrel.
def arch(i,z):
    t=i/6-1
    return Vector((centre+(b-a)*t/2,span['spring_m']+
        (span['crown_m']-span['spring_m'])*math.sqrt(max(0,1-t*t)),z))

for j in range(12):
    z=start+j*pitch
    for i in range(12):
        p,q=arch(i,z),arch(i+1,z)
        bar(metal,p-Y*.163,q-Y*.163,.065,.147,Z)
        bar(brass,p-Y*.199,q-Y*.199,.015,.066,Z)
        if j<11:
            middle=(p+q)/2+Z*pitch*.5-Y*.055
            d=(q-p)*.44
            e=Z*(pitch*.43)
            diamond=[middle+d,middle+e,middle-d,middle-e]
            for k,point in enumerate(diamond):
                bar(brass if i in (1,10,5,6) else metal,diamond[k-1],point,.021,.022)
            if i in (1,10,5,6):
                prism(opal,[middle+(v-middle)*.32 for v in diamond],-.012*Y)
    for side in (-1,1):
        x=centre+side*3.107
        bar(metal,(x,6.17,z),(x-side*.99,8.78,z),.071,.118,Z)
        for k in range(3):
            r=.13+k*.056
            ring(brass,(x-side*(.215+.19*k),7.23+k*.56,z),Z,r,.029,.065,12)
        box(stone,x,5.38,z,.182,3.59,.165)
        for h,w in [(4.075,.29),(6.78,.25),(6.88,.34),(7.02,.4)]:
            box(brass if h==6.88 else stone,x-side*.04,h,z,w,.094,w)
        box(brass,x-side*.094,5.43,z,.025,2.48,.048)
        if j==11: continue
        # Narrow opal fanlights over fixed transoms with stepped heads.
        c=z+pitch*.5
        box(metal,x,5.408,c,.061,2.714,pitch-.155)
        for k in range(-2,3):
            h=1.98-.189*abs(k)
            y=4.48+h*.5
            box(glass,x-side*.039,y,c+k*.31,.022,h,.283)
            box(opal,x-side*.055,y+h*.5-.104,c+k*.31,.019,.19,.27)
            box(brass,x-side*.06,y-h*.5,c+k*.31,.04,.048,.31)
            box(brass,x-side*.057,y,c+k*.31,.014,.018,.288)
        for k in range(-3,4):
            box(stone,x-side*.06,3.855,c+k*.23,.136,.175,.108)
for side in (-1,1):
    x=14+side*3.12
    for y,w,h,key in [(3.58,.26,.1,metal),(3.65,.23,.06,brass),(3.8,.17,.28,stone),
                       (3.966,.32,.082,stone),(4.029,.36,.04,brass),(4.113,.42,.13,stone),
                       (6.99,.22,.1,metal),(7.105,.24,.056,brass)]:
        box(key,x,y,49.345,w,h,21.49)
    # Two exposed signal conduits with ceramic insulators.
    for y in [4.22,4.31]:
        box(metal,x-side*.157,y,49.345,.026,.026,21.49)
        for j in range(12):
            disc(opal,(x-side*.125,y,start+j*pitch),X,.041,.119,10)
    for z in ([38.7,44.2,50.3,54.4,57.35] if side<0 else [38.7,44.6,50.1,53.8,58.9]):
        for y,w,h,d,key in [(1.65,.104,3.3,.13,wood),(.2,.165,.4,.2,metal),
                (.43,.17,.046,.19,brass),(2.73,.19,.062,.22,brass),(2.84,.17,.107,.21,wood)]:
            box(key,x,y,z,w,h,d)
        for dz in [-.046,.046]:
            box(brass,x-side*.057,1.54,z+dz,.018,2.12,.013)
# An independent clock corona, twelve wired lamps and two broadcast loops.
for y,r in [(4.49,.51),(5.43,.53),(5.53,.416)]:
    ring(brass,(14,y,cross),Y,r,.039,.052)
for j in range(12):
    angle=j*math.tau/12
    x,z=14+.513*math.cos(angle),cross+.513*math.sin(angle)
    disc(opal,(x,4.47,z),Y,.046,.076,12)
    if j%3!=0:
        bar(metal,(x,4.49,z),(x,5.43,z),.022)
    bar(brass,(x,5.43,z),(14,5.827,cross),.025)
for r in [.39,.56]:
    ring(brass,(14,6.48,cross),Z,r,.024,.03)
disc(opal,(14,6.48,cross),Z,.109,.16)

# Opal bowls and stained brass perimeter cages around the live bulbs.
# A single high-poly pattern is shared by all fixtures of each size.
for family,rad in [('Pendant',.398),('Sconce',.149)]:
    def spun(key,profile):
        turn(key,(0,0,0),Y,[(y*rad,r*rad) for y,r in profile],32)
    spun(opal,[(-.67,.2),(-.57,.5),(-.3,.88),(.02,1),(.29,.91),(.43,.63)])
    spun(brass,[(-.75,.16),(-.665,.34),(-.614,.365)])
    spun(metal,[(.36,.81),(.43,1.03),(.49,1.03),(.64,.54),(.72,.21)])
    spun(brass,[(.711,.22),(.78,.25),(.85,.11),(.91,.116)])
    for y,r in [(.05,1.012),(.335,.902),(-.3,.879),(.475,1.048)]:
        ring(brass,(0,y*rad,0),Y,rad*r,rad*.037,rad*.052)
    for j in range(8):
        t=j*math.tau/8
        d=Vector((math.cos(t),0,math.sin(t)))
        profile=[(-.665,.31),(-.318,.91),(.055,1.03),(.407,.911)]
        pts=[rad*(Y*y+d*r) for y,r in profile]
        for i in range(3):bar(metal,pts[i],pts[i+1],rad*.039)
        if family=='Pendant':
            bar(brass,pts[-1],Y*.628+d*.034,.013)
    if family=='Pendant':
        disc(brass,(0,.47,0),Y,.034,.356)
        disc(metal,(0,.527,0),Y,.116,.04)
        disc(brass,(0,.566,0),Y,.09,.048)
        turn(brass,(0,0,0),Y,[(-.425,.008),(-.353,.049),(-.28,.04)])
    else:
        disc(brass,(0,.264,0),Y,.019,.292)
        disc(brass,(0,.388,0),Y,.042,.052)

family='Hall'
for z in [38.71,58.93]:
    box(metal,14,4.1,z,6.28,.16,.116)
    box(wood,14,4.1,z,2.82,.467,.148)
    for h in (3.866,4.334):
        box(brass,14,h,z,2.91,.032,.17)
    for j in range(17):
        t=math.pi*j/16
        end=Vector((14+2.96*math.cos(t),4.15+2.7*math.sin(t),z))
        if j: bar(brass,prev,end,.062,.085,Z)
        bar(metal,(14,4.15,z),end,.038,.054,Z)
        prev=end
    disc(brass,(14,4.46,z),Z,.247,.128)
    disc(opal,(14,4.46,z),Z,.19,.133)

# Numerals are unnecessary on an illuminated public dial. Extend its minute
# track beyond the bezel on all four sides without baking the actual hands.
for normal in (X,-X,Z,-Z):
    face=Vector((14,4.97,cross))+normal*.304
    ring(brass,face,normal,.211,.018,.012,48)
    for i in range(12):
        angle=i*math.pi/6
        ray=Y*math.cos(angle)+normal.cross(Y)*math.sin(angle)
        bar(metal,face+ray*(.144 if i%3==0 else .169),face+ray*.201,.017,.009,normal)
    disc(brass,face+normal*.018,normal,.024,.016)

# After-hours folding grilles, brass signwriter bands and trade displays.
for x,z0,z1 in [(10.86,38.81,44.01),(10.86,44.38,48.16),(10.86,50.5,52.33),
                (10.86,54.64,56.08),(17.14,38.86,42.25),(17.14,44.9,47.18),
                (17.14,50.31,51.46),(17.14,54,56.58)]:
    length=z1-z0
    for y in (.58,.644,2.124,2.181):
        box(brass,x,y,z0+length/2,.021,.016,length)
    for z in (z0+.104,z1-.104):
        box(brass,x,1.38,z,.018,1.59,.015)
        for y in (.757,2.01):
            disc(brass,(x,y,z),X,.074,.025,4)
    if z0==38.81:
        box(metal,10.68,1.41,41.41,.04,2.14,5.19)
        for i in range(16):
            z=z0+i*.322
            for j in range(3):
                y=.56+j*.55
                for d in (-1,1):
                    bar(brass,(x,y,z+.161+.16*d),(x,y+.55,z+.161-.16*d),.016,.022,X)
# Oversize warded key and the odd stock of the shoe rebuilder.
for j in range(3):
    z=50.83+.574*j
    y=1.74-.13*(j%2)
    bar(metal,(10.61,2.22,z),(10.61,y+.16,z),.009)
    ring(brass,(10.61,y,z),X,.161,.044,.043,24)
    bar(brass,(10.61,y-.16,z),(10.61,.867,z),.056)
    for k in range(4):
        box(brass,10.61,.91+.069*k,z+.065,.056,.052,.113 if (j+k)%3==1 else .174)
for j in range(5):
    z=44.82+.69*j
    h=.74+.163*(j%3)
    box(wood,10.44,h/2,z,.46,h,.598)
    box(brass,10.44,h,z,.48,.026,.61)
    # Patented spring heels under a polished wooden last.
    for k in range(4):
        ring(brass,(10.47,h+.021+.038*k,z+.132),Y,.075,.017,.014,12)
    turn(wood,(10.47,h+.239,z),Z,[(-.267,.028),(-.217,.086),(-.059,.1),(.107,.079),(.21,.088),(.22,.058)])
    disc(brass,(10.47,h+.34,z+.111),Y,.076,.122)
    disc(metal,(10.47,h+.393,z+.111),Y,.087,.032)
# Wheel supports on the after-hours carts.
family='Axle'
for d in [-1,1]:
    disc(metal,(0,.22,d*.43),X,.034,.92)
    for side in [-1,1]:
        foot=Vector((side*.46,.22,d*.43))
        bar(metal,foot,foot+Vector((-side*.15,.24,-d*.08)),.049)
        disc(brass,foot,X,.042,.093)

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
    if family=='Pendant': part.location=(14,-53,3.22)
    if family=='Sconce': part.location=(11.03,-54.34,2.15)
    if family=='Axle': part.location=(13,-46.94,0)

bpy.ops.object.camera_add()
cam=bpy.context.object
scene.camera=cam
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='OBJECT'
scene.display.shading.show_cavity=True
scene.render.resolution_x,scene.render.resolution_y=1280,800
scene.render.image_settings.file_format='JPEG'
for view,pos,aim,lens in [('display',(13,-48,1.8),(10.5,-46.39,1.17),22),('nave',(14,-56.7,1.65),(14,-45,6),20),
                          ('lamp',(14.48,-54,2.97),(14,-53,3.24),34),
                          ('sky',(14,-53,5.8),(14,-50,9.6),17)]:
    cam.location=pos
    cam.data.lens=lens
    cam.rotation_euler=(Vector(aim)-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(view+'.jpg'))
    if view=='nave': bpy.ops.wm.save_as_mainfile(filepath=str(out/'gallery.blend'))
    bpy.ops.render.render(write_still=True)
for part in parts.objects: part.location=(0,0,0)
bpy.context.view_layer.update()
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    export(stage,'gallery',parts,material_names_only=True,save_native=False)
    shutil.copyfile(stage/'game/assets/props/gallery.glb',root/'game/showcase/gallery.glb')
