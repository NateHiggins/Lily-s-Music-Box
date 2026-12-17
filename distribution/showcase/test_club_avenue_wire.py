"""Mixed-version clients crossing the same avenue on live club connections."""
from concurrent.futures import ThreadPoolExecutor
import struct
import threading
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, NONE, STREET
import orison_club as host
import test_club_road_wire as outer

QUERY = ACTION.pack(0, 0x52, 0, 0)
HERE = (STREET, (0., 0., 7.205))


def main(frame):
    return {t[0]: t for t in (struct.unpack_from("<IBBBBHH", frame, 4 + 12 * i)
                               for i in range(frame[1]))}


class Visitor(outer.Driver):
    main_road = False

    def view(self, pose=outer.PAVEMENT, cmd=NONE, flags=0):
        self.roads = self.poll(pose, cmd, flags)
        frame = None
        if self.main_road and pose[0] == STREET:
            frame = host.read_exact(self.sock, 292)
        self.sky = None
        if self.main_road and self.status & 16:
            self.sky = struct.unpack("<I9sH", host.read_exact(self.sock, 15))
        if cmd == QUERY:
            if self.status & 224 != 224:
                raise AssertionError("Avenue not negotiated")
            self.live = self.enabled = self.main_road = True
        return frame


class AvenueWire(unittest.TestCase):
    start = outer.TrafficWire.start
    serve = outer.TrafficWire.serve
    connect = outer.TrafficWire.connect
    wait_leave = outer.TrafficWire.wait_leave

    def client(self, sock):
        client = Visitor(sock)
        client.public = self.club.open_house
        return client

    def test_upgrade_both_kinds_of_club(self):
        for public in (False, True):
            with self.subTest(public=public):
                self.start(public)
                a, b = self.a, self.b
                self.assertIsNone(a.view(cmd=QUERY))
                self.assertIsNone(b.view(cmd=outer.calendar.LIVE_QUERY))
                self.assertEqual(a.view()[0], 1)
                self.assertIsNone(b.view())
                self.assertEqual(a.daily, b.daily)
                self.assertIsNone(b.view(cmd=outer.PROBE))
                self.assertIsNone(b.view())
                self.assertEqual(b.roads, a.roads)
                self.assertEqual(a.view(flags=4), bytes(292))
                self.assertEqual(a.roads, bytes(64))
                for pose in (outer.OTHER, outer.CLOSED):
                    self.assertIsNone(a.view(pose))
                self.assertIsNone(b.view(cmd=QUERY))
                self.assertEqual(a.view(), b.view())
                self.assertEqual(a.daily, b.daily)
                self.assertEqual(a.money, b.money)
                self.doCleanups()

    def test_sky_prize_is_a_one_shot_at_one_spot_for_nearby_visitors(self):
        for public, zone in [(True, STREET), (False, 0)]:
            with self.subTest(open_house=public):
                self.start(public)
                pose = (zone, (0., 0., 0.))
                a, b = self.a, self.b
                a.view(pose, QUERY)
                b.view(pose, QUERY)
                older = self.connect(3)
                older.view(pose, outer.PROBE)
                for kind in (0x61, 0x62, 0x63):
                    code = kind + (12 if public else 0)
                    payload = struct.pack("<BBhhhH", 0, code, -1500, 2000, 0, 36)
                    a.view(pose, payload)
                    self.assertIsNone(a.sky)
                    self.clock.now += .125
                    b.view(pose)
                    self.assertEqual(b.sky, (a.seat, bytes([kind]) + payload[2:], 312 if public else 125))
                    b.view(pose)
                    self.assertIsNone(b.sky)
                    older.view(pose)
                    self.assertIsNone(older.sky)
                    a.view(pose, payload)
                    b.view(pose)
                    self.assertIsNone(b.sky)
                    self.assertEqual(b.money, (0, 4))
                    for _ in range(4):
                        self.clock.now += .8
                        a.view(pose)
                        older.view(pose)
                        b.view(pose)
                self.doCleanups()

    def test_sky_prizes_respect_blocks_areas_and_pauses(self):
        self.start(True)
        a, b = self.a, self.b
        pose = (STREET, (0., 0., 0.))
        a.view(pose, QUERY)
        b.view(pose, QUERY)
        for x, y, size in [(0, 1000, 60), (0, -1000, 15), (8000, 3000, 40)]:
            a.view(pose, struct.pack("<BBhhhH", 0, 0x61, x, y, 0, size))
            b.view(pose)
            self.assertIsNone(b.sky)
        sky = struct.pack("<BBhhhH", 0, 0x62, 1500, 2000, 0, 36)
        for place, flag in [(outer.OTHER, 0), (pose, 4), ((STREET, (51., 0., 0.)), 0),
                            ((STREET, (0., -5., 0.)), 0)]:
            b.view(place, flags=flag)
            a.view(pose, sky)
            b.view(pose)
            self.assertIsNone(b.sky)
            for _ in range(4):
                self.clock.now += .8
                a.view(pose)
                b.view(pose)
        a.view(pose, sky)
        b.view(pose, ACTION.pack(BLOCK, 0, 0, a.seat))
        self.assertIsNone(b.sky)
        self.assertFalse(self.club.sky_mail)
        self.assertTrue(self.club.house.apart(a.seat, b.seat))

    def test_open_house_fireworks_share_one_pattern_and_never_replay(self):
        self.start(True)
        group = [self.a, self.b] + [self.connect(i) for i in range(3, 17)]
        poses = [(STREET, (float(i), 0., 3.)) for i in range(16)]
        for person, site in zip(group, poses):
            person.view(site, QUERY)
        pattern = struct.pack("<BBhhhH", 0, 0x63, 1000, 2600, 1200, 42)
        self.a.view(poses[0], pattern)
        for i in range(1, 16):
            player = group[i]
            player.view(poses[i])
            self.assertEqual(player.sky, (self.a.seat, pattern[1:], 0))
            self.assertEqual(player.money, self.a.money)
        # Several nearby people try at once. No sound pile-up, echo or fee.
        for i, player in enumerate(group):
            player.view(poses[i], pattern)
        for i, player in enumerate(group):
            player.view(poses[i])
            if player == self.a:
                # The local owner had not yet seen anyone else's display.
                self.assertIsNotNone(player.sky)
                self.assertNotEqual(player.sky[0], self.a.seat)
            else:
                self.assertIsNone(player.sky)
            player.view(poses[i])
            self.assertIsNone(player.sky)
            self.assertEqual(player.money, (0, 4))
        self.assertFalse(self.club.sky_mail)
        self.clock.now += 3.
        self.b.view(poses[1])
        self.a.view(poses[0], pattern)
        self.assertIn(self.b.seat, self.club.sky_mail)
        self.a.sock.close()
        self.wait_leave(self.a.seat)
        self.b.view(poses[1])
        self.assertIsNone(self.b.sky)
        self.assertNotIn(self.a.seat, self.club.last_show)

    def stop_car(self):
        a, b = self.a, self.b
        a.view(cmd=QUERY)
        for tick in range(240):
            self.clock.now += .25
            frame = a.view(HERE)
            if tick % 8 == 0:
                b.view(outer.OTHER)
            for number, trip in main(frame).items():
                if trip[2] & 8 and trip[-1] == 0:
                    return number
        self.fail("No vehicle stopped for a walker")

    def test_fast_forwarding_traffic_does_not_expire_a_live_socket(self):
        self.start(True)
        self.a.view(cmd=QUERY)
        self.b.view(cmd=QUERY)
        waiting = threading.Event()
        read = host.read_exact
        with self.club.lock:
            peer = self.club.connections[self.b.seat]

        def observe(sock, size, deadline=None):
            if sock is peer and size == host.ROW.size:
                waiting.set()
            return read(sock, size, deadline)

        with patch.object(host, "read_exact", observe):
            self.b.view()
            self.assertTrue(waiting.wait(2))
            self.clock.now += 20.
            self.a.view(HERE)
            self.assertEqual(len(self.b.view()), 292)

    def test_full_house_burst_while_two_walkers_keep_moving(self):
        self.start(True)
        self.a.view(cmd=QUERY)
        self.b.view(cmd=QUERY)
        # Wait for every fresh profile to arrive before allowing a single save.
        gate = threading.Barrier(host.LIMIT - 1, timeout=5)
        ready = threading.Event()
        enrol = self.club.house.enrol

        def queued(identity, key):
            gate.wait()
            if not ready.wait(5):
                raise AssertionError("walkers stalled during admission")
            enrol(identity, key)

        def enter(number):
            visitor = self.connect(number)
            visitor.view(cmd=QUERY)
            self.assertEqual(len(visitor.view()), 292)
            return visitor

        with patch.object(self.club.house, "enrol", queued), ThreadPoolExecutor(host.LIMIT - 2) as workers:
            arrivals = [workers.submit(enter, i) for i in range(3, host.LIMIT + 1)]
            try:
                gate.wait()
                for _ in range(3):
                    self.clock.now += .1
                    self.assertEqual(len(self.a.view(HERE)), 292)
                    self.assertEqual(len(self.b.view()), 292)
            finally:
                ready.set()
            everyone = [self.a, self.b] + [f.result() for f in arrivals]
        self.assertEqual(len({v.seat for v in everyone}), host.LIMIT)
        self.assertEqual(len(set(self.club.house.people.values())), host.LIMIT)
        frame = self.a.view(HERE)
        for visitor in everyone[1:]:
            self.assertEqual(visitor.view(), frame)

    def test_arrivals_keep_a_stopped_driver_until_walker_leaves(self):
        self.start(True)
        number = self.stop_car()
        for tick in range(81):
            self.clock.now += .25
            held = self.a.view(HERE)
            if tick % 8 == 0:
                self.b.view(outer.OTHER)
        self.assertEqual(main(held)[number][-1], 0)
        party = [self.b] + [self.connect(i) for i in range(3, 17)]
        for visitor in party:
            visitor.view(cmd=QUERY)
            self.assertEqual(visitor.view(), held)
        self.assertEqual(len(self.club.avenues), 1)
        self.a.sock.close()
        self.wait_leave(self.a.seat)
        for tick in range(8):
            self.clock.now += .25
            moving = self.b.view()
        self.assertGreater(main(moving)[number][-2], main(held)[number][-2])
        for visitor in party:
            self.assertEqual(visitor.view(), moving)

    def test_blocked_pedestrians_have_separate_queues(self):
        self.start(True)
        number = self.stop_car()
        self.b.view(cmd=QUERY)
        frame = self.b.view()
        self.assertEqual(self.b.view(cmd=ACTION.pack(BLOCK, 0, 0, self.a.seat)), frame)
        for tick in range(10):
            self.clock.now += .2
            waiting = self.a.view(HERE)
            free = self.b.view()
        self.assertEqual(main(waiting)[number][-1], 0)
        self.assertGreater(main(free)[number][-1], 0)
        self.assertFalse(main(free)[number][2] & 8)
        for visitor in self.a, self.b:
            visitor.sock.close()
            self.wait_leave(visitor.seat)
        self.assertFalse(self.club.avenues)
