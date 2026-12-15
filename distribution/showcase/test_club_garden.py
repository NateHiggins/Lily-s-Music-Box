"""Exercise public workrooms through complete club packets."""

import hashlib
import tempfile
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, DETAIL, HOME, NONE, RESTORE, STREET
from club_pool import FELT, IDLE
from orison_club import (
    CONSERVATORY,
    LUGGAGE,
    TEND,
    TUNED,
    BOWER,
    HIDDEN,
    OBSERVE,
    HEADER,
    ROW,
    SHOW,
    SILENCE,
    Club,
)


class GardenTests(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.club = Club(d.name)
        self.addCleanup(self.club.house.db.close)
        self.now = self.club.start
        timer = patch("orison_club.time.monotonic", lambda: self.now)
        timer.start()
        self.addCleanup(timer.stop)
        self.a, self.b, self.c, self.d = (self.club.join() for _ in range(4))
        for seat in (self.a, self.b, self.c, self.d):
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")

    def send(
        self,
        seat,
        bed=0,
        *,
        zone=CONSERVATORY,
        dial=None,
        pos=None,
        y=-127.0,
        flags=0,
        cmd=NONE,
    ):
        x, z = pos or [(0, 3), (-1.7, 1.32), (-1.7, -1.15), (1.7, -1.15)][bed]
        if dial is None:
            dial = TEND | bed if bed else 0
        raw = ROW.pack(dial, x, y, z, 0, zone, flags, 37, 255, 0, 0, 0, 0)
        reply = self.club.exchange(seat, raw, cmd, IDLE, OBSERVE)
        offset = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        header = HEADER.unpack_from(reply)
        self.assertEqual(len(reply), offset + ROW.size * header[2])
        self.rows = {r[0]: r for r in ROW.iter_unpack(reply[offset:])}
        self.assertEqual(header[3], zone)
        self.assertEqual(header[8], SILENCE)
        return header[5]

    def advance(self, seconds, *seats):
        while seconds > 0:
            self.now += min(1, seconds)
            seconds -= 1
            for seat in seats:
                self.send(seat)

    def test_same_coordinates_in_different_rooms_do_not_mix(self):
        self.assertEqual((CONSERVATORY, LUGGAGE, TEND), (7, 8, 1 << 27))
        self.assertEqual(self.send(self.a, 1), 1)
        self.assertEqual(self.send(self.b, 2, zone=LUGGAGE), 0)
        self.assertSetEqual(set(self.rows), {self.b})
        self.assertEqual(self.send(self.c, zone=LUGGAGE), 0)
        self.assertSetEqual(set(self.rows), {self.b, self.c})
        self.assertEqual(self.send(self.c), 1)
        self.assertSetEqual(set(self.rows), {self.a, self.c})
        self.assertEqual(self.send(self.a, zone=HIDDEN), 0)
        self.assertEqual(self.send(self.c), 0)

    def test_garden_and_luggage_jam_live_only(self):
        for room in (CONSERVATORY, LUGGAGE):
            for _ in range(6):
                for seat in (self.a, self.b):
                    self.assertEqual(self.send(seat, zone=room, flags=8 | 32), 0)
                    self.assertEqual(self.rows[seat][6:8], (32, 37))
                self.now += 0.5
            self.assertNotIn(room, self.club.discs)
            self.assertFalse(self.club.file(room).exists())
            self.assertEqual(self.send(self.a, zone=room, dial=TUNED), 0)
            self.assertNotIn(self.a, self.club.listeners)
        self.assertEqual(len(self.club.discs), 7)

    def test_check_room_pose_and_bench_coordinates(self):
        for room in (CONSERVATORY, LUGGAGE):
            for kwargs in [dict(pos=(3.82, 0)), dict(pos=(0, -4.7)), dict(y=1)]:
                with self.assertRaises(ValueError):
                    self.send(self.a, zone=room, **kwargs)
        with self.assertRaises(ValueError):
            self.send(self.a, zone=9)
        self.assertEqual(self.send(self.a, 1, y=-126), 0)
        self.assertEqual(self.send(self.a, 2, pos=(0, 0)), 0)
        self.assertEqual(self.send(self.a, 3, zone=STREET), 0)
        self.assertEqual(self.send(self.a, 1, flags=4), 0)
        for dial in [TEND, TEND | 4, BOWER | TEND | 1, TUNED | TEND | 1]:
            self.assertEqual(self.send(self.a, 1, dial=dial), 0)
        self.assertEqual(self.send(self.a, 1), 1)
        self.assertEqual(self.send(self.a, 2), 1)  # too fast
        self.now += 0.25
        self.assertEqual(self.send(self.a, 2), 1)  # same packet
        self.send(self.a)
        self.assertEqual(self.send(self.a, 2), 3)

    def test_no_bloom_solo_or_bed_capture_by_holding(self):
        for bed, mask in [(1, 1), (2, 3), (3, 7)]:
            self.assertEqual(self.send(self.a, bed), mask)
            self.now += 0.3
        for _ in range(18):
            self.now += 1
            self.send(self.a, 3)
        self.assertEqual(self.send(self.a), 0)

    def test_two_people_three_beds_in_any_order_repeat(self):
        before = self.club.house.stats(self.a)
        for _ in range(2):
            self.assertEqual(self.send(self.a, 3), 4)
            self.assertEqual(self.send(self.b, 1), 5)
            self.advance(0.25, self.a, self.b)
            self.assertEqual(self.send(self.a, 2), 15)
            self.assertEqual(self.send(self.b), 15)
            self.advance(11, self.a, self.b)
            self.assertEqual(self.send(self.c), 15)
            self.advance(1, self.a, self.b, self.c)
            self.assertEqual(self.send(self.c), 0)
        self.assertEqual(before, self.club.house.stats(self.a))

    def test_fresh_heartbeat_does_not_extend_individual_bed(self):
        self.send(self.a, 3)
        self.advance(10, self.a, self.b)
        self.send(self.b, 2)
        self.advance(8.1, self.a, self.b)
        self.assertEqual(self.send(self.c, 1), 3)
        self.assertEqual(self.send(self.a, 3), 15)
        self.assertEqual(self.send(self.b), 15)

    def test_stale_or_departed_work_does_not_linger(self):
        self.send(self.a, 1)
        self.send(self.b, 2)
        self.advance(1.6, self.a)
        self.assertEqual(self.send(self.b, 3), 5)
        self.assertEqual(self.send(self.b, flags=4), 0)
        self.assertEqual(self.send(self.a), 1)
        self.assertEqual(self.send(self.b, 2), 3)
        self.assertEqual(self.send(self.c, 3), 15)
        self.club.leave(self.c)
        self.assertEqual(self.send(self.a), 0)
        self.assertEqual(self.send(self.b), 0)
        self.assertNotIn(self.c, self.club.garden)

    def test_incompatible_gardeners_cannot_signal_or_match_through_spectator(self):
        self.send(self.a, cmd=ACTION.pack(BLOCK, 0, 0, self.b))
        self.send(self.b)
        self.send(self.c)
        self.assertEqual(self.send(self.a, 1), 1)
        self.assertEqual(self.send(self.b, 2), 2)
        self.assertNotIn(self.a, self.rows)
        self.assertEqual(self.send(self.c, 3), 7)
        self.assertEqual(self.send(self.a), 5)
        self.assertEqual(self.send(self.b), 6)
        self.now += 0.25
        self.assertEqual(self.send(self.a, 2), 15)
        self.assertEqual(self.send(self.c), 15)
        self.assertEqual(self.send(self.b), 6)
        self.assertEqual(self.send(self.d), 15)

    def test_block_interrupts_active_bloom_without_resurrecting_on_undo(self):
        self.send(self.a, 1)
        self.send(self.b, 2)
        self.assertEqual(self.send(self.c, 3), 15)
        self.assertEqual(self.send(self.a, cmd=ACTION.pack(BLOCK, 0, 0, self.b)), 0)
        ticket = self.club.house.latest_block(self.a)
        self.assertEqual(self.send(self.a, cmd=ACTION.pack(RESTORE, 0, 0, ticket)), 0)
        self.assertEqual(self.send(self.b), 0)
        self.assertEqual(self.send(self.c), 0)
