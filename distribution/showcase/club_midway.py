"""Lily's Midway relay. The club drives one belt and alternates the jump pedal."""

from dataclasses import dataclass
import math
import random
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import (
    AUDIENCE, COUNTDOWN, JOIN, LEAVE, LOOK, PLAYING, POLL, WATCH, WIN, TwoHands,
)

MIDWAY = 43
JUMP = 16
OUT_OF_TICKETS = 5
GOAL = 12
LIMIT = 30
# Generation, phase, role, seconds, paid, spectators, tickets, notes, clears,
# tick, distance, belt speed, jump height, remaining airtime. Four racks follow:
# belt x, kind (255 if empty), hit/taken/passed bits, compression, pedal number.
REPLY = struct.Struct("<I8BI4f" + "f4B" * 4)
OFF = bytes(REPLY.size)
EMPTY = (0., 255, 0, 0, 0)

# Same glass coordinates and fixed step as showcase/midway_track.gd.
HZ = 120
STEP = 1. / HZ
RUNNER = 148.
FLIGHT = .84
APEX = 141.
DRUM, JACK, PAIR = range(3)
WIDTHS = (28., 22., 51.)


@dataclass
class Obstacle:
    x: float
    kind: int
    role: int
    hit: bool = False
    taken: bool = False
    passed: bool = False
    compression: float = 0.

    def top(self):
        if self.kind == DRUM:
            return 56.
        if self.kind == JACK:
            t = min(1., max(0., (500. - self.x) / 150.))
            return 16. + 62. * t * t * (3. - 2. * t)
        return 48.

    def rack(self):
        flags = self.hit | self.taken << 1 | self.passed << 2
        return self.x, self.kind, flags, round(self.compression * 255), self.role


class Track:
    def __init__(self, course):
        self.rng = random.Random(course)
        self.obstacles = []
        self.tickets = 3
        self.notes = self.cleared = 0
        self.distance = self.height = self.airtime = self.buffer = 0.
        self.speed = 244.
        self.next = 620.
        self.next_role = 1
        self.feed()

    def feed(self):
        # The shortest gap is 305.52 px, so the -80..800 belt fits four racks.
        while self.next - self.distance < 800.:
            kind = DRUM if self.next == 620. else self.rng.randint(
                DRUM, JACK if self.next < 4200. else PAIR
            )
            self.obstacles.append(Obstacle(self.next - self.distance, kind, self.next_role))
            self.next_role = 3 - self.next_role
            self.next += self.rng.uniform(1.14, 1.48) * min(420., self.speed + 24.)

    @property
    def turn(self):
        return next(item.role for item in self.obstacles if not item.hit and not item.passed)

    def jump(self, role):
        if role == self.turn:
            self.buffer = .105

    def step(self):
        if not self.tickets:
            return
        if self.buffer > 0. and not self.airtime:
            self.airtime = FLIGHT
            self.buffer = 0.
        self.buffer = max(0., self.buffer - STEP)
        self.airtime = max(0., self.airtime - STEP)
        t = self.airtime / FLIGHT
        self.height = 4. * APEX * t * (1. - t)
        self.speed = min(420., 244. + self.distance * .009)
        self.distance += self.speed * STEP
        for item in self.obstacles:
            item.x -= self.speed * STEP
            if item.hit:
                item.compression = min(1., item.compression + STEP / .15)
                continue
            if item.passed:
                continue
            dx = item.x - RUNNER
            if abs(dx) < 24. and self.height > 126. and not item.taken:
                item.taken = True
                self.notes += 1
            extent = WIDTHS[item.kind] + 16.
            if dx < -extent:
                item.passed = True
                self.cleared += 1
            elif dx < extent and self.height < item.top() - 3.:
                item.hit = True
                self.tickets -= 1
            else:
                continue
            # A buffered second tap must never fire on the next player's turn.
            self.buffer = 0.
        if self.obstacles[0].x < -80.:
            self.obstacles.pop(0)
        self.feed()


class Cabinet(TwoHands):
    ledger = "midway_prize"
    off = OFF
    abandoned = 6

    @staticmethod
    def reached(row):
        # East visiting machine, local z 46.55 less the 9.795 m passage offset.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] <= 15.62 + POSE_EPS
            and math.hypot(row[1] - 15.62, row[3] - 36.755) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.track = Track(self.generation)

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.deadline = self.start + LIMIT
        if self.phase != PLAYING:
            return
        end = min(int((now - self.start) * HZ + 1e-6), LIMIT * HZ)
        while self.ticks < end:
            self.ticks += 1
            self.track.step()
            if self.track.cleared == GOAL:
                self.settle(house)
                self.finish(WIN, now)
                return
            if not self.track.tickets:
                self.finish(OUT_OF_TICKETS, now)
                return
        if now >= self.deadline:
            self.finish(self.abandoned, now)

    def snapshot(self, now, seat=None):
        track = self.track
        public = seat is None
        racks = [item.rack() for item in track.obstacles]
        racks.extend([EMPTY] * (4 - len(racks)))
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), int(seat in self.paid),
            0 if public else sum(role == AUDIENCE for role in self.roles.values()),
            track.tickets, track.notes, track.cleared, self.ticks, track.distance,
            track.speed, track.height, track.airtime, *(n for rack in racks for n in rack),
        )

    def answer(self, club, seat, command, now):
        op, kind, generation, seq = ACTION.unpack(command)
        if op != MIDWAY:
            return OFF
        if kind == LOOK:
            if generation or seq or not self.phase or seat in self.roles:
                return OFF
            if any(club.house.apart(seat, member) for member in self.roles):
                return OFF
            return self.snapshot(now)
        if kind in (JOIN, WATCH):
            if generation or seq or not self.join(club.house, seat, kind, now):
                return OFF
        elif generation != self.generation or seat not in self.roles:
            return OFF
        elif kind in (POLL, LEAVE):
            if seq:
                return OFF
            if kind == LEAVE:
                self.leave(seat, now)
                return OFF
        elif kind != JUMP or not seq or self.roles[seat] == AUDIENCE:
            return OFF
        self.touched[seat] = now
        role = self.roles[seat]
        if role != AUDIENCE:
            # Resolve every contact before deciding whose pedal is live.
            self.advance(club.house, now)
            if seq > self.sequence[seat]:
                self.sequence[seat] = seq
                if self.phase == PLAYING:
                    self.track.jump(role)
        return self.snapshot(now, seat)
