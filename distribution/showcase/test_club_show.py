"""Private performances over the ordinary authenticated club connection."""

import hashlib
import socket
import tempfile
import threading
import unittest
from unittest.mock import patch

from club_house import (
    ACTION,
    BLOCK,
    DETAIL,
    HOME,
    NONE,
    PITCH,
    PRESS,
    INVITE,
    ACCEPT,
    GIVE,
    SWAP,
    BELLS,
)
from club_pool import BAR, FELT, IDLE, CUE, CENTRE
from orison_club import (
    ACTIVE,
    BOARDING,
    Club,
    HEADER,
    HIDDEN,
    JOIN,
    LEAVE,
    NO_SHOW,
    OBSERVING,
    PLAYING,
    READY,
    ROOM,
    ROW,
    Server,
    SHOW,
    STAGING,
    TICKET,
    TUNED,
    proof,
    read_exact,
)


class ConcertTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.club = Club(tmp.name)
        self.addCleanup(self.club.house.db.close)
        self.elapsed = 0
        clock = patch(
            "orison_club.time.monotonic", lambda: self.club.start + self.elapsed
        )
        clock.start()
        self.addCleanup(clock.stop)
        self.a, self.b, self.c = (self.club.join() for _ in range(3))
        for seat in (self.a, self.b, self.c):
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")

    def send(
        self,
        seat,
        action=OBSERVING,
        generation=0,
        song=11,
        *,
        zone=BAR,
        flags=0,
        x=0,
        dial=1,
        command=NONE,
        cue=IDLE,
        table=False,
    ):
        raw = ROW.pack(
            dial, *(CENTRE if table else (x, 1, 2)), 0, zone, flags, 55, 0, 0, 0, 0, 0
        )
        ticket = TICKET.pack(action, song, 0, generation)
        reply = self.club.exchange(seat, raw, command, cue, ticket)
        self.home = HOME.unpack_from(reply, HEADER.size)
        self.felt = FELT.unpack_from(reply, HEADER.size + HOME.size + DETAIL.size)
        count = HEADER.unpack_from(reply)[2]
        at = HEADER.size + HOME.size + DETAIL.size + FELT.size
        self.assertEqual(len(reply), at + SHOW.size + count * ROW.size)
        self.visible = {row[0]: row for row in ROW.iter_unpack(reply[at + SHOW.size :])}
        return SHOW.unpack_from(reply, at)

    def pair(self):
        gen = self.send(self.a, JOIN)[0]
        self.assertNotEqual(gen, 0)
        self.assertEqual(self.send(self.b, JOIN, gen), (gen, 11, BOARDING, 1, 2, 0))
        return gen

    def stage(self):
        gen = self.pair()
        for self.elapsed in range(1, 6):
            for seat in (self.a, self.b):
                state = self.send(seat, ACTIVE, gen)
        self.assertEqual(state, (gen, 11, STAGING, 1, 2, 0))
        return gen

    def test_explicit_consent_only_for_nearby_bar_players(self):
        empty = SHOW.unpack(NO_SHOW)
        for options in (
            dict(zone=HIDDEN),
            dict(flags=4),
            dict(zone=3),
            dict(dial=TUNED),
        ):
            self.assertEqual(self.send(self.a, JOIN, **options), empty)
        gen = self.send(self.a, JOIN)[0]
        offer = (gen, 11, BOARDING, 0, 1, 0)
        self.assertEqual(self.send(self.b), offer)
        for action, requested, song in (
            (JOIN, gen, 0),
            (JOIN, 0, 11),
            (ACTIVE, gen, 11),
            (READY, gen, 11),
        ):
            self.assertEqual(self.send(self.b, action, requested, song), offer)
        self.assertEqual(self.send(self.b, JOIN, gen, x=58), empty)
        self.assertEqual(self.send(self.b, JOIN, gen, zone=HIDDEN), empty)
        for self.elapsed in range(1, 6):
            result = self.send(self.a, ACTIVE, gen)
        self.assertEqual(result, empty)
        self.assertEqual(self.send(self.b, JOIN, gen), empty)

    def test_pause_leave_and_ghosts_cannot_fill_minimum_audience(self):
        gen = self.pair()
        self.assertEqual(self.send(self.b, ACTIVE, gen, flags=4), SHOW.unpack(NO_SHOW))
        self.assertEqual(self.send(self.a, ACTIVE, gen)[4], 1)
        self.assertEqual(self.send(self.b, JOIN, gen)[4], 2)
        self.assertEqual(self.send(self.b, LEAVE, gen)[3:5], (0, 1))
        self.assertEqual(self.send(self.b, JOIN, gen)[4], 2)
        for self.elapsed in range(1, 6):
            result = self.send(self.a, ACTIVE, gen)
        self.assertEqual(result, SHOW.unpack(NO_SHOW))
        self.assertEqual(self.send(self.b, READY, gen), SHOW.unpack(NO_SHOW))

    def test_hidden_cuts_private_verses_and_immutable_downbeat(self):
        gen = self.stage()
        self.assertEqual(self.send(self.c, JOIN, gen), SHOW.unpack(NO_SHOW))
        self.assertEqual(set(self.visible), {self.c})
        self.assertEqual(self.send(self.a, READY, gen, zone=HIDDEN)[2], STAGING)
        self.assertFalse(self.visible)
        self.assertEqual(self.send(self.b, ACTIVE, gen, flags=4)[2], STAGING)
        self.assertEqual(set(self.visible), {self.b})
        self.elapsed = 6
        locked = (gen, 11, PLAYING, 1, 2, 8.0)
        self.assertEqual(self.send(self.b, READY, gen, zone=HIDDEN), locked)
        self.assertEqual(self.send(self.a, ACTIVE, gen), locked)
        self.assertEqual(self.send(self.b, ACTIVE, gen), locked)
        self.assertEqual(set(self.visible), {self.a, self.b})
        self.assertEqual(self.send(self.c), SHOW.unpack(NO_SHOW))
        self.assertEqual(set(self.visible), {self.c})
        self.elapsed = 9
        self.assertEqual(self.send(self.a, READY, gen, flags=4), locked)
        self.club.leave(self.a)
        self.assertEqual(self.send(self.b, ACTIVE, gen), (gen, 11, PLAYING, 1, 1, 8))
        self.assertEqual(self.send(self.b), SHOW.unpack(NO_SHOW))
        self.assertFalse(self.club.shows)

    def test_ready_timeout_and_lost_connection(self):
        gen = self.stage()
        for self.elapsed in range(6, 41):
            self.send(self.a, READY, gen, zone=HIDDEN)
            self.send(self.b, ACTIVE, gen)
        self.assertEqual(self.send(self.a, ACTIVE, gen), (gen, 11, PLAYING, 1, 1, 42))
        self.assertEqual(self.send(self.b, READY, gen), SHOW.unpack(NO_SHOW))
        self.elapsed = 46
        self.assertEqual(self.send(self.a, ACTIVE, gen), SHOW.unpack(NO_SHOW))

    def test_wrong_song_and_old_generation_cannot_start_or_delay_music(self):
        gen = self.stage()
        self.send(self.a, READY, gen)
        self.assertEqual(self.send(self.b, READY, gen, song=0)[2], STAGING)
        for self.elapsed in range(6, 11):
            self.send(self.b, READY, gen ^ 1)
            result = self.send(self.a, ACTIVE, gen)
        self.assertEqual(result, (gen, 11, PLAYING, 1, 1, 12))
        self.assertEqual(
            self.send(self.a, ACTIVE, gen, zone=HIDDEN, dial=ROOM), SHOW.unpack(NO_SHOW)
        )

    def test_blocked_seats_cannot_detect_or_join_each_others_booking(self):
        gen = self.pair()
        block = ACTION.pack(BLOCK, 0, 0, self.a)
        self.assertEqual(
            self.send(self.b, ACTIVE, gen, command=block), SHOW.unpack(NO_SHOW)
        )
        self.assertEqual(self.send(self.a, ACTIVE, gen)[4], 1)
        self.assertEqual(self.send(self.b, JOIN, gen), SHOW.unpack(NO_SHOW))
        other = self.send(self.b, JOIN, song=2)[0]
        self.assertNotEqual(other, gen)
        self.assertEqual(self.send(self.c, JOIN, gen)[4], 2)
        self.assertEqual(
            self.send(self.b, ACTIVE, other, 2), (other, 2, BOARDING, 1, 1, 0)
        )

    def test_no_recording_while_participating_and_no_new_privileges(self):
        gen = self.pair()
        for step in range(1, 14):
            self.elapsed = step * 0.5
            for seat in (self.a, self.b):
                self.send(seat, ACTIVE, gen, flags=8)
                self.assertEqual(self.visible[seat][6:8], (0, 0))
        self.assertFalse(self.club.offers)
        self.assertFalse(self.club.discs[BAR][0])
        self.assertEqual(self.club.house.stats(self.a)[1], 4)
        self.assertEqual(self.send(self.a, ACTIVE, gen, zone=1), SHOW.unpack(NO_SHOW))
        self.assertEqual(self.send(self.b, READY, gen)[2:5], (PLAYING, 1, 1))

    def offer(self, sender, target, op=INVITE):
        return ACTION.pack(op, 0, self.club.house.stats(sender)[0], target)

    def test_walk_on_closes_pending_offers_before_acceptance(self):
        gen = self.pair()
        for self.elapsed in range(1, 5):
            for seat in (self.a, self.b):
                self.send(seat, ACTIVE, gen)
        self.send(self.c, command=self.offer(self.c, self.a))
        self.assertEqual(self.home[5:7], (1, 1))
        ticket = self.home[-1]
        self.elapsed = 5
        self.send(self.a, ACTIVE, gen, command=self.offer(self.a, ticket, ACCEPT))
        self.assertEqual(self.home[6:], (0, 0, 0, 0))
        self.assertFalse(self.club.house.pending)
        self.send(self.c)
        self.assertEqual(self.home[6:], (0, 0, 0, 0))

    def test_both_directions_quiet_until_leaving_then_normal_invites(self):
        gen = self.stage()
        self.send(self.c)
        for participant_action in (ACTIVE, READY):
            self.send(self.b, participant_action, gen)
            for op in (GIVE, SWAP, INVITE, PITCH, BELLS):
                self.send(self.c, command=self.offer(self.c, self.a, op))
                self.assertEqual(self.home[5:], (4, 0, 0, 0, 0))
                self.send(
                    self.a,
                    participant_action,
                    gen,
                    command=self.offer(self.a, self.c, op),
                )
                self.assertEqual(self.home[5:], (4, 0, 0, 0, 0))
                self.assertFalse(self.club.house.pending)
        self.send(self.a, LEAVE, gen)
        self.send(self.c, command=self.offer(self.c, self.a))
        self.assertEqual(self.home[5:7], (1, 1))
        self.send(self.a)
        self.assertEqual(self.home[6:9], (2, 0, self.c))

    def test_already_accepted_press_story_and_block_controls_survive(self):
        self.send(self.c, zone=1)
        self.send(self.a, zone=1, command=self.offer(self.a, self.c, PITCH))
        self.assertEqual(self.home[5], 1)
        self.send(self.c, zone=1, command=self.offer(self.c, self.home[-1], ACCEPT))
        gen = self.stage()
        self.assertEqual(self.club.house.pending[self.a].kind, PRESS)
        self.send(self.a, ACTIVE, gen, command=self.offer(self.a, self.b, BLOCK))
        self.assertEqual(self.home[5], 9)
        self.assertTrue(self.club.house.apart(self.a, self.b))
        self.assertEqual(self.club.house.pending[self.a].kind, PRESS)

    def test_pool_challenges_disappear_on_walk_on_and_resume_on_exit(self):
        def cue(target):
            return CUE.pack(1, target, 0, 0, 0, 0, 0)

        gen = self.pair()
        for self.elapsed in range(1, 5):
            for seat in (self.a, self.b):
                self.send(seat, ACTIVE, gen, table=True)
        self.send(self.c, table=True, cue=cue(self.a))
        self.send(self.a, ACTIVE, gen, table=True)
        self.assertEqual(self.felt[1], self.c)
        self.elapsed = 5
        self.send(self.a, ACTIVE, gen, table=True, cue=cue(self.c))
        self.assertEqual(self.felt[:3], (0, 0, 0))
        self.send(self.c, table=True, cue=cue(self.a))
        self.assertEqual(self.felt[:3], (0, 0, 0))
        self.assertFalse(self.club.billiards.offers)
        self.assertFalse(self.club.billiards.players)
        self.send(self.a, LEAVE, gen, table=True)
        self.send(self.c, table=True, cue=cue(self.a))
        self.send(self.a, table=True, cue=cue(self.c))
        self.assertEqual(self.felt[:3], (1, self.c, self.a))
        self.send(self.b, ACTIVE, gen, table=True)
        self.assertEqual(self.felt[:3], (0, 0, 0))
        self.assertEqual(self.club.billiards.players, (self.c, self.a))

    def test_invalid_tickets(self):
        for action, song, reserved in ((5, 0, 0), (JOIN, 12, 0), (JOIN, 1, 1)):
            raw = ROW.pack(1, 0, 0, 0, 0, BAR, 0, 0, 0, 0, 0, 0, 0)
            with self.assertRaises(ValueError):
                self.club.exchange(
                    self.a, raw, NONE, IDLE, TICKET.pack(action, song, reserved, 0)
                )
        self.assertFalse(self.club.shows)

    def test_full_house_for_every_month(self):
        seats = [self.a, self.b, self.c]
        for _ in range(13):
            seat = self.club.join()
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")
            seats.append(seat)
        for song in range(12):
            with self.subTest(song=song):
                gen = self.send(seats[0], JOIN, song=song)[0]
                for seat in seats[1:]:
                    state = self.send(seat, JOIN, gen, song)
                    self.assertEqual(state[:4], (gen, song, BOARDING, 1))
                for _ in range(5):
                    self.elapsed += 1
                    for seat in seats:
                        state = self.send(seat, ACTIVE, gen, song)
                self.assertEqual(state, (gen, song, STAGING, 1, 16, 0))
                for seat in reversed(seats):
                    state = self.send(seat, READY, gen, song, zone=HIDDEN)
                    self.assertFalse(self.visible)
                self.assertEqual(state[:5], (gen, song, PLAYING, 1, 16))
                self.assertAlmostEqual(state[5], self.elapsed + 2, places=4)
                self.elapsed += 3
                for seat in seats:
                    self.assertEqual(self.send(seat, ACTIVE, gen, song), state)
                self.assertEqual(set(self.visible), set(seats))
                for seat in seats:
                    self.send(seat, LEAVE, gen, song)
                self.assertFalse(self.club.shows)
                seats.append(seats.pop(0))

    def test_tcp_clients_share_show_and_pose_boundaries(self):
        self.assertEqual((TICKET.size, SHOW.size), (8, 16))
        server = Server(self.club, port=0)
        self.addCleanup(server.server_close)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(server.shutdown)
        peers = []
        for identity in (4, 5):
            conn = socket.create_connection(server.server_address, timeout=3)
            peers.append(conn)
            self.addCleanup(conn.close)
            challenge = read_exact(conn, 40)
            conn.sendall(proof(self.club.code, challenge, b"visitor"))
            self.assertEqual(
                read_exact(conn, 32), proof(self.club.code, challenge, b"band")
            )
            key = bytes([identity]) * 32
            conn.sendall(hashlib.sha256(key).digest())
            self.assertEqual(read_exact(conn, 1), b"\x01")
            conn.sendall(key)

        def tick(peer, action, generation=0):
            raw = ROW.pack(1, 0, 0, 0, 0, BAR, 0, 0, 0, 0, 0, 0, 0)
            peer.sendall(raw + NONE + IDLE + TICKET.pack(action, 0, 0, generation))
            header = HEADER.unpack(read_exact(peer, HEADER.size))
            read_exact(peer, HOME.size + DETAIL.size + FELT.size)
            show = SHOW.unpack(read_exact(peer, SHOW.size))
            read_exact(peer, ROW.size * header[2])
            self.assertEqual(header[6], self.elapsed)
            return show

        gen = tick(peers[0], JOIN)[0]
        self.assertEqual(tick(peers[1], JOIN, gen), (gen, 0, BOARDING, 1, 2, 0))
        for self.elapsed in range(1, 6):
            for peer in peers:
                tick(peer, ACTIVE, gen)
        self.assertEqual(tick(peers[0], READY, gen)[2], STAGING)
        for peer in reversed(peers):
            self.assertEqual(tick(peer, READY, gen), (gen, 0, PLAYING, 1, 2, 7))
