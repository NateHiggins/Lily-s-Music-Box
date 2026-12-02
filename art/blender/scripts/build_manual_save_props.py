"""The two manual-save props in 4B, authored in Blender (order w1f8b8a77ed18).

Lily's rulings (2026-12-01):
  manual_save_bed_part_20261201: a wind-up alarm clock on the nightstand; turn
    its key one full turn, "set for morning".
  manual_save_desk_part_20261201: a day ledger with a rubber date stamp; press
    the stamp onto the page.

What is built here is what is seen and what moves: a twin-bell alarm clock
whose winding key is its own part on the drum axis, and an open day ledger
with a press-down dater standing on its right-hand page, whose plunger (knob,
stem, carrier and rubber die) is its own part on one vertical axis. The save,
the slips and the grip limits belong to the runtime.

No numerals or letters are modelled or textured (RUL-008): the builder writes
where each Label3D numeral and the ledger's date go, and the runtime letters
them. Surfaces are catalogue keys only; the runtime binds their registered PBR
maps (RUL-012). UVs are metres along each stock's grain.

Frame (Godot axes): +X right, +Y up, +Z toward the viewer. Each assembly's
origin is the centre of its footprint on the supporting surface (y = 0); the
clock's dial faces +Z, the ledger's spine runs along Z. Blender is Z-up; the
builder works in this frame and converts once. Deterministic.

  blender -b --python-exit-code 1 -P art/blender/scripts/build_manual_save_props.py -- <review_dir>
Writes game/assets/props/manual_save_props.glb, art/blender/manual_save_props.blend,
game/data/orison_v2/manual_save_props.json and review renders under <review_dir>.
MANUAL_SAVE_ROOT overrides where those three files are written (staging).
"""
import bpy, bmesh, json, math, os, sys
from mathutils import Vector, Matrix
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / "game/project.godot").is_file()) \
    if not os.environ.get("MANUAL_SAVE_REPO") else Path(os.environ["MANUAL_SAVE_REPO"])
WRITE_ROOT = Path(os.environ.get("MANUAL_SAVE_ROOT", str(ROOT)))
OUT = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else WRITE_ROOT / "tmp/manual_save_props"
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
AXY = Matrix.Rotation(-math.pi / 2, 4, "X")  # a lathe's Z axis stood up along +Y
AXX = Matrix.Rotation(math.pi / 2, 4, "Y")   # a lathe's Z axis laid along +X
INK = "1a1612"
FONT_SERIF = "res://assets/fonts/oldstandardtt/OldStandard-Bold.ttf"
FONT_MONO = "res://assets/fonts/courier_prime/CourierPrime-Bold.ttf"
# Review-only colours for the catalogue keys (the runtime binds the real maps).
PREVIEW = {
    "nickel_plated": (0.70, 0.70, 0.67), "brass": (0.72, 0.55, 0.22), "porcelain": (0.92, 0.91, 0.87),
    "bakelite_black": (0.03, 0.028, 0.026), "glassish": (0.8, 0.9, 0.9), "leather_worn": (0.20, 0.12, 0.07),
    "paper": (0.86, 0.82, 0.70), "wood_dark": (0.17, 0.10, 0.055), "rubber_aged": (0.06, 0.06, 0.06),
}
MOVING = ["WindKey", "HourHand", "MinuteHand", "AlarmHand", "Plunger"]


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


# --------------------------------------------------------------------------
# The bedside alarm: a nickel drum on two splayed legs, twin brass bells with
# a hammer between them, a porcelain dial under a bevelled glass. On the back,
# the winding key (WindKey, its own part on the drum axis) and the alarm-set
# key beside it. The key turns about +Z of the clock frame, through the back.
# --------------------------------------------------------------------------
CLOCK_R = 0.055
CLOCK_HD = 0.074          # drum centre above the nightstand top
CLOCK_FRONT = 0.020
CLOCK_BACK = -0.022


def alarm_clock():
    a = Asm("bedside_alarm")
    at = place(0, CLOCK_HD, 0)
    r, f, b = CLOCK_R, CLOCK_FRONT, CLOCK_BACK
    # The drum: a spun nickel can with rolled front and back edges.
    a.lathe("Case", "nickel_plated", [(0, b), (r - 0.004, b), (r - 0.0008, b + 0.0012), (r, b + 0.004), (r, f - 0.004),
                                      (r - 0.0008, f - 0.0012), (r - 0.004, f), (0, f)], at, 64)
    a.lathe("Case", "nickel_plated", [(r - 0.006, b - 0.0015), (r - 0.003, b - 0.0015), (r - 0.003, b), (r - 0.006, b)], at, 64)
    # Dial, bezel and glass.
    a.disc("Dial", "porcelain", r - 0.008, f, f + 0.0010, at, 64, tint="f2ead6")
    a.lathe("Bezel", "nickel_plated", [(r - 0.009, f), (r - 0.001, f), (r - 0.001, f + 0.0030), (r - 0.003, f + 0.0052),
                                       (r - 0.0085, f + 0.0052), (r - 0.0095, f + 0.0030)], at, 64)
    a.disc("Glass", "glassish", r - 0.0088, f + 0.0040, f + 0.0052, at, 48)
    dial_z = f + 0.0010
    for i in range(60):                                                          # minute track, hour marks heavier
        x, y, rz = hour_at(i, 0.0405, 60)
        big = i % 5 == 0
        a.box("DialMarks", "bakelite_black", (x, CLOCK_HD + y, dial_z + 0.0003),
              (0.0026 if big else 0.0008, 0.0060 if big else 0.0030, 0.0006), rz, tint=INK)
    for i, t in ((0, "12"), (3, "3"), (6, "6"), (9, "9")):
        x, y, _ = hour_at(i, 0.0310, 12)
        a.labels.append({"text": t, "at": [round(x, 5), round(CLOCK_HD + y, 5), round(dial_z + 0.0004, 5)],
                         "height": 0.012, "font": FONT_SERIF, "color": INK})
    # Hands: spade hour, lance minute, a thin brass alarm hand under them.
    def hand(comp, key, pts, dz, tint):
        a.pivots[comp] = (0.0, CLOCK_HD, 0.0)
        a.prism(comp, key, [(x, CLOCK_HD + y) for x, y in pts], dial_z + dz, dial_z + dz + 0.0008, grain=(0, 1, 0), tint=tint)
        a.disc(comp, key, 0.0032, dial_z + dz - 0.0003, dial_z + dz + 0.0011, place(0, CLOCK_HD, 0), 16, tint)
    hand("AlarmHand", "brass", [(-0.0007, -0.004), (0.0007, -0.004), (0.0007, 0.026), (0.0020, 0.027), (0.0, 0.031),
                                (-0.0020, 0.027), (-0.0007, 0.026)], 0.0006, None)
    hand("HourHand", "bakelite_black", [(-0.0012, -0.006), (0.0012, -0.006), (0.0012, 0.015), (0.0042, 0.019), (0.0026, 0.023),
                                        (0.0, 0.026), (-0.0026, 0.023), (-0.0042, 0.019), (-0.0012, 0.015)], 0.0016, INK)
    hand("MinuteHand", "bakelite_black", [(-0.0010, -0.007), (0.0010, -0.007), (0.0022, 0.012), (0.0, 0.037),
                                          (-0.0022, 0.012)], 0.0026, INK)
    # Bells: two brass domes on posts, set back so their rims clear the bezel.
    for sx in (-1, 1):
        ang = math.radians(38) * sx
        cx, cy = math.sin(ang) * (r + 0.008), CLOCK_HD + math.cos(ang) * (r + 0.008)
        post_top = (math.sin(ang) * (r + 0.020), CLOCK_HD + math.cos(ang) * (r + 0.020))
        a.tube("Bells", "nickel_plated", [(math.sin(ang) * (r - 0.002), CLOCK_HD + math.cos(ang) * (r - 0.002), -0.001),
                                          (post_top[0], post_top[1], -0.001)], 0.0022, 10)
        tilt = Matrix.Rotation(-ang, 4, "Z")
        m = Matrix.Translation((post_top[0], post_top[1], -0.001)) @ tilt @ AXY
        bell_r, bell_h, th = 0.024, 0.026, 0.0016
        outer = [(bell_r, 0.0), (bell_r * 0.97, bell_h * 0.22), (bell_r * 0.90, bell_h * 0.50), (bell_r * 0.76, bell_h * 0.78),
                 (bell_r * 0.52, bell_h * 0.95), (bell_r * 0.22, bell_h), (0.0, bell_h)]
        inner = [(0.0, bell_h - th), (bell_r * 0.21, bell_h - th), (bell_r * 0.50, bell_h * 0.95 - th),
                 (bell_r * 0.73, bell_h * 0.78 - th), (bell_r * 0.86, bell_h * 0.50 - th * 0.5),
                 (bell_r * 0.92, bell_h * 0.22), (bell_r - th, 0.0)]
        a.lathe("Bells", "brass", list(reversed(outer)) + list(reversed(inner)), m, 40)
        a.dome("Bells", "nickel_plated", 0.0042, 0.0030, m @ Matrix.Translation((0, 0, bell_h - 0.0004)), 16)
    # Hammer between the bells, on a striker rod out of the drum top.
    top = (0.0, CLOCK_HD + r)
    a.tube("Hammer", "nickel_plated", [(0.0, top[1] - 0.003, -0.012), (0.0, top[1] + 0.028, -0.012)], 0.0014, 8)
    a.disc("Hammer", "nickel_plated", 0.0042, -0.0045, 0.0045, place(0.0, top[1] + 0.030, -0.012) @ AXX, 16)
    # Carrying loop over the bells.
    loop = [(math.sin(t) * 0.050, CLOCK_HD + r + 0.014 + math.cos(t) * 0.028, -0.004)
            for t in [math.radians(-80 + 10 * k) for k in range(17)]]
    a.tube("Bells", "nickel_plated", loop, 0.0020, 8)
    # Legs: two splayed wire legs with ball feet, from the drum's lower quarter.
    for sx in (-1, 1):
        ang = math.radians(180 - 42 * sx)
        root = (math.sin(ang) * (r - 0.002), CLOCK_HD + math.cos(ang) * (r - 0.002))
        foot = (sx * 0.050, 0.0045)
        a.tube("Legs", "nickel_plated", [(root[0], root[1], -0.001), ((root[0] + foot[0]) * 0.5, (root[1] + foot[1]) * 0.5, -0.001),
                                         (foot[0], foot[1] + 0.002, -0.001)], 0.0025, 10)
        a.dome("Legs", "nickel_plated", 0.0048, 0.0060, place(foot[0], 0.0, -0.001) @ AXY, 16)
    # Back: the alarm-set key (still) and the winding key (moving, on the axis).
    a.disc("Case", "nickel_plated", 0.0090, b - 0.0012, b, place(0.0, CLOCK_HD, 0), 24)
    a.disc("BackKeys", "brass", 0.0028, b - 0.008, b - 0.001, place(0.026, CLOCK_HD + 0.018, 0), 12)
    a.box("BackKeys", "brass", (0.026, CLOCK_HD + 0.018, b - 0.0095), (0.016, 0.0055, 0.0022), 0.0, (1, 0, 0))
    key_z = b - 0.0012
    a.pivots["WindKey"] = (0.0, CLOCK_HD, key_z)
    kx, ky = 0.0, CLOCK_HD
    a.disc("WindKey", "brass", 0.0034, key_z - 0.010, key_z, place(kx, ky, 0), 16)              # square-bore stem
    a.disc("WindKey", "brass", 0.0055, key_z - 0.0115, key_z - 0.0095, place(kx, ky, 0), 20)     # collar
    wing = [(-0.0035, 0.0), (0.0035, 0.0), (0.0060, 0.0060), (0.0105, 0.0105), (0.0110, 0.0150), (0.0080, 0.0175),
            (0.0030, 0.0165), (-0.0030, 0.0165), (-0.0080, 0.0175), (-0.0110, 0.0150), (-0.0105, 0.0105), (-0.0060, 0.0060)]
    a.prism("WindKey", "brass", [(kx + x, ky - 0.002 + y) for x, y in wing], key_z - 0.0128, key_z - 0.0102, grain=(1, 0, 0))
    a.prism("WindKey", "brass", [(kx - x, ky + 0.002 - y) for x, y in wing], key_z - 0.0128, key_z - 0.0102, grain=(1, 0, 0))
    a.extra = {}
    return a


# --------------------------------------------------------------------------
# The day ledger, open on the desk, and the dater standing on its right page.
# Ledger: two leather boards on a rounded spine, two page blocks curving up to
# the gutter. Dater: a nickel frame (base ring round the die window, two posts,
# a top bridge) and the Plunger: a turned wooden knob on a stem through the
# bridge, the die carrier and the rubber die. Pressing the knob lowers the
# plunger PLUNGER_TRAVEL until the die meets the page.
# --------------------------------------------------------------------------
LEDGER_W, LEDGER_D = 0.180, 0.150     # one page block (x) and the depth along the spine (z):
                                      # an oblong day-book, to lie on the 16 cm strip in front of
                                      # the 4B terminal (measured 2026-12-01)
BOARD = 0.0035
PAGE_LOW, PAGE_HIGH = 0.012, 0.020     # page-block top at the fore-edge and at the gutter
DATER_AT = (0.105, 0.0)               # the dater's footprint centre on the right page (x, z)
PLUNGER_TRAVEL = 0.030   # the die rests high enough that the stamped date shows beneath it


def page_top(x):
    """Height of the right page block's top at distance x from the spine."""
    t = max(0.0, min(1.0, x / LEDGER_W))
    body = PAGE_LOW + (PAGE_HIGH - PAGE_LOW) * (1.0 - t) ** 1.6
    return BOARD + body * (1.0 - 0.55 * math.exp(-x / 0.014))


def ledger_and_dater():
    a = Asm("day_ledger")
    hw, hd = LEDGER_W, LEDGER_D / 2
    # Boards, a little proud of the page blocks, and the rounded spine beneath the gutter.
    for sx in (-1, 1):
        pts = [(0.002 * sx, 0.0), ((hw + 0.006) * sx, 0.0), ((hw + 0.006) * sx, BOARD), (0.002 * sx, BOARD)]
        a.prism("Boards", "leather_worn", pts if sx > 0 else list(reversed(pts)), -hd - 0.006, hd + 0.006, grain=(1, 0, 0))
    a.lathe("Boards", "leather_worn", [(0.0, -hd - 0.006), (0.006, -hd - 0.006), (0.006, hd + 0.006), (0.0, hd + 0.006)],
            place(0.0, 0.006, 0.0), 24, grain=(0, 0, 1))
    # Corner guards in brass on the four outer corners.
    for sx in (-1, 1):
        for sz in (-1, 1):
            a.box("Corners", "brass", ((hw - 0.008) * sx, BOARD + 0.0006, (hd - 0.008) * sz), (0.018, 0.0012, 0.018), 0.0)
    # Page blocks: the top curves up to the gutter.
    for sx in (-1, 1):
        prof = [(0.0015, BOARD + 0.004), (0.0015, page_top(0.0015))] + [((hw * k / 16.0), page_top(hw * k / 16.0)) for k in range(1, 17)] + [(hw, BOARD)]
        prof = [(x * sx, y) for x, y in prof]
        a.prism("Pages", "paper", prof if sx < 0 else list(reversed(prof)), -hd, hd, grain=(0, 0, 1), tint="efe6cf")
    # Ruled columns on the right page, in geometry: thin ink rules (no figures).
    for k in range(1, 7):
        z = -hd + 0.015 + k * (LEDGER_D - 0.03) / 7.0
        pts = [(0.012 + (hw - 0.03) * s / 10.0, page_top(0.012 + (hw - 0.03) * s / 10.0) + 0.0002) for s in range(11)]
        a.tube("Rules", "bakelite_black", [(x, y, z) for x, y in pts], 0.00025, 4, tint="6f6a60")
    # The date line: where the runtime letters the stamped date (Label3D).
    a.labels.append({"text": "<campaign date>", "at": [round(DATER_AT[0], 5), round(page_top(DATER_AT[0]) + 0.0004, 5),
                                                       round(DATER_AT[1], 5)],
                     "height": 0.0036, "font": FONT_MONO, "color": "6a1f22", "stamped": True})
    # Dater frame, standing on the page at DATER_AT.
    dx, dz = DATER_AT
    base_y = page_top(dx)
    win = 0.044                                                          # die window
    ring = 0.006
    for sx, sz, w, d in ((0, -1, win + 2 * ring, ring), (0, 1, win + 2 * ring, ring), (-1, 0, ring, win), (1, 0, ring, win)):
        cx = dx + sx * (win / 2 + ring / 2)
        cz = dz + sz * (win / 2 + ring / 2)
        a.box("Frame", "nickel_plated", (cx, base_y + 0.0025, cz), (w, 0.005, d), 0.0)
    post_h = 0.078
    for sx in (-1, 1):
        a.tube("Frame", "nickel_plated", [(dx + sx * (win / 2 + ring / 2), base_y + 0.004, dz),
                                          (dx + sx * (win / 2 + ring / 2), base_y + post_h, dz)], 0.0028, 12)
    a.box("Frame", "nickel_plated", (dx, base_y + post_h + 0.002, dz), (win + 2 * ring + 0.004, 0.006, 0.012), 0.0)
    a.disc("Frame", "nickel_plated", 0.0055, -0.0045, 0.0045, place(dx, base_y + post_h + 0.002, dz) @ AXY, 20)
    # The plunger: knob, stem, carrier, band wheels and the rubber die. At rest
    # the die hangs PLUNGER_TRAVEL above the page.
    rest = base_y + PLUNGER_TRAVEL
    a.pivots["Plunger"] = (dx, rest, dz)
    stem_top = base_y + post_h + 0.012 + PLUNGER_TRAVEL     # pressed home, the knob stops above the bridge
    a.disc("Plunger", "nickel_plated", 0.0032, 0.0, stem_top - (rest + 0.016), place(dx, rest + 0.016, dz) @ AXY, 16)
    a.lathe("Plunger", "wood_dark", [(0.0, 0.0), (0.0090, 0.0), (0.0130, 0.006), (0.0145, 0.016), (0.0130, 0.026),
                                     (0.0080, 0.032), (0.0, 0.0335)], place(dx, stem_top, dz) @ AXY, 32, grain=(0, 0, 1))
    a.disc("Plunger", "nickel_plated", 0.0100, 0.0, 0.0030, place(dx, stem_top - 0.0015, dz) @ AXY, 24)   # ferrule
    a.box("Plunger", "nickel_plated", (dx, rest + 0.011, dz), (win - 0.006, 0.010, 0.020), 0.0)        # die carrier
    for k in range(4):                                                    # date band wheels (unlettered)
        a.disc("Plunger", "nickel_plated", 0.0068, -0.0030, 0.0030,
               place(dx - 0.012 + k * 0.008, rest + 0.0075, dz - 0.0105) @ AXX, 16)   # behind the die
    a.box("Plunger", "rubber_aged", (dx, rest + 0.0018, dz), (win - 0.008, 0.0036, 0.014), 0.0)       # the die
    a.extra = {"plunger": {"travel_m": PLUNGER_TRAVEL}}
    return a


BUILDERS = [alarm_clock, ledger_and_dater]


def to_blender(v):
    return Vector((v[0], -v[2], v[1]))


_preview = {}


def preview_material(key, tint):
    name = "%s|%s" % (key, tint or "")
    if name not in _preview:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        col = PREVIEW[key]
        if tint:
            t = [int(tint[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
            col = tuple(c ** 2.2 for c in t)
        b.inputs["Base Color"].default_value = (*col, 1)
        b.inputs["Roughness"].default_value = 0.3 if key in ("brass", "nickel_plated", "porcelain") else 0.65
        b.inputs["Metallic"].default_value = 1.0 if key in ("brass", "nickel_plated") else 0.0
        if key == "glassish":
            b.inputs["Transmission Weight"].default_value = 1.0
            b.inputs["Roughness"].default_value = 0.02
        _preview[name] = m
    return _preview[name]


def finalize(asm, origin):
    empty = bpy.data.objects.new("MS_" + asm.name, None)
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
        name = "MS_%s__%s_ON_%s" % (asm.name, comp, key)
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


def review_text(empty, spec):
    """Review-only stand-ins for the runtime's Label3D lettering (never exported)."""
    out = []
    for lab in spec["labels"]:
        curve = bpy.data.curves.new("txt", "FONT")
        curve.font = bpy.data.fonts.load(str(ROOT / "game" / lab["font"].replace("res://", "")), check_existing=True)
        curve.body = "10 NOV 1928" if lab.get("stamped") else lab["text"]
        curve.align_x, curve.align_y = "CENTER", "CENTER"
        curve.size = lab["height"] * 1.25
        o = bpy.data.objects.new("ReviewText", curve)
        o.parent = empty
        o.location = to_blender(lab["at"])
        o.rotation_euler = (0, 0, 0) if lab.get("stamped") else (math.pi / 2, 0, 0)
        mname = "review_ink_" + lab["color"]
        m = bpy.data.materials.get(mname) or bpy.data.materials.new(mname)
        c = [int(lab["color"][i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
        m.diffuse_color = (*[x ** 2.2 for x in c], 1)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[x ** 2.2 for x in c], 1)
        curve.materials.append(m)
        bpy.context.collection.objects.link(o)
        out.append(o)
    return out


def render_reviews(empties, specs, posed):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.50, 0.47, 0.43, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    top = bpy.data.materials.new("review_top")
    top.use_nodes = True
    top.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.20, 0.12, 0.07, 1)
    top.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.5
    made = []
    for e in empties:                                                   # a review surface under each
        bpy.ops.mesh.primitive_plane_add(size=1)
        p = bpy.context.object
        p.scale = (0.9, 0.7, 1)
        p.location = (e.location.x, e.location.y, e.location.z - 0.0002)
        p.data.materials.append(top)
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

    c, l = empties[0].location, empties[1].location
    hand_rest = {o.name: o.rotation_euler.copy() for o in empties[0].children}
    for o in empties[0].children:
        for comp, deg in (("HourHand", -305.0), ("MinuteHand", -60.0), ("AlarmHand", -195.0)):
            if "__%s_ON_" % comp in o.name:
                o.rotation_euler.y = math.radians(-deg)
    look("clock_front", (c.x + 0.10, c.y - 0.42, c.z + 0.16), (c.x, c.y, c.z + 0.08))
    look("clock_back", (c.x - 0.16, c.y + 0.40, c.z + 0.14), (c.x, c.y, c.z + 0.07))
    look("ledger_dater", (l.x + 0.05, l.y - 0.55, l.z + 0.42), (l.x + 0.04, l.y, l.z + 0.03))
    look("dater_close", (l.x + 0.30, l.y - 0.22, l.z + 0.17), (l.x + 0.13, l.y + 0.03, l.z + 0.06))
    # The two operated states: key a quarter turned, plunger pressed home.
    rest = {}
    for o, delta in posed:
        rest[o.name] = o.matrix_basis.copy()
        if "WindKey" in o.name:
            o.rotation_euler.y += math.radians(90)
        if "Plunger" in o.name:
            o.location.z -= delta
    look("dater_pressed", (l.x + 0.30, l.y - 0.22, l.z + 0.17), (l.x + 0.13, l.y + 0.03, l.z + 0.06))
    look("clock_back_turned", (c.x - 0.16, c.y + 0.40, c.z + 0.14), (c.x, c.y, c.z + 0.07))
    for o, _ in posed:
        o.matrix_basis = rest[o.name]
    for o in empties[0].children:
        if o.name in hand_rest:
            o.rotation_euler = hand_rest[o.name]
    for o in made:
        bpy.data.objects.remove(o)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    empties, parts, specs, props, texts = [], [], [], {}, []
    for i, build in enumerate(BUILDERS):
        asm = build()
        empty, objs, spec = finalize(asm, Vector((i * 1.0, 0.0, 0.0)))
        empties.append(empty)
        parts += objs
        specs.append(spec)
        props[asm.name] = spec
        texts += review_text(empty, spec)
    bpy.context.view_layer.update()
    posed = [(o, PLUNGER_TRAVEL) for o in parts if o.name.endswith(("__WindKey_ON_brass",)) or "__Plunger_ON_" in o.name]
    render_reviews(empties, specs, posed)
    for t in texts:
        bpy.data.objects.remove(t)
    blend = WRITE_ROOT / "art/blender/manual_save_props.blend"
    blend.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), check_existing=False)
    bpy.ops.object.select_all(action="DESELECT")
    for o in empties + parts:
        o.select_set(True)
    asset = WRITE_ROOT / "game/assets/props/manual_save_props.glb"
    asset.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(asset), export_format="GLB", use_selection=True, export_yup=True,
                              export_apply=True, export_normals=True, export_tangents=True, export_texcoords=True,
                              export_materials="EXPORT", export_animations=False, export_cameras=False,
                              export_lights=False)
    reports = {name: spec.pop("_report") for name, spec in props.items()}
    data = {"schema_version": 1, "asset": "res://assets/props/manual_save_props.glb", "props": props}
    out = WRITE_ROOT / "game/data/orison_v2/manual_save_props.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    for name, s in props.items():
        print("[MANUAL SAVE PROPS] %-18s %2d parts %5d tris bounds %s" % (s["root"], len(s["parts"]), reports[name]["triangles"], reports[name]["bounds"]))


main()
