"""The Postmaster's Trial: one sorter per letter and a team of advisers."""

from functools import lru_cache
import json
import math
from pathlib import Path
import secrets
import struct

from club_house import ACTION, ARCADE, POSE_EPS
from club_wyrm import COUNTDOWN, CRASH, PLAYERS, PLAYING, POLL, WIN, SharedCabinet

POST = 68
POINT, SEND = 4, 5
TURN_SECONDS, STAMP_SECONDS = 30., 1.65
TRAY, BOXES = 8, 25
# Generation, phase, role, seconds, capacity, attendance, sorter, sent, right,
# letter+1, cursor, answer+1, result, turn, four seat-specific suggestions+1.
REPLY = struct.Struct("<I17B")
OFF = bytes(REPLY.size)


@lru_cache(maxsize=1)
def answers():
    # Matching indices in the shipped solo deck keep all prose off the wire.
    source = Path(__file__).resolve()
    path = source.with_name("dead_letters.json")
    if not path.is_file():
        path = source.parents[2] / "game/data/dead_letters.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    bins = [box["unit"] for box in data["boxes"]] + ["dead"]
    if (len(bins) != BOXES or len(set(bins)) != BOXES
            or not TRAY <= len(data["letters"]) <= 255):
        raise ValueError("Postmaster needs 24 boxes and an eight-letter tray")
    return tuple(bins.index(letter["answer"]) for letter in data["letters"])


class Cabinet(SharedCabinet):
    action = POST
    ledger = None
    off = OFF

    @staticmethod
    def reached(row):
        # West bank facing east. Passage-local z 41.12, minus 9.795.
        return (
            row[5] == ARCADE and not row[6] & 12
            and -.35 - POSE_EPS <= row[2] <= .65 + POSE_EPS
            and row[1] >= 12.38 - POSE_EPS
            and math.hypot(row[1] - 12.38, row[3] - 31.325) <= 3.4 + POSE_EPS
        )

    def new_game(self):
        self.tray = secrets.SystemRandom().sample(range(len(answers())), TRAY)
        self.sent = self.right = self.turn = self.player = 0
        self.clear_marks()

    def clear_marks(self):
        self.cursor = self.answer_box = self.mark = 0
        self.hints = [0] * len(PLAYERS)

    @staticmethod
    def allowed(role, kind):
        return kind in (POINT, SEND)

    def answer(self, club, seat, command, now):
        op, kind, generation, word = ACTION.unpack(command)
        if op == POST and kind in (POINT, SEND):
            token, serial, box = word >> 16, (word >> 5) & 2047, word & 31
            role = self.roles.get(seat)
            if (not token or not serial or box >= BOXES or generation != self.generation
                    or role not in PLAYERS):
                return OFF
            if (self.phase != PLAYING or self.mark or token != self.turn
                    or (kind == SEND and role != PLAYERS[self.player])):
                # Ignore premature taps before advancing the clock. In particular
                # the packet which ends a reveal cannot also file the next letter.
                command = ACTION.pack(op, POLL, generation, 0)
            else:
                # The club lock covers answer() through press(). Only the turn
                # and serial identify a move. Replaying it with a new box fails.
                self.box = box
                command = ACTION.pack(op, kind, generation, word >> 5)
        return super().answer(club, seat, command, now)

    def press(self, role, kind, house, now):
        if role != PLAYERS[self.player]:
            self.hints[PLAYERS.index(role)] = self.box + 1
            return
        self.cursor = self.box
        if kind == SEND:
            self.answer_box = answers()[self.tray[self.sent]] + 1
            correct = self.cursor + 1 == self.answer_box
            self.mark = 1 if correct else 2
            self.sent += 1
            self.right += int(correct)
            self.deadline = now + STAMP_SECONDS

    def finish(self, phase, now):
        self.clear_marks()
        super().finish(phase, now)

    def advance(self, house, now):
        if self.phase == COUNTDOWN and now >= self.start:
            self.phase = PLAYING
            self.turn = 1
            self.deadline = self.start + TURN_SECONDS
        if self.phase != PLAYING or now < self.deadline:
            return
        if not self.mark:
            self.finish(self.abandoned, now)
        elif self.sent == TRAY:
            self.finish(WIN if self.right >= 4 else CRASH, now)
        else:
            self.clear_marks()
            self.turn += 1
            self.player = (self.player + 1) % self.capacity
            self.deadline = now + TURN_SECONDS

    def snapshot(self, now, seat=None):
        public = seat is None
        live = self.phase == PLAYING
        return REPLY.pack(
            0 if public else self.generation, self.phase, self.roles.get(seat, 0),
            max(0, math.ceil(self.deadline - now)), self.capacity, self.attendance(public),
            self.player, self.sent, self.right, self.tray[self.turn - 1] + 1 if live else 0,
            self.cursor, self.answer_box, self.mark, self.turn if live and not public else 0,
            *self.hints,
        )
