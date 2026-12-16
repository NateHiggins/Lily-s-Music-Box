"""Cut the three stage skirts on measured sections of each performer's rig.

Charts run clockwise from centre front (positive X towards the wearer's
left), down the skirt. All lengths, including UV distances, are metres.
No triangle of the old skirt is part of the new one.
"""
import numpy as np

from build_seated_drape import about, read_accessor, rot_x, smooth

WAIST = {"adela_voss": 1.01, "stacy": .957, "lily": .903}
SATIN, LIGHT, VELVET, BRAID, JEWEL, PAILLETTE, PEARL = range(7)
PI = np.pi
TAU = 2 * PI


def unit(v):
    return v / np.maximum(1e-12, np.linalg.norm(v, axis=-1, keepdims=True))


def edges(read, pose=None):
    """Actual skin intersections, including sparse rings on the pianist."""
    lines = []
    for part in ("Skin_trunk", "Skin_hips", "Skin_legs"):
        p, _, _, j, w, triangles = read(part)
        if pose is not None:
            m = (pose[j] * w[:, :, None, None]).sum(1)
            p = np.einsum("nij,nj->ni", m[:, :3, :3], p) + m[:, :3, 3]
        lines.append(p[triangles[:, [0, 1, 2, 0]]][:, [[0, 1], [1, 2], [2, 3]]].reshape(-1, 2, 3))
    a, b = np.concatenate(lines).transpose(1, 0, 2)
    if pose is not None:
        return a, b
    use = a[:, 1] > b[:, 1]
    return a[use], b[use]


class Cut:
    def __init__(self, name, read, seated):
        self.name = name
        self.waist = WAIST[name]
        self.seated = seated
        doc, blob = read.load("")
        inv = read_accessor(doc, blob, doc["skins"][0]["inverseBindMatrices"])
        self.rest = np.linalg.inv(inv.reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]
        self.hips = read.joints.index("Hips")
        self.chain = np.array([[self.hips] + [read.joints.index(f"Skirt{i}_{j}") for j in (1, 2, 3)]
                               for i in range(8)])
        self.legs = np.array([read.joints.index(side + part) for side in ("Left", "Right")
                              for part in ("UpLeg", "Leg")])
        self.sections(read)
        self.parts = {}

    def sections(self, read):
        # Fit a smooth convex envelope to each horizontal slice. Avoid a
        # crease between the knees and preserve the actual asymmetry of the hips.
        top, bottom = edges(read)
        self.levels = np.linspace(.03, self.waist + .018, 143)
        self.n = 160
        azimuth = np.arange(self.n) * TAU / self.n
        axes = np.stack([np.sin(azimuth), np.cos(azimuth)])
        support, centres = [], []
        dy = top[:, 1] - bottom[:, 1]
        for height in self.levels:
            at = (height - bottom[:, 1]) / dy
            keep = (at >= 0.) & (at <= 1.)
            ring = bottom[keep] + (top[keep] - bottom[keep]) * at[keep, None]
            if not len(ring):
                ring = np.zeros((1, 3))
            ctr = (ring[:, 2].max() + ring[:, 2].min()) / 2.
            centre = .026 + (ctr - .026) * smooth(.49, .72, height / self.waist)
            centres.append(centre)
            hull = ((ring[:, (0, 2)] - [0., centre]) @ axes).max(0)
            hip = self.waist - height
            # Extra working room over the seat without a padded waist.
            hull += .013 + .01 * smooth(.066, .18, hip)
            if self.name == "adela_voss":
                fan = (1. - smooth(.045, .48, height)) ** 1.25
                width, reach = .207 + .093 * fan, .113 + .094 * fan
            elif self.name == "lily":
                fan = 1. - smooth(.245, .69, height)
                width, reach = .184 + .109 * fan, .12 + .097 * fan
            else:
                width, reach = .221, .142
            reserve = np.hypot(width * axes[0], reach * axes[1])
            hull += np.maximum(0., reserve - hull) * smooth(.16, .27, hip)
            support.append(hull)
        radius = np.array(support)
        self.mid = np.array(centres)
        for _ in range(3):
            for curve in (radius, self.mid):
                curve[1:-1] = .5 * curve[1:-1] + .25 * (curve[:-2] + curve[2:])
        rays = np.maximum(.005, axes.T @ axes)
        self.radii = np.array([(h[:, None] / rays).min(0) for h in radius])

    def hem(self, a):
        if self.name == "adela_voss":
            return .081 + .031 * np.cos(a) + .007 * np.cos(8*a)
        if self.name == "lily":
            fall = .5 - .5 * np.cos(a - .58)
            return .586 - (.279 if self.seated else .315) * fall ** 1.43 + .008 * np.cos(12*a)
        return .572 + .012 * np.cos(8*a) + .016 * np.cos(a)

    def surface(self, a, y, rise=0.):
        """Surface of the bias cut plus a signed displacement for applied work."""
        h = np.interp(y, self.levels, np.arange(len(self.levels)))
        i = np.minimum(h.astype(int), len(self.levels) - 2)
        f = h-i
        v = a * self.n / TAU
        j = np.floor(v).astype(int)
        t = v-j
        lo, hi = j % self.n, (j+1) % self.n
        r = self.radii
        reach = ((1.-f) * ((1.-t)*r[i, lo] + t*r[i, hi])
                 + f * ((1.-t)*r[i+1, lo] + t*r[i+1, hi]))
        depth = self.waist-y
        if self.name == "adela_voss":
            # Eight bias gores kick out at the knee and train towards the back.
            fold = np.cos(8 * (a - .62 * depth))
            if not self.seated:
                # Ease both side seams over the outward knee and calf in
                # contrapposto, leaving the lap and the sweep of the hem alone.
                reach += .034 * np.sin(a)**2 * np.exp(-((y-.39)/.19)**2)
            reach += smooth(.40, .96, depth) * (.037 - .024*np.cos(a) + .032*fold)
        elif self.name == "lily":
            pleats = np.cos(12 * (a + .32 * depth))
            # Let the train open behind her, but taper the front pleats
            # at the lower bout so the bias trim follows the playing hip.
            flare = .55 if self.seated else 1. - .64 * smooth(.48, .96, np.cos(a - .14))
            reach += smooth(.16, .51, depth) * (.034 + .027 * pleats) * flare
        else:
            reach += smooth(.14, .42, depth) * (.010 + .009 * np.cos(16*a))
        reach += rise
        mid = np.interp(y, self.levels, self.mid)
        return np.stack((reach * np.sin(a), y, mid + reach * np.cos(a)), -1)

    def standing(self, p):
        # Same adjacent chain pairs and 60% segment blending as the costume rig.
        x, y, z = p.T
        around = np.arctan2(x, z + .02) * 8 / TAU
        k = np.floor(around).astype(int)
        f = around-k
        along = np.clip((self.rest[self.chain[0, 1], 1] - y) / .20, 0., 2.999)
        j = along.astype(int)
        d = np.minimum((along - j) / .6, 1.)
        bones = self.chain[np.stack((k, k, k+1, k+1), 1) % 8, np.stack((j, j+1, j, j+1), 1)]
        weights = np.stack(((1-f)*(1-d), (1-f)*d, f*(1-d), f*d), 1)
        return p, bones, weights, None

    def sitting(self, p):
        # Reserve neutral sitting pose for the bassist. Each meridian has its own
        # turn under the seat so the back can hang lower than the lap.
        x, y, z = p.T
        hip = self.rest[self.legs[::2], 1].mean()
        turn = rot_x(-PI/2)
        pose = np.repeat(np.eye(4)[None], len(self.rest), axis=0)
        for thigh, leg in self.legs.reshape(2, 2):
            pose[thigh] = about(self.rest[thigh], turn)
            v = self.rest[leg] - self.rest[thigh]
            pose[leg, :3, 3] = turn @ v - v
        knee = (self.rest[self.legs[1::2]] + pose[self.legs[1::2], :3, 3]).mean(0)
        dy = hip-y
        dz = z - np.interp(y, self.levels, self.mid)
        off = .102*np.tanh(16.*dz) + .245*dz
        # Round the change from hanging to resting on the thigh, then let
        # the fabric flow off the knee in a softer, increasingly open fan.
        arc = dy + off
        forward = .5 * (arc + np.hypot(arc, .028))
        radius = .138
        start = hip*.295
        corner = knee[2] + .021 - radius
        s = np.minimum(1., forward / np.maximum(.055, start + off))
        bend = np.clip((dy-start)/radius, 0., PI/2)
        lower = np.maximum(0., dy-start-radius*PI/2)
        across = smooth(-.127, .030, dy) * (1. - smooth(start, start+.21, dy))
        spine = z + s*(corner-z)
        rise = off + .017*across*smooth(-.02, .072, dz)
        beneath = -.062 + .051*np.tanh((rise+.062)/.051)
        rise += smooth(.055, .193, dy)*np.where(rise < -.062, beneath-rise, 0.)
        turn_y = hip - radius + (radius+rise)*np.cos(bend) - lower
        turn_z = corner + (radius+rise)*np.sin(bend)
        lap_y = y + forward + rise-off
        target = np.stack((x*(1.+.165*across), np.where(dy < start, lap_y, turn_y),
                           np.where(dy < start, spine, turn_z)), 1)
        hips = 1.-smooth(-.09, .025, dy)
        shins = smooth(start+.062, start+.2, dy)
        thighs = 1.-hips-shins
        left = smooth(-.05, .05, x)
        w = np.stack((hips, thighs*left, shins*left, thighs*(1-left), shins*(1-left)), 1)
        keep = np.argsort(-w, axis=1)[:, :4]
        weights = np.take_along_axis(w, keep, axis=1)
        bones = np.r_[self.hips, self.legs][keep]
        blend = np.sum(weights[:, :, None, None] * pose[bones], axis=1)
        bound = np.linalg.solve(blend[:, :3, :3], (target - blend[:, :3, 3])[:, :, None])
        return bound[:, :, 0], bones, weights, (target, blend[:, :3, :3])

    def patch(self, material, angles, heights, rise=0., loop=False, motion=None):
        """Structured cloth or tubular strip. Preserve separate UVs at centre back."""
        a, y, r = np.broadcast_arrays(angles, heights, rise)
        p = self.surface(a, y, r)
        rows, cols = y.shape
        indices = np.arange(rows*cols).reshape(y.shape)[:-1, :-1, None]
        faces = (indices + [0, cols, 1, 1, cols, cols+1]).reshape(-1, 3)
        u = np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=2), axis=1)
        v = np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2).mean(axis=1))
        tex = np.stack((np.pad(u, ((0, 0), (1, 0))),
                        np.broadcast_to(np.r_[0., v][:, None], y.shape)), axis=-1)
        p = p.reshape(-1, 3)
        bound, joints, weights, seat = self.sitting(p) if self.seated else self.standing(p)
        target = seat[0] if self.seated else p
        q = target.reshape(rows, cols, 3)
        if motion is not None and self.seated:
            # Prevent compressed fringe at the bend from collapsing: preserve
            # each cord's gauge perpendicular to its new direction on the lap.
            mid = q[:, :-1].mean(axis=1)
            down = unit(np.gradient(mid, axis=0))
            tangent = q[0, 1] - q[0, -2]
            outer = unit(np.cross(down, tangent))
            side = np.cross(outer, down)
            phi = np.linspace(0., TAU, cols)[None, :, None]
            radius = np.abs(r[:, 0] - r[:, 2])[:, None, None] / (1.-np.cos(phi[:, 2:3]))
            transverse = np.cos(phi)*outer[:, None] + np.sin(phi)*side[:, None]
            cord = mid[:, None] + radius*transverse
            correction = (cord-q).reshape(-1, 3, 1)
            bound += np.linalg.solve(seat[1], correction)[:, :, 0]
            q = cord
        across = np.gradient(q, axis=1)
        if loop:
            across[:, 0] = across[:, -1] = q[:, 1] - q[:, -2]
        normals = np.cross(np.gradient(q, axis=0), across).reshape(-1, 3)
        if self.seated:
            # At tight fillets give the small facets a full vote. A large
            # neighbour above the fold mustn't shade their outside as lining.
            tri = q.reshape(-1, 3)[faces]
            face_n = unit(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]))
            normals = unit(normals)
            for _ in range(5):
                diff = (normals[faces].mean(1)*face_n).sum(1)
                weak = diff < .16
                if not np.any(weak):
                    break
                np.add.at(normals, faces[weak], face_n[weak, None, :]*.54)
                normals = unit(normals)
            normals = np.einsum("nij,ni->nj", seat[1], normals)
        item = (material, bound, unit(normals), tex.reshape(-1, 2), joints, weights, faces)
        if motion is not None:
            item += (np.broadcast_to(motion, y.shape).reshape(-1),)
        self.parts.setdefault(material, []).append(item)

    def band(self, fabric, a, y, width, rise=.005, loop=True):
        # A rounded section on the piping, a shallow crown for broad ribbon.
        t = np.linspace(-.5, .5, 4)[:, None]
        self.patch(fabric, a, y-width*t, rise + min(.001, width*.08)*np.cos(PI*t), loop=loop)

    def clasp(self, angle, centre, width, height, fabric=JEWEL, rise=.016):
        # Point-cut cabochon on a separate raised setting.
        for mat, factor, pad in ((BRAID, 1.19, .0), (fabric, 1., .004)):
            t = np.array([-1., 0., 1.])[:, None]
            u = np.array([-1., 0., 1.])[None, :]
            a = angle + width*factor*u*(1. - .93*np.abs(t))
            shape = rise + pad + .003*(1.-np.abs(t))*(1.-np.abs(u))
            self.patch(mat, a, centre-height*factor*t, shape)

    def fringe(self, count, upper):
        # Individually cut metallic and satin cords. The last three courses
        # make a weighted glass drop so every end catches a different highlight.
        phi = np.linspace(0., TAU, 6)[None, :]
        t = np.array([0., .35, .74, .90, .958, 1.])[:, None]
        radius = np.array([.0025, .0022, .0022, .0021, .00345, .0007])[:, None]
        for i in range(count):
            angle = TAU * ((i + .5*upper) / count - .5)
            swing = np.cos(8*angle)
            start = self.tier(angle) if upper else self.hem(angle)+.014
            length = .068 - .017*swing if upper else .094 + .017*swing
            length += .003*np.cos(1.7*i)
            bias = (.021*np.sin(4*angle) + .012*np.sin(i*2.42)) * t**2
            a = angle + bias + radius*np.sin(phi)/.18
            lift = (.016 if upper else .011) + t**2*(.010+.004*np.sin(i))
            y = start - t*length
            metal = (BRAID if i % 8 == 0 else PAILLETTE) if upper else (
                PAILLETTE if i % 4 == 0 else LIGHT)
            self.patch(metal, a, y, lift + radius*np.cos(phi), loop=True, motion=t**1.55)

    def tier(self, a):
        return .679 + .016*np.cos(8*a)

    def stacy(self, a):
        # Two clashing rhythms of beadwork follow the arcs of the drum shells.
        self.band(VELVET, a, self.tier(a)+.008, .025)
        self.band(VELVET, a, self.hem(a)+.017, .031)
        self.fringe(80, True)
        self.fringe(104, False)
        for arc in (self.tier(a), self.hem(a)+.014):
            self.band(BRAID, a, arc+.004, .006, .018)
            self.band(PAILLETTE, a, arc+.012, .006, .017)
        for angle in np.arange(8)*TAU/8:
            self.clasp(angle, self.tier(angle)+.009, .068, .013, PEARL, .023)

    def adela(self, a):
        # Spiral silk godets. A twisted centre line follows the eight larger
        # folds, turned from the seam just above the knee to the hem facing.
        t = np.linspace(0., 1., 23)[:, None]
        for i in range(8):
            axis = TAU*i/8
            depth = .388 + (.565+.022*np.cos(axis))*t
            centre = axis + .62*depth
            spread = .012 + .222*t**1.5
            for mat, left, right in ((VELVET, -1., .16), (LIGHT, .16, 1.), (BRAID, .125, .195)):
                u = np.linspace(left, right, 2 if mat == BRAID else 6)
                angle = centre + spread*u
                y = .622*(1-t) + (self.hem(angle)+.026)*t
                relief = .010 if mat == BRAID else .006
                self.patch(mat, angle, y, relief)
            self.clasp(axis + .62*.388, .628, .035, .015, rise=.011)
        self.band(VELVET, a, self.hem(a)+.014, .026)
        self.band(BRAID, a, self.hem(a)+.026, .0045, .011)
        self.band(BRAID, a, self.hem(a)+.007, .0035, .010)
        # Fan of tucked, beaded bands swept into one side of the waist.
        angle = np.linspace(-1.97, .84, 75)
        for i in range(3):
            f = (angle+1.97) / 2.81
            swag = .944 - .035*(1.-f) - (.045 + .039*i)*np.sin(PI*f)
            self.band(LIGHT, angle, swag, .016, .008 + .002*i, False)
            self.band(BRAID if i == 1 else PEARL, angle, swag-.006, .0036, .016+.002*i, False)
        self.clasp(.83, .938, .125, .030, rise=.026)

    def lily(self, a):
        # Velvet feathers in graduating lengths with gold shafts and enamel eyes.
        for i in range(12):
            t = np.linspace(0., 1., 18)[:, None]
            centre = TAU*i/12
            spread = .010 + .192*np.sin(PI*t)**.8
            length = .677-self.hem(centre)
            axis = centre - .32*(self.waist-.677 + length*t)
            for mat, u in ((VELVET if i % 2 else LIGHT, np.linspace(-1., 1., 9)),
                           (BRAID, np.array([-.074, .074]))):
                angle = axis + u*spread
                y = .677*(1-t) + (self.hem(angle)+.022)*t
                self.patch(mat, angle, y, .014 if mat == BRAID else .008)
            angle = centre - .32*(self.waist-.677 + .65*length)
            self.clasp(angle, .677*.35 + .65*(self.hem(angle)+.022), .092,
                       min(.029, length*.17), JEWEL, .019)
        self.band(VELVET, a, self.hem(a)+.012, .022)
        self.band(BRAID, a, self.hem(a)+.021, .004, .011)
        self.band(PAILLETTE, a, self.hem(a)+.008, .007, .010)
        for i, cloth in enumerate((BRAID, PAILLETTE, BRAID)):
            chevron = .784 - .046*(1.-np.abs(np.sin(3*a)))
            self.band(cloth, a, chevron-.011*i, .006, .008)

    def cut(self):
        a = np.linspace(-PI, PI, 161)
        # Continuous, opaque foundation under every applied panel and strand.
        v = np.linspace(0., 1., 45 if self.name != "stacy" else 28)[:, None]
        y = self.waist - v*(self.waist - self.hem(a))
        self.patch(SATIN, a, y, loop=True)
        band = self.waist - .023 - .009*np.cos(2*a)
        self.band(VELVET, a, band, .036)
        self.band(BRAID, a, band-.016, .005, .011)
        self.band(BRAID, a, band+.014, .003, .011)
        if self.name == "adela_voss":
            self.adela(a)
        else:
            for angle in np.arange(12)*TAU/12:
                self.clasp(angle, self.waist-.023-.009*np.cos(2*angle), .058, .010)
            if self.name == "lily":
                self.lily(a)
            else:
                self.stacy(a)
        return self.parts


class PedalCut(Cut):
    """Fit measured sloping sections through the two distinct playing poses.

    The drum pedals hold the knees apart and well below the hip joint. The
    piano pedal lifts one knee, with the lower legs extended under the keys.
    Weight near the waistband stays on the pelvis while the hem follows.
    """

    def reference(self):
        # Rounded rotation vectors in hip coordinates, from the two playing
        # postures. Left thigh, lower leg, then right thigh and lower leg.
        anchors = ((-52, -1, 7), (-20, -2, 26), (-50, -18, -29), (11, -34, -1))
        if self.name == "adela_voss":
            anchors = ((-72, -8, 4), (-56, -7, 4), (-89, 12, -2), (-49, 10, 2))
        pose = np.repeat(np.eye(4)[None], len(self.rest), axis=0)
        for joint, angles in zip(self.legs, anchors):
            angle = np.linalg.norm(np.radians(angles))
            x, y, z = np.radians(angles)/angle
            skew = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
            swing = np.eye(3) + np.sin(angle)*skew + (1.-np.cos(angle))*(skew @ skew)
            pose[joint] = about(self.rest[joint], swing)
            if joint in self.legs[1::2]:
                v = self.rest[joint] - self.rest[joint-1]
                pose[joint, :3, 3] += pose[joint-1, :3, :3] @ v - v
                pose[joint+1:joint+3] = pose[joint]
        return pose

    def turn(self, y):
        if self.name == "adela_voss":
            # Drop around the hip, run forward and turn over the pedal knee.
            s = 1.01 - y
            theta = np.clip(s/.18, 0., 1.42)
            straight = np.minimum(s-.18*theta, .132)
            knee = np.clip((s-.18*theta-straight)/.22, 0., .52)
            stop = theta-knee
            below = s-.18*theta-straight-.22*knee
            cy = 1.01 - .18*np.sin(theta) - straight*np.cos(theta)
            cz = .024 + .18*(1.-np.cos(theta)) + straight*np.sin(theta)
            cy -= .22*(np.sin(theta)-np.sin(stop)) + below*np.cos(stop)
            cz += .22*(np.cos(stop)-np.cos(theta)) + below*np.sin(stop)
            return cy, cz, np.sin(stop), np.cos(stop)
        # Continuous arc into the lower drum stool stance.
        radius = .32
        s = .916 - y
        theta = np.clip(s/radius, 0., .91)
        sn, cs = np.sin(theta), np.cos(theta)
        beyond = s - radius*theta
        return .916 - radius*sn - beyond*cs, .052 + radius*(1.-cs) + beyond*sn, sn, cs

    def sections(self, read):
        self.pose = self.reference()
        top, bottom = edges(read, self.pose)
        # Keep fringe on the same tangent beyond the hem. Continuing to
        # sample the player below it would pull cords into the shin contours.
        self.levels = np.linspace(.04, self.waist + .018, 142) if self.name == "adela_voss" else np.linspace(
            .534, self.waist + .018, 75)
        self.n = 160
        azimuth = np.arange(self.n) * TAU / self.n
        axes = np.stack([np.sin(azimuth), np.cos(azimuth)])
        support = []
        for height in self.levels:
            y, z, sn, cs = self.turn(height)
            a = (top[:, 1]-y)*cs - (top[:, 2]-z)*sn
            b = (bottom[:, 1]-y)*cs - (bottom[:, 2]-z)*sn
            keep = (a*b <= 0.) & (a != b)
            t = (a[keep] / (a[keep]-b[keep]))[:, None]
            ring = top[keep] + (bottom[keep]-top[keep])*t
            across = np.column_stack((ring[:, 0], (ring[:, 1]-y)*sn + (ring[:, 2]-z)*cs))
            if self.name == "adela_voss" and height < .89:
                across = across[ring[:, 1] < .99]
            hull = (across @ axes).max(0) if len(across) else np.zeros(self.n)
            hull += .014 + .012*smooth(.042, .11, self.waist-height)
            if self.name == "adela_voss":
                fan = (1. - smooth(.045, .48, height)) ** 1.25
                reserve = np.hypot((.211+.093*fan)*axes[0], (.127+.094*fan)*axes[1])
                hull += np.maximum(0., reserve-hull) * (1.-smooth(.39, .74, height))
            support.append(hull)
        radius = np.array(support)
        self.mid = np.full(len(self.levels), .052)
        for _ in range(6):
            radius[1:-1] = .5*radius[1:-1] + .25*(radius[:-2] + radius[2:])
        rays = np.maximum(.005, axes.T @ axes)
        self.radii = np.array([(h[:, None] / rays).min(0) for h in radius])

    def sitting(self, p):
        x, y, z = p.T
        base, forward, sn, cs = self.turn(y)
        target = np.column_stack((x, base+(z-.052)*sn, forward+(z-.052)*cs))
        hips = smooth(.63, .89, y)
        shins = 1.-smooth(.44, .63, y) if self.name == "adela_voss" else np.zeros_like(y)
        thigh = 1.-hips-shins
        left = smooth(-.11, .11, x)
        w = np.stack((hips, thigh*left, shins*left, thigh*(1.-left), shins*(1.-left)), 1)
        keep = np.argsort(-w, axis=1)[:, :4]
        weights = np.take_along_axis(w, keep, axis=1)
        bones = np.r_[self.hips, self.legs][keep]
        blend = np.sum(weights[:, :, None, None] * self.pose[bones], axis=1)
        bound = np.linalg.solve(blend[:, :3, :3], (target - blend[:, :3, 3])[:, :, None])
        return bound[:, :, 0], bones, weights, (target, blend[:, :3, :3])


def build(name, read, seated):
    """Return primitives grouped by finish. The eighth attribute weights sway."""
    dress = PedalCut if seated and name in ("stacy", "adela_voss") else Cut
    return [item for series in dress(name, read, seated).cut().values() for item in series]
