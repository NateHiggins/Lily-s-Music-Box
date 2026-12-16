"""Shared V4 avenue. The club owns departures and distance, the client owns art.

A journey follows OrisonV2StreetTraffic._pose, in its own signed lane
coordinates. The wire carries arc length, never an interpolated chord across
a turn. One Avenue is sampled under the club lock for each visibility group.
"""

from copy import copy
from datetime import date, timedelta
from functools import lru_cache
import json
from math import cos, floor, inf, pi, sin, sqrt
from pathlib import Path
from random import Random
import struct


def _table(name):
    path = Path(__file__).resolve().with_name(name)
    if not path.is_file():
        path = path.parents[2] / "game/data/orison_v2/exterior" / name
    return json.loads(path.read_text(encoding="utf-8"))


ROAD = _table("street_traffic.json")
RAIL = _table("street_trams.json")
KINDS = ROAD["kinds"] + [RAIL["kind"]]
CLASSES = {row["id"]: row for row in ROAD["classes"] + [RAIL["class"]]}
TRAM = len(KINDS) - 1
SITE, JUNCTION, TIMING = ROAD["site"], ROAD["junctions"], ROAD["timing"]
SCHEDULE = ROAD["schedule"]
PATTERNS = {pat["id"]: pat for pat in SCHEDULE["patterns"]}
EAST, WEST = JUNCTION["east_x"], JUNCTION["west_x"]
CENTRE, REACH = JUNCTION["center_z"], ROAD["lod"]["cross_reach_m"]
RUN, SHIFT = JUNCTION["exit_run_m"], JUNCTION["cross_lane_offset"]
STOP = JUNCTION["cross_half_width"] + JUNCTION["stop_gap_m"]
OFFSET, HZ = 2280, 30
EPOCH = date(1928, 11, 10)
RECORD = struct.Struct("<IBBBBHH")
CAPACITY = 12
SIZE = 4 + 2 * CAPACITY * RECORD.size
WESTBOUND, NEGATIVE_SIDE, WAIT, PERSON, BRAKE = 1, 2, 4, 8, 16


@lru_cache(maxsize=48)
def schedule(hour):
    """Campaign month, weekday, events and hour affect new departures only."""
    today = EPOCH + timedelta(days=(hour // 24) % 365)
    weekday, clock = today.weekday(), hour % 24
    weights = []
    for k in ROAD["kinds"]:
        pattern = PATTERNS[k["pattern"]]
        rate = pattern["hours"][clock] * pattern["months"][today.month - 1]
        if weekday == 6:
            rate *= pattern["sunday"]
        for event in SCHEDULE["events"]:
            if (k["pattern"] in event["patterns"]
                    and date(*event["from"]) <= today <= date(*event["to"])):
                rate *= event["multiplier"]
        weights.append(k["weight"] * rate)
    total = sum(k["weight"] for k in ROAD["kinds"])
    flow = SCHEDULE["flow_per_minute"] * SCHEDULE["weekday"][weekday] * sum(weights) / total
    pitch = max(2, min(int(TIMING["max_wait"]), floor(60. / max(1., flow) + .5)))
    return tuple(weights), flow * ROAD["lod"]["cross_flow_scale"] / 60., pitch, (
        RAIL["headway_minutes"][clock] * 15
    )


class Trip:
    def __init__(self, number, kind, flags, rng, cross=False):
        stock = KINDS[kind]
        self.number, self.kind, self.flags = number, kind, flags
        self.rear, self.front = stock["extent"]
        self.width = stock["width"] * .5 + .35 + .15
        self.paint = rng.randrange(len(stock["paint"]))
        self.coat = rng.randrange(len(ROAD["horse_coats"]))
        self.cruise = rng.uniform(*stock["speed"])
        self.speed = self.cruise if cross else self.cruise * .5
        cls = CLASSES[stock["class"]]
        self.accel, self.brake = cls["acceleration"], cls["service_brake"]
        self.panic, self.reaction = cls["panic_brake"], cls["reaction"]
        self.alarm = self.react = self.distance = 0.
        self.direction = -1 if flags & WESTBOUND else 1
        self.cross = cross
        if cross:
            self.east = bool(flags & NEGATIVE_SIDE)
            self.x = (EAST if self.east else WEST) - self.direction * SHIFT
            self.end = 2 * REACH
            return
        self.wait = rng.uniform(.8, 2.2)
        self.side = -1 if flags & NEGATIVE_SIDE else 1
        self.west = bool(flags & WESTBOUND)
        self.z = SITE["lane_west_z"] if self.west else SITE["lane_east_z"]
        behind, ahead = (-EAST, -WEST) if self.west else (WEST, EAST)
        self.pe = behind + STOP - self.rear
        self.ps = ahead - STOP - self.front
        self.entry_radius = max(2.5, self.pe - behind - self.side * SHIFT)
        self.exit_radius = max(2.5, ahead + self.side * SHIFT - self.ps)
        self.entry = RUN + self.entry_radius * pi / 2
        self.stop = self.entry + self.ps - self.pe
        self.exit = self.stop + self.exit_radius * pi / 2
        self.end = self.exit + RUN

    def pose(self):
        """Street-local X,Z and unit tangent for resolving pedestrians."""
        d, sign = self.distance, self.direction
        if self.cross:
            return self.x, CENTRE + sign * (d - REACH), 0., sign
        side = self.side * sign
        if d < self.entry:
            radius = self.entry_radius
            angle = max(0., d - RUN) / radius
            x, z = cos(angle), sin(angle)
            return (sign * (self.pe - radius * x),
                    self.z + side * (radius * (1. - z) + max(0., RUN - d)),
                    sign * z, -side * x)
        if d <= self.stop:
            return sign * (self.pe + d - self.entry), self.z, sign, 0.
        radius = self.exit_radius
        angle = min(pi / 2, (d - self.stop) / radius)
        x, z = cos(angle), sin(angle)
        return (sign * (self.ps + radius * z),
                self.z + side * (radius * (1. - x) + max(0., d - self.exit)),
                sign * x, side * z)

    def occupied(self, walkers):
        """Never place a new car over a person already at its spawn point."""
        x, z, fx, fz = self.pose()
        for px, pz in walkers:
            dx, dz = px - x, pz - z
            if (abs(dx * fz - dz * fx) <= self.width
                    and self.rear - .35 <= dx * fx + dz * fz <= self.front + .35):
                return True
        return False

    def person(self, walkers):
        x, z, fx, fz = self.pose()
        nearest = inf
        for px, pz in walkers:
            dx, dz = px - x, pz - z
            along = dx * fx + dz * fz
            if along <= 0 or abs(dx * fz - dz * fx) > self.width:
                continue
            gap = along - self.front - .35
            if gap < nearest and gap <= TIMING["yield_lookahead_m"] + self.speed * 1.5:
                nearest = max(0., gap)
        return nearest

    def drive(self, dt, walkers, room=inf):
        self.flags &= WESTBOUND | NEGATIVE_SIDE
        before = self.speed
        target = self.cruise
        if not self.cross:
            if self.distance < self.entry or self.stop <= self.distance < self.exit:
                target *= .55
            if self.distance < self.stop:
                room = min(room, self.stop - self.distance)
        gap = self.person(walkers) if walkers else inf
        if gap < room + TIMING["yield_stop_m"]:
            self.flags |= PERSON
            need = before * self.reaction + before * before / (2. * self.brake)
            if not self.alarm and before > 1. and gap < max(need + 1., before * 3.):
                self.alarm, self.react = 2.5, self.reaction * .5
            room = min(room, max(0., gap - TIMING["yield_stop_m"]))
        if room < inf:
            target = min(target, sqrt(2. * self.brake * max(0., room)))
        if target >= before:
            speed = min(target, before + self.accel * dt)
        elif self.react > 0.:
            speed = before
            self.react -= dt
        else:
            decel = self.panic if self.alarm else self.brake
            speed = max(target, before - decel * dt)
        # Hard cap after reaction and service braking, even on the first
        # sample when a walker steps off the kerb right in front of a cab.
        self.speed = max(0., min(speed, room / dt))
        if self.speed < 1.e-8:
            self.speed = 0.
        if self.alarm or self.speed < before - .001 or self.flags & PERSON or room < .1:
            self.flags |= BRAKE
        self.alarm = max(0., self.alarm - dt)
        self.distance += self.speed * dt

    def pack(self, frame, slot):
        RECORD.pack_into(frame, 4 + RECORD.size * slot, self.number, self.kind, self.flags,
                         self.paint, self.coat, round(self.distance * 100), round(self.speed * 100))


class Avenue:
    def __init__(self):
        self.main = []
        self.cross = []
        self.pending = {}
        self.tick = None

    def fork(self):
        """A newly private street inherits this instant and independent drivers."""
        other = copy(self)
        other.main = [copy(t) for t in self.main]
        other.cross = [copy(t) for t in self.cross]
        other.pending = {k: copy(v) for k, v in self.pending.items()}
        return other

    def _busy(self):
        # Each T has one turning box. An arriving vehicle owns it until
        # clear of the arc. A departing one claims it only after waiting.
        busy = {t.east for t in self.cross}
        for t in self.main:
            if t.distance < t.entry:
                busy.add(t.west)
            elif t.distance > t.stop:
                busy.add(not t.west)
        return busy

    def _dispatch(self, second, hour, walkers=()):
        weights, cross_chance, pitch, headway = schedule(hour)
        rng = Random(second * 883 + 2917)
        base = (second % (1 << 29)) * 4 + 1
        busy = self._busy()
        # Hold at most one departure per direction off stage. A scheduled
        # streetcar gets the next vacant path ahead of ordinary traffic.
        for west, phase in ((True, 0), (False, headway // 2)):
            if (second - phase) % headway == 0:
                self.pending[west] = Trip(base + int(west), TRAM, 3 if west else 0, rng)
        send_cross = rng.random() < cross_chance
        if second % pitch and not send_cross and not self.pending:
            return
        existing = {t.kind for t in self.main + self.cross + list(self.pending.values())}
        options = [0. if k["solo"] and i in existing else weights[i]
                   for i, k in enumerate(ROAD["kinds"])]
        if second % pitch == 0 and sum(options):
            west = bool(rng.getrandbits(1))
            if west in self.pending or (west in busy and (not west) not in busy):
                west = not west
            if west not in self.pending:
                kind = rng.choices(range(TRAM), options)[0]
                flags = int(west) | (rng.getrandbits(1) << 1)
                self.pending[west] = Trip(base + 2, kind, flags, rng)
                if KINDS[kind]["solo"]:
                    options[kind] = 0.
        if send_cross and len(self.cross) < CAPACITY and sum(options):
            self._through(base, rng, options, walkers)
            busy.update(t.east for t in self.cross)
        for west, trip in list(self.pending.items()):
            if west in busy or len(self.main) >= CAPACITY or trip.occupied(walkers):
                continue
            mouth = trip.pe + trip.front + TIMING["following_gap_m"]
            if any(t.west == west and t.pe + t.distance - t.entry + t.rear < mouth
                   for t in self.main):
                continue
            self.main.append(trip)
            busy.add(west)
            del self.pending[west]

    def _through(self, base, rng, options, walkers):
        # Cross traffic can share its T with the opposite through lane,
        # but clear the box for turns before allowing another platoon.
        closed = {t.west for t in self.main if t.distance < t.entry}
        closed.update(not t.west for t in self.main if t.distance >= t.stop - 3.)
        for east, arrival in self.pending.items():
            if arrival.kind == TRAM or any(t.east == east for t in self.cross):
                closed.add(east)
        if len(closed) == 2:
            return
        east = bool(rng.getrandbits(1))
        if east in closed:
            east = not east
        flags = (int(east) << 1) | rng.getrandbits(1)
        t = Trip(base + 3, rng.choices(range(TRAM), options)[0], flags, rng, True)
        if all(v.x != t.x or v.distance + v.rear >= t.front + TIMING["following_gap_m"]
               for v in self.cross):
            if not t.occupied(walkers):
                self.cross.append(t)

    def _step(self, dt, walkers):
        busy = self._busy()
        tails = {}
        # Append order is lane order. Nobody can overtake on the avenue.
        for t in self.main:
            room = tails.get(t.west, inf) - t.front - (t.pe + t.distance - t.entry)
            if t.distance == t.stop:
                t.wait -= dt
                if t.wait > 0. or (not t.west) in busy:
                    t.flags = (t.flags & 3) | WAIT | BRAKE
                    t.speed = 0.
                    tails[t.west] = t.ps + t.rear - TIMING["following_gap_m"]
                    continue
            before = t.distance
            t.drive(dt, walkers, room)
            if before < t.stop and t.distance >= t.stop - .00001:
                t.distance, t.speed = t.stop, 0.
                t.flags |= WAIT | BRAKE
            if t.distance > t.stop:
                busy.add(not t.west)
            tails[t.west] = t.pe + t.distance - t.entry + t.rear - TIMING["following_gap_m"]
        tails.clear()
        for t in self.cross:
            t.drive(dt, walkers, tails.get(t.x, inf) - t.distance - t.front)
            tails[t.x] = t.distance + t.rear - TIMING["following_gap_m"]
        self.main = [t for t in self.main if t.distance < t.end]
        self.cross = [t for t in self.cross if t.distance < t.end]

    def sample(self, elapsed_seconds, walkers, civil_minute):
        """One immutable snapshot per simulation tick, regardless of audience."""
        now = elapsed_seconds + OFFSET
        target = floor(now * HZ + 1.e-8)
        people = [(x, z) for x, _, z in walkers if WEST - 9 < x < EAST + 9
                  and CENTRE - 40 < z < CENTRE + 40]
        if self.tick is None or target - self.tick > 5 * HZ or target < self.tick - HZ:
            self.__init__()
            # Nothing is simulated while this street is empty. On first
            # sight, prime only the most recent departures at lower cost.
            start = target // HZ - int(TIMING["warm_start_seconds"])
            for second in range(start, target // HZ + 1):
                self._dispatch(second, floor((civil_minute + (second - now) / 60.) / 60.))
                if second != target // HZ:
                    for _ in range(4):
                        self._step(.25, ())
            if people:
                self.main = [t for t in self.main if not t.occupied(people)]
                self.cross = [t for t in self.cross if not t.occupied(people)]
            self.tick = target // HZ * HZ
        elif target <= self.tick:
            return self.frame
        while self.tick < target:
            self.tick += 1
            self._step(1. / HZ, people)
            if self.tick % HZ == 0:
                second = self.tick // HZ
                self._dispatch(second, floor((civil_minute + (second - now) / 60.) / 60.), people)
        frame = bytearray(SIZE)
        frame[:4] = bytes((1, len(self.main), len(self.cross), 0))
        for group, start in ((self.main, 0), (self.cross, CAPACITY)):
            for slot, trip in enumerate(group, start):
                trip.pack(frame, slot)
        self.frame = bytes(frame)
        return self.frame
