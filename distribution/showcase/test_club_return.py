"""Temporary club homes, the real TCP disconnect path and controlled heartbeat gaps."""

import hashlib
import hmac
import socket
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

from club_house import (
    ACCEPT,
    ACTION,
    BUY,
    DETAIL,
    FLAT,
    GIVE,
    HARMONY,
    HOME,
    INVITE,
    PLACE,
    PUNCH,
    SWAP,
    VISIT,
)
from club_pool import FELT, IDLE
from orison_club import (
    Club,
    HEADER,
    OBSERVE,
    ROOM,
    ROW,
    SHOW,
    Server,
    proof,
    read_exact,
)


def pose(flat, paused=False):
    pos = (1.8, -73.8, -3.1) if flat else (0.0, 0.0, 0.0)
    return ROW.pack(
        ROOM if flat else 0,
        *pos,
        0,
        FLAT if flat else 0,
        4 if paused else 0,
        0,
        255,
        0,
        0,
        0,
        0
    )


class Reply:
    def __init__(self, data):
        header = HEADER.unpack_from(data)
        self.seat, self.count, self.voices, self.score = (
            header[0],
            header[2],
            header[5],
            header[8],
        )
        home = HOME.unpack_from(data, HEADER.size)
        self.rev, self.coins, self.owned, self.placed = home[:4]
        self.result, self.direction, _, self.peer, self.ticket = home[5:]
        self.kind, self.shared, self.decor, _ = DETAIL.unpack_from(
            data, HEADER.size + HOME.size
        )


class ClubCase(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.club = Club(folder.name)
        self.addCleanup(self.club.house.db.close)

    def offer(self, op):
        self.send(self.b)
        row = self.send(self.a, op, target=self.b)
        self.assertEqual((row.result, row.direction, row.peer), (1, 1, self.b))
        self.assertTrue(row.ticket)
        return row.ticket

    def duet(self):
        for seat, note in [(self.a, 3), (self.b, 5)]:
            self.send(seat, BUY, 5)
            self.send(seat, PLACE, 5, flat=True)
            self.send(seat, PUNCH, 0, note, flat=True)
            self.send(seat)
        ticket = self.offer(INVITE)
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket).kind, VISIT)
        self.send(self.a, flat=True)
        self.send(self.b, flat=True)
        self.send(self.a, HARMONY, 1, ticket, flat=True)
        together = self.send(self.b, HARMONY, 1, ticket, flat=True)
        self.assertEqual(
            (together.voices, together.score[0], together.score[16]), (7, 3, 5)
        )
        return ticket


class ReturnTests(ClubCase):
    def setUp(self):
        super().setUp()
        self.server = Server(self.club, port=0)
        self.addCleanup(self.server.server_close)
        thread = threading.Thread(
            target=self.server.serve_forever, args=(0.02,), daemon=True
        )
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        self.clients = {}
        self.addCleanup(self.close_all)
        self.a = self.join(1)
        self.b = self.join(2)

    def close_all(self):
        for n in list(self.clients):
            self.drop(n)

    def drop(self, seat):
        conn = self.clients.pop(seat)
        try:
            conn.shutdown(socket.SHUT_WR)
            # The server must retire the old seat before we send the same key.
            end = time.monotonic() + 5
            while time.monotonic() < end:
                with self.club.lock:
                    if seat not in self.club.rows:
                        return
                time.sleep(0.01)
            self.fail("Seat remained active after the connection closed")
        finally:
            conn.close()

    def join(self, identity, returning=False):
        conn = socket.create_connection(self.server.server_address, timeout=5)
        try:
            nonce = read_exact(conn, 40)
            conn.sendall(proof(self.club.code, nonce, b"visitor"))
            self.assertEqual(
                read_exact(conn, 32), proof(self.club.code, nonce, b"band")
            )
            key = bytes([identity]) * 32
            conn.sendall(hashlib.sha256(key).digest())
            self.assertEqual(read_exact(conn, 1), bytes([int(not returning)]))
            conn.sendall(hmac.digest(key, nonce, "sha256") if returning else key)
            conn.sendall(pose(False) + ACTION.pack(0, 0, 0, 0) + IDLE + OBSERVE)
            seat = self.read(conn).seat
        except Exception:
            conn.close()
            raise
        self.clients[seat] = conn
        return seat

    @staticmethod
    def read(conn):
        header = read_exact(conn, HEADER.size)
        rows = HEADER.unpack(header)[2]
        return Reply(
            header
            + read_exact(
                conn, HOME.size + DETAIL.size + FELT.size + SHOW.size + ROW.size * rows
            )
        )

    def send(self, seat, op=0, item=0, target=0, *, flat=False, rev=None, unread=False):
        if rev is None:
            with self.club.lock:
                rev = self.club.house.stats(seat)[0]
        conn = self.clients[seat]
        conn.sendall(pose(flat) + ACTION.pack(op, item, rev, target) + IDLE + OBSERVE)
        if not unread:
            return self.read(conn)

    def test_dropped_sender_invalidates_gift_even_after_rejoining(self):
        self.send(self.a, BUY)
        old = self.offer(GIVE)
        departed = self.a
        self.drop(departed)
        self.assertEqual(self.send(self.b, ACCEPT, target=old).owned, 0)
        self.a = self.join(1, returning=True)
        self.assertNotEqual(self.a, departed)
        self.assertEqual(self.send(self.a).owned, 1)
        fresh = self.offer(GIVE)
        stale = self.send(self.b, ACCEPT, target=old)
        self.assertEqual((stale.owned, stale.ticket), (0, fresh))
        self.assertEqual(self.send(self.b, ACCEPT, target=fresh).owned, 1)
        self.assertEqual(self.send(self.a).owned, 0)

    def test_trade_partner_returns_then_disconnects_before_reading_receipt(self):
        self.send(self.a, BUY)
        rev = self.send(self.b, BUY, 1).rev
        old = self.offer(SWAP + 1)
        departed = self.b
        self.drop(departed)
        self.assertFalse(self.send(self.a).direction)
        self.b = self.join(2, returning=True)
        self.assertNotEqual(self.b, departed)
        self.assertNotEqual(self.send(self.a, SWAP + 1, target=departed).result, 1)
        fresh = self.offer(SWAP + 1)
        stale = self.send(self.b, ACCEPT, target=old, rev=rev)
        self.assertEqual((stale.rev, stale.owned, stale.ticket), (rev, 2, fresh))
        self.send(self.b, ACCEPT, target=fresh, rev=rev, unread=True)
        self.drop(self.b)
        self.b = self.join(2, returning=True)
        replay = self.send(self.b, ACCEPT, target=fresh, rev=rev)
        self.assertEqual(
            (replay.result, replay.rev, replay.owned, replay.coins), (2, rev + 1, 1, 2)
        )
        host = self.send(self.a)
        self.assertEqual((host.owned, host.coins, host.direction), (2, 2, 0))

        self.assertEqual(self.send(self.a, item=0x59, rev=0).result, 109)
        self.assertEqual(self.send(self.b, item=0x59, rev=0).result, 115)
        self.assertEqual(self.send(self.b, item=0x59, rev=1).result, 0)

    def test_visitor_returns_without_invitation_or_shared_roll(self):
        ticket = self.duet()
        self.drop(self.b)
        private = self.send(self.a, flat=True)
        self.assertEqual((private.direction, private.count, private.voices), (0, 0, 4))
        self.assertEqual(private.score, b"\x03" + bytes(31))
        self.b = self.join(2, returning=True)
        guest = self.send(self.b, HARMONY, 1, ticket, flat=True)
        self.assertEqual((guest.result, guest.shared, guest.voices), (2, 0, 4))
        self.assertEqual(guest.score, b"\x05" + bytes(31))
        self.send(self.a)
        new = self.offer(INVITE)
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket).kind, INVITE)
        self.assertEqual(self.send(self.b, ACCEPT, target=new).kind, VISIT)
        self.send(self.a, flat=True)
        self.assertEqual(self.send(self.b, flat=True).voices, 4)


class HeartbeatTests(ClubCase):
    def setUp(self):
        super().setUp()
        self.now = self.club.start
        clock = patch("orison_club.time.monotonic", lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        self.a, self.b = self.club.join(), self.club.join()
        for seat in (self.a, self.b):
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")
            self.send(seat)

    def send(self, seat, op=0, item=0, target=0, *, flat=False, paused=False):
        rev = self.club.house.stats(seat)[0]
        return Reply(
            self.club.exchange(
                seat,
                pose(flat, paused),
                ACTION.pack(op, item, rev, target),
                IDLE,
                OBSERVE,
            )
        )

    def test_first_late_accept_cannot_refresh_its_own_consent(self):
        self.send(self.a, BUY)
        self.send(self.b, BUY, 1)
        for op in (GIVE, SWAP + 1, INVITE):
            with self.subTest(op=op):
                start = self.now
                ticket = self.offer(op)
                self.now = start + 0.95
                self.send(self.a)
                self.now = start + 1.0
                stale = self.send(self.b, ACCEPT, target=ticket)
                self.assertNotEqual(stale.result, 1)
                self.assertEqual(
                    (stale.direction, stale.owned, self.send(self.a).owned), (0, 2, 1)
                )
        ticket = self.offer(SWAP + 1)
        self.now += 0.999
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket).owned, 1)

    def test_stalled_sender_cannot_refresh_their_offer_either(self):
        self.send(self.a, BUY)
        ticket = self.offer(GIVE)
        self.now += 0.75
        self.send(self.b)
        self.now += 0.25
        self.assertFalse(self.send(self.a).direction)
        self.assertEqual(self.send(self.b, ACCEPT, target=ticket).owned, 0)

    def test_pause_suspends_duet_a_long_stall_requires_two_new_votes(self):
        ticket = self.duet()
        self.send(self.a, flat=True, paused=True)
        guest = self.send(self.b, flat=True)
        self.assertEqual((guest.shared, guest.decor, guest.voices), (0, 0, 4))
        self.assertEqual(guest.score, b"\x05" + bytes(31))
        self.now += 0.3
        self.assertEqual(self.send(self.a, flat=True).voices, 7)
        self.now += 1.5
        waiting = self.send(self.b, flat=True)
        self.assertEqual((waiting.shared, waiting.decor, waiting.voices), (0, 0, 4))
        self.assertEqual(waiting.score, b"\x05" + bytes(31))
        self.assertNotEqual(self.send(self.b, HARMONY, 1, ticket, flat=True).result, 1)
        self.assertEqual(self.send(self.a, flat=True).voices, 4)
        self.assertEqual(self.send(self.b, HARMONY, 1, ticket, flat=True).voices, 6)
        self.assertEqual(self.send(self.a, HARMONY, 1, ticket, flat=True).voices, 7)

    def test_resumed_packet_cannot_opt_a_player_into_the_duet(self):
        ticket = self.duet()
        self.send(self.b, HARMONY, 0, ticket, flat=True)
        self.now += 1.25
        self.assertEqual(self.send(self.a, flat=True).voices, 5)
        self.now += 0.25
        late = self.send(self.b, HARMONY, 1, ticket, flat=True)
        self.assertEqual((late.result, late.shared, late.voices), (2, 1, 4))
        self.assertEqual(self.send(self.a, HARMONY, 1, ticket, flat=True).voices, 5)
        self.assertEqual(self.send(self.b, HARMONY, 1, ticket, flat=True).voices, 7)

    def test_withdrawal_still_works_during_a_partner_pause(self):
        ticket = self.duet()
        self.send(self.a, flat=True, paused=True)
        self.assertEqual(self.send(self.b, HARMONY, 0, ticket, flat=True).result, 1)
        self.now += 0.1
        self.assertEqual(self.send(self.a, flat=True).voices, 5)
