"""Fill both station halls over real, loopback-only club connections."""

import hashlib
import socket
import tempfile
import threading
import time
import unittest

from club_house import DETAIL, HOME, NONE
from club_pool import FELT, IDLE
from orison_club import (
    CONSERVATORY,
    HEADER,
    LIMIT,
    LUGGAGE,
    OBSERVE,
    ROW,
    SHOW,
    SILENCE,
    TEND,
    Club,
    Server,
    proof,
    read_exact,
)


class HallsAtCapacity(unittest.TestCase):
    def setUp(self):
        storage = tempfile.TemporaryDirectory()
        self.addCleanup(storage.cleanup)
        club = Club(storage.name)
        self.addCleanup(club.house.db.close)
        self.host = Server(club, "127.0.0.1", 0)
        # Join handlers after clients close, before releasing the temporary DB.
        self.host.daemon_threads = False
        self.addCleanup(self.host.server_close)
        loop = threading.Thread(target=self.host.serve_forever, args=(0.05,))
        loop.start()
        self.addCleanup(loop.join)
        self.addCleanup(self.host.shutdown)

    def connect(self, number):
        sock = socket.create_connection(self.host.server_address, timeout=5)
        self.addCleanup(sock.close)
        code = self.host.club.code
        challenge = read_exact(sock, 40)
        sock.sendall(proof(code, challenge, b"visitor"))
        self.assertEqual(read_exact(sock, 32), proof(code, challenge, b"band"))
        key = bytes([number]) * 32
        sock.sendall(hashlib.sha256(key).digest())
        self.assertEqual(read_exact(sock, 1), b"\x01")
        sock.sendall(key)
        return sock

    def exchange(self, sock, zone, bed=0):
        x, z = [(0, 3), (-1.7, 1.32), (-1.7, -1.15), (1.7, -1.15)][bed]
        dial = TEND | bed if bed else 0
        row = ROW.pack(dial, x, -127, z, 0, zone, 8, 85, 255, 0, 0, 0, 0)
        sock.sendall(row + NONE + IDLE + OBSERVE)
        h = HEADER.unpack(read_exact(sock, HEADER.size))
        self.assertEqual(h[3], zone)
        self.assertEqual(h[8], SILENCE)
        read_exact(sock, HOME.size + DETAIL.size + FELT.size + SHOW.size)
        rows = list(ROW.iter_unpack(read_exact(sock, ROW.size * h[2])))
        self.assertTrue(all(r[5] == zone and r[6] & 8 == 0 and r[7] == 85 for r in rows))
        return h[0], h[5], {r[0] for r in rows}

    def test_two_full_halls_mid_chorus_switch_and_departure(self):
        peers = [self.connect(i + 1) for i in range(LIMIT)]
        seats = []
        zones = [CONSERVATORY, LUGGAGE] * (LIMIT // 2)
        for sock, zone in zip(peers, zones):
            seats.append(self.exchange(sock, zone)[0])
        self.assertEqual(len(set(seats)), LIMIT)

        def check_seating():
            for i, sock in enumerate(peers):
                seat, mask, nearby = self.exchange(sock, zones[i])
                self.assertEqual(seat, seats[i])
                expected = {s for s, z in zip(seats, zones) if z == zones[i]}
                self.assertSetEqual(nearby, expected)
                self.assertEqual(mask, 15 if zones[i] == CONSERVATORY else 0)

        for i, bed in enumerate([1, 2, 3]):
            self.exchange(peers[i * 2], CONSERVATORY, bed)
        check_seating()
        zones[-1] = CONSERVATORY
        self.assertEqual(self.exchange(peers[-1], CONSERVATORY)[1], 15)
        check_seating()
        peers[0].close()
        deadline = time.monotonic() + 2
        while True:
            _, mask, nearby = self.exchange(peers[2], CONSERVATORY)
            if seats[0] not in nearby or time.monotonic() >= deadline:
                break
        self.assertNotIn(seats[0], nearby)
        self.assertEqual(mask, 0)
        self.assertEqual(len(nearby), LIMIT // 2)
        self.assertEqual(self.exchange(peers[1], LUGGAGE)[2], set(seats[1:-1:2]))
