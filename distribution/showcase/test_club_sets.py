"""Exercise Sit In through Open House's ordinary snapshot and controller inputs."""

import hashlib
import hmac
import struct
import tempfile
import unittest
from unittest.mock import patch

import orison_club as host
from club_house import ACTION, BLOCK, HOME, DETAIL, NONE
from club_pool import IDLE, FELT

# Decode independently of the server format definition.
CARD = struct.Struct("<BBBBIfffBBBB")
OFF = CARD.unpack(bytes(24))
BILL, POST, JOIN, EXIT = 128, 136, 144, 152


class StreetSets(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.club = host.Club(temp.name, open_house=True)
        self.addCleanup(self.club.house.db.close)
        self.now = 1000.
        self.club.start = self.now
        clock = patch("orison_club.time.monotonic", lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        self.people = [self.arrive(i + 1) for i in range(4)]
        self.a, self.b, self.c, self.d = self.people

    def arrive(self, visitor, returning=False):
        seat = self.club.join()
        key = bytes([visitor]) * 32
        proof = hmac.digest(key, b"nonce", "sha256") if returning else key
        self.club.house.register(seat, hashlib.sha256(key).digest(), proof, b"nonce")
        return seat

    def send(
        self, seat, social=BILL, *, zone=0, xyz=(0., 0., 0.), music=(0, 0),
        pause=False, command=NONE, dial=1, ticket=host.OBSERVE, tail=0
    ):
        flags = music[0] << 4 | (4 if pause else 0)
        raw = host.ROW.pack(dial, *xyz, 0., zone, flags, music[1], 255, 0, 0, 0, 0)
        result = self.club.exchange(seat, raw, command, IDLE, ticket, social=social)
        entry, count, visible = host.HEADER.unpack_from(result)[:3]
        self.assertEqual(entry, seat)
        start = host.HEADER.size + HOME.size + DETAIL.size + FELT.size + host.SHOW.size
        offset = start + visible * host.ROW.size + tail
        self.assertEqual(len(result), offset + 32 + (144 if social & BILL else 0))
        self.assertEqual(count, result[offset + 4])
        return list(CARD.iter_unpack(result[offset + 32:]))

    def play(self, players, seconds=0., score=None):
        result = {}
        until = self.now + seconds
        while True:
            self.now = min(self.now + .5, until)
            for seat in players:
                music = score[seat] if score else (0, 0)
                result[seat] = self.send(seat, music=music)[0]
            if self.now == until:
                return result

    def begin(self, players):
        self.assertEqual(self.send(players[0], POST)[0][:5], (1, 1, 100, 0, players[0]))
        for index, seat in enumerate(players[1:], 2):
            self.assertEqual(self.send(seat, JOIN)[0][:4], (1, index, 5, 0))
        cards = self.play(players, 5)
        self.assertTrue(all(card[:4] == (2, len(players), 120, 1) for card in cards.values()))
        return {n: card[8:10] for n, card in cards.items()}

    def test_part_cannot_press_a_record_or_mix_actions(self):
        with self.assertRaises(ValueError):
            self.send(self.a, POST | 1)
        for seat, op in ((self.a, POST), (self.b, JOIN)):
            self.send(seat, op)
            self.club.offers[seat] = (0, (0, 17), self.now - 4.)
            raw = host.ROW.pack(1, 0., 0., 0., 0., 0, 8, 17, 255, 0, 0, 0, 0)
            self.club.exchange(seat, raw, NONE, IDLE, host.OBSERVE, social=BILL)
            self.assertNotIn(seat, self.club.offers)
            self.assertFalse(self.club.spent)
        self.assertEqual(self.club.discs[0][0], 0)

    def test_six_public_only_and_classic_reply_size(self):
        visitors = self.people + [self.arrive(i) for i in range(5, 8)]
        for zone in (6, 254, 255):
            self.assertEqual(self.send(self.a, POST, zone=zone), [OFF] * 6)
        for i, seat in enumerate(visitors[:6]):
            self.send(seat, POST, zone=i, xyz=(i, 0, 12))
        bill = self.send(visitors[6], zone=1, dial=host.BOWER)
        for zone, card in enumerate(bill):
            self.assertEqual(card[4:8], (visitors[zone], zone, 0, 12))
            self.assertEqual(card[8:], (255, 0, 0, 0))
        self.assertEqual(self.send(visitors[6], 0), [])
        self.assertEqual(self.send(visitors[6]), bill)
        for invalid in (129 + 8, 135, 160, 255):
            with self.assertRaises(ValueError):
                self.send(self.a, invalid)

    def test_fixed_mark_countdown_and_extension_limit(self):
        self.send(self.a, POST)
        self.assertEqual(self.send(self.b, JOIN, xyz=(0, 6.01, 0))[0][1], 1)
        self.assertEqual(self.send(self.b, JOIN, zone=1)[0][1], 1)
        self.assertEqual(self.send(self.b, JOIN, xyz=(0, 0, 6))[0][1], 2)
        self.now += 1
        card = self.send(self.a, POST, xyz=(6.8, 0, 0))[0]
        self.assertEqual(card[1:3], (2, 4))
        self.assertEqual(card[5:8], (0., 0., 0.))
        self.assertEqual(self.send(self.b, JOIN)[0][1:3], (2, 4))
        card = self.send(self.a, xyz=(6.81, 0, 0))[0]
        self.assertEqual(card[:5], (1, 1, 99, 0, self.b))
        self.assertEqual(self.send(self.b, EXIT)[0], OFF)
        self.assertEqual(self.send(self.a, POST)[0], OFF)
        self.club.leave(self.a)
        again = self.arrive(1, returning=True)
        self.assertEqual(self.send(again, POST)[0], OFF)
        self.now += 10
        self.assertEqual(self.send(again, POST)[0][4], again)

    def test_full_room_plays_three_grooves_and_takes_a_bow(self):
        players = self.people + [self.arrive(i) for i in range(5, 17)]
        purses = [self.club.house.stats(n) for n in players]
        score = self.begin(players)
        for verse in range(1, 4):
            self.assertEqual({part[0] for part in score.values()}, set(range(4)))
            self.assertTrue(all(mask for _, mask in score.values()))
            self.play(players, score=score)
            cards = self.play(players, 3.75, score)
            self.assertEqual(cards[self.b][10:], (16, 15))
            self.play(players, .25, score)
            cards = self.play(players, score=score)
            if verse < 3:
                self.assertEqual(cards[self.a][3], verse + 1)
                for n, card in cards.items():
                    self.assertNotEqual(card[9], score[n][1])
                    score[n] = card[8:10]
        for card in cards.values():
            self.assertEqual(card[:4], (3, 16, 10, 3))
            self.assertEqual(card[10:], (16, 16))
        self.assertEqual(self.play(players, 10)[self.c], OFF)
        self.assertEqual([self.club.house.stats(n) for n in players], purses)
        self.assertFalse(self.club.sets.members())

    def test_one_wrong_instrument_or_note_restarts_hold(self):
        players = self.people[:2]
        score = self.begin(players)
        self.assertEqual(self.send(self.c, JOIN)[0][8:10], (255, 0))
        self.play(players, score=score)
        self.assertEqual(self.play(players, 3, score)[self.a][11], 12)
        voice, pattern = score[self.a]
        for bad in (((voice + 1) % 4, pattern), (voice, pattern ^ 1)):
            self.assertEqual(self.send(self.a, music=bad)[0][10:], (1, 0))
            self.play(players, score=score)
            card = self.play(players, 3, score)[self.b]
            self.assertEqual((card[3], card[10], card[11]), (1, 2, 12))
        self.assertEqual(self.play(players, 1, score)[self.a][3], 2)

    def test_departure_and_block_do_not_reassign_active_parts(self):
        score = self.begin(self.people)
        self.play(self.people, score=score)
        self.play(self.people, 2, score)
        self.club.leave(self.a)
        card = self.send(self.b, music=score[self.b])[0]
        self.assertEqual((card[1], card[4], card[11]), (3, self.b, 0))
        block = ACTION.pack(BLOCK, 0, 0, self.b)
        self.assertEqual(self.send(self.d, command=block)[0], OFF)
        card = self.send(self.c, music=score[self.c])[0]
        self.assertEqual(card[1], 2)
        self.assertEqual(card[8:10], score[self.c])
        self.assertEqual(self.send(self.d, JOIN)[0], OFF)
        self.assertEqual(self.send(self.c, EXIT)[0], OFF)
        self.assertEqual(self.send(self.d, POST)[0][4], self.d)
        self.assertEqual(self.send(self.b, JOIN)[0], OFF)
        self.assertEqual(self.send(self.c)[0][1], 1)

    def test_all_peers_stall_cannot_finish_or_keep_a_lobby(self):
        players = self.people[:2]
        score = self.begin(players)
        self.play(players, score=score)
        self.play(players, 3, score)
        self.now += 1.5
        self.assertEqual(self.send(self.a, music=score[self.a])[0], OFF)
        self.assertEqual(self.send(self.b, music=score[self.b])[0], OFF)
        self.send(self.c, POST)
        self.now += 1.5
        self.assertEqual(self.send(self.c)[0], OFF)

    def test_disconnect_refill_keeps_verse_and_restarts_hold(self):
        pair = [self.a, self.b]
        score = self.begin(pair)
        self.play(pair, score=score)
        cards = self.play(pair, 4, score)
        score = {seat: card[8:10] for seat, card in cards.items()}
        self.play(pair, score=score)
        self.play(pair, 3, score)
        self.club.leave(self.a)
        solo = self.play([self.b], 5, score)[self.b]
        self.assertEqual(solo[:5], (2, 1, 15, 2, self.b))
        self.assertEqual(solo[8:], (*score[self.b], 1, 0))
        self.assertEqual(self.send(self.c, JOIN, xyz=(7, 0, 0))[0][8], 255)
        self.assertEqual(self.send(self.c, JOIN, zone=1)[0][8], 255)
        replacement = self.send(self.c, JOIN)[0]
        self.assertEqual(replacement[:5], (2, 2, 108, 2, self.b))
        self.assertEqual(replacement[8:10], score[self.a])
        self.assertEqual(self.send(self.d, JOIN)[0][8], 255)
        pair = [self.b, self.c]
        score[self.c] = score[self.a]
        for verse in (2, 3):
            self.play(pair, score=score)
            self.assertEqual(self.play(pair, 3.75, score)[self.b][11], 15)
            cards = self.play(pair, .25, score)
            score = {seat: card[8:10] for seat, card in cards.items()}
        self.assertEqual(cards[self.c][:4], (3, 2, 10, 3))

    def test_missing_partner_times_out_and_respects_blocks(self):
        self.begin(self.people[:2])
        self.assertEqual(self.play([self.a], 1.5)[self.a][:3], (2, 1, 20))
        block = ACTION.pack(BLOCK, 0, 0, self.a)
        self.assertEqual(self.send(self.c, command=block)[0], OFF)
        self.assertEqual(self.send(self.c, JOIN)[0], OFF)
        self.assertEqual(self.play([self.a], 20)[self.a], OFF)
        self.assertEqual(self.send(self.b, JOIN)[0], OFF)

    def test_returning_partner_does_not_extend_the_show(self):
        self.begin(self.people[:2])
        self.play(self.people[:2], 115)
        self.club.leave(self.b)
        self.assertEqual(self.send(self.a)[0][2], 5)
        again = self.arrive(2, returning=True)
        self.assertEqual(self.send(again)[0][8], 255)
        self.assertEqual(self.send(again, JOIN)[0][8], 3)
        self.assertEqual(self.play([self.a, again], 5)[self.a], OFF)

    def test_no_perpetual_calls(self):
        self.send(self.a, POST)
        self.assertEqual(self.play([self.a], 100)[self.a], OFF)
        self.begin(self.people[:2])
        self.assertEqual(self.play(self.people[:2], 120)[self.b], OFF)

    def test_different_activity_pause_and_private_place_release_a_seat(self):
        self.begin(self.people)
        self.assertEqual(self.send(self.a, pause=True)[0][1], 3)
        self.assertEqual(self.send(self.b, zone=255)[0][1], 2)
        self.assertEqual(self.send(self.c, dial=host.TUNED)[0], OFF)
        self.assertEqual(self.send(self.d, POST, zone=4)[4][1], 1)
        walk_on = host.TICKET.pack(host.JOIN, 0, 0, 0)
        self.assertEqual(self.send(self.d, zone=4, ticket=walk_on)[4], OFF)
        self.send(self.b, POST, zone=3)
        cabinet = ACTION.pack(39, 12, 0, 0)
        reply = self.send(
            self.b, JOIN, zone=3, xyz=(14., 0., 41.685),
            command=cabinet, dial=1 << 18, tail=400,
        )
        self.assertEqual(reply[3], OFF)
        self.assertEqual(self.send(self.c, POST)[0][1], 1)
        self.assertEqual(self.send(self.c, BILL | 1)[0], OFF)
        self.assertEqual(self.send(self.c, POST)[0], OFF)


if __name__ == "__main__":
    unittest.main()
