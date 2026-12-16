"""Check the club's traffic against the art roster and walk its real clock."""

import ast
import json
from math import pi
from pathlib import Path
import re
import struct
import unittest
from unittest.mock import patch

import club_traffic as road

GAME = Path(__file__).resolve().parents[2] / "game"


def read(frame):
    assert isinstance(frame, bytes) and len(frame) == 64 and frame[0] == 1
    return list(struct.iter_unpack("<HB", frame[1:]))


def roster(source, name):
    literal = re.search(rf"^const {name} = (\[.*?\]\s*\])", source, re.DOTALL | re.MULTILINE)
    return tuple(tuple(row) for row in ast.literal_eval(literal[1]))


class TrafficTests(unittest.TestCase):
    def setUp(self):
        self.fleet = road.Fleet()

    def test_godot_sources_and_wire_order(self):
        streets = (GAME / "showcase/ward_streets.gd").read_text(encoding="utf-8")
        timetable = (GAME / "showcase/v4/traffic_timetable.gd").read_text(encoding="utf-8")
        world = (GAME / "showcase/v4/world.gd").read_text(encoding="utf-8")
        stock = GAME / "data/orison_v2/exterior/street_traffic.json"
        models = json.loads(stock.read_text(encoding="utf-8"))["kinds"]
        motors, shifts = roster(streets, "MOTORS"), roster(streets, "SHIFTS")
        self.assertEqual((motors, shifts), (road.MOTORS, road.SHIFTS))
        first = [(lane, group[0]) for lane, group in zip(motors, shifts)]
        later = [(lane, k) for lane, group in zip(motors, shifts) for k in group[1:]]
        self.assertEqual(len(self.fleet.cars), 21)
        for i, (line, kind) in enumerate(first + later):
            car = self.fleet.cars[i]
            lane = car.lane
            self.assertEqual((car.index, car.kind), (i, kind))
            self.assertEqual((lane.x, lane.first, lane.last), line)
            self.assertEqual([car.rear, car.front], models[kind]["extent"])
            self.assertEqual(lane.radius, {0: 1.23, 72: 1.40}.get(line[0], 1.65))
            self.assertLess(lane.length * 100, 65536)
        for name in ("CRUISE", "BEND", "RAMP", "RELEASE", "DECEL", "CLEARANCE", "WIDTH"):
            value = re.search(rf"^const {name} = ([.\d]+)", timetable, re.MULTILINE)
            self.assertEqual(getattr(road, name), float(value[1]))
        digits = re.search(r"const OPENING_BELL = ([.\d]+) \* ([.\d]+)", world)
        self.assertEqual(road.OFFSET, float(digits[1]) * float(digits[2]))

    def test_opening_sample_and_uninterrupted_service(self):
        frame = read(self.fleet.sample(0., []))
        self.assertEqual(frame[:8], [
            (6085, 40), (8863, 40), (13161, 40), (7729, 40),
            (4174, 40), (5046, 40), (16523, 40), (18051, 16),
        ])
        # Different network cadences must reach the same road position,
        # including at bends and long after a full circuit.
        sparse = road.Fleet()
        sparse.sample(0., [])
        for tick in range(1, 1201):
            now = tick * .1
            dense = read(self.fleet.sample(now, []))
            if not tick % 6:
                slow = read(sparse.sample(now, []))
                fresh = read(road.Fleet().sample(now, []))
                self.assertEqual([d for d, _ in dense], [d for d, _ in slow])
                self.assertEqual([d for d, _ in dense], [d for d, _ in fresh])
                self.assertTrue(all(16 <= speed <= 40 for _, speed in dense))

    def test_acceleration_cruise_and_both_bends(self):
        car = self.fleet.cars[0]
        lane = car.lane
        self.assertAlmostEqual(lane.half_time, 41.3 + pi * 1.65 / 2)
        for half in (0, 1):
            base = half * lane.half_time - car.departure
            start = half * lane.half_road
            for seconds, metres in ((0., 0.), (.5, 1.25), (1.5, 5.25),
                                    (2.5, 10.25), (40.8, 200.75), (41.3, 202.), (42., 203.4)):
                self.assertAlmostEqual(car.scheduled(base + seconds), start + metres)
            x, z, fx, fz = lane.pose(start + lane.span + pi * lane.radius / 2)
            self.assertAlmostEqual(x, -184.)
            self.assertAlmostEqual(z, -149.65 if half else 55.65)
            self.assertAlmostEqual(fx, -1. if half else 1.)
            self.assertAlmostEqual(fz, 0.)

    def check_spacing(self, previous, records, dt):
        for car in self.fleet.cars:
            here, flags = records[car.index]
            leader = self.fleet.cars[car.leader]
            length = car.lane.length * 100
            pitch = (records[leader.index][0] - here) % length
            gap = pitch / 100 - car.front + leader.rear
            self.assertGreaterEqual(gap, 1.65 - .011)
            self.assertLessEqual(flags & 63, 56)
            # Use the actual cm on the wire. Allow a half centimetre at
            # each endpoint and at the join between the two straightaways.
            delta = here - previous[car.index][0]
            if delta < -length / 2:
                delta += length
            self.assertGreaterEqual(delta, -.011 * 100)
            self.assertLessEqual(delta, 700 * dt + 1.1)

    def test_crosswalk_queue_departs_in_order_and_returns_to_schedule(self):
        block = [(-185.65, 0., -80.)]
        prev = read(self.fleet.sample(0., []))
        for tick in range(1, 361):
            frame = read(self.fleet.sample(tick * .2, iter(block)))
            self.check_spacing(prev, frame, .2)
            prev = frame
            if tick == 10:
                self.assertEqual(frame[0], (6472, 128))
                self.assertFalse(any(flags & 64 for _, flags in frame))
            if tick == 110:
                self.assertEqual(frame[10], (5867, 64))
                self.assertFalse(frame[9][1] & 64)
        order = [0, 10, 9, 8]
        self.assertEqual([frame[i] for i in order],
                         [(6472, 128), (5867, 64), (5302, 64), (4782, 64)])
        released = {}
        for step in range(1, 31):
            frame = read(self.fleet.sample(72. + step / 30., []))
            self.check_spacing(prev, frame, 1 / 30.)
            prev = frame
            for i in order:
                if frame[i][1] & 63:
                    released.setdefault(i, step)
        self.assertEqual(released, {0: 1, 10: 2, 9: 3, 8: 4})
        self.assertEqual(frame[0][1], 22)  # release at 2.8 m/s per second
        for tick in range(1, 575):
            frame = read(self.fleet.sample(73. + tick * .5, []))
            self.check_spacing(prev, frame, .5)
            prev = frame
        self.assertEqual(frame, read(road.Fleet().sample(360., [])))

    def test_crossing_on_return_curve_and_walker_filters(self):
        f = self.fleet
        for i in range(250, 336):
            frame = read(f.sample(.1 * i, [(-182.35, 0., 53.2)]))
        self.assertEqual(frame[0][1], 128)
        self.assertGreater(frame[0][0], 20200)
        self.assertLess(frame[0][0], 20719)
        f = road.Fleet()
        for i in range(51):
            # One walker above the lane and one in the opposite lane.
            frame = read(f.sample(i * .1, [(-185.65, 2.21, -80.), (-182.35, 0., -80.)]))
        self.assertEqual(frame[0], (8585, 40))

    def test_all_circuits_blocked_for_multiple_laps(self):
        people = [(x - self.fleet.cars[i].lane.radius, 0., start + 8.)
                  for i, (x, start, _) in enumerate(road.MOTORS)]
        prev = read(self.fleet.sample(0., people))
        for i in range(1, 721):
            frame = read(self.fleet.sample(i * .4, people if i <= 500 else []))
            self.check_spacing(prev, frame, .4)
            prev = frame
            if i == 500:
                self.assertEqual(sum(bool(flags & 128) for _, flags in frame), 8)
                self.assertEqual(sum(bool(flags & 64) for _, flags in frame), 13)
                self.assertTrue(all(not flags & 63 for _, flags in frame))
        self.assertTrue(all(flags & 63 for _, flags in frame))

    def test_repeated_sample_late_arrival_and_bounded_stall(self):
        f = self.fleet
        car = f.cars[0]
        here = (-185.65, 0., -87.15)
        with patch.object(car, "advance", wraps=car.advance) as move:
            initial = f.sample(0., [here])
            self.assertEqual(move.call_count, 1)
            self.assertLessEqual(read(initial)[0][0], 6085 - 328)
            self.assertEqual(read(initial)[0][1], 128)
            self.assertIs(f.sample(0., []), initial)
            self.assertIs(f.sample(-.1, []), initial)
            f.sample(.8, [])
            self.assertEqual(move.call_count, 25)
            self.assertEqual(f.sample(99999., []), road.Fleet().sample(99999., []))
            self.assertEqual(move.call_count, 26)
            self.assertEqual(f.sample(0., []), road.Fleet().sample(0., []))
            self.assertEqual(move.call_count, 27)


if __name__ == "__main__":
    unittest.main()
