"""Orison T-bar dance pumps. Draft dimensions in mm on a 225 mm last.

The old sole defines the contact plane and the length of the foot. A raised
shank, French heel and fitted stocking take the place of the covered foot.
"""
from types import SimpleNamespace

import numpy as np

from orison_bodices import Bodice, rise, unit


def xyz(x, y, z):
    return np.stack(np.broadcast_arrays(x, y, z), axis=-1)


def rows(a, b, n):
    return np.linspace(a, b, n)[:, None]


class Pumps:
    # Use the same metric UVs, skin packing and grid winding as the gowns.
    grid = Bodice.grid
    bake = Bodice.bake

    def __init__(self, name, read):
        self.blocks = {}
        self.section = SimpleNamespace(joints=np.arange(len(read.joints)))
        self.height, self.vamp, self.cut = {
            "adela_voss": (49., 0, 8),
            "lily": (45., 5, 4),
            "stacy": (40., 0, 6),
        }[name]
        shoes = read("Shoes")[0]
        self.floor = shoes[:, 1].min()
        legs, _, _, _, _, tri = read("Skin_legs")
        edges = legs[tri[:, [0, 1, 2, 0]]]
        a = edges[:, :3].reshape(-1, 3)
        b = edges[:, 1:].reshape(-1, 3)
        for self.side, limb in ((1, "Left"), (-1, "Right")):
            self.bones = [read.joints.index(limb + suffix)
                          for suffix in ("Leg", "Foot", "ToeBase")]
            shoe = shoes[shoes[:, 0] * self.side > 0]
            self.back = shoe[:, 2].min()
            self.mm = np.ptp(shoe[:, 2]) / 225.
            # Measure the ankle in a plane above the foot/leg partition.
            y = self.floor + 117 * self.mm
            keep = (a[:, 0] * self.side > 0) & (a[:, 1] <= y) & (b[:, 1] > y)
            d = b[keep] - a[keep]
            cuff = a[keep] + d * ((y - a[keep, 1]) / d[:, 1])[:, None]
            lo, hi = cuff.min(0), cuff.max(0)
            self.x = (lo[0] + hi[0]) / 2
            self.ankle = ((hi[2] + lo[2]) / 2 - self.back) / self.mm
            self.rx, _, self.rz = (hi-lo) / (2*self.mm)
            self.last()
            self.heel()
            self.trimming()

    def patch(self, pigment, local, reverse=False):
        if (self.side < 0) != reverse:
            local = local[:, ::-1]
        # Smooth transition to the same three joints as the contact rig.
        _, y, z = np.moveaxis(local, -1, 0)
        toe = .50 * (rise(124., 163., z) + rise(174., 217., z))
        shin = np.interp(y, [42, 60, 78, 96, 116, 131], [0, .08, .42, .70, .78, .90])
        shin *= (1 - rise(80, 136, z))
        w = np.zeros((*local.shape[:2], len(self.section.joints)))
        w[..., self.bones] = xyz(shin, 1-shin-toe, toe)
        world = local * (self.mm * np.array([self.side, 1, 1]))
        self.grid(pigment, world + [self.x, self.floor, self.back], w)

    def shape(self, t):
        # Extra width over the ball, narrow waist, softened almond toe.
        c = np.cos(t)
        s = np.sin(t)
        k = (1+c) / 2
        z = 225 * k
        width = 36 + 14 * rise(.36, .74, k) + 11 * rise(.39, .08, k)
        x = s * width * (1. + .19*c*c) - 6 * rise(.75, 1., k)
        arch = self.height * (1 - rise(.24, .65, k))
        lift = arch + 5 * rise(.85, 1., k)
        return x, z, lift

    def band(self, t, u, gap=0.):
        # Longitudinally graduated ring loft. Rings 3–4 roll the vamp over
        # the toe. Ring 4 is the opening, ring 6 the ankle under the strap.
        t, u, gap = np.broadcast_arrays(t, u, gap)
        x, z, lift = self.shape(t)
        c, s = np.cos(t), np.sin(t)
        front = rise(.22, .96, c)
        counter = rise(-.1, -.92, c)
        y = 34 + .86*lift + 18*front + 18*counter
        rx, rz = self.rx + 3, self.rz + 3
        ox = s * (32 + 9*front + 3*counter)
        oz = 106 + 73*c - 15*c*c
        ex = rx*s
        ez = self.ankle + rz*c
        stages = np.stack([
            xyz(.975*x, lift, z),
            xyz(x, lift+7, z),
            xyz(1.025*x, lift+14, 111 + (z-111)*.995),
            xyz(.97*x, .56*y + .44*(lift+14), 111 + (z-111)*.93),
            xyz(ox, y, oz),
            xyz(.49*ox + .51*ex, .46*y + .54*114 - 10*front, .5*(oz+ez)-6*front),
            xyz(ex, 114, ez),
            xyz((rx-1)*s, 124, self.ankle + (rz-1)*c),
            xyz((rx-6)*s, 125, self.ankle + (rz-6)*c)
        ], axis=2)
        k = np.floor(u).astype(int).clip(0, len(stages[0, 0])-2)
        p, q = np.indices(t.shape)
        a = stages[p, q, k]
        b = stages[p, q, k+1]
        radial = unit(xyz(s, 0, c * (.49 + .51 * rise(2, 6, u))))
        direction = unit(radial + xyz(0, front * 1.65 * rise(2, 3, u) * rise(6, 5, u), 0))
        return a + (b-a)*(u-k)[..., None] + direction * gap[..., None]

    def last(self):
        t = np.linspace(-np.pi, np.pi, 57)
        self.patch(2, self.band(t, rows(0, 1, 3)))
        self.patch(3, self.band(t, rows(.51, .77, 2), .65))
        self.patch(8, self.band(t, rows(1, 4, 10)))
        self.patch(7, self.band(t, rows(4, 8, 9)))
        # Closed outsole with a shank that follows the arch throughout.
        f = rows(0, 1, 13)
        p = self.band(t, rows(0, 0, 1))
        sole = p + (xyz(0, 0, 111) - p) * f[..., None] * .99
        z = sole[..., 2]/225.
        sole[..., 1] = self.height * (1 - rise(.24, .65, z)) + 5 * rise(.85, 1., z)
        self.patch(2, sole, True)
        self.cap(2, sole[-1])

    def cap(self, material, rim):
        # A flat table. Preserve the shared edge vertices and normal order.
        p, n, _, w, _ = self.blocks[material][-1]
        nvert = len(rim)
        p = p[-nvert:-1]
        w = w[-nvert:-1]
        index = np.arange(1, len(p)-1)
        tri = np.column_stack((np.zeros_like(index), index, index+1))
        normal = unit(np.cross(p[1]-p[0], p[2]-p[0]))
        basis = unit(p[1]-p[0])
        uv = (p-p[0]) @ np.stack((basis, np.cross(normal, basis))).T
        self.blocks[material].append((p, np.broadcast_to(normal, p.shape), uv, w, tri))

    def heel(self):
        t = np.linspace(-np.pi, np.pi, 25)
        # Slight heel flare at the strike, scooped waist, broad seat.
        def cut(h):
            f = h / self.height
            r = np.interp(f, [0, .13, .43, .67, .86, 1.], [12, 12, 10, 12, 17, 26])
            return xyz(r*np.sin(t), h, 37-5*f + 1.06*r*np.cos(t))
        self.patch(8, cut(rows(4, self.height+1., 13)))
        self.patch(2, cut(rows(0, 4, 2)))
        tip = cut(rows(0, 0, 1))
        tip = tip + (xyz(0, 0, 37) - tip) * rows(0, .98, 2)[..., None]
        self.patch(2, tip, True)
        self.cap(2, tip[-1])
        for h in (4, self.height - 5):
            self.patch(3, cut(rows(h, h+1.8, 2)) + xyz(np.sin(t), 0, np.cos(t)))

    def brooch(self, t, u, width, height, depth, cuts, jewel):
        centre = self.band(np.array([[t]]), u, depth)[0, 0]
        along = unit(self.band(np.array([[t+.01]]), u, depth)[0, 0] - centre)
        up = self.band(np.array([[t]]), u + .01, depth)[0, 0] - centre
        out = unit(np.cross(along, up))
        up = np.cross(out, along)
        a = np.linspace(0, 2*np.pi, cuts+1)
        shape = width*np.cos(a)[:, None]*along + height*np.sin(a)[:, None]*up
        for col, sizes, heights in ((3, [1., .95, .76], [-2., 0., .6]),
                                    (jewel, [.80, .56, .35], [.3, 1.8, 2.3])):
            coords = (centre + np.array(sizes)[:, None, None] * shape +
                      np.array(heights)[:, None, None] * out)
            self.patch(col, coords)
        self.cap(jewel, coords[-1])

    def trimming(self):
        t = np.linspace(-np.pi, np.pi, 65)
        # Ankle band and gold edges bridge the stocking/leg junction.
        self.patch(8, self.band(t, rows(5.90, 8, 9), 1.5))
        self.patch(self.vamp, self.band(t, rows(6.08, 6.92, 4), 2))
        for h in (5.97, 6.89):
            self.patch(3, self.band(t, rows(h, h+.12, 3), 2.65))
        # Satin facing and metallic piping around the curved opening.
        self.patch(self.vamp, self.band(t, rows(3.48, 4, 4), 1))
        self.patch(3, self.band(t, rows(3.89, 4.02, 3), 1.7))
        # Keep the T-bar at a steady physical width as the last narrows.
        u = rows(3.85, 6.6, 23)
        span = 5.6 / np.interp(u, [3.85, 5, 6.6], [41, 32, self.rx+3])
        self.patch(8, self.band(span * np.linspace(-1., 1., 7), u, 3.1))
        self.patch(5, self.band(span * np.linspace(-.62, .62, 5), u, 3.6))
        for side in (-1, 1):
            self.patch(3, self.band(span * np.linspace(.73, .93, 3) * side, u, 3.7),
                       reverse=side < 0)
        self.brooch(.98, 6.46, 12, 10, 4.1, self.cut, 4)
        self.brooch(0., 4.09, 9, 8, 5.2, self.cut, 4)
        for angle in (-.51, -.27, .27, .51):
            self.brooch(angle, 3.77, 2.7, 2.8, 2.3, 6, 6)


def build(name, read):
    return list(Pumps(name, read).bake())
