"""Vantry Arcade • four dedicated arcade cabinets.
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
    finish(key, edge)

def disk(key,x,h,front,r,d):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40,radius=r,depth=d,
        location=(x,-front,h),rotation=(math.pi/2,0,0))
    finish(key,.002)

gold,opal,wood,ink = colors
# Split the four instruments into material batches. Each local origin is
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
    finish(key,.002)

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
    key=slot.removeprefix('Glow_').removeprefix('Screen_').removeprefix('Enamel_')
    spec = dict(catalog_key=key,normal=.12,pigment=.8,roughness=.44,tint=[1.,1.,1.,1.])
    part = partition(parts,name,objects,spec,material(root,key,spec,catalog),Matrix.Identity(4),catalog)
    part.color = colors[key]
    if group in ['Post','Cord']:
        part.hide_render = True
    else:
        index=['Wyrm','Radio','Photo','Hush'].index(group)
        if slot.startswith(('Enamel','Glow')): part.color=tints[index]
        part.location.x=(index-1.5)*1.12
    for obj in objects:
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.object.camera_add(location=(1.3,-6,2.26))
cam = bpy.context.object
cam.rotation_euler = (Vector((0,0,.93))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 4.95
scene.camera = cam
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.color_type = 'OBJECT'
scene.display.shading.show_cavity = True
scene.render.resolution_x,scene.render.resolution_y = 1250,640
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
