"""Daily outings under the club lock, with actual households and normalized wire poses."""

import datetime as dt
import hashlib
import hmac
import json
import struct
import tempfile
import unittest
from unittest.mock import patch

import club_outings
import orison_club as host
from club_house import BLOCK

CARD = struct.Struct("<IBBBB")
POLL, JOIN, LEAVE, WAVE, STAMP, NEXT = range(6)
EMPTY = (0, 0, 0, 0, 0)
OPENING = dt.date(2026, 11, 10)


class OutingTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.club = host.Club(tmp.name, open_house=True)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.book = club_outings.Outings(self.club)
        self.today = OPENING
        self.now = 1000.
        self.a, self.b, self.c, self.d = [self.arrive(i) for i in (1, 2, 3, 4)]

    def arrive(self, number):
        seat = self.club.join()
        secret = bytes([number]) * 32
        owner = hashlib.sha256(secret).digest()
        proof = hmac.digest(secret, b"nonce", "sha256") if self.house.key(owner) else secret
        self.house.register(seat, owner, proof, b"nonce")
        self.place(seat)
        return seat

    def place(self, seat, zone=0, x=0., y=0., flags=0):
        raw = host.ROW.pack(0, x, y, 0., 0., zone, flags, 0, 255, 0, 0, 0, 0)
        self.club.rows[seat] = host.normalize(raw, seat)
        self.club.last[seat] = self.now

    def ask(self, seat, action=POLL):
        with self.club.lock:
            self.club.last[seat] = self.now
            return CARD.unpack(self.book.answer(self.club, seat, action, self.today, self.now))

    def advance(self, elapsed=3.):
        self.now += elapsed
        for seat in self.club.rows:
            self.club.last[seat] = self.now

    def pair(self):
        self.ask(self.a, JOIN)
        self.ask(self.b, JOIN)
        self.advance()
        self.assertEqual(self.ask(self.a)[:2], (self.b, 2))

    def test_calendar_and_leap_day(self):
        route = [0, 3, 2, 1, 4, 5, 3, 1, 4, 0, 3, 2, 1, 4, 5, 1, 3]
        for i in range(365):
            day = OPENING + dt.timedelta(days=i)
            self.assertEqual(club_outings.day_index(day), i)
            self.assertEqual(club_outings.destination(day), route[i % len(route)])
        self.assertEqual(club_outings.day_index(dt.date(2028, 2, 29)),
                         club_outings.day_index(dt.date(2028, 2, 28)))
        self.assertEqual(club_outings.day_index(dt.date(2028, 3, 1)), 111)

    def test_waves_then_two_stamps_at_destination_no_currency(self):
        a, b = self.a, self.b
        self.assertEqual(self.ask(a, JOIN), (0, 1, 0, 1, 0))
        self.advance()
        self.assertEqual(self.ask(b), (0, 0, 0, 1, 0))
        self.assertIsNone(self.book.partner(b))
        self.ask(a, LEAVE)
        self.ask(a, JOIN)
        self.ask(b, JOIN)
        self.advance(2.99)
        self.assertEqual(self.ask(a)[1:4], (1, 0, 2))
        self.advance(.02)
        self.assertEqual(self.ask(a), (b, 2, 16, 0, 0))
        self.assertEqual(self.ask(b, STAMP), (a, 2, 16, 0, 0))
        self.place(b, zone=1)
        self.assertEqual(self.ask(a, WAVE)[2], 16)
        self.place(a, zone=1, x=4.01)
        self.assertEqual(self.ask(a, WAVE)[2], 16)
        self.place(a, zone=1, x=4.)
        self.assertEqual(self.ask(a, WAVE)[2], 17)
        self.assertEqual(self.ask(b)[2], 18)
        self.assertEqual(self.ask(b, WAVE), (a, 3, 19, 0, 0))
        self.assertEqual(self.ask(a, STAMP)[2], 19)
        self.place(a)
        self.place(b, x=5.)
        self.assertEqual(self.ask(a, STAMP)[2], 19)
        self.place(b, x=4.)
        self.assertEqual(self.ask(a, STAMP), (b, 3, 23, 0, 0))
        self.assertEqual(self.ask(b), (a, 3, 27, 0, 0))
        self.assertEqual(self.ask(b, STAMP), (a, 4, 31, 0, 0))
        with patch("club_outings.os.replace", side_effect=AssertionError("duplicate I/O")):
            self.assertEqual(self.ask(a, STAMP), (b, 4, 31, 0, 0))
            self.assertEqual(self.ask(b, LEAVE), (0, 5, 4, 0, 0))
            self.assertEqual(self.ask(a), (0, 5, 4, 0, 0))
        for seat in (a, b):
            self.assertEqual(self.house.stats(seat)[:2], (0, 4))

    def test_solo_from_queue_reconnect_pair_again_and_reset_at_midnight(self):
        self.ask(self.a, JOIN)
        self.assertEqual(self.ask(self.a, STAMP), (0, 5, 4, 0, 0))
        self.club.leave(self.a)
        self.a = self.arrive(1)
        self.book = club_outings.Outings(self.club)
        self.assertEqual(self.ask(self.a), (0, 5, 4, 0, 0))
        self.assertEqual(self.ask(self.b, STAMP), (0, 5, 4, 0, 0))
        self.pair()
        self.ask(self.a, WAVE)
        self.assertEqual(self.ask(self.b, WAVE)[1:3], (3, 19))
        self.ask(self.b, STAMP)
        self.assertEqual(self.ask(self.a, STAMP)[1], 4)
        text = self.book.path.read_text()
        for seat in (self.a, self.b):
            self.assertNotIn(self.house.people[seat].hex(), text)
        self.today += dt.timedelta(days=1)
        self.assertEqual(self.ask(self.a), EMPTY)
        self.assertEqual(self.ask(self.b, STAMP), EMPTY)
        self.place(self.b, zone=3)
        self.assertEqual(self.ask(self.b, STAMP)[1], 5)

    def test_history_preference_restored_and_rematch_opt_out(self):
        a, b, c, d = self.a, self.b, self.c, self.d
        self.pair()
        self.ask(a, WAVE)
        self.ask(b, WAVE)
        self.book = club_outings.Outings(self.club)
        self.pair()
        self.assertEqual(self.ask(b)[2], 0)
        self.assertEqual(self.ask(a, NEXT), (0, 1, 0, 1, 0))
        self.assertIsNone(self.book.partner(b))
        self.ask(b, JOIN)
        self.advance()
        self.assertEqual(self.ask(a)[1], 1)
        self.ask(c, JOIN)
        self.advance()
        self.assertEqual(self.ask(a)[0], c)
        self.book = club_outings.Outings(self.club)
        for seat in (a, b, c, d):
            self.ask(seat, JOIN)
        self.advance()
        self.assertEqual(self.ask(a)[:3], (c, 2, 16))
        self.assertEqual(self.ask(b)[0], d)
        self.today += dt.timedelta(days=31)
        for seat in (a, b, c, d):
            self.ask(seat, JOIN)
        self.advance()
        self.assertEqual(self.ask(a)[:3], (b, 2, 0))

    def test_blocks_private_rooms_pause_disconnect_and_stale(self):
        a, b = self.a, self.b
        for change in (dict(zone=255), dict(zone=254), dict(flags=4)):
            self.pair()
            self.place(b, **change)
            self.assertEqual(self.ask(b, JOIN), EMPTY)
            self.assertEqual(self.ask(a), EMPTY)
            self.place(b)
        self.pair()
        self.now += 10.
        self.assertEqual(self.ask(a), EMPTY)
        self.pair()
        self.book.drop(b)
        self.assertEqual(self.ask(a), EMPTY)
        self.pair()
        with self.house.db:
            self.assertEqual(self.house.separate(self.club, a, BLOCK, b), 9)
        self.assertEqual(self.ask(b, STAMP), EMPTY)
        self.assertEqual(self.ask(a, JOIN), (0, 1, 0, 1, 0))
        self.assertEqual(self.ask(b, JOIN), (0, 1, 0, 1, 0))
        self.advance()
        self.assertEqual(self.ask(a)[1], 1)

    def test_load_preserves_pair_without_granting_consent_or_stale_stamps(self):
        a, b = self.a, self.b
        self.pair()
        self.now += 7.5
        self.assertEqual(self.ask(a, WAVE), (b, 2, 16, 0, 0))
        self.place(a, zone=6)
        self.place(b, zone=6)
        self.ask(a, WAVE)
        self.assertEqual(self.ask(b, WAVE), (a, 3, 19, 0, 0))
        self.place(a)
        self.place(b)
        self.now += 9.99
        self.assertEqual(self.ask(a, STAMP), (b, 3, 19, 0, 0))
        self.assertEqual(self.ask(b, STAMP), (a, 3, 23, 0, 0))
        self.assertEqual(self.ask(a, STAMP), (b, 4, 31, 0, 0))
        self.ask(self.c, JOIN)
        self.now += 1.5
        self.assertEqual(self.ask(self.d), EMPTY)
        self.assertEqual(self.ask(self.c), EMPTY)

    def test_full_house_uses_compatible_pairs(self):
        seats = list(self.club.rows) + [self.arrive(i) for i in range(5, 17)]
        for seat in seats:
            self.ask(seat, JOIN)
        self.assertEqual(self.ask(self.a)[3], 16)
        # Pairing in straight queue order would strand these two.
        with self.house.db:
            self.house.separate(self.club, seats[-1], BLOCK, seats[-2])
        self.advance()
        partners = {seat: self.ask(seat)[0] for seat in seats}
        self.assertEqual(set(partners.values()), set(seats))
        for seat, peer in partners.items():
            self.assertNotEqual(seat, peer)
            self.assertFalse(self.house.apart(seat, peer))
            self.assertEqual(partners[peer], seat)

    def test_street_destination_is_not_the_underground_platform(self):
        self.today += dt.timedelta(days=3)
        self.place(self.a, zone=1, y=-168.)
        self.assertEqual(self.ask(self.a, STAMP), EMPTY)
        self.place(self.a, zone=1, y=-2.8)
        self.assertEqual(self.ask(self.a, STAMP), (0, 5, 4, 0, 0))

    def test_write_failure_retries_and_unreadable_data_is_preserved(self):
        self.ask(self.a, STAMP)
        original = self.book.path.read_bytes()
        with patch("club_outings.os.replace", side_effect=OSError("read only")):
            self.assertEqual(self.ask(self.b, STAMP), EMPTY)
        self.assertEqual(self.book.path.read_bytes(), original)
        self.assertFalse(list(self.book.path.parent.glob(".outing-*")))
        self.assertEqual(self.ask(self.b, STAMP)[1], 5)
        with patch.object(club_outings, "LIMIT", 2):
            self.ask(self.c, STAMP)
        self.assertEqual(len(json.loads(self.book.path.read_bytes())["done"]), 2)
        self.book.path.write_bytes(b"damaged")
        self.book = club_outings.Outings(self.club)
        self.assertEqual(self.ask(self.a, STAMP), EMPTY)
        self.assertEqual(self.book.path.read_bytes(), b"damaged")
