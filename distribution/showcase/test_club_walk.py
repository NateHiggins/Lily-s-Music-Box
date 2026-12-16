"""Six neighbourhood discoveries on a dedicated club. Real TCP, stepped host time."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import struct
import tempfile
import threading
import time
from typing import NamedTuple
import unittest

from club_house import ACTION, ARCADE, BAR, BLOCK, STREET
from club_pool import CUE
import test_club_wyrm as glass

# Independently exercise the client's wire layout, world anchors and timing.
WALK, BOWER = 42, 1 << 28
REQUEST = struct.Struct("<BBB7x")
REPLY = struct.Struct("<BBBB6f4I")
SITES = (
    (-12., .004, 45.88, STREET),
    (.83, -.012, 44.14, STREET),
    (17.59, 0., 41.035, ARCADE),
    (-12., .004, 38.63, STREET),
    (-12., .004, 49.37, STREET),
    (17.59, 0., 30.505, ARCADE),
)
RANGE = (2.65, 2.3, 1.95, 1.76, 1.76, 1.95)
WAIT = (4., 1.35, 1.25, 1.5, 1.5, 1.45)


class WalkFrame(NamedTuple):
    visits: int
    full: int
    reserved: tuple
    echo: tuple
    benches: tuple

    @classmethod
    def read(cls, data):
        return cls(data[0], data[1], data[2:4], data[4:10], data[10:14])


OFF = WalkFrame(0, 0, (0, 0), (-1.,) * 6, (0,) * 4)


def position(site, dx=1.):
    x, y, z, zone = SITES[site]
    return dict(x=x + dx, y=y, z=z, zone=zone)


class Walker(glass.CabinetClient):
    def other_response(self, op, take):
        if op == WALK:
            return WalkFrame.read(take(REPLY))

    def stop_at(self, site, *, cases=6, sit=0, dx=1., **pose):
        command = REQUEST.pack(WALK, cases, sit)
        return self.exchange(command, **(position(site, dx) | pose))


class WalkTimingTests(unittest.TestCase):
    """Exercise exact distance and time boundaries without a socket scheduler."""

    def test_each_trigger_requires_the_venue_height_and_whole_interval(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        club = glass.host.Club(folder.name)
        self.addCleanup(club.house.db.close)
        seat = club.join()
        key = bytes([51]) * 32
        club.house.register(seat, hashlib.sha256(key).digest(), key, b"")

        def read(timestamp, site, dx, dy=0., zone=None):
            x, y, z, ground = SITES[site]
            row = (seat, x + dx, y + dy, z, 0., zone or ground, 0, 0, 255, 0, 0, 0, 0)
            club.rows[seat], club.last[seat] = row, timestamp
            packet = club.walk.answer(club, seat, row, REQUEST.pack(WALK, 6, 0), timestamp)
            return WalkFrame.read(REPLY.unpack(packet))

        for site, radius in enumerate(RANGE):
            with self.subTest(site=site):
                now = 100. + site * 12.
                wrong = ARCADE if SITES[site][3] == STREET else STREET
                self.assertEqual(read(now, site, 1., zone=wrong).echo[site], -1.)
                self.assertEqual(read(now + .1, site, radius + .01).echo[site], -1.)
                self.assertEqual(read(now + .2, site, 0., dy=radius + .01).echo[site], -1.)
                near = radius - .01
                start = now + .3
                # Some stops require a first still sample to start their timer.
                read(start, site, near)
                first = read(start + .001, site, near)
                self.assertGreaterEqual(first.echo[site], 0.)
                deadline = start + .001 - first.echo[site] + WAIT[site]
                for tick in range(1, 6):
                    frame = read(start + WAIT[site] * tick / 6, site, near)
                    self.assertEqual(frame.visits, (1 << site) - 1)
                before = read(deadline - .01, site, near)
                self.assertEqual(before.visits, (1 << site) - 1)
                after = read(deadline + .01, site, near)
                self.assertEqual(after.visits, (1 << (site + 1)) - 1)
                self.assertEqual(after.reserved, (0, 0))


class WalkSockets(glass.ClubSockets, unittest.TestCase):
    client = Walker

    def disconnect(self, player):
        player.sock.close()
        deadline = time.monotonic() + 3.
        while time.monotonic() < deadline:
            with self.server.club.lock:
                if player.seat not in self.server.club.rows:
                    return
            time.sleep(.01)
        self.fail("Walker still registered after disconnect")

    def test_whole_route_alternating_finder_and_nearby_companion(self):
        original = self.a.revision, self.b.revision
        mask = 0
        for n, site in enumerate((0, 1, 3, 4, 5, 2)):
            with self.subTest(site=site):
                finder, other = (self.a, self.b) if n % 2 else (self.b, self.a)
                dial = BOWER if SITES[site][3] == STREET else 0
                for _ in range(int(WAIT[site] / .35) + 4):
                    self.clock.now += .35
                    a = finder.stop_at(site, dial=dial)
                    b = other.stop_at(site, dx=4., dial=dial)
                    self.assertAlmostEqual(a.echo[site], b.echo[site], places=4)
                    self.assertEqual(a.reserved, (0, 0))
                mask |= 1 << site
                self.assertEqual((a.visits, b.visits), (mask, mask))
                self.assertGreaterEqual(a.echo[site], WAIT[site])
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))
        self.assertEqual((self.a.revision, self.b.revision), original)
        self.assertEqual(self.a.stop_at(5, cases=2).visits, 3)
        self.assertEqual(self.a.stop_at(5).visits, 63)

    def test_clock_interrupted_by_wave_drift_pause_and_silence(self):
        def still(count, dx=1.):
            for _ in range(count):
                self.clock.now += .35
                frame = self.a.stop_at(0, dx=dx)
            return frame

        self.assertGreater(still(8).echo[0], 1.5)
        self.assertEqual(self.a.stop_at(0, flags=1), OFF)
        self.assertEqual(still(9).visits, 0)
        # Cumulative drift counts even when every individual step is under 13 cm.
        self.assertGreater(self.a.stop_at(0, dx=1.09).echo[0], 2.)
        self.assertEqual(self.a.stop_at(0, dx=1.18), OFF)
        self.assertEqual(still(9, 1.18).visits, 0)
        self.assertEqual(self.a.stop_at(0, dx=1.18, flags=4), OFF)
        self.assertEqual(still(10).visits, 0)
        self.clock.now += 1.6
        self.assertEqual(still(10).visits, 0)
        self.assertEqual(still(5, 1.03).visits, 1)

    def test_one_waving_player_cannot_restart_another_players_quiet_clock(self):
        third = self.connect(3)
        for tick in range(11):
            self.clock.now += .4
            anchor = self.a.stop_at(0)
            if tick == 8:
                interrupted = self.b.stop_at(0, flags=1)
                self.assertEqual(interrupted.echo[0], anchor.echo[0])
            else:
                self.b.stop_at(0)
            shared = third.stop_at(0, dx=4.)
            self.assertEqual(shared.echo[0], anchor.echo[0])
        self.clock.now += .1
        self.assertEqual(self.a.stop_at(0).visits, 1)
        self.assertEqual(third.stop_at(0, dx=4.).visits, 1)

    def test_no_remote_discovery_or_instant_credit_for_late_observers(self):
        c, d = self.connect(3), self.connect(4)
        for _ in range(8):
            self.clock.now += .3
            source = self.a.stop_at(5)
            self.assertEqual(self.b.stop_at(5, dx=6.1), OFF)
            self.assertEqual(c.stop_at(5, cases=5), OFF)
            self.assertEqual(d.stop_at(5, zone=STREET), OFF)
        self.assertEqual(source.visits, 32)
        late = self.b.stop_at(5, dx=5.9)
        self.assertEqual(late.echo[5], source.echo[5])
        self.assertEqual(late.visits, 0)
        for _ in range(4):
            self.clock.now += .3
            self.a.stop_at(5)
            self.assertEqual(self.b.stop_at(5, dx=5.9).visits, 0)
        self.assertEqual(self.b.stop_at(5, dx=6.1), OFF)
        for tick in range(6):
            self.clock.now += .3
            self.a.stop_at(5)
            late = self.b.stop_at(5, dx=5.9)
            if tick < 4:
                self.assertEqual(late.visits, 0)
        self.assertEqual(late.visits, 32)

    def test_block_prevents_both_echo_and_seat_disclosure(self):
        c = self.connect(3)
        self.b.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(self.b.result, 9)
        for _ in range(8):
            self.clock.now += .3
            a = self.a.stop_at(3, sit=3)
            b = self.b.stop_at(3, dx=4.)
            companion = c.stop_at(3, dx=4.3)
            self.assertEqual(b, OFF)
            self.assertNotIn(self.a.seat, self.b.rows)
            self.assertNotIn(self.b.seat, self.a.rows)
            self.assertIn(self.a.seat, companion.benches)
        self.assertEqual((a.visits, companion.visits), (8, 8))
        self.assertNotIn(self.a.seat, self.b.stop_at(3, sit=3).benches)
        self.assertNotIn(self.b.seat, self.a.stop_at(3, sit=3).benches)

    def test_invalid_walk_consumes_its_own_reply_and_releases_the_seat(self):
        for change in (dict(cases=7), dict(sit=1), dict(zone=BAR), dict(zone=255),
                       dict(dial=1 << 31), dict(zone=ARCADE, dial=BOWER),
                       dict(flags=4), dict(cue=CUE.pack(1, 2, 0, 0, 0., 0., 0)),
                       dict(ticket=glass.host.TICKET.pack(glass.host.JOIN, 0, 0, 0))):
            with self.subTest(change=change):
                self.assertIn(self.a.seat, self.a.stop_at(3, sit=3).benches)
                self.assertEqual(self.a.stop_at(3, **change), OFF)
                self.assertNotIn(self.a.seat, self.b.stop_at(3, dx=3.).benches)
        bad = REQUEST.pack(WALK, 6, 3)[:-1] + b"\1"
        self.assertEqual(self.a.exchange(bad, **position(3)), OFF)
        self.a.ordinary(**position(3))
        self.assertGreaterEqual(self.a.stop_at(3).echo[3], 0.)

    def test_bench_requires_an_unlocked_approach_and_expires(self):
        for change in (dict(cases=3), dict(dx=.2), dict(dx=-.44), dict(dx=1.79)):
            with self.subTest(change=change):
                frame = self.a.stop_at(3, sit=3, **change)
                self.assertNotIn(self.a.seat, frame.benches)
                self.assertFalse(frame.full)
        seat = self.a.seat
        front = self.a.stop_at(3, sit=3, dx=.24)
        self.assertIn(seat, front.benches[:2])
        # Once seated, the player's new centre is closer to the backrest.
        shifted = self.a.stop_at(3, sit=3, dx=.124)
        self.assertEqual(shifted.benches, front.benches)
        self.assertIn(seat, self.b.stop_at(3, dx=9.).benches)
        self.assertNotIn(seat, self.b.stop_at(3, dx=60.).benches)
        self.assertNotIn(seat, self.b.stop_at(3, cases=3).benches)
        self.assertNotIn(seat, self.b.stop_at(3, zone=ARCADE).benches)
        self.a.ordinary(**position(3))
        self.assertNotIn(seat, self.b.stop_at(3).benches)
        self.assertIn(seat, self.a.stop_at(3, sit=3).benches)
        self.clock.now += 1.6
        self.assertNotIn(seat, self.b.stop_at(3).benches)
        self.assertNotIn(seat, self.a.stop_at(3, sit=3, dx=.124).benches)

    def test_full_club_contests_both_benches(self):
        players = [self.a, self.b] + [self.connect(n) for n in range(3, 17)]
        start = threading.Barrier(16, timeout=5)

        def sit(n):
            site = 3 if n < 8 else 4
            return players[n].stop_at(site, sit=site, dial=BOWER)

        def race(n):
            start.wait()
            return sit(n)

        with ThreadPoolExecutor(max_workers=16) as pool:
            first = list(pool.map(race, range(16)))
            self.assertEqual(sum(f.full for f in first), 12)
            for _ in range(7):
                self.clock.now += .3
                frames = list(pool.map(sit, range(16)))
        ids = frames[0].benches
        self.assertEqual(len(set(ids)), 4)
        self.assertNotIn(0, ids)
        for i, (p, f) in enumerate(zip(players, frames)):
            self.assertEqual(f.benches, ids)
            self.assertEqual(f.full, int(p.seat not in ids))
            self.assertEqual(f.visits, 8 if i < 8 else 16)
            self.assertTrue(set(ids) <= p.rows.keys())
            self.assertEqual(p.coins, 4)
        # Release one Sunday seat. Reassign its side, leaving all others in place.
        occupant = next(p for p in players[:8] if p.seat == ids[0])
        waiting = next(p for p in players[:8] if p.seat not in ids)
        self.assertNotIn(occupant.seat, occupant.stop_at(3).benches)
        admitted = waiting.stop_at(3, sit=3)
        self.assertFalse(admitted.full)
        self.assertEqual(admitted.benches, (waiting.seat, *ids[1:]))

    def test_disconnect_keeps_earned_visit_and_clears_bench_and_timer(self):
        for _ in range(7):
            self.clock.now += .3
            frame = self.a.stop_at(4, sit=4)
        self.assertEqual(frame.visits, 16)
        self.assertIn(self.a.seat, self.b.stop_at(4, dx=3.).benches)
        old = self.a.seat
        self.disconnect(self.a)
        self.assertEqual(self.b.stop_at(4, dx=3.), OFF)
        returning = self.connect(1, returning=True)
        self.assertNotEqual(old, returning.seat)
        self.assertEqual(returning.stop_at(4, dx=3.), OFF._replace(visits=16))
        self.assertEqual((returning.coins, self.b.coins), (4, 4))

    def test_server_restart_restores_only_household_discoveries(self):
        for _ in range(7):
            self.clock.now += .3
            a, b = self.a.stop_at(4, sit=4), self.b.stop_at(2)
        self.assertEqual((a.visits, b.visits), (16, 4))
        self.a.stop_at(1)
        self.clock.now += .4
        self.assertGreater(self.a.stop_at(1).echo[1], 0.)
        self.disconnect(self.a)
        self.disconnect(self.b)
        previous = self.server
        previous.shutdown()
        previous.server_close()
        previous.club.house.db.close()
        club = glass.host.Club(previous.club.path)
        self.addCleanup(club.house.db.close)
        self.server = glass.host.Server(club, "127.0.0.1", 0)
        self.server.daemon_threads = False
        self.addCleanup(self.server.server_close)
        thread = threading.Thread(target=self.server.serve_forever, args=(.02,))
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        # Enter in the opposite order. Nothing should be keyed to session seats.
        b, a = self.connect(2, returning=True), self.connect(1, returning=True)
        self.assertEqual(a.stop_at(1, dx=4.), OFF._replace(visits=16))
        self.assertEqual(b.stop_at(1, dx=4.), OFF._replace(visits=4))
        self.assertEqual(self.connect(3).stop_at(1, dx=4.), OFF)
