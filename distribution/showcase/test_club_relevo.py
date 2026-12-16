"""Independent sockets replay the club's 30 Hz control stream from tick one."""

import struct
from typing import NamedTuple
import unittest

from club_house import STREET
import club_relevo
import test_club_wyrm as glass

RELEVO = 44
JOIN, WATCH, POLL, LEAVE, LOOK = 1, 2, 3, 9, 10
JOIN3, JOIN4, FINISH, HELD = 11, 12, 13, 128
PLAY, CLOSED, TIMEOUT, LEFT = 3, 4, 5, 6
LAYOUT = struct.Struct("<IBBH4BI256s")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    audience: int
    players: int
    finished: int
    count: int
    tick: int
    tape: bytes

    def rows(self):
        return list(struct.iter_unpack("4B", self.tape[:self.count * 4]))


OFF = Frame(*LAYOUT.unpack(bytes(272)))


class RelayClient(glass.CabinetClient):
    def other_response(self, op, take):
        if op == RELEVO:
            return Frame(*take(LAYOUT))

    def send(self, kind, generation=0, sequence=0, *, dial=glass.DIAL, z=40.425, **pose):
        action = glass.ACTION.pack(RELEVO, kind, generation, sequence)
        return self.exchange(action, dial=dial, z=z, **pose)


class RelayTests(glass.ClubSockets, unittest.TestCase):
    client = RelayClient

    def gather(self, size):
        self.team = [self.a, self.b] + [self.connect(n) for n in range(3, size + 1)]
        self.watcher = self.connect(5)
        one = self.a.send({2: JOIN, 3: JOIN3, 4: JOIN4}[size])
        self.assertEqual((one.phase, one.role, one.players), (1, 1, 1))
        self.g = one.generation
        for i, other in enumerate(self.team[1:], 1):
            frame = other.send(JOIN)
            self.assertEqual(frame.players, (1 << (i + 1)) - 1)
            self.assertEqual(frame.role, (1, 2, 4, 5)[i])
        self.assertEqual(self.watcher.send(WATCH).role, 3)
        self.assertEqual(self.a.send(HELD | 64, self.g, 1).phase, 2)
        start = self.advance(3.)
        self.assertEqual((start.phase, start.tick, start.count, start.seconds), (PLAY, 0, 0, 600))
        return start

    def advance(self, duration):
        while duration > 0:
            dt = min(duration, .75)
            self.clock.now += dt
            duration -= dt
            frame = self.a.send(POLL, self.g)
            self.assertEqual(frame.generation, self.g)
            for i, other in enumerate(self.team[1:], 1):
                self.assertEqual(other.send(POLL, self.g), frame._replace(role=(1, 2, 4, 5)[i]))
            self.assertEqual(self.watcher.send(POLL, self.g), frame._replace(role=3))
        return frame

    def test_taps_and_duplicate_inputs(self):
        self.gather(2)
        self.a.send(HELD | 16, self.g, 1)  # Same serial as a countdown tap.
        self.assertEqual(self.advance(1 / 30).rows(), [(0, 0, 0, 0)])
        self.a.send(HELD | 17, self.g, 2)
        self.a.send(HELD, self.g, 3)
        self.a.send(HELD | 64, self.g, 2)
        self.b.send(HELD | 8, self.g, 1)
        self.b.send(HELD | 2, self.g, 1)
        self.assertEqual(self.watcher.send(HELD | 16, self.g, 1), OFF)
        frame = self.advance(.1)
        self.assertEqual(frame.rows()[1:], [(17, 8, 0, 0), (0, 8, 0, 0), (0, 8, 0, 0)])
        self.assertEqual(frame.tape[16:], bytes(240))
        self.assertEqual(self.b.send(HELD | 64, self.g, 0), OFF)

    def test_trio_tape_wrap_and_coalesced_keepalive(self):
        self.gather(3)
        last_tick = 0
        replay = []
        for n in range(1, 5):
            for index, player in enumerate(self.team):
                player.send(HELD | n << index, self.g, n + 1)
            frame = self.advance(1.1)
            # A slower view skips 33 snapshots but receives every tick.
            replay.extend(frame.rows()[last_tick - frame.tick:])
            last_tick = frame.tick
            self.assertEqual(frame.tick, n * 33)
            self.assertEqual(frame.count, min(64, frame.tick))
            self.assertEqual(frame.rows(), replay[-64:])
        expected = [(n, n * 2, n * 4, 0) for n in range(1, 5) for _ in range(33)]
        self.assertEqual(replay, expected)

    def test_unanimity_closes_without_wallet_changes(self):
        self.gather(4)
        for index, player in enumerate(self.team):
            player.send(HELD | 1 << index, self.g, 2)
        frame = self.advance(.1)
        self.assertEqual(frame.rows(), [(1, 2, 4, 8)] * 3)
        self.assertEqual(self.watcher.send(FINISH, self.g, 1), OFF)
        for i, voter in enumerate(self.team):
            reply = voter.send(FINISH, self.g, 3)
            self.assertEqual(reply.finished, (1 << (i + 1)) - 1)
            self.assertEqual(reply.phase, PLAY if i < 3 else CLOSED)
            voter.send(HELD | 127, self.g, 4)
            if i < 3:
                masks = self.advance(1 / 30).rows()[-1]
                self.assertEqual(masks, (0,) * (i + 1) + (1, 2, 4, 8)[i + 1:])
        end = self.advance(.5)
        self.assertEqual((end.tick, end.finished, end.phase), (6, 15, CLOSED))
        self.assertEqual([p.coins for p in self.team + [self.watcher]], [4] * 5)

    def test_late_entry_aisle_privacy_and_abandonment(self):
        for pose in ({"x": 12.}, {"z": 35.955}, {"zone": STREET}, {"flags": 4}, {"dial": 0}):
            self.assertEqual(self.a.send(JOIN, **pose), OFF)
        self.gather(4)
        late = self.connect(6)
        self.assertEqual(late.send(WATCH), OFF)
        self.team[-1].send(HELD | 127, self.g, 1)
        self.b.send(FINISH, self.g, 1)
        frame = self.advance(.1)
        self.assertEqual(frame.rows()[-1], (0, 0, 0, 127))
        self.assertEqual(late.send(LOOK), frame._replace(
            generation=0, role=0, audience=0xC0, finished=0, count=0, tape=bytes(256)
        ))
        self.assertEqual(self.team[-1].send(LEAVE, self.g), OFF)
        self.assertEqual(self.a.send(POLL, self.g).phase, LEFT)
        self.assertEqual(self.watcher.send(JOIN), OFF)
        self.assertEqual(late.send(JOIN), OFF)

    def test_ten_minute_cutoff(self):
        self.gather(2)
        # Unit check of the time boundary itself, without 600 seconds of
        # socket heartbeats. No match data or game state is edited.
        with self.server.club.lock:
            game = self.server.club.relevo
            game.advance(None, game.start + 599.99)
            self.assertEqual((game.phase, game.ticks), (PLAY, 17999))
            game.advance(None, game.start + 601.)
            self.assertEqual((game.phase, game.ticks, len(game.tape)), (TIMEOUT, 18000, 64))
            self.assertEqual(club_relevo.REPLY.size, 272)
