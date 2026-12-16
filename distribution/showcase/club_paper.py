"""Paper Jam. The club advances one physical playfield and pays the team."""

from copy import deepcopy
import math
import struct

from club_house import ARCADE, POSE_EPS
from club_wyrm import (
    COUNTDOWN, FOURTH, OPERATOR, PLAYING, STEER, THIRD, WIN, SharedCabinet,
)
from paper_physics import HZ, Table

PAPER = 40
BUTTONS = 16  # bit 0 is one's own flipper, bit 1 is the spring
NUDGE_LEFT, NUDGE_RIGHT = 20, 21
DRAINED = 5
# Generation, phase, role, seconds, prize, spectators, switch bits, contributions,
# balls remaining, simulation tick, score, centre and velocity, then 12 dial readings.
REPLY = struct.Struct("<I8BII4f12B")
OFF = bytes(REPLY.size)
LIMIT = 120


def dial(value, maximum=1.):
    return min(255, max(0, round(value * 255 / maximum)))


class Cabinet(SharedCabinet):
    action = PAPER
    honor = 1 << 1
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
        self.nudge_end = self.nudge_flag = 0
        self.engaged = set()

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
            # Count switch edges the physics actually sees, not keyboard
            # packets superseded before a tick or a nudge on a resting ball.
            if self.buttons & 1 and not board.held[0]:
                self.engaged.add(STEER)
            if self.buttons & 2 and not board.held[1]:
                self.engaged.add(OPERATOR)
            if board.pulling and not self.buttons & 4:
                self.engaged.add(THIRD if self.capacity > 2 else OPERATOR)
            board.tick(bool(self.buttons & 1), bool(self.buttons & 2), bool(self.buttons & 4))
            self.flips |= self.buttons & 3
            # A full launch can light all three bumpers before a player has
            # made a single save. At least one rising stapler has to connect.
            if board.points >= 1000 and self.flips == 3 and board.returns:
                self.settle(house, self.engaged)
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
        apex = min(range(len(self.reel)), key=lambda i: self.reel[i][1])
        # Finish lifting both bats even if a very close bumper cut the arc short.
        final = self.reel[apex][:4] + self.reel[-1][4:]
        self.reel = self.reel[:apex] + [final]

    def snapshot(self, now, seat=None):
        t = self.table
        flags = (
            int(t.waiting) | int(t.pulling) << 1 | int(t.gate_open) << 2
            | int(t.skill) << 3 | ((self.buttons & 3) << 4)
        )
        if self.phase == PLAYING and self.ticks < self.nudge_end:
            flags |= self.nudge_flag
        x, y, vx, vy, left, right = t.x, t.y, t.vx, t.vy, *t.lift
        lights = t.lights
        if self.phase == WIN:
            # A return can ricochet straight back off the lowest bumper.
            # Hold the real contact briefly, then freeze the winning arc at
            # its apex so every spectator can read it after all lamps light.
            frame = max(0, int((now - self.strike - .12) * HZ / 4))
            x, y, vx, vy, left, right = self.reel[min(frame, len(self.reel) - 1)]
            lights = (1, 3, 7)[min(2, frame // 18)]
        public = seat is None
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), int(seat in self.paid),
            self.attendance(public),
            flags, self.flips | (t.returns << 2), t.balls,
            self.ticks, t.points, x, y, vx, vy,
            dial(t.charge), dial(left), dial(right), *(dial(v, .16) for v in t.flash),
            *(dial(v, .18) for v in t.sling), dial(t.overtime, 10.), dial(t.bonus, 1.35),
            t.stamp, lights,
        )

    def allowed(self, role, kind):
        if role == FOURTH:
            return kind in (NUDGE_LEFT, NUDGE_RIGHT)
        if role == THIRD:
            return kind in (BUTTONS, BUTTONS | 2)
        if role == OPERATOR and self.capacity == 2:
            return BUTTONS <= kind < BUTTONS + 4
        return kind in (BUTTONS, BUTTONS | 1)

    def press(self, role, kind, house, now):
        if role == FOURTH:
            # Nudge only the moving ball, at most once per second. A shove
            # can rescue a drain but never scores or counts as a return.
            t = self.table
            if not t.waiting and self.ticks >= self.nudge_end:
                t.vx += -165. if kind == NUDGE_LEFT else 165.
                t.vy -= 115.
                t._limit()
                self.engaged.add(role)
                self.nudge_end = self.ticks + HZ
                self.nudge_flag = 64 if kind == NUDGE_LEFT else 128
        elif role == THIRD:
            self.buttons = (self.buttons & 3) | ((kind & 2) << 1)
        elif role == OPERATOR and self.capacity == 2:
            self.buttons = (self.buttons & 1) | ((kind & 3) << 1)
        else:
            mask = 1 if role == STEER else 2
            self.buttons = (self.buttons & ~mask) | (mask if kind & 1 else 0)
