"""Cut and embellish the three stage bodices in rest-space metres.

The lower pattern is measured by horizontal sections of the clothed figure's
support mesh. Upright sections over the shoulders carry the same bind weights.
All the ornament sits on the pattern, including under animation.
"""

import numpy as np

PI = np.pi
WAIST = {"adela_voss": 1.01, "lily": .903, "stacy": .957}
# Upper chest origin, shoulder mark, torso centre, shoulder centre (metres)
BLOCK = {
    "adela_voss": (1.17, .086, .041, .013),
    "lily": (1.046, .082, .034, .012),
    "stacy": (1.099, .110, .043, .012),
}


def cross(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def lerp(a, b, f):
    return a + (b - a) * np.asarray(f)[..., None]


class Sections:
    """Nearest exit from an interior centre in each cutting plane."""

    def __init__(self, read):
        points, faces, joints, weights = [], [], [], []
        offset = 0
        for key in ("Skin_chest", "Skin_trunk", "Skin_arms", "Skin_head", "Skin_hips"):
            p, _, _, j, w, f = read(key)
            # Ignore the extremities. Keep the whole local shoulder cap.
            selected = (np.abs(p[:, 0]) < .245) & (p[:, 1] < 1.41) & (p[:, 1] > .78)
            faces.append(f[selected[f].any(axis=1)] + offset)
            offset += len(p)
            points.append(p)
            weights.append(w)
            joints.append(j)
        tri = np.vstack(faces)
        j, w = np.vstack(joints), np.vstack(weights)
        self.joints = np.unique(j[tri][w[tri] > 0])
        dense = np.zeros((len(j), len(self.joints)))
        rows, k = np.nonzero(w)
        used = np.isin(j[rows, k], self.joints)
        rows, k = rows[used], k[used]
        np.add.at(dense, (rows, np.searchsorted(self.joints, j[rows, k])), w[rows, k])
        self.data = np.column_stack((np.vstack(points), dense))[tri]

    def sweep(self, planes, angles, axis, origin):
        directions = np.stack((np.sin(angles), np.cos(angles)), axis=1)[:, None, :]
        coords = self.data[:, :, axis]
        other = 1 - axis
        indices = np.argsort(coords, axis=1)
        chart = []
        for level in planes:
            ids = np.flatnonzero((coords.min(1) <= level) & (coords.max(1) > level))
            a, b, c = self.data[ids[:, None], indices[ids]].transpose(1, 0, 2)
            ab = level < b[:, axis]
            d = np.where(ab[:, None], a, b)
            e = np.where(ab[:, None], b, c)
            p = lerp(a, c, (level - a[:, axis]) / (c[:, axis] - a[:, axis]))
            q = lerp(d, e, (level - d[:, axis]) / (e[:, axis] - d[:, axis]))
            v = p[:, [other, 2]] - origin
            edge = q[:, [other, 2]] - p[:, [other, 2]]
            with np.errstate(invalid="ignore", divide="ignore"):
                det = cross(directions, edge)
                dist = cross(v, edge) / det
                f = cross(v, directions) / det
            hit = (dist > .0001) & (f >= -1e-5) & (f <= 1.00001)
            ids = np.flatnonzero(hit.any(1))
            nearest = np.argmin(np.where(hit, dist, np.inf), axis=1)
            index = nearest[ids]
            row = lerp(p[index], q[index], f[ids, index].clip(0, 1))
            values = np.column_stack((dist[ids, index], row[:, 3:]))
            if len(ids) != len(angles):
                # Tiny seam holes at the partitions are joined in chart space.
                values = np.column_stack([
                    np.interp(np.arange(len(angles)), ids, v) for v in values.T
                ])
            chart.append(values)
        return np.stack(chart)


def smooth(a, rounds, axis=0):
    for _ in range(rounds):
        x = np.moveaxis(a, axis, 0)
        x[1:-1] = (x[2:] + 2 * x[1:-1] + x[:-2]) * .25


def rise(low, high, a):
    f = np.clip((a - low) / (high - low), 0., 1.)
    return f * f * (3 - 2 * f)


class Chart:
    def __init__(self, sec, planes, angles, axis, origin):
        self.axis = axis
        self.origin = origin
        self.planes = planes
        self.angles = angles
        a = sec.sweep(planes, angles, axis, origin)
        self.data = a
        # Fair the seam without shrinking through the supporting figure.
        radii = a[..., 0].copy()
        smooth(a, 3)
        smooth(a, 2, 1)
        a[..., 0] = np.maximum(a[..., 0], radii)

    def stretch(self, waist, top):
        # Span between darts and continue the tension down to the waist so
        # the silk reads as cloth instead of following every dip in the form.
        a = self.data[..., 0]
        t = self.angles
        front = np.abs(t) <= .66
        peak = (a[:, front] * np.cos(t[front])).max(1)
        bridge = peak[:, None] / np.cos(t[front])
        a[:, front] = np.maximum(a[:, front], bridge)
        mid = np.searchsorted(self.planes, top)
        first = np.searchsorted(self.planes, waist)
        f = np.linspace(0., 1., mid - first + 1)
        chord = lerp(a[first], a[mid], f)
        a[first:mid + 1] = np.maximum(a[first:mid + 1], chord)
        for dim in (0, 1):
            base = a.copy()
            smooth(a, 4, dim)
            a[:] = np.maximum(a, base)

    @staticmethod
    def coordinates(samples, v):
        pos = (v - samples[0]) / (samples[1] - samples[0])
        key = np.floor(pos).astype(int).clip(0, len(samples) - 2)
        return key, (pos - key).clip(0, 1)

    def sample(self, plane, angle, offset):
        h, t, r = np.broadcast_arrays(plane, angle, offset)
        if self.axis == 1:
            t = (t + PI) % (2 * PI) - PI
        i, u = self.coordinates(self.planes, h)
        j, v = self.coordinates(self.angles, t)
        d = self.data
        q = lerp(lerp(d[i, j], d[i, j+1], v), lerp(d[i+1, j], d[i+1, j+1], v), u)
        radius = r + q[..., 0]
        a = self.origin[0] + radius * np.sin(t)
        b = self.origin[1] + radius * np.cos(t)
        xyz = np.stack((a, h, b) if self.axis else (h, a, b), axis=-1)
        return xyz, q[..., 1:]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-10)


def bands(n):
    return np.linspace(0., 1., n)[:, None]


class Bodice:
    def __init__(self, name, read):
        self.name = name
        self.waist = WAIST[name]
        self.top, self.shoulder, z, self.pivot = BLOCK[name]
        self.section = Sections(read)
        self.main = Chart(self.section, np.linspace(self.waist - .063, self.top + .122, 81),
                          np.linspace(-PI, PI, 181), 1, (0, z))
        self.main.stretch(self.waist, self.top)
        self.blocks = {}

    def grid(self, colour, xyz, w):
        rows, cols, _ = xyz.shape
        # Both axes of the unrolled chart are measured in metres.
        u = np.linalg.norm(np.diff(xyz, axis=1), axis=2).mean(0)
        v = np.linalg.norm(np.diff(xyz, axis=0), axis=2).mean(1)
        uv = np.stack(np.meshgrid(np.r_[0., u.cumsum()], np.r_[0., v.cumsum()]), axis=-1)
        normal = unit(np.cross(np.gradient(xyz, axis=1), np.gradient(xyz, axis=0)))
        xyz, normal, uv = xyz.reshape(-1, 3), normal.reshape(-1, 3), uv.reshape(-1, 2)
        w = w.reshape(len(xyz), -1)
        start = np.arange(rows * cols).reshape(rows, cols)[:-1, :-1].reshape(-1, 1)
        tri = (start + np.array([0, 1, cols, 1, cols+1, cols])).reshape(-1, 3)
        self.blocks.setdefault(colour, []).append((xyz, normal, uv, w, tri))

    def bake(self):
        for colour, parts in self.blocks.items():
            points, normals, texture, weights, faces = zip(*parts)
            bases = np.cumsum([0, *map(len, points[:-1])])
            triangles = np.vstack([f + first for first, f in zip(bases, faces)])
            w = np.vstack(weights)
            slots = np.argsort(-w, axis=1)[:, :4]
            selected = np.take_along_axis(w, slots, axis=1)
            selected /= selected.sum(axis=1, keepdims=True)
            yield (colour, np.vstack(points), np.vstack(normals), np.vstack(texture),
                   self.section.joints[slots], selected, triangles)

    def neckline(self, t):
        a = np.abs((t + PI) % (2 * PI) - PI)
        if self.name == "adela_voss":
            f = .050 + .035 * np.sin(np.minimum(a, .8) * 2.) ** 1.2
            back = -.113 + .110 * rise(0., 1.55, PI - a)
            side = rise(.79, 1.50, a)
        elif self.name == "lily":
            f = .066 + .038 * np.sin(t) + .018 * np.sin(2.8 * a)
            back = .005 + .034 * np.sin(t)
            side = rise(.82, 1.44, a)
            back *= 1. - .8 * np.exp(-((a - 1.6) / .47) ** 2)
        else:
            f = .061 + .025 * np.sin(2. * a) ** 2 - .012 * np.cos(6.6 * a)
            back = -.007 - .043 * np.cos(a * 2.) ** 2 * rise(1.9, 3.1, a)
            side = rise(.82, 1.48, a)
        return self.top + (1. - side) * f + side * back

    def silk(self, t, h, extra=0):
        envelope = rise(self.waist, self.waist + .085, h)
        # Smooth warp at the hip, more ease along the moving high edge.
        fluting = np.cos(t * 16. + (h - self.waist) * 4.)
        room = .006 + envelope * (.005 + .0012 * fluting)
        return self.main.sample(h, t, room + extra)

    def trim(self, colour, t, h, width, lift=.002, height=.0015, steps=4):
        # Lay a strip perpendicular to its centreline in the unrolled pattern.
        t, h = np.broadcast_arrays(t, h)
        across = bands(steps) - .5
        dx, dy = .137 * np.gradient(t), np.gradient(h)
        d = across * width / np.hypot(dx, dy)
        raised = lift + height * (1. - 4 * across**2)
        self.grid(colour, *self.silk(t - dy * d / .137, h + dx * d, raised))

    def setting(self, t, h, width, height, colour=4, lift=.005, cuts=8):
        # A cut jewel and a separately sloped setting. Both bend with the garment.
        angle = np.linspace(0., 2 * PI, cuts+1)
        for material, radial, depth in (
            (3, [1., .94, .77], [0., .0012, .0015]),
            (colour, [.78, .61, .32, .16], [.001, .0032, .0045, .0049])
        ):
            r = np.array(radial)[:, None]
            x = t + width * np.cos(angle) * r / .274
            y = h + height * np.sin(angle) * r / 2.
            self.grid(material, *self.silk(x, y, lift + np.array(depth)[:, None]))
        # Cap the table of the jewel with planar UVs, independently of the girdle.
        rim = r[-1, 0]
        dx = .5 * rim * width * np.cos(angle)
        dy = .5 * rim * height * np.sin(angle)
        p, w = self.silk(t + dx/.137, h + dy, lift + depth[-1])
        uv = np.stack((dx, dy), axis=1)
        normal = np.broadcast_to(unit(np.cross(p[1]-p[0], p[2]-p[0])), p.shape)
        fan = np.arange(1, cuts - 1)
        tri = np.column_stack((np.zeros_like(fan), fan, fan+1))
        self.blocks[colour].append((p[:-1], normal[:-1], uv[:-1], w[:-1], tri))

    def shell(self):
        t = np.linspace(-PI, PI, 145)
        hem = self.waist - .060
        y = hem + bands(39) * (self.neckline(t) - hem)
        self.grid(0, *self.silk(t, y))
        self.trim(2, t, self.neckline(t) - .007, .014, .0009)
        self.trim(3, t, self.neckline(t) - .001, .0035, .0025)
        self.trim(3, t, self.neckline(t) - .013, .0019, .0026)

    def strap(self, side, width, start, end, cloth):
        centre = side * self.shoulder
        arc = np.linspace(start, end, 69)[:, None]
        x = np.linspace(centre - .51 * width, centre + .51 * width, 19)
        base = Chart(self.section, x, np.linspace(start, end, 101),
                     0, (self.top, self.pivot))
        # Pin the ends inside the neck binding. The body and the strap overlap.
        arch = np.clip(np.sin((arc - start) * PI / (end - start)), 0., 1.) ** .65
        lift = .0042 + .0025 * arch
        mid = centre + side * .004 * arch
        sweep = width * (1. - .18 * arch)
        self.grid(cloth, *base.sample(mid + sweep * np.linspace(-.5, .5, 9), arc, lift))
        lanes = [-.43, 0, .43] if cloth != 5 else [-.46, -.30, .33, .46]
        for pos in lanes:
            bead = np.linspace(-1., 1., 4)
            height = .0013 + .0007 * (1 - bead**2)
            self.grid(3 if pos else 6, *base.sample(
                mid + sweep * pos + .0013 * bead, arc, lift + height))

    def bones(self, angles):
        f = bands(31)[:, 0]
        for a in angles:
            t = a + np.sin(2. * a) * .144 * (f-1.)
            y = self.waist - .024 + (self.neckline(a) - .013 - self.waist + .024) * f
            self.trim(2, t, y, .009, .001, .0009)
            self.trim(3, t, y, .0018, .0022, .0004, 3)

    def garnet(self):
        # Wrapped satin with three knife folds gathered into a sunburst clasp.
        for side in [-1, 1]:
            self.strap(side, .019, .37, 4.19, 2)
        self.bones([-2.51, -1.96, -1.43, 1.43, 1.96, 2.51])
        t = np.linspace(-1.38, .95, 73)
        s = (t - t[0]) / np.ptp(t)
        f = bands(22)
        upper = self.neckline(t) - .020 - .032 * np.sin(s * PI)**2
        lower = self.waist - .006 + .145 * s**2
        y = lower + f * (upper - lower)
        folds = .0038 * np.sin(PI * f * 3)**2 * (1.2 - .68 * s)
        self.grid(1, *self.silk(t, y, .002 + folds))
        for i in (0., 1/3, 2/3, 1.):
            path = lower + i * (upper - lower)
            self.trim(3 if i in (0., 1.) else 0, t, path, .0035, .003, .001)
        for a in np.linspace(-.76, .76, 17):
            self.setting(a, self.neckline(a) - .007, .006, .006, 6, .003)
        # Sunburst with alternating long and short baguettes.
        cx, cy = .877, self.top + .004
        f = np.linspace(0., 1., 9)
        for k in range(12):
            direction = PI * k / 6
            r = .014 + f * (.023 if k % 2 else .032)
            self.trim(3, cx + r*np.cos(direction)/.14, cy + r*np.sin(direction),
                      .006 - .0048*f, .0075, .001)
        self.setting(cx, cy, .034, .044, 4, .011)
        # On the low back, two strands nest within the binding.
        back = PI + np.linspace(-.91, .91, 61)
        line = self.neckline(back) - .017
        self.trim(3, back, line, .0018, .002)
        for a, y0 in zip(back[::2], line[::2]):
            self.setting(a, y0, .0065, .0065, 6, .003)
        self.setting(PI, line[30] - .015, .014, .022, 4, .004, 4)

    def peacock(self):
        # One shoulder. Angled rays of alternating velvet and brocade flare
        # from a single jet-black keystone, each with a peacock-eye cabochon.
        self.strap(1, .043, .36, 3.29, 5)
        self.bones([-2.78, -2.31, -1.85, -1.42, 1.42, 1.85, 2.31, 2.78])
        f = bands(31)
        edge = np.linspace(-1.32, 1.32, 10)
        cx, cy = -.36, self.waist + .027
        for i, (left, right) in enumerate(zip(edge, edge[1:])):
            a = np.linspace(left, right, 8)
            t = cx + (a - cx) * (.14 + .86 * f)
            y = cy + (self.neckline(a) - .019 - cy) * f
            sheen = .0024 * np.sin(np.linspace(0., PI, len(a)))
            self.grid([2, 1, 0][i % 3], *self.silk(t, y, .002 + sheen))
            mid = (left + right) / 2.
            self.setting(mid, self.neckline(mid) - .042, .019, .032, 4, .006, 4)
        s = f[:, 0]
        for a in edge:
            self.trim(3, cx + (a - cx) * (.14 + .86*s),
                      cy + (self.neckline(a) - .019 - cy)*s, .0017 + .002*s, .0045, .001)
        for side in (-1., 1.):
            t = cx + side * s * 1.4
            self.trim(5, t, cy + s*.046, .022, .006, .001)
            self.trim(3, t, cy + s*.046 + .011, .0026, .007, .0008)
        self.setting(cx, cy + .014, .054, .066, 4, .009, 4)
        self.setting(cx, cy + .014, .022, .029, 6, .014, 4)
        # Reversed chevrons frame the back seam.
        for i in range(3):
            a = np.linspace(-1.07, 1.07, 61)
            y = self.waist + .015 + i*.023 + .044 * np.abs(a)
            self.trim([1, 3, 5][i], PI+a, y, .014 if i != 1 else .004)
        self.setting(PI, self.waist + .04, .022, .026, 4, .006, 4)

    def amethyst(self):
        # A scalloped crystal bib and free-looking bugle fringe cut in
        # graduated lengths. Shared skinning keeps the sweep off the sticks.
        for side in (-1, 1):
            self.strap(side, .026, .26, 3.67, 5)
        self.bones([-2.82, -2.12, -1.53, 1.53, 2.12, 2.82])
        for i in range(3):
            t = np.linspace(-1.11, 1.11, 65)
            y = self.top - .044 + .029*i + .042*np.hypot(np.sin(2.82*t), .22)
            self.trim(2, t, y, .021, .002)
            self.trim(5, t, y, .015, .004)
            self.trim(3, t, y+.008, .0026, .0055, .0009)
            for a, h in zip(t[1::2], y[1::2]):
                self.setting(a, h-.006, .0068, .010, 6 if i == 1 else 4, .006, 6)
        s = np.linspace(0., 1., 9)
        for i, a in enumerate(np.linspace(-1.105, 1.105, 45)):
            height = self.top - .048 + .042*np.hypot(np.sin(2.82*a), .22)
            bottom = self.waist + .012 + .036*abs(np.sin(2.82*a)) + .012*(i % 2)
            line = a + .014 * np.sin(PI*s)
            self.trim(3 if i % 2 else 6, line, height + (bottom-height)*s,
                      .0037, .0065, .001, 3)
            self.setting(a, bottom, .006, .009, 4, .007, 5)
        a = np.linspace(-1.27, 1.27, 81)
        for i in range(2):
            h = self.top - .086 + .03*i + .042 * np.sin(1.25*a)**2
            self.trim(3, PI+a, h, .003, .0025)
            for j in range(0, len(a), 2):
                self.setting(PI+a[j], h[j], .0075, .0095, 6, .0035, 6)


def build(name, read):
    body = Bodice(name, read)
    body.shell()
    design = {"adela_voss": body.garnet, "lily": body.peacock, "stacy": body.amethyst}
    design[name]()
    return list(body.bake())
