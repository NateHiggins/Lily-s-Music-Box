"""Native review of the larder food: one overview and one close view per assembly."""
from pathlib import Path
import bpy,json,math,os
from mathutils import Vector
r=next(p for p in Path(__file__).resolve().parents if (p/'game/project.godot').is_file())
out=Path(os.environ.get('LARDER_FOOD_REVIEW',str(r/'tmp/v2-finish-review/larder-food-native')));out.mkdir(parents=True,exist_ok=True)
plan=json.loads((r/'art/data/larder_food/source_plan.json').read_text(encoding='utf-8'))
bpy.ops.wm.open_mainfile(filepath=str(r/'art/blender/larder_food.blend'));scene=bpy.context.scene
draws=[o for o in scene.objects if o.type=='MESH' and '__' in o.name]
scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=int(os.environ.get('LARDER_FOOD_SAMPLES','64'));scene.render.resolution_percentage=100
scene.view_settings.view_transform='Standard';scene.view_settings.look='None'
scene.world=bpy.data.worlds.new('Kitchen review');scene.world.use_nodes=True;bg=scene.world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.42,.40,.37,1);bg.inputs[1].default_value=.45
bpy.ops.object.light_add(type='AREA',location=(.9,-.7,1.3));key=bpy.context.object;key.data.energy=95;key.data.size=.8;key.data.color=(1,.9,.76)
bpy.ops.object.light_add(type='AREA',location=(-1.1,.5,.8));fill=bpy.context.object;fill.data.energy=28;fill.data.size=1.2;fill.data.color=(.8,.86,1)
for light in (key,fill):light.rotation_euler=(Vector((0,0,.05))-light.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.mesh.primitive_plane_add(size=6,location=(0,0,-.00005));table=bpy.context.object
mat=bpy.data.materials.new('Review oilcloth');mat.use_nodes=True;bsdf=mat.node_tree.nodes['Principled BSDF'];bsdf.inputs['Base Color'].default_value=(.22,.25,.24,1);bsdf.inputs['Roughness'].default_value=.6;table.data.materials.append(mat)
ids=[v['id'] for v in plan['variants']]
home={o:o.location.copy() for o in draws}
def members(identity):return [o for o in draws if o.name.startswith(identity+'__')]
def frame(objs):
 pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices];lo=Vector(tuple(min(p[i] for p in pts) for i in range(3)));hi=Vector(tuple(max(p[i] for p in pts) for i in range(3)));return lo,hi
def shoot(name,objs,direction,res,lens=60,pad=1.0):
 for o in draws:o.hide_render=o not in objs
 bpy.context.view_layer.update()
 lo,hi=frame(objs);center=(lo+hi)*.5;span=max(hi-lo)
 bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.lens=lens;scene.camera=cam
 cam.location=center+direction.normalized()*span*pad*(lens/22);cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.resolution_x,scene.render.resolution_y=res;scene.render.filepath=str(out/name);bpy.ops.render.render(write_still=True)
 bpy.data.objects.remove(cam,do_unlink=True)
# Overview: ingredients behind, dishes in front.
rows=[[i for i in ids if i.startswith('Larder')],[i for i in ids if i.startswith('Dish')]]
for y,row in zip([.17,-.12],rows):
 x=-(len(row)-1)*.13
 for identity in row:
  lo,hi=frame(members(identity));shift=Vector((x-(lo.x+hi.x)*.5,y-(lo.y+hi.y)*.5,0))
  for o in members(identity):o.location+=shift
  x+=.26 if identity.startswith('Dish') else .22
  if identity.startswith('Larder'):x-=0
shoot('overview.png',draws,Vector((0,-1.1,1.0)),(1800,1000),50,.68)
for o,at in home.items():o.location=at
bpy.context.view_layer.update()
views=[]
for identity in ids:
 shoot(identity+'.png',members(identity),Vector((.55,-1,.75)),(900,700),70,1.15);views.append(identity+'.png')
(out/'views.json').write_text(json.dumps({'evidence_class':'INERT','views':['overview.png']+views,'scope':'Native Cycles review of form and tinted catalogue materials only; no runtime, import or owner acceptance.'},indent=2)+'\n',encoding='utf-8',newline='\n')
print('LARDER FOOD REVIEW',len(views)+1,'views ->',out)
