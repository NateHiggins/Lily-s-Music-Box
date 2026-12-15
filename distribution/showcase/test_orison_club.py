import hashlib
import hmac
import socket
from club_pool import IDLE, FELT
from club_house import HOME, NONE, DETAIL, ACTION, BLOCK, RESTORE
import tempfile
import threading
import unittest
from unittest.mock import patch

from orison_club import Club, Server, ROW, HEADER, proof, read_exact, normalize


def player(zone=0, flags=8, notes=1, x=0):
    return ROW.pack(1234, x, 2.0, 3.0, 0.0, zone, flags, notes, 41, 7, 6, 5, 5)


class TestClub(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.club = Club(temp.name)
        self.addCleanup(self.club.house.db.close)

    def test_private(self):
        self.assertEqual(
            normalize(player(255), 33), (33, 0, 0, 0, 0, 255, 4, 0, 255, 0, 0, 0, 0)
        )
        with self.assertRaises(ValueError):
            normalize(player(x=float("nan")), 1)
        with self.assertRaises(ValueError):
            normalize(player(zone=7), 1)
        self.assertEqual(normalize(player(zone=6), 1)[5], 6)

    def test_pool_souvenir(self):
        row = bytearray(player())
        row[-5] = 42
        self.assertEqual(normalize(row, 1)[8], 42)
        for form in (43, 44):
            row[-5] = form
            self.assertEqual(normalize(row, 1)[8], form)
        row[-5] = 45
        with self.assertRaises(ValueError):
            normalize(row, 1)

    def test_rejoin_keeps_aisle_clear(self):
        seats = [self.club.join() for _ in range(16)]
        self.club.leave(seats[6])
        self.assertEqual(self.club.join(), 23)
        self.assertEqual(len({s % 16 for s in self.club.rows}), 16)

    def test_observation_car_record(self):
        c = self.club
        a, b, platform = c.join(), c.join(), c.join()
        for seat in (a, b, platform):
            key = bytes([seat]) * 32
            c.house.register(seat, hashlib.sha256(key).digest(), key, b"")
        with patch("orison_club.time.monotonic") as now:
            for step in range(9):
                now.return_value = c.start + 10 + step * 0.4
                c.exchange(platform, player(zone=5))
                c.exchange(a, player(zone=6, notes=85))
                packet = c.exchange(b, player(zone=6, notes=170))
            self.assertEqual(HEADER.unpack_from(packet)[1:4], (3, 2, 6))
            self.assertEqual(c.discs[6], (1, bytes([85, 170]) + bytes(30)))
            self.assertEqual(c.discs[5][0], 0)
            for seat in (a, b):
                self.assertEqual(c.house.stats(seat)[1:], (6, 0, 0, 64))
            self.assertEqual(c.house.stats(platform)[1:], (4, 0, 0, 0))
        reopened = Club(c.path)
        self.addCleanup(reopened.house.db.close)
        self.assertEqual(reopened.discs[6], c.discs[6])

    def test_same_pitch_different_instruments_survive_restart(self):
        c = self.club
        seats = [c.join() for _ in range(9)]
        with patch("orison_club.time.monotonic") as now:
            for step in range(11):
                now.return_value = 10 + step * 0.4
                c.exchange(seats[0], player(flags=8, notes=85))
                c.exchange(seats[8], player(flags=24 if step < 4 else 40, notes=170))
                if step < 9:
                    self.assertFalse(c.discs[0][0])
        expected = bytearray(32)
        expected[0] = 85
        expected[16] = 170
        self.assertEqual(c.discs[0], (1, bytes(expected)))
        reopened = Club(c.path)
        self.addCleanup(reopened.house.db.close)
        self.assertEqual(reopened.discs[0], c.discs[0])

    def test_legacy_record_read_only(self):
        old = self.club.file(3)
        original = bytes([5, 0, 0, 0, 1, 2, 4, 8, 16, 32, 64, 128])
        old.write_bytes(original)
        reopened = Club(self.club.path)
        self.addCleanup(reopened.house.db.close)
        self.assertEqual(reopened.discs[3], (5, original[4:] + bytes(24)))
        self.assertEqual(old.read_bytes(), original)

    def test_instrument_range_and_pause(self):
        with self.assertRaises(ValueError):
            normalize(player(flags=64), 1)
        self.assertEqual(normalize(player(flags=63), 1)[6], 52)

    def test_offers_expire(self):
        a, b = self.club.join(), self.club.join()
        with patch("orison_club.time.monotonic") as now:
            for step in range(26):
                now.return_value = step * 0.5
                self.club.exchange(a, player())
                if step in (3, 10):
                    continue
                # Pause, walk away, leave the venue, change the tune.
                x = 20 if 11 <= step <= 16 else 1
                zone = 2 if 17 <= step <= 20 else 0
                self.club.exchange(
                    b, player(zone, 12 if step == 6 else 8, 1 if step < 23 else 2, x)
                )
            self.assertFalse(self.club.discs[0][0])
            for step in range(26, 42):
                now.return_value = step * 0.5
                self.club.exchange(a, player())
                self.club.exchange(b, player(notes=2))
            self.assertEqual(self.club.discs[0], (1, bytes([1, 2]) + bytes(30)))
            self.assertEqual(self.club.file(0).stat().st_size, 36)

    def test_capacity_with_socket_clients(self):
        server = Server(self.club, port=0)
        self.addCleanup(server.server_close)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(server.shutdown)
        for i in range(18):
            conn = socket.create_connection(server.server_address, timeout=3)
            self.addCleanup(conn.close)
            challenge = read_exact(conn, 40)
            code = "bad" if i == 0 else self.club.code
            conn.sendall(proof(code, challenge, b"visitor"))
            if i in (0, 17):
                self.assertEqual(conn.recv(32), b"")
                continue
            self.assertEqual(read_exact(conn, 32), proof(code, challenge, b"band"))
            key = bytes([i]) * 32
            conn.sendall(hashlib.sha256(key).digest())
            self.assertEqual(read_exact(conn, 1), b"\x01")
            conn.sendall(key)
            raw = player(flags=0) + NONE + IDLE
            conn.sendall(raw[:5])
            conn.sendall(raw[5:])
            seat, count, visible, *_ = HEADER.unpack(read_exact(conn, HEADER.size))
            read_exact(conn, HOME.size + DETAIL.size + FELT.size)
            self.assertEqual((seat, count, visible), (i, i, i))
            self.assertEqual(ROW.unpack(read_exact(conn, ROW.size))[0], 1)

    def test_full_club_blocks_follow_keys_after_server_restart(self):
        def connect(server, identity):
            client = socket.create_connection(server.server_address, timeout=4)
            nonce = read_exact(client, 40)
            code = server.club.code
            client.sendall(proof(code, nonce, b"visitor"))
            self.assertEqual(read_exact(client, 32), proof(code, nonce, b"band"))
            key = bytes([identity]) * 32
            client.sendall(hashlib.sha256(key).digest())
            fresh = read_exact(client, 1)[0]
            client.sendall(key if fresh else hmac.digest(key, nonce, "sha256"))
            return client

        def observe(client, command=NONE):
            client.sendall(player(flags=0) + command + IDLE)
            seat, total, count, *_ = HEADER.unpack(read_exact(client, HEADER.size))
            stats = HOME.unpack(read_exact(client, HOME.size))
            read_exact(client, DETAIL.size + FELT.size)
            nearby = {ROW.unpack(read_exact(client, ROW.size))[0] for _ in range(count)}
            return seat, stats, nearby

        receipts = {}
        for epoch in range(2):
            club = Club(self.club.path)
            with Server(club, port=0) as server:
                thread = threading.Thread(target=server.serve_forever, daemon=True)
                thread.start()
                peers = {}
                try:
                    order = list(range(1, 17))
                    if epoch:
                        order.reverse()
                    seats = {}
                    for identity in order:
                        peers[identity] = connect(server, identity)
                        seats[identity] = observe(peers[identity])[0]
                    if not epoch:
                        for i in range(1, 17, 2):
                            _, stats, _ = observe(
                                peers[i], ACTION.pack(BLOCK, 0, 0, seats[i + 1])
                            )
                            self.assertEqual(stats[5], 9)
                            receipts[i] = stats[-1]
                    for i in order:
                        _, stats, nearby = observe(peers[i])
                        self.assertEqual(stats[-1], receipts.get(i, 0))
                        partner = i + 1 if i % 2 else i - 1
                        self.assertEqual(nearby, set(order) - {seats[partner]})
                    if epoch:
                        _, stats, nearby = observe(
                            peers[1], ACTION.pack(RESTORE, 0, 0, receipts[1])
                        )
                        self.assertEqual(stats[5], 10)
                        self.assertEqual(nearby, set(order))
                        self.assertEqual(observe(peers[2])[2], set(order))
                        self.assertEqual(len(observe(peers[3])[2]), 15)
                finally:
                    for peer in peers.values():
                        peer.close()
                    server.shutdown()
                    thread.join()
            club.house.db.close()

    def test_first_departure_keeps_other_players(self):
        first = self.club.join()
        second = self.club.join()
        self.club.exchange(first, player())
        self.club.exchange(second, player())
        self.club.leave(first)
        seat, count, n, *_ = HEADER.unpack_from(self.club.exchange(second, player()))
        self.assertEqual((seat, count, n), (2, 1, 1))
        late = self.club.join()
        self.assertEqual(late, 3)
        self.assertEqual(
            HEADER.unpack_from(self.club.exchange(late, player()))[:3], (3, 2, 2)
        )

    def test_no_wildcard(self):
        with self.assertRaises(ValueError):
            Server(self.club, "0.0.0.0", 0)
