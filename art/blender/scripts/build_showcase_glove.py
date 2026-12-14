"""Generate the showcase's continuous four-digit cel glove on the campaign rig.

blender -b -P art/blender/scripts/build_showcase_glove.py -- [--review DIR]
The generated GLB carries the stroke and cel masks in COLOR_0, plus a
wrist-relative ink chart in TEXCOORD_1. No duplicate outline shell.
"""
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_first_person_hose_arm as hose

OUT = hose.ROOT / "game/showcase/ink_glove.glb"
Y = hose.ARM_LENGTH
TAU = math.tau


def join(bm, a, b):
    assert len(a) == len(b)
    for j in range(len(a)):
        bm.faces.new((a[j-1], a[j], b[j], b[j-1]))


def glove(bm):
    weights = []

    def vertex(pos, groups=None):
        weights.append(groups or {"Hand": 1.})
        return bm.verts.new(pos)

    # A continuous dorsal and palmar grid. The last row is split into
    # three adjacent sockets sharing the vertical edges in each web.
    rows = []
    for y, width, thick in [(0, 25, 19), (10, 30, 21), (19, 38, 23), (27, 43, 25),
                             (36, 46, 26), (46, 48, 26), (56, 48, 24), (67, 47, 20),
                             (74, 46, 16), (78, 45, 12)]:
        def face(sign):
            return [vertex((width*t/1000, Y+y/1000, sign*thick*math.sqrt(1-.68*t*t)/1000))
                    for t in [(i-6)/6 for i in range(13)]]
        top, bottom = face(1), face(-1)
        left, right = [vertex((s*(width+2)/1000, Y+y/1000, 0)) for s in (-1, 1)]
        ring = top + [right] + bottom[::-1] + [left]
        if not rows:
            bm.faces.new(ring)
        else:
            for j in range(len(ring)):
                if 3 <= len(rows) <= 6 and j in (13, 14):
                    continue  # Thumb socket.
                last = rows[-1][0]
                bm.faces.new((last[j-1], last[j], ring[j], ring[j-1]))
        rows.append((ring, top, bottom, left, right))

    def digit(socket, name, base, direction, across, lengths, radius):
        # Rounded tip, a soft gradient across each of the two knuckles.
        # The ring in the middle of each bend keeps its own profile on curl.
        normal = across.cross(direction).normalized()
        first, second = lengths
        end = first + second
        for dist, fat in [(.003,1.04), (.009,1.02), (.016,1.), (first-.005,.96),
                          (first,1.), (first+.005,1.01), (end-.009,1.04),
                          (end-.003,.99), (end+.003,.83), (end+.007,.55), (end+.009,.27)]:
            tip = min(1., max(0., .5+(dist-first)/.018))
            hand = max(0., 1.-dist/.017)
            mix = {"Hand":hand, name+"_1":1.-hand-tip, name+"_2":tip}
            ring = []
            for k in range(12):
                angle = (5-k)*TAU/12
                radial = across*math.cos(angle) + normal*math.sin(angle)
                ring.append(vertex(base + direction*dist + radial*radius*fat, mix))
            join(bm, socket, ring)
            socket = ring
        bm.faces.new(socket)

    middle = [left] + [vertex((t, Y+.078, 0)) for t in (-.015, .015)] + [right]
    for i, (name, _, lengths, _) in enumerate(reversed(hose.FINGERS)):
        socket = top[4*i:4*i+5] + [middle[i+1]] + bottom[4*i:4*i+5][::-1] + [middle[i]]
        direction = Vector(((i-1)*.21, 1, 0)).normalized()
        across = Vector((direction.y, -direction.x, 0))
        digit(socket, name, Vector(((i-1)*.030, Y+.078, 0)), direction, across, lengths, .0137)
    socket = [r[1][-1] for r in rows[2:7]] + [rows[6][4]]
    socket += [r[2][-1] for r in rows[2:7][::-1]] + [rows[2][4]]
    thumb = Vector((.85,.47,-.23)).normalized()
    # Along the thumb, increasing Y is toward the little finger's opposite side.
    across = Vector((-thumb.y, thumb.x, 0)).normalized()
    digit(socket[-2::-1] + socket[-1:], "Thumb", Vector((.046,Y+.037,-.003)), thumb, across, (.026,.024), .015)

    # Maid cuff (Lily, 2026-12-14): a plain wristband with a fluted frill
    # standing off it up the arm, so her own gloves read apart from any
    # resident's. Two closed shells; each flute is a real fold that the ink
    # line can catch from the side.
    def shell(around, profile):
        loops = []
        for i in range(around):
            a = TAU*i/around
            ring = []
            for j in range(profile):
                radius, y = yield_point(a, TAU*j/profile)
                ring.append(vertex((radius*math.cos(a), Y+y, radius*.92*math.sin(a))))
            loops.append(ring)
        for i, ring in enumerate(loops):
            join(bm, loops[i-1], ring)

    def band(a, b):
        return .0335 + .0050*math.cos(b), .0015 + .0085*math.sin(b)
    yield_point = band
    shell(48, 10)

    FLUTES = 9
    def frill(a, b):
        # A flattened loop leaning back along the arm. `out` is 0 at the
        # band and 1 at the rim; the wave grows with it.
        out = .5 - .5*math.cos(b)
        wave = math.sin(FLUTES*a)
        radius = .0345 + .0235*out + .0022*math.sin(b) + .0045*out*out*wave
        y = -.0075 - .0150*out - .0030*math.sin(b)*(1.-.6*out) + .0085*out*out*math.cos(FLUTES*a)
        return radius, y
    yield_point = frill
    shell(108, 12)
    assert all(e.is_manifold for e in bm.edges)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    return weights


def tube(bm):
    weights = hose.arm_tube(bm)
    end = [v for v in bm.verts if abs(v.co.y-Y)<1e-6]
    bm.faces.new(end)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    return weights


def smooth_proxy(obj):
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("Round knuckles", "SUBSURF")
    mod.levels = 1
    bpy.ops.object.modifier_apply(modifier=mod.name)
    # Identical topology means exact corner correspondence, even when two
    # fingertips are close enough to confuse a nearest-surface transfer.
    proxy = obj.data.copy()
    bm = bmesh.new()
    bm.from_mesh(proxy)
    for _ in range(5):
        bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=.48, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(proxy)
    bm.free()
    obj.data.normals_split_custom_set_from_vertices([v.normal for v in proxy.vertices])
    bpy.data.meshes.remove(proxy)


def paint(obj, white):
    mesh = obj.data
    attr = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    mesh.color_attributes.active_color = attr
    for v in mesh.vertices:
        x,y,z = v.co
        y -= Y
        width, bias, darts = 1., 1., 0.
        if white:
            if y > .015:
                bias = .65 if z < 0 else 1.
                darts = float(z > .009 and y < .082)
                if .065 < y < .10:
                    width -= .75*math.exp(-((abs(x)-.015)/.008)**2 - ((y-.080)/.015)**2)
        elif y > -.016:
            width = max(0., -y/.016)
        attr.data[v.index].color = (width,bias,darts,1.)
    chart = mesh.uv_layers.new(name="InkChart")
    for loop in mesh.loops:
        x,y,_ = mesh.vertices[loop.vertex_index].co
        chart.data[loop.index].uv = (.5+x*5, .5+(y-Y-.047)*5)


def main():
    hose.reset()
    rig = hose.build_armature()
    groups = [b.name for b in rig.data.bones]
    arm = hose.new_object("HoseArm", tube, hose.material("HoseInk", hose.INK), groups)
    hand = hose.new_object("HoseGlove", glove, hose.material("HoseGlove", hose.GLOVE), groups)
    smooth_proxy(hand)
    for obj in (arm, hand):
        hose.uv_unwrap(obj)
        paint(obj, obj == hand)
        hose.bind(obj, rig)
        print("INK", obj.name, len(obj.data.vertices), "verts")
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_skins=True,
        export_animations=False, export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_normals=True, export_materials="EXPORT")
    if "--review" in sys.argv:
        hose.review(sys.argv[sys.argv.index("--review")+1], [arm, hand], rig)


if __name__ == "__main__":
    main()
