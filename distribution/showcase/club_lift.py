"""Run the Car. A shared shift on the east bank, one button per landing."""

from dataclasses import dataclass
import math
import secrets
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import COUNTDOWN, CRASH, PLAYERS, PLAYING, WIN, SharedCabinet

LIFT = 69
SEND = 4
SHIFT, PATIENCE = 75., 18.
TRAVEL, DOORS = .55, .85
# Generation, phase, role, seconds, capacity, attendance, car in 32nds,
# doors, three stops + 1, delivered, stairs, contribution mask, two zeros,
# three riders (from, to, aboard, patience, request lo and hi), zero.
REPLY = struct.Struct("<I34B")
OFF = bytes(REPLY.size)


@dataclass
class Rider:
    origin: int
    destination: int
    token: int
    expires: float
    aboard: bool = False

    @property
    def stop(self):
        return self.destination if self.aboard else self.origin


class Cabinet(SharedCabinet):
    action = LIFT
    ledger = None
    off = OFF

    @staticmethod
    def reached(row):
        # Passage-local MARKS[5], less the arcade's 9.795 m offset.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] <= 15.62 + POSE_EPS
            and math.hypot(row[1] - 15.62, row[3] - 45.585) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.elapsed = 0.
        self.at = 1
        self.open = False
        self.motion_due = math.inf
        self.queue = []
        self.delivered = self.stairs = self.served = self.token = 0
        self.pickups = [0] * self.capacity
        self.jobs = [0] * self.capacity
        self.riders = []
        for _ in range(3):
            self.riders.append(self.next_rider(0.))

    def next_rider(self, when):
        # Reserve both floors until drop-off. Rotate calls through the crew,
        # breaking ties at random. Each rider needs two different operators.
        free = list(range(8))
        for rider in self.riders:
            free.remove(rider.origin)
            free.remove(rider.destination)
        secrets.SystemRandom().shuffle(free)
        n = self.capacity
        origin = min(free, key=lambda f: (self.pickups[f % n], self.jobs[f % n], f == self.at))
        # On a tie, give a transfer to someone who already has a pickup.
        # At a table of three, using both 2 and 5 for transfers would leave
        # the third operator with no initial pickup of their own.
        destination = min((f for f in free if f % n != origin % n),
                          key=lambda f: (self.jobs[f % n], -self.pickups[f % n]))
        self.pickups[origin % n] += 1
        self.jobs[origin % n] += 1
        self.jobs[destination % n] += 1
        self.token += 1
        return Rider(origin, destination, self.token, when + PATIENCE)

    @staticmethod
    def allowed(role, kind):
        return kind == SEND

    def answer(self, club, seat, command, now):
        op, kind, generation, word = ACTION.unpack(command)
        if op == LIFT and kind == SEND:
            serial, token, floor = word >> 19, (word >> 3) & 65535, word & 7
            if not serial or not token:
                return OFF
            # SharedCabinet consumes only the serial. A replay with a changed
            # floor or token is still a replay. A tap cannot anticipate a new
            # request on the very packet which advances the car.
            self.button = (token, floor) if self.phase == PLAYING and token <= self.token else None
            command = ACTION.pack(op, kind, generation, serial)
        return super().answer(club, seat, command, now)

    def press(self, role, kind, house, now):
        r = next((r for r in self.riders if (r.token, r.stop) == self.button), None)
        if (r is None or r.stop in self.queue
                or role != PLAYERS[r.stop % self.capacity]):
            return
        r.expires = math.inf
        self.queue.append(r.stop)
        if len(self.queue) == 1 and not self.open:
            self.depart(self.elapsed)

    def depart(self, when):
        self.open = False
        self.motion_due = math.inf
        if self.queue:
            self.motion_due = when + abs(self.queue[0] - self.at) * TRAVEL
            if self.motion_due == when:
                self.arrive(when)

    def arrive(self, when):
        self.at = self.queue.pop(0)
        self.open = True
        self.motion_due = when + DOORS
        self.served |= 1 << (self.at % self.capacity)
        rider = next(r for r in self.riders if r.stop == self.at)
        if rider.aboard:
            self.delivered += 1
            self.replace(rider, when)
        else:
            rider.aboard = True
            self.token += 1
            rider.token = self.token

    def replace(self, rider, when):
        index = self.riders.index(rider)
        self.riders.pop(index)
        # Preserve physical rider slots. Two pickups can still be in transit.
        self.riders.insert(index, self.next_rider(when))

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.deadline = self.start + SHIFT
        if self.phase != PLAYING:
            return
        # Process arrivals and missed calls in real order even over a long
        # frame. Neither button spam nor the number of watchers changes speed.
        self.elapsed = min(SHIFT, now - self.start)
        while True:
            first = min(self.riders, key=lambda r: r.expires)
            when = min(first.expires, self.motion_due)
            if when > self.elapsed:
                break
            if first.expires == when:
                self.stairs += 1
                self.replace(first, when)
            elif self.open:
                self.depart(when)
            else:
                self.arrive(when)
        if now >= self.deadline:
            self.finish(WIN if self.delivered else CRASH, now)

    def snapshot(self, now, seat=None):
        public = seat is None
        role = self.roles.get(seat, 0)
        reveal = role in PLAYERS and self.phase == PLAYING
        details = []
        for rider in self.riders:
            token = rider.token if reveal else 0
            patience = math.ceil(rider.expires - self.elapsed) if math.isfinite(rider.expires) else 0
            details.extend((rider.origin, rider.destination, rider.aboard, patience,
                            token & 255, token >> 8))
        at = self.at
        if self.queue and not self.open:
            target = self.queue[0]
            at = target + math.copysign((self.motion_due - self.elapsed) / TRAVEL, self.at - target)
        stops = [f + 1 for f in self.queue] + [0] * (3 - len(self.queue))
        return REPLY.pack(
            0 if public else self.generation, self.phase, role,
            max(0, math.ceil(self.deadline - now)), self.capacity, self.attendance(public),
            round(at * 32), self.open, *stops, self.delivered, self.stairs, self.served,
            0, 0, *details, 0,
        )
