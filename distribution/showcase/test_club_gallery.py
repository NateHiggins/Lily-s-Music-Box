"""Private 4B prize visits through the real fixed-width Club.exchange frames."""
import hashlib
import tempfile
import unittest
from unittest.mock import patch

from club_house import (
    ACCEPT, ACTION, BLOCK, BUY, CANCEL, DETAIL, FLAT, HARMONY, HOME, INVITE,
    NONE, PLACE, PUNCH, STREET,
)
from club_pool import FELT, IDLE
from orison_club import Club, FITTING_QUERY, FLORIST, HEADER, HIDDEN, OBSERVE, ROOM, ROW, SHOW


# First and last physical slots. Each card packs toy bits, five pin bits,
# a one-based ringing slot, a three-bit event and an owner/visitor format.
DUCK = 1
LAST = 1 << 11
HOST = 0x4E000000 | (31 << 12)
VISITOR = 0x4D000000 | (31 << 12)
OWN = 0x4C000000
PINS = 31 << 12


def query(key, value=0):
    return ACTION.pack(0, 0x4C, value, key)


def tap(sequence, slot=1):
    return sequence << 16 | slot << 12


def ring(sequence, slot=1):
    return sequence << 21 | slot << 17


def card(roll):
    return sum((note >> 6) << (2 * index) for index, note in enumerate(roll))


class GalleryTests(unittest.TestCase):
    def start(self, public=False):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.club = Club(folder.name, open_house=public)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.clock = patch("orison_club.time.monotonic", return_value=self.club.start + 10)
        self.now = self.clock.start()
        self.addCleanup(self.clock.stop)
        self.host = self.join()
        self.guest = self.join()
        with self.house.db:
            for index in range(5):
                self.house.add_honor([self.host], 1 << index)

    def join(self):
        seat = self.club.join()
        key = bytes([seat]) * 32
        self.house.register(seat, hashlib.sha256(key).digest(), key, b"")
        return seat

    def exchange(self, seat, cmd=NONE, *, zone=FLAT, x=4.84, z=-3.6, y=-73.8,
                 flags=0, dial=ROOM | FLORIST):
        raw = ROW.pack(dial, x, y, z, 0., zone, flags, 0, 255, 0, 0, 0, 0)
        reply = self.club.exchange(seat, raw, cmd, IDLE, OBSERVE)
        header = HEADER.unpack_from(reply)
        size = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(reply), size + header[2] * ROW.size + 32 * int(self.club.open_house))
        roll = header[8]
        home = HOME.unpack_from(reply, HEADER.size)
        return home, card(roll[:16]), card(roll[16:]), bytes(v & 63 for v in roll)

    def act(self, seat, op, item=0, target=0, **pose):
        rev = self.house.stats(seat)[0]
        home, *_ = self.exchange(seat, ACTION.pack(op, item, rev, target), **pose)
        self.assertEqual(home[5], 9 if op == BLOCK else 1, (seat, op, home))
        return home[-1]

    def read(self, seat, key, value=0, **pose):
        return self.exchange(seat, query(key, value), **pose)[2]

    def invite(self):
        for seat in (self.host, self.guest):
            self.exchange(seat, zone=STREET, dial=0, y=0)
        key = self.act(self.host, INVITE, target=self.guest, zone=STREET, dial=0, y=0)
        self.assertTrue(key)
        self.act(self.guest, ACCEPT, target=key, zone=STREET, dial=0, y=0)
        return key

    def share(self, toys=DUCK):
        key = self.invite()
        self.assertEqual(self.read(self.guest, key), OWN)
        self.assertEqual(self.read(self.host, key, toys), HOST | toys)
        self.assertEqual(self.read(self.guest, key), VISITOR | toys)
        return key

    def test_only_two_present_and_consented_residents_see_the_wall(self):
        self.start()
        self.assertEqual(self.read(self.host, 0, DUCK, zone=HIDDEN), OWN | PINS)
        self.assertEqual(self.read(self.guest, 1234), OWN)
        key = self.share()
        self.assertEqual(self.read(self.join(), key), OWN)
        self.assertEqual(self.read(self.guest, 0), OWN)
        self.assertEqual(self.read(self.guest, key ^ 1), OWN)
        self.assertEqual(self.read(self.guest, key, x=5.9), OWN)
        self.assertEqual(self.read(self.guest, key, y=-72.3), OWN)
        # Re-entry starts empty until the host sends a fresh display.
        self.assertEqual(self.read(self.guest, key), VISITOR)
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.assertEqual(self.read(self.guest, key), VISITOR | DUCK)
        self.assertEqual(self.read(self.host, key, LAST, z=-1.9), OWN | PINS)
        self.assertEqual(self.read(self.guest, key), OWN)
        self.assertEqual(self.read(self.host, key, 0), HOST)
        self.assertEqual(self.read(self.guest, key), VISITOR)
        self.assertEqual(self.read(self.host, key, LAST), HOST | LAST)
        self.assertEqual(self.read(self.guest, key), VISITOR | LAST)

    def test_unanswered_invitation_does_not_authorize_a_display(self):
        self.start()
        for seat in (self.host, self.guest):
            self.exchange(seat, zone=STREET, dial=0, y=0)
        key = self.act(self.host, INVITE, target=self.guest, zone=STREET, dial=0, y=0)
        self.assertTrue(key)
        self.assertEqual(self.read(self.guest, key, tap(1)), OWN)
        self.assertEqual(self.read(self.host, key, DUCK), OWN | PINS)
        self.assertFalse(self.club.displays)

    def test_cancel_reinvite_and_block(self):
        self.start()
        key = self.share()
        self.act(self.guest, CANCEL, target=key)
        self.assertEqual(self.read(self.guest, key), OWN)
        self.assertEqual(self.read(self.host, key, LAST), OWN | PINS)
        other = self.share(LAST)
        self.assertNotEqual(key, other)
        self.assertEqual(self.read(self.guest, key, tap(1)), OWN)
        self.assertEqual(self.read(self.guest, other), VISITOR | LAST)
        self.act(self.host, BLOCK, target=self.guest)
        self.assertEqual(self.read(self.guest, other), OWN)
        self.assertEqual(self.read(self.host, other, LAST), OWN | PINS)

    def test_lost_host_restores_the_visitors_own_pins(self):
        self.start()
        with self.house.db:
            self.house.add_honor([self.guest], 4)
        key = self.invite()
        self.assertEqual(self.read(self.guest, key), OWN | (4 << 12))
        self.read(self.host, key, DUCK)
        self.assertEqual(self.read(self.guest, key), VISITOR | DUCK)
        self.club.leave(self.host)
        self.assertEqual(self.read(self.guest, key), OWN | (4 << 12))

    def test_inactive_or_hidden_residents_cut_off_the_view(self):
        self.start()
        key = self.share()
        self.assertEqual(self.read(self.host, key, LAST, flags=4), OWN | PINS)
        self.assertEqual(self.read(self.guest, key), OWN)
        self.read(self.host, key, DUCK)
        self.assertEqual(self.read(self.guest, key, flags=4), OWN)
        self.assertEqual(self.read(self.host, key, LAST), OWN | PINS)
        self.read(self.guest, key)
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.now.return_value += 1.5
        self.assertEqual(self.read(self.guest, key), OWN)
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.assertEqual(self.read(self.guest, key, zone=HIDDEN), OWN)
        self.assertEqual(self.read(self.host, key, DUCK), OWN | PINS)

    def test_legacy_heartbeat_cannot_refresh_an_old_display(self):
        self.start()
        key = self.share()
        self.now.return_value += 1.
        self.exchange(self.host, FITTING_QUERY)
        self.now.return_value += .5
        self.assertEqual(self.read(self.guest, key, tap(1)), VISITOR)
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.assertEqual(self.read(self.guest, key, tap(1)), VISITOR | DUCK)

    def test_pause_drops_display_and_note_before_republish(self):
        self.start()
        key = self.share()
        self.assertEqual(self.read(self.guest, key, tap(1)), VISITOR | DUCK | ring(1))
        self.exchange(self.host, FITTING_QUERY, flags=4)
        self.exchange(self.host, FITTING_QUERY)
        self.assertEqual(self.read(self.guest, key), VISITOR)
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.now.return_value += .8
        self.assertEqual(self.read(self.guest, key, tap(1)), VISITOR | DUCK)
        self.assertEqual(self.read(self.guest, key, tap(2)), VISITOR | DUCK | ring(2))
        self.club.leave(self.guest)
        self.assertFalse(self.club.displays)

    def test_open_house_never_shares_prizes(self):
        self.start(public=True)
        for seat in (self.host, self.guest):
            self.exchange(seat, zone=STREET, dial=0)
        home, *_ = self.exchange(
            self.host, ACTION.pack(INVITE, 0, 0, self.guest), zone=STREET, dial=0,
        )
        self.assertFalse(home[-1])
        self.assertEqual(self.read(self.host, 123, 0xFFF), OWN | PINS)
        self.assertEqual(self.read(self.guest, 123, tap(1)), OWN)
        self.assertFalse(self.club.displays)

    def test_guest_cannot_publish_toys_pins_or_a_rejected_tap(self):
        self.start()
        key = self.share()
        before = [self.house.stats(n) for n in (self.host, self.guest)]
        for value in (0xFFF, 0xFFFFFFFF, tap(1, 12), tap(2, 13), tap(3, 0)):
            self.assertEqual(self.read(self.guest, key, value), VISITOR | DUCK)
        self.assertEqual(self.read(self.host, key, tap(1)), HOST | DUCK)
        self.assertEqual(self.read(self.host, key, LAST), HOST | LAST)
        self.assertEqual(self.read(self.guest, key, tap(1, 12)), VISITOR | LAST)
        self.assertEqual([self.house.stats(n) for n in (self.host, self.guest)], before)
        self.assertEqual((self.house.honors(self.host), self.house.honors(self.guest)), (31, 0))

    def test_admire_reach_dedup_cooldown_and_packing(self):
        self.start()
        toys = DUCK | LAST
        key = self.share(toys)
        # Both positions are inside 4B, on either side of the 3 m shelf radius.
        self.assertEqual(self.read(self.guest, key, tap(1), z=-5.131), VISITOR | toys)
        self.assertEqual(self.read(self.guest, key, tap(1)), VISITOR | toys)
        self.assertEqual(self.read(self.guest, key, tap(2), z=-5.129), VISITOR | toys | ring(1))
        self.assertEqual(self.read(self.host, key, toys), HOST | toys | ring(1))
        self.assertEqual(self.read(self.guest, key, tap(2)), VISITOR | toys | ring(1))
        self.assertEqual(self.read(self.guest, key, tap(3, 12)), VISITOR | toys | ring(1))
        self.now.return_value += .75
        self.assertEqual(self.read(self.guest, key, tap(3, 12)), VISITOR | toys)
        self.assertEqual(self.read(self.guest, key, tap(4, 12)), VISITOR | toys | ring(2, 12))
        self.assertEqual(self.read(self.host, key, DUCK), HOST | DUCK)
        self.assertEqual(self.read(self.guest, key), VISITOR | DUCK)

    def test_gallery_preserves_both_scores_and_legacy_fittings(self):
        self.start()
        music = bytes(range(63, 31, -1))
        for n, seat in enumerate((self.host, self.guest)):
            self.act(seat, BUY, 5)
            self.act(seat, PLACE, 5)
            for beat in range(16):
                self.act(seat, PUNCH, beat, music[16*n + beat])
        key = self.share()
        for seat in (self.host, self.guest):
            self.act(seat, HARMONY, 1, key)
        self.read(self.guest, key, tap(1))
        for cmd, lead, tail in [
            (NONE, 0, 0),
            (FITTING_QUERY, 0x4B777777, 0),
            (query(key), 0x4B777777, VISITOR | DUCK | ring(1)),
        ]:
            _, layout, wall, notes = self.exchange(self.guest, cmd)
            self.assertEqual((layout, wall, notes), (lead, tail, music))
        self.assertEqual(self.exchange(self.guest, query(key), dial=ROOM)[1:], (0, 0, music))
