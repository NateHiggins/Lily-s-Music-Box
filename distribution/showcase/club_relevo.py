"""¡Relevo! Club-timed control track for a shared 30 Hz cabinet.

Every player runs the same deterministic match. No score, wallet adjustment
or claim to have won travels in either direction.
"""

from collections import deque
import math
import struct

from club_house import ARCADE, POSE_EPS
from club_wyrm import AUDIENCE, COUNTDOWN, PLAYERS, PLAYING, WAITING, WATCH, SharedCabinet

RELEVO = 44
FINISH = 13
HELD = 128
CLOSED, TIMEOUT = 4, 5
HZ, LIMIT = 30, 18000
HISTORY = 64
# Generation, phase, role, seconds, audience, player mask, finished mask,
# row count, last tick and up to 64 rows in oldest-first order. Each row
# is four bytes in player order (roles 1, 2, 4, 5), padded with zeroes.
REPLY = struct.Struct("<IBBH4BI256s")
OFF = bytes(REPLY.size)


class Cabinet(SharedCabinet):
    action = RELEVO
    ledger = "relevo_prize"
    off = OFF
    abandoned = 6

    @staticmethod
    def reached(row):
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] >= 12.38 - POSE_EPS
            and math.hypot(row[1] - 12.38, row[3] - 40.425) <= 3.4 + POSE_EPS
        )

    def join(self, house, seat, kind, now):
        # Watching from the start gives the observer the entire input tape.
        # A late spectator cannot reconstruct a match from its tail alone.
        if kind == WATCH and seat not in self.roles and not (
            self.phase == WAITING or self.phase == COUNTDOWN and now < self.start
        ):
            return False
        joined = super().join(house, seat, kind, now)
        if joined and self.phase in (WAITING, COUNTDOWN):
            self.players = sum(1 << PLAYERS.index(r) for r in self.roles.values() if r != AUDIENCE)
        return joined

    def new_game(self):
        self.tape = deque(maxlen=HISTORY)
        self.held = bytearray(4)
        self.pending = [deque() for _ in PLAYERS]
        self.players = self.finished = 0

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.deadline = self.start + LIMIT / HZ
        if self.phase != PLAYING:
            return
        end = min(int((now - self.start) * HZ + 1e-6), LIMIT)
        while self.ticks < end:
            for i, queue in enumerate(self.pending):
                if queue:
                    self.held[i] = queue.popleft()
            self.tape.append(bytes(self.held))
            self.ticks += 1
        if self.ticks == LIMIT:
            self.finish(TIMEOUT, now)

    def allowed(self, role, kind):
        return kind == FINISH or kind >= HELD

    def press(self, role, kind, house, now):
        index = PLAYERS.index(role)
        bit = 1 << index
        if self.finished & bit:
            return
        queue = self.pending[index]
        if kind == FINISH:
            self.finished |= bit
            queue.clear()
            self.held[index] = 0
            if self.finished == self.players:
                self.finish(CLOSED, now)
            return
        mask = kind & 127
        if mask == (queue[-1] if queue else self.held[index]):
            return
        # Preserve a tap and release arriving between ticks. Limit the
        # backlog to two rows so stale input cannot latch a moving stick.
        if len(queue) == 2:
            queue.pop()
        queue.append(mask)

    def snapshot(self, now, seat=None):
        public = seat is None
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), self.attendance(public),
            self.players, 0 if public else self.finished, 0 if public else len(self.tape),
            self.ticks, b"" if public else b"".join(self.tape),
        )
