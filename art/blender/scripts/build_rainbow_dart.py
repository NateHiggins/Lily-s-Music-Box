"""Rainbow Round bar prop. Blender 5.2 --background --factory-startup
--python-exit-code 1 --python art/blender/scripts/build_rainbow_dart.py -- preview.png
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
# Distances in millimetres from the scoring contact, radius and flight span.
PROFILE = [
    (0, 0, 0), (.5, 1.2, 0), (2, 1.6, 0), (20, 1.8, 0),
    (21, 3, 0), (25, 5, 0), (31, 6.2, 0), (33, 6.2, 0),
    (34, 5.9, 0), (35, 6.2, 0), (63, 6.2, 0), (64, 5.9, 0),
    (65, 6.2, 0), (69, 6, 0), (75, 3.1, 0), (95, 2.3, 0),
    (98, 3.2, 0), (100, 3, 1), (109, 3, 11), (116, 3, 16),
    (119, 3, 17), (138, 3, 17), (141, 3, 16), (147, 3, 6),
    (150, 3, 0), (152, 2, 0), (153, 0, 0)
]


def build():
    verts, faces, charts = [], [], []
    n = 48
    for d, r, span in PROFILE:
        for j in range(n if r else 1):
            a = math.tau * j / n
            # Each petal has two outer corners and a softly rolled shoulder.
            lane = min(j % 12, 12 - j % 12)
            rise = span * (1 if lane <= 1 else .11 if lane == 2 else 0)
            if lane == 1:
                a -= math.copysign(.098 * min(1, span / 5), (j+6) % 12 - 6)
            verts.append(((r+rise)*math.cos(a)/1000, -d/1000, (r+rise)*math.sin(a)/1000))
    base = 0
    for (d, r, _), (end, rad, _) in zip(PROFILE, PROFILE[1:]):
        nxt = base + (n if r else 1)
        for j in range(n):
            k = (j+1) % n
            face = [base+j, base+k, nxt+k, nxt+j]
            chart = [(d,j), (d,j+1), (end,j+1), (end,j)]
            if not r:
                face[0] = base
                face.pop(1)
                chart.pop(1)
            if not rad:
                face[2] = nxt
                face.pop()
                chart.pop()
            faces.append(face)
            charts.append(chart)
        base = nxt
    mesh = bpy.data.meshes.new("RainbowDart")
    mesh.from_pydata(verts, [], faces)
    assert not mesh.validate()
    uv = mesh.uv_layers.new(name="Stock")
    deco = mesh.uv_layers.new(name="Vanes")
    for poly, chart in zip(mesh.polygons, charts):
        poly.use_smooth = True
        for i, (d, j) in zip(poly.loop_indices, chart):
            v = mesh.vertices[mesh.loops[i].vertex_index].co
            uv.data[i].uv = (d/1000, .04*j/n)
            deco.data[i].uv = (d/1000, 1-math.hypot(v.x, v.z))
    mesh.update()
    ob = bpy.data.objects.new("RainbowDart", mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)


def review(path):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    scene.render.resolution_x, scene.render.resolution_y = 720, 280
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new("Shape review")
    scene.world.color = (.1, .1, .1)
    bpy.ops.object.camera_add(location=(.3, -.076, .14))
    cam = scene.camera = bpy.context.object
    cam.rotation_euler = Vector((-.3, 0, -.14)).to_track_quat('-Z', 'Y').to_euler()
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = .18
    bpy.ops.object.light_add(type='AREA', location=(.08, -.08, .1))
    lamp = bpy.context.object.data
    lamp.energy, lamp.size = .55, .2
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "game/showcase/rainbow_dart.glb"),
        export_format="GLB", export_animations=False, export_normals=True,
        export_tangents=True, export_materials="NONE")
    if "--" in sys.argv and sys.argv[-1].endswith(".png"):
        review(sys.argv[-1])
