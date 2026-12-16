"""Full WORN packets, two booths, a listener and an independent club clock."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import hmac
import tempfile
import unittest
from unittest.mock import patch

from club_house import (
    ACTION,
    ARCADE,
    BLOCK,
    COLLECT,
    CONSIGN,
    DETAIL,
    HOME,
    NONE,
    STREET,
    WITHDRAW,
)
from club_pool import CUE, FELT, IDLE
from orison_club import (
    Club,
    HEADER,
    HIDDEN,
    JINGLE,
    JOIN,
    OBSERVE,
    REQUEST,
    ROOM,
    ROW,
    SHOW,
    SILENCE,
    SLOT,
    SONGPOST,
    STUDIO,
    STUDIO_SLOT,
    TICKET,
    TUNED,
)


BOOTH = (20, 0, 42)
WORN = TUNED | ROOM
TUNE = 7 | (1 << 21)
OTHER = 6 | (2 << 18)


class StudioTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.at = 0
        clock = patch("orison_club.time.monotonic", lambda: 100 + self.at)
        clock.start()
        self.addCleanup(clock.stop)
        self.club = Club(folder.name)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a, self.b, self.c = [self.join(i) for i in range(1, 4)]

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
        dial=WORN,
        *,
        zone=ARCADE,
        pos=BOOTH,
        flags=0,
        command=NONE,
        cue=IDLE,
        ticket=OBSERVE,
    ):
        row = ROW.pack(dial, *pos, 0, zone, flags, 63, 255, 0, 0, 0, 0)
        packet = self.club.exchange(seat, row, command, cue, ticket)
        header = HEADER.unpack_from(packet)
        size = HEADER.size + HOME.size + DETAIL.size + FELT.size + SHOW.size
        self.assertEqual(len(packet), size + ROW.size * header[2])
        return header

    def trade(self, seat, op=CONSIGN, target=TUNE):
        pos = (-161, -2, 175) if op == COLLECT else (-33, -0.18, 43)
        action = ACTION.pack(op, 0, self.house.stats(seat)[0], target)
        self.send(seat, SONGPOST, zone=STREET, pos=pos, command=action)
        return self.house.db.execute(
            "SELECT listing FROM songpost WHERE seller=?", (self.house.people[seat],)
        ).fetchone()

    def monitor(self, seat, op=0, slot=None, **kwargs):
        mark = int(self.at // SLOT) if slot is None else slot
        header = self.send(seat, STUDIO | ((mark & STUDIO_SLOT) << 2) | op, **kwargs)
        self.assertEqual(header[8], SILENCE)
        return header[5] >> 24, header[5] & 0xFFFFFF

    def queue(self):
        self.at = 31.5
        (listing,) = self.trade(self.a)
        self.assertEqual(self.monitor(self.a), (1, TUNE))
        self.assertEqual(self.monitor(self.a, 1), (2, TUNE))
        return listing

    def test_clock_disc_freeze_requests_and_legacy_listeners(self):
        a, b, c = self.a, self.b, self.c
        old, new = bytes([17]) * 32, bytes([22]) * 32
        self.club.discs[0] = (1, old)
        self.club.discs[1] = (5, new)
        self.queue()
        before = self.house.stats(a)
        self.assertEqual(
            self.send(b, WORN | REQUEST, zone=1)[9:], (0, 1, 0, 2, 1, 1, old)
        )
        self.at = 32
        self.assertEqual(
            self.send(b, WORN | REQUEST, zone=1)[9:],
            (1, TUNE, JINGLE, 2, 0, 0, SILENCE),
        )
        self.assertEqual(self.send(c, TUNED)[9:], (1, 5, 1, 3, 0, 0, new))
        self.assertEqual(self.monitor(a), (4, TUNE))
        self.club.discs[1] = (6, old)
        self.at = 35.999
        self.assertEqual(
            self.send(b, WORN | REQUEST | 1, zone=1)[9:],
            (1, TUNE, JINGLE, 1, 1, 1, SILENCE),
        )
        self.at = 36
        self.assertEqual(
            self.send(b, WORN | REQUEST | 1, zone=1)[9:], (1, 5, 1, 1, 1, 1, new)
        )
        self.assertEqual(self.monitor(a), (5, TUNE))
        self.assertEqual(self.house.stats(a), before)

    def test_explicit_consent_and_slot_wrap(self):
        a = self.a
        self.assertEqual(self.monitor(a, 1), (0, 0))
        self.trade(a)
        self.assertEqual(self.monitor(a, 1), (1, TUNE))
        self.monitor(a)
        self.at = (STUDIO_SLOT + 1) * SLOT + 30.75
        self.assertEqual(self.monitor(a, 1), (1, TUNE))
        self.monitor(a)
        self.assertEqual(self.monitor(a, 1, slot=STUDIO_SLOT), (1, TUNE))
        self.monitor(a)
        self.assertEqual(self.monitor(a, 1), (2, TUNE))
        self.assertEqual(self.monitor(a, 2, slot=STUDIO_SLOT), (2, TUNE))
        self.assertEqual(self.monitor(a, 2), (1, TUNE))
        self.assertEqual(self.monitor(a, 1), (1, TUNE))
        self.monitor(a)
        self.assertEqual(self.monitor(a, 1), (2, TUNE))
        self.at += 1.25
        self.assertEqual(self.send(self.b)[11], JINGLE)

    def test_two_makers_race_for_one_slot(self):
        self.at = 31.25
        for maker, tune in [(self.a, TUNE), (self.b, OTHER)]:
            self.trade(maker, target=tune)
            self.monitor(maker)
        with ThreadPoolExecutor(2) as pool:
            replies = list(pool.map(lambda n: self.monitor(n, 1), (self.a, self.b)))
        self.assertEqual(sorted(state for state, _ in replies), [2, 3])
        expected = dict(replies)[2]
        self.at = 32
        self.assertEqual(self.send(self.c)[10:12], (expected, JINGLE))

    def test_no_queue_from_invalid_or_paused_console(self):
        a = self.a
        self.trade(a)
        for bad in [
            dict(zone=STREET),
            dict(zone=HIDDEN),
            dict(flags=4),
            dict(pos=(20, 0, 39)),
            dict(pos=(20, 0.7, 42)),
            dict(pos=(22.7, 0, 42)),
            dict(pos=(17.3, 0, 42)),
            dict(pos=(20, -1, 42)),
            dict(pos=(20, 0, 43.9)),
        ]:
            self.monitor(a)
            self.assertEqual(self.monitor(a, 1, **bad), (0, 0))
        self.monitor(a)
        self.assertEqual(self.monitor(a, 3), (0, 0))
        self.monitor(a)
        self.send(a, STUDIO | 1 | TUNED, flags=8)
        self.assertEqual(self.monitor(a), (1, TUNE))
        for good in [(17.4, -0.35, 40.42), (22.65, 0.65, 43.82)]:
            self.assertEqual(self.monitor(a, pos=good), (1, TUNE))

    def test_mixed_commands_cannot_cue_or_make_a_disc(self):
        a = self.a
        self.trade(a)
        for bad in [
            dict(command=ACTION.pack(CONSIGN, 0, 1, OTHER)),
            dict(command=ACTION.pack(BLOCK, 0, 0, self.b)),
            dict(cue=CUE.pack(1, self.b, 0, 0, 0, 0, 0)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
        ]:
            self.monitor(a)
            self.assertEqual(self.monitor(a, 1, flags=8, **bad), (1, TUNE))
            self.assertNotIn(a, self.club.offers)
            self.assertEqual(self.club.rows[a][7], 0)

    def test_timeout_and_late_renewal(self):
        self.queue()
        self.at = 33
        self.assertEqual(self.monitor(self.a), (1, TUNE))
        self.assertEqual(self.send(self.b)[11], HIDDEN)
        self.monitor(self.a, 1)
        self.at = 64
        self.assertEqual(self.send(self.b)[11], HIDDEN)

    def test_pause_or_departure_withdraws_before_start(self):
        a = self.a
        self.queue()
        for invalid in [dict(flags=4), dict(zone=STREET), dict(pos=(30, 0, 42))]:
            self.assertEqual(self.monitor(a, **invalid), (0, 0))
            self.assertEqual(self.monitor(a), (1, TUNE))
            self.assertEqual(self.monitor(a, 1), (2, TUNE))
        self.send(a)
        self.at = 32
        self.assertEqual(self.send(self.b)[11], HIDDEN)

    def test_departure_after_start_and_disconnect_rest(self):
        self.queue()
        self.at = 32
        self.assertEqual(self.send(self.b)[11], JINGLE)
        self.send(self.a, 0, zone=STREET)
        self.assertEqual(self.send(self.b)[11], JINGLE)
        self.club.leave(self.a)
        a = self.join(1)
        self.assertEqual(self.send(self.b)[11], HIDDEN)
        self.assertEqual(self.monitor(a), (5, TUNE))
        self.assertEqual(self.monitor(a, 1), (5, TUNE))
        self.at = 64
        self.assertEqual(self.monitor(a), (1, TUNE))
        self.assertEqual(self.monitor(a, 1), (2, TUNE))

    def test_disconnect_before_start_requires_new_consent(self):
        self.queue()
        self.club.leave(self.a)
        a = self.join(1)
        self.assertEqual(self.monitor(a, 1), (1, TUNE))
        self.at = 32
        self.assertEqual(self.send(self.b)[11], HIDDEN)

    def test_block_immediately_filters_both_ways(self):
        a, b, c = self.a, self.b, self.c
        self.queue()
        self.at = 32
        self.assertEqual(self.send(b, command=ACTION.pack(BLOCK, 0, 0, a))[11], HIDDEN)
        self.assertEqual(self.send(c)[11], JINGLE)
        self.send(a, STUDIO | 4, command=ACTION.pack(BLOCK, 0, 0, c))
        self.assertEqual(self.send(c)[11], HIDDEN)
        self.club.leave(b)
        self.assertEqual(self.send(self.join(2))[11], HIDDEN)

    def test_withdraw_and_refile_identical_tune_does_not_restore_consent(self):
        listing = self.queue()
        self.assertIsNone(self.trade(self.a, WITHDRAW, listing))
        self.assertNotEqual(self.trade(self.a), (listing,))
        self.at = 32
        self.assertEqual(self.send(self.b)[11], HIDDEN)

    def test_sale_at_boundary_cancels_without_consuming_new_owner_tune(self):
        listing = self.queue()
        self.at = 32
        self.trade(self.b, COLLECT, listing)
        self.assertEqual(self.house.keepsake(self.house.people[self.b]), TUNE)
        self.assertEqual(self.send(self.c)[11], HIDDEN)
        self.assertEqual(self.monitor(self.b, 1), (0, 0))
        self.assertEqual(self.monitor(self.a), (0, 0))

    def test_sale_during_playback_stops_station_id(self):
        listing = self.queue()
        self.at = 32
        self.assertEqual(self.send(self.c)[11], JINGLE)
        self.trade(self.b, COLLECT, listing)
        self.assertEqual(self.send(self.c)[11], HIDDEN)

    def test_tune_not_sent_to_other_dials_or_private_room(self):
        self.queue()
        self.at = 32
        for zone, dial, flags in [
            (ARCADE, 0, 0),
            (ARCADE, TUNED, 0),
            (HIDDEN, WORN, 0),
            (ARCADE, WORN, 4),
            (ARCADE, STUDIO | 3, 0),
            (7, WORN, 0),
        ]:
            pos = (0, -127, 0) if zone == 7 else BOOTH
            self.assertEqual(
                self.send(self.b, dial, zone=zone, pos=pos, flags=flags)[11], HIDDEN
            )
        self.assertEqual(self.send(self.b, STUDIO | 4)[10:12], (TUNE, JINGLE))
        self.assertEqual(self.send(self.b, STUDIO | 4)[5], 0)
