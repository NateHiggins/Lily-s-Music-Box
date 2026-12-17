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
WINDOW = 2 * HZ
# Generation, phase, role, seconds, audience, player mask, finished mask,
# row count, last tick and up to 64 rows in oldest-first order. Each row
# is four bytes in player order (roles 1, 2, 4, 5), padded with zeroes.
REPLY = struct.Struct("<IBBH4BI256s")
OFF = bytes(REPLY.size)


class Cabinet(SharedCabinet):
    action = RELEVO
    honor = 1 << 3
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
        return super().join(house, seat, kind, now)

    @property
    def players(self):
        # After the bell the tape keeps the original input lanes even as
        # people close the result screen at different times.
        if self.phase in (COUNTDOWN, PLAYING, CLOSED, TIMEOUT):
            return (1 << self.capacity) - 1
        return sum(1 << PLAYERS.index(r) for r in self.roles.values() if r != AUDIENCE)

    def new_game(self):
        self.tape = deque(maxlen=HISTORY)
        self.held = bytearray(4)
        self.pending = [deque() for _ in PLAYERS]
        self.finished = 0
        self.active = [0] * 4
        self.actions = [0] * 4

    def contributors(self):
        # The tape can certify finishing together, never victory. Require at
        # least 8 seconds and fresh presses in half the two-second windows
        # (minimum three), including action buttons in two separate windows.
        windows = (self.ticks + WINDOW - 1) // WINDOW
        return {
            role for i, role in enumerate(PLAYERS)
            if self.ticks >= 8 * HZ and self.active[i].bit_count() >= max(3, (windows + 1) // 2)
            and self.actions[i].bit_count() >= 2
        }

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
                    # Only rising edges committed to the actual tape.
                    # Polls, repeats and a single held button do not count.
                    mask = queue.popleft()
                    pressed = mask & ~self.held[i]
                    if pressed:
                        window = 1 << (self.ticks // WINDOW)
                        self.active[i] |= window
                        if pressed & 0x70:
                            self.actions[i] |= window
                    self.held[i] = mask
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
                with house.db:
                    self.stamp(house, self.contributors())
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
