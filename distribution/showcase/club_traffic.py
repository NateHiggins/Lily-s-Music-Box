"""Ward-local road timetable for an authoritative club. Caller holds its lock.

The portable server has no game asset tree. test_club_traffic checks this
compact roster against ward_streets.gd, traffic_timetable.gd and the stock.
"""

from copy import copy
from math import ceil, cos, inf, pi, sin, sqrt
import struct

MOTORS = (
    (-184, -148, 54), (-143, -150, -18), (-143, 32, 100), (72, -205, -97),
    (143, 26, 116), (200, -116, -30), (0, 118, 229), (0, -230, -142),
)
SHIFTS = (
    (2, 1, 14, 0), (0, 2, 1), (1, 0), (0, 1, 0),
    (2, 14), (1, 0), (6, 0, 1), (1, 14),
)
EXTENTS = {
    0: (-2.05, 1.95), 1: (-1.75, 1.5), 2: (-2.45, 2.18),
    6: (-1.05, .9), 14: (-2.05, 1.95),
}
OFFSET = 2280.
CRUISE, BEND, RAMP = 5., 2., 1.5
RUN = (BEND + CRUISE) * RAMP * .5
RELEASE, DECEL, CLEARANCE, WIDTH = 2.8, 7., 1.1, 1.62
BUMPER = 1.65
HZ, STALL = 30, .8
BRAKE, QUEUED = 128, 64
RECORD = struct.Struct("<HB")


class Lane:
    def __init__(self, line):
        self.x, self.first, self.last = line
        self.radius = 1.23 if not self.x else 1.40 if self.x == 72 else 1.65
        self.span = self.last - self.first
        arc = pi * self.radius
        self.straight = 2 * RAMP + (self.span - 2 * RUN) / CRUISE
        self.half_time = self.straight + arc / BEND
        self.half_road = self.span + arc
        self.length = 2 * self.half_road

    def pose(self, travel):
        """Centre X,Z and unit forward vector, matching road_pose's local +X."""
        along = travel % self.length
        sign = 1. if along < self.half_road else -1.
        along %= self.half_road
        origin = self.first if sign > 0 else self.last
        if along < self.span:
            return self.x - sign * self.radius, origin + sign * along, 0., sign
        angle = (along - self.span) / self.radius
        fx, fz = sign * sin(angle), sign * cos(angle)
        return (self.x - self.radius * fz, origin + sign * self.span + self.radius * fx,
                fx, fz)


class Car:
    def __init__(self, lane, group, slot, index):
        self.lane, self.kind, self.index = lane, group[slot], index
        self.rear, self.front = EXTENTS[self.kind]
        self.departure = RAMP + (.36 * lane.span - RUN) / CRUISE
        self.departure += 2 * lane.half_time * slot / len(group)

    def scheduled(self, now):
        lane = self.lane
        halves, t = divmod(now + self.departure, lane.half_time)
        road = halves * lane.half_road
        if t >= lane.straight:
            return road + lane.span + (t - lane.straight) * BEND
        if t < RAMP:
            return road + t * (BEND + t)
        back = lane.straight - t
        if back < RAMP:
            return road + lane.span - back * (BEND + back)
        return road + RUN + (t - RAMP) * CRUISE

    def seed(self, now, walkers):
        self.travel = self.scheduled(now)
        self.speed = (self.travel - self.scheduled(now - .05)) * 20.
        if not walkers:
            return
        # A newly visible car may back up only before its first sample.
        for _ in range(24):
            x, z, fx, fz = self.lane.pose(self.travel)
            for px, _, pz in walkers:
                dx, dz = px - x, pz - z
                if (abs(dx * fz - dz * fx) < WIDTH
                        and self.rear - .45 < dx * fx + dz * fz < self.front + CLEARANCE):
                    break
            else:
                return
            self.travel -= .42
            self.speed = 0.

    def stop_room(self, remaining, walkers):
        x, z, fx, fz = self.lane.pose(self.travel)
        nose = self.front + CLEARANCE
        if remaining > 5.:
            room = inf
            for px, _, pz in walkers:
                ahead = (pz - z) * fz
                if 0. < ahead < 9. and abs(px - x) < WIDTH:
                    room = min(room, max(0., ahead - nose))
            return room
        # Sweep the nose around both ends; only sample the arc once even
        # when several pedestrians occupy the same crossing.
        near = [(px, pz) for px, py, pz in walkers
                if (px - x)**2 + py**2 + (pz - z)**2 <= 81.]
        if near:
            for i in range(13):
                x, z, fx, fz = self.lane.pose(self.travel + i * .42)
                for px, pz in near:
                    dx, dz = px - x, pz - z
                    if 0. < dx * fx + dz * fz < nose and abs(dx * fz - dz * fx) < WIDTH:
                        return max(0., (i - 1) * .42)
        return inf

    def advance(self, now, dt, lead_travel, walkers):
        lane = self.lane
        along = self.travel % lane.half_road
        remaining = lane.span - along
        stop = self.stop_room(remaining, walkers) if walkers else inf
        room = (lead_travel - self.travel) % lane.length - self.spacing
        self.flags = (BRAKE if stop < 4. else 0) | (QUEUED if room < 3.6 else 0)
        if not dt:
            return
        goal = self.scheduled(now)
        want = goal - self.travel
        if want > lane.length:
            # Shed whole late laps without changing anyone's visible pose.
            want %= lane.length
            self.travel = goal - want
        clear = max(0., min(along, remaining))
        limit = min(7., sqrt(BEND * BEND + 8. * clear) + .3, self.speed + RELEASE * dt)
        step = min(max(0., want), limit * dt)
        allowance = max(0., min(stop, room))
        if allowance < 6.:
            # Integrate braking to rest. Even a stopped leader at the seam
            # is guaranteed its full rear bumper and following distance.
            halt = sqrt(2. * allowance / DECEL)
            t = min(dt, halt)
            step = min(step, DECEL * t * (halt - .5 * t))
        self.travel += step
        self.speed = step / dt


class Fleet:
    def __init__(self):
        lanes = [Lane(line) for line in MOTORS]
        # The day shift keeps indices 0..7. Remaining shifts are grouped
        # by lane. With no passing, each car has one permanent leader.
        self.cars = [Car(lane, group, 0, i)
                     for i, (lane, group) in enumerate(zip(lanes, SHIFTS))]
        for car, group in zip(self.cars[:len(lanes)], SHIFTS):
            tail = car
            for slot in range(1, len(group)):
                lead = Car(car.lane, group, slot, len(self.cars))
                self.cars.append(lead)
                tail.leader = lead.index
                tail = lead
            tail.leader = car.index
        for car in self.cars:
            car.spacing = car.front - self.cars[car.leader].rear + BUMPER
        self.last = None

    def fork(self):
        """A block splits an active street without moving the cars already on screen."""
        result = copy(self)
        # Only lanes and the last frame are shared. Both are read-only.
        result.cars = [copy(car) for car in self.cars]
        return result

    def sample(self, elapsed_seconds, walkers):
        """Advance once for this club instant. Return the immutable 64-byte street."""
        now = OFFSET + elapsed_seconds
        gap = now - self.last if self.last is not None else inf
        reset = gap > STALL + 1e-9 or gap < -.35
        if not reset and gap <= 0.:
            return self.frame
        people = [p for p in walkers if abs(p[1]) <= 2.2]
        if reset:
            for car in self.cars:
                car.seed(now, people)
        count = 1 if reset else max(1, ceil(gap * HZ - 1e-8))
        dt = 0. if reset else gap / count
        for i in range(count - 1, -1, -1):
            # Freeze the previous bumper positions before any driver moves.
            before = [car.travel for car in self.cars]
            for car in self.cars:
                car.advance(now - i * dt, dt, before[car.leader], people)
        data = bytearray(1 + RECORD.size * len(self.cars))
        data[0] = 1
        for car in self.cars:
            cm = round((car.travel % car.lane.length) * 100)
            if cm >= car.lane.length * 100:
                cm = 0
            RECORD.pack_into(data, 1 + RECORD.size * car.index, cm,
                             car.flags | round(car.speed * 8))
        self.last = now
        self.frame = bytes(data)
        return self.frame
