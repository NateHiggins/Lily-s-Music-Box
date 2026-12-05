"""Flat 4B larder food: seven 1929 ingredients and five finished dishes.

Native source for order wcbffe55bcc07 (ruling p4b_cooking). Materials bind
existing catalogue keys with tints (no new key, no lettering); geometry is in
larder_food_geometry.py. Writes the editable blend, a GLB of one draw per
assembly and material key, the runtime record and the construction report.
"""
from pathlib import Path
import collections,hashlib,json,math,os,sys
import bpy,bmesh,numpy as np
from mathutils import Vector
ROOT=next(p for p in Path(__file__).resolve().parents if (p/'game/project.godot').is_file())
sys.path.insert(0,str(ROOT/'art/blender/scripts'))
from fabrication_normals import stock_corner_normals
from fabrication_chart_batch import triangle_charts, revolved_charts
from fabrication_recipe_migration import calibrate_sets
OUT=Path(os.environ.get('LARDER_FOOD_OUT',str(ROOT)))
plan_path=ROOT/'art/data/larder_food/source_plan.json';plan=json.loads(plan_path.read_text(encoding='utf-8'))
catalog_path=ROOT/'game/data/runtime_material_sets.json';catalog=json.loads(catalog_path.read_text(encoding='utf-8'))['materials']
sets={};material_definitions=[]
for key in plan['runtime_keys']:
 spec=catalog[plan['catalog_variants'][key]]
 sets[key]={'files':spec['files'],'meters_per_tile':spec['meters_per_tile'],'metallic':spec['metallic'],'normal_scale':.35,'roughness':spec['roughness_multiplier'],'alpha':spec.get('alpha',False),'source_color':[1,1,1,1]}
 definition=ROOT/f'art/textures/{spec["catalog_mapping"]}/material.json'
 if not definition.is_file():definition=definition.with_name('asset.json')
 assert definition.is_file(),definition
 material_definitions.append(definition);sets[key].update(plan['finish_parameters'].get(key,{}))
calibrate_sets(ROOT,sets,plan,catalog)

def digest(path):
 data=path.read_bytes();return hashlib.sha256(data if path.suffix in ['.blend','.glb','.png','.bin'] else data.replace(b'\r\n',b'\n')).hexdigest()

bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
closed=bpy.data.collections.new('ClosedConstruction');bpy.context.scene.collection.children.link(closed);closed.hide_render=True
materials={};pieces=collections.defaultdict(list);stock_checks=[]
for key in plan['runtime_keys']:
 mat=bpy.data.materials.new(key);mat.use_nodes=True;materials[key]=mat
 node=mat.node_tree.nodes['Principled BSDF'];spec=sets[key];node.inputs['Metallic'].default_value=spec.get('metallic',0)
 coord=mat.node_tree.nodes.new('ShaderNodeTexCoord');scale=mat.node_tree.nodes.new('ShaderNodeVectorMath');scale.operation='SCALE';scale.inputs['Scale'].default_value=1/spec['meters_per_tile'];mat.node_tree.links.new(coord.outputs['UV'],scale.inputs[0])
 for index,target in [(0,'Base Color'),(1,'Roughness'),(2,'Normal')]:
  image=bpy.data.images.load(str(ROOT/'game/assets/building/textures'/spec['files'][index]),check_existing=True);image.filepath=bpy.path.relpath(image.filepath,start=str(OUT/'art/blender'))
  if index:image.colorspace_settings.name='Non-Color'
  tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image;mat.node_tree.links.new(scale.outputs['Vector'],tex.inputs['Vector'])
  if index==2:
   normal=mat.node_tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=spec['normal_scale'];mat.node_tree.links.new(tex.outputs['Color'],normal.inputs['Color']);mat.node_tree.links.new(normal.outputs[0],node.inputs[target])
  elif index==1:
   multiply=mat.node_tree.nodes.new('ShaderNodeMath');multiply.operation='MULTIPLY';multiply.inputs[1].default_value=spec['roughness'];multiply.use_clamp=True;mat.node_tree.links.new(tex.outputs['Color'],multiply.inputs[0]);mat.node_tree.links.new(multiply.outputs[0],node.inputs[target])
  elif key in plan['material_tints']:
   multiply=mat.node_tree.nodes.new('ShaderNodeMixRGB');multiply.blend_type='MULTIPLY';multiply.inputs[0].default_value=1.;multiply.inputs[2].default_value=plan['material_tints'][key];mat.node_tree.links.new(tex.outputs['Color'],multiply.inputs[1]);mat.node_tree.links.new(multiply.outputs[0],node.inputs[target])
  else:mat.node_tree.links.new(tex.outputs['Color'],node.inputs[target])

def solid(name,verts,faces,identity,key):
 verts=[Vector((v[0],v[1],round(v[2],6))) for v in verts];origin=Vector(tuple(round(sum(v[i] for v in verts)/len(verts),4) for i in range(3)));origin.z=0.
 mesh=bpy.data.meshes.new(name);mesh.from_pydata([v-origin for v in verts],[],faces);mesh.update()
 bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
 volume=bm.calc_volume(signed=True);assert all(e.is_manifold for e in bm.edges) and volume>1e-12,name
 bm.to_mesh(mesh);bm.free();mesh.materials.append(materials[key])
 obj=bpy.data.objects.new(name,mesh);closed.objects.link(obj);obj.location=origin;obj.hide_render=True
 pieces[identity].append((obj,key));stock_checks.append({'name':name,'assembly':identity,'key':key,'volume_m3':volume});return obj
def bevel(obj,width):
 if width<=0:return obj
 bpy.context.view_layer.objects.active=obj;mod=obj.modifiers.new('Worked edge','BEVEL');mod.width=width;mod.segments=3;mod.limit_method='ANGLE';bpy.ops.object.modifier_apply(modifier=mod.name);return obj
def box(name,low,high,identity,key,width=.003):
 verts=[(x,y,z) for z in [low[2],high[2]] for y in [low[1],high[1]] for x in [low[0],high[0]]]
 obj=solid(name,verts,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],identity,key)
 return bevel(obj,min(width,min(high[i]-low[i] for i in range(3))*.4))
def prism(name,outline,z0,z1,identity,key,width=0):
 n=len(outline);obj=solid(name,[(x,y,z) for z in [z0,z1] for x,y in outline],[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],identity,key)
 return bevel(obj,width)
def extrude(name,outline,x0,x1,identity,key,width=0):
 # A (u across, v up) section swept along X.
 n=len(outline);obj=solid(name,[(x,u,v) for x in [x0,x1] for u,v in outline],[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],identity,key)
 return bevel(obj,width)
def vessel(name,cx,cy,z,profile,identity,key):
 n=64;verts=[];rings=[];closed_profile=profile[0]==profile[-1]
 if closed_profile:profile=profile[:-1]
 for radius,height in profile:
  if radius==0:rings.append([len(verts)]);verts.append((cx,cy,z+height))
  else:rings.append(list(range(len(verts),len(verts)+n)));verts.extend((cx+radius*math.cos(i*math.tau/n),cy+radius*math.sin(i*math.tau/n),z+height) for i in range(n))
 faces=[]
 for a,b in zip(rings,rings[1:]+(rings[:1] if closed_profile else [])):
  for i in range(n):
   if len(a)==len(b)==1:continue
   elif len(a)==1:faces.append((a[0],b[i],b[(i+1)%n]))
   elif len(b)==1:faces.append((a[i],b[0],a[(i+1)%n]))
   else:faces.append((a[i],b[i],b[(i+1)%n],a[(i+1)%n]))
 obj=solid(name,verts,faces,identity,key);obj['uv_axis']=(0,0,1);obj['uv_center']=(cx,cy,z);return obj
def curved_wire(name,path,radius,identity,key):
 points=[Vector(p) for p in path];verts=[];n=12
 plane_normal=Vector(np.linalg.svd(np.asarray(points)-np.asarray(points).mean(0))[2][-1])
 for i,p in enumerate(points):
  tangent=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized();u=tangent.cross(plane_normal).normalized();v=tangent.cross(u)
  verts.extend(p+radius*(u*math.cos(j*math.tau/n)+v*math.sin(j*math.tau/n)) for j in range(n))
 faces=[tuple(reversed(range(n)))]+[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(points)-1) for j in range(n)]+[tuple(range((len(points)-1)*n,len(points)*n))]
 return solid(name,verts,faces,identity,key)

exec(compile((ROOT/'art/blender/scripts/larder_food_geometry.py').read_text(encoding='utf-8'),str(ROOT/'art/blender/scripts/larder_food_geometry.py'),'exec'))

ids=[v['id'] for v in plan['variants']];assert set(pieces)==set(ids),(set(pieces)^set(ids))
assert len({r['name'] for r in stock_checks})==len(stock_checks)
for record in stock_checks:
 obj=bpy.data.objects[record['name']];bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=1e-8);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(obj.data)
 assert all(e.is_manifold for e in bm.edges),record['name'];record['volume_m3']=bm.calc_volume(signed=True);assert record['volume_m3']>1e-12,record['name'];bm.free()

draws=[];inventory=[];fallbacks=0;total_triangles=0;bounds={}
for identity in ids:
 origin=np.zeros(3);keys=sorted({key for _,key in pieces[identity]});low=np.full(3,1e9);high=np.full(3,-1e9)
 for key in keys:
  vertices=[];faces=[];uv_axes=[];uv_centers=[]
  for obj,material_key in pieces[identity]:
   if material_key!=key:continue
   offset=len(vertices);vertices.extend(tuple(np.asarray(obj.location,dtype=np.float64)+np.asarray(v.co,dtype=np.float64)) for v in obj.data.vertices)
   uv_axes.extend([obj.get('uv_axis',(0,0,0))]*len(obj.data.vertices));uv_centers.extend([obj.get('uv_center',(0,0,0))]*len(obj.data.vertices))
   faces.extend(tuple(offset+i for i in face.vertices) for face in obj.data.polygons)
  arr=np.asarray(vertices);low=np.minimum(low,arr.min(0));high=np.maximum(high,arr.max(0))
  name=identity+'__Body_ON_'+key;mesh=bpy.data.meshes.new(name);mesh.from_pydata(vertices,[],faces);mesh.update();mesh.materials.append(materials[key])
  bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.triangulate(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free()
  uv=mesh.uv_layers.new(name='Metres');uv.active_render=True;guides=mesh.attributes.new(name='_tangent_guide',type='FLOAT_VECTOR',domain='CORNER')
  coordinates=np.empty(len(mesh.vertices)*3);mesh.vertices.foreach_get('co',coordinates);coordinates=coordinates.reshape((-1,3))
  indices=np.empty(len(mesh.loops),dtype=np.int32);mesh.loops.foreach_get('vertex_index',indices);indices=indices.reshape((-1,3));points=coordinates[indices]
  rotations=np.repeat(np.eye(3)[None],len(indices),axis=0);long_grain=np.zeros(len(indices),dtype=bool)
  ns,us,values,local=triangle_charts(points,origin,sets[key]['meters_per_tile'],rotations,long_grain);fallbacks+=local
  revolved_charts(points,ns,us,values,np.asarray(uv_axes)[indices[:,0]],np.asarray(uv_centers)[indices[:,0]]-origin,sets[key]['meters_per_tile'])
  uv.data.foreach_set('uv',values.astype(np.float32).ravel())
  guide=np.repeat(us[:,[0,2,1]],3,axis=0);guide[:,2]*=-1;guides.data.foreach_set('vector',guide.astype(np.float32).ravel())
  mesh.normals_split_custom_set(stock_corner_normals(mesh));obj=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(obj);draws.append(obj)
  mesh.calc_loop_triangles();total_triangles+=len(mesh.loop_triangles);inventory.append({'name':name,'assembly':identity,'key':key,'triangles':len(mesh.loop_triangles)})
 assert abs(low[2])<1e-4,(identity,'must rest on z=0',low[2])
 bounds[identity]={'size_m':[round(float(high[i]-low[i]),4) for i in range(3)],'low_m':[round(float(x),4) for x in low]}
(OUT/'art/blender').mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'art/blender/larder_food.blend'))
bpy.ops.object.select_all(action='DESELECT')
for obj in draws:obj.select_set(True)
class ExportUVHandedness:
 corrected=0
 def gather_mesh_hook(self,mesh,blender_data,blender_object,vertex_groups,modifiers,materials,export_settings):
  for primitive in mesh.primitives:
   def vectors(key):
    accessor=primitive.attributes[key];assert accessor.component_type==5126 and accessor.type=='VEC3'
    array=np.frombuffer(accessor.buffer_view.data,dtype='<f4').reshape((-1,3)).astype(np.float64);assert len(array)==primitive.attributes['POSITION'].count;return array
   n=vectors('NORMAL');n/=np.linalg.norm(n,axis=1)[:,None];guide=vectors('_TANGENT_GUIDE')
   tangent=guide-n*np.sum(guide*n,axis=1)[:,None];tangent/=np.linalg.norm(tangent,axis=1)[:,None]
   assert np.isfinite(tangent).all() and np.max(np.abs(np.sum(n*tangent,axis=1)))<1e-7
   tangent=np.column_stack((tangent,-np.ones(len(n)))).astype(np.float32)
   from io_scene_gltf2.io.exp.binary_data import BinaryData
   from io_scene_gltf2.io.com.constants import BufferViewTarget
   primitive.attributes['TANGENT'].buffer_view=BinaryData(tangent.tobytes(),BufferViewTarget.ARRAY_BUFFER)
   type(self).corrected+=1
   for key in list(primitive.attributes):
    if key.upper()=='_TANGENT_GUIDE':del primitive.attributes[key]
import io_scene_gltf2
io_scene_gltf2.glTF2ExportUserExtension=ExportUVHandedness
asset=OUT/'game/assets/props/larder_food.glb';asset.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(asset),export_format='GLB',use_selection=True,export_yup=True,export_tangents=True,export_attributes=True,export_materials='NONE')
assert ExportUVHandedness.corrected==len(draws)
records=[]
for variant in plan['variants']:
 parts=[{'name':p['name'],'key':p['key'],'catalog_key':plan['catalog_variants'][p['key']],'tile':sets[p['key']]['meters_per_tile'],**({'tint':plan['material_tints'][p['key']]} if p['key'] in plan['material_tints'] else {}),'finish':plan['finish_parameters'][p['key']]} for p in inventory if p['assembly']==variant['id']]
 records.append({'id':variant['id'],'position':[0,0,0],'yaw':0,'parts':parts})
runtime={'schema_version':1,'asset':'res://assets/props/larder_food.glb','floor_y':0,'assemblies':records,'instances':[],'tint_space':plan['tint_space']}
(OUT/'game/data/orison_v2').mkdir(parents=True,exist_ok=True)
(OUT/'game/data/orison_v2/larder_food.json').write_text(json.dumps(runtime,indent=2)+'\n',newline='\n')
bindings=[plan_path,Path(__file__),ROOT/'art/blender/scripts/larder_food_geometry.py',ROOT/'art/blender/scripts/fabrication_normals.py',ROOT/'art/blender/scripts/fabrication_chart_batch.py',ROOT/'art/blender/scripts/fabrication_uvs.py',ROOT/'art/blender/scripts/fabrication_recipe_migration.py',catalog_path,*material_definitions]
for key in plan['runtime_keys']:bindings.extend(ROOT/'game/assets/building/textures'/f for f in sets[key]['files'])
report={'evidence_class':'INERT','classification':plan['classification'],'closed_stocks':stock_checks,'parts':inventory,'triangles':total_triangles,'precision_chart_fallbacks':fallbacks,'runtime':runtime,'assemblies':[{**variant,**bounds[variant['id']]} for variant in plan['variants']],'asset_sha256':digest(asset),'source_bindings':{p.relative_to(ROOT).as_posix():digest(p) for p in dict.fromkeys(bindings)},'open_work':plan['open_work']}
(OUT/'art/blender/larder_food_construction.json').write_text(json.dumps(report,indent=2)+'\n',newline='\n')
print('LARDER FOOD',len(ids),'assemblies;',len(stock_checks),'closed stocks;',len(draws),'draws;',total_triangles,'triangles;',fallbacks,'chart fallbacks')
