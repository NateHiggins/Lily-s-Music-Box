"""Sand-Glass Memory at the Gilded Moth. Only seen tiles leave the club."""

import math
import secrets
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import COUNTDOWN, CRASH, PLAYERS, PLAYING, POLL, WIN, SharedCabinet

MEMORY = 47
POINT, FLIP = 4, 5
TURN_SECONDS, PEEK_SECONDS = 15., 1.25
MAX_ATTEMPTS = 40
# Generation, phase, role, seconds, capacity, attendance, active seat, tries,
# matches, first+1, second+1, cursor, print, turn, permanent mask, visible faces.
REPLY = struct.Struct("<I12BHH16B")
OFF = bytes(REPLY.size)


class Cabinet(SharedCabinet):
    action = MEMORY
    ledger = None
    off = OFF

    @staticmethod
    def reached(row):
        # East bank facing west. The counter is at passage-local z 45.34.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] <= 15.62 + POSE_EPS
            and math.hypot(row[1] - 15.62, row[3] - 35.545) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.deck = list(range(1, 9)) * 2
        secrets.SystemRandom().shuffle(self.deck)
        self.print_index = secrets.randbelow(6)
        self.turn = self.player = self.cursor = 0
        self.attempts = self.matched = self.mask = 0
        self.first = self.second = -1

    @staticmethod
    def allowed(role, kind):
        return kind in (POINT, FLIP)

    def answer(self, club, seat, command, now):
        op, kind, generation, word = ACTION.unpack(command)
        if op == MEMORY and kind in (POINT, FLIP):
            token, serial = word >> 16, (word >> 4) & 4095
            role = self.roles.get(seat)
            if (not token or not serial or generation != self.generation
                    or role not in PLAYERS):
                return OFF
            if (self.phase != PLAYING or self.second >= 0 or token != self.turn
                    or role != PLAYERS[self.player]):
                # No buffered taps during the reveal. Even a guessed next
                # token can't preload a flip or consume somebody's turn.
                command = ACTION.pack(op, POLL, generation, 0)
            else:
                # Club.lock covers the entire answer, including press().
                # Keep tile bits out of the per-seat replay sequence.
                self.tile = word & 15
                command = ACTION.pack(op, kind, generation, word >> 4)
        return super().answer(club, seat, command, now)

    def press(self, role, kind, house, now):
        self.cursor = self.tile
        if kind == POINT or self.mask & (1 << self.tile) or self.first == self.tile:
            return
        if self.first < 0:
            self.first = self.tile
            self.pass_turn(now)
            return
        self.second = self.tile
        self.attempts += 1
        if self.deck[self.first] == self.deck[self.second]:
            self.mask |= (1 << self.first) | (1 << self.second)
            self.matched += 1
        self.deadline = now + PEEK_SECONDS

    def pass_turn(self, now):
        self.turn += 1
        self.player = (self.player + 1) % self.capacity
        self.deadline = now + TURN_SECONDS

    def finish(self, phase, now):
        self.first = self.second = -1
        super().finish(phase, now)

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.turn = 1
            self.deadline = self.start + TURN_SECONDS
        if self.phase != PLAYING or now < self.deadline:
            return
        if self.second < 0:
            self.finish(self.abandoned, now)
        elif self.matched == 8:
            self.finish(WIN, now)
        elif self.attempts >= MAX_ATTEMPTS:
            self.finish(CRASH, now)
        else:
            self.first = self.second = -1
            self.pass_turn(now)

    def snapshot(self, now, seat=None):
        public = seat is None
        visible = [
            value if self.mask & (1 << i) or i in (self.first, self.second) else 0
            for i, value in enumerate(self.deck)
        ]
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), self.capacity, self.attendance(public),
            self.player, self.attempts, self.matched, self.first + 1, self.second + 1,
            self.cursor, self.print_index, self.turn if not public and self.phase == PLAYING else 0,
            self.mask, *visible,
        )
