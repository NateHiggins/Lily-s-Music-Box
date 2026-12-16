"""Black-box pressing checks through the club packet and on-disk households."""

import hashlib
import hmac
import struct
import tempfile
import unittest
from typing import NamedTuple
from unittest.mock import patch

from club_house import (
    ACCEPT,
    ACTION,
    BLOCK,
    BUY,
    CANCEL,
    DETAIL,
    FLAT,
    HOME,
    INVITE,
    LIFT_NEEDLE,
    PITCH,
    PLACE,
    PLAY_SIDE,
    PUNCH,
)
from club_pool import CUE, FELT, IDLE
from orison_club import (
    HEADER,
    HIDDEN,
    JOIN,
    OBSERVE,
    PRESSINGS,
    ROOM,
    ROW,
    SHOW,
    SILENCE,
    SONGPOST,
    STREET,
    TICKET,
    TUNED,
    Club,
)

DIAL = ROOM | PRESSINGS
VALID = 1 << 30
SOFA = (1.85, -73.8, -3.15)


class Reply(NamedTuple):
    rev: int
    coins: int
    status: int
    ticket: int
    card: int
    score: bytes


class PressingTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = temp.name
        self.now = 100.0
        clock = patch("orison_club.time.monotonic", lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        self.club = Club(self.path)
        self.addCleanup(lambda: self.club.house.db.close())
        self.a, self.b, self.c = [self.join(i) for i in (1, 2, 3)]

    def join(self, n):
        seat = self.club.join()
        key = bytes([n]) * 32
        ident = hashlib.sha256(key).digest()
        nonce = b"pressing test"
        house = self.club.house
        proof = hmac.digest(key, nonce, "sha256") if house.key(ident) else key
        house.register(seat, ident, proof, nonce)
        return seat

    def send(
        self,
        seat,
        op=0,
        item=0,
        target=0,
        *,
        rev=None,
        dial=DIAL,
        zone=FLAT,
        pos=SOFA,
        flags=0,
        notes=0,
        cue=IDLE,
        ticket=OBSERVE,
    ):
        if rev is None:
            rev = self.club.house.stats(seat)[0]
        raw = ROW.pack(dial, *pos, 0.0, zone, flags, notes, 255, 0, 0, 0, 0)
        data = self.club.exchange(
            seat, raw, ACTION.pack(op, item, rev, target), cue, ticket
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

    def assert_side(self, reply, mask, venue=-1, serial=0, score=SILENCE):
        flags = VALID | mask | ((venue + 1) << 7) | ((serial & 65535) << 10)
        self.assertEqual((reply.card, reply.score), (flags, score))

    def assert_private(self, reply):
        self.assertFalse(reply.card & VALID)
        self.assertEqual(reply.score, SILENCE)

    def session(self, players, venue, seed=1, *, dial=0, op=0):
        """Hold distinct parts for two seconds, from first beat to last heartbeat."""
        score = bytearray(32)
        for tick in range(9):
            for seat in players:
                part = seat % 4
                notes = (seed + seat) & 255
                score[part * 8 + (seat - 1) % 8] |= notes
                self.send(
                    seat, op, zone=venue, dial=dial, flags=8 | (part << 4), notes=notes
                )
            self.now += 0.25
        return bytes(score)

    def cut(self, players, venue, seed=1):
        for seat in players:
            self.send(seat, zone=venue, dial=0)
        score = self.session(players, venue, seed)
        # Confirm a real venue file changed. The public record may later be replaced.
        serial, saved = self.club.read_disc(self.club.file(venue))
        self.assertEqual(saved, score)
        return serial, score

    def agree(self, op):
        # The default location is the private apartment sofa, 73.8 m below grade.
        pavement = dict(zone=STREET, dial=0, pos=(0., .02, 0.))
        for n in (self.a, self.b):
            self.send(n, **pavement)
        invitation = self.send(self.a, op, target=self.b, **pavement)
        self.assertEqual(invitation.status, 1)
        self.assertTrue(invitation.ticket)
        acceptance = self.send(
            self.b, ACCEPT, target=invitation.ticket, **pavement
        )
        self.assertEqual(acceptance.status, 1)
        return invitation.ticket

    def test_seven_slots_follow_keys_not_seats(self):
        a, b, c = self.a, self.b, self.c
        sides = [self.cut([a, b], zone, 10 + zone) for zone in range(7)]
        self.assert_side(self.send(c), 0)
        for seat in (a, b):
            reply = self.send(seat)
            self.assertEqual((reply.coins, reply.rev), (18, 7))
            self.assert_side(reply, 127)
            for zone, side in enumerate(sides):
                reply = self.send(seat, PLAY_SIDE, zone)
                self.assertEqual(reply.status, 1)
                self.assert_side(reply, 127, zone, *side)
        self.assertEqual(self.send(b, LIFT_NEEDLE).status, 1)
        self.club.house.db.close()
        self.club = Club(self.path)
        c, b, a = [self.join(i) for i in (3, 2, 1)]
        self.assert_side(self.send(c), 0)
        self.assert_side(self.send(b), 127)
        self.assert_side(self.send(a), 127, 6, *sides[6])
        self.assertEqual(self.send(a).coins, 18)
        self.assert_side(self.send(b, PLAY_SIDE, 3), 127, 3, *sides[3])

    def test_overwriting_public_wax_does_not_replace_other_peoples_copies(self):
        a, b, c = self.a, self.b, self.c
        first = self.cut([a, b], 4)
        self.assert_side(self.send(a, PLAY_SIDE, 4), 16, 4, *first)
        rev = self.send(a).rev
        second = self.cut([b, c], 4, 80)
        self.assert_side(self.send(a), 16, 4, *first)
        self.assert_side(self.send(b, PLAY_SIDE, 4), 16, 4, *second)
        self.assert_side(self.send(c, PLAY_SIDE, 4), 16, 4, *second)
        final = self.cut([a, c], 4, 60)
        self.assert_side(self.send(a), 16, 4, *final)
        self.assert_side(self.send(b), 16, 4, *second)
        self.assert_side(self.send(c), 16, 4, *final)
        self.assertEqual(self.send(a).rev, rev + 1)
        self.assertNotEqual(self.send(a, LIFT_NEEDLE, rev=rev).status, 1)
        self.assertEqual([self.send(s).coins for s in (a, b, c)], [6, 6, 6])

    def test_full_band_keeps_same_cut_without_extra_royalties(self):
        band = [self.a, self.b, self.c] + [self.join(i) for i in range(4, 17)]
        side = self.cut(band, 5)
        for player in band:
            playing = self.send(player, PLAY_SIDE, 5)
            self.assertEqual(playing.coins, 6)
            self.assert_side(playing, 32, 5, *side)

    def test_absent_inactive_and_blocked_musicians_get_nothing(self):
        a, b, c = self.a, self.b, self.c
        self.send(c, BLOCK, target=a, zone=0, dial=0)
        self.session([a, c], 0)
        self.session([b], 1)
        # One live F9 offer alongside a musician who never consented.
        for tick in range(9):
            self.send(b, zone=2, dial=0, flags=8, notes=54)
            self.send(c, zone=2, dial=0, notes=77)
            self.now += 0.25
        for player in (a, b, c):
            self.assert_side(self.send(player), 0)
            self.assertEqual(self.send(player).coins, 4)

    def test_pressing_packets_cannot_accidentally_cut_a_live_record(self):
        for venue, (dial, op) in enumerate(
            [(DIAL, 0), (0, PLAY_SIDE), (DIAL, LIFT_NEEDLE)]
        ):
            self.session([self.a, self.b], venue, dial=dial, op=op)
            self.assertFalse(self.club.file(venue).exists())
        self.assert_side(self.send(self.a), 0)

    def test_invalid_requests_and_stale_replays_are_inert(self):
        a = self.a
        side = self.cut([a, self.b], 6)
        before = self.send(a)
        self.assert_side(before, 64)
        for item, target in [(0, 0), (5, 0), (7, 0), (255, 0), (6, 1)]:
            self.assertNotEqual(self.send(a, PLAY_SIDE, item, target).status, 1)
            self.assertEqual(self.send(a), before)
        self.assertNotEqual(self.send(a, LIFT_NEEDLE).status, 1)
        self.assertEqual(self.send(a, PLAY_SIDE, 6, rev=before.rev).status, 1)
        active = self.send(a)
        self.assertEqual(active.rev, before.rev + 1)
        self.assert_side(active, 64, 6, *side)
        for op, item, target in [
            (PLAY_SIDE, 6, 0),
            (LIFT_NEEDLE, 1, 0),
            (LIFT_NEEDLE, 0, 7),
        ]:
            self.assertNotEqual(self.send(a, op, item, target).status, 1)
            self.assertEqual(self.send(a), active)
        self.assertEqual(self.send(a, LIFT_NEEDLE, rev=active.rev).status, 1)
        self.assertNotEqual(self.send(a, PLAY_SIDE, 6, rev=before.rev).status, 1)
        self.assertNotEqual(self.send(a, LIFT_NEEDLE, rev=active.rev).status, 1)
        end = self.send(a)
        self.assert_side(end, 64)
        self.assertEqual((end.rev, end.coins), (active.rev + 1, before.coins))

    def test_exact_dial_and_active_4b_pose_required(self):
        a = self.a
        side = self.cut([a, self.b], 0)
        self.assert_side(self.send(a, PLAY_SIDE), 1, 0, *side)
        before = self.send(a)
        denials = [
            dict(zone=HIDDEN),
            dict(zone=STREET),
            dict(flags=4),
            dict(flags=8, notes=0xFF),
            dict(dial=0),
            dict(dial=PRESSINGS),
            dict(dial=DIAL | 1),
            dict(dial=DIAL | SONGPOST),
            dict(dial=DIAL | TUNED),
        ]
        for axis, (low, high) in enumerate(
            [(0.15, 5.9), (-75.3, -72.3), (-7.55, -1.9)]
        ):
            for edge in [low - 0.01, low, high, high + 0.01]:
                pos = list(SOFA)
                pos[axis] = edge
                denials.append(dict(pos=pos))
        for kwargs in denials:
            with self.subTest(kwargs=kwargs):
                self.assert_private(self.send(a, **kwargs))
                reply = self.send(a, LIFT_NEEDLE, **kwargs)
                self.assertNotEqual(reply.status, 1)
                self.assert_private(reply)
                self.assertEqual(self.send(a), before)

    def test_legacy_public_wax_has_no_owner_and_serial_wrap_keeps_venue(self):
        # Older venue files had only eight bell tracks and no maker information.
        self.club.file(6).write_bytes(struct.pack("<I8s", 65535, b"abcdefgh"))
        self.club.house.db.close()
        self.club = Club(self.path)
        a, b = self.join(1), self.join(2)
        self.assertEqual(self.send(a, dial=0, zone=6).score, b"abcdefgh" + bytes(24))
        self.assert_side(self.send(a), 0)
        serial, score = self.cut([a, b], 6)
        self.assertEqual(serial, 65536)
        self.assert_side(self.send(b, PLAY_SIDE, 6), 64, 6, 0, score)

    def test_unregistered_mixed_controls_and_idle_packets(self):
        a = self.a
        self.cut([a, self.b], 1)
        self.assertEqual(self.send(a, PLAY_SIDE, 1).status, 1)
        playing = self.send(a)
        unknown = self.club.join()
        for op in (0, PLAY_SIDE, LIFT_NEEDLE):
            reply = self.send(unknown, op, 1, rev=0)
            self.assert_private(reply)
            self.assertNotEqual(reply.status, 1)
        for options in (
            dict(cue=CUE.pack(1, self.b, 0, 0, 0.0, 0.0, 1)),
            dict(ticket=TICKET.pack(JOIN, 0, 0, 0)),
        ):
            self.assert_private(self.send(a, **options))
            reply = self.send(a, LIFT_NEEDLE, **options)
            self.assert_private(reply)
            self.assertNotEqual(reply.status, 1)
        self.assertEqual(self.send(a), playing)

    def test_expired_visitor_only_hears_their_own_record(self):
        a, b, c = self.a, self.b, self.c
        host = self.cut([a, c], 3)
        guest = self.cut([b, c], 6)
        self.send(a, PLAY_SIDE, 3)
        self.send(b, PLAY_SIDE, 6)
        self.agree(INVITE)
        self.now += 1199.9
        self.send(a)
        self.assert_side(self.send(b), 8, 3, *host)
        self.now += 0.1
        self.assert_side(self.send(b), 64, 6, *guest)
        self.assert_side(self.send(a), 8, 3, *host)

    def test_pianola_and_gramophone_isolate_actions_and_scores(self):
        a = self.a
        side = self.cut([a, self.b], 1)
        for op in (BUY, PLACE):
            self.assertEqual(self.send(a, op, 5, dial=ROOM).status, 1)
        self.assertEqual(self.send(a, PUNCH, 3, 63, dial=ROOM).status, 1)
        self.assertEqual(self.send(a, PLAY_SIDE, 1).status, 1)
        self.assertNotEqual(self.send(a, LIFT_NEEDLE, dial=ROOM).status, 1)
        self.assertNotEqual(self.send(a, PUNCH, 3, 0).status, 1)
        for zone in [HIDDEN, FLAT, HIDDEN]:
            roll = self.send(a, dial=ROOM, zone=zone)
            self.assertEqual(roll.score, bytes(3) + b"?" + bytes(28))
            self.assertFalse(roll.card & VALID)
            self.assert_side(self.send(a), 2, 1, *side)

    def test_assigned_reporter_cannot_change_the_record(self):
        self.cut([self.a, self.b], 2)
        self.agree(PITCH)
        self.assertNotEqual(self.send(self.a, PLAY_SIDE, 2).status, 1)
        self.assertNotEqual(self.send(self.b, PLAY_SIDE, 2).status, 1)
        self.assertIn(self.a, self.club.house.pending)
        self.assert_side(self.send(self.a), 4)

    def test_only_present_host_controls_shared_audio_and_guest_keeps_own_copy(self):
        a, b, c = self.a, self.b, self.c
        host = self.cut([a, c], 2)
        guest = self.cut([b, c], 3)
        self.assert_side(self.send(a, PLAY_SIDE, 2), 4, 2, *host)
        self.assert_side(self.send(b, PLAY_SIDE, 3), 8, 3, *guest)
        ticket = self.agree(INVITE)
        self.assert_private(self.send(b))
        self.assert_side(self.send(a), 4, 2, *host)
        self.assert_side(self.send(b), 4, 2, *host)
        self.assert_side(self.send(c), 12)
        self.assertNotEqual(self.send(b, LIFT_NEEDLE).status, 1)
        self.assertNotEqual(self.send(b, PLAY_SIDE, 3).status, 1)
        self.assert_side(self.send(a), 4, 2, *host)
        self.assertEqual(self.send(a, LIFT_NEEDLE).status, 1)
        self.assert_side(self.send(b), 4)
        self.assertEqual(self.send(a, PLAY_SIDE, 2).status, 1)
        self.assert_side(self.send(b), 4, 2, *host)
        self.assertEqual(self.send(a, CANCEL, target=ticket, dial=ROOM).status, 1)
        self.assert_side(self.send(b), 8, 3, *guest)
        self.assert_side(self.send(a), 4, 2, *host)

    def test_guest_loses_feed_on_stall_pause_or_departure(self):
        a, b = self.a, self.b
        host = self.cut([a, self.c], 4)
        self.assertEqual(self.send(a, PLAY_SIDE, 4).status, 1)
        self.agree(INVITE)
        self.send(a, dial=ROOM)
        self.assert_side(self.send(b), 16, 4, *host)
        self.now += 1.5
        self.assert_private(self.send(b))
        for kwargs in [dict(flags=4), dict(pos=(4.0, -73.8, -1.0))]:
            self.send(a, dial=ROOM, **kwargs)
            self.assert_private(self.send(b))
            self.send(a, dial=ROOM)
            self.assert_side(self.send(b), 16, 4, *host)
        self.assert_private(self.send(b, flags=4))
        self.send(a, dial=0, zone=STREET)
        self.assert_side(self.send(b), 0)

    def test_block_and_host_disconnect_revoke_the_visit(self):
        a, b = self.a, self.b
        host = self.cut([a, self.c], 4)
        self.assertEqual(self.send(a, PLAY_SIDE, 4).status, 1)
        for disconnect in [True, False]:
            self.agree(INVITE)
            self.send(a)
            self.assert_side(self.send(b), 16, 4, *host)
            if disconnect:
                self.club.leave(a)
                self.a = a = self.join(1)
            else:
                self.send(b, BLOCK, target=a, dial=ROOM)
            self.assert_side(self.send(b), 0)
            self.assert_side(self.send(a), 16, 4, *host)


if __name__ == "__main__":
    unittest.main()
