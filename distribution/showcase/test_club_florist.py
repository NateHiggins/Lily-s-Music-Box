"""Rooftop Gardens: test the florist wire, purses, trades and flat visibility."""

import hashlib
import hmac
from itertools import permutations
import struct
import tempfile
import unittest
from unittest.mock import patch

from club_house import (
    ACCEPT,
    ACTION,
    BLOCK,
    BUY,
    DETAIL,
    ENAMEL,
    FLAT,
    HARMONY,
    HOME,
    INVITE,
    NONE,
    PLACE,
    PUNCH,
)
from club_pool import CUE, FELT, IDLE
from orison_club import (
    CUT,
    FLORIST,
    HEADER,
    HIDDEN,
    JOIN,
    OBSERVE,
    ROOM,
    ROW,
    SHOW,
    SILENCE,
    TICKET,
    TOWER,
    TUNED,
    WORKSHOP,
    Club,
)


def deck(x, z):
    return (145.668 - z, 16.68, 129 + x)


def bunch(*stems):
    code = 0
    for stem in stems:
        code = code * 3 + stem + 1
    return code


ORDERS = {bunch(*p): p for p in permutations(range(3))}
BEDS = [deck(14 + i * 2.5, -7.25) for i in range(3)]
DESK = deck(20.7, -3.9)
FLAT_POS = (1.8, -73.8, -3.1)
UNDO, WRAP, TRADE, STOP = 3, 4, 5, 6


class Reply:
    def __init__(self, data):
        head = HEADER.unpack_from(data)
        self.visible, self.serial, self.tracks = head[2], head[5], head[8]
        self.draft, self.order, self.saved, _, self.wait, self.open, self.swaps = (
            struct.unpack_from("<BBBBHBB", self.tracks)
        )
        home = HOME.unpack_from(data, HEADER.size)
        self.rev, self.wallet, self.owned = home[:3]
        self.invitation = home[9]


class FloristTests(unittest.TestCase):
    def setUp(self):
        self.at = 0.0
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        for name, base in [("monotonic", 10), ("time", 12_000)]:
            clock = patch("orison_club.time." + name, lambda base=base: base + self.at)
            clock.start()
            self.addCleanup(clock.stop)
        self.restart()

    def restart(self):
        self.club = Club(self.folder.name)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a, self.b = self.join(1), self.join(2)

    def join(self, key):
        seat = self.club.join()
        secret = bytes([key]) * 32
        identity = hashlib.sha256(secret).digest()
        answer = (
            hmac.digest(secret, b"nonce", "sha256")
            if self.house.key(identity)
            else secret
        )
        self.house.register(seat, identity, answer, b"nonce")
        return seat

    def send(
        self,
        seat,
        command=NONE,
        *,
        zone=5,
        pos=DESK,
        flags=0,
        dial=FLORIST,
        cue=IDLE,
        ticket=OBSERVE,
    ):
        row = ROW.pack(dial, *pos, 0, zone, flags, 0, 255, 0, 0, 0, 0)
        packet = self.club.exchange(seat, row, command, cue, ticket)
        reply = Reply(packet)
        size = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(packet), size + ROW.size * reply.visible)
        return reply

    def press(self, seat, reply, key, **kwargs):
        kwargs.setdefault("pos", BEDS[key] if key < 3 else DESK)
        return self.send(seat, ACTION.pack(CUT, key, reply.rev, reply.serial), **kwargs)

    def fill(self, seat, stems=None):
        r = self.send(seat)
        self.assertTrue(r.serial)
        self.assertIn(r.order, ORDERS)
        self.assertEqual(r.draft, 0)
        if stems is None:
            stems = ORDERS[r.order]
        for i, key in enumerate(stems):
            before, r = r, self.press(seat, r, key)
            self.assertTrue(r.serial)
            self.assertNotEqual(r.serial, before.serial)
            self.assertEqual(r.draft, bunch(*stems[: i + 1]))
            self.assertEqual((r.wallet, r.saved), (before.wallet, before.saved))
        return r

    def test_jump_preserves_flowers_and_releases_the_desk(self):
        a = self.a
        full = self.press(a, self.fill(a), TRADE)
        air = (DESK[0], DESK[1] + 0.62, DESK[2])
        jump = self.press(a, full, WRAP, pos=air)
        self.assertEqual((jump.open, jump.draft, jump.saved), (0, full.draft, 0))
        self.assertEqual(self.press(a, jump, WRAP).saved, full.draft)

    def test_bed_reach_undo_and_desk_required(self):
        a = self.a
        q = self.send(a)
        for pos in (BEDS[2], DESK):
            q = self.press(a, q, 0, pos=pos)
            self.assertFalse(q.draft)
        q = self.press(a, self.send(a), 2)
        q = self.press(a, q, 1)
        q = self.press(a, q, UNDO, pos=BEDS[0])
        self.assertEqual(q.draft, bunch(2))
        for key in (WRAP, TRADE, 255):
            q = self.press(a, q, key)
            self.assertEqual((q.saved, q.wallet, q.open), (0, 4, 0))
        q = self.press(a, q, 2)
        q = self.press(a, q, 2)
        self.assertEqual(q.draft, 39)
        q = self.press(a, q, 1)
        self.assertEqual(q.draft, 39)
        for key in (WRAP, TRADE):
            q = self.press(a, q, key, pos=BEDS[2])
            self.assertEqual((q.saved, q.wallet, q.open), (0, 4, 0))
        r = self.press(a, q, WRAP)
        self.assertEqual((r.saved, r.draft, r.wallet, r.wait), (39, 0, 4, 0))

    def test_no_wrong_revision_foreign_ticket_or_replayed_cut(self):
        a = self.a
        q = self.send(a)
        for rev, ticket in (
            (q.rev + 1, q.serial),
            (q.rev, 0),
            (q.rev, self.send(self.b).serial),
        ):
            self.send(a, ACTION.pack(CUT, 1, rev, ticket), pos=BEDS[1])
            self.assertEqual(self.send(a).draft, 0)
        q = self.send(a)
        self.press(a, q, 1)
        self.press(a, q, 1)
        self.assertEqual(self.send(a).draft, bunch(1))

    def test_paid_order_replay_restart_and_personal_work_during_cooldown(self):
        a = self.a
        full = self.fill(a)
        result = self.press(a, full, WRAP)
        self.assertEqual(
            (result.saved, result.wallet, result.wait), (full.order, 5, 300)
        )
        self.assertIn(result.order, ORDERS)
        self.assertNotEqual(result.order, full.order)
        self.press(a, full, WRAP)
        self.assertEqual(self.send(a).wallet, 5)
        self.club.leave(a)
        returned = self.join(1)
        self.press(returned, full, WRAP)
        self.assertEqual(self.send(returned).wallet, 5)
        self.house.db.close()
        self.at = 87.25
        self.restart()
        a = self.a
        loaded = self.send(a)
        self.assertEqual(
            (loaded.saved, loaded.wallet, loaded.wait), (full.order, 5, 213)
        )
        self.assertEqual(loaded.order, result.order)
        self.assertEqual(self.send(self.b).saved, 0)
        changed = self.press(a, self.fill(a, (0, 0, 0)), WRAP)
        self.assertEqual((changed.saved, changed.wallet, changed.wait), (13, 5, 213))
        rewrap = self.press(a, self.fill(a), WRAP)
        self.assertEqual((rewrap.wallet, rewrap.wait), (5, 213))
        self.at = 300
        due = self.press(a, self.fill(a), WRAP)
        self.assertEqual((due.wallet, due.wait), (6, 300))

    def test_six_orders_cycle_independently_of_personal_designs(self):
        for code in ORDERS:
            r = self.fill(self.a)
            self.assertEqual((r.order, r.draft), (code, code))
            saved = self.press(self.a, r, WRAP)
            self.assertEqual((saved.saved, saved.wallet), (code, 5))
        self.assertEqual(saved.order, 18)
        second = self.press(self.b, self.fill(self.b), WRAP)
        self.assertEqual((second.saved, second.wallet), (18, 5))

    def test_invite_withdraws_open_trade_and_makes_old_ticket_inert(self):
        a, b = self.a, self.b
        offered = self.press(a, self.fill(a), TRADE)
        invitation = self.action(b, INVITE, target=a, dial=0).invitation
        self.assertTrue(invitation)
        self.assertFalse(self.press(a, offered, WRAP).serial)
        self.assertEqual(self.house.stats(a)[:2], (0, 4))
        self.action(a, BLOCK, target=b, dial=0)
        self.assertEqual(self.send(a).draft, 0)

    def test_purse_limit_does_not_prevent_saving(self):
        with self.house.db:
            self.house.db.execute("UPDATE resident SET pennies=240")
        r = self.press(self.a, self.fill(self.a), WRAP)
        self.assertEqual((r.wallet, r.wait), (240, 0))
        self.assertIn(r.saved, ORDERS)

    def test_no_other_transactions_and_no_ambiguous_dial(self):
        a = self.a
        unregistered = self.club.join()
        self.assertFalse(self.send(unregistered).serial)
        self.club.leave(unregistered)
        self.send(a, ACTION.pack(BUY, 0, 0, 0))
        self.assertEqual(self.house.stats(a)[:3], (0, 4, 0))
        for invalid in (
            dict(zone=0),
            dict(flags=4),
            dict(flags=8),
            dict(pos=deck(0, -3.9)),
            dict(pos=(DESK[0], 0, DESK[2])),
            dict(cue=CUE.pack(1, 2, 0, 0, 0, 0, 0)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
            dict(dial=FLORIST | 1),
            dict(dial=FLORIST | TOWER),
            dict(dial=FLORIST | ROOM),
            dict(dial=TUNED | ROOM),
        ):
            with self.subTest(**invalid):
                full = self.fill(a)
                self.press(a, full, WRAP, **invalid)
                self.press(a, full, WRAP)
                again = self.send(a)
                self.assertEqual((again.wallet, again.saved, again.draft), (4, 0, 0))

    def test_swap_only_changes_centres_until_wrap(self):
        a, b = self.a, self.b
        self.press(a, self.fill(a, (2, 2, 2)), WRAP)
        self.press(b, self.fill(b, (0, 0, 0)), WRAP)
        first = self.fill(a, (0, 0, 2))
        second = self.fill(b, (2, 2, 0))
        offered = self.press(a, first, TRADE)
        self.assertEqual((offered.open, offered.draft), (15, first.draft))
        self.assertEqual(self.send(b).draft, second.draft)
        self.press(b, second, TRADE)
        left, right = self.send(a), self.send(b)
        self.assertEqual((left.draft, left.saved, left.open), (bunch(0, 2, 2), 39, 0))
        self.assertEqual(
            (right.draft, right.saved, right.open), (bunch(2, 0, 0), 13, 0)
        )
        self.assertEqual((left.swaps, right.swaps), (1, 1))
        self.assertEqual((left.wallet, right.wallet), (4, 4))
        # An old desk packet cannot file an arrangement that changed during a trade.
        self.press(a, offered, WRAP)
        self.assertEqual(self.send(a).saved, 39)
        self.assertEqual(self.press(a, left, WRAP).saved, left.draft)
        self.assertEqual(self.send(b).saved, 13)

    def test_same_middle_waits_withdrawal_and_step_away_cancel(self):
        a, b = self.a, self.b
        first = self.fill(a, (0, 1, 0))
        second = self.fill(b, (2, 1, 2))
        offered = self.press(a, first, TRADE)
        other = self.press(b, second, TRADE)
        self.assertEqual((other.open, self.send(a).open), (15, 15))
        self.assertEqual((other.swaps, self.send(a).swaps), (0, 0))
        self.assertFalse(self.press(a, offered, STOP).open)
        left = self.send(b, pos=BEDS[1])
        self.assertEqual((left.open, left.draft), (0, second.draft))
        self.assertFalse(self.send(b).open)

    def test_consent_expires_despite_continuous_presence(self):
        a, b = self.a, self.b
        self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        for self.at in range(1, 15):
            self.assertEqual(self.send(a).open, 15 - self.at)
        self.at = 15
        second = self.fill(b, (2, 2, 2))
        self.assertEqual(self.press(b, second, TRADE).draft, 39)
        self.assertEqual(self.send(a).open, 0)
        self.assertEqual(self.send(a).draft, 13)

    def test_stop_crossing_deadline_cannot_reoffer(self):
        a, b = self.a, self.b
        last = self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        for self.at in range(1, 15):
            last = self.send(a)
        self.at = 15.01
        self.assertTrue(self.press(b, self.fill(b, (2, 2, 2)), TRADE).open)
        stopped = self.press(a, last, STOP)
        self.assertEqual((stopped.open, stopped.swaps, stopped.draft), (0, 0, 13))
        self.assertEqual(self.send(b).draft, 39)

    def test_new_wallet_revision_cannot_prevent_withdrawal(self):
        a, b = self.a, self.b
        last = self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        self.assertTrue(last.open)
        with self.house.db:
            self.house.db.execute(
                "UPDATE resident SET rev=rev+1,pennies=pennies+1 WHERE id=?",
                (self.house.people[a],),
            )
        stopped = self.press(a, last, STOP)
        self.assertEqual((stopped.open, stopped.wallet, stopped.draft), (0, 5, 13))
        self.assertTrue(self.press(b, self.fill(b, (2, 2, 2)), TRADE).open)
        self.assertEqual(self.send(a).draft, 13)

    def test_stale_offer_cannot_be_taken_before_owner_returns(self):
        a, b = self.a, self.b
        self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        self.at = 1.5
        other = self.press(b, self.fill(b, (2, 2, 2)), TRADE)
        self.assertEqual((other.open, other.draft, other.swaps), (15, 39, 0))
        self.assertEqual(self.send(a).draft, 0)

    def test_pause_departure_drop_and_block(self):
        a, b = self.a, self.b
        for cancel in (dict(flags=4), dict(zone=1), dict(dial=0)):
            self.press(a, self.fill(a, (0, 0, 0)), TRADE)
            self.send(a, **cancel)
            q = self.send(a)
            self.assertEqual((q.draft, q.open), (0, 0))
        self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        self.club.leave(a)
        a = self.join(1)
        self.assertEqual(self.send(a).draft, 0)
        self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        self.send(a, ACTION.pack(BLOCK, 0, 0, b))
        self.assertTrue(self.house.apart(a, b))
        self.assertEqual(self.send(a).draft, 0)
        self.press(a, self.fill(a, (0, 0, 0)), TRADE)
        self.press(b, self.fill(b, (2, 2, 2)), TRADE)
        self.assertEqual((self.send(a).draft, self.send(b).draft), (13, 39))
        c = self.join(3)
        self.press(c, self.fill(c, (1, 1, 1)), TRADE)
        self.assertEqual(self.send(c).swaps, 1)
        self.assertEqual(self.send(a).swaps + self.send(b).swaps, 1)

    def action(self, seat, op, item=0, target=0, **kwargs):
        return self.send(
            seat, ACTION.pack(op, item, self.house.stats(seat)[0], target), **kwargs
        )

    def test_4b_bouquet_needs_opt_in_preserves_plate_and_duet(self):
        a, b, c = self.a, self.b, self.join(3)
        flat = dict(zone=FLAT, pos=FLAT_POS, dial=ROOM | FLORIST)
        plain = dict(flat, dial=ROOM)
        for n, flower, design, note in [(a, 2, 512, 1), (b, 0, 19, 2)]:
            self.press(n, self.fill(n, (flower,) * 3), WRAP)
            self.action(
                n, ENAMEL, target=design, pos=(10.75, 0, 53.21), zone=3, dial=WORKSHOP
            )
            self.action(n, BUY, 5, dial=0)
            self.action(n, PLACE, 5, **plain)
            self.action(n, PUNCH, target=note, **plain)
            self.assertEqual(self.send(n, **plain).serial, 4 | design << 3)
            self.send(n, dial=0)
        ticket = self.action(a, INVITE, target=b, dial=0).invitation
        self.assertTrue(ticket)
        self.action(b, ACCEPT, target=ticket, dial=0)
        owner = 39 << 13 | 512 << 3
        guest = 13 << 13 | 19 << 3
        self.assertEqual(self.send(b, **flat).serial, guest | 4)
        self.assertEqual(self.send(c, **flat).serial, 4)
        self.send(a, **flat)
        shared = self.send(b, **flat)
        self.assertEqual(
            (shared.serial, shared.tracks), (owner | 4, b"\x01" + bytes(31))
        )
        self.assertEqual(self.send(b, **plain).serial, 512 << 3 | 4)
        self.action(a, HARMONY, 1, ticket, **plain)
        self.action(b, HARMONY, 1, ticket, **plain)
        both = self.send(b, **flat)
        self.assertEqual(
            (both.serial, both.tracks),
            (owner | 7, b"\x01" + bytes(15) + b"\x02" + bytes(15)),
        )
        self.send(a, flags=4, **flat)
        self.assertEqual(self.send(b, **flat).serial, guest | 4)
        self.send(a, **flat)
        # A brief pause suspends the shared room without ending the duet.
        self.assertEqual(self.send(b, **flat).serial, owner | 7)
        self.at += 1.5
        self.assertEqual(self.send(b, **flat).serial, guest | 4)
        self.send(a, **flat)
        self.assertEqual(self.send(b, **flat).serial, owner | 4)
        self.action(b, BLOCK, target=a, **plain)
        self.assertEqual(self.send(b, **flat).serial, guest | 4)
        self.assertEqual(self.send(c, zone=HIDDEN, dial=ROOM | FLORIST).tracks, SILENCE)
