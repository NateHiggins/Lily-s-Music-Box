import hashlib
import hmac
import tempfile
import unittest
from unittest.mock import patch
from orison_club import Club, ROW, HEADER
from club_house import HOME, ACTION, BUY, GIVE, PLACE, PACK, CANCEL, ACCEPT


class TestHouse(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.club = Club(tmp.name)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        self.a = self.join(b"a" * 32)
        self.b = self.join(b"b" * 32)
        self.send(self.a)
        self.send(self.b)

    def join(self, key):
        ident = hashlib.sha256(key).digest()
        challenge = b"unique-test"
        seat = self.club.join()
        answer = hmac.digest(key, challenge, "sha256") if self.h.key(ident) else key
        self.h.register(seat, ident, answer, challenge)
        return seat

    def send(self, seat, op=0, index=0, target=0, rev=None, zone=0, x=0):
        if rev is None:
            rev = self.h.stats(seat)[0]
        cmd = ACTION.pack(op, index, rev, target)
        row = ROW.pack(0, x, 0, 0, 0, zone, 0, 0, 255, 0, 0, 0, 0)
        return HOME.unpack_from(self.club.exchange(seat, row, cmd), HEADER.size)

    def test_owned_and_packed_only(self):
        self.assertEqual(self.send(self.a, PLACE, zone=255)[3], 0)
        self.assertEqual(self.send(self.a, BUY)[1:4], (2, 1, 0))
        self.assertEqual(self.send(self.a, BUY, 1, rev=0)[1:4], (2, 1, 0))
        self.assertEqual(self.send(self.a, PLACE)[3], 0)
        self.assertEqual(self.send(self.a, PLACE, zone=255)[3], 1)
        self.assertFalse(self.send(self.a, GIVE, target=self.b)[6])
        self.assertEqual(self.send(self.a, PACK, zone=255)[3], 0)
        self.assertEqual(self.send(self.a, BUY, 2)[1], 0)
        self.assertEqual(self.send(self.a, BUY, 4)[5], 6)

    def test_accept_once_and_rejoin(self):
        self.send(self.a, BUY)
        serial = self.send(self.a, GIVE, target=self.b)[-1]
        self.assertTrue(serial)
        self.assertEqual(self.send(self.b, ACCEPT, target=serial - 1)[2], 0)
        self.assertEqual(self.send(self.b, ACCEPT, target=serial)[2], 1)
        self.assertEqual(self.send(self.b, ACCEPT, target=serial, rev=0)[5], 2)
        self.assertEqual(self.send(self.a)[2], 0)
        self.club.leave(self.b)
        self.assertEqual(self.send(self.join(b"b" * 32))[2], 1)

    def test_offer_cancel_and_disconnect(self):
        self.send(self.a, BUY)
        for actor in (self.a, self.b):
            serial = self.send(self.a, GIVE, target=self.b)[-1]
            self.send(actor, CANCEL, target=serial)
            self.assertEqual(self.send(self.b, ACCEPT, target=serial)[2], 0)
        self.send(self.a, GIVE, target=self.b)
        self.club.leave(self.b)
        self.assertFalse(self.h.pending)
        self.assertEqual(self.send(self.a)[2], 1)

    def test_distance_staleness_and_timeout(self):
        with patch("orison_club.time.monotonic", return_value=100) as now:
            self.send(self.b)
            self.send(self.a, BUY)
            self.assertFalse(self.send(self.a, GIVE, target=self.b, x=5)[6])
            serial = self.send(self.a, GIVE, target=self.b)[-1]
            self.assertEqual(self.send(self.b, ACCEPT, target=serial, zone=2)[2], 0)
            self.send(self.b)
            serial = self.send(self.a, GIVE, target=self.b)[-1]
            now.return_value = 121
            self.assertFalse(self.send(self.b, ACCEPT, target=serial)[2])
            self.assertEqual(self.send(self.a)[2], 1)

    def test_roll_back_interrupted_transfer(self):
        self.send(self.a, BUY)
        serial = self.send(self.a, GIVE, target=self.b)[-1]
        import sqlite3

        self.h.db.execute(
            "CREATE TRIGGER fail BEFORE UPDATE OF owned ON resident WHEN new.owned>old.owned BEGIN SELECT RAISE(ABORT, 'simulated'); END"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.b, ACCEPT, target=serial)
        self.assertEqual([self.h.stats(i)[2] for i in (self.a, self.b)], [1, 0])

    def test_royalty_once_and_unique_profile(self):
        self.h.royalty([self.a], 1)
        self.h.royalty([self.a], 1)
        self.assertEqual(self.h.stats(self.a)[1], 6)
        with self.assertRaises(ValueError):
            self.join(b"a" * 32)
        self.club.leave(self.a)
        with self.assertRaises(ValueError):
            self.h.register(
                self.club.join(),
                hashlib.sha256(b"a" * 32).digest(),
                b"a" * 32,
                b"wrong",
            )

    def test_restart_keeps_item_with_sender(self):
        self.send(self.a, BUY, 4)
        ticket = self.send(self.a, GIVE, 4, self.b)[-1]
        self.assertTrue(ticket)
        self.club = Club(self.club.path)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        guest = self.join(b"b" * 32)
        owner = self.join(b"a" * 32)
        self.assertEqual(self.send(guest, ACCEPT, 4, ticket)[2], 0)
        self.assertEqual(self.send(owner)[1:4], (2, 16, 0))

    def test_cannot_gift_duplicate_or_replay_after_cancel(self):
        self.send(self.a, BUY)
        self.send(self.b, BUY)
        self.assertEqual(self.send(self.a, GIVE, target=self.b)[5], 5)
        self.send(self.a, BUY, 1)
        first = self.send(self.a, GIVE, 1, self.b)[-1]
        self.send(self.b, CANCEL, 1, first)
        second = self.send(self.a, GIVE, 1, self.b)[-1]
        self.assertTrue(second)
        self.assertEqual(self.send(self.b, ACCEPT, 1, first)[2], 1)
        self.assertEqual(self.send(self.b, ACCEPT, 1, second)[2], 3)

    def test_six_venue_collection(self):
        for venue in range(6):
            self.h.royalty([self.a], venue)
            self.send(self.a, BUY, venue)
            self.send(self.a, PLACE, venue, zone=255)
        self.assertEqual(self.send(self.a)[1:5], (4, 63, 63, 63))
