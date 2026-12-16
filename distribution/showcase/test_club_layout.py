"""4B position authority through the house commands, visits and on-disk saves."""

import hashlib
import hmac
import sqlite3
from pathlib import Path
import tempfile
import unittest

from club_house import (
    ACCEPT, ACTION, ARRANGE, BLOCK, BUY, DETAIL, FLAT, GIVE, HOME, INVITE,
    PACK, PLACE, STREET, SWAP,
)
from orison_club import Club, HIDDEN, ROW, normalize


class LayoutTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = temp.name
        self.now = 100.
        self.start()

    def start(self, order=(1, 2)):
        self.club = Club(self.path)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a, self.b = [self.join(i) for i in order]

    def join(self, n):
        seat = self.club.join()
        key = bytes([n]) * 32
        identity = hashlib.sha256(key).digest()
        nonce = b"layout test"
        proof = hmac.digest(key, nonce, "sha256") if self.house.key(identity) else key
        self.house.register(seat, identity, proof, nonce)
        return seat

    def send(
        self, seat, op=0, item=0, target=0, *, rev=None, zone=FLAT,
        pose=(3., -73.8, -5.), flags=0, room=True, layout=True, status=None,
    ):
        if rev is None:
            rev = self.house.stats(seat)[0]
        row = ROW.pack(0, *pose, 0., zone, flags, 0, 255, 0, 0, 0, 0)
        self.club.rows[seat] = normalize(row, seat)
        self.club.last[seat] = self.now
        raw = self.house.command(
            self.club, seat, ACTION.pack(op, item, rev, target), self.now,
            in_room=room, layout=layout,
        )
        self.assertEqual(len(raw), HOME.size + DETAIL.size)
        reply = HOME.unpack_from(raw)
        self.assertEqual(reply[5], int(bool(op)) if status is None else status)
        return reply

    def install(self, seat, item=0):
        self.send(seat, BUY, item)
        self.send(seat, PLACE, item)

    def card(self, seat, code):
        raw = self.house.layout_card(self.club, seat, self.now)
        self.assertEqual(raw, code.to_bytes(4, "little"))

    def meet(self, op=INVITE, item=0):
        self.send(self.a, zone=STREET)
        self.send(self.b, zone=STREET)
        token = self.send(self.a, op, item, self.b, zone=STREET)[-1]
        self.assertNotEqual(token, 0)
        self.send(self.b, ACCEPT, item, token, zone=STREET)

    def hosted(self):
        self.install(self.a)
        self.install(self.b)
        self.send(self.a, ARRANGE, 0, 14)
        self.send(self.b, ARRANGE, 0, 2)
        self.meet()
        self.send(self.b)
        self.card(self.b, 0x777772)
        self.send(self.a)
        self.card(self.b, 0x77777E)

    def test_existing_database_has_default_stops_without_resetting_account(self):
        self.path = Path(self.path) / "prior"
        self.path.mkdir()
        old = sqlite3.connect(self.path / "house.sqlite")
        key = bytes([1]) * 32
        try:
            with old:
                old.execute(
                    "CREATE TABLE resident(id BLOB PRIMARY KEY, secret BLOB NOT NULL, "
                    "rev INTEGER DEFAULT 0, pennies INTEGER DEFAULT 4, owned INTEGER DEFAULT 0, "
                    "placed INTEGER DEFAULT 0, stamps INTEGER DEFAULT 0)"
                )
                old.execute(
                    "INSERT INTO resident VALUES(?,?,25,9,3,2,7)",
                    (hashlib.sha256(key).digest(), key),
                )
        finally:
            old.close()
        self.start()
        self.send(self.a)
        self.card(self.a, 0x777777)
        self.assertEqual(self.house.stats(self.a), (25, 9, 3, 2, 7))
        self.send(self.a, ARRANGE, 1, 0)
        self.card(self.a, 0x777707)
        self.assertEqual(self.house.stats(self.a), (26, 9, 3, 2, 7))

    def test_all_stops_held_by_profile_across_restart(self):
        for zone in range(4):
            self.house.royalty([self.a], zone)
        for i in range(6):
            self.install(self.a, i)
        self.card(self.a, 0x777777)
        for i, stop in enumerate((0, 1, 7, 9, 11, 14)):
            rev, *holdings = self.house.stats(self.a)
            self.send(self.a, ARRANGE, i, stop)
            self.assertEqual(self.house.stats(self.a), (rev + 1, *holdings))
        self.card(self.a, 0xEB9710)
        self.send(self.a, PACK, 5)
        self.card(self.a, 0x7B9710)
        self.house.db.close()
        self.start(order=(2, 1))
        self.send(self.a)
        self.card(self.a, 0x777777)
        self.send(self.b, PLACE, 5)
        self.card(self.b, 0xEB9710)
        self.send(self.b, ARRANGE, 5, 7)
        self.card(self.b, 0x7B9710)

    def test_declines_wrong_channel_locked_packed_and_replayed_orders(self):
        self.send(self.a, ARRANGE, 0, 2, status=2)
        self.send(self.a, BUY)
        self.send(self.a, ARRANGE, 0, 2, status=2)
        self.send(self.a, PLACE)
        saved = self.house.stats(self.a)
        for item, stop in ((6, 0), (255, 14), (0, 15), (0, 0xFFFFFFFF)):
            self.send(self.a, ARRANGE, item, stop, status=2)
        for invalid in (
            dict(room=False), dict(layout=False), dict(zone=STREET),
            dict(zone=HIDDEN), dict(flags=4), dict(pose=(3., -70., -5.)),
        ):
            self.send(self.a, ARRANGE, 0, 2, status=2, **invalid)
        self.assertEqual(self.house.stats(self.a), saved)
        self.send(self.a, ARRANGE, 0, 2)
        self.send(self.a, ARRANGE, 0, 13, rev=saved[0], status=2)
        self.send(self.a, zone=HIDDEN)
        self.card(self.a, 0x777772)
        self.send(self.a, PACK)
        self.card(self.a, 0x777777)
        self.send(self.a, ARRANGE, 0, 3, status=2)
        stranger = self.club.join()
        self.send(stranger, ARRANGE, 0, 3, rev=0, status=2)
        self.card(stranger, 0x777777)

    def test_rail_reach_and_open_bounds(self):
        self.install(self.a, 1)
        for pos in (
            (4.7501, -73.8, -7.08), (.15, -73.8, -7.08), (.75, -75.3, -7.08),
            (.75, -72.3, -7.08), (.75, -73.8, -7.55),
        ):
            self.send(self.a, ARRANGE, 1, 0, pose=pos, status=2)
        self.send(self.a, ARRANGE, 1, 0, pose=(4.75, -73.8, -7.08))
        self.card(self.a, 0x777707)

    def test_gifts_and_swaps_convey_the_piece_without_the_household_setting(self):
        self.install(self.a)
        self.install(self.b, 1)
        self.send(self.a, ARRANGE, 0, 11)
        self.send(self.b, ARRANGE, 1, 1)
        self.send(self.a, PACK)
        self.send(self.b, PACK, 1)
        self.meet(SWAP + 1)
        self.send(self.a, PLACE, 1)
        self.send(self.b, PLACE)
        self.card(self.a, 0x777777)
        self.card(self.b, 0x777777)
        self.send(self.b, ARRANGE, 0, 2)
        self.send(self.b, PACK)
        self.a, self.b = self.b, self.a
        self.meet(GIVE)
        self.send(self.b, PLACE)
        self.card(self.b, 0x77777B)

    def test_active_guest_can_see_host_edits_but_cannot_move_items(self):
        self.hosted()
        third = self.join(3)
        self.send(third)
        self.card(third, 0x777777)
        self.send(self.b, ARRANGE, 0, 5, status=7)
        self.card(self.a, 0x77777E)
        self.send(self.a, ARRANGE, 0, 5)
        self.card(self.b, 0x777775)
        self.send(self.a, flags=4)
        self.card(self.b, 0x777772)
        self.send(self.a, pose=(3., -84., -5.))
        self.card(self.b, 0x777772)
        self.send(self.a)
        self.card(self.b, 0x777775)
        self.now += 1.5
        self.send(self.b)
        self.card(self.b, 0x777772)
        self.send(self.a)
        self.card(self.b, 0x777775)
        self.send(self.b, BLOCK, target=self.a, status=9)
        self.card(self.b, 0x777772)
        self.card(self.a, 0x777775)

    def test_visit_expires_before_a_late_release(self):
        self.hosted()
        self.now = self.house.visit(self.b).expires
        self.club.last[self.a] = self.now
        self.club.last[self.b] = self.now
        self.card(self.b, 0x777772)
        self.send(self.b, ARRANGE, 0, 5, status=7)
        self.card(self.b, 0x777772)
        self.card(self.a, 0x77777E)

    def test_departure_and_disconnect_restore_personal_arrangements(self):
        self.hosted()
        self.send(self.a, zone=STREET)
        self.card(self.b, 0x777772)
        self.meet()
        self.send(self.a)
        self.send(self.b)
        self.card(self.b, 0x77777E)
        self.club.leave(self.a)
        self.card(self.b, 0x777772)
        self.card(self.a, 0x777777)

    def test_sql_failure_rolls_back_revision_and_rail_together(self):
        self.install(self.a)
        self.send(self.a, ARRANGE, 0, 10)
        saved = self.house.stats(self.a)
        self.house.db.execute(
            "CREATE TRIGGER jammed BEFORE UPDATE ON household_layout "
            "BEGIN SELECT RAISE(ABORT, 'simulated'); END"
        )
        with self.assertRaises(sqlite3.IntegrityError):
            self.send(self.a, ARRANGE, 0, 2)
        self.assertEqual(self.house.stats(self.a), saved)
        self.card(self.a, 0x77777A)
