"""Enamel Works using complete club packets and isolated 4B profiles."""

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
    ENAMEL,
    PIN,
    BLOCK,
    INVITE,
    ACCEPT,
    ARCADE,
    STREET,
    FLAT,
    PLACE,
    BUY,
    PUNCH,
    HARMONY,
)
from club_pool import FELT, IDLE
from orison_club import (
    WORKSHOP,
    TUNED,
    ROOM,
    HEADER,
    ROW,
    OBSERVE,
    SHOW,
    HIDDEN,
    SILENCE,
    Club,
)

PRESS = (10.75, 0, 53.21)


class Reply(NamedTuple):
    revision: int
    pennies: int
    result: int
    ticket: int
    serial: int
    tracks: bytes

    @property
    def pins(self):
        return list(struct.iter_unpack("<II", self.tracks))


class EnamelTests(unittest.TestCase):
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

    def send(
        self,
        seat,
        op=0,
        target=0,
        *,
        item=0,
        rev=None,
        pos=PRESS,
        dial=WORKSHOP,
        zone=ARCADE,
        flags=0,
        score=0,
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

    def home(self, seat, op=0, target=0, *, zone=HIDDEN, item=0):
        pos = (4.84, -73.8, -3.6) if zone == FLAT else PRESS
        return self.send(seat, op, target, zone=zone, dial=ROOM, item=item, pos=pos)

    def commission(self, seat, design):
        first = self.send(seat, ENAMEL, design)
        self.assertEqual((first.result, first.serial, first.pennies), (1, design, 3))
        pin = self.send(seat, PIN, design)
        self.assertEqual((pin.result, pin.serial, pin.pennies), (1, 1024 | design, 3))

    def test_commission_cost_stale_identical_invalid_and_empty_purse(self):
        for bad in [0, 513, 2**32 - 1]:
            self.assertEqual(self.send(self.a, ENAMEL, bad).result, 2)
        self.assertEqual(self.send(self.a, ENAMEL, 1, item=1).result, 2)
        self.assertEqual(self.send(self.a, PIN, 1).result, 24)
        self.commission(self.a, 512)
        self.assertEqual(self.send(self.a, ENAMEL, 511, rev=0).result, 2)
        self.assertEqual(self.send(self.a, ENAMEL, 512).result, 5)
        self.assertEqual(self.send(self.a, PIN, 1).result, 24)
        self.assertEqual(self.send(self.a, PIN, 512, rev=0).result, 2)
        self.assertEqual(self.send(self.a).serial, 1536)
        for revision, design in enumerate((1, 512, 88), 2):
            p = self.send(self.a, ENAMEL, design)
            self.assertEqual(
                (p.result, p.serial, p.revision, p.pennies),
                (1, design, revision, 4 - revision),
            )
            self.assertEqual(self.send(self.b).tracks, SILENCE)
        denied = self.send(self.a, ENAMEL, 9)
        self.assertEqual((denied.result, denied.pennies, denied.serial), (6, 0, 88))
        self.assertEqual(self.send(self.a, PIN, 88).result, 1)

    def test_exact_dial_shop_bounds_and_press_radius(self):
        for args in [
            {"zone": STREET},
            {"dial": 0},
            {"dial": WORKSHOP | TUNED},
            {"flags": 4},
            {"pos": (10.24, 0, 53)},
            {"pos": (10.8, 0, 51.11)},
            {"pos": (10.8, 0, 55.21)},
            {"pos": (10.8, -0.36, 53)},
            {"pos": (10.8, 0.66, 53)},
            {"pos": (13.551, 0, 53.21)},
        ]:
            self.assertEqual(self.send(self.a, ENAMEL, 12, **args).result, 23)
        self.assertEqual(self.send(self.a).pennies, 4)
        self.assertEqual(
            self.send(self.a, ENAMEL, 12, pos=(13.55, 0.65, 53.21)).result, 1
        )
        for pos in [(10.25, -0.35, 51.12), (18.10, 0.65, 55.2)]:
            self.assertEqual(self.send(self.a, PIN, 12, pos=pos).serial, 1036)
        self.assertEqual(self.send(self.a, PIN, 12, pos=(18.11, 0, 53.0)).result, 23)
        self.assertEqual(self.send(self.a, PIN, 12, dial=0).result, 23)
        self.assertEqual(self.send(self.a, PIN, 0, zone=STREET, rev=0).result, 1)

    def test_wallet_and_plate_roll_back_together_then_race_one_revision(self):
        self.commission(self.a, 14)
        db = self.club.house.db
        db.execute("""CREATE TRIGGER refuse BEFORE UPDATE ON enamel
            BEGIN SELECT RAISE(ABORT,'test'); END""")
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.a, ENAMEL, 19)
        still = self.send(self.a)
        self.assertEqual((still.pennies, still.serial, still.revision), (3, 1038, 1))
        self.assertEqual(self.send(self.b).pins[0], (self.a, 14))
        db.execute("DROP TRIGGER refuse")
        with ThreadPoolExecutor(max_workers=2) as pool:
            replies = list(
                pool.map(lambda n: self.send(self.a, ENAMEL, n, rev=1), [17, 19])
            )
        self.assertEqual(sorted(r.result for r in replies), [1, 2])
        final = self.send(self.a)
        self.assertEqual((final.pennies, final.revision), (2, 2))
        self.assertIn(final.serial, (17, 19))
        self.assertEqual(self.send(self.b).tracks, SILENCE)

    def test_four_anonymous_slots_filter_both_block_directions_before_limiting(self):
        makers = [self.b, self.c, self.seat(4), self.seat(5), self.seat(6)]
        for seat in makers:
            self.commission(seat, seat * 7)
        self.commission(self.a, 96)
        self.assertEqual(self.send(self.a).pins, [(n, n * 7) for n in makers[::-1][:4]])
        self.send(self.a, BLOCK, makers[4])
        self.send(makers[3], BLOCK, self.a)
        allowed = [(n, n * 7) for n in makers[2::-1]]
        self.assertEqual(self.send(self.a).pins, allowed + [(0, 0)])
        self.assertIn((self.a, 96), self.send(self.b).pins)
        self.assertNotIn((self.a, 96), self.send(makers[4]).pins)
        self.assertEqual(self.send(self.a, PIN, 0, rev=0).serial, 96)
        self.assertNotIn((self.a, 96), self.send(self.b).pins)
        self.assertEqual(self.send(self.a).pins, allowed + [(0, 0)])

    def test_pin_only_lives_in_active_workshop(self):
        self.send(self.a, ENAMEL, 82)
        self.assertEqual(self.send(self.b).tracks, SILENCE)
        for leave in [
            {"flags": 4},
            {"zone": STREET},
            {"pos": (19, 0, 53)},
            {"dial": 0},
        ]:
            self.send(self.a, PIN, 82)
            self.assertEqual(self.send(self.b).pins, [(self.a, 82)] + [(0, 0)] * 3)
            self.send(self.a, **leave)
            self.assertEqual(self.send(self.a).serial, 82)
            self.assertEqual(self.send(self.b).tracks, SILENCE)
        for first in [self.a, self.b]:
            self.send(self.a, PIN, 82)
            self.now += 1.5
            self.send(first)
            self.assertEqual(self.send(self.b).tracks, SILENCE)
            self.assertEqual(self.send(self.a).serial, 82)
        self.send(self.a, PIN, 82)
        self.club.leave(self.a)
        self.assertEqual(self.send(self.b).tracks, SILENCE)
        self.club.house.db.close()
        self.club = Club(self.path)
        self.assertEqual(self.send(self.seat(2)).serial, 0)
        returned = self.seat(1)
        p = self.send(returned)
        self.assertEqual((p.serial, p.pennies, p.revision), (82, 3, 1))
        self.assertEqual(self.home(returned).serial, 4 | (82 << 3))

    def test_pending_consent_and_visitor_privacy(self):
        self.commission(self.a, 512)
        self.send(self.b, ENAMEL, 19)
        ticket = self.send(self.a, INVITE, self.b).ticket
        self.assertTrue(ticket)
        self.assertEqual(self.send(self.a, ENAMEL, 7).result, 3)
        self.assertEqual(self.send(self.a, PIN, 0, rev=0).result, 1)
        self.assertEqual(self.send(self.b, PIN, 19).result, 3)
        self.assertEqual(self.send(self.b, ACCEPT, ticket).result, 1)
        self.assertEqual(self.send(self.b, ENAMEL, 14).result, 3)
        self.assertEqual(self.send(self.a, PIN, 512).result, 3)
        self.assertEqual(self.home(self.b, zone=FLAT).serial, 4 | (19 << 3))
        self.assertEqual(self.home(self.c, zone=FLAT).serial, 4)
        self.home(self.a, zone=FLAT)
        # A delayed flat label on the workshop pose cannot reveal the host's plate.
        outside = self.send(self.b, pos=PRESS, zone=FLAT, dial=ROOM)
        self.assertEqual((outside.serial, outside.tracks), (4 | (19 << 3), SILENCE))
        visited = self.home(self.b, zone=FLAT)
        self.assertEqual((visited.serial, visited.tracks), (4 | (512 << 3), SILENCE))
        self.assertEqual(
            self.home(self.b, BLOCK, self.a, zone=FLAT).serial, 4 | (19 << 3)
        )
        self.assertEqual(self.home(self.a, zone=FLAT).serial, 4 | (512 << 3))

    def test_plate_does_not_change_room_roll_or_harmony_consent(self):
        for n in [self.a, self.b]:
            self.send(n, ENAMEL, n)
            self.send(n, BUY, item=5)
            self.home(n, PLACE, item=5)
            self.home(n, PUNCH, n)
            self.send(n)
        ticket = self.send(self.a, INVITE, self.b).ticket
        self.send(self.b, ACCEPT, ticket)
        self.home(self.a, zone=FLAT)
        self.home(self.b, zone=FLAT)
        first = self.home(self.a, HARMONY, ticket, item=1, zone=FLAT)
        self.assertEqual((first.serial, first.tracks), (13, b"\x01" + bytes(31)))
        both = self.home(self.b, HARMONY, ticket, item=1, zone=FLAT)
        self.assertEqual(
            (both.serial, both.tracks), (15, b"\x01" + bytes(15) + b"\x02" + bytes(15))
        )

    def test_workshop_cannot_cut_and_normal_reader_keeps_the_record(self):
        self.club.discs[ARCADE] = (42, bytes(range(32)))
        self.commission(self.a, 130)
        for _ in range(12):
            for n in (self.a, self.b):
                self.send(n, flags=8, score=7)
            self.now += 0.2
        self.assertFalse(self.club.offers)
        self.assertEqual(self.club.discs[ARCADE], (42, bytes(range(32))))
        normal = self.send(self.b, dial=0)
        self.assertEqual((normal.serial, normal.tracks), self.club.discs[ARCADE])
        hidden = self.send(self.b, pos=(25.0, 0, 53.0))
        self.assertEqual((hidden.serial, hidden.tracks), self.club.discs[ARCADE])
        self.assertEqual(self.send(self.b).pins[0], (self.a, 130))
