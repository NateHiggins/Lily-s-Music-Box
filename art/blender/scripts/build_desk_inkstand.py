"""The 4B desk inkstand, authored in Blender (order w0d164fe88837, slice A).

Lily's ruling p4b_desk_after_terminal_20261203: "Centre the day-book, and add
one quiet 1929 desk object (inkwell and blotter)". The desk radio terminal left
4B (prologue_vantry_console_20261202); this is what stands on the freed back of
the desk.

One assembly: a dark wooden pen tray with a stepped top and a pen trough along
its front; a cut-glass inkwell on its left with a brass collar and a hinged
domed lid (Lid, its own part on the hinge axis); a rocker blotter on its right,
green blotting paper clamped round its curved foot under a brass top plate and
a turned knob (Rocker, its own part on the rocking axis); a dip pen lying in
the trough. The lid, the rocker and the pen are their own parts, at their hinge,
rocking contact and balance point; the runtime gives them to the hand
(desk_inkstand_prop.gd).

No letters or numerals are modelled or textured (RUL-008). Surfaces are
catalogue keys only; the runtime binds their registered PBR maps (RUL-012).
UVs are metres along each stock's grain.

Frame (Godot axes): +X right, +Y up, +Z toward the viewer (the pen trough side).
The origin is the centre of the tray's footprint on the desk top (y = 0).
Blender is Z-up; the builder works in this frame and converts once.
Deterministic.

  blender -b --python-exit-code 1 -P art/blender/scripts/build_desk_inkstand.py -- <review_dir>
Writes game/assets/props/desk_inkstand.glb, art/blender/desk_inkstand.blend,
game/data/orison_v2/desk_inkstand.json and review renders under <review_dir>.
INKSTAND_ROOT overrides where those three files are written (staging).
"""
import bpy, bmesh, json, math, os, sys
from mathutils import Vector, Matrix
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / "game/project.godot").is_file())
WRITE_ROOT = Path(os.environ.get("INKSTAND_ROOT", str(ROOT)))
OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else WRITE_ROOT / "tmp/desk_inkstand"
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
AXY = Matrix.Rotation(-math.pi / 2, 4, "X")  # a lathe's Z axis stood up along +Y
AXX = Matrix.Rotation(math.pi / 2, 4, "Y")   # a lathe's Z axis laid along +X
# Review-only colours for the catalogue keys (the runtime binds the real maps).
PREVIEW = {
    "nickel_plated": (0.70, 0.70, 0.67), "brass": (0.72, 0.55, 0.22), "glass_cut": (0.90, 0.95, 0.93),
    "bakelite_black": (0.03, 0.028, 0.026), "paper": (0.86, 0.82, 0.70), "wood_dark": (0.17, 0.10, 0.055),
}
MOVING = ["Lid", "Rocker", "Pen"]
PREFIX = "DI_"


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


# --------------------------------------------------------------------------
# Dimensions (metres). The tray stands on the back half of the 4B desk, clear
# of the centred day-book, the enamel lamp at the front-left corner and the key
# book at the front-right (measured from the desk record 2026-12-03).
# --------------------------------------------------------------------------
TRAY_W, TRAY_D = 0.250, 0.120
SLAB = 0.008                          # lower slab; the trough floor is its top
STEP = 0.006                          # raised back step the well and blotter stand on
STEP_TOP = SLAB + STEP
TROUGH = (0.016, 0.046)               # trough between the step's front and the front lip (z)
LIP = 0.006
BACK_Z = -0.017                       # centre line of the well and the blotter on the step
WELL_X, WELL_S, WELL_H = -0.062, 0.056, 0.044
ROCK_X, ROCK_L, ROCK_W, ROCK_R = 0.058, 0.112, 0.046, 0.110


def inkstand():
    a = Asm("desk_inkstand")
    hw, hd = TRAY_W / 2, TRAY_D / 2
    # Tray: chamfered lower slab, the raised back step and the front lip; the
    # trough between them holds the pen.
    def slab(x0, x1, z0, z1, y0, y1, ch):
        pts = [(z0, y0), (z1, y0), (z1, y1 - ch), (z1 - ch, y1), (z0 + ch, y1), (z0, y1 - ch)]
        a.prism("Tray", "wood_dark", pts, x0, x1, m=Matrix.Rotation(-math.pi / 2, 4, "Y"), grain=(0, 0, 1))
    slab(-hw, hw, -hd, hd, 0.0, SLAB, 0.002)
    slab(-hw + 0.006, hw - 0.006, -hd + 0.006, TROUGH[0], SLAB - 0.0005, STEP_TOP, 0.0018)
    slab(-hw + 0.006, hw - 0.006, TROUGH[1], TROUGH[1] + LIP, SLAB - 0.0005, SLAB + 0.004, 0.0015)
    # Trough ends, so the pen cannot roll out sideways.
    for sx in (-1, 1):
        a.box("Tray", "wood_dark", (sx * (hw - 0.009), SLAB + 0.002, (TROUGH[0] + TROUGH[1]) / 2),
              (0.006, 0.004, TROUGH[1] - TROUGH[0]), 0.0)
    # The inkwell: an eight-sided cut-glass block, long faces bevelled at the
    # corners, a brass collar round its mouth.
    s, c = WELL_S / 2, 0.009
    octa = [(-s + c, -s), (s - c, -s), (s, -s + c), (s, s - c), (s - c, s), (-s + c, s), (-s, s - c), (-s, -s + c)]
    # Build the block standing up: prism in the tray plane (x, z) extruded along y.
    up = Matrix.Rotation(-math.pi / 2, 4, "X")  # local z -> +Y, local y -> -Z
    def stand(x, z):
        return Matrix.Translation((x, 0.0, z)) @ up
    a.prism("Well", "glass_cut", [(x, -y) for x, y in octa], STEP_TOP, STEP_TOP + WELL_H, m=stand(WELL_X, BACK_Z), grain=(0, 1, 0))
    # Cut facets: a bevelled shoulder stepping in to the collar.
    sh = [(x * 0.78, -y * 0.78) for x, y in octa]
    a.emit("Well", "glass_cut", _loft([(x, -y) for x, y in octa], STEP_TOP + WELL_H, sh, STEP_TOP + WELL_H + 0.006),
           stand(WELL_X, BACK_Z), (0, 1, 0))
    top = STEP_TOP + WELL_H + 0.006
    a.lathe("Collar", "brass", [(0.0130, top - 0.001), (0.0175, top - 0.001), (0.0180, top + 0.004), (0.0165, top + 0.006),
                                (0.0130, top + 0.006)], place(WELL_X, 0.0, BACK_Z) @ AXY, 40)
    # Hinge: a knuckle at the back of the collar; the lid turns about +X through it.
    hinge = (WELL_X, top + 0.007, BACK_Z - 0.019)
    a.box("Collar", "brass", (WELL_X, top + 0.003, BACK_Z - 0.0175), (0.012, 0.008, 0.004), 0.0)
    a.disc("Collar", "brass", 0.0024, -0.007, 0.007, place(*hinge) @ AXX, 16)
    a.pivots["Lid"] = hinge
    lid_m = place(WELL_X, 0.0, BACK_Z) @ AXY
    a.lathe("Lid", "brass", [(0.0, top + 0.006), (0.0190, top + 0.006), (0.0192, top + 0.009), (0.0170, top + 0.013),
                             (0.0120, top + 0.0165), (0.0060, top + 0.018), (0.0, top + 0.0185)], lid_m, 40)
    a.lathe("Lid", "brass", [(0.0, top + 0.0180), (0.0036, top + 0.0180), (0.0042, top + 0.022), (0.0030, top + 0.0245),
                             (0.0, top + 0.025)], lid_m, 16)                                  # finial
    a.box("Lid", "brass", (WELL_X, top + 0.0075, BACK_Z + 0.0205), (0.010, 0.0016, 0.006), 0.0)  # thumb tab
    a.box("Lid", "brass", (WELL_X, top + 0.0075, BACK_Z - 0.0175), (0.010, 0.0030, 0.004), 0.0)  # leaf to the knuckle
    # Ink, seen only with the lid lifted.
    a.disc("Ink", "bakelite_black", 0.0128, top - 0.004, top + 0.001, place(WELL_X, 0.0, BACK_Z) @ AXY, 32, tint="0d0f1a")
    # The rocker blotter: a curved wooden foot wrapped in green blotting paper,
    # a brass clamp plate on top and a turned knob. It rests on its lowest
    # point; Rocker pivots about +Z through that point.
    a.pivots["Rocker"] = (ROCK_X, STEP_TOP, BACK_Z)
    hl, hw2 = ROCK_L / 2, ROCK_W / 2
    sag = ROCK_R - math.sqrt(ROCK_R * ROCK_R - hl * hl)
    arc = [(ROCK_X + hl * (k / 12.0), STEP_TOP + 0.0008 + (ROCK_R - math.sqrt(ROCK_R ** 2 - (hl * k / 12.0) ** 2))) for k in range(-12, 13)]
    foot_top = STEP_TOP + 0.0008 + sag + 0.012
    foot = [(x, y + 0.0006) for x, y in arc] + [(ROCK_X + hl, foot_top), (ROCK_X - hl, foot_top)]
    a.prism("Rocker", "wood_dark", list(reversed(foot)), BACK_Z - hw2, BACK_Z + hw2, grain=(1, 0, 0))
    # Paper: a sheet under the arc, its ends turned up the foot and pinched
    # under the plate.
    sheet = [(arc[0][0] - 0.0012, foot_top)] + [(x, y - 0.0006) for x, y in arc] + [(arc[-1][0] + 0.0012, foot_top)]
    inner = [(arc[-1][0], foot_top)] + [(x, y) for x, y in reversed(arc)] + [(arc[0][0], foot_top)]
    a.prism("Rocker", "paper", sheet + inner, BACK_Z - hw2 - 0.0012, BACK_Z + hw2 + 0.0012, grain=(1, 0, 0), tint="6f8f74")
    a.box("Rocker", "brass", (ROCK_X, foot_top + 0.0015, BACK_Z), (ROCK_L + 0.004, 0.003, ROCK_W - 0.004), 0.0, (1, 0, 0))
    a.lathe("Rocker", "brass", [(0.0, 0.0), (0.0055, 0.0), (0.0040, 0.006), (0.0030, 0.011), (0.0, 0.011)],
            place(ROCK_X, foot_top + 0.003, BACK_Z) @ AXY, 20)
    a.lathe("Rocker", "wood_dark", [(0.0, 0.0), (0.0060, 0.0), (0.0110, 0.006), (0.0120, 0.013), (0.0095, 0.020),
                                    (0.0045, 0.024), (0.0, 0.0245)], place(ROCK_X, foot_top + 0.013, BACK_Z) @ AXY, 28,
            grain=(0, 0, 1))
    # The dip pen in the trough: a tapered wooden holder, a brass ferrule and a
    # steel nib, lying along X.
    pz = (TROUGH[0] + TROUGH[1]) / 2
    pr = 0.0045
    py = SLAB + pr
    x0 = -0.095
    a.pivots["Pen"] = (x0 + 0.087, py, pz)                 # its balance point, in the trough
    a.lathe("Pen", "wood_dark", [(0.0, 0.0), (0.0030, 0.0), (0.0044, 0.012), (pr, 0.050), (0.0040, 0.120),
                                 (0.0036, 0.135), (0.0, 0.135)], place(x0, py, pz) @ AXX, 16, grain=(0, 0, 1))
    a.lathe("Pen", "brass", [(0.0, 0.135), (0.0037, 0.135), (0.0036, 0.152), (0.0028, 0.157), (0.0, 0.157)],
            place(x0, py, pz) @ AXX, 16)
    nib = [(0.0, -0.0024), (0.016, -0.0004), (0.019, 0.0), (0.016, 0.0004), (0.0, 0.0024)]
    a.prism("Pen", "nickel_plated", [(x0 + 0.155 + x, z) for x, z in nib], -0.0003, 0.0003,
            m=Matrix.Translation((0, py, pz)) @ Matrix.Rotation(math.pi / 2, 4, "X"), grain=(1, 0, 0))
    a.extra = {"rocker": {"radius_m": ROCK_R}}
    return a


def _loft(lo, y0, hi, y1):
    n = len(lo)
    v = [(x, y, y0) for x, y in lo] + [(x, y, y1) for x, y in hi]
    f = [tuple(range(2 * n - 1, n - 1, -1))]
    return v, f + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]


BUILDERS = [inkstand]


def to_blender(v):
    return Vector((v[0], -v[2], v[1]))


_preview = {}


def preview_material(key, tint):
    name = "%s|%s" % (key, tint or "")
    if name not in _preview:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        col = tuple(c ** 2.2 for c in PREVIEW[key])
        if tint:
            t = [int(tint[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
            col = tuple(c ** 2.2 for c in t)
        b.inputs["Base Color"].default_value = (*col, 1)
        b.inputs["Roughness"].default_value = 0.3 if key in ("brass", "nickel_plated") else 0.65
        b.inputs["Metallic"].default_value = 1.0 if key in ("brass", "nickel_plated") else 0.0
        if key == "glass_cut":
            b.inputs["Transmission Weight"].default_value = 1.0
            b.inputs["Roughness"].default_value = 0.02
        _preview[name] = m
    return _preview[name]


def finalize(asm, origin):
    empty = bpy.data.objects.new(PREFIX + asm.name, None)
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
        name = PREFIX + "%s__%s_ON_%s" % (asm.name, comp, key)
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



# Where it stands on the 4B desk (desk-local, Godot frame), for the review
# context only; the runtime owns the mount. The desk top is 0.58 m deep (x, the
# operator stands at -x) by 1.25 m wide (z), 0.75 m high.
DESK_AT = (0.19, 0.75, 0.35)
DESK_YAW = -math.pi / 2               # pen trough toward the operator, like the day-book


def review_material(name, rgb, rough=0.6, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def desk_context():
    """Review-only stand-ins: the desk top, the day-book from its own GLB at its
    mount, and grey blocks where the lamp and the key book stand. Never exported."""
    made = []
    def godot(p):
        return to_blender(p)
    bpy.ops.mesh.primitive_cube_add(size=1)
    top = bpy.context.object
    top.scale = (0.58, 1.25, 0.03)
    top.location = godot((0.0, 0.735, 0.0))
    top.data.materials.append(review_material("review_desk", (0.16, 0.09, 0.05), 0.45))
    made.append(top)
    glb = ROOT / "game/assets/props/manual_save_props.glb"
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    imported = [o for o in bpy.data.objects if o not in before]
    ledger = next(o for o in imported if o.name.startswith("MS_day_ledger") and o.type == "EMPTY")
    keep = {ledger.name} | {c.name for c in ledger.children_recursive}
    for name in [o.name for o in imported if o.name not in keep]:
        bpy.data.objects.remove(bpy.data.objects[name])
    keep = [bpy.data.objects[n] for n in keep]
    ledger.location = godot((-0.02, 0.75, -0.05))
    ledger.rotation_mode = "XYZ"
    ledger.rotation_euler = (0, 0, -math.pi / 2)
    made += keep
    grey = review_material("review_standin", (0.35, 0.35, 0.35), 0.8)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=0.02)        # lamp base stand-in
    o = bpy.context.object; o.location = godot((-0.2, 0.76, -0.51)); o.data.materials.append(grey); made.append(o)
    bpy.ops.mesh.primitive_cone_add(radius1=0.08, radius2=0.02, depth=0.12)  # lamp shade stand-in
    o = bpy.context.object; o.location = godot((-0.2, 1.10, -0.51)); o.data.materials.append(grey); made.append(o)
    bpy.ops.mesh.primitive_cube_add(size=1)                              # key book stand-in
    o = bpy.context.object; o.scale = (0.15, 0.21, 0.03); o.location = godot((-0.19, 0.767, 0.475))
    o.data.materials.append(review_material("review_keybook", (0.03, 0.03, 0.03), 0.7)); made.append(o)
    return made


def render_reviews(empty):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.50, 0.47, 0.43, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    made = []
    bpy.ops.mesh.primitive_plane_add(size=1)
    p = bpy.context.object
    p.scale = (0.6, 0.45, 1)
    p.location = (empty.location.x, empty.location.y, empty.location.z - 0.0002)
    p.data.materials.append(review_material("review_top", (0.20, 0.12, 0.07), 0.5))
    made.append(p)
    bpy.ops.object.light_add(type="AREA", location=(0.6, -1.2, 1.2))
    key = bpy.context.object
    key.data.energy = 70.0
    key.data.size = 1.0
    key.rotation_euler = (math.radians(50), 0, math.radians(22))
    made.append(key)
    bpy.ops.object.light_add(type="POINT", location=(-0.6, 0.6, 0.6))
    rim = bpy.context.object
    rim.data.energy = 8.0
    made.append(rim)
    bpy.ops.object.camera_add()
    cam = bpy.context.object
    scene.camera = cam
    cam.data.lens = 60
    made.append(cam)
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1200
    (OUT / "review").mkdir(exist_ok=True)

    def look(name, eye, target):
        cam.location = eye
        d = Vector(target) - Vector(eye)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(OUT / "review" / (name + ".png"))
        bpy.ops.render.render(write_still=True)

    e = empty.location
    # Godot +Z (the trough, toward the operator) is Blender -Y.
    look("inkstand_front", (e.x + 0.12, e.y - 0.48, e.z + 0.26), (e.x, e.y, e.z + 0.03))
    look("inkstand_back", (e.x - 0.20, e.y + 0.42, e.z + 0.22), (e.x, e.y, e.z + 0.03))
    look("well_close", (e.x - 0.10, e.y - 0.17, e.z + 0.13), (e.x - 0.062, e.y + 0.017, e.z + 0.05))
    posed = {}
    for o in empty.children:
        posed[o.name] = o.matrix_basis.copy()
        if "__Lid_ON_" in o.name:
            o.rotation_euler.x -= math.radians(80)          # lifted back on its hinge
        if "__Rocker_ON_" in o.name:
            o.rotation_euler.y += math.radians(12)          # rocked toward +X
    look("lid_open_rocked", (e.x - 0.10, e.y - 0.30, e.z + 0.22), (e.x, e.y + 0.01, e.z + 0.04))
    for o in empty.children:
        o.matrix_basis = posed[o.name]
    for o in made:
        bpy.data.objects.remove(o)
    # Context: on the 4B desk with the day-book at its mount.
    empty.location = to_blender(DESK_AT)
    empty.rotation_euler = (0, 0, DESK_YAW)
    ctx = desk_context()
    bpy.ops.object.light_add(type="AREA", location=(-1.0, -0.3, 2.2))
    k2 = bpy.context.object; k2.data.energy = 120.0; k2.data.size = 1.5
    ctx.append(k2)
    bpy.ops.object.camera_add()
    cam = bpy.context.object
    scene.camera = cam
    cam.data.lens = 35
    ctx.append(cam)
    # The operator's standing eye: the stance is 0.85 m in front of the desk centre (-x), 1.6 m.
    look("desk_operator_view", to_blender((-0.85, 1.60, 0.0)), to_blender((0.05, 0.75, 0.05)))
    look("desk_top_down", to_blender((0.0, 2.2, 0.0)) + Vector((0, 0.0001, 0)), to_blender((0.0, 0.75, 0.0)))
    for o in ctx:
        try:
            bpy.data.objects.remove(o)
        except ReferenceError:
            pass
    empty.location = (0, 0, 0)
    empty.rotation_euler = (0, 0, 0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    asm = inkstand()
    empty, parts, spec = finalize(asm, Vector((0.0, 0.0, 0.0)))
    bpy.context.view_layer.update()
    render_reviews(empty)
    blend = WRITE_ROOT / "art/blender/desk_inkstand.blend"
    blend.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), check_existing=False)
    bpy.ops.object.select_all(action="DESELECT")
    for o in [empty] + parts:
        o.select_set(True)
    asset = WRITE_ROOT / "game/assets/props/desk_inkstand.glb"
    asset.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(asset), export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_normals=True, export_tangents=True, export_texcoords=True,
                              export_materials="EXPORT", export_animations=False, export_cameras=False,
                              export_lights=False)
    report = spec.pop("_report")
    spec.pop("labels")                                   # nothing is lettered here
    data = {"schema_version": 1, "asset": "res://assets/props/desk_inkstand.glb", "props": {asm.name: spec}}
    out = WRITE_ROOT / "game/data/orison_v2/desk_inkstand.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("[DESK INKSTAND] %s %d parts %d tris bounds %s" % (spec["root"], len(spec["parts"]), report["triangles"], report["bounds"]))


main()
