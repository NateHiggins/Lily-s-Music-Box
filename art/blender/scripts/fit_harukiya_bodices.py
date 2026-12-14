"""Fit the stage bodices to the individual animated forms in Blender 5.2.

blender -b -t 4 -P art/blender/scripts/fit_harukiya_bodices.py -- OUTPUT [SOURCE]
SOURCE is the unaltered characters directory from the wardrobe builder.
Default to the original patterns in Git so rebuilding never compounds a fit.
Only export the bodice streams. Skirts, embroidery, corsage, textures, inverse
binds and actor-specific joints retain the original wardrobe export.
"""
from collections import Counter, defaultdict
import json
from pathlib import Path
import subprocess
import sys

import bpy
import numpy as np
from mathutils import Vector, geometry
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "art/tools"))
from build_seated_drape import read_accessor, smooth

SOURCE = Path("game/assets/characters")
ORIGINAL = "a5f006b73"
ARGS = sys.argv[sys.argv.index("--")+1:]


def read_pattern(path):
    if len(ARGS)>1:
        return (Path(ARGS[1])/path).read_bytes()
    return subprocess.check_output(["git","show",ORIGINAL+":"+(SOURCE/path).as_posix()],cwd=ROOT)


def joints(doc):
    return [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]


def weights(doc, blob, attrs, bones):
    order = np.array([bones.index(name) for name in joints(doc)])
    indices = order[read_accessor(doc,blob,attrs["JOINTS_0"])]
    result = np.zeros((len(indices),len(bones)))
    np.add.at(result,(np.arange(len(result))[:,None],indices),read_accessor(doc,blob,attrs["WEIGHTS_0"]))
    return result


def form(path,bones):
    doc = json.loads(path.read_bytes())
    blob = path.with_suffix(".bin").read_bytes()
    points, triangles, skin = [], [], []
    for node in doc["nodes"]:
        if node.get("name") not in ("Skin_head","Skin_chest","Skin_trunk","Skin_arms"):
            continue
        for part in doc["meshes"][node["mesh"]]["primitives"]:
            attrs = part["attributes"]
            triangles.extend(read_accessor(doc,blob,part["indices"]).reshape(-1,3)+len(points))
            points.extend(read_accessor(doc,blob,attrs["POSITION"]))
            skin.extend(weights(doc,blob,attrs,bones))
    tree = BVHTree.FromPolygons(points,triangles,all_triangles=True)
    return tree, np.array(points), np.array(triangles), np.array(skin)


def tailor(cid, xyz, faces, uv, skin, model):
    tree, body, tris, motion = model
    # Refine the upper bodice only. Share midpoints along the transition
    # course, keeping the concealed waist and its original darts untouched.
    edge_map = {}
    refined = []
    level = xyz[:,1].max()-.207
    for tri in faces:
        use = xyz[tri,1]>level
        if not use.any():
            refined.append(tri)
            continue
        a,b,c = np.roll(tri,-int(use.argmax()))
        def middle(i,j):
            key = tuple(sorted((i,j)))
            return edge_map.setdefault(key,len(xyz)+len(edge_map))
        ab,ca = middle(a,b),middle(c,a)
        refined.append((a,ab,ca))
        if use.sum()==1:
            refined.extend([(ab,b,c),(ab,c,ca)])
        else:
            bc = middle(b,c)
            refined.extend([(ab,b,bc),(ca,bc,c),(ab,bc,ca)])
    edges = np.array(list(edge_map))
    faces = np.array(refined)
    xyz,uv,skin = [np.vstack([v,v[edges].mean(axis=1)]) for v in (xyz,uv,skin)]
    # Identify true cloth borders across UV islands. Polish the original
    # stepped cut into one continuous line and ease the next courses with it.
    points, inverse = np.unique(xyz,axis=0,return_inverse=True)
    inverse = inverse.ravel()
    links = defaultdict(set)
    rim = defaultdict(set)
    counts = Counter(tuple(sorted((i,j))) for tri in inverse[faces] for i,j in zip(tri,np.roll(tri,1)))
    for (i,j),n in counts.items():
        links[i].add(j)
        links[j].add(i)
        if n==1:
            rim[i].add(j)
            rim[j].add(i)
    drop = points[:,1].max()-points[:,1]
    ease = 1-smooth(.095,.18,drop)
    # Narrow Adela's projecting caps, retain Stacy's V and Lily's single strap.
    x = points[:,0].copy()
    width = {"adela_voss":.034,"stacy":.022,"lily":.017}[cid]
    points[:,0] -= np.sign(x)*width*smooth(.074,.155,np.abs(x))*ease
    points[:,0] += np.sign(x)*.011*(1-smooth(.052,.105,np.abs(x)))*smooth(.008,.05,np.abs(x))*ease
    points[:,1] -= .013*(1-smooth(.045,.11,drop))*(1-smooth(.065,.13,np.abs(x)))
    active = np.where(drop<.18)[0]
    for step in range(14):
        q = points.copy()
        for i in active:
            ring = sorted(rim.get(i,links[i]))
            q[i] += (points[ring].mean(axis=0)-points[i])*ease[i]*(.55 if i in rim else .23)
        points = q
    # Keep both edges of the piano straps nearly parallel across the shoulder.
    # Feather the recut into the pattern instead of pulling the armhole alone.
    if cid == "adela_voss":
        delta = np.zeros(len(points))
        for i in rim:
            x,y,z = points[i]
            side = abs(x)
            if drop[i]>.125:
                continue
            outside = side>.087
            target = (.105 if outside else .067) - .009*smooth(.005,.09,z)
            delta[i] = (target-side)*np.sign(x)*(1-smooth(.048,.115,drop[i]))
        for step in range(55):
            q = delta.copy()
            for i in active:
                if i not in rim:
                    q[i] = delta[sorted(links[i])].mean()
            delta = q
        points[:,0] += delta
    # The shell follows the underlying shoulder, including its exact blend
    # across clavicle and upper arm. Keep the original ease at the embroidery.
    mapped = np.zeros((len(points),skin.shape[1]))
    for i in active:
        near,normal,index,dist = tree.find_nearest(Vector(points[i]))
        v = tris[index]
        bary = geometry.barycentric_transform(near,*map(Vector,body[v]),
                      Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1)))
        mapped[i] = np.maximum(0,np.array(bary)@motion[v])
        # Narrow rolled edge tapers in at the binding.
        gap = .0032 if i in rim else .0042
        points[i] += ease[i]*(np.array(near+normal*gap)-points[i])
    # Smooth triangle-normal changes along the cut without flattening the form.
    for step in range(7):
        q = points.copy()
        for i in active:
            ring = sorted(rim.get(i,links[i]))
            q[i] += (.44 if i in rim else .21)*ease[i]*(points[ring].mean(axis=0)-points[i])
        points = q
    skin += ease[inverse,None]*(mapped[inverse]-skin)
    indices = np.argsort(-skin,axis=1)[:,:4]
    values = np.take_along_axis(skin,indices,axis=1)
    values /= values.sum(axis=1,keepdims=True)
    xyz = points[inverse]
    normals = np.zeros_like(points)
    f = xyz[faces]
    flat = np.cross(f[:,1]-f[:,0],f[:,2]-f[:,0])
    for col in inverse[faces].T:
        np.add.at(normals,col,flat)
    normals /= np.linalg.norm(normals,axis=1,keepdims=True)
    # Smooth the silk highlight across the dart transitions, including UV seams.
    for _ in range(3):
        q = normals.copy()
        for i in np.where(drop<.275)[0]:
            q[i] += .46*(normals[sorted(links[i])].mean(axis=0)-normals[i])
        normals = q / np.linalg.norm(q,axis=1,keepdims=True)
    normals = normals[inverse]
    mesh = bpy.data.meshes.new(cid+"_silk")
    mesh.from_pydata(xyz.tolist(),[],faces.tolist())
    mesh.update()
    mesh.polygons.foreach_set("use_smooth",np.ones(len(faces),dtype=bool))
    mesh.normals_split_custom_set_from_vertices(normals.tolist())
    layer = mesh.uv_layers.new()
    layer.data.foreach_set("uv",uv[faces.ravel()].astype(np.float32).ravel())
    mesh.calc_tangents()
    tangents = np.zeros((len(xyz),4))
    for loop in mesh.loops:
        tangents[loop.vertex_index] = [*loop.tangent,loop.bitangent_sign]
    return dict(POSITION=xyz,NORMAL=normals,TANGENT=tangents,TEXCOORD_0=uv,
                JOINTS_0=indices,WEIGHTS_0=values,indices=faces.reshape(-1,1))


def build(folder):
    cid = folder.name
    name = folder/(cid+"__p_top.gltf")
    doc = json.loads(read_pattern(name))
    blob = read_pattern(name.with_suffix(".bin"))
    top = next(m for m in doc["meshes"] if m["name"]=="DressTop")["primitives"][0]
    attrs = top["attributes"]
    cloth = tailor(cid,read_accessor(doc,blob,attrs["POSITION"]),
                   read_accessor(doc,blob,top["indices"]).reshape(-1,3),
                   read_accessor(doc,blob,attrs["TEXCOORD_0"]),
                   weights(doc,blob,attrs,joints(doc)),form(ROOT/SOURCE/folder/(cid+".gltf"),joints(doc)))
    # Keep the original tangent basis and joint order below the recut.
    base = read_accessor(doc,blob,attrs["POSITION"])
    keep = np.where(base[:,1] < base[:,1].max()-.245)[0]
    for key in ["TANGENT","NORMAL","JOINTS_0","WEIGHTS_0"]:
        cloth[key][keep] = read_accessor(doc,blob,attrs[key])[keep]
    assert np.all(np.linalg.norm(cloth["TANGENT"][:,:3],axis=1)>.99)
    assert np.allclose(cloth["WEIGHTS_0"].sum(axis=1),1.,atol=1e-5)
    streams = {}
    for key,idx in dict(attrs,indices=top["indices"]).items():
        acc = doc["accessors"][idx]
        data = cloth[key].astype({5126:"<f4",5121:"u1",5125:"<u4"}[acc["componentType"]])
        assert np.isfinite(data).all() and not acc.get("byteOffset")
        acc["count"] = len(data)
        if "min" in acc:
            acc.update(min=data.min(axis=0).tolist(),max=data.max(axis=0).tolist())
        streams[acc["bufferView"]] = data.tobytes()
    out = bytearray()
    for idx,view in enumerate(doc["bufferViews"]):
        start = view.get("byteOffset",0)
        chunk = streams.get(idx,blob[start:start+view["byteLength"]])
        out.extend(bytes(-len(out)%4))
        view.update(byteOffset=len(out),byteLength=len(chunk))
        out.extend(chunk)
    doc["buffers"][0]["byteLength"] = len(out)
    path = Path(ARGS[0])/name
    path.parent.mkdir(exist_ok=True,parents=True)
    path.with_suffix(".bin").write_bytes(out)
    path.write_bytes(json.dumps(doc,indent="\t",ensure_ascii=False).encode("utf8"))
    print("TAILORED",cid,len(cloth["POSITION"]),len(out))


for performer in ["cast/adela_voss","stacy","lily"]:
    build(Path(performer))
