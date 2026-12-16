"""The host only accepts a safety slip for a recent, visible seat."""

import hashlib
import hmac
import tempfile
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, FILE_REPORT, FLAT, HOME, NONE, RESTORE
from club_pool import BAR, IDLE
from orison_club import (
    BATHS,
    HEADER,
    HIDDEN,
    JOIN,
    OBSERVE,
    ROOM,
    ROW,
    TICKET,
    TURN,
    Club,
)


def slip(target=2, reason=1, reserved=0):
    return ACTION.pack(FILE_REPORT, reason, reserved, target)


class Encounters(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.elapsed = 0.0
        ticker = patch("orison_club.time.monotonic", lambda: 100 + self.elapsed)
        ticker.start()
        self.addCleanup(ticker.stop)
        self.club = Club(tmp.name)
        self.house = self.club.house
        self.addCleanup(self.house.db.close)
        self.a, self.b = self.join(), self.join()

    def join(self):
        seat = self.club.join()
        key = seat.to_bytes(32, "little")
        self.house.register(seat, hashlib.sha256(key).digest(), key, b"")
        return seat

    def step(
        self, seat, command=NONE, zone=0, x=0.0, y=0.0, z=0.0, dial=0, ticket=OBSERVE
    ):
        row = ROW.pack(dial, x, y, z, 0, zone, 0, 255, 0, 0, 0, 0, 0)
        packet = self.club.exchange(seat, row, command, IDLE, ticket)
        count = HEADER.unpack_from(packet)[2]
        self.visible = {
            n[0] for n in ROW.iter_unpack(packet[len(packet) - count * ROW.size :])
        }
        return HOME.unpack_from(packet, HEADER.size)[5]

    def cases(self):
        return self.house.db.execute(
            "SELECT reason,venue,source_seat,target_seat FROM desk_case ORDER BY number"
        ).fetchall()

    def meet(self):
        self.step(self.b)
        self.step(self.a)
        self.assertEqual(self.visible, {self.a, self.b})

    def test_wire_rejects_self_missing_target_category_and_reserved_fields(self):
        self.meet()
        for invalid in [
            slip(0),
            slip(1),
            slip(reason=0),
            slip(reason=5),
            slip(reserved=1),
        ]:
            self.assertEqual(self.step(self.a, invalid), 34)
        self.assertEqual(self.step(self.a, slip(999)), 33)
        self.assertFalse(self.cases())
        self.assertFalse(self.house.apart(self.a, self.b))

    def test_zone_distance_and_hidden_room_exclusions(self):
        for where, x, mine in [(HIDDEN, 0, 0), (FLAT, 0, FLAT), (1, 0, 0), (0, 58, 0)]:
            self.step(self.b, zone=where, x=x)
            self.step(self.a, zone=mine)
            self.assertNotIn(self.b, self.visible)
            self.assertEqual(self.step(self.a, slip(), zone=mine), 33)
        self.assertFalse(self.cases())

    def test_first_unseen_packet_does_not_create_its_own_evidence(self):
        self.step(self.b, x=57.9)
        self.assertEqual(self.step(self.a, slip()), 33)
        self.assertIn(self.b, self.visible)
        self.assertEqual(self.step(self.a, slip()), 30)
        self.assertNotIn(self.b, self.visible)

    def test_expire_exactly_ninety_seconds_after_last_contact(self):
        self.meet()
        self.club.leave(self.b)
        self.elapsed = 90
        self.assertEqual(self.step(self.a, slip()), 33)
        self.assertNotIn(self.b, self.house.recent[self.a])
        self.assertFalse(self.cases())

    def test_last_encounter_venue_survives_scene_cut(self):
        self.meet()
        self.step(self.b, zone=BAR)
        self.step(self.a, zone=BAR)
        self.elapsed = 89.99
        self.assertEqual(self.step(self.a, slip(reason=4), zone=HIDDEN), 30)
        self.assertEqual(self.cases(), [(4, BAR, 1, 2)])
        self.assertEqual(self.step(self.a, slip()), 31)
        self.elapsed = 90
        self.assertEqual(self.step(self.a, slip()), 33)

    def test_departure_clears_reporters_recent_history(self):
        self.meet()
        self.club.leave(self.a)
        self.assertNotIn(self.a, self.house.recent)
        with self.assertRaises(ValueError):
            self.step(self.a, slip())
        returning = self.club.join()
        key = self.a.to_bytes(32, "little")
        self.house.register(
            returning,
            hashlib.sha256(key).digest(),
            hmac.digest(key, b"n", "sha256"),
            b"n",
        )
        self.assertEqual(self.step(returning, slip()), 33)
        self.assertFalse(self.cases())

    def test_mutual_blocks_remain_independent_and_deduplicated(self):
        self.meet()
        self.assertEqual(self.step(self.b, ACTION.pack(BLOCK, 0, 0, self.a)), 9)
        self.assertEqual(self.step(self.a, slip()), 30)
        first = self.house.latest_block(self.a)
        self.assertGreater(first, 0)
        self.assertEqual(self.step(self.a, slip(reason=3)), 31)
        self.assertEqual(first, self.house.latest_block(self.a))
        self.assertEqual(self.cases(), [(1, 0, 1, 2)])
        undo = ACTION.pack(RESTORE, 0, 0, self.house.latest_block(self.b))
        self.assertEqual(self.step(self.b, undo), 10)
        self.assertNotIn(self.a, self.visible)

    def test_limit_still_blocks_but_never_auto_suspends(self):
        for n in range(6):
            target = self.b if n == 0 else self.join()
            self.step(target)
            self.step(self.a)
            self.assertEqual(self.step(self.a, slip(target)), 30 if n < 5 else 32)
            self.assertTrue(self.house.apart(self.a, target))
        self.assertEqual(len(self.cases()), 5)
        self.assertEqual(len(self.club.rows), 7)

    def test_scheduled_concert_keeps_both_players_but_separates_them(self):
        invite = TICKET.pack(JOIN, 11, 0, 0x80000001)
        self.step(self.a, zone=BAR, ticket=invite)
        self.step(self.b, zone=BAR, ticket=invite)
        self.step(self.a, zone=BAR, ticket=invite)
        self.assertIn(self.b, self.visible)
        self.assertEqual(self.step(self.a, slip(), zone=BAR, ticket=invite), 30)
        self.assertNotIn(self.b, self.visible)
        self.assertEqual(set(self.club.shows[0x80000001].members), {self.a, self.b})

    def test_report_cancels_pair_immediately_at_shared_dial(self):
        bath = dict(zone=5, x=150.0, y=21.0, z=102.6, dial=BATHS)
        self.step(self.a, **bath)
        self.step(self.b, **bath)
        for seat in [self.a, self.b]:
            ring = ACTION.pack(TURN, 2, 0, self.club.baths.tickets[seat])
            self.step(seat, ring, **bath)
        self.assertEqual(self.club.baths.active[self.a].team, [self.a, self.b])
        self.assertEqual(self.step(self.a, slip(), **bath), 30)
        self.assertFalse(self.club.baths.active)
        self.assertEqual(self.cases(), [(1, 5, 1, 2)])

    def test_blocked_household_cannot_be_reported_without_new_encounter(self):
        self.step(self.a, ACTION.pack(BLOCK, 0, 0, self.b))
        self.step(self.b)
        self.step(self.a)
        self.assertNotIn(self.b, self.visible)
        self.assertEqual(self.step(self.a, slip()), 33)
        self.assertFalse(self.cases())

    def test_report_at_private_gramophone_uses_previous_public_meeting(self):
        self.meet()
        self.assertEqual(
            self.step(self.a, slip(), zone=HIDDEN, dial=ROOM | (1 << 22)), 30
        )
        self.assertEqual(self.cases(), [(1, 0, 1, 2)])

    def test_only_last_sixty_four_distinct_session_seats_are_kept(self):
        self.meet()
        for _ in range(66):
            seat = self.join()
            self.step(seat)
            self.step(self.a)
            self.club.leave(seat)
        self.assertEqual(len(self.house.recent[self.a]), 64)
        self.assertIn(self.b, self.house.recent[self.a])
        self.assertNotIn(3, self.house.recent[self.a])
        self.assertEqual(self.step(self.a, slip(3)), 33)
