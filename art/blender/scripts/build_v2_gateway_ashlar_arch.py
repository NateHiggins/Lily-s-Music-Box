"""Rebuild the Vantry Arcade gateway's limestone dressings as jointed ashlar.

The admitted street cell drew the gateway's relieving arch as eighteen
axis-aligned 0.68 m cubes laid on a 3.04 m circle, so it read as a stepped
gable. This rebuilds the same dressings, at the same envelopes, as separate
closed stones: true segmental voussoirs with a raised keystone, coursed pier
shafts, plinths, caps, the fascia lintel, the plaque and the cornice blocks.

Every stone face is unwrapped to the full 0..1 tile, which is the
`cast_stone_ashlar` contract (one dressed block per tile, joints on its
borders). Coordinates below are Godot/glTF metres in the gateway cell frame
(Y up); Blender stores them as (x, -z, y) and exports Y-up.

No gameplay data, lights or images are exported. The Godot owner binds the
catalogue finish by material slot name and builds collision from the mesh,
covering the same pier envelopes the retired proxy carried.

  blender -b --python-exit-code 1 -P build_v2_gateway_ashlar_arch.py -- --out <fresh dir>
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy

STAMP = "passage_gateway_ashlar_arch"
DRAW = "GatewayAshlarArch"
MATERIAL = "M_cast_stone_ashlar"
CENTRE_X = 14.0
# Arch ring fitted to the retired cubes: their centres sit on r 3.04 about
# (14.00, 3.95); each cube was 0.68 deep, giving this intrados and extrados.
ARCH_C = (14.0, 3.95)
R_IN, R_OUT = 2.70, 3.38
SPRING_Y = 4.38          # top of the fascia lintel the arch springs from
ARCH_Z = (27.356, 27.676)
KEY_TOP, KEY_Z = 7.64, (27.276, 27.676)
VOUSSOIRS = 17           # odd, so the keystone is central
ARC_STEPS = 3            # arc segments per voussoir face


def box(x0, x1, y0, y1, z0, z1):
    """A closed stone as a front polygon, extruded from z0 (street face) to z1."""
    return {"outline": [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], "z": (z0, z1),
            "uv": [(0, 0), (1, 0), (1, 1), (0, 1)]}


def mirrored(x0, x1, *rest):
    return [box(x0, x1, *rest), box(2 * CENTRE_X - x1, 2 * CENTRE_X - x0, *rest)]


def courses(x0, x1, y0, y1, z0, z1, count):
    step = (y1 - y0) / count
    out = []
    for i in range(count):
        out += mirrored(x0, x1, y0 + i * step, y0 + (i + 1) * step, z0, z1)
    return out


def split_x(x0, x1, count, *rest):
    step = (x1 - x0) / count
    return [box(x0 + i * step, x0 + (i + 1) * step, *rest) for i in range(count)]


def arch():
    cx, cy = ARCH_C
    a0 = math.asin((SPRING_Y - cy) / R_IN)
    a1 = math.pi - a0
    span = (a1 - a0) / VOUSSOIRS
    out = []
    for i in range(VOUSSOIRS):
        lo, hi = a0 + i * span, a0 + (i + 1) * span
        angles = [lo + (hi - lo) * k / ARC_STEPS for k in range(ARC_STEPS + 1)]
        inner = [(cx + R_IN * math.cos(a), cy + R_IN * math.sin(a)) for a in angles]
        if i == VOUSSOIRS // 2:
            # Keystone: radial sides carried up to a level top.
            top = [(cx + (KEY_TOP - cy) / math.tan(a), KEY_TOP) for a in (hi, lo)]
            outline = inner + top
            uv = [(k / ARC_STEPS, 0) for k in range(ARC_STEPS + 1)] + [(1, 1), (0, 1)]
            outline_z = KEY_Z
            # Every piece touches the level top, so no triangle lies along the
            # intrados alone (that would collapse its UVs onto v = 0).
            t_hi, t_lo = ARC_STEPS + 1, ARC_STEPS + 2
            pieces = [(k, k + 1, t_lo) for k in range(ARC_STEPS - 1)] + \
                     [(ARC_STEPS - 1, t_hi, t_lo), (ARC_STEPS - 1, ARC_STEPS, t_hi)]
        else:
            outer = [(cx + R_OUT * math.cos(a), cy + R_OUT * math.sin(a)) for a in reversed(angles)]
            outline = inner + outer
            uv = [(k / ARC_STEPS, 0) for k in range(ARC_STEPS + 1)] + \
                 [(1 - k / ARC_STEPS, 1) for k in range(ARC_STEPS + 1)]
            outline_z = ARCH_Z
            # One quad per arc step, intrados to extrados, so every triangle
            # spans the stone's depth in UV as well as in space.
            last = 2 * ARC_STEPS + 1
            pieces = [(k, k + 1, last - k - 1, last - k) for k in range(ARC_STEPS)]
        # The polygon runs counter-clockwise seen from the street (-z).
        out.append({"outline": outline, "z": outline_z, "uv": uv, "pieces": pieces})
    return out


def stones():
    s = []
    s += mirrored(9.89, 10.61, 0.0, 0.6, 27.276, 28.416)          # plinths
    s += courses(9.95, 10.55, 0.6, 4.9, 27.316, 28.416, 10)       # pier shafts
    s += mirrored(9.87, 10.63, 4.9, 5.06, 27.236, 28.416)         # pier caps
    s += mirrored(10.05, 10.45, 5.06, 5.52, 27.516, 28.016)       # cap blocks
    s += split_x(10.78, 17.22, 5, 3.2, 4.38, 28.196, 28.636)      # fascia lintel
    s += arch()
    s.append(box(13.54, 14.46, 7.68, 8.58, 27.396, 27.656))       # plaque
    s.append(box(13.72, 14.28, 7.84, 8.42, 27.316, 27.636))       # plaque panel
    s += split_x(12.7, 15.3, 3, 9.58, 10.1, 27.816, 27.976)       # attic course
    s += split_x(12.08, 15.92, 4, 10.28, 10.4, 27.836, 28.436)    # cornice slab
    s.append(box(13.3, 14.7, 10.4, 10.74, 27.896, 28.416))        # blocking course
    return s


def to_blender(x, y, z):
    return (x, -z, y)


def add_stone(bm, uv_layer, stone):
    outline, (zf, zb), uv = stone["outline"], stone["z"], stone["uv"]
    n = len(outline)
    front = [bm.verts.new(to_blender(x, y, zf)) for x, y in outline]
    back = [bm.verts.new(to_blender(x, y, zb)) for x, y in outline]
    faces = []
    # Curved stones list explicit front pieces; plain blocks are one polygon.
    for piece in stone.get("pieces", [tuple(range(n))]):
        face = bm.faces.new([front[i] for i in piece])              # street face
        faces.append((face, [uv[i] for i in piece]))
        face = bm.faces.new([back[i] for i in reversed(piece)])     # wall face
        faces.append((face, [(1 - uv[i][0], uv[i][1]) for i in reversed(piece)]))
    for i in range(n):
        j = (i + 1) % n
        face = bm.faces.new([front[j], front[i], back[i], back[j]])
        faces.append((face, [(1, 0), (0, 0), (0, 1), (1, 1)]))
    for face, coords in faces:
        for loop, coord in zip(face.loops, coords):
            loop[uv_layer].uv = coord
    return [f for f, _ in faces]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = args.out.resolve()
    if out.exists() and any(out.iterdir()):
        raise ValueError("Use a fresh private output directory")
    out.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    mat = bpy.data.materials.new(MATERIAL)
    mat.diffuse_color = (0.27, 0.25, 0.21, 1.0)

    mesh = bpy.data.meshes.new(DRAW)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rows = stones()
    for stone in rows:
        add_stone(bm, uv_layer, stone)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    closed = all(e.is_manifold for e in bm.edges)
    volume = bm.calc_volume(signed=True)
    assert closed and volume > 0, (closed, volume)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(DRAW, mesh)
    scene.collection.objects.link(obj)

    blend = out / (STAMP + ".blend")
    glb = out / (STAMP + ".glb")
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB", use_selection=True,
                              export_yup=True, export_tangents=True, export_materials="EXPORT",
                              export_image_format="NONE")
    triangles = sum(len(p.vertices) - 2 for p in mesh.polygons)
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.z for v in mesh.vertices]
    zs = [-v.co.y for v in mesh.vertices]
    digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
    report = {"evidence_class": "INERT", "stamp": STAMP, "draw": DRAW, "material": MATERIAL,
              "stones": len(rows), "voussoirs": VOUSSOIRS, "triangles": triangles,
              "closed": closed, "volume_m3": round(volume, 4),
              "bounds_godot_m": {"min": [min(xs), min(ys), min(zs)], "max": [max(xs), max(ys), max(zs)]},
              "arch": {"centre": ARCH_C, "intrados_m": R_IN, "extrados_m": R_OUT,
                       "springing_y": SPRING_Y, "keystone_top_y": KEY_TOP},
              "glb_sha256": digest(glb), "blend_sha256": digest(blend),
              "script_sha256": digest(Path(__file__).resolve())}
    (out / (STAMP + "_native.json")).write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("GATEWAY ASHLAR ARCH EXPORT PASS", len(rows), "stones", triangles, "triangles")


if __name__ == "__main__":
    main()
