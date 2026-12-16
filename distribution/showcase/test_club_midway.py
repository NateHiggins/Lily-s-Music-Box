"""Lily's Midway relay on real club sockets, stepping only the service clock."""

import struct
import time
from typing import NamedTuple
import unittest

from club_house import ACTION, BLOCK, STREET
import club_midway as midway
import test_club_wyrm as glass

MIDWAY = 43
JOIN, WATCH, POLL, LEAVE, LOOK, JUMP = 1, 2, 3, 9, 10, 16
PLAY, WIN, LOST, LEFT = 3, 4, 5, 6
# Decode the extra reply independently of the implementation.
LAYOUT = struct.Struct("<I8BI4f" + "f4B" * 4)


class Rack(NamedTuple):
    x: float
    kind: int
    flags: int
    compression: int
    role: int


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    paid: int
    audience: int
    tickets: int
    notes: int
    cleared: int
    tick: int
    distance: float
    speed: float
    height: float
    airtime: float
    racks: tuple

    def target(self):
        return next(item for item in self.racks if item.kind != 255 and not item.flags & 5)


def decode(fields):
    return Frame(*fields[:14], tuple(Rack(*fields[i:i + 5]) for i in range(14, 34, 5)))


OFF = decode(LAYOUT.unpack(bytes(64)))


class RunnerClient(glass.CabinetClient):
    def other_response(self, op, take):
        if op == MIDWAY:
            return decode(take(LAYOUT))

    def send(self, kind, generation=0, sequence=0, *, dial=glass.DIAL, z=36.755, **pose):
        return self.exchange(ACTION.pack(MIDWAY, kind, generation, sequence), dial=dial, z=z, **pose)


class TrackTests(unittest.TestCase):
    def test_cam_and_belt(self):
        t = midway.Track(1927)
        self.assertEqual(t.turn, 1)
        self.assertEqual([o.top() for o in t.obstacles], [56.])
        jack = midway.Obstacle(500., 1, 1)
        self.assertEqual(jack.top(), 16.)
        jack.x = 425.
        self.assertEqual(jack.top(), 47.)
        jack.x = 350.
        self.assertEqual(jack.top(), 78.)
        self.assertEqual(midway.Obstacle(148., 2, 2).top(), 48.)
        t.jump(2)
        t.step()
        self.assertEqual(t.height, 0.)
        self.assertAlmostEqual(t.distance, 244. / 120.)
        t.jump(1)
        for _ in range(50):
            t.step()
        self.assertAlmostEqual(t.height, 141., delta=.02)
        for _ in range(51):
            t.step()
        self.assertEqual(t.height, 0.)

    def test_fair_courses_even_after_two_misses(self):
        kinds = set()
        courses = set()
        for seed in range(24):
            t = midway.Track(seed)
            leaps = []
            for _ in range(30 * 120):
                item = next(o for o in t.obstacles if not o.hit and not o.passed)
                if t.tickets == 1 and (item.x - 148.) / t.speed <= .42:
                    if not leaps or item.role != leaps[-1]:
                        leaps.append(item.role)
                        kinds.add(item.kind)
                        t.jump(item.role)
                t.step()
                self.assertLessEqual(len(t.obstacles), 4)
                if t.cleared == 12 or not t.tickets:
                    break
            self.assertEqual((t.tickets, t.cleared, t.notes), (1, 12, 12), seed)
            self.assertEqual(leaps, [1, 2] * 6)
            courses.add(t.distance)
        self.assertEqual(kinds, {0, 1, 2})
        self.assertGreater(len(courses), 1)


class RelayTests(glass.ClubSockets, unittest.TestCase):
    client = RunnerClient

    def advance(self, gen, duration, watcher=None):
        while duration > 0:
            dt = min(duration, .6)
            self.clock.now += dt
            duration -= dt
            frame = self.a.send(POLL, gen)
            self.assertEqual(self.b.send(POLL, gen), frame._replace(role=2))
            if watcher:
                self.assertEqual(watcher.send(POLL, gen), frame._replace(role=3, paid=0))
        return frame

    def test_only_at_east_glass_and_opt_in(self):
        self.assertEqual(self.a.send(WATCH), OFF)
        for pose in ({"x": 16.}, {"x": 12.}, {"z": 30.085}, {"z": 41.685}, {"y": 1.},
                     {"zone": STREET}, {"flags": 4}, {"flags": 8}, {"dial": 0}):
            self.assertEqual(self.a.send(JOIN, **pose), OFF, pose)
        first = self.a.send(JOIN)
        self.assertEqual((first.phase, first.role, first.tickets), (1, 1, 3))
        self.assertEqual(first.racks[0], Rack(620., 0, 0, 0, 1))
        self.assertEqual(first.racks[1:], (Rack(0., 255, 0, 0, 0),) * 3)
        self.assertEqual(self.b.send(LOOK), first._replace(generation=0, role=0))
        self.assertEqual(self.b.send(JUMP, first.generation, 1), OFF)
        self.assertEqual(self.b.send(WATCH).role, 3)
        self.b.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(self.b.send(LOOK), OFF)
        self.assertEqual(self.b.send(JOIN), OFF)
        self.assertEqual(self.a.send(POLL, first.generation).audience, 0)

    def test_wrong_pedal_duplicate_and_handoff(self):
        g = self.pair()
        self.a.send(JUMP, g, 1)
        start = self.advance(g, 3.1)
        self.assertEqual((start.tick, start.phase, start.height), (12, PLAY, 0.))
        self.assertEqual(self.a.send(JUMP, g, 0), OFF)
        self.assertEqual(self.a.send(JUMP, g, 1), start)
        self.assertEqual(self.b.send(JUMP, g, 1), start._replace(role=2))
        self.assertEqual(self.advance(g, 1.38).height, 0.)
        self.a.send(JUMP, g, 2)
        high = self.advance(g, .46)
        self.assertGreater(high.height, 126.)
        self.assertEqual((high.target().role, high.target().flags, high.notes), (1, 2, 1))
        over = self.advance(g, .6)
        self.assertEqual((over.target().role, over.cleared, over.height), (2, 1, 0.))
        self.b.send(JUMP, g, 1)  # Wrong-turn packet repeated on a valid turn.
        self.a.send(JUMP, g, 3)
        self.assertEqual(self.advance(g, .25).height, 0.)
        miss = self.advance(g, .74)
        self.assertEqual((miss.target().role, miss.tickets), (1, 2))

    def test_misses_drain_team_tickets(self):
        g = self.pair()
        frame = self.advance(g, 5.1)
        self.assertEqual((frame.tickets, frame.target().role), (2, 2))
        self.assertEqual((frame.racks[0].flags, frame.racks[0].compression), (1, 255))
        lost = self.advance(g, 3.5)
        self.assertEqual((lost.phase, lost.cleared, lost.tickets, lost.paid), (LOST, 0, 0, 0))
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def test_leave_reconnect_pause_and_stale_generation(self):
        g = self.pair()
        self.advance(g, 4.48)
        self.a.send(JUMP, g, 1)
        high = self.advance(g, .36)
        self.assertGreater(high.height, 120.)
        self.b.sock.close()
        deadline = time.monotonic() + 3.
        while time.monotonic() < deadline and self.a.send(POLL, g).phase != LEFT:
            time.sleep(.01)
        self.assertEqual(self.a.send(POLL, g).phase, LEFT)
        self.b = self.connect(2, returning=True)
        self.clock.now += 7.
        new = self.pair()
        self.assertNotEqual(g, new)
        self.assertEqual(self.a.send(JUMP, g, 2), OFF)
        self.assertEqual(self.b.send(POLL, new, flags=4), OFF)
        self.assertEqual(self.a.send(POLL, new).phase, LEFT)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def win(self, watcher, paid):
        gen = self.pair()
        frame = self.advance(gen, 3.2)
        self.assertEqual(watcher.send(WATCH), frame._replace(role=3, audience=1))
        self.assertEqual(watcher.send(JUMP, gen, 1), OFF)
        for number in range(12):
            target = frame.target()
            self.assertEqual(target.role, number % 2 + 1)
            delay = (target.x - 148.) / frame.speed - .42
            self.assertGreater(delay, 0.)
            self.advance(gen, delay, watcher)
            player = self.a if target.role == 1 else self.b
            player.send(JUMP, gen, number + 1)
            frame = self.advance(gen, .75, watcher)
            self.assertEqual((frame.cleared, frame.notes, frame.tickets), (number + 1, number + 1, 3))
            if number < 11:
                self.assertEqual((frame.phase, frame.paid), (PLAY, 0))
        self.assertEqual((frame.phase, frame.paid), (WIN, paid))
        self.assertEqual(self.a.send(JUMP, gen, 13), frame)
        self.assertEqual(watcher.coins, 4)
        self.clock.now += 7.

    def test_joint_prize_and_cooldown(self):
        watcher = self.connect(3)
        self.win(watcher, 1)
        self.assertEqual((self.a.coins, self.b.coins), (5, 5))
        revs = self.a.revision, self.b.revision
        self.clock.wall += 299.
        self.win(watcher, 0)
        self.assertEqual((self.a.revision, self.b.revision), revs)
        self.clock.wall += 1.
        self.win(watcher, 1)
        self.assertEqual((self.a.coins, self.b.coins), (6, 6))
