"""Paper Jam on real local sockets. Only the service clock is stepped."""
import hashlib
import sqlite3
import struct
import threading
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from unittest.mock import patch
import unittest
from typing import NamedTuple

from club_house import ACTION, BLOCK, STREET
from club_pool import CUE
import test_club_wyrm as glass

PAPER = 40
JOIN, WATCH, POLL, LEAVE, LOOK = 1, 2, 3, 9, 10
REST, FLIP, PULL, BOTH = 16, 17, 18, 19
PLAY, WIN, DRAIN, LEFT = 3, 4, 5, 6
LAYOUT = struct.Struct("<I8BII4f12B")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    paid: int
    audience: int
    flags: int
    credit: int
    balls: int
    tick: int
    score: int
    x: float
    y: float
    vx: float
    vy: float
    charge: int
    left: int
    right: int
    n: int
    w: int
    c: int
    spring_left: int
    spring_right: int
    overtime: int
    bonus: int
    stamp: int
    lights: int


OFF = Frame(*LAYOUT.unpack(bytes(48)))


class PinballClient(glass.CabinetClient):
    def other_response(self, op, take):
        if op == PAPER:
            return Frame(*take(LAYOUT))

    def send(self, kind, generation=0, sequence=0, *, dial=glass.DIAL, z=30.085, **pose):
        return self.exchange(ACTION.pack(PAPER, kind, generation, sequence), dial=dial, z=z, **pose)


class PaperTests(glass.ClubSockets, unittest.TestCase):
    client = PinballClient

    def advance(self, gen, seconds, *watchers):
        while seconds > 0:
            dt = min(.45, seconds)
            seconds -= dt
            self.clock.now += dt
            frame = self.a.send(POLL, gen)
            self.assertEqual(self.b.send(POLL, gen), frame._replace(role=2))
            for watcher in watchers:
                self.assertEqual(watcher.send(POLL, gen), frame._replace(role=3, paid=0))
        return frame

    def test_live_controls_while_new_resident_waits_for_writer(self):
        house = self.server.club.house
        start = self.a.send(JOIN)
        entered = threading.Event()
        enrol = house.enrol

        def saving(identity, key):
            entered.set()
            return enrol(identity, key)

        with patch.object(house, "enrol", saving), ThreadPoolExecutor(1) as pool:
            with closing(sqlite3.connect(house.database)) as writer:
                writer.execute("BEGIN IMMEDIATE")
                newcomer = pool.submit(self.connect, 3)
                self.assertTrue(entered.wait(3))
                for _ in range(6):
                    self.clock.now += .4
                    current = self.a.send(POLL, start.generation)
                    self.assertEqual((current.generation, current.role), (start.generation, 1))
                writer.rollback()
            self.assertEqual(newcomer.result(timeout=4).send(WATCH).role, 3)
        self.assertEqual(self.a.send(POLL, start.generation).audience, 1)

    def test_arrival_group_commits_together_or_all_retry(self):
        house = self.server.club.house
        entries = [(hashlib.sha256(bytes([i]) * 32).digest(), bytes([i]) * 32)
                   for i in range(51, 59)]
        ready = threading.Event()
        wait_for = house._admissions.wait_for

        def waiting(predicate, timeout):
            if len(house._arrivals) == len(entries):
                ready.set()
            return wait_for(predicate, timeout)

        def wave():
            ready.clear()
            with patch.object(house._admissions, "wait_for", waiting), ThreadPoolExecutor(8) as pool:
                # Simulate a writer already in flight until all eight are queued.
                with house._admissions:
                    house._saving = True
                jobs = [pool.submit(house.enrol, *pair) for pair in entries]
                try:
                    self.assertTrue(ready.wait(3))
                finally:
                    with house._admissions:
                        house._saving = False
                        house._admissions.notify_all()
                return [j.exception(timeout=5) for j in jobs]

        house.db.execute("CREATE TRIGGER pause_arrivals BEFORE INSERT ON resident "
                         "WHEN (SELECT COUNT(*) FROM resident) >= 5 "
                         "BEGIN SELECT RAISE(ABORT, 'storage error'); END")
        with patch.object(house, "_save_arrivals", wraps=house._save_arrivals) as save:
            self.assertTrue(all(isinstance(err, ValueError) for err in wave()))
            self.assertEqual(save.call_count, 1)
            self.assertTrue(all(house.key(k) is None for k, _ in entries))
            house.db.execute("DROP TRIGGER pause_arrivals")
            self.assertEqual(wave(), [None] * len(entries))
            self.assertEqual(save.call_count, 2)
            self.assertTrue(all(house.key(k) == secret for k, secret in entries))

    def test_fresh_challenges_can_only_create_one_household(self):
        house = self.server.club.house
        key = bytes([77]) * 32
        identity = hashlib.sha256(key).digest()
        ready = threading.Barrier(2, timeout=3)

        def enter():
            ready.wait()
            try:
                house.enrol(identity, key)
            except ValueError as err:
                return str(err)
            return "seated"

        with ThreadPoolExecutor(2) as pool:
            entrants = [pool.submit(enter) for _ in range(2)]
            self.assertCountEqual([f.result() for f in entrants], ["seated", "already registered"])
        self.assertEqual(house.key(identity), key)
        with self.assertRaises(ValueError):
            house.register(4, identity, bytes(32), bytes(40), created=True)
        with self.assertRaises(ValueError):
            house.register(4, identity, key, bytes(40))
        self.assertNotIn(4, house.people)

    def test_room_location_invitations_and_blocks(self):
        self.assertEqual(self.b.send(WATCH), OFF)
        for pose in ({"flags": 4}, {"flags": 8}, {"x": 12.}, {"z": 41.685}, {"y": 1.},
                     {"zone": STREET}, {"dial": 0}, {"cue": CUE.pack(1, 2, 0, 0, 0., 0., 0)}):
            self.assertEqual(self.a.send(JOIN, **pose), OFF, pose)
        first = self.a.send(JOIN)
        self.assertEqual(first.phase, 1)
        self.assertEqual(self.b.send(LOOK), first._replace(generation=0, role=0))
        self.assertEqual(self.b.send(FLIP, first.generation, 1), OFF)
        self.assertEqual(self.b.send(WATCH).role, 3)
        self.b.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(self.b.result, 9)
        self.assertEqual(self.b.send(LOOK), OFF)
        self.assertEqual(self.b.send(WATCH), OFF)
        self.assertEqual(self.b.send(JOIN), OFF)
        self.assertEqual(self.a.send(POLL, first.generation).audience, 0)

    def test_duplicate_buttons_spectators_and_rematch(self):
        old = self.pair()
        self.b.send(LEAVE, old)
        self.clock.now += 7.
        g = self.pair()
        self.assertNotEqual(old, g)
        self.assertEqual(self.b.send(PULL, old, 1), OFF)
        self.assertEqual(self.a.send(PULL, g, 2), OFF)
        c = self.connect(3)
        self.assertEqual(c.send(WATCH).role, 3)
        self.assertEqual(c.send(BOTH, g, 1), OFF)
        self.b.send(PULL, g, 1)  # Countdown cannot charge the spring.
        start = self.advance(g, 3.2, c)
        self.assertEqual((start.phase, start.flags, start.charge), (PLAY, 1, 0))
        self.b.send(PULL, g, 2)
        self.b.send(REST, g, 2)
        self.b.send(REST, g, 1)
        self.a.send(FLIP, g, 1)
        charged = self.advance(g, .8, c)
        self.assertEqual((charged.charge, charged.left, charged.right), (255, 255, 0))
        self.assertEqual(c.send(LEAVE, g), OFF)
        self.assertEqual(self.a.send(POLL, g).audience, 0)
        self.assertEqual(self.b.send(POLL, g, flags=4), OFF)
        self.assertEqual(self.a.send(POLL, g).phase, LEFT)

    def finish(self, watcher, amount):
        g = self.pair()
        self.assertEqual(watcher.send(WATCH).role, 3)
        self.advance(g, 3.05, watcher)
        self.a.send(FLIP, g, 1)
        self.b.send(BOTH, g, 1)
        self.assertEqual(self.advance(g, .82, watcher).charge, 255)
        self.b.send(FLIP, g, 2)
        caught = self.advance(g, 10., watcher)
        self.assertGreaterEqual(caught.score, 1000)
        self.assertEqual((caught.credit, caught.phase, caught.paid), (3, PLAY, 0))
        self.assertAlmostEqual(caught.x, 251., delta=3.)
        self.a.send(REST, g, 2)
        self.advance(g, .43, watcher)
        self.a.send(FLIP, g, 3)
        won = self.advance(g, .35, watcher)
        self.assertEqual((won.phase, won.paid, won.credit), (WIN, amount, 7))
        frozen = self.server.club.paper.table
        before = frozen.x, frozen.y, frozen.points, won.tick
        self.assertLess(won.y, frozen.y)
        follow = self.advance(g, 1.3, watcher)
        self.assertLess(follow.y, won.y - 25.)
        self.assertEqual((follow.left, follow.lights), (255, 7))
        self.assertEqual(before, (frozen.x, frozen.y, follow.score, follow.tick))
        for number in (1, 3, 4):
            self.assertEqual(self.a.send(FLIP, g, number).score, won.score)
        self.assertEqual(watcher.coins, 4)
        self.clock.now += 7.

    def test_prize_only_after_return_no_rematch_farming(self):
        spectator = self.connect(3)
        self.finish(spectator, 1)
        revs = self.a.revision, self.b.revision
        self.assertEqual((self.a.coins, self.b.coins), (5, 5))
        self.finish(spectator, 0)
        self.assertEqual(revs, (self.a.revision, self.b.revision))
        self.clock.wall += 301.
        self.finish(spectator, 1)
        self.assertEqual((self.a.coins, self.b.coins), (6, 6))

    def test_both_cabinets_live_then_switch_sides(self):
        g = self.pair()
        c, d = self.connect(3), self.connect(4)
        send = glass.CabinetClient.send
        first = send(c, JOIN)
        self.assertEqual((first.phase, first.role), (1, 1))
        self.assertEqual(send(d, JOIN).role, 2)
        for _ in range(7):
            self.clock.now += .5
            paper = self.a.send(POLL, g)
            self.b.send(POLL, g)
            tiles = send(c, POLL, first.generation)
            send(d, POLL, first.generation)
        self.assertEqual((paper.phase, tiles.phase), (PLAY, PLAY))
        self.assertGreater(paper.tick, tiles.tick)
        self.assertEqual(send(self.b, WATCH).role, 3)
        self.assertEqual(self.a.send(POLL, g).phase, LEFT)
        self.assertEqual(send(d, POLL, first.generation).audience, 1)
        self.assertEqual(self.a.coins, 4)

    def test_timeout_is_not_a_score(self):
        g = self.pair()
        self.advance(g, 3.2)
        self.b.send(PULL, g, 1)
        self.assertEqual(self.advance(g, 120.).phase, DRAIN)
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def test_heartbeats_and_full_waiting_gallery(self):
        g = self.a.send(JOIN).generation
        seats = [self.b] + [self.connect(n) for n in range(3, 17)]
        for other in seats:
            self.assertEqual(other.send(WATCH).role, 3)
        self.assertEqual(self.a.send(POLL, g).audience, 15)
        self.b.send(LEAVE, g)
        self.assertEqual(self.b.send(JOIN).role, 2)
        self.clock.now += 1.
        self.a.send(POLL, g)
        self.clock.now += .51
        frame = self.a.send(POLL, g)
        self.assertEqual((frame.phase, frame.audience), (LEFT, 0))
        self.assertEqual(self.b.send(POLL, g), OFF)
