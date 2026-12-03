"""Build Cam's ordinary courier satchel in metres using the shared prop charts."""

from pathlib import Path
import sys

import bmesh
import bpy
import io_scene_gltf2
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_price_landing_shelf import ExportUVHandedness, ROOT, blender_point, make_mesh, stock


def handle():
    """A flattened leather drop handle with both ends sewn to the top seam."""
    path = [
        (-.095, .241), (-.088, .267), (-.074, .292), (-.056, .303),
        (-.027, .308), (.027, .308), (.056, .303), (.074, .292),
        (.088, .267), (.095, .241),
    ]
    mesh = bmesh.new()
    rings = []
    for index, (x, y) in enumerate(path):
        last = Vector(path[max(0, index - 1)])
        next_point = Vector(path[min(len(path) - 1, index + 1)])
        tangent = (next_point - last).normalized()
        normal = Vector((-tangent.y, tangent.x))
        ring = []
        for width, depth in [(-.005, -.008), (.005, -.008), (.005, .008), (-.005, .008)]:
            ring.append(mesh.verts.new(blender_point((x + normal.x * width, y + normal.y * width, -.026 + depth))))
        rings.append(ring)
    for left, right in zip(rings, rings[1:]):
        for index in range(4):
            following = (index + 1) % 4
            mesh.faces.new((left[index], right[index], right[following], left[following]))
    mesh.faces.new(tuple(reversed(rings[0])))
    mesh.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    mesh.normal_update()
    return mesh


def build(output):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_mesh("CourierCanvas", [
        stock((0, .121, 0), (.356, .116, .242), .027),
        stock((0, .034, .016), (.330, .100, .064), .014),
    ], (.32, .25, .14, 1))
    leather = [
        stock((0, .202, .057), (.358, .017, .098), .012),
        stock((0, .242, .010), (.350, .105, .019), .007),
        stock((0, .021, .021), (.344, .111, .028), .009),
        handle(),
    ]
    brass = []
    for x in (-.105, .105):
        leather.extend([
            stock((x, .167, .069), (.023, .013, .103), .004),
            stock((x * .86, .245, -.026), (.028, .037, .011), .004),
        ])
        brass.extend([
            stock((x, .141, .077), (.030, .009, .009), .0018),
            stock((x, .163, .077), (.030, .009, .009), .0018),
        ])
        for side in (-1, 1):
            brass.append(stock((x + side * .012, .152, .077), (.007, .009, .021), .0018))
    make_mesh("CourierLeather", leather, (.15, .071, .034, 1))
    make_mesh("CourierBrass", brass, (.54, .35, .14, 1))
    output.parent.mkdir(parents=True, exist_ok=True)
    io_scene_gltf2.glTF2ExportUserExtension = ExportUVHandedness
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                              export_tangents=True, export_animations=False)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(args) > 1:
        raise SystemExit("Pass one optional output GLB path")
    build(Path(args[0]).resolve() if args else ROOT / "game/assets/props/courier_satchel.glb")
