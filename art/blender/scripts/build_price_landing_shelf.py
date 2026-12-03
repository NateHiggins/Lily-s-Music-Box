"""Build the 4C hallway shelf. Run Blender in background with --python."""

from mathutils import Vector
from pathlib import Path
import sys

import bmesh
import bpy
import io_scene_gltf2


ROOT = Path(__file__).resolve().parents[3]


class ExportUVHandedness:
    def gather_attribute_change(self, attribute, data, normalized, export_settings):
        # Match the project’s metre charts after Blender flips V during export.
        if attribute == 'TANGENT':
            data['data'][:, 3] *= -1


def blender_point(point):
    x, y, z = point
    return Vector((x, -z, y))


def stock(center, dimensions, radius, direction=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    rotation = blender_point(direction).to_track_quat('Z', 'Y') if direction else None
    origin = blender_point(center)
    for vertex in bm.verts:
        local = Vector(tuple(vertex.co[axis] * dimensions[axis] for axis in range(3)))
        vertex.co = origin + (rotation @ local if rotation else local)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=radius, segments=2, affect='EDGES')
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.normal_update()
    return bm


def make_mesh(name, stocks, color):
    vertices = []
    triangles = []
    for bm in stocks:
        bm.verts.index_update()
        base = len(vertices)
        vertices.extend(tuple(vertex.co) for vertex in bm.verts)
        triangles.extend(tuple(base + vertex.index for vertex in face.verts) for face in bm.faces)
        bm.free()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], triangles)
    mesh.update()
    uv = mesh.uv_layers.new(name="Metres")
    for face in mesh.polygons:
        normal = face.normal
        preferred = Vector((1.0, 0.0, 0.0)) if abs(normal.x) < 0.95 else Vector((0.0, 1.0, 0.0))
        along = (preferred - normal * preferred.dot(normal)).normalized()
        across = normal.cross(along)
        for index in face.loop_indices:
            point = mesh.vertices[mesh.loops[index].vertex_index].co
            uv.data[index].uv = (point.dot(along), point.dot(across))
    material = bpy.data.materials.new(name)
    material.diffuse_color = color
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)


def build(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Measured from the landing surface, with the wall at local z = .105 m.
    make_mesh("ShelfOak", [stock((0, -.015, 0), (.34, .19, .03), .0025)], (.26, .14, .07, 1))
    brackets = []
    for x in (-.113, .113):
        brackets.extend([
            stock((x, -.086, .100), (.042, .014, .114), .0015),
            stock((x, -.039, .013), (.023, .166, .018), .0013),
        ])
        low = Vector((x, -.123, .090))
        high = Vector((x, -.048, -.052))
        brace = high - low
        brackets.append(stock(tuple((low + high) * .5), (.014, .014, brace.length), .001, tuple(brace)))
        for height in (-.050, -.126):
            brackets.append(stock((x, height, .087), (.011, .012, .011), .0017))
    make_mesh("ShelfIron", brackets, (.075, .068, .058, 1))
    path.parent.mkdir(parents=True, exist_ok=True)
    io_scene_gltf2.glTF2ExportUserExtension = ExportUVHandedness
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_tangents=True, export_animations=False)


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    if len(args) > 1:
        raise SystemExit("Pass one optional output GLB path")
    build(Path(args[0]).resolve() if args else ROOT / 'game/assets/props/price_landing_shelf.glb')
