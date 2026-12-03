"""Split the project's generated brown glove stock for independently posed props."""
import bpy
import bmesh
import hashlib
import json
from pathlib import Path
import sys

source, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
expected = "e56cb6eab5ff580e1032bcd60d38c67f482ebff5698e9f5162423b70ca26f668"
assert hashlib.sha256(source.read_bytes()).hexdigest() == expected
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
stock = bpy.data.objects["4C_gloves__book_brown"]
assert stock.type == "MESH" and stock.data.uv_layers.active is not None
world = stock.matrix_world.copy()
keep = []
evidence = []
for sign, name in ((-1, "GloveLeft"), (1, "GloveRight")):
    mesh = stock.data.copy()
    mesh.name = name
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.transform(work, matrix=world, verts=list(work.verts))
    for face in work.faces:
        side = {vertex.co.x > 0 for vertex in face.verts}
        assert len(side) == 1
    bmesh.ops.delete(work, geom=[vertex for vertex in work.verts if vertex.co.x * sign < 0], context="VERTS")
    assert work.verts and work.faces
    work.to_mesh(mesh)
    work.free()
    mesh.update()
    mesh.calc_loop_triangles()
    assert len(mesh.loop_triangles) == 1128
    assert mesh.uv_layers.active is not None
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    keep.append(obj)
    evidence.append({"name": name, "triangles": len(mesh.loop_triangles),
                     "material": mesh.materials[0].name if mesh.materials else None,
                     "bounds": [[f(vertex.co[i] for vertex in mesh.vertices) for i in range(3)]
                                for f in (min,max)]})

for obj in list(bpy.data.objects):
    if obj not in keep:
        bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.orphans_purge(do_recursive=True)
for obj in keep:
    obj.select_set(True)
bpy.context.view_layer.objects.active = keep[0]
bpy.ops.wm.save_as_mainfile(filepath=str(output / "appraisal_gloves.blend"))
bpy.ops.export_scene.gltf(filepath=str(output / "appraisal_gloves.glb"), export_format="GLB",
                          use_selection=True, export_tangents=True, export_normals=True)
(output / "native_export.json").write_text(json.dumps({"source": source.as_posix(),
    "source_sha256": expected, "parts": evidence}, indent=2) + "\n", encoding="utf-8")
