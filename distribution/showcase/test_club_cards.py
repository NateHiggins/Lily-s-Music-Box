"""Server-owned midway cards through the production household command path."""

import hashlib
import hmac
from pathlib import Path
import sqlite3
import tempfile
import unittest

import club_house as h
from orison_club import CARD_QUERY, HEADER, ROOM, Club, ROW, normalize
import test_club_midway as midway
import test_club_wyrm as glass


class CardTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name)
        self.clock = 120.
        self.start()

    def start(self):
        self.club = Club(self.path)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a = self.join(b"a" * 32)
        self.b = self.join(b"b" * 32)

    def join(self, secret):
        seat = self.club.join()
        identity = hashlib.sha256(secret).digest()
        challenge = b"returning"
        proof = hmac.digest(secret, challenge, "sha256") if self.house.key(identity) else secret
        self.house.register(seat, identity, proof, challenge)
        pose = ROW.pack(0, 0, 0, 0, 0, h.STREET, 0, 0, 255, 0, 0, 0, 0)
        self.club.exchange(seat, pose, CARD_QUERY)
        self.assertIn(seat, self.club.card_seats)
        self.send(seat)
        return seat

    def send(self, seat, op=0, item=0, target=0, *, rev=None, zone=h.STREET,
             pos=(0., 0., 0.), paused=False, room=False):
        row = ROW.pack(0, *pos, 0., zone, 4 if paused else 0, 0, 255, 0, 0, 0, 0)
        self.club.rows[seat] = normalize(row, seat)
        self.club.last[seat] = self.clock
        if rev is None:
            rev = self.house.stats(seat)[0]
        raw = self.house.command(self.club, seat, h.ACTION.pack(op, item, rev, target),
                                 self.clock, in_room=room)
        self.detail = h.DETAIL.unpack_from(raw, h.HOME.size)
        return h.HOME.unpack_from(raw)

    def show(self, seat, index, **kw):
        return self.send(seat, h.CARD_SHOW, index, zone=255, room=True, **kw)[5]

    def earn(self, seat, *ids):
        with self.house.db:
            for index in ids:
                self.house.add_honor(iter([seat]), 1 << index)

    def offer(self, item=0, kind=h.CARD_GIVE):
        result = self.send(self.a, kind, item, self.b)
        self.assertEqual(result[5:9], (1, 1, item, self.b))
        ticket = result[9]
        self.assertGreater(ticket, 0)
        self.assertEqual(self.detail[0], kind)
        self.assertEqual(self.send(self.b)[5:], (0, 2, item, self.a, ticket))
        self.assertEqual(self.detail[0], kind)
        return ticket

    def balances(self):
        return self.house.cards(self.a), self.house.cards(self.b)

    def test_trade_slip_is_personal_and_survives_restart(self):
        def slip(seat):
            return self.send(seat, 0, 0x59, rev=0)[5]

        self.earn(self.a, 0, 4)
        self.assertEqual(slip(self.a), 100)
        ticket = self.offer(4)
        self.assertEqual(self.send(self.b, h.ACCEPT, 4, ticket)[5], 1)
        self.assertEqual((slip(self.a), slip(self.b)), (179, 154))
        self.house.db.close()
        self.start()
        before = self.balances()
        self.assertEqual((slip(self.a), slip(self.b)), (179, 154))
        ticket = self.offer(0)
        self.assertEqual(self.send(self.b, h.CANCEL, target=ticket)[5], 1)
        self.assertEqual((slip(self.a), slip(self.b)), (179, 154))
        self.assertEqual(self.balances(), before)
        third = self.join(b"c" * 32)
        self.assertEqual(slip(third), 100)
        self.assertEqual(self.send(third, 0, 0x59, target=self.a, rev=0)[5], 0)
        ticket = self.offer(0)
        self.assertEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 1)
        self.assertEqual((slip(self.a), slip(self.b)), (155, 150))
        self.assertEqual(self.house.db.execute("SELECT COUNT(*) FROM last_exchange").fetchone(), (2,))
        self.club.open_house = True
        self.assertEqual(slip(self.a), 0)

    def test_decline_after_royalty_keeps_card_with_sender(self):
        self.earn(self.a, 0, 0)
        before = self.balances()
        ticket = self.offer()
        rev = self.house.stats(self.b)[0]
        self.house.royalty([self.b], 1)
        self.assertNotEqual(self.house.stats(self.b)[0], rev)
        self.assertEqual(self.send(self.b, h.CANCEL, target=ticket, rev=rev)[5], 1)
        self.assertFalse(self.house.pending)
        self.assertNotEqual(self.send(self.b, h.ACCEPT, target=ticket)[5], 1)
        self.assertEqual(self.balances(), before)

    def test_cabinet_awards_are_independent_of_wallet_and_capped(self):
        self.assertEqual(self.balances(), (bytes(6), bytes(6)))
        self.assertEqual(self.house.cards(1000), bytes(6))
        self.earn(self.a, 1, 0, 4, 3, 2, 1, *([4] * 100))
        with self.house.db:
            self.house.add_honor(iter([self.a, self.a, self.b]), 1)
        self.assertEqual(self.balances(), (bytes([2, 2, 1, 1, 99, 0]), bytes([1, 0, 0, 0, 0, 0])))
        self.assertEqual(self.house.honors(self.a), 31)
        self.assertEqual(self.house.honors(self.b), 1)
        for n in (self.a, self.b):
            self.assertEqual(self.house.stats(n), (0, 4, 0, 0, 0))

    def test_one_time_backfill_even_if_last_copy_is_given_away(self):
        owner = self.house.people[self.a]
        with self.house.db:
            self.house.db.execute("DROP TABLE midway_card")
            self.house.db.execute("INSERT INTO midway_honor VALUES(?,21)", (owner,))
            self.house.db.execute("UPDATE resident SET pennies=100,rev=17,placed=2,owned=3,"
                                  "stamps=43 WHERE id=?", (owner,))
        self.house.db.close()
        self.start()
        self.assertEqual(self.house.cards(self.a), bytes([1, 0, 1, 0, 1, 0]))
        self.assertEqual(self.house.stats(self.a), (17, 100, 3, 2, 43))
        for i in (0, 2, 4):
            ticket = self.offer(i)
            self.assertEqual(self.send(self.b, h.ACCEPT, i, ticket)[5], 1)
        self.assertEqual(self.show(self.b, 2), 1)
        self.house.db.close()
        self.start()
        self.assertEqual(self.balances(), (bytes(6), bytes([1, 0, 1, 0, 1, 3])))
        self.assertEqual(self.house.stats(self.a), (23, 100, 3, 2, 43))
        self.assertEqual((self.house.honors(self.a), self.house.honors(self.b)), (21, 0))
        self.earn(self.a, 2)
        self.assertEqual(self.house.cards(self.a), bytes([0, 0, 1, 0, 0, 0]))

    def test_swap_consent_ticket_revision_and_reconnect(self):
        self.earn(self.a, 3)
        self.earn(self.b, 1)
        before = self.balances()
        ticket = self.offer(3, h.CARD_SWAP + 1)
        for seat, item, proof in ((self.a, 3, ticket), (self.b, 2, ticket),
                                  (self.b, 3, ticket - 1)):
            self.assertNotEqual(self.send(seat, h.ACCEPT, item, proof)[5], 1)
        self.assertEqual(self.send(self.b, h.ACCEPT, 3, ticket, rev=30)[5], 2)
        self.assertEqual(self.balances(), before)
        self.assertEqual(self.send(self.b, h.ACCEPT, 3, ticket)[5], 1)
        self.assertFalse(self.house.pending)
        self.assertEqual(self.house.stats(self.a), (2, 4, 0, 0, 0))
        self.assertEqual(self.house.stats(self.b), (1, 4, 0, 0, 0))
        self.assertEqual(self.send(self.b, h.ACCEPT, 3, ticket, rev=0)[5], 2)
        self.assertEqual(self.send(self.b, h.ACCEPT, 3, ticket)[5], 2)
        self.assertEqual(self.send(self.a, h.CARD_SWAP + 1, 3, self.b, rev=0)[5], 2)
        self.club.leave(self.b)
        self.b = self.join(b"b" * 32)
        self.assertEqual(self.balances(), (bytes([0, 1, 0, 0, 0, 0]), bytes([0, 0, 0, 1, 0, 0])))
        self.assertEqual((self.house.honors(self.a), self.house.honors(self.b)), (8, 2))
        self.assertEqual(self.send(self.a, 0, 0x59, rev=0)[5], 175)
        self.assertEqual(self.send(self.b, 0, 0x59, rev=0)[5], 165)

    def test_cancel_block_pause_distance_and_expiry(self):
        self.earn(self.a, 0)
        before = self.balances()
        for seat in (self.a, self.b):
            ticket = self.offer()
            self.assertNotEqual(self.send(seat, h.CANCEL, target=ticket-1)[5], 1)
            self.assertEqual(self.send(seat, h.CANCEL, target=ticket)[5], 1)
            self.assertFalse(self.house.pending)
        for movement in (dict(pos=(4.01, 0., 0.)), dict(paused=True), dict(zone=h.BAR)):
            ticket = self.offer()
            self.assertNotEqual(self.send(self.b, h.ACCEPT, 0, ticket, **movement)[5], 1)
            self.assertFalse(self.house.pending)
            self.send(self.b)
        for elapsed in (1., 20.):
            ticket = self.offer()
            self.clock += elapsed
            if elapsed == 20.:
                self.club.last[self.a] = self.clock  # Test expiry independently of distance.
            self.assertNotEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 1)
            self.assertFalse(self.house.pending)
        self.offer()
        self.club.leave(self.b)
        self.assertFalse(self.house.pending)
        self.b = self.join(b"b" * 32)
        ticket = self.offer()
        self.assertEqual(self.send(self.b, h.BLOCK, target=self.a)[5], 9)
        self.assertFalse(self.house.pending)
        self.assertNotEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 1)
        self.assertEqual(self.send(self.a, h.CARD_GIVE, 0, self.b)[5], 4)
        self.assertEqual(self.balances(), before)

    def test_both_opt_in_private_only_even_at_settlement(self):
        self.earn(self.a, 0)
        self.earn(self.b, 1)
        before = self.balances()
        for removed in (self.a, self.b):
            self.club.card_seats.remove(removed)
            self.assertEqual(self.send(self.a, h.CARD_GIVE, 0, self.b)[5], 4)
            self.club.card_seats.add(removed)
            ticket = self.offer()
            self.club.card_seats.remove(removed)
            self.assertNotEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 1)
            self.assertFalse(self.house.pending)
            self.club.card_seats.add(removed)
        self.club.open_house = True
        for kind in (h.CARD_GIVE, h.CARD_SWAP + 1):
            self.assertEqual(self.send(self.a, kind, 0, self.b)[5], 4)
        self.assertEqual(self.balances(), before)
        self.assertEqual(self.show(self.a, 0), 1)
        self.assertEqual(self.house.cards(self.a)[5], 1)

    def test_only_your_display_and_last_copy_is_reserved(self):
        self.earn(self.a, 0, 1)
        self.earn(self.b, 2)
        self.assertEqual(self.send(self.a, h.CARD_SHOW, 0, room=True)[5], 2)
        self.assertEqual(self.send(self.a, h.CARD_SHOW, 0, zone=255)[5], 2)
        self.assertEqual(self.show(self.a, 3), 2)
        self.assertEqual(self.show(self.a, 0, target=self.b), 2)
        self.assertEqual(self.send(self.a, h.CARD_SHOW, 0, zone=h.FLAT, room=True,
                                   pos=(2., -74., -4.), paused=True)[5], 2)
        self.assertEqual(self.show(self.a, 0), 1)
        self.assertEqual(self.show(self.a, 1, rev=0), 2)
        self.assertEqual(self.show(self.a, 1), 1)
        self.assertEqual(self.show(self.b, 2), 1)
        self.send(self.b)
        self.assertEqual(self.send(self.a, h.CARD_GIVE, 1, self.b)[5], 2)
        self.assertEqual(self.send(self.a, h.CARD_SWAP + 2, 0, self.b)[5], 8)
        self.earn(self.a, 1)
        self.earn(self.b, 2)
        ticket = self.offer(1, h.CARD_SWAP + 2)
        self.assertEqual(self.send(self.b, h.ACCEPT, 1, ticket)[5], 1)
        self.assertEqual(self.balances(), (bytes([1, 1, 1, 0, 0, 2]), bytes([0, 1, 1, 0, 0, 3])))
        self.assertEqual(self.show(self.a, 5), 1)
        self.assertEqual(self.house.cards(self.a)[5], 0)
        invitation = self.send(self.a, h.INVITE, target=self.b)[9]
        self.assertEqual(self.send(self.b, h.ACCEPT, target=invitation)[5], 1)
        self.assertEqual(self.show(self.b, 1), 7)
        self.assertEqual(self.send(self.a, h.CARD_SHOW, 0, zone=h.FLAT, room=True,
                                   pos=(2., -74., -4.))[5], 1)

        # Only a display crosses the threshold, and only during a live visit.
        self.assertEqual(self.club.card_book(self.b, self.clock)[6], 0)
        self.send(self.b, zone=h.FLAT, room=True, pos=(3., -74., -4.))
        self.assertEqual(self.club.card_book(self.b, self.clock),
                         self.house.cards(self.b) + bytes([1]))
        self.assertEqual(self.club.card_book(self.a, self.clock)[6], 0)
        self.assertEqual(self.club.card_book(self.b, self.clock + 2.)[6], 0)

    def test_hidden_solo_room_over_club_exchange(self):
        self.earn(self.a, 4)
        pose = ROW.pack(ROOM, 0, 0, 0, 0, 255, 0, 0, 255, 0, 0, 0, 0)
        result = self.club.exchange(self.a, pose, h.ACTION.pack(h.CARD_SHOW, 4, 0, 0), cards=True)
        self.assertEqual(h.HOME.unpack_from(result, HEADER.size)[5], 1)
        self.assertEqual(result[-7:], bytes([0, 0, 0, 0, 1, 5, 0]))

    def test_inventory_validation_and_recheck_on_accept(self):
        self.earn(self.a, 0)
        self.earn(self.b, 0)
        self.assertEqual(self.send(self.a, h.CARD_SWAP, 0, self.b)[5], 8)
        self.assertEqual(self.send(self.a, h.CARD_SWAP + 1, 0, self.b)[5], 8)
        self.assertEqual(self.send(self.a, h.CARD_GIVE, 5, self.b)[5], 2)
        ticket = self.offer()
        self.earn(self.b, *([0] * 98))
        self.assertEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 5)
        self.assertEqual(self.send(self.a, h.CARD_GIVE, 0, self.b)[5], 5)
        self.assertEqual(self.balances(), (bytes([1, 0, 0, 0, 0, 0]), bytes([99, 0, 0, 0, 0, 0])))

    def test_second_write_failure_rolls_back_inventory_and_revisions(self):
        self.earn(self.a, 0)
        self.earn(self.b, 1)
        ticket = self.offer(0, h.CARD_SWAP + 1)
        before = self.balances()
        self.house.db.execute(
            "CREATE TEMP TRIGGER reject BEFORE UPDATE ON midway_card WHEN new.wyrm>old.wyrm "
            "BEGIN SELECT RAISE(ABORT,'interrupted'); END"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.b, h.ACCEPT, 0, ticket)
        self.assertEqual(self.balances(), before)
        self.assertEqual([self.house.stats(s)[0] for s in (self.a, self.b)], [1, 0])
        self.assertEqual(self.house.pending[self.b].ticket, ticket)
        self.house.db.execute("DROP TRIGGER reject")
        self.assertEqual(self.send(self.b, h.ACCEPT, 0, ticket)[5], 1)
        self.assertEqual(self.balances(), before[::-1])


class PlayedRounds(glass.ClubSockets, unittest.TestCase):
    client = midway.RunnerClient
    advance = midway.RelayTests.advance

    def test_two_real_relay_wins_even_during_penny_cooldown(self):
        club = self.server.club
        watcher = self.connect(3)
        for copies, paid in ((1, 1), (2, 0)):
            midway.RelayTests.win(self, watcher, paid)
            with club.lock:
                for player in (self.a, self.b):
                    self.assertEqual(club.house.cards(player.seat), bytes([0, 0, copies, 0, 0, 0]))
                    self.assertEqual(club.house.honors(player.seat), 4)
                    self.assertEqual((player.coins, player.revision), (5, 1))
                self.assertEqual(club.house.cards(watcher.seat), bytes(6))


if __name__ == "__main__":
    unittest.main()
