"""Vantry Arcade • interchangeable optical, music and flip-tile cabinets.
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
    stock.setdefault(key, []).append(obj)

def box(key, x, h, front, width, height, depth, edge=.004):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-front,h))
    bpy.context.object.dimensions = (width,depth,height)
    finish(key, edge)

def disk(key,x,h,front,r,d):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40,radius=r,depth=d,
        location=(x,-front,h),rotation=(math.pi/2,0,0))
    finish(key,.002)

gold,opal,wood,ink = colors
box(wood,0,.89,0,.78,1.76,.5,.034)
for h in [.06,.86,1.72]:
    box(ink,0,h,0,.84,.1,.56,.018)
    box(gold,0,h,0,.85,.023,.565)
box(wood,0,1.79,0,.61,.105,.45,.02)
box(gold,0,1.845,0,.5,.02,.42)
box(ink,0,1.315,.25,.72,.46,.06,.02)
box(gold,0,1.32,.282,.67,.285,.02,.009)
box(ink,0,1.32,.294,.646,.267,.014)
box(opal,0,1.603,.253,.64,.101,.024,.009)
for side in [-1,1]:
    for x in [.335,.366]:
        box(gold,side*x,.48,.25,.009,.64,.01)
    for i in range(3):
        box(gold,side*(.343+i*.016),1.344,.26,.009,.54-i*.1,.02)
    for i in range(5):
        box(gold,side*.39,.53+i*.063,0,.012,.024,.32-i*.034)
    disk(gold,side*.25,.994,.26,.048,.041)
    disk(opal,side*.25,.994,.286,.032,.022)
for i in range(-5,6):
    box(ink,i*.046,.47,.251,.025,.45-.012*i*i,.014,.006)
disk(gold,0,.47,.262,.12,.021)
disk(ink,0,.47,.28,.102,.027)
disk(gold,0,.47,.294,.071,.009)
disk(opal,0,.47,.3,.05,.012)
box(gold,0,.995,.252,.14,.065,.029)
box(ink,0,.996,.268,.074,.008,.006,.001)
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
    key=name.removeprefix('Cord_').removeprefix('Post_')
    spec = dict(catalog_key=key,normal=.12,pigment=.8,roughness=.44,tint=[1.,1.,1.,1.])
    part = partition(parts,name,objects,spec,material(root,key,spec,catalog),Matrix.Identity(4),catalog)
    part.color = colors[key]
    if name != key: part.hide_render = True
    for obj in objects:
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.object.camera_add(location=(2,-4,1.94))
cam = bpy.context.object
cam.rotation_euler = (Vector((0,0,.93))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 2.22
scene.camera = cam
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.color_type = 'OBJECT'
scene.display.shading.show_cavity = True
scene.render.resolution_x,scene.render.resolution_y = 540,720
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
with tempfile.TemporaryDirectory(dir=root) as folder:
    stage=Path(folder)
    (stage/'game/assets/props').mkdir(parents=True)
    export(stage,'station',parts,material_names_only=True,save_native=False)
    shutil.copyfile(stage/'game/assets/props/station.glb',root/'game/showcase/station.glb')

