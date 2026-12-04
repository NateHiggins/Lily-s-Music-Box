"""The loose bathroom props of 4B, authored in Blender (order w08ad0bec7a55, slice B
of design/ORISON_PROLOGUE_4B_DENSITY_SURVEY_2026-12-02.md).

Lily's ruling p4b_routine_gestures_20261203: "A short first-person hand gesture, like
the hose arm's" for washing, brushing and the toilet. Brushing needs a toothbrush and a
tube of dental cream the hand can take from the shelf over the basin; on the shelf they
were one merged mesh (domestic_objects.glb, DomesticObject79's 'glass' item).

Built here, each one piece the hand takes whole:
  toothbrush   a 1920s brush: an ivory-white handle tapering to a slim neck, a head with
               three rows of natural bristle tufts. Lies on its back, bristles up.
  tooth_tube   a crimped tin tube of dental cream with a black screw cap. Lies flat.
No letters are modelled or textured (RUL-008). Surfaces are catalogue keys only; the
runtime binds their registered PBR maps (RUL-012). UVs are metres along each grain.

Frame (Godot axes): +X right, +Y up, +Z toward the viewer. Each prop's origin is the
centre of its footprint on the shelf (y = 0); its long axis runs along X. Deterministic.

  blender -b --python-exit-code 1 -P art/blender/scripts/build_bath_routine_props.py -- <review_dir>
Writes game/assets/props/bath_routine_props.glb, art/blender/bath_routine_props.blend,
game/data/orison_v2/bath_routine_props.json and review renders under <review_dir>.
BATH_ROUTINE_ROOT overrides where those three files are written (staging).
"""
import bpy, bmesh, json, math, os, sys
from mathutils import Vector, Matrix
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / "game/project.godot").is_file())
WRITE_ROOT = Path(os.environ.get("BATH_ROUTINE_ROOT", str(ROOT)))
OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else WRITE_ROOT / "tmp/bath_routine_props"
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
# Review-only colours for the catalogue keys (the runtime binds the real maps).
PREVIEW = {
    "porcelain": (0.90, 0.87, 0.78), "linen": (0.82, 0.78, 0.66), "nickel_plated": (0.70, 0.70, 0.67),
    "bakelite_black": (0.03, 0.028, 0.026), "bottle": (0.36, 0.20, 0.08), "bakelite": (0.30, 0.16, 0.07),
    "milk_glass": (0.88, 0.88, 0.84),
}
MOVING = []


def place(x=0.0, y=0.0, z=0.0, rz=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z")


def box_geo(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    return v, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def prism_geo(pts, z0, z1):
    n = len(pts)
    v = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    return v, f + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]


def lathe_geo(profile, segs=48):
    """Revolve a closed (r, z) loop about Z. Points on the axis become one vertex."""
    v, rows, f = [], [], []
    for r, z in profile:
        if r < 1e-9:
            v.append((0.0, 0.0, z))
            rows.append([len(v) - 1] * segs)
        else:
            row = []
            for k in range(segs):
                a = TAU * k / segs
                v.append((r * math.cos(a), r * math.sin(a), z))
                row.append(len(v) - 1)
            rows.append(row)
    n = len(rows)
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(segs):
            q = [a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]]
            q2 = []
            for idx in q:
                if idx not in q2:
                    q2.append(idx)
            if len(q2) >= 3:
                f.append(tuple(q2))
    return v, f


def tube_geo(points, r, segs=8):
    pts = [Vector(p) for p in points]
    v, rows, f = [], [], []
    a = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.orthogonal().normalized() if a is None else (a - t * a.dot(t)).normalized()
        b = t.cross(a)
        row = []
        for k in range(segs):
            ang = TAU * k / segs
            v.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
            row.append(len(v) - 1)
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(segs):
            f.append((rows[i][k], rows[i][(k + 1) % segs], rows[i + 1][(k + 1) % segs], rows[i + 1][k]))
    f.append(tuple(reversed(rows[0])))
    f.append(tuple(rows[-1]))
    return v, f


def hour_at(i, r, n=12):
    a = TAU * i / n
    return math.sin(a) * r, math.cos(a) * r, -a


class Asm:
    def __init__(self, name):
        self.name = name
        self.buckets, self.order = {}, []
        self.pivots, self.tints, self.labels, self.extra = {}, {}, [], {}

    def bucket(self, comp, key, tint=None):
        k = (comp, key)
        if k not in self.buckets:
            bm = bmesh.new()
            bm.faces.layers.float_vector.new("grain")
            self.buckets[k] = bm
            self.order.append(k)
        if tint is not None:
            self.tints[k] = tint
        return self.buckets[k]

    def emit(self, comp, key, geo, m=None, grain=(1, 0, 0), tint=None):
        bm = self.bucket(comp, key, tint)
        layer = bm.faces.layers.float_vector["grain"]
        verts, faces = geo
        rot = m.to_3x3() if m is not None else None
        bv = [bm.verts.new(m @ Vector(v) if m is not None else Vector(v)) for v in verts]
        g = Vector(grain)
        if rot is not None:
            g = (rot @ g).normalized()
        for face in faces:
            try:
                made = bm.faces.new([bv[i] for i in face])
            except ValueError:
                continue
            made[layer] = g

    def box(self, comp, key, at, size, rz=0.0, grain=None, tint=None, m=None):
        if grain is None:
            grain = [(1, 0, 0), (0, 1, 0), (0, 0, 1)][max(range(3), key=lambda i: size[i])]
        mm = place(at[0], at[1], at[2], rz)
        self.emit(comp, key, box_geo(*size), (m @ mm) if m is not None else mm, grain, tint)

    def prism(self, comp, key, pts, z0, z1, m=None, grain=(1, 0, 0), tint=None):
        self.emit(comp, key, prism_geo(pts, z0, z1), m, grain, tint)

    def lathe(self, comp, key, profile, m, segs=48, grain=(1, 0, 0), tint=None):
        self.emit(comp, key, lathe_geo(profile, segs), m, grain, tint)

    def disc(self, comp, key, r, z0, z1, m, segs=40, tint=None):
        self.lathe(comp, key, [(0, z0), (r, z0), (r, z1), (0, z1)], m, segs, tint=tint)

    def tube(self, comp, key, pts, r, segs=8, tint=None):
        self.emit(comp, key, tube_geo(pts, r, segs), None, (0, 1, 0), tint)

    def dome(self, comp, key, r, h, m, segs=24, tint=None):
        prof = [(0, 0.0)] + [(r * math.cos(t * math.pi / 12), h * math.sin(t * math.pi / 12)) for t in range(7)] + [(0, h)]
        self.lathe(comp, key, prof, m, segs, tint=tint)



def section_loop(cx, a, b, n=20):
    """An ellipse in the YZ plane at x = cx: half-width a across Z, half-height b up Y."""
    return [(cx, b * math.sin(TAU * k / n) + b, a * math.cos(TAU * k / n)) for k in range(n)]


def loft_geo(rings, cap_start=True, cap_end=True):
    v, f = [], []
    n = len(rings[0])
    for ring in rings:
        v += ring
    for i in range(len(rings) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            f.append((a, b, b + n, a + n))
    if cap_start:
        f.append(tuple(range(n - 1, -1, -1)))
    if cap_end:
        f.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    return v, f


# --------------------------------------------------------------------------
# The toothbrush, lying on its back along X, head at +X, bristles up (+Y).
# Handle: a flat celluloid blade 168 mm long, widest (11 mm) a third of the way
# from the end, narrowing to a 5 mm neck behind the head. Head: 30 x 11 mm, its
# back 4 mm thick. Bristles: three rows of nine tufts, 10 mm proud of the head.
# --------------------------------------------------------------------------
BRUSH_LEN = 0.168
HEAD_LEN = 0.030


def toothbrush():
    a = Asm("toothbrush")
    x0 = -BRUSH_LEN / 2
    # Plan outline of the blade (x, half-width), end to tip.
    plan = [(0.000, 0.0042), (0.006, 0.0052), (0.040, 0.0056), (0.085, 0.0047), (0.112, 0.0029),
            (0.128, 0.0025), (0.136, 0.0036), (0.140, 0.0055), (BRUSH_LEN - 0.003, 0.0055), (BRUSH_LEN, 0.0040)]
    rings = []
    for d, w in plan:
        x = x0 + d
        thick = 0.0042 if d < 0.110 else (0.0036 if d < 0.137 else 0.0040)
        rings.append(section_loop(x, w, thick / 2, 24))
    a.emit("Handle", "porcelain", loft_geo(rings), None, (1, 0, 0))
    # Bristle tufts: rows across Z, columns along X over the head.
    hx0 = x0 + BRUSH_LEN - HEAD_LEN + 0.0028
    for col in range(9):
        for row, z in enumerate((-0.0030, 0.0, 0.0030)):
            x = hx0 + col * 0.0029
            # A packed round tuft, swelling as natural bristle splays, domed at the tip.
            a.lathe("Bristles", "linen", [(0, 0), (0.00125, 0), (0.00150, 0.0068), (0.00135, 0.0078), (0.0008, 0.0083), (0, 0.0084)],
                    Matrix.Translation((x, 0.0040, z)) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 12, grain=(0, 0, 1))
    a.extra["grip"] = {"along": [1, 0, 0], "length": BRUSH_LEN, "hold_at": [x0 + 0.045, 0.002, 0.0]}
    return a


# --------------------------------------------------------------------------
# The tube of dental cream, lying flat along X, cap at +X. A soft tin tube 112 mm
# long, round (13 mm radius) at the shoulder, pressed flat to a 40 mm crimp at the
# far end; a short shoulder cone to the threaded neck; a fluted black screw cap.
# --------------------------------------------------------------------------
TUBE_LEN = 0.112


def tooth_tube():
    a = Asm("tooth_tube")
    x_end, x_sh = -0.060, 0.044
    rings = []
    for t in [i / 10 for i in range(11)]:
        x = x_end + (x_sh - x_end) * t
        # From the flat crimp (wide, thin) to the round shoulder.
        half_w = 0.020 * (1 - t) + 0.0130 * t
        half_h = 0.0016 * (1 - t) ** 1.6 + 0.0130 * (1 - (1 - t) ** 1.6)
        rings.append(section_loop(x, half_w, half_h, 28))
    # Shoulder cone to the neck.
    for x, r in [(x_sh + 0.006, 0.0115), (x_sh + 0.011, 0.0062), (x_sh + 0.013, 0.0046)]:
        rings.append([(x, r * math.sin(TAU * k / 28) + 0.0130, r * math.cos(TAU * k / 28)) for k in range(28)])
    a.emit("Body", "nickel_plated", loft_geo(rings), None, (1, 0, 0))
    # The folded crimp: a flat band across the pressed end.
    a.box("Body", "nickel_plated", (x_end - 0.004, 0.0016, 0.0), (0.008, 0.0012, 0.0404), grain=(0, 0, 1))
    # Fluted screw cap on the neck, axis along X.
    cap_x = x_sh + 0.013
    for k in range(24):
        ang = TAU * k / 24
        y, z = 0.0130 + math.sin(ang) * 0.0059, math.cos(ang) * 0.0059
        a.box("Cap", "bakelite_black", (cap_x + 0.0052, y, z), (0.0096, 0.0009, 0.0009), grain=(1, 0, 0))
    a.lathe("Cap", "bakelite_black", [(0, 0), (0.0058, 0), (0.0058, 0.011), (0, 0.011)],
            Matrix.Translation((cap_x, 0.0130, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), 24)
    a.extra["grip"] = {"along": [1, 0, 0], "length": TUBE_LEN + 0.011, "hold_at": [0.0, 0.010, 0.0]}
    return a


# --------------------------------------------------------------------------
# Review only (never exported): the sleeping-pill bottle as the medicine-cabinet
# family will build it (medicine_cabinets_geometry.kept: a closed glass bottle with
# a seated bakelite stopper), so its size can be judged beside the brush and tube.
# The real item is built by build_medicine_cabinets.py as MedicineItem_sleeping_pills.
# --------------------------------------------------------------------------
PILL_W, PILL_H = 0.026, 0.058


def pill_bottle_preview():
    a = Asm("pill_bottle_preview")
    r, h = PILL_W * 0.5, PILL_H
    neck = r * 0.53
    up = Matrix.Rotation(-math.pi / 2, 4, "X")
    a.lathe("Bottle", "bottle", [(0, .001), (r * .72, .001), (r * .85, 0), (r * .94, 0), (r, .002), (r, h * .66), (r * .94, h * .72),
                                 (neck, h * .82), (neck, h * .93), (0, h * .93)], up, 40)
    a.lathe("Stopper", "bakelite", [(0, h * .90), (neck, h * .90), (neck * 1.10, h * .915), (neck * 1.10, h * .98), (neck * .95, h * 1.0), (0, h * 1.0)], up, 40)
    return a


BUILDERS = [toothbrush, tooth_tube]
REVIEW_ONLY = [pill_bottle_preview]


def to_blender(v):
    return Vector((v[0], -v[2], v[1]))


_preview = {}


def preview_material(key, tint):
    name = "%s|%s" % (key, tint or "")
    if name not in _preview:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*PREVIEW[key], 1)
        b.inputs["Roughness"].default_value = 0.3 if key in ("nickel_plated", "porcelain", "bakelite_black", "bakelite") else 0.7
        b.inputs["Metallic"].default_value = 1.0 if key == "nickel_plated" else 0.0
        if key == "bottle":
            b.inputs["Transmission Weight"].default_value = 0.6
            b.inputs["Roughness"].default_value = 0.08
        _preview[name] = m
    return _preview[name]


def finalize(asm, origin):
    empty = bpy.data.objects.new("BR_" + asm.name, None)
    empty.location = origin
    bpy.context.collection.objects.link(empty)
    rows, objs, lo, hi, tris_total = [], [], Vector((1e9,) * 3), Vector((-1e9,) * 3), 0
    for comp, key in asm.order:
        bm = asm.buckets[(comp, key)]
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        grain = bm.faces.layers.float_vector["grain"]
        uv = bm.loops.layers.uv.new("UVMap")
        for fc in bm.faces:
            n = fc.normal
            g = Vector(fc[grain])
            if g.length < 0.5 or abs(n.dot(g)) > 0.92:
                g = min((Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))), key=lambda ax: abs(n.dot(ax)))
            u = (g - n * n.dot(g)).normalized()
            v = n.cross(u)
            for loop in fc.loops:
                loop[uv].uv = (loop.vert.co.dot(u), loop.vert.co.dot(v))
            fc.smooth = True
        for e in bm.edges:
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) < math.radians(38)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        dead = [fc for fc in bm.faces if fc.calc_area() < 1e-11]
        if dead:
            bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
        pivot = Vector(asm.pivots.get(comp, (0, 0, 0))) if comp in MOVING else Vector((0, 0, 0))
        for v in bm.verts:
            lo = Vector([min(lo[i], v.co[i]) for i in range(3)])
            hi = Vector([max(hi[i], v.co[i]) for i in range(3)])
            v.co = to_blender(v.co - pivot)
        name = "BR_%s__%s_ON_%s" % (asm.name, comp, key)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        tris = len(bm.faces)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        obj.parent = empty
        obj.location = to_blender(pivot)
        tint = asm.tints.get((comp, key))
        mesh.materials.append(preview_material(key, tint))
        bpy.context.collection.objects.link(obj)
        objs.append(obj)
        tris_total += tris
        row = {"name": name, "component": comp, "material": key, "moving": comp in MOVING}
        if tint:
            row["tint"] = tint
        rows.append(row)
    spec = {"root": empty.name, "parts": rows, "labels": asm.labels}
    report = {"bounds": [[round(c, 4) for c in lo], [round(c, 4) for c in hi]], "triangles": tris_total}
    spec.update(asm.extra)
    spec["_report"] = report
    return empty, objs, spec



def render_reviews(empties):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.50, 0.47, 0.43, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    shelf = bpy.data.materials.new("review_opal_shelf")
    shelf.use_nodes = True
    shelf.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.80, 0.80, 0.76, 1)
    shelf.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.25
    made = []
    bpy.ops.mesh.primitive_plane_add(size=1)
    p = bpy.context.object
    p.scale = (0.30, 0.16, 1)
    p.location = (0.0, 0.0, -0.0002)
    p.data.materials.append(shelf)
    made.append(p)
    bpy.ops.object.light_add(type="AREA", location=(0.25, -0.45, 0.55))
    key = bpy.context.object
    key.data.energy = 18.0
    key.data.size = 0.6
    key.rotation_euler = (math.radians(45), 0, math.radians(25))
    made.append(key)
    bpy.ops.object.light_add(type="POINT", location=(-0.3, 0.3, 0.3))
    rim = bpy.context.object
    rim.data.energy = 3.0
    made.append(rim)
    bpy.ops.object.camera_add()
    cam = bpy.context.object
    scene.camera = cam
    cam.data.lens = 70
    cam.data.clip_start = 0.002
    made.append(cam)
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1000
    (OUT / "review").mkdir(exist_ok=True)

    def look(name, eye, target):
        cam.location = eye
        d = Vector(target) - Vector(eye)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(OUT / "review" / (name + ".png"))
        bpy.ops.render.render(write_still=True)

    # Lay the three side by side as they would sit on the shelf.
    brush, tube, bottle = empties
    brush.location, tube.location, bottle.location = (0.0, -0.035, 0.0), (-0.02, 0.035, 0.0), (0.10, 0.035, 0.0)
    bpy.context.view_layer.update()
    look("together", (0.05, -0.36, 0.22), (0.02, 0.0, 0.012))
    look("toothbrush_head", (0.125, -0.12, 0.07), (0.068, -0.035, 0.008))
    look("tube_cap", (0.11, -0.07, 0.075), (0.045, 0.035, 0.012))
    look("top_down", (0.02, -0.001, 0.42), (0.02, 0.0, 0.0))
    for o in made:
        bpy.data.objects.remove(o)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    empties, parts, props, review = [], [], {}, []
    for i, build in enumerate(BUILDERS + REVIEW_ONLY):
        asm = build()
        empty, objs, spec = finalize(asm, Vector((i * 0.5, 0.0, 0.0)))
        empties.append(empty)
        if build in REVIEW_ONLY:
            review += [empty] + objs
            continue
        parts += objs
        props[asm.name] = spec
    bpy.context.view_layer.update()
    render_reviews(empties)
    for o in review:
        bpy.data.objects.remove(o)
    for i, e in enumerate(empties[:len(BUILDERS)]):
        e.location = (i * 0.5, 0.0, 0.0)
    blend = WRITE_ROOT / "art/blender/bath_routine_props.blend"
    blend.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), check_existing=False)
    bpy.ops.object.select_all(action="DESELECT")
    for o in empties[:len(BUILDERS)] + parts:
        o.select_set(True)
    asset = WRITE_ROOT / "game/assets/props/bath_routine_props.glb"
    asset.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(asset), export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_normals=True, export_tangents=True, export_texcoords=True,
                              export_materials="EXPORT", export_animations=False, export_cameras=False,
                              export_lights=False)
    reports = {name: spec.pop("_report") for name, spec in props.items()}
    # The runtime reads only each root and its parts' names and materials; the
    # rest of the build spec stays in the build (the reader gate holds new data
    # to fields a production reader consumes).
    props = {name: {"root": spec["root"],
                    "parts": [{"name": p["name"], "material": p["material"]} for p in spec["parts"]]}
             for name, spec in props.items()}
    data = {"schema_version": 1, "asset": "res://assets/props/bath_routine_props.glb", "props": props}
    out = WRITE_ROOT / "game/data/orison_v2/bath_routine_props.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    for name, s in props.items():
        print("[BATH ROUTINE PROPS] %-12s %2d parts %5d tris bounds %s" % (s["root"], len(s["parts"]), reports[name]["triangles"], reports[name]["bounds"]))


main()
