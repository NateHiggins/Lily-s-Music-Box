"""Remove the isolated soil skin over the original central carriageway.

Run Blender in background with this script and -- <empty output directory>.
The complete site generator has its separate current-survey validation. This local
recipe reads the immutable, shipped editable base from Git without a checkout.
"""

from pathlib import Path
import hashlib
import itertools
import json
import os
import subprocess
import sys
from collections import Counter

from mathutils import Vector
import bmesh
import bpy
import numpy as np

root = next(p for p in Path(__file__).resolve().parents if (p / "game/project.godot").is_file())
sys.path.insert(0, str(root / "art/blender/scripts"))
from fabrication_native_batch import export
from city_ground_apron_geometry import exported_bounds


def load(path):
    return json.loads(path.read_bytes())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def base_blob(relative):
    return subprocess.check_output(
        ["git", "-C", str(root), "cat-file", "blob", BASE + ":" + relative]
    )


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8", newline="\n")


BASE = "e81bce2de1694d50f4cb707abb7197b739e4ac81"
GROUND = "art/blender/orison_ground_construction.json"
APRON = "art/blender/city_ground_apron_construction.json"
ASSET = "game/assets/props/orison_ground.glb"
output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
if output.exists():
    raise ValueError("Use a fresh output directory for verification")
output.mkdir(parents=True)
base = output / "base.blend"
base.write_bytes(base_blob("art/blender/orison_ground.blend"))
metadata = json.loads(base_blob(GROUND))
apron = json.loads(base_blob(APRON))
assert hashlib.sha256(base_blob(ASSET)).hexdigest() == metadata["source_native_sha256"]
layout = load(root / "game/data/orison_v2_blockout.json")
regions = load(root / "game/data/orison_v2/exterior/regions.json")
geometry = load(root / "game/data/orison_v2/exterior/exterior_geometry.json")
(instance,) = [i for i in regions["instances"] if i["id"] == "STREET_ORISON_01"]
assert instance["root_frame_identity"] == "ORISON_FRONT_DOOR_THRESHOLD"
assert instance["offset_uvn_m"] == [0, 0, 0] and instance["local_yaw_degrees"] == 0
(template,) = [t for t in geometry["templates"] if t["id"] == instance["template_id"]]
(slab,) = [b for b in template["boxes"] if b["id"] == "street_lane"]
(door,) = [d for d in layout["doors"] if d["id"] == "F01_DOOR_06"]
assert door["yaw"] == slab["yaw_degrees"] == 0 and slab["visible"] and slab["collision"]
cx, y, cz = slab["position_m"]
w, h, length = slab["size_m"]
x, z = door["center"]
cx = x - cx
cz = z - cz
slab_bounds = [cx - w / 2, y - h / 2, cz - length / 2, cx + w / 2, y + h / 2, cz + length / 2]
plan = metadata["source_plan"]
assert any(
    np.allclose(r["bounds"], slab_bounds, rtol=0, atol=1e-6) for r in plan["retained_solids"]
)
lo = np.asarray([slab_bounds[0], slab_bounds[4], slab_bounds[2]])
hi = np.asarray([slab_bounds[3], plan["asphalt_y"][1], slab_bounds[5]])
# Integrate the old mask union inside the actual bounded air above the slab.
# The unchanged roof is flat here; no district polygon is allowed into this authority.
from city_ground_apron_geometry import street_cut_footprints, profile_height
from city_street_geometry import intersection, area, rectangle

outline = rectangle([lo[0], lo[2], hi[0], hi[2]])
relief = load(root / "art/data/city_ground_apron/source_plan.json")["relief"]["west_profile"]
assert all(
    abs(profile_height(at, relief) - hi[1]) < 1e-6
    for at in [lo[0], hi[0]] + [x for x, _ in relief if lo[0] < x < hi[0]]
)
for district in street_cut_footprints(
    load(root / "art/data/city_streets/source_plan.json"),
    load(root / "game/data/orison_v2/exterior/street_frame.json"),
    layout,
):
    assert not any(
        abs(area(part)) > 1e-7
        for poly in district["polygons"]
        if (part := intersection(poly, outline))
    )
masks = [
    row["bounds"]
    for row in plan["retained_solids"] + plan["occupation_reservations"]
    if np.all(np.minimum(hi, row["bounds"][3:]) - np.maximum(lo, row["bounds"][:3]) > 1e-7)
]
axes = []
for i in range(3):
    cuts = sorted(
        {lo[i], hi[i]} | {v for b in masks for v in (b[i], b[i + 3]) if lo[i] < v < hi[i]}
    )
    axes.append(list(zip(cuts, cuts[1:])))
expected_removed = 0.0
for cell in itertools.product(*axes):
    midpoint = [(a + b) * 0.5 for a, b in cell]
    if not any(all(b[i] < midpoint[i] < b[i + 3] for i in range(3)) for b in masks):
        expected_removed += np.prod([b - a for a, b in cell])
assert abs(expected_removed - 29.88547) < 0.0001
bpy.ops.wm.open_mainfile(filepath=str(base))
bpy.context.preferences.filepaths.save_version = 0
exports = bpy.data.collections["GroundExports"]
solid = bpy.data.objects["OrisonGroundClosedUnion"]


def game(v):
    return np.array((v.x, v.z, -v.y))


assert np.allclose(np.array(solid.matrix_world), np.eye(4))
tol = 1e-5


def mesh_volume(mesh):
    mesh.calc_loop_triangles()
    vs = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", vs)
    pts = vs.reshape(-1, 3).astype(float)
    ids = np.empty(len(mesh.loop_triangles) * 3, dtype=np.int32)
    mesh.loop_triangles.foreach_get("vertices", ids)
    tris = ids.reshape(-1, 3)
    total = 0.0
    for s in range(0, len(tris), 50000):
        q = pts[tris[s : s + 50000]]
        total += np.einsum("ij,ij->", q[:, 0], np.cross(q[:, 1], q[:, 2])) / 6
    return total


before = mesh_volume(solid.data)
bm = bmesh.new()
bm.from_mesh(solid.data)
bm.normal_update()


def pt(v):
    return tuple(v.co)


def directed_signature(face):
    pts = [pt(v) for v in face.verts]
    i = min(range(len(pts)), key=pts.__getitem__)
    return tuple(pts[i:] + pts[:i])


def defects():
    return {
        tuple(sorted(pt(v) for v in edge.verts)): tuple(
            sorted(directed_signature(face) for face in edge.link_faces)
        )
        for edge in bm.edges
        if not (edge.is_manifold and edge.is_contiguous)
    }


original_defects = defects()
assert len(original_defects) == 79
for edge in original_defects:
    pts = np.array([game(Vector(point)) for point in edge])
    gap = np.maximum(np.maximum(lo - pts.max(axis=0), pts.min(axis=0) - hi), 0.0)
    assert np.linalg.norm(gap) > 115.0


# This cut removes a whole, disconnected skin. Reject partial faces and unclosed
# boundaries rather than creating new geometry or touching remote topology.
drop = []
for face in bm.faces:
    coords = np.array([game(v.co) for v in face.verts])
    centre = coords.mean(axis=0) - game(face.normal) * 0.00008
    if np.all(centre > lo) and np.all(centre < hi):
        assert np.all(coords >= lo - tol) and np.all(coords <= hi + tol)
        drop.append(face)
assert drop
selected = set(drop)
assert all(
    len(edge.link_faces) == 2 and all(f in selected for f in edge.link_faces)
    for face in drop
    for edge in face.edges
), "Air cut does not isolate an entire closed skin"
delta_faces = [list(map(pt, face.verts)) for face in drop]
bmesh.ops.delete(bm, geom=drop, context="FACES")
assert defects() == original_defects
edges = Counter((a, b) for f in delta_faces for a, b in zip(f, list(f[1:]) + [f[0]]))
assert all(
    n == 1 and edges[b, a] == 1 for (a, b), n in edges.items()
), "Local removed volume has an open or non-manifold boundary"
delta = bpy.data.meshes.new("local_integral")
vv = {v: i for i, v in enumerate(dict.fromkeys(v for face in delta_faces for v in face))}
delta.from_pydata(list(vv), [], [[vv[v] for v in f] for f in delta_faces])
delta.update()
removed = mesh_volume(delta)
assert abs(removed - expected_removed) < 0.001, removed
bpy.data.meshes.remove(delta)

bm.to_mesh(solid.data)
bm.free()
solid.data.update()
after = mesh_volume(solid.data)
assert abs(before - after - expected_removed) < 0.001, (before, after, expected_removed)


def trim_draw(obj):
    mesh = obj.data
    chosen = []
    nremoved = 0
    area = 0
    for f in mesh.polygons:
        assert len(f.vertices) == 3
        coords = np.array([game(obj.matrix_world @ mesh.vertices[i].co) for i in f.vertices])
        if (
            (abs(coords[:, 1] - hi[1]) < tol).all()
            and (coords >= lo - tol).all()
            and (coords <= hi + tol).all()
        ):
            area += 0.5 * np.linalg.norm(np.cross(coords[1] - coords[0], coords[2] - coords[0]))
            nremoved += 1
        else:
            chosen.append(f)
    if not nremoved:
        return 0, 0.0
    if not chosen:
        bpy.data.objects.remove(obj, do_unlink=True)
        return nremoved, area
    # Every copied loop retains the original UV, custom normal and signed tangent guide.
    allowed = {
        "position",
        ".edge_verts",
        ".corner_vert",
        ".corner_edge",
        ".select_vert",
        ".select_edge",
        ".select_poly",
        "material_index",
        "custom_normal",
        "sharp_face",
        "sharp_edge",
        "_tangent_guide",
    } | {uv.name for uv in mesh.uv_layers}
    assert all(a.name in allowed or a.name.startswith(".") for a in mesh.attributes), list(
        mesh.attributes.keys()
    )
    ids = sorted({i for f in chosen for i in f.vertices})
    index = {i: j for j, i in enumerate(ids)}
    fresh = bpy.data.meshes.new(mesh.name + "_carved")
    fresh.from_pydata(
        [mesh.vertices[i].co[:] for i in ids], [], [[index[i] for i in f.vertices] for f in chosen]
    )
    fresh.update()
    for mat in mesh.materials:
        fresh.materials.append(mat)
    for f, q in zip(chosen, fresh.polygons):
        q.material_index = f.material_index
        q.use_smooth = f.use_smooth
    ls = [i for f in chosen for i in f.loop_indices]
    for uv in mesh.uv_layers:
        dest = fresh.uv_layers.new(name=uv.name)
        dest.active_render = uv.active_render
        dest.data.foreach_set(
            "uv", np.array([uv.data[i].uv[:] for i in ls], dtype=np.float32).ravel()
        )
    fresh.normals_split_custom_set([mesh.corner_normals[i].vector[:] for i in ls])
    guide = fresh.attributes.new("_tangent_guide", "FLOAT_VECTOR", "CORNER")
    guide.data.foreach_set(
        "vector",
        np.array(
            [mesh.attributes["_tangent_guide"].data[i].vector[:] for i in ls], dtype=np.float32
        ).ravel(),
    )
    obj.data = fresh
    return nremoved, area


total_faces = 0
total_area = 0.0
affected = {}
for obj in list(exports.objects):
    bounds = np.array([game(obj.matrix_world @ Vector(v)) for v in obj.bound_box])
    if np.any(bounds.max(axis=0) < lo - tol) or np.any(bounds.min(axis=0) > hi + tol):
        continue
    name = obj.name
    count, surface = trim_draw(obj)
    if count:
        affected[name] = count
        total_faces += count
        total_area += surface
assert (
    total_faces == 120
    and len(affected) == 36
    and abs(total_area * (hi[1] - lo[1]) - removed) < 0.0001
)
for sub in ["art/blender", "game/assets/props"]:
    (output / sub).mkdir(parents=True)
proof = export(output, "orison_ground", exports, staged_output=True)
asset = output / ASSET
# Exact GLB reviewed across every retained triangle, including UVs/normals/tangents.
assert sha(asset) == "03dc9758d781e321c909fa0a24920a1f1d0476d4a9e66663ac91a3be13b7c78f"
assert exported_bounds(asset.read_bytes()) == apron["retained_ground_bounds"]
parts = []
for row in metadata["parts"]:
    if row["id"] in affected:
        obj = exports.objects.get(row["id"])
        if obj is None:
            continue
        pts = np.array([game(obj.matrix_world @ v.co) for v in obj.data.vertices])
        row["bounds"] = [*pts.min(0), *pts.max(0)]
        row["native_faces"] = len(obj.data.polygons)
    parts.append(row)
assert (
    len(parts) == proof["primitives"]
    and sum(r["native_faces"] for r in parts) == proof["triangles"]
)
native = output / "art/blender/orison_ground.blend"
packed = output / "packed.blend"
storage = output / "packing.json"
subprocess.run(
    ["node", str(root / "art/tools/repack_blend.cjs"), str(native), str(packed), str(storage)],
    check=True,
)
packing = load(storage)
assert packing["decoded_bytes_identical"]
os.replace(packed, native)
metadata.update(
    parts=parts,
    native_faces=proof["triangles"],
    closed_union_non_manifold_edges=len(original_defects),
    source_native_sha256=sha(asset),
    export_check=dict(proof, asset=ASSET),
    native_storage=dict(
        format="seekable_zstd",
        level=packing["zstd_level"],
        decoded_sha256=packing["decoded_sha256"],
        decoded_bytes=packing["decoded_bytes"],
        frames=packing["frames"],
    ),
)
metadata["carriageway_derivative"] = {
    "base_commit": BASE,
    "builder": Path(__file__).name,
    "air_bounds_m": [*lo, *hi],
    "before_volume_m3": before,
    "after_volume_m3": after,
    "removed_closed_volume_m3": removed,
    "integrated_volume_m3": expected_removed,
    "existing_nonmanifold_edges_preserved": len(original_defects),
    "affected_parts": affected,
    "scope": "The source_plan, part source_quads, street_soil_cut and exterior_roof_cut describe the immutable base construction. Only the closed upper carriageway skin was removed.",
}
write_json(output / GROUND, metadata)
fixtures = output / "game/tests/fixtures"
write_json(fixtures / "orison_ground_construction.json", metadata)
apron["retained_ground_sha256"] = sha(asset)
apron["source_bindings"][ASSET] = sha(asset)
apron["source_bindings"][GROUND] = sha(output / GROUND)
write_json(output / APRON, apron)
write_json(fixtures / "orison_city_ground_apron.json", apron)
