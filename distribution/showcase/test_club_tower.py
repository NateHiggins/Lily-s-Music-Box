"""Broadcast Tower operators and WORN listeners on the unchanged club wire."""

import hashlib
import hmac
import struct
import tempfile
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, BUY, DETAIL, HOME, INVITE, NONE
from club_pool import CUE, FELT, IDLE
from orison_club import (
    Club,
    ECHO,
    HEADER,
    JINGLE,
    JOIN,
    OBSERVE,
    REQUEST,
    ROOM,
    ROW,
    SHOW,
    SILENCE,
    STUDIO,
    TICKET,
    TOWER,
    TUNED,
)

DESK = (154.6, 16.68, 129)
WORN = TUNED | ROOM


class Reply:
    def __init__(self, packet):
        self.head = HEADER.unpack_from(packet)
        self.rev, self.wallet = HOME.unpack_from(packet, HEADER.size)[:2]
        self.ticket = self.head[5]
        self.phrase, self.progress, self.result, self.wait, self.start, self.tune = (
            struct.unpack("<4sBBHdI12x", self.head[8])
        )


class TowerTests(unittest.TestCase):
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
        dial=TOWER,
        cue=IDLE,
        ticket=OBSERVE,
    ):
        row = ROW.pack(dial, *pos, 0, zone, flags, 63, 255, 0, 0, 0, 0)
        packet = self.club.exchange(seat, row, command, cue, ticket)
        loaded = Reply(packet)
        size = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(packet), size + ROW.size * loaded.head[2])
        return loaded

    def press(self, seat, reply, key, **kwargs):
        return self.send(
            seat, ACTION.pack(ECHO, key, reply.rev, reply.ticket), **kwargs
        )

    def answer(self, seat):
        r = self.send(seat)
        self.assertTrue(r.ticket)
        self.assertEqual(r.progress, 0)
        self.assertTrue(all(i < 4 for i in r.phrase))
        self.assertTrue(all(a != b for a, b in zip(r.phrase, r.phrase[1:])))
        for i, key in enumerate(r.phrase, 1):
            prev, r = r, self.press(seat, r, key)
            self.assertNotEqual(prev.ticket, r.ticket)
            self.assertEqual((r.progress, r.result), (i, 1))
        return r

    def test_wrong_key_and_single_use(self):
        a = self.a
        q = self.send(a)
        for seat in (a, self.b):
            bad = self.send(seat, ACTION.pack(ECHO, q.phrase[0], q.rev, 0))
            self.assertEqual((bad.progress, bad.result), (0, 6))
        bad = self.send(a, ACTION.pack(ECHO, q.phrase[0], q.rev + 1, q.ticket))
        self.assertEqual((bad.progress, bad.result), (0, 6))
        r = self.press(a, q, q.phrase[0])
        self.assertEqual(r.progress, 1)
        stale = self.press(a, q, q.phrase[1])
        self.assertEqual((stale.ticket, stale.progress, stale.result), (r.ticket, 1, 6))
        wrong = self.press(a, r, (q.phrase[1] + 1) % 4)
        self.assertEqual((wrong.progress, wrong.result), (0, 2))
        self.assertEqual(self.press(a, wrong, 4).result, 6)
        self.assertEqual(self.send(a).wallet, 4)
        self.assertIsNone(self.club.tower.booking)

    def test_paid_once_after_lost_reply_restart_and_rehearsal(self):
        a = self.a
        q = self.answer(a)
        r = self.press(a, q, 4)
        self.assertEqual((r.result, r.rev, r.wallet, r.wait), (3, 1, 5, 300))
        self.assertNotEqual(r.phrase, q.phrase)
        self.assertEqual(self.press(a, q, 4).result, 6)
        self.club.leave(a)
        self.assertIsNone(self.club.tower.booking)
        a = self.join(1)
        self.assertEqual(self.press(a, q, 4).result, 6)
        self.club.leave(a)
        self.house.db.close()
        self.at = 87.25
        self.restart()
        a = self.a
        replay = self.press(a, self.answer(a), 4)
        self.assertEqual(
            (replay.wallet, replay.rev, replay.result, replay.wait), (5, 1, 4, 213)
        )
        self.at = 300
        due = self.press(a, self.answer(a), 4)
        self.assertEqual((due.wallet, due.result), (6, 3))

    def test_wallet_cap_keeps_room_for_royalties(self):
        with self.house.db:
            self.house.db.execute("UPDATE resident SET pennies=240")
        r = self.press(self.a, self.answer(self.a), 4)
        self.assertEqual((r.wallet, r.rev, r.result, r.wait), (240, 0, 4, 0))

    def test_desk_and_one_action_only(self):
        a = self.a
        draft = self.club.join()
        self.assertFalse(self.send(draft).ticket)
        self.club.leave(draft)
        for invalid in (
            dict(zone=0),
            dict(flags=4),
            dict(flags=8),
            dict(pos=(152.79, 16.68, 129)),
            dict(pos=(155.96, 16.68, 129)),
            dict(pos=(154.6, 16.39, 129)),
            dict(pos=(154.6, 17.14, 129)),
            dict(pos=(154.6, 16.68, 126.39)),
            dict(pos=(154.6, 16.68, 131.61)),
            dict(cue=CUE.pack(1, 2, 0, 0, 0, 0, 0)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
            dict(dial=TOWER | 1),
            dict(dial=STUDIO | TOWER),
            dict(dial=WORN),
        ):
            with self.subTest(**invalid):
                done = self.answer(a)
                self.press(a, done, 4, **invalid)
                bad = self.press(a, done, 4)
                self.assertEqual((bad.ticket, bad.result, bad.wallet), (0, 6, 4))
                self.assertIsNone(self.club.tower.booking)
        self.send(a, ACTION.pack(BUY, 0, 0, 0))
        self.assertEqual(self.house.stats(a)[:3], (0, 4, 0))

    def test_timeout_block_and_pending_invitation(self):
        a, b = self.a, self.b
        old = self.answer(a)
        self.at += 1.5
        self.assertEqual(self.press(a, old, 4).result, 6)
        old = self.answer(a)
        self.send(b, ACTION.pack(INVITE, 0, 0, a), dial=0)
        self.assertIn(a, self.house.pending)
        self.assertFalse(self.press(a, old, 4).ticket)
        self.send(b, ACTION.pack(BLOCK, 0, 0, a))
        old = self.answer(a)
        self.send(a, ACTION.pack(BLOCK, 0, 0, b))
        self.assertFalse(self.press(a, old, 4).ticket)
        self.assertEqual(self.house.stats(a)[:2], (0, 4))

    def test_collision_keeps_second_completed_answer(self):
        a, b = self.a, self.b
        q, p = self.answer(a), self.answer(b)
        first = self.press(a, q, 4)
        hold = self.press(b, p, 4)
        self.assertEqual((hold.wallet, hold.progress, hold.result), (4, 4, 5))
        self.assertEqual(hold.tune, first.tune)
        for i in range(1, 9):
            self.at = i
            hold = self.send(b)
        second = self.press(b, hold, 4)
        self.assertEqual((second.wallet, second.start, second.result), (5, 12, 3))

    def test_worn_duck_preserves_disc_vote_and_arcade_studio(self):
        a, b = self.a, self.b
        c = self.join(3)
        disc = bytes([81]) * 32
        self.club.discs[5] = (19, disc)
        self.at = 27.7
        q = self.answer(a)
        r = self.press(a, q, 4)
        self.assertEqual(r.start, 36)  # 28 too close, 32 belongs to Radio Service.
        self.assertEqual(
            [(r.tune >> (3 * i)) & 7 for i in range(8)],
            [n for p in q.phrase for n in (2 * p + 1, 0)],
        )
        self.at = 35.999
        self.assertNotEqual(self.send(b, dial=WORN).head[11], JINGLE)
        self.at = 36
        on = self.send(b, dial=WORN | REQUEST | 1)
        self.assertEqual(on.head[13:15], (5, 1))
        self.assertEqual(on.head[10:12], (r.tune, JINGLE))
        self.assertEqual(on.head[15], SILENCE)
        for opts in (dict(dial=TUNED), dict(dial=WORN, flags=4), dict(dial=0)):
            self.assertNotEqual(self.send(b, **opts).head[11], JINGLE)
        blocked = self.send(c, ACTION.pack(BLOCK, 0, 0, a), dial=WORN)
        self.assertNotEqual(blocked.head[11], JINGLE)
        self.assertEqual(self.send(c).tune, 0)
        self.assertEqual(self.send(b, dial=WORN).head[11], JINGLE)
        self.at = 40
        end = self.send(b, dial=WORN)
        self.assertEqual(end.head[10:12], (19, 5))
        self.assertEqual(end.head[15], disc)
        self.assertEqual(self.club.discs[5], (19, disc))

    def test_blocking_clears_own_attempt_without_disrupting_other_operator(self):
        a, b = self.a, self.b
        first, second = self.answer(a), self.answer(b)
        self.send(a, ACTION.pack(BLOCK, 0, 0, b))
        self.assertFalse(self.press(a, first, 4).ticket)
        self.assertEqual(self.press(b, second, 4).result, 3)
        self.at = 4
        self.assertNotEqual(self.send(a, dial=WORN).head[11], JINGLE)
