"""Songpost booths and North Court using complete packets and disposable profiles."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import hmac
import sqlite3
import struct
import tempfile
import unittest
from unittest.mock import patch
from typing import NamedTuple

from club_house import (
    ACTION,
    HOME,
    DETAIL,
    CONSIGN,
    WITHDRAW,
    COLLECT,
    BLOCK,
    RESTORE,
    INVITE,
    ACCEPT,
    CANCEL,
    ARCADE,
    STREET,
    FLAT,
    BUY,
    PLACE,
    PUNCH,
)
from club_pool import FELT, IDLE
from orison_club import (
    SONGPOST,
    SHELL,
    TUNED,
    WORKSHOP,
    ROOM,
    HEADER,
    ROW,
    OBSERVE,
    SHOW,
    HIDDEN,
    SILENCE,
    Club,
)

YARD = (-33, -0.18, 43)
MARKET = (-161, -2, 175)
TUNE = 1 | (7 << 21)
POSTCARD = ROOM | SONGPOST
DAIS = (49, 0, -139)


class Reply(NamedTuple):
    rev: int
    pennies: int
    result: int
    ticket: int
    serial: int
    tracks: bytes

    @property
    def card(self):
        return struct.unpack("<8I", self.tracks)


class SongpostTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = folder.name
        self.now = 100.0
        tick = patch("orison_club.time.monotonic", lambda: self.now)
        tick.start()
        self.addCleanup(tick.stop)
        self.club = Club(self.path)
        self.addCleanup(lambda: self.club.house.db.close())
        self.a, self.b, self.c = [self.seat(n) for n in (1, 2, 3)]

    def seat(self, key):
        number = self.club.join()
        secret = bytes([key]) * 32
        identity = hashlib.sha256(secret).digest()
        house = self.club.house
        proof = (
            hmac.digest(secret, b"nonce", "sha256") if house.key(identity) else secret
        )
        house.register(number, identity, proof, b"nonce")
        return number

    def reopen(self):
        self.club.house.db.close()
        self.club = Club(self.path)

    def send(
        self,
        seat,
        op=0,
        target=0,
        *,
        item=0,
        rev=None,
        pos=YARD,
        dial=SONGPOST,
        zone=STREET,
        flags=0,
        score=0
    ):
        if rev is None:
            rev = self.club.house.stats(seat)[0]
        row = ROW.pack(dial, *pos, 0, zone, flags, score, 255, 0, 0, 0, 0)
        data = self.club.exchange(
            seat, row, ACTION.pack(op, item, rev, target), IDLE, OBSERVE
        )
        header = HEADER.unpack_from(data)
        self.assertEqual(
            len(data),
            HEADER.size
            + HOME.size
            + DETAIL.size
            + FELT.size
            + SHOW.size
            + ROW.size * header[2],
        )
        home = HOME.unpack_from(data, HEADER.size)
        return Reply(home[0], home[1], home[5], home[9], header[5], header[8])

    def post(self, seat, tune=TUNE):
        result = self.send(seat, CONSIGN, tune)
        self.assertEqual((result.result, result.card[1]), (1, tune))
        self.assertGreater(result.card[0], 0)
        return result.card[0]

    def buy(self, seat, listing, **kwargs):
        return self.send(seat, COLLECT, listing, pos=MARKET, **kwargs)

    def court(self, seat, play=False, pos=DAIS, **kwargs):
        return self.send(seat, dial=SHELL | int(play), pos=pos, **kwargs)

    def silent(self, reply):
        self.assertEqual((reply.serial, reply.tracks), (0, SILENCE))

    def test_shell_downbeat_two_loops_and_exclusive_floor(self):
        a, b = self.a, self.b
        self.assertEqual(self.buy(a, self.post(b)).result, 1)
        self.silent(self.court(b))
        self.now += 3
        started = self.court(a, True)
        self.assertEqual(started.serial, a)
        self.assertEqual(started.tracks, struct.pack("<Id20x", TUNE, 3.38))
        # Moving off the dais is fine. New requests cannot restart the clock,
        # replace the tune, or enqueue another performance after the finale.
        for i in range(1, 8):
            self.now = self.club.start + 3 + i * 0.6
            self.assertEqual(
                self.court(a, True, pos=(61, 0, -139)).tracks, started.tracks
            )
            other = self.court(b, True)
            self.assertEqual((other.serial, other.tracks), (a, started.tracks))
        self.now = self.club.start + 3 + 4.22
        self.silent(self.court(b))
        self.assertIsNone(self.club.recital)
        self.assertEqual(self.court(b, True).serial, b)

    def test_shell_only_purchased_tune_no_royalty_or_jam(self):
        a, b = self.a, self.b
        ticket = self.post(a)
        self.assertEqual(self.buy(b, ticket).result, 1)
        self.post(a, 9)
        self.post(b, 10)
        before = [self.club.house.stats(n) for n in (a, b)]
        for n in (a, b):
            self.send(n, dial=0, pos=DAIS, flags=8, score=255)
            self.assertIn(n, self.club.offers)
        for i in range(12):
            self.now += 0.24
            for n in (a, b):
                reply = self.court(n, n == a, flags=8, score=255)
                self.assertEqual(reply.serial, a)
                self.assertEqual(struct.unpack_from("<I", reply.tracks)[0], 2765103)
                self.assertEqual(self.club.rows[n][6:8], (0, 0))
                self.assertNotIn(n, self.club.offers)
                self.assertNotIn(n, self.club.listeners)
        self.send(a, dial=0, pos=DAIS)
        started = self.court(b, True)
        self.assertEqual(struct.unpack_from("<I", started.tracks)[0], TUNE)
        self.assertEqual(self.club.discs[STREET], (0, SILENCE))
        self.assertEqual([self.club.house.stats(n) for n in (a, b)], before)
        self.assertEqual(self.send(a).card[1], 9)
        self.assertEqual(self.send(b).card[1:3], (10, TUNE))

    def test_shell_exact_dial_dais_and_audience_bounds(self):
        a, b = self.a, self.b
        outside = (
            {"flags": 4},
            {"zone": ARCADE},
            {"zone": HIDDEN},
            {"pos": (49, 1.1, -139)},
            {"pos": (49, -1.1, -139)},
            {"pos": (64.01, 0, -139)},
            {"pos": (60, 0, -128)},
        )
        offstage = (
            (47.649, 0, -139),
            (50.981, 0, -139),
            (49, 0, -142.25),
            (49, 0, -135.75),
        )
        for opts in outside:
            self.silent(self.court(a, True, **opts))
        for pos in offstage:
            self.silent(self.court(a, True, pos))
        wax = (29, bytes([42]) * 32)
        self.club.discs[STREET] = wax
        for dial in (0, SHELL | 2, SHELL | 3, SHELL | TUNED | 1):
            normal = self.send(a, dial=dial, pos=DAIS)
            self.assertEqual((normal.serial, normal.tracks), wax)
        self.silent(self.court(a))
        for pos in ((47.65, -1.09, -142.249), (50.98, 1.09, -135.751)):
            self.assertEqual(self.court(a, True, pos).serial, a)
            for opts in outside:
                self.silent(self.court(b, **opts))
            for edge in (*offstage, (64, 0, -139), (49, 0, -154)):
                self.assertEqual(self.court(b, pos=edge).serial, a)
            self.send(a, dial=0, pos=DAIS)
            self.silent(self.court(b))

    def test_shell_disconnect_stop_and_heartbeat_gap(self):
        a, b = self.a, self.b
        for opts in ({"flags": 4}, {"zone": ARCADE}, {"pos": (64.01, 0, -139)}):
            self.assertEqual(self.court(a, True).serial, a)
            self.silent(self.court(a, **opts))
            self.assertIsNone(self.club.recital)
            self.silent(self.court(b))
        self.court(a, True)
        self.now += 0.849
        self.assertEqual(self.court(b).serial, a)
        self.now = self.club.start + 0.85
        self.silent(self.court(b))
        self.court(a, True)
        self.now += 0.85
        self.silent(self.court(a))
        self.court(a, True)
        self.send(a, dial=TUNED, pos=DAIS)
        self.assertIsNone(self.club.recital)
        self.court(a, True)
        self.club.leave(a)
        self.assertIsNone(self.club.recital)
        self.silent(self.court(b))
        self.assertEqual(self.court(b, True).serial, b)

    def test_shell_block_filters_same_packet_both_directions(self):
        a, b, c = self.a, self.b, self.c
        self.court(b)
        self.court(a, True)
        block = self.court(b, op=BLOCK, target=a)
        self.assertEqual(block.result, 9)
        self.silent(block)
        self.silent(self.court(b, True))
        self.assertEqual(self.court(c).serial, a)
        self.assertEqual(self.court(b, op=RESTORE, target=block.ticket).serial, a)
        self.court(a, op=BLOCK, target=b)
        self.silent(self.court(b))
        self.assertEqual(self.court(c).serial, a)
        self.send(a, dial=0, pos=DAIS)
        self.assertEqual(self.court(b, True).serial, b)
        self.silent(self.court(a))
        self.assertEqual(self.court(c).serial, b)

    def test_offline_single_sale_and_restart(self):
        ticket = self.post(self.a)
        self.club.leave(self.a)
        self.reopen()
        buyer = self.seat(2)
        shelf = self.send(buyer, pos=MARKET)
        self.assertEqual(shelf.serial, 258)
        self.assertEqual(shelf.card, (0, 0, 0, 0, ticket, TUNE, 0, 0))
        sale = self.buy(buyer, ticket)
        self.assertEqual((sale.rev, sale.pennies, sale.result), (1, 3, 1))
        self.assertEqual(sale.card, (0, 0, TUNE, 0, 0, 0, 0, 0))
        self.assertEqual(self.buy(buyer, ticket, rev=0).result, 2)
        self.reopen()
        buyer, seller = self.seat(2), self.seat(1)
        self.assertEqual(self.buy(buyer, ticket).result, 28)
        self.assertEqual(self.send(buyer).card, sale.card)
        sold = self.send(seller)
        self.assertEqual((sold.rev, sold.pennies, sold.tracks), (2, 5, SILENCE))
        duplicate = self.post(seller)
        self.assertGreater(duplicate, ticket)
        self.assertEqual(self.buy(buyer, duplicate).result, 29)
        self.assertEqual(self.send(buyer).pennies, 3)
        self.assertEqual(self.send(seller).pennies, 5)
        other = self.post(self.seat(3), 0xFFFFFF)
        self.assertEqual(self.buy(buyer, other).card[2], 0xFFFFFF)
        self.assertEqual(self.buy(buyer, duplicate).card[2], TUNE)
        self.assertEqual(self.send(seller).pennies, 6)

    def test_pages_and_revoked_ids(self):
        a, b, c = self.a, self.b, self.c
        listings = [self.post(n, t) for n, t in ((a, 9), (b, 10), (c, 11))]
        viewer = self.seat(4)
        first = self.send(viewer)
        self.assertEqual(first.serial, 513)
        self.assertEqual(first.card, (0, 0, 0, 0, listings[0], 9, listings[1], 10))
        self.assertEqual(self.send(viewer, dial=SONGPOST | 65535).card, first.card)
        second = self.send(viewer, dial=SONGPOST | 1, pos=MARKET)
        self.assertEqual(second.serial, 514)
        self.assertEqual(second.card, (0, 0, 0, 1, listings[2], 11, 0, 0))
        self.assertEqual(
            self.send(a).card, (listings[0], 9, 0, 0, listings[1], 10, listings[2], 11)
        )
        self.assertEqual(self.buy(viewer, listings[2]).result, 28)
        self.assertEqual(self.buy(viewer, listings[2], dial=SONGPOST | 1).result, 1)
        self.assertEqual(self.send(viewer, dial=SONGPOST | 1).card[3], 0)
        self.assertEqual(self.send(a, CONSIGN, TUNE).result, 27)
        self.assertEqual(self.send(b, WITHDRAW, listings[0]).result, 28)
        self.assertEqual(self.buy(a, listings[0]).result, 28)
        self.assertEqual(self.send(a, WITHDRAW, listings[0], pos=MARKET).result, 1)
        self.assertEqual(self.buy(viewer, listings[0]).result, 28)
        replacement = self.post(a, 9)
        self.assertNotIn(replacement, listings)
        self.assertEqual(self.send(a, WITHDRAW, listings[0]).result, 28)
        self.assertEqual(self.send(a, WITHDRAW, replacement).result, 1)

    def test_mutual_block_persists_even_offline(self):
        a, b, c = self.a, self.b, self.c
        one, two, three = self.post(a), self.post(b, 10), self.post(c, 11)
        self.assertEqual(self.send(a, BLOCK, b).result, 9)
        self.assertEqual(self.send(b, BLOCK, c).result, 9)
        self.assertEqual(self.send(b).card, (two, 10, 0, 0, 0, 0, 0, 0))
        self.assertEqual(self.buy(a, two).result, 28)
        self.assertEqual(self.buy(c, two).result, 28)
        self.reopen()
        buyer = self.seat(2)
        self.assertEqual(self.send(buyer).card, (two, 10, 0, 0, 0, 0, 0, 0))
        self.assertEqual(self.buy(buyer, one).result, 28)
        self.assertEqual(self.buy(buyer, three).result, 28)
        receipt = self.send(buyer).ticket
        self.assertEqual(self.send(buyer, RESTORE, receipt).result, 10)
        self.assertEqual(self.send(buyer).card[4:], (three, 11, 0, 0))
        self.assertEqual(self.buy(buyer, one).result, 28)
        self.assertEqual(self.buy(buyer, three).result, 1)

    def test_exact_booths_invalid_inputs_and_no_recording(self):
        a, b = self.a, self.b
        for opts in (
            dict(flags=4),
            dict(zone=HIDDEN),
            dict(zone=ARCADE),
            dict(zone=FLAT),
            dict(pos=(-33, 0.73, 43)),
            dict(pos=(-33, -0.18, 46.41)),
            dict(pos=(-30, -0.18, 45)),
        ):
            result = self.send(a, CONSIGN, TUNE, **opts)
            self.assertEqual(
                (result.result, result.serial, result.tracks), (25, 0, SILENCE)
            )
        for dial in (0, WORKSHOP, ROOM, POSTCARD, SONGPOST | 65536):
            self.assertEqual(self.send(a, CONSIGN, TUNE, dial=dial).result, 25)
        for tune in (0, 1, 7, 7 << 21, (1 << 24) | TUNE, 0xFFFFFFFF):
            self.assertEqual(self.send(a, CONSIGN, tune).result, 26)
        self.assertEqual(self.send(a, CONSIGN, TUNE, item=255).result, 2)
        self.assertEqual(self.send(a, CONSIGN, TUNE, rev=1).result, 2)
        self.assertEqual(self.send(a, CONSIGN, TUNE, pos=MARKET).result, 25)
        self.assertEqual(self.send(a).rev, 0)
        first = self.send(a, CONSIGN, TUNE, pos=(-29.6, 0.72, 43), flags=8, score=255)
        self.assertEqual(first.result, 1)
        listing = first.card[0]
        self.assertEqual(self.send(a, WITHDRAW, listing, rev=0).result, 2)
        self.assertEqual(self.send(a, WITHDRAW, listing, flags=4).result, 25)
        self.assertEqual(self.send(b, COLLECT, listing).result, 25)
        self.assertEqual(self.buy(b, listing, item=1).result, 2)
        self.assertEqual(self.buy(b, listing, rev=1).result, 2)
        self.assertEqual(self.buy(b, listing, flags=4).result, 25)
        self.assertEqual(self.buy(b, 0xFFFFFFFF).result, 28)
        for n in (a, b):
            self.send(n, flags=8, score=255)
            self.assertEqual(self.club.rows[n][6:8], (0, 0))
            self.assertNotIn(n, self.club.offers)
            self.assertNotIn(n, self.club.listeners)
        self.assertEqual(self.club.discs[STREET], (0, SILENCE))
        self.assertEqual(
            self.send(b, COLLECT, listing, pos=(-161, -2.9, 178.4)).result, 1
        )

    def test_personal_postcard_is_private_and_preserves_roll(self):
        a, b = self.a, self.b
        for op, slot, target in ((BUY, 5, 0), (PLACE, 5, 0), (PUNCH, 2, 42)):
            self.assertEqual(
                self.send(b, op, target, item=slot, zone=HIDDEN, dial=ROOM).result, 1
            )
        roll = self.send(b, zone=HIDDEN, dial=ROOM)
        self.assertEqual(roll.tracks[2], 42)
        self.assertEqual(self.buy(b, self.post(a)).result, 1)
        self.post(b, 9)
        card = self.send(b, zone=HIDDEN, dial=POSTCARD)
        self.assertEqual((card.serial, card.card), (3, (0, 0, TUNE, 0, 0, 0, 0, 0)))
        self.assertEqual(self.send(b, zone=HIDDEN, dial=ROOM).tracks, roll.tracks)
        self.assertEqual(self.send(b, dial=POSTCARD).serial, 0)
        self.assertEqual(
            self.send(b, CONSIGN, TUNE, zone=HIDDEN, dial=POSTCARD).serial, 0
        )
        self.send(b)
        invite = self.send(a, INVITE, b)
        self.assertEqual(invite.result, 1)
        self.assertEqual(self.send(b, CONSIGN, TUNE).result, 3)
        self.assertEqual(self.send(b, ACCEPT, invite.ticket).result, 1)
        self.assertEqual(self.send(a, CONSIGN, TUNE).result, 3)
        for n in (a, b):
            private = self.send(n, zone=FLAT, dial=POSTCARD)
            self.assertEqual((private.serial, private.tracks), (0, SILENCE))
        self.assertEqual(
            self.send(b, CANCEL, invite.ticket, zone=FLAT, dial=ROOM).result, 1
        )
        self.assertEqual(self.send(b, zone=HIDDEN, dial=POSTCARD).card, card.card)

    def test_cash_limits_and_write_failure_roll_back_all_tables(self):
        a, b = self.a, self.b
        house = self.club.house
        db = house.db

        def set_wallet(n, value):
            with db:
                db.execute(
                    "UPDATE resident SET pennies=? WHERE id=?", (value, house.people[n])
                )

        listing = self.post(a)
        set_wallet(b, 0)
        self.assertEqual(self.buy(b, listing).result, 6)
        set_wallet(b, 1)
        set_wallet(a, 240)
        self.assertEqual(self.buy(b, listing).result, 14)
        set_wallet(a, 239)
        db.execute(
            "CREATE TRIGGER interrupted BEFORE UPDATE ON resident WHEN new.pennies < old.pennies BEGIN SELECT RAISE(ABORT, 'stop'); END;"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.buy(b, listing)
        self.assertEqual(house.stats(a)[:2], (1, 239))
        self.assertEqual(house.stats(b)[:2], (0, 1))
        self.assertEqual(self.send(b).card, (0, 0, 0, 0, listing, TUNE, 0, 0))
        db.execute("DROP TRIGGER interrupted")
        self.assertEqual(self.buy(b, listing).result, 1)
        self.assertEqual(house.stats(a)[:2], (2, 240))
        self.assertEqual(house.stats(b)[:2], (1, 0))

    def test_two_buyers_and_same_revision_replay(self):
        a, b, c = self.a, self.b, self.c
        listing = self.post(a)
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures = [pool.submit(self.buy, n, listing, rev=0) for n in (b, c)]
            results = [f.result() for f in futures]
        self.assertCountEqual([r.result for r in results], [1, 28])
        self.assertCountEqual([r.pennies for r in results], [3, 4])
        self.assertEqual(self.send(a).pennies, 5)
        listing = self.post(a, 9)
        rev = self.send(b).rev
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures = [pool.submit(self.buy, b, listing, rev=rev) for _ in range(2)]
            self.assertCountEqual([f.result().result for f in futures], [1, 2])
        self.assertEqual(self.send(a).pennies, 6)
        self.assertEqual(self.send(b).card[2], 9)


if __name__ == "__main__":
    unittest.main()
