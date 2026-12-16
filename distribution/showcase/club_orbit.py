"""Brass Orbit. Shared exhibition on club time, with no purse or prize."""

import math
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import COUNTDOWN, PLAYERS, PLAYING, POLL, WIN, SharedCabinet

ORBIT = 46
AIM, HOLD, RELEASE, CANCEL = 4, 5, 6, 7
TURN_SECONDS = 25.
ARC_TIME, CLEARANCE = 1.45, .034
PINS = ((0., 0), (-.228, 0), (.228, 0), (-.132, 1), (.132, 1), (-.263, 2), (0., 2), (.263, 2))
TIERS, DROPS = (1.096, 1.206, 1.330), (.160, .0, -.160)
# Generation; phase, role, seconds, attendance, capacity, player, round, toss,
# hand, flags (tie/held/airborne/touched), result+1, double+1; clock, aim,
# charge, flight age; four scores, distances in tenths of mm, tie runs, ranks;
# turn token. No private seat numbers. 255 indicates an unassigned rank.
REPLY = struct.Struct("<I12B4f4H4H4H4BI")
OFF = bytes(REPLY.size)


class Cabinet(SharedCabinet):
    action = ORBIT
    honor = 1 << 4
    ledger = None
    off = OFF

    @staticmethod
    def reached(row):
        # East pier facing west, passage-local z 49.45 minus 9.795 m.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] <= 15.62 + POSE_EPS
            and math.hypot(row[1] - 15.62, row[3] - 39.655) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.player = self.toss = self.hand = self.turn = 0
        self.round_no = 1
        self.scores = [0] * 4
        self.accuracy = [0] * 4
        self.runs = [0] * 4
        self.ranks = []
        self.order = list(range(self.capacity))
        self.tie = False
        self.clock = 0.
        self.reset_ring()

    def reset_ring(self):
        self.held = self.launched = None
        self.aim = self.charge = self.elapsed = 0.
        self.result = -1
        self.touched_peg = False

    @property
    def star(self):
        return -1 if self.tie else (1, 4, 6)[self.round_no - 1]

    def answer(self, club, seat, command, now):
        op, kind, generation, word = ACTION.unpack(command)
        if op == ORBIT and kind in (AIM, HOLD, RELEASE, CANCEL):
            # High 12 bits identify this ring. The next 10 are a serial.
            # Keep the low 10 bits (absolute aim) out of the replay check.
            token, serial, mm = word >> 20, (word >> 10) & 1023, word & 1023
            if not token or not serial or mm > 600:
                return OFF
            role = self.roles.get(seat)
            if role not in PLAYERS or generation != self.generation:
                return OFF
            if (self.phase != PLAYING or self.launched is not None or token != self.turn
                    or role != PLAYERS[self.player]):
                # Return the authoritative view to a player with a late input.
                # Never consume a future serial or queue a control for later.
                command = ACTION.pack(op, POLL, generation, 0)
            else:
                # Club.lock spans validation through the synchronous press().
                self.control_aim = (mm - 300) * .001
                command = ACTION.pack(op, kind, generation, word >> 10)
        return super().answer(club, seat, command, now)

    @staticmethod
    def allowed(role, kind):
        return kind in (AIM, HOLD, RELEASE, CANCEL)

    def press(self, role, kind, house, now):
        if kind == CANCEL:
            self.held = None
            self.charge = 0.
            return
        if kind == RELEASE and self.held is None:
            return
        self.aim = self.control_aim
        if kind == HOLD and self.held is None:
            self.held = now
        elif kind == RELEASE:
            self.held = None
            self.launched = now
            self.contact = now + .5 + .28 * self.charge
            self.deadline = self.contact + .84

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.turn = 1
            self.deadline = self.start + TURN_SECONDS
        if self.phase != PLAYING:
            return
        self.clock = now - self.start
        if self.launched is not None:
            self.elapsed = now - self.launched
            if now >= self.contact and not self.touched_peg:
                # Crossing is evaluated at the lip, even if the first poll
                # arrives later, when a moving peg has already swept away.
                self.touch(self.contact - self.start)
            if now >= self.deadline:
                self.reset_ring()
                self.next_ring(now)
                if self.phase == WIN:
                    # A ranked finish plus at least one scoring throw.
                    # A tie-break hit alone adds no points.
                    scorers = {PLAYERS[i] for i, score in enumerate(self.scores) if score}
                    with house.db:
                        self.stamp(house, scorers)
        elif now >= self.deadline:
            self.reset_ring()
            self.finish(self.abandoned, now)
        elif self.held is not None:
            self.charge = 1. - abs(((now - self.held) / ARC_TIME) % 2. - 1.)

    def touch(self, clock):
        self.touched_peg = True
        row = 0 if self.charge < .35 else 1 if self.charge < .65 else 2
        depth = max(-.22, min(.22, (.5 - self.charge) * .16 / .30))
        sway = 0. if self.tie else (0., .018, .036)[self.round_no - 1]
        nearest = math.inf
        for index, (x, tier) in enumerate(PINS):
            if tier:
                x += sway * math.sin(clock * 2.2 + tier)
            distance = math.hypot(self.aim - x, TIERS[row] - TIERS[tier], depth - DROPS[tier])
            if distance < nearest:
                nearest, best = distance, index
        self.accuracy[self.player] = math.floor(nearest * 10000. + .5)
        self.result = best if nearest <= CLEARANCE + 1e-9 else -1
        if self.tie:
            self.runs[self.player] += 1
        elif self.result >= 0:
            self.scores[self.player] += (PINS[best][1] + 1) * (20 if best == self.star else 10)

    def next_ring(self, now):
        if not self.tie and self.toss == 0:
            self.toss = self.hand = 1
        else:
            self.toss = 0
            self.hand = 1 - self.hand if self.tie else 0
            index = self.order.index(self.player) + 1
            if index < len(self.order):
                self.player = self.order[index]
            elif self.round_no < 3:
                self.round_no += 1
                self.player = 0
            else:
                self.rank(now)
        if self.phase != PLAYING:
            return
        if self.turn == 4095:
            # A precision deadlock cannot re-use any earlier turn token.
            self.finish(self.abandoned, now)
            return
        self.turn += 1
        self.deadline += TURN_SECONDS

    def rank(self, now):
        if not self.tie:
            self.ranks = list(self.order)
            self.accuracy = [0] * 4
        self.ranks.sort(key=lambda i: (-self.scores[i], -self.runs[i], self.accuracy[i]))
        best = self.ranks[0]
        self.order = [i for i in self.order if self.scores[i] == self.scores[best]
                      and self.accuracy[i] == self.accuracy[best]]
        if len(self.order) == 1:
            self.player = best
            self.finish(WIN, now)
        else:
            self.tie = True
            self.player = self.order[0]

    def snapshot(self, now, seat=None):
        public = seat is None
        flags = (int(self.tie) | int(self.held is not None) << 1
                 | int(self.launched is not None) << 2 | int(self.touched_peg) << 3)
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), self.attendance(public), self.capacity,
            self.player, self.round_no, self.toss, self.hand, flags, self.result + 1, self.star + 1,
            self.clock, self.aim, self.charge, self.elapsed, *self.scores, *self.accuracy,
            *self.runs, *(self.ranks + [255] * (4 - len(self.ranks))),
            self.turn if not public and self.phase == PLAYING else 0,
        )
