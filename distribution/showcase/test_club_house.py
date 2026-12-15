import hashlib
import hmac
import tempfile
import unittest
from unittest.mock import patch
from orison_club import Club, ROW, HEADER
from club_house import (
    SWAP,
    INVITE,
    VISIT,
    FLAT,
    DETAIL,
    NONE,
    HOME,
    ACTION,
    BUY,
    GIVE,
    PLACE,
    PACK,
    CANCEL,
    ACCEPT,
)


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

    def test_swap_requires_exact_consent_and_no_replay(self):
        self.send(self.a, BUY, 1)
        self.send(self.b, BUY, 3)
        serial = self.send(self.a, SWAP + 3, 1, self.b)[-1]
        self.assertTrue(serial)
        self.assertNotEqual(self.send(self.b, ACCEPT, 3, serial)[5], 1)
        self.assertEqual(self.send(self.a)[2], 2)
        self.assertEqual(self.send(self.b, ACCEPT, 1, serial)[2], 2)
        self.assertEqual(self.send(self.a)[2], 8)
        self.assertNotEqual(self.send(self.b, ACCEPT, 1, serial)[5], 1)
        self.assertEqual([self.h.stats(i)[1] for i in (self.a, self.b)], [2, 2])

    def test_swap_withdraw_or_disconnect(self):
        self.send(self.a, BUY, 1)
        self.send(self.b, BUY, 2)
        self.send(self.b, PLACE, 2, zone=255)
        self.send(self.b)
        self.assertEqual(self.send(self.a, SWAP + 2, 1, self.b)[5], 8)
        self.send(self.b, PACK, 2, zone=255)
        self.send(self.b)
        serial = self.send(self.a, SWAP + 2, 1, self.b)[-1]
        self.send(self.b, CANCEL, 1, serial)
        self.send(self.a, SWAP + 2, 1, self.b)
        self.club.leave(self.a)
        self.assertEqual(self.send(self.b)[2], 4)
        self.assertFalse(self.h.pending)

    def test_swap_interrupted_on_second_write(self):
        import sqlite3

        self.send(self.a, BUY, 0)
        self.send(self.b, BUY, 2)
        serial = self.send(self.a, SWAP + 2, 0, self.b)[-1]
        self.h.db.execute(
            "CREATE TRIGGER interrupt BEFORE UPDATE OF owned ON resident WHEN old.owned=4 BEGIN SELECT RAISE(ABORT, 'interrupted'); END"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.b, ACCEPT, 0, serial)
        self.assertEqual([self.h.stats(i)[2] for i in (self.a, self.b)], [1, 4])

    def private(self, seat):
        row = ROW.pack(0, 0, 0, 0, 0, FLAT, 8, 255, 0, 4, 2, 0, 0)
        reply = self.club.exchange(seat, row, NONE)
        count = HEADER.unpack_from(reply)[2]
        return count, DETAIL.unpack_from(reply, HEADER.size + HOME.size)

    def visit(self, a, b):
        self.send(a)
        self.send(b)
        serial = self.send(a, INVITE, 0, b)[-1]
        self.assertTrue(serial)
        self.assertFalse(self.h.visit(b))
        self.send(b, ACCEPT, 0, serial)
        self.assertTrue(self.h.visit(b))
        return serial

    def test_private_flat_isolation_and_revocation(self):
        self.send(self.a, BUY, 3)
        self.send(self.a, PLACE, 3, zone=255)
        self.send(self.b, BUY, 4)
        third = self.join(b"c" * 32)
        self.visit(self.a, self.b)
        self.assertEqual(self.private(self.b), (1, (VISIT, 0, 0, 0)))
        self.assertEqual(self.private(self.a), (2, (VISIT, 1, 8, 0)))
        self.assertEqual(self.private(self.b), (2, (VISIT, 1, 8, 0)))
        self.assertEqual(self.private(third), (0, (0, 0, 0, 0)))
        self.assertEqual(self.send(self.b, PLACE, 4, zone=FLAT)[5], 7)
        self.assertEqual(self.send(self.a, PACK, 3, zone=FLAT)[5], 1)
        self.assertEqual(self.private(self.b), (2, (VISIT, 1, 0, 0)))
        self.assertFalse(self.club.offers)
        self.send(self.a, zone=255)
        self.assertEqual(self.private(self.b), (0, (0, 0, 0, 0)))
        self.assertFalse(self.h.arrived)

    def test_simultaneous_rooms_and_lost_host(self):
        c, d = self.join(b"c" * 32), self.join(b"d" * 32)
        self.visit(self.a, self.b)
        self.visit(c, d)
        for i in (self.a, self.b, c, d):
            self.private(i)
        for i in (self.a, self.b, c, d):
            self.assertEqual(self.private(i)[0], 2)
        self.club.leave(self.a)
        self.assertEqual(self.private(self.b)[0], 0)
        self.assertEqual(self.private(d)[0], 2)
