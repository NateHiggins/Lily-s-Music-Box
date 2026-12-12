"""Turn the showcase cue in millimetres. Blender 5.2, --background --factory-startup
--python-exit-code 1 --python art/blender/scripts/build_showcase_cue.py -- [review.png]
The tip is the origin. +Y runs down the cue, exported as Godot -Z.
"""
import math
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[3]
N = 48
# Long cylindrical bridge land covers the full slide. Hold the rear grip
# radius at the existing palm socket, then swell towards the linen wrap.
PROFILE = [
    (0, 0), (.25, 2.6), (1, 5), (2.3, 7), (3.2, 7.6),
    (12.6, 7.6), (13, 7.35), (14.5, 7.35), (15, 7.9),
    (43, 8.1), (43.5, 7.9), (44, 8.1), (51, 8.3),
    (60, 9), (315, 9), (344, 9.4), (393, 11.5), (413, 12),
    (470, 12), (680, 12.6), (712, 12.7),
    (713, 13.1), (729, 13.1), (730, 12.7), (731, 13.1), (747, 13.1),
    (748, 12.9), (995, 14.8), (1000, 15), (1002, 14.8),
    (1308, 16.1), (1310, 16.4), (1315, 16.4), (1316, 16.15),
    (1445, 16.5), (1446, 16.8), (1470, 16.8), (1472, 15.6),
    (1472, 13), (1479, 13), (1483, 11), (1485, 7), (1485, 0),
]


def turn():
    verts, faces, charts = [], [], []
    for d, radius in PROFILE:
        for j in range(N if radius else 1):
            angle = math.tau * j / N
            verts.append((radius * math.cos(angle) / 1000, d / 1000, radius * math.sin(angle) / 1000))
    start = 0
    for (d, r), (end, radius) in zip(PROFILE, PROFILE[1:]):
        nxt = start + (N if r else 1)
        for j in range(N):
            k = (j + 1) % N
            face = [start + j, nxt + j, nxt + k, start + k]
            # UV0 carries stock metres. UV1 holds axial distance and turns
            # for continuous lacquer lines across the UV seam.
            chart = [(d, r, j), (end, radius, j), (end, radius, j+1), (d, r, j+1)]
            if not r:
                face[0] = start
                face.pop()
                chart.pop()
            if not radius:
                face[1] = nxt
                face.pop(2)
                chart.pop(2)
            faces.append(face)
            charts.append(chart)
        start = nxt
    mesh = bpy.data.meshes.new("HarukiyaCue")
    mesh.from_pydata(verts, [], faces)
    assert not mesh.validate()
    stock = mesh.uv_layers.new(name="Stock")
    finish = mesh.uv_layers.new(name="Lacquer")
    for poly, chart in zip(mesh.polygons, charts):
        poly.use_smooth = True
        cap = chart[0][0] == chart[1][0]
        for i, (d, r, j) in zip(poly.loop_indices, chart):
            a = j / N
            stock.data[i].uv = ((r * math.sin(math.tau*a), r * math.cos(math.tau*a))
                                if cap else (d, math.tau * r * (a-.5)))
            stock.data[i].uv = stock.data[i].uv / 1000
            finish.data[i].uv = (d / 1000, 1-a)
    mesh.uv_layers.active_index = 0
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    return obj


def review(obj, filename):
    # Neutral shape proof. The game owns the finish.
    from mathutils import Vector
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 3
    scene.render.resolution_x, scene.render.resolution_y = 1300, 300
    scene.render.resolution_percentage = 100
    scene.world.color = (.1, .1, .1)
    bpy.ops.object.camera_add(location=(1, .7425, 1))
    cam = scene.camera = bpy.context.object
    cam.rotation_euler = Vector((-1, 0, -1)).to_track_quat('-Z', 'Y').to_euler()
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 1.57
    bpy.ops.object.light_add(type='AREA', location=(.3, .72, .7))
    lamp = bpy.context.object.data
    lamp.energy, lamp.size = 30, 1.5
    for offset, scale, shift in [(-.12, 3, .085), (.12, 3, -3.63)]:
        detail = obj.copy()
        scene.collection.objects.link(detail)
        detail.scale *= scale
        detail.location = (offset / 1.414, shift, -offset / 1.414)
    scene.render.filepath = filename
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.world = bpy.data.worlds.new("Inspection")
    cue = turn()
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "game/showcase/house_cue.glb"),
        export_format="GLB", export_animations=False, export_normals=True,
        export_tangents=True, export_materials="NONE")
    if "--" in sys.argv and sys.argv[-1].endswith(".png"):
        review(cue, sys.argv[-1])
