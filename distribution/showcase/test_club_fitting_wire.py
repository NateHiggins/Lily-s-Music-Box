"""The 4B fitting readback shares a fixed-width score with legacy clubs."""
import hashlib
import tempfile
import unittest

from club_house import ACTION, ARRANGE, BUY, DETAIL, FLAT, HOME, NONE, PLACE, PUNCH
from club_pool import FELT, IDLE
from orison_club import (
    Club, FITTING_QUERY, FLORIST, HEADER, HIDDEN, OBSERVE, ROOM, ROW, SHOW,
)


class FittingWireTests(unittest.TestCase):
    def start(self, public):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.club = Club(folder.name, open_house=public)
        self.addCleanup(self.club.house.db.close)
        self.seat = self.club.join()
        key = bytes(range(32))
        self.club.house.register(self.seat, hashlib.sha256(key).digest(), key, b"")

    def transact(self, action=FITTING_QUERY, zone=FLAT, dial=ROOM | FLORIST):
        raw = ROW.pack(dial, 3., -73.8, -5., 0., zone, 0, 0, 255, 0, 0, 0, 0)
        reply = self.club.exchange(self.seat, raw, action, IDLE, OBSERVE)
        length = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(reply), length + 32 * int(self.club.open_house))
        roll = HEADER.unpack_from(reply)[8]
        card = sum((v >> 6) << (2*i) for i, v in enumerate(roll[:16]))
        row = HOME.unpack_from(reply, HEADER.size)
        return row, card, bytes(v & 63 for v in roll[:16]) + roll[16:]

    def test_original_score_and_board_unchanged(self):
        for public in (False, True):
            with self.subTest(public=public):
                self.start(public)
                rev = self.transact()[0][0]
                for op, value in [(BUY, 0), (PLACE, 0), (ARRANGE, 14)]:
                    row, _, _ = self.transact(ACTION.pack(op, 5, rev, value))
                    self.assertEqual(row[5], 1)
                    rev = row[0]
                notes = bytes(63-i for i in range(16))
                for beat, chord in enumerate(notes):
                    row, _, _ = self.transact(ACTION.pack(PUNCH, beat, rev, chord))
                    self.assertEqual(row[5], 1)
                    rev = row[0]
                for cmd, layout in [(NONE, 0), (FITTING_QUERY, 0x4BE77777)]:
                    row, card, data = self.transact(cmd, HIDDEN)
                    self.assertEqual(card, layout)
                    self.assertEqual(data, notes + bytes(16))
                    self.assertEqual(row[0], rev)
                move = ACTION.pack(ARRANGE, 5, rev, 1)
                # The florist owns a dedicated dial and consumes unrelated
                # controls as no-ops. Other wrong turns explicitly refuse.
                row, _, _ = self.transact(move, FLAT, FLORIST)
                self.assertEqual((row[0], row[5]), (rev, 0))
                for args in [(HIDDEN,), (FLAT, ROOM), (FLAT, 0)]:
                    row, _, _ = self.transact(move, *args)
                    self.assertEqual((row[0], row[5]), (rev, 2))
                row, card, _ = self.transact(move)
                self.assertEqual((row[0], row[5], card), (rev+1, 1, 0x4B177777))
                row, card, _ = self.transact(move)
                self.assertEqual((row[0], row[5], card), (rev+1, 2, 0x4B177777))
