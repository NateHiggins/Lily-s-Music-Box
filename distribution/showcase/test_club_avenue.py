"""Production avenue snapshots with real stock and civil time. No Godot needed."""

from datetime import date
from itertools import combinations
from math import hypot, pi
from random import Random
import struct
import unittest

import club_avenue as road


def overlap(a, b):
    """Oriented stock footprints, including the extra reach of cart horses."""
    def span(trip, axis_x, axis_z):
        x, z, fx, fz = trip.pose()
        origin = x * axis_x + z * axis_z
        forward = axis_x * fx + axis_z * fz
        half = road.KINDS[trip.kind]["width"] * .5
        edge = abs(axis_x * fz - axis_z * fx) * half
        near, far = sorted((trip.front * forward, trip.rear * forward))
        return origin + near - edge, origin + far + edge

    for t in a, b:
        _, _, fx, fz = t.pose()
        for axis in ((fx, fz), (fz, -fx)):
            lo, hi = span(a, *axis)
            left, right = span(b, *axis)
            if hi <= left or right <= lo:
                return False
    return True


class AvenueTests(unittest.TestCase):
    def test_stock_geometry_and_turns(self):
        self.assertEqual(len(road.KINDS), 17)
        self.assertEqual(road.KINDS[16]["id"], "tram")
        for i, kind in enumerate(road.KINDS):
            for flags in range(4):
                t = road.Trip(1, i, flags, Random(i))
                self.assertEqual(t.pe, (-68.8 if t.west else -69.6) + 5.4 - kind["extent"][0])
                self.assertEqual(t.ps, (69.6 if t.west else 68.8) - 5.4 - kind["extent"][1])
                self.assertAlmostEqual(t.entry, 11. + pi * t.entry_radius / 2.)
                self.assertAlmostEqual(t.end, t.stop + pi * t.exit_radius / 2. + 11.)
                for boundary in (11., t.entry, t.stop, t.exit):
                    t.distance = boundary - .001
                    a = t.pose()
                    t.distance += .002
                    b = t.pose()
                    self.assertAlmostEqual(hypot(a[0] - b[0], a[1] - b[1]), .002, places=6)
                    self.assertLess(hypot(a[2] - b[2], a[3] - b[3]), .001)
                t.distance = t.entry + .5
                x, z, _, _ = t.pose()
                self.assertAlmostEqual(x, t.direction * (t.pe + .5))
                self.assertAlmostEqual(z, 7.205 if t.west else 12.005)
                c = road.Trip(2, i, flags, Random(i), True)
                x, z, _, _ = c.pose()
                self.assertEqual(x, (68.8 if flags & 2 else -69.6) - 1.5 * c.direction)
                self.assertEqual(z, 9.527 - 18. * c.direction)
                self.assertEqual(c.end, 36.)

    def test_service_calendar(self):
        def service(month, day, hour):
            return road.schedule((date(1929, month, day) - road.EPOCH).days * 24 + hour)
        winter, _, _, _ = service(1, 4, 10)
        summer, _, _, _ = service(7, 5, 10)
        self.assertGreater(summer[7], winter[7])  # Ice
        self.assertLess(summer[8], winter[8])  # Coal
        self.assertAlmostEqual(service(5, 1, 9)[0][15], service(5, 8, 9)[0][15] * 6.)
        self.assertEqual(service(5, 5, 9)[0][15], 0.)  # Sunday
        self.assertEqual(service(5, 5, 3)[2], 8)
        for hour, minutes in enumerate(road.RAIL["headway_minutes"]):
            self.assertEqual(road.schedule(hour)[3], minutes * 15)
        for second, flags in ((2280, 3), (2310, 0)):
            city = road.Avenue()
            city._dispatch(second, 8)
            self.assertEqual(city.main[0].kind, road.TRAM)
            self.assertEqual(city.main[0].flags, flags)

    def test_wire_ten_minutes_including_stops_braking_and_both_junctions(self):
        city = road.Avenue()
        seen, stopped, exited, cross, kinds = {}, set(), set(), set(), set()
        for i in range(2401):
            at = i * .25
            frame = city.sample(at, (), 480. + at / 60.)
            self.assertIsInstance(frame, bytes)
            self.assertEqual(len(frame), 292)
            self.assertEqual(frame[:4], bytes([1, len(city.main), len(city.cross), 0]))
            self.assertGreater(len(city.main), 0)
            all_trips = city.main + city.cross
            self.assertEqual(len({t.number for t in all_trips}), len(all_trips))
            self.assertLessEqual(sum(t.kind == 15 for t in all_trips), 1)
            for a, b in combinations(all_trips, 2):
                if abs(a.pose()[0] - b.pose()[0]) < 16.:
                    self.assertFalse(overlap(a, b), (at, a.number, b.number, a.pose(), b.pose()))
            for start, group in ((4, city.main), (148, city.cross)):
                self.assertLessEqual(len(group), 12)
                self.assertFalse(any(frame[start + 12 * len(group):start + 144]))
                for j, t in enumerate(group):
                    entry = struct.unpack_from("<IBBBBHH", frame, start + 12 * j)
                    number, kind, flags, paint, coat, cm, speed = entry
                    self.assertNotEqual(number, 0)
                    self.assertEqual(number, t.number)
                    self.assertLess(flags, 32)
                    self.assertLess(paint, len(road.KINDS[kind]["paint"]))
                    self.assertLess(coat, len(road.ROAD["horse_coats"]))
                    self.assertLessEqual(speed, 1100)
                    self.assertAlmostEqual(cm * .01, t.distance, delta=.00501)
                    identity = (kind, flags & 3, paint, coat)
                    if number in seen:
                        previous, old = seen[number]
                        self.assertEqual(previous, identity)
                        self.assertTrue(old <= cm <= old + 276)
                    seen[number] = (identity, cm)
                    kinds.add(kind)
                    if t.cross:
                        self.assertLessEqual(cm, 3600)
                        cross.add(t.east)
                    elif flags & road.WAIT:
                        self.assertTrue(flags & road.BRAKE)
                        self.assertEqual(speed, 0)
                        self.assertEqual(t.distance, t.stop)
                        stopped.add(number)
                    elif t.distance > t.stop:
                        exited.add(number)
        self.assertGreater(len(seen), 40)
        self.assertIn(16, kinds)
        self.assertGreaterEqual(len(kinds), 8)
        self.assertGreater(len(stopped & exited), 15)
        self.assertEqual(cross, {False, True})

    def test_queues_split_for_block_and_recover(self):
        city = road.Avenue()
        people = [(0., 0., 7.205), (0., 0., 12.005)]
        for i in range(601):
            at = i * .1
            frame = city.sample(at, iter(people), 720. + at / 60.)
            self.assertIs(city.sample(at, (), 0.), frame)
        held = {t.number for t in city.main if t.flags & road.PERSON}
        self.assertEqual(len(held), 2)
        self.assertGreaterEqual(sum(t.speed == 0. for t in city.main), 3)
        for t in city.main:
            if t.number in held:
                self.assertEqual(t.speed, 0.)
                self.assertTrue(t.flags & road.BRAKE)
                self.assertAlmostEqual(abs(t.pose()[0]), t.front + .35 + 1.6, delta=.001)
        split = city.fork()
        self.assertIs(split.sample(60., (), 721.), frame)
        for i in range(601, 1201):
            at = i * .1
            city.sample(at, people, 720. + at / 60.)
            split.sample(at, (), 720. + at / 60.)
            for a, b in combinations(city.main + city.cross, 2):
                if abs(a.pose()[0] - b.pose()[0]) < 16.:
                    self.assertFalse(overlap(a, b))
        self.assertEqual(held, {t.number for t in city.main if t.flags & road.PERSON})
        self.assertFalse(any(t.flags & road.PERSON for t in split.main))
        self.assertFalse(any(t.number in held and abs(t.pose()[0]) < 10. for t in split.main))
        self.assertNotEqual(city.frame, split.frame)

    def test_cached_cadence_idle_recovery_and_spawn_clearance(self):
        one = road.Avenue()
        late = road.Avenue()
        for i in range(401):
            now = 81923.5 + i * .1
            a = one.sample(now, [], 1100. + i / 600.)
            if i % 5 == 0:
                self.assertEqual(a, late.sample(now, [], 1100. + i / 600.))
        after = 1.e7
        fresh = road.Avenue()
        self.assertEqual(one.sample(after, [], 1250.), fresh.sample(after, [], 1250.))
        t = one.main[0]
        x, z, _, _ = t.pose()
        another = road.Avenue()
        another.sample(after, [(x, 0., z)], 1250.)
        self.assertNotIn(t.number, {v.number for v in another.main})


if __name__ == "__main__":
    unittest.main()
