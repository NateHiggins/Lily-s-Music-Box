import hashlib
import hmac
import tempfile
import sqlite3
import unittest
from unittest.mock import patch
from orison_club import Club, ROW, HEADER, ROOM
from club_house import (
    BELLS,
    RING,
    PUNCH,
    HARMONY,
    PITCH,
    PRESS,
    ALTERNATE,
    PRINT,
    BLOCK,
    RESTORE,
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

    def send(self, seat, op=0, index=0, target=0, rev=None, zone=0, x=0, y=0, flags=0):
        if rev is None:
            rev = self.h.stats(seat)[0]
        cmd = ACTION.pack(op, index, rev, target)
        xyz = (4.84, -73.8, -3.6) if zone == FLAT else (x, y, 0)
        row = ROW.pack(0, *xyz, 0, zone, flags, 0, 255, 0, 0, 0, 0)
        return HOME.unpack_from(self.club.exchange(seat, row, cmd), HEADER.size)

    def music(self, seat, op=0, i=0, target=0, zone=255, rev=None, flag=ROOM):
        xyz = (4.84, -73.8, -3.6) if zone == FLAT else (0, 0, 0)
        row = ROW.pack(flag, *xyz, 0, zone, 0, 0, 255, 0, 0, 0, 0)
        reply = self.club.exchange(
            seat,
            row,
            ACTION.pack(op, i, self.h.stats(seat)[0] if rev is None else rev, target),
        )
        h = HEADER.unpack_from(reply)
        return HOME.unpack_from(reply, HEADER.size)[5], h[5], h[8]

    def test_punch_roll_restart_packing_and_replay(self):
        a = self.a
        self.send(a, BUY, 5)
        self.assertEqual(self.music(a, PUNCH, 15, 63)[0], 2)
        self.send(a, PLACE, 5, zone=255)
        rev = self.h.stats(a)[0]
        for index, mask, zone in [(0, 2, 0), (16, 2, 255), (9, 64, 255)]:
            self.assertEqual(self.music(a, PUNCH, index, mask, zone)[0], 2)
        self.assertEqual(self.music(a, PUNCH, 15, 63, flag=0)[0], 2)
        self.assertEqual(self.music(a, PUNCH, 15, 63, rev=rev)[0], 1)
        self.assertEqual(self.music(a, PUNCH, 15, 0, rev=rev)[0], 2)
        self.assertEqual(self.music(a, zone=1)[2], bytes(32))
        self.send(a, PACK, 5, zone=255)
        self.assertEqual(self.music(a)[2], bytes(32))
        self.club.leave(a)
        self.club = Club(self.club.path)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        a = self.join(b"a" * 32)
        self.send(a, PLACE, 5, zone=255)
        self.assertEqual(self.music(a)[2], bytes(15) + b"?" + bytes(16))

    def test_music_visit_requires_two_opt_ins_and_ends_on_block(self):
        a, b = self.a, self.b
        for n in (a, b):
            self.send(n, BUY, 5)
            self.send(n, PLACE, 5, zone=255)
            self.music(n, PUNCH, 0, n)
        ticket = self.visit(a, b)
        self.music(a, zone=FLAT)
        self.assertEqual(self.music(b, zone=FLAT)[2][0], a)
        self.assertEqual(self.music(b, PUNCH, 0, 31, FLAT)[0], 7)
        self.assertEqual(
            self.music(b, HARMONY, 1, ticket + 1 if ticket < 2**32 - 1 else 1, FLAT)[0],
            2,
        )
        self.assertEqual(self.music(b, HARMONY, 1, ticket, FLAT)[2][16], 0)
        self.assertEqual(self.music(a, HARMONY, 1, ticket, FLAT)[2][16], b)
        self.assertEqual(self.music(self.join(b"c" * 32), zone=FLAT)[2], bytes(32))
        rev = self.h.stats(a)[0]
        self.assertEqual(self.music(a, HARMONY, 0, ticket, FLAT)[2][16], 0)
        self.assertEqual(self.music(a, HARMONY, 1, ticket, FLAT, rev)[0], 2)
        self.music(a, HARMONY, 1, ticket, FLAT)
        self.send(b, BLOCK, target=a, zone=FLAT)
        self.assertFalse(self.h.harmony)
        self.assertEqual(self.music(b, zone=FLAT)[2][0], b)
        self.assertEqual(self.music(a, zone=FLAT)[2][16], 0)

    def test_music_cancels_on_pack_or_disconnect(self):
        a, b = self.a, self.b
        for n in (a, b):
            self.send(n, BUY, 5)
            self.send(n, PLACE, 5, zone=255)
            self.music(n, PUNCH, 0, n)
        ticket = self.visit(a, b)
        self.music(a, zone=FLAT)
        self.music(b, zone=FLAT)
        self.music(a, HARMONY, 1, ticket, FLAT)
        self.assertEqual(self.music(b, HARMONY, 1, ticket, FLAT)[1], 7)
        self.assertEqual(self.send(a, PACK, 5, zone=FLAT)[5], 1)
        self.assertEqual(self.music(b, zone=FLAT)[2], bytes(32))
        self.assertEqual(self.music(b, HARMONY, 1, ticket, FLAT)[0], 17)
        self.send(a, PLACE, 5, zone=FLAT)
        self.assertEqual(self.music(b, zone=FLAT)[1], 4)
        self.music(a, HARMONY, 1, ticket, FLAT)
        self.assertEqual(self.music(b, HARMONY, 1, ticket, FLAT)[1], 7)
        self.club.leave(b)
        self.assertFalse(self.h.harmony)
        self.assertEqual(self.music(a, zone=FLAT)[2], bytes([a]) + bytes(31))
        returning = self.join(b"b" * 32)
        self.assertEqual(self.music(returning)[2], bytes([b]) + bytes(31))
        self.assertEqual(self.music(returning, HARMONY, 1, ticket, FLAT)[0], 2)

    def test_block_survives_reseat_restart_and_only_owner_can_undo(self):
        a, b = self.a, self.b
        self.send(a, BUY)
        self.send(a, GIVE, target=b)
        receipt = self.send(b, BLOCK, target=a)[-1]
        self.assertTrue(receipt)
        self.assertFalse(self.h.pending)
        self.club.leave(a)
        again = self.join(b"a" * 32)
        self.assertTrue(self.h.apart(b, again))
        self.club = Club(self.club.path)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        b = self.join(b"b" * 32)
        a = self.join(b"a" * 32)
        self.assertEqual(self.send(b)[-1], receipt)
        self.assertEqual(self.send(a, RESTORE, target=receipt)[5], 11)
        self.assertEqual(self.send(a, GIVE, target=b)[5], 4)
        self.assertEqual(self.send(b, INVITE, target=a)[5], 4)
        self.assertEqual(self.send(b, RESTORE, target=receipt)[5], 10)
        self.assertEqual(self.send(a, GIVE, target=b)[6], 1)

    def test_block_during_4b_visit(self):
        a, b = self.a, self.b
        invitation = self.send(a, INVITE, target=b)[-1]
        self.send(b, ACCEPT, target=invitation)
        self.send(a, zone=FLAT)
        self.send(b, zone=FLAT)
        self.assertTrue(self.h.visit(a))
        self.send(a, BLOCK, target=b, zone=FLAT)
        self.assertFalse(self.h.pending)
        self.assertFalse(self.h.arrived)

    def test_block_undo_targets_only_latest(self):
        a, b = self.a, self.b
        c = self.join(b"c" * 32)
        old = self.send(a, BLOCK, target=b)[-1]
        new = self.send(a, BLOCK, target=c)[-1]
        self.assertNotEqual(old, new)
        self.assertEqual(self.send(a, RESTORE, target=old)[5], 11)
        self.assertEqual(self.send(a, RESTORE, target=new)[-1], old)
        self.assertTrue(self.h.apart(a, b))
        self.assertFalse(self.h.apart(a, c))
        self.assertEqual(self.send(a, RESTORE, target=new)[5], 11)

    def test_block_does_not_mix_through_third_musician(self):
        a, b = self.a, self.b
        c = self.join(b"c" * 32)
        self.send(a, BLOCK, target=b)
        with patch("orison_club.time.monotonic") as now:
            for step in range(7):
                now.return_value = self.club.start + step * 0.4
                for n in (c, a, b):
                    row = ROW.pack(0, 0, 0, 0, 0, 0, 8, 1 << (n - 1), 255, 0, 0, 0, 0)
                    snapshot = self.club.exchange(n, row, NONE)
                    if step:
                        self.assertEqual(
                            HEADER.unpack_from(snapshot)[2], 3 if n == c else 2
                        )
        self.assertEqual(self.club.discs[0], (1, bytes([1, 0, 4]) + bytes(29)))
        self.assertEqual(self.h.stats(b)[1], 4)

    def test_block_ends_shared_rack_but_preserves_unrelated_players(self):
        from club_pool import CENTRE, CUE, EMPTY

        a, b = self.a, self.b
        c = self.join(b"c" * 32)

        def send(n, target=0, op=0, token=1):
            row = ROW.pack(0, *CENTRE, 0, 4, 0, 0, 255, 0, 0, 0, 0)
            cue = CUE.pack(token, target, 0, 0, 0, 0, 0)
            return self.club.exchange(n, row, ACTION.pack(op, 0, 0, target), cue)

        send(a, b)
        send(b, a)
        self.assertTrue(self.club.billiards.players)
        send(a, b, BLOCK)
        self.assertFalse(self.club.billiards.players)
        send(b, a, token=2)
        send(a, b, token=2)
        self.assertFalse(self.club.billiards.offers)
        send(c, b)
        send(b, c, token=3)
        self.assertEqual(self.club.billiards.players, (c, b))
        data = send(a)
        start = HEADER.size + HOME.size + DETAIL.size
        self.assertEqual(data[start : start + len(EMPTY)], EMPTY)
        self.assertEqual(self.club.billiards.players, (c, b))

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
        self.assertEqual(self.send(self.a, BUY, 4)[5], 1)
        # Disk latency during the purchase is unrelated to the one-second
        # consent window. Exercise both sides against explicit guest heartbeats.
        with patch("orison_club.time.monotonic", return_value=100.0) as now:
            self.send(self.b)
            now.return_value = 101.0
            stale = self.send(self.a, GIVE, 4, self.b)
            self.assertEqual((stale[5], stale[-1]), (4, 0))
            self.send(self.b)
            now.return_value = 101.999
            offer = self.send(self.a, GIVE, 4, self.b)
            self.assertEqual(offer[5], 1)
            ticket = offer[-1]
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

    def test_swap_withdrawal_survives_royalty_but_accept_needs_fresh_stock(self):
        a, b = self.a, self.b
        self.send(a, BUY, 1)
        self.send(b, BUY, 2)
        old = self.send(a, SWAP + 2, 1, b)[-1]
        ra, rb = self.h.stats(a)[0], self.h.stats(b)[0]
        self.h.royalty([a, b], 1)
        self.assertNotEqual(self.h.stats(a)[0], ra)
        self.assertEqual(self.send(b, ACCEPT, 1, old, rev=rb)[5], 2)
        self.assertEqual(self.send(a, CANCEL, 1, old, rev=ra)[5], 1)
        self.assertFalse(self.h.pending)
        new = self.send(a, SWAP + 2, 1, b)[-1]
        self.assertEqual(self.send(a, CANCEL, 1, old, rev=ra)[5], 2)
        self.assertEqual(self.h.pending[b].ticket, new)
        self.assertNotEqual(self.send(b, ACCEPT, 1, old)[5], 1)
        self.assertEqual([self.h.stats(s)[2] for s in (a, b)], [2, 4])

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

    def test_swap_failed_commit_preserves_both_inventories_and_offer(self):
        self.send(self.a, BUY, 0)
        self.send(self.b, BUY, 2)
        ticket = self.send(self.a, SWAP + 2, 0, self.b)[-1]
        before = [self.h.stats(s) for s in (self.a, self.b)]
        # The trigger permits both writes, then the deferred check fails at COMMIT.
        self.h.db.executescript("""
            PRAGMA foreign_keys=ON;
            CREATE TABLE approval (id INTEGER PRIMARY KEY);
            CREATE TABLE audit (id INTEGER REFERENCES approval(id) DEFERRABLE INITIALLY DEFERRED);
            CREATE TRIGGER reject_swap AFTER UPDATE OF owned ON resident
            BEGIN INSERT INTO audit VALUES(1); END;
        """)
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.b, ACCEPT, 0, ticket)
        self.assertEqual([self.h.stats(s) for s in (self.a, self.b)], before)
        self.assertFalse(self.h.db.execute("SELECT * FROM last_exchange").fetchall())
        for s in (self.a, self.b):
            self.assertEqual(self.h.pending[s].ticket, ticket)
        self.assertEqual(self.send(self.a, CANCEL, 0, ticket)[5], 1)
        self.assertFalse(self.h.pending)

    def private(self, seat):
        row = ROW.pack(0, 4.84, -73.8, -3.6, 0, FLAT, 8, 255, 0, 4, 2, 0, 0)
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

    def assignment(self):
        self.send(self.a, zone=1)
        self.send(self.b, zone=1)
        ticket = self.send(self.a, PITCH, target=self.b, zone=1)[9]
        self.assertTrue(ticket)
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket, zone=1)[5], 1)
        return ticket

    def file_both(self):
        ticket = self.assignment()
        self.assertEqual(self.send(self.a, ALTERNATE, target=ticket, zone=3)[7], 2)
        self.assertEqual(self.send(self.b, PRESS, target=ticket, zone=4)[7], 6)
        self.send(self.b, zone=1)
        return ticket

    def test_edition_pitch_requires_two_surface_poses_but_visits_do_not(self):
        a, b = self.a, self.b
        for y, other in [(-168., -168.), (-163.77, -163.77), (16.68, 16.68),
                         (-4.001, -4.), (4., 4.001), (4.001, 4.), (-4., -4.001)]:
            with self.subTest(y=y, other=other):
                self.send(b, zone=1, y=other)
                self.assertEqual(self.send(a, PITCH, target=b, zone=1, y=y)[5], 15)
                self.assertFalse(self.h.pending)
        for edge in (-4., 4.):
            self.send(b, zone=1, y=edge)
            ticket = self.send(a, PITCH, target=b, zone=1, y=edge)[9]
            self.assertTrue(ticket)
            self.assertEqual(self.send(b, ACCEPT, target=ticket, zone=1, y=edge)[5], 1)
            self.assertEqual(self.send(a, CANCEL, target=ticket, zone=1, y=edge)[5], 1)
        self.send(b, zone=1, y=-168.)
        ticket = self.send(a, INVITE, target=b, zone=1, y=-168.)[9]
        self.assertTrue(ticket)
        self.assertEqual(self.send(b, ACCEPT, target=ticket, zone=1, y=-168.)[5], 1)
        self.assertEqual(self.h.pending[a].kind, VISIT)

    def test_edition_recheck_both_reporters_at_acceptance(self):
        a, b = self.a, self.b
        for mover in (a, b):
            for change in (dict(y=-4.001), dict(y=-4., flags=4)):
                with self.subTest(mover=mover, change=change):
                    self.send(b, zone=1, y=-4.)
                    ticket = self.send(a, PITCH, target=b, zone=1, y=-4.)[9]
                    self.assertTrue(ticket)
                    if mover == a:
                        self.send(a, zone=1, **change)
                    pose = change if mover == b else dict(y=-4.)
                    result = self.send(b, ACCEPT, target=ticket, zone=1, **pose)
                    self.assertNotEqual(result[5], 1)
                    self.assertFalse(self.h.pending)
        self.send(b, zone=1)
        ticket = self.send(a, PITCH, target=b, zone=1)[9]
        self.club.last[a] -= 1.
        self.assertNotEqual(self.send(b, ACCEPT, target=ticket, zone=1)[5], 1)
        self.assertFalse(self.h.pending)

    def test_edition_royalty_fills_purse_before_accept(self):
        a, b = self.a, self.b
        with self.h.db:
            self.h.db.execute("UPDATE resident SET pennies=238 WHERE id=?", (self.h.people[a],))
        self.send(b, zone=1)
        ticket = self.send(a, PITCH, target=b, zone=1)[9]
        self.assertTrue(ticket)
        self.h.royalty([a], 1)
        self.assertEqual(self.send(b, ACCEPT, target=ticket, zone=1)[5], 14)
        self.assertFalse(self.h.pending)

    def test_edition_decline_survives_royalty_and_cannot_cancel_later_job(self):
        a, b = self.a, self.b
        self.send(b, zone=1)
        old = self.send(a, PITCH, target=b, zone=1)[9]
        self.assertTrue(old)
        rev = self.h.stats(b)[0]
        self.h.royalty([b], 1)
        self.assertNotEqual(self.h.stats(b)[0], rev)
        self.assertEqual(self.send(b, CANCEL, target=old, rev=rev, zone=1)[5], 1)
        self.assertFalse(self.h.pending)
        new = self.assignment()
        self.assertEqual(self.send(b, CANCEL, target=old, rev=rev, zone=1)[5], 2)
        self.assertEqual(self.h.pending[b].ticket, new)

    def test_edition_cancel_survives_royalty_before_print(self):
        a, b = self.a, self.b
        ticket = self.file_both()
        rev = self.h.stats(b)[0]
        self.h.royalty([b], 1)
        self.assertNotEqual(self.h.stats(b)[0], rev)
        self.assertEqual(self.send(b, CANCEL, 6, target=ticket, rev=rev, zone=1)[5], 1)
        self.assertFalse(self.h.pending)
        self.assertNotEqual(self.send(a, PRINT, target=ticket, zone=1)[5], 1)
        self.assertEqual([self.h.stats(n)[1] for n in (a, b)], [4, 6])  # royalty only
        self.assertFalse(self.h.paid)

    def test_edition_hold_copy_until_both_reporters_reach_surface(self):
        ticket = self.file_both()
        a, b = self.a, self.b
        job = self.h.pending[a]
        for y, other, flags, peer_flags in [
            (-168., -168., 0, 0), (-163.77, -163.77, 0, 0), (16.68, 16.68, 0, 0),
            (-4., -4.001, 0, 0), (4.001, 4., 0, 0), (0., 0., 4, 0), (0., 0., 0, 4)
        ]:
            with self.subTest(y=y, other=other, flags=flags, peer_flags=peer_flags):
                self.send(b, zone=1, y=other, flags=peer_flags)
                result = self.send(a, PRINT, target=ticket, zone=1, y=y, flags=flags)
                self.assertNotEqual(result[5], 1)
                self.assertEqual(self.h.pending, {a: job, b: job})
        self.send(b, zone=1)
        self.club.last[b] -= 1.
        self.assertEqual(self.send(a, PRINT, target=ticket, zone=1)[5], 4)
        self.assertFalse(self.h.paid)
        self.assertEqual(self.h.archives, {a: 0, b: 0})
        for table in ("back_issue", "edition"):
            self.assertEqual(self.h.db.execute(f"SELECT count(*) FROM {table}").fetchone(), (0,))
        for reporter in (a, b):
            self.assertEqual(self.h.stats(reporter)[1], 4)
        # The bar's exit deposits the critic on the lower approach.
        self.send(b, zone=1, y=-2.8)
        self.assertEqual(self.send(a, PRINT, target=ticket, zone=1, y=-2.8, x=4.)[5], 1)
        self.assertEqual(self.h.archives, {a: 2, b: 2})
        self.assertFalse(self.h.pending)
        self.assertEqual(self.send(b, PRINT, target=ticket, zone=1)[5], 2)
        for reporter in (a, b):
            self.assertEqual(self.h.stats(reporter)[1], 6)
            self.assertEqual(self.h.copies[self.h.people[reporter]], 6)

    def test_edition_commit_replay_and_reopen(self):
        t = self.file_both()
        self.assertEqual(self.send(self.a, PRESS, target=t, zone=1)[5], 15)
        self.assertEqual(self.send(self.a, PRINT, target=t, zone=1, x=5)[5], 4)
        self.assertEqual(self.send(self.a, PRINT, target=t, zone=1)[1], 6)
        self.assertEqual(self.send(self.b, PRINT, target=t, zone=1, rev=0)[5], 2)
        self.assertEqual(self.send(self.a, PRINT, target=t, zone=1)[5], 2)
        self.assertEqual(self.send(self.b, PITCH, target=self.a, zone=1)[5], 13)
        for n in [self.a, self.b]:
            self.assertEqual(self.h.stats(n)[:2], (2 if n == self.a else 1, 6))
        self.club = Club(self.club.path)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        a, b = self.join(b"a" * 32), self.join(b"b" * 32)
        for n in [a, b]:
            self.assertEqual(self.send(n, zone=1)[1], 6)
            self.assertEqual(self.h.copies[self.h.people[n]], 6)
        self.assertEqual(self.send(a, PITCH, target=b, zone=1)[5], 13)
        with patch("club_house.time.time", return_value=10**10):
            self.assertEqual(self.send(a, PITCH, target=b, zone=1)[5], 1)

    def test_edition_rollback_both(self):
        t = self.file_both()
        self.h.db.executescript(
            "CREATE TRIGGER fail_second BEFORE INSERT ON edition WHEN (SELECT count(*) FROM edition)=1 BEGIN SELECT RAISE(ABORT,'stop'); END;"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.a, PRINT, target=t, zone=1)
        for n in [self.a, self.b]:
            self.assertEqual(self.h.stats(n)[:2], (1 if n == self.a else 0, 4))
        self.assertFalse(self.h.paid)
        self.assertEqual(
            self.h.db.execute("SELECT count(*) FROM back_issue").fetchone()[0], 0
        )
        self.assertEqual(
            self.h.db.execute("SELECT count(*) FROM edition").fetchone()[0], 0
        )
        self.h.db.execute("DROP TRIGGER fail_second")
        self.assertEqual(self.send(self.a, PRINT, target=t, zone=1)[1], 6)

    def test_reporter_roles_consent_lost_connection(self):
        self.assertEqual(self.send(self.a, PITCH, target=self.b)[5], 15)
        t = self.assignment()
        self.assertEqual(self.send(self.b, PRESS, target=t, zone=3)[5], 15)
        self.assertEqual(self.send(self.a, PRESS, target=t + 1, zone=3)[5], 2)
        self.assertEqual(self.send(self.a, PRESS, target=t, zone=3)[5], 1)
        self.assertEqual(self.send(self.a, ALTERNATE, target=t, zone=3)[5], 16)
        self.assertEqual(self.send(self.b, PRINT, target=t, zone=1)[5], 15)
        self.club.leave(self.a)
        self.assertEqual(self.send(self.b, zone=1)[6], 0)
        self.assertEqual(self.h.stats(self.b)[1], 4)

    def test_edition_cancel_expire_block(self):
        t = self.file_both()
        self.assertEqual(self.send(self.b, CANCEL, 6, t, zone=1)[5], 1)
        self.assertFalse(self.h.pending)
        self.file_both()
        with patch(
            "orison_club.time.monotonic",
            return_value=self.h.pending[self.a].expires + 1,
        ):
            self.send(self.a, zone=1)
        self.assertFalse(self.h.pending)
        t = self.file_both()
        self.send(self.b, BLOCK, target=self.a, zone=1)
        self.assertFalse(self.h.pending)
        self.assertEqual(self.send(self.a, PRINT, target=t, zone=1)[1], 4)

    def test_all_four_issues_and_receipts(self):
        now = 1900000000
        for lead, review, expected in [
            (PRESS, PRESS, 5),
            (PRESS, ALTERNATE, 9),
            (ALTERNATE, PRESS, 6),
            (ALTERNATE, ALTERNATE, 10),
        ]:
            with patch("club_house.time.time", return_value=now):
                ticket = self.assignment()
                self.send(self.b, review, target=ticket, zone=4)
                self.send(self.a, lead, target=ticket, zone=3)
                self.send(self.a, zone=1)
                self.assertEqual(self.send(self.b, PRINT, target=ticket, zone=1)[5], 1)
                self.assertEqual(self.h.paid, {self.a})
                self.send(self.a, zone=1)
                self.assertFalse(self.h.paid)
                for n in (self.a, self.b):
                    self.assertEqual(self.h.copies[self.h.people[n]], expected)
                    self.assertEqual(
                        self.h.archives[n], {5: 1, 9: 5, 6: 7, 10: 15}[expected]
                    )
            now += 301
        self.assertEqual(self.h.stats(self.a)[1], 12)
        self.assertEqual(self.h.stats(self.b)[1], 12)
        self.club = Club(self.club.path)
        self.h = self.club.house
        self.addCleanup(self.h.db.close)
        for key in (b"a" * 32, b"b" * 32):
            n = self.join(key)
            self.assertEqual(self.h.archives[n], 15)
            self.assertEqual(self.h.copies[self.h.people[n]], 10)
            self.assertEqual(self.h.stats(n)[1], 12)
        newcomer = self.join(b"c" * 32)
        self.assertEqual(self.h.archives[newcomer], 0)

    def test_decline_and_reserve_space_for_royalties(self):
        a, b = self.a, self.b
        self.send(b, zone=1)
        t = self.send(a, PITCH, target=b, zone=1)[9]
        self.assertTrue(t)
        self.assertEqual(self.send(b, CANCEL, target=t, zone=1)[5], 1)
        self.assertEqual(self.send(a, PRESS, target=t, zone=3)[5], 2)
        self.assertFalse(self.h.pending)
        self.h.db.execute(
            "UPDATE resident SET pennies=240 WHERE id=?", (self.h.people[b],)
        )
        self.assertEqual(self.send(a, PITCH, target=b, zone=1)[5], 14)

    def test_upgrade_latest_issue_and_repeat_without_duplicates(self):
        # Model a club from before the archive table existed.
        with self.h.db:
            self.h.db.execute("DROP TABLE back_issue")
            self.h.db.execute(
                "INSERT INTO edition VALUES(?,6,0)", (self.h.people[self.a],)
            )
        for _ in range(2):
            self.club = Club(self.club.path)
            self.h = self.club.house
            self.addCleanup(self.h.db.close)
            self.a, self.b = self.join(b"a" * 32), self.join(b"b" * 32)
            self.assertEqual(self.h.archives, {self.a: 2, self.b: 0})
        t = self.file_both()
        self.send(self.a, PRINT, target=t, zone=1)
        self.assertEqual(self.h.archives, {self.a: 2, self.b: 2})
        self.assertEqual(
            self.h.db.execute("SELECT count(*) FROM back_issue").fetchone()[0], 2
        )
        self.club.leave(self.a)
        self.assertNotIn(self.a, self.h.archives)

    def bells(self):
        offer = self.send(self.a, BELLS, target=self.b)
        self.assertEqual(offer[5], 1)
        ticket = offer[-1]
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket)[5], 1)
        self.assertEqual(self.h.pending[self.a].kind, RING)
        return ticket

    def play_part(self, seat, wrong=0, flags=0):
        job = self.h.pending[seat]
        mask = self.h.part(job, seat)
        row = ROW.pack(0, 0, 0, 0, 0, 0, flags, mask ^ wrong, 255, 0, 0, 0, 0)
        return self.club.exchange(seat, row, NONE)

    def loop(self, clock):
        for step in range(10):
            self.play_part(self.a)
            if self.b not in self.h.pending:
                break
            self.play_part(self.b)
            clock.return_value += 0.25

    def test_roof_bells_persist_cooldown_and_replay(self):
        with patch("orison_club.time.monotonic", return_value=self.club.start) as clock:
            ticket = self.bells()
            first = self.h.pending[self.a]
            self.assertEqual(
                self.h.part(first, self.a) ^ self.h.part(first, self.b), 255
            )
            self.loop(clock)
            second = self.h.pending[self.a]
            self.assertEqual(second.item, 1)
            self.assertNotEqual(self.h.part(first, self.a), self.h.part(second, self.a))
            self.assertEqual(self.h.stats(self.a)[1], 4)
            self.loop(clock)
            self.assertFalse(self.h.pending)
            self.assertEqual(self.send(self.b, ACCEPT, target=ticket, rev=0)[5], 2)
            for seat in [self.a, self.b]:
                self.assertEqual(
                    self.h.stats(seat)[:2], (2 if seat == self.a else 1, 6)
                )
            self.assertEqual(self.send(self.a, BELLS, target=self.b)[5], 18)
        self.club.leave(self.a)
        self.a = self.join(b"a" * 32)
        self.assertEqual(self.h.stats(self.a)[1], 6)
        self.send(self.a)
        self.send(self.b)
        self.assertEqual(self.send(self.a, BELLS, target=self.b)[5], 18)

    def test_bells_reset_and_disconnect(self):
        with patch("orison_club.time.monotonic", return_value=self.club.start) as clock:
            self.bells()
            self.play_part(self.a)
            self.play_part(self.b)
            self.assertIn(self.a, self.h.ringing)
            self.play_part(self.b, wrong=1)
            self.assertFalse(self.h.ringing)
            self.play_part(self.b, flags=16)
            self.assertFalse(self.h.ringing)
            self.play_part(self.b)
            clock.return_value += 3
            self.play_part(self.a)
            self.assertFalse(self.h.pending)
            self.send(self.b)
            self.bells()
            self.loop(clock)
            self.club.leave(self.b)
            self.assertFalse(self.h.pending)
            self.assertFalse(self.h.ringing)
            self.assertEqual(self.h.stats(self.a)[1], 4)

    def test_bell_consent_cancel_distance_pause(self):
        for n in (self.a, self.b):
            self.send(n, zone=1)
        self.assertEqual(self.send(self.a, BELLS, target=self.b, zone=1)[5], 19)
        self.send(self.b)
        offer = self.send(self.a, BELLS, target=self.b)
        self.assertNotEqual(self.send(self.a, ACCEPT, target=offer[-1])[5], 1)
        self.send(self.b, CANCEL, target=offer[-1])
        self.assertFalse(self.h.pending)
        self.bells()
        self.send(self.a, x=4.2)
        self.assertFalse(self.h.pending)
        self.bells()
        self.play_part(self.a, flags=4)
        self.assertFalse(self.h.pending)

    def test_bell_wages_rollback(self):
        with patch("orison_club.time.monotonic", return_value=self.club.start) as clock:
            self.bells()
            self.loop(clock)
            self.h.db.execute("""CREATE TRIGGER refuse_second BEFORE INSERT ON bell_shift
                WHEN (SELECT count(*) FROM bell_shift)>0
                BEGIN SELECT RAISE(ABORT,'test'); END""")
            with self.assertRaises(sqlite3.IntegrityError):
                self.loop(clock)
            self.assertEqual(self.h.stats(self.a)[1], 4)
            self.assertEqual(self.h.stats(self.b)[1], 4)
            self.assertFalse(self.h.wages)
            self.assertEqual(
                self.h.db.execute("SELECT count(*) FROM bell_shift").fetchone()[0], 0
            )

    def test_eight_concurrent_bell_pairs_one_drops_out(self):
        with patch("orison_club.time.monotonic", return_value=self.club.start) as clock:
            seats = [self.a, self.b] + [self.join(bytes([i]) * 32) for i in range(14)]
            for seat in seats:
                self.send(seat)
            for a, b in zip(seats[::2], seats[1::2]):
                ticket = self.send(a, BELLS, target=b)[-1]
                self.assertEqual(self.send(b, ACCEPT, target=ticket)[5], 1)
            for tick in range(22):
                if tick == 12:
                    self.club.leave(seats[-1])
                for seat in seats:
                    if seat in self.h.pending:
                        self.play_part(seat)
                clock.return_value += 0.25
            self.assertEqual([self.h.stats(n)[1] for n in seats[:-1]], [6] * 14 + [4])
            self.assertFalse(self.h.pending)
            self.assertFalse(self.h.ringing)
            self.assertEqual(
                self.h.db.execute("SELECT sum(shifts) FROM bell_shift").fetchone()[0],
                14,
            )
