import math
import tempfile
import unittest
from unittest.mock import patch

from club_pool import CENTRE, CUE, FELT, IDLE, Rack
from orison_club import Club, ROW, HEADER

# Four unmodified starting balls, alternating between clients.
AIM = (-0.7480136752, 0.9154120684, -0.8881055117, -2.8556852341)


class TestPool(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.club = Club(temp.name)
        self.addCleanup(self.club.house.db.close)
        self.table = self.club.billiards
        for _ in range(3):
            self.club.join()
        self.now = 1.0
        self.send(1)
        self.send(2)

    def send(
        self,
        seat,
        target=0,
        match=0,
        shot=0,
        angle=0.0,
        flag=0,
        zone=4,
        distance=1.0,
        paused=False,
        token=1,
    ):
        row = ROW.pack(
            0,
            CENTRE[0] + distance,
            CENTRE[1],
            CENTRE[2],
            0,
            zone,
            4 if paused else 0,
            0,
            255,
            0,
            0,
            0,
            0,
        )
        with patch("orison_club.time.monotonic", return_value=self.now):
            cue = (
                CUE.pack(token, target, match, shot, angle, 0.52, flag)
                if target
                else IDLE
            )
            data = self.club.exchange(seat, row, cue=cue)
        return FELT.unpack_from(data, HEADER.size)

    def join(self):
        self.assertEqual(self.send(1, 2)[0], 0)
        self.assertEqual(self.send(2)[1], 1)
        self.assertEqual(self.send(2, 1)[:3], (1, 1, 2))

    def test_all_four(self):
        self.join()
        for shot, angle in enumerate(AIM):
            seat = shot % 2 + 1
            self.assertEqual(self.send(seat, 3 - seat, 1, shot, angle, 2)[4], shot + 1)
            for _ in range(15):
                self.now += 0.25
                a = self.send(1, 2)
                b = self.send(2, 1)
                c = self.send(3)
            self.assertEqual(a[4:], b[4:])
            self.assertEqual(a[4:], c[4:])
            self.assertEqual(sum(a[14::3]), shot + 1)
            self.assertEqual(a[5], seat % 2)
        self.assertEqual(self.send(1, 2, 1, 4, 0, 2)[4], 4)

    def test_range_and_privacy(self):
        self.send(1, 2)
        self.assertFalse(self.send(2, 1, distance=5)[0])
        self.assertFalse(self.send(2, 1, zone=0)[0])
        self.assertTrue(self.send(2, 1)[0])
        self.assertFalse(self.send(3, zone=5)[0])
        self.assertFalse(self.send(3, distance=8)[0])
        self.assertFalse(self.send(2, 1, zone=0)[0])
        self.assertFalse(self.send(2, 1)[0])

    def test_replayed_strokes_and_visitor(self):
        self.join()
        self.assertFalse(self.send(2, 1, 1, 0, 0, 2)[4])
        self.assertFalse(self.send(3, 1, 1, 0, 0, 2)[4])
        self.assertFalse(self.send(1, 2, 0, 0, 0, 2)[4])
        self.assertEqual(self.send(1, 2, 1, 0, 0, 2)[4], 1)
        self.assertEqual(self.send(1, 2, 1, 0, 0, 2)[4], 1)
        self.club.leave(2)
        self.assertFalse(self.send(1, 2)[0])
        self.assertFalse(self.send(3, 1)[0])
        self.assertEqual(self.send(1, 3, token=2)[0], 2)
        self.assertEqual(self.send(3, 1, 1, 0, 0, 2)[4], 0)

    def test_pause_and_timeout(self):
        self.join()
        self.send(2, 1, paused=True)
        self.assertFalse(self.send(1, 2, 1, 0, 0, 2)[4])
        self.send(2, 1)
        self.assertEqual(self.send(1, 2, 1, 0, 0, 2)[4], 1)
        self.now += 4
        self.assertFalse(self.send(1, 2)[0])
        self.assertFalse(self.table.players)

    def test_full_club_can_watch(self):
        self.join()
        for _ in range(13):
            self.club.join()
        for seat in range(3, 17):
            self.assertEqual(self.send(seat)[:3], (1, 1, 2))
        for seat in range(3, 17):
            self.assertEqual(self.send(seat, 1, 1, 0, 0, 2)[4], 0)
        self.assertEqual(self.table.players, (1, 2))

    def test_idle_pair_releases_table(self):
        self.join()
        for _ in range(46):
            self.now += 2
            self.send(1, 2)
            self.send(2, 1)
        self.assertFalse(self.table.players)
        self.assertFalse(self.send(1, 2)[0])
        self.assertFalse(self.send(2, 1)[0])
        self.assertFalse(self.send(1, 2, token=2)[0])
        self.assertEqual(self.send(2, 1, token=2)[:3], (2, 1, 2))

    def test_drawing_follows_current_player(self):
        self.join()
        state = self.send(1, 2, 1, 0, -0.5, 1)
        self.assertEqual(state[6], -0.5)
        self.assertEqual(state[8], 2)
        self.assertEqual(self.send(2, 1, 1, 0, 1.0, 1)[6], -0.5)
        self.assertEqual(self.send(1, 2, 1, 0, 0.0, 0)[8], 0)
        self.send(1)
        self.assertFalse(self.send(2, 1)[0])

    def test_invalid_input(self):
        self.join()
        with self.assertRaises(ValueError):
            self.send(1, 2, 1, 0, math.nan, 2)

    def test_scratch_avoids_occupied_start(self):
        rack = Rack()
        rack.xy[1] = rack.xy[0]
        rack.xy[0] = 0.32j
        rack.aim(math.pi / 2, 0.43, 2)
        rack.advance(3.0)
        self.assertFalse(rack.rolling)
        self.assertEqual(rack.turn, 1)
        self.assertFalse(rack.drop[0])
        self.assertGreater(abs(rack.xy[0] - rack.xy[1]), 0.055)
