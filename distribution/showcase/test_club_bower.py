"""Shared Bower footsteps on the club's fixed-size wire."""

import hashlib
import tempfile
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, RESTORE, STREET, NONE, HOME, DETAIL
from club_pool import IDLE, FELT
from orison_club import BOWER, HEADER, HIDDEN, OBSERVE, ROW, SHOW, TUNED, Club


class BowerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.club = Club(tmp.name)
        self.addCleanup(self.club.house.db.close)
        self.now = self.club.start
        clock = patch("orison_club.time.monotonic", lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        self.a, self.b, self.c = (self.club.join() for _ in range(3))
        for seat in (self.a, self.b, self.c):
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")
        self.send(self.a)
        self.send(self.b)

    def send(
        self, seat, z=41, *, x=112, y=-0.02, dial=BOWER, zone=STREET, flags=0, cmd=NONE
    ):
        raw = ROW.pack(dial, x, y, z, 0, zone, flags, 0, 255, 0, 0, 0, 0)
        reply = self.club.exchange(seat, raw, cmd, IDLE, OBSERVE)
        offset = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        size = HEADER.unpack_from(reply)[2]
        self.assertEqual(len(reply), offset + size * ROW.size)
        self.rows = {r[0]: r for r in ROW.iter_unpack(reply[offset:])}
        return {
            sender: (r[5] >> 5) - 1
            for sender, r in self.rows.items()
            if r[5] & 31 == STREET and r[5] >> 5
        }

    def test_each_key_both_ways_once_without_echo_or_storage(self):
        for key in (0, 1, 2, 3, 4, 3, 2, 1, 0):
            self.now += 0.25
            z = 38 + 2 * key
            self.assertEqual(self.send(self.a, z, flags=51), {})
            self.assertEqual(self.send(self.b), {self.a: key})
            self.assertEqual(self.rows[self.a][5:7], (1 + 32 * (key + 1), 51))
            self.assertEqual(self.club.rows[self.a][5], STREET)
            self.send(self.a, z)
            self.assertEqual(self.send(self.b), {})
        self.assertEqual(self.club.discs[STREET][0], 0)

    def test_one_listener_hears_two_neighbours_and_they_hear_each_other(self):
        self.send(self.c)
        self.send(self.a, 38)
        self.assertEqual(self.send(self.c, 46), {self.a: 0})
        self.assertEqual(self.send(self.a, 38), {self.c: 4})
        self.assertEqual(self.send(self.b), {self.a: 0, self.c: 4})
        self.assertEqual(self.send(self.b), {})

    def test_counterpoint_across_the_court_in_both_directions(self):
        self.send(self.b, 36, x=88.4)
        self.send(self.c, 36, x=75)
        for key in range(5):
            self.now += 0.25
            bell, pipe = 38 + key * 2, 35 + key * 3
            self.send(self.a, bell)
            self.assertEqual(self.send(self.b, pipe, x=88.4), {self.a: key})
            self.assertEqual(self.send(self.a, bell), {self.b: key})
            self.assertEqual(self.send(self.c, pipe, x=75), {})
        self.now += 0.25
        self.send(self.b, 35, x=87.47)
        self.send(self.b, 35.55, x=88.4)
        self.send(self.b, 35, x=88.4, y=0.28)
        self.assertEqual(self.send(self.a, 46), {})

    def test_contact_limits_and_non_street_poses(self):
        self.send(self.a, 42, x=112.93)
        self.send(self.a, 42, y=0.28)
        self.send(self.a, 42.55)
        self.assertEqual(self.send(self.b), {})
        self.send(self.a, 41.47, x=111.09, y=0.26)
        self.assertEqual(self.send(self.b), {self.a: 2})
        for zone in (0, 2, 3, 4, 5, 6, HIDDEN):
            self.now += 0.15
            self.send(self.a)
            self.send(self.a, 42, zone=zone)
            self.assertEqual(self.send(self.b), {})
            self.assertNotIn(self.a, self.rows)
        with self.assertRaises(ValueError):
            self.send(self.a, 42, zone=97)

    def test_no_replay_for_newcomers_or_after_walking_out_of_earshot(self):
        self.send(self.a, 42)
        self.assertEqual(self.send(self.c, 44), {})
        self.assertEqual(self.send(self.b, 42, x=124.01), {})
        self.now += 0.25
        self.send(self.a, 40)
        self.assertEqual(self.send(self.b, 42, x=123.99), {})
        self.assertEqual(self.send(self.c, 44), {self.a: 1})
        self.now += 0.25
        self.send(self.a, 42)
        self.assertEqual(self.send(self.b, 42, x=123.99), {self.a: 2})

    def test_rate_limit_coalescing_expiry_and_stale_positions(self):
        self.send(self.a, 42)
        self.now += 0.05
        self.send(self.a, 44)
        self.assertEqual(self.send(self.b), {self.a: 2})
        self.now += 0.15
        self.send(self.a, 46)
        self.now += 0.15
        self.send(self.a, 44)
        self.assertEqual(self.send(self.b), {self.a: 3})
        self.now += 0.2
        self.send(self.a, 42)
        self.now += 0.41
        self.assertEqual(self.send(self.b), {})
        self.now += 0.5
        self.send(self.a, 38)
        self.assertEqual(self.send(self.b), {})
        self.now += 0.4
        self.send(self.a, 40)
        self.now += 0.3
        self.send(self.a, 42)
        self.assertEqual(self.send(self.b), {})

    def test_deactivate_from_either_side_and_rearm_silently(self):
        for quiet in (dict(dial=1), dict(dial=TUNED | BOWER), dict(flags=4)):
            self.now += 0.25
            self.send(self.a)
            self.send(self.a, 42)
            self.assertEqual(self.send(self.b, **quiet), {})
            self.assertEqual(self.rows[self.a][5], STREET)
            self.assertEqual(self.send(self.b), {})
            self.now += 0.25
            self.send(self.a, 44)
            self.send(self.a, 44, **quiet)
            self.send(self.a, 44)
            self.assertEqual(self.send(self.b), {})

    def test_block_then_undo_cannot_revive_a_strike(self):
        self.send(self.a, 38)
        self.send(self.a, 38, cmd=ACTION.pack(BLOCK, 0, 0, self.b))
        receipt = self.club.house.latest_block(self.a)
        self.assertTrue(receipt)
        self.send(self.a, 38, cmd=ACTION.pack(RESTORE, 0, 0, receipt))
        self.assertEqual(self.send(self.b), {})
        self.assertIn(self.a, self.rows)
        self.send(self.c)
        self.now += 0.25
        self.send(self.a, 42)
        self.assertEqual(self.send(self.b, cmd=ACTION.pack(BLOCK, 0, 0, self.a)), {})
        self.assertNotIn(self.a, self.rows)
        self.assertEqual(self.send(self.c), {self.a: 2})
        self.now += 0.25
        self.send(self.b, 40)
        self.assertEqual(self.send(self.a, 42), {})
        self.assertNotIn(self.b, self.rows)
        self.assertEqual(self.send(self.c), {self.b: 1})

    def test_departing_player_leaves_no_note_or_held_key(self):
        self.send(self.a, 42)
        self.club.leave(self.a)
        self.assertNotIn(self.a, self.club.bower)
        self.assertNotIn(self.a, self.club.struck)
        self.assertEqual(self.send(self.b), {})
        self.assertNotIn(self.a, self.rows)
