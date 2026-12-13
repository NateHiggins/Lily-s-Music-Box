"""Vantry Arcade • seven dedicated arcade cabinets.
Blender 5.2 -b -P this_file -- external_review_directory
Front is Godot +Z. Physical lettering and the tile display are runtime parts.
"""
import json
import math
from pathlib import Path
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
parts = bpy.data.collections.new("Counter machines")
scene.collection.children.link(parts)
catalog = json.loads((root/'game/data/runtime_material_sets.json').read_text())['materials']
colors = dict(brass=(.83,.5,.15,1), porcelain=(1,.85,.58,1),
              wood_dark=(.22,.055,.02,1), bakelite_black=(.012,.011,.017,1))
stock = {}

def finish(key, bevel):
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=3,
                    affect='EDGES', clamp_overlap=True)
    assert all(e.is_manifold for e in bm.edges)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    stock.setdefault(family+key, []).append(obj)

def box(key, x, h, front, width, height, depth, edge=.004):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-front,h))
    bpy.context.object.dimensions = (width,depth,height)
    finish(key, min(edge,depth*.2,height*.2,width*.2))

def disk(key,x,h,front,r,d):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16 if r < .035 else 40,radius=r,depth=d,
        location=(x,-front,h),rotation=(math.pi/2,0,0))
    finish(key,0 if r < .035 else .002)

gold,opal,wood,ink = colors
# Split the seven instruments into material batches. Each local origin is
# the centre of the footprint, with the control rail facing the aisle.
enamel = 'Enamel_porcelain'
light = 'Glow_porcelain'
glass = 'Screen_bakelite_black'
tints = [(0.025,.51,.39,1),(.9,.33,.025,1),(.76,.095,.13,1),(.36,.11,.64,1)]
def beam(key, a, b, front, width, depth):
    dx,dy=b[0]-a[0],b[1]-a[1]
    bpy.ops.mesh.primitive_cube_add(size=1, location=((a[0]+b[0])/2,-front,(a[1]+b[1])/2))
    obj=bpy.context.object
    obj.scale=(width,depth,math.hypot(dx,dy))
    obj.rotation_euler.y=math.atan2(dx,dy)
    finish(key,min(.002,width*.2,depth*.2))

def plinth(key,w,h):
    box(ink,0,.06,0,w+.04,.12,.55,.014)
    box(gold,0,.1,0,w+.05,.017,.559)
    box(key,0,(h+.1)/2,0,w,h-.1,.49,.019)
    box(gold,0,h-.025,0,w+.02,.025,.506)
    for x in [-.22,.22]:
        disk(gold,x,.91,.252,.041,.031)
        disk(light,x,.91,.274,.029,.021)
    box(gold,0,.91,.253,.133,.067,.025)
    box(ink,0,.91,.267,.078,.008,.006,.001)

def title(y):
    box(gold,0,y,.25,.665,.116,.031,.012)
    box(opal,0,y,.269,.64,.095,.014)

def display(y,h):
    box(gold,0,y,.246,.772,h+.082,.048,.014)
    box(ink,0,y,.273,.749,h+.057,.029,.012)
    box(glass,0,y,.29,.72,h,.009,.001)

# Jade stair-step tower, square lamps and a pixel wyrm climbing the door.
family='Wyrm_'
plinth(ink,.714,1.05)
box(enamel,0,1.36,0,.82,.706,.509,.027)
display(1.295,.27)
title(1.573)
for j,w in enumerate([.89,.71,.53,.35,.17]):
    box(gold,0,1.71+j*.066,0,w,.022,.53)
    box(enamel,0,1.741+j*.066,0,w-.038,.056,.495)
    box(light,0,1.741+j*.066,.25,w-.09,.014,.008,.001)
for side in [-1,1]:
    box(enamel,side*.33,.48,0,.047,.69,.53)
    for j in range(5):
        box(light,side*.4,1.15+j*.092,.26,.024,.04,.019)
for i,(x,y) in enumerate([(0,0),(1,0),(2,0),(3,0),(4,0),(4,1),(4,2),(3,2),(2,2),(1,2),(0,2),(0,3),(0,4),(1,4),(2,4),(3,4)]):
    box(light if i in [0,15] else enamel,(x-2)*.093,.298+y*.093,.251,.086,.086,.02)
box(gold,.11,.69,.265,.024,.024,.013)

# Amber radiogram with an arched moulding, vinyl record and sunburst grille.
family='Radio_'
plinth(wood,.77,1.43)
for r,f,key in [(.39,0,wood),(.374,.251,gold),(.348,.265,light),(.309,.277,ink),
                (.274,.285,gold),(.257,.292,ink),(.105,.301,enamel),(.035,.31,gold)]:
    disk(key,0,1.404,f,r,.49 if f==0 else .014)
for s in [-1,1]:
    box(light,.357*s,.78,.248,.04,1.29,.029)
    box(gold,.319*s,.79,.248,.012,1.302,.024)
    for i in range(4):
        box(gold,s*.388,.79+i*.055,0,.018,.022,.398)
for j in range(11):
    a=(j-5)*.185
    beam(gold,(.123*math.sin(a),.22+.12*math.cos(a)),(.354*math.sin(a),.22+.567*math.cos(a)),.258,.017,.019)
disk(gold,0,.237,.26,.139,.023)
disk(enamel,0,.237,.274,.11,.017)
beam(opal,(.231,1.54),(.112,1.27),.319,.023,.021)
disk(gold,.231,1.54,.32,.041,.028)
title(1.065)

# Cherry portrait camera, pleated bellows, viewfinder, flash reflector,
# low print slot and a pair of sample frames.
family='Photo_'
plinth(wood,.652,1.04)
box(enamel,0,1.357,0,.813,.692,.49,.044)
box(ink,0,1.728,0,.536,.087,.375,.016)
box(opal,0,1.732,.193,.195,.047,.029)
for j in range(5):
    box(ink if j%2==0 else gold,0,1.42,.245+j*.015,.49-j*.034,.36-j*.019,.023,.009)
for k,(key,r) in enumerate([(gold,.149),(ink,.132),(gold,.119),(ink,.11),(enamel,.078),(ink,.059)]):
    disk(key,0,1.42,.321+k*.009,r,.018)
disk(opal,-.029,1.457,.378,.018,.007)
box(gold,.29,1.79,0,.03,.36,.048)
for key,r,f in [(gold,.145,.02),(opal,.13,.046),(light,.057,.073)]:
    disk(key,.29,1.959,f,r,.047)
title(1.127)
box(ink,0,.68,.25,.46,.113,.032)
box(opal,0,.653,.274,.27,.071,.013)
for x in [-.124,.124]:
    box(opal,x,.393,.251,.196,.256,.018)
    box(ink,x,.41,.264,.163,.177,.014)
    disk(enamel,x,.436,.275,.05,.011)
    box(enamel,x,.35,.275,.125,.052,.012)

# Violet organ case with a resonator, ivory keyboard and staggered pipes.
family='Hush_'
plinth(enamel,.803,1.74)
display(1.295,.42)
title(1.633)
for j in range(-6,7):
    h=.13+.043*(6-abs(j))
    box(gold,j*.062,1.73+h/2,0,.05,h,.246)
    box(light,j*.062,1.73+h*.58,.124,.019,h*.63,.009,.002)
    box(ink,j*.062,1.73+h,0,.057,.022,.262)
for s in [-1,1]:
    box(gold,s*.382,.466,.239,.025,.669,.031)
    for j in range(3):
        box(gold,s*.408,1.256,(-1+j)*.11,.027,.695-j*.061,.044)
for j in range(13):
    box(opal,(j-6)*.049,.717,.253,.045,.155,.028)
    if j%7 not in (2,6) and j<12:
        box(ink,(j-5.5)*.049,.749,.276,.025,.09,.021)
for r,f,key in [(.185,.246,gold),(.165,.261,ink),(.134,.272,gold),(.122,.28,ink),(.064,.288,light)]:
    disk(key,0,.387,f,r,.018)
for s in [-1,1]:
    for j in range(3):
        box(gold,s*(.217+j*.046),.387,.25,.021,.298-j*.063,.018)

# Penny machines. The cabinet glass keeps the same local centre as Wyrm.
tints.extend([(.41,.106,.043,1),(.78,.415,.103,1),(.056,.38,.28,1)])
for ident in ['Moth','Lift','Postman']:
    family=ident+'_'
    case=wood if ident!='Postman' else enamel
    plinth(case,.76,1.04)
    box(case,0,1.39,0,.824,.765,.48,.018)
    display(1.295,.51)
    title(1.661)
    for x in [-.404,.404]:
        box(gold,x,1.374,.238,.043,.82,.051)
        box(enamel,x,.501,.21,.042,.737,.091)
        for y in [1.036,1.587,1.752]:
            disk(light,x,y,.274,.022,.019)
    box(gold,0,.981,.303,.823,.04,.202)
    box(ink,0,.943,.314,.795,.045,.159)
    # Names keep the mechanical leaves separate from the case. Local pivots
    # are assigned at assembly, so the same plate can take three Moth reels.
    if ident=='Lift':
        for x in [-.091,-.037,-.01]:
            box(gold,x,1.273,.298,.003,.408,.004,.0005)
        for x in [-.064,-.01]:
            disk(ink,x,1.493,.301,.022,.009)
            disk(gold,x,1.493,.307,.017,.006)
        box(gold,-.037,1.51,.299,.056,.003,.005,.0004)
        # Three relief layers. Cut-paper rooftops, punched windows and a
        # high moon sit forward of the backing and below the indicator.
        disk(opal,.249,1.083,.299,.029,.003)
        for j in range(9):
            x=.043+j*.033
            h=[.044,.028,.052,.036,.022,.049,.034,.025,.061][j]
            box(enamel,x,1.056+h*.5,.303,.034,h,.003,.0004)
            beam(gold,(x-.016,1.056+h),(x,1.065+h),.306,.004,.004)
            beam(gold,(x+.016,1.056+h),(x,1.065+h),.306,.004,.004)
            for k in range(2):
                box(opal,x-.007+.014*k,1.045+h,.306,.006,.009,.002,.0002)
        for j in range(7):
            x=.061+j*.043
            h=[.014,.021,.033,.02,.019,.013,.032][j]
            box(ink,x,1.055+h*.5,.311,.044,h,.003,.0004)
            box(gold,x,1.055+h,.313,.044,.003,.003,.0004)
            box(ink,x+.011,1.06+h,.311,.008,.013,.003,.0004)
        family='Lift_Car_'
        box(enamel,-.064,1.168,.308,.047,.039,.007,.001)
        for x in [-.079,-.064,-.049]:
            box(opal,x,1.171,.314,.011,.021,.003,.0005)
        for y in [1.148,1.188]:
            box(gold,-.064,y,.313,.055,.006,.006,.001)
        for side in [-1,1]:
            beam(gold,(-.064,1.199),(-.064+side*.024,1.188),.308,.004,.004)
        family='Lift_Weight_'
        box(gold,-.01,1.423,.307,.013,.037,.009,.002)
        for y in [1.413,1.433]:
            box(ink,-.01,y,.311,.015,.004,.003,.0005)
    if ident=='Postman':
        # Uniformed postal automaton, pivoted cap, glass monocle and stamp.
        x=.252
        box(enamel,x,1.413,.31,.094,.043,.017,.009)
        for s in [-1,1]:
            beam(gold,(x+s*.021,1.433),(x,1.404),.324,.006,.005)
        family='Postman_Head_'
        disk(opal,x,1.459,.319,.036,.02)
        box(enamel,x,1.49,.331,.086,.021,.012)
        box(ink,x,1.48,.34,.083,.007,.012,.001)
        disk(gold,x,1.49,.34,.007,.005)
        for s in [-1,1]:
            disk(ink,x+s*.014,1.462,.332,.005,.004)
            beam(ink,(x,1.449),(x+s*.019,1.443),.334,.006,.005)
        disk(gold,x+.014,1.462,.337,.012,.005)
        disk(ink,x+.014,1.462,.341,.007,.005)
        family='Postman_Stamp_'
        beam(gold,(.218,1.42),(.164,1.436),.339,.013,.01)
        disk(ink,.218,1.42,.345,.011,.008)
        disk(gold,.218,1.42,.35,.006,.004)
        box(wood,.164,1.429,.34,.016,.03,.014)
        box(ink,.164,1.413,.34,.04,.01,.016,.002)
        disk(opal,.164,1.438,.348,.012,.006)
    family=ident+'_'
    if ident=='Moth':
        # Four faceted wings, brass veins and a pair of curled antennae.
        disk(wood,0,1.794,.082,.281,.27)
        for side in [-1,1]:
            for i in range(5):
                y=1.832+i*.041
                beam(gold,(0,1.82),(.076*side*(5-i),y),.245,.026,.037)
                disk(light,.077*side*(5-i),y,.269,.019,.014)
            beam(gold,(0,1.87),(.103*side,2.054),.232,.013,.02)
            disk(gold,.107*side,2.049,.237,.026,.029)
            for i in range(3):
                beam(gold,(0,.227+i*.131),(.295*side,.475+i*.131),.254,.027,.022)
        disk(light,0,1.84,.272,.048,.022)
        disk(gold,0,.788,.268,.127,.043)
        disk(ink,0,.788,.292,.097,.03)
        for angle in [-.88,0,.88]:
            disk(light,.145*math.sin(angle),.788+.145*math.cos(angle),.285,.016,.013)
        beam(opal,(0,.769),(0,.88),.314,.025,.021)
    elif ident=='Lift':
        disk(gold,0,1.776,.116,.319,.19)
        disk(ink,0,1.776,.218,.285,.024)
        for i in range(8):
            a=(i-3.5)*.38
            disk(light,.239*math.sin(a),1.776+.239*math.cos(a),.247,.021,.025)
        beam(gold,(0,1.78),(-.108,1.938),.262,.021,.022)
        disk(gold,0,1.781,.262,.045,.022)
        for i in [-1,1]:
            for j in range(3):
                beam(gold,(i*.273,.18+.16*j),(-i*.273,.38+.16*j),.258,.014,.018)
        disk(gold,0,.783,.278,.086,.064)
        beam(gold,(0,.78),(.131,.912),.324,.026,.061)
        disk(enamel,.131,.912,.344,.056,.076)
    else:
        box(ink,0,.508,.247,.672,.616,.031)
        for row in range(4):
            for col in range(3):
                x=(col-1)*.211
                y=.288+.145*row
                box(gold,x,y,.268,.199,.129,.024)
                box(enamel,x,y,.285,.174,.098,.018)
                disk(gold,x,y-.018,.306,.017,.029)
                box(opal,x,y+.024,.298,.106,.019,.012)
        for i in range(3):
            box(gold,0,1.77+.042*i,0,.89-.134*i,.042,.524)
        box(opal,0,1.947,.071,.395,.218,.186)
        for side in [-1,1]:
            beam(gold,(0,1.915),(.192*side,2.045),.174,.021,.018)
            for j in range(3):
                box(gold,side*(.274+j*.054),1.901,.08,.037,.193-.048*j,.257)

family=''
# A 1.52 m interval of the gallery cordon. Posts are separate so that
# adjacent sections share only the one finial at each join.
for h,r,d in [(.022,.124,.044),(.054,.087,.024),(.088,.044,.055),
              (.49,.019,.76),(.83,.039,.03),(.9,.028,.108)]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=r,depth=d,location=(0,0,h))
    finish('Post_brass',.0008)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=.058,location=(0,0,.979))
finish('Post_brass',0)
# A swept velvet-coloured braid, with the end hidden inside the post.
vertices,faces=[],[]
for i in range(33):
    u=i/32
    axis=Vector((1.52,0,1.76*u-.88)).normalized()
    for j in range(12):
        a=math.tau*j/12
        vertices.append(Vector((1.52*u,0,.892-.88*u*(1-u)))+
                        Vector((-axis.z*math.cos(a),math.sin(a),axis.x*math.cos(a)))*.021)
        if i:
            p=(i-1)*12+j
            q=(i-1)*12+(j+1)%12
            faces.append((p,q,q+12,p+12))
faces.extend([tuple(range(11,-1,-1)),tuple(range(384,396))])
mesh=bpy.data.meshes.new("Braid")
mesh.from_pydata(vertices,[],faces)
mesh.update()
cord=bpy.data.objects.new("Rope",mesh)
scene.collection.objects.link(cord)
stock['Cord_bakelite_black']=[cord]
for name, objects in stock.items():
    group,slot=name.split('_',1)
    key=slot.split('_',1)[-1] if slot.startswith(('Head_','Stamp_','Car_','Weight_')) else slot
    key=key.removeprefix('Glow_').removeprefix('Screen_').removeprefix('Enamel_')
    spec = dict(catalog_key=key,normal=.12,pigment=.8,roughness=.44,tint=[1.,1.,1.,1.])
    part = partition(parts,name,objects,spec,material(root,key,spec,catalog),Matrix.Identity(4),catalog)
    part.color = colors[key]
    if group in ['Post','Cord']:
        part.hide_render = True
    else:
        index=['Wyrm','Radio','Photo','Hush','Moth','Lift','Postman'].index(group)
        if slot.startswith(('Enamel','Glow')): part.color=tints[index]
        part.location.x=(index-3)*1.12
    for obj in objects:
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.object.camera_add(location=(1.3,-6,2.26))
cam = bpy.context.object
cam.rotation_euler = (Vector((0,0,.93))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 8.45
scene.camera = cam
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.color_type = 'OBJECT'
scene.display.shading.show_cavity = True
scene.render.resolution_x,scene.render.resolution_y = 1920,640
scene.render.filepath = str(out/'station.jpg')
scene.render.image_settings.file_format='JPEG'
bpy.ops.wm.save_as_mainfile(filepath=str(out/'station.blend'))
bpy.ops.render.render(write_still=True)
for part in parts.objects:
    part.hide_render = part.name not in ['Post_brass','Cord_bakelite_black']
cam.location = (1.75,-3,1.45)
cam.rotation_euler = (Vector((.76,0,.5))-cam.location).to_track_quat('-Z','Y').to_euler()
scene.render.filepath = str(out/'cord.jpg')
bpy.ops.render.render(write_still=True)
for part in parts.objects:
    part.hide_render = False
    part.location.x = 0
bpy.context.view_layer.update()
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    export(stage,'station',parts,material_names_only=True,save_native=False)
    shutil.copyfile(stage/'game/assets/props/station.glb',root/'game/showcase/station.glb')
