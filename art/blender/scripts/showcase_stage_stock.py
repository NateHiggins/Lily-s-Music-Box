"""Shared close-up fabrication helpers for the Harukiya stage builders."""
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

def finish(family):
    for name,objects in bins.items():
        k=name.split('_')[-1]
        partition(finished,name,objects,finishes[k],mats[k],Matrix.Identity(4),catalog)
    source.hide_render=True
    source.hide_viewport=True
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(family+'.blend')))
    with tempfile.TemporaryDirectory(dir=root) as folder:
        stage=Path(folder)
        (stage/'game/assets/props').mkdir(parents=True)
        result=export(stage,family,finished,save_native=False)
        shutil.copyfile(stage/('game/assets/props/'+family+'.glb'),root/('game/showcase/'+family+'.glb'))
        result['asset']=('game/showcase/'+family+'.glb')
        (out/'derivatives.json').write_text(json.dumps(result,default=str))
    print(family,len(bins),sum(len(o.data.polygons) for o in finished.objects))
