"""Paper Jam doubles. The club alone advances the physical playfield and pays the pair."""

from copy import deepcopy
import math
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import (
    AUDIENCE, COUNTDOWN, JOIN, LEAVE, LOOK, OPERATOR, PLAYING, POLL, WATCH, WIN, TwoHands,
)
from paper_physics import HZ, Table

PAPER = 40
BUTTONS = 16  # bit 0 is one's own flipper, bit 1 is the right player's spring
DRAINED = 5
# Generation, phase, role, seconds, prize, spectators, switch bits, contributions,
# balls remaining, simulation tick, score, centre and velocity, then 12 dial readings.
REPLY = struct.Struct("<I8BII4f12B")
OFF = bytes(REPLY.size)
LIMIT = 120


def dial(value, maximum=1.):
    return min(255, max(0, round(value * 255 / maximum)))


class Cabinet(TwoHands):
    ledger = "paper_prize"
    off = OFF
    abandoned = 6

    @staticmethod
    def reached(row):
        # West visiting machine, local z 39.88 less the 9.795 m passage offset.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] >= 12.38 - POSE_EPS
            and math.hypot(row[1] - 12.38, row[3] - 30.085) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.table = Table()
        self.buttons = self.flips = 0

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.deadline = self.start + LIMIT
        if self.phase != PLAYING:
            return
        end = min(int((now - self.start) * HZ + 1e-6), LIMIT * HZ)
        board = self.table
        while self.ticks < end:
            self.ticks += 1
            board.tick(bool(self.buttons & 1), bool(self.buttons & 2), bool(self.buttons & 4))
            self.flips |= self.buttons & 3
            # A full launch can light all three bumpers before a player has
            # made a single save. At least one rising stapler has to connect.
            if board.points >= 1000 and self.flips == 3 and board.returns:
                self.settle(house)
                self.curtain(now)
                self.finish(WIN, now)
                return
            if not board.balls:
                self.finish(DRAINED, now)
                return
        if now >= self.deadline:
            self.finish(DRAINED, now)

    def curtain(self, now):
        # Give the last hit a quarter-speed follow-through. Only the club
        # chooses the trajectory. The live board and the score are sealed.
        sample = deepcopy(self.table)
        self.reel = []
        self.strike = now
        for _ in range(73):
            if sample.waiting and self.reel:
                break
            self.reel.append((sample.x, sample.y, sample.vx, sample.vy, *sample.lift))
            sample.tick(*sample.held, False)

    def snapshot(self, now, seat=None):
        t = self.table
        flags = (
            int(t.waiting) | int(t.pulling) << 1 | int(t.gate_open) << 2
            | int(t.skill) << 3 | ((self.buttons & 3) << 4)
        )
        x, y, vx, vy, left, right = t.x, t.y, t.vx, t.vy, *t.lift
        lights = t.lights
        if self.phase == WIN:
            frame = max(0, int((now - self.strike) * HZ / 4))
            x, y, vx, vy, left, right = self.reel[min(frame, len(self.reel) - 1)]
            lights = (1, 3, 7)[min(2, frame // 18)]
        public = seat is None
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), int(seat in self.paid),
            0 if public else sum(role == AUDIENCE for role in self.roles.values()),
            flags, self.flips | (t.returns << 2), t.balls,
            self.ticks, t.points, x, y, vx, vy,
            dial(t.charge), dial(left), dial(right), *(dial(v, .16) for v in t.flash),
            *(dial(v, .18) for v in t.sling), dial(t.overtime, 10.), dial(t.bonus, 1.35),
            t.stamp, lights,
        )

    def answer(self, club, seat, command, now):
        op, kind, generation, seq = ACTION.unpack(command)
        if op != PAPER:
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
        elif (
            kind not in range(BUTTONS, BUTTONS + 4) or not seq
            or self.roles[seat] == AUDIENCE or (kind & 2 and self.roles[seat] != OPERATOR)
        ):
            return OFF
        self.touched[seat] = now
        role = self.roles[seat]
        if role != AUDIENCE:
            # Never backdate a button change into the part of the trajectory
            # that elapsed while the command was in flight.
            self.advance(club.house, now)
            if seq > self.sequence[seat]:
                self.sequence[seat] = seq
                if self.phase == PLAYING:
                    if role == OPERATOR:
                        self.buttons = (self.buttons & 1) | ((kind & 3) << 1)
                    else:
                        self.buttons = (self.buttons & 6) | (kind & 1)
        return self.snapshot(now, seat)
