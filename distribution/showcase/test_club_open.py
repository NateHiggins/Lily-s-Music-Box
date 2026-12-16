"""Open House on local TCP sockets and isolated, temporary account databases."""

from contextlib import closing
import hashlib
import hmac
import ipaddress
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

import club_open
from club_house import ACTION, ARCADE, BLOCK, BUY, DETAIL, FILE_REPORT, GIVE, HOME, INVITE, NONE, SWAP
from club_pool import IDLE, FELT
import orison_club as host

CODE = b"open-house-v1"
ENROL, LEAVE, LEFT, RIGHT = 1, 2, 3, 4
GAMES = ((39, 41.685, 400), (40, 30.085, 48), (43, 36.755, 64), (44, 40.425, 272))


class OpenTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name)
        self.club = host.Club(self.path, open_house=True)
        self.addCleanup(self.club.house.db.close)
        self.serve()

    def serve(self, tls=None):
        self.hub = host.Server(self.club, port=0, tls=tls)
        self.hub.daemon_threads = False
        self.addCleanup(self.hub.server_close)
        worker = threading.Thread(target=self.hub.serve_forever, args=(.025,))
        worker.start()
        self.addCleanup(worker.join)
        self.addCleanup(self.hub.shutdown)

    def socket(self, tls=None):
        conn = socket.create_connection(self.hub.server_address, timeout=4)
        self.addCleanup(conn.close)
        if tls:
            conn = tls.wrap_socket(conn, server_hostname="localhost")
            self.addCleanup(conn.close)
        return conn

    def login(self, n, *, tls=None, returning=False, wrong_key=False):
        sock = self.socket(tls)
        challenge = host.read_exact(sock, 40)
        sock.sendall(hmac.digest(CODE, challenge + CODE + b"visitor", "sha256"))
        self.assertEqual(host.read_exact(sock, 32), hmac.digest(CODE, challenge + CODE + b"band", "sha256"))
        key = hmac.digest(bytes([n]) * 32, CODE + challenge[:16], "sha256")
        sock.sendall(hashlib.sha256(key).digest())
        self.assertEqual(host.read_exact(sock, 1), bytes([int(not returning)]))
        if wrong_key:
            key = b"x" * 32
        sock.sendall(hmac.digest(key, challenge, "sha256") if returning else key)
        return sock

    def exchange(self, sock, social=0, command=NONE, *, z=36., dial=0, tail=0, zone=ARCADE):
        pose = host.ROW.pack(dial, 14., 0., z, 0., zone, 0, 0, 255, 0, 0, 0, 0)
        sock.sendall(pose + command + IDLE + host.OBSERVE + bytes([social]))
        header = host.HEADER.unpack(host.read_exact(sock, host.HEADER.size))
        wallet = HOME.unpack(host.read_exact(sock, HOME.size))
        host.read_exact(sock, DETAIL.size + FELT.size + host.SHOW.size)
        host.read_exact(sock, header[2] * host.ROW.size)
        reply = host.read_exact(sock, tail)
        social = host.read_exact(sock, 32)
        self.assertEqual(header[1], social[4])
        return header[0], wallet, reply, social

    def wait_leave(self, seat):
        deadline = time.monotonic() + 3.
        while time.monotonic() < deadline:
            with self.club.lock:
                if seat not in self.club.rows:
                    return
            time.sleep(.01)
        self.fail("lingering seat")

    def test_separate_credentials_and_households(self):
        private = host.Club(self.path)
        self.addCleanup(private.house.db.close)
        self.assertNotEqual(private.house.salt, self.club.house.salt)
        self.assertEqual(self.club.path, self.path / "open-house")
        for code in (private.code, club_open.CODE):
            with closing(self.socket()) as bad:
                nonce = host.read_exact(bad, 40)
                bad.sendall(hmac.digest(code.encode(), nonce + b"club25visitor", "sha256"))
                self.assertEqual(bad.recv(32), b"")
        with closing(self.login(1)) as a:
            seat, home, _, _ = self.exchange(a)
            self.assertEqual(home[1], 4)
            _, paid, _, _ = self.exchange(a, command=ACTION.pack(BUY, 0, home[0], 0))
            self.assertEqual(paid[1], 2)
        self.wait_leave(seat)
        wrong = self.login(1, returning=True, wrong_key=True)
        self.assertEqual(wrong.recv(1), b"")
        returning = self.login(1, returning=True)
        self.assertEqual(self.exchange(returning)[1][1], 2)
        self.assertEqual(private.house.db.execute("SELECT count(*) FROM resident").fetchone(), (0,))

    def test_no_targeted_trades_visits_or_audio(self):
        a, b = self.login(1), self.login(2)
        seat, home, _, _ = self.exchange(a)
        other = self.exchange(b)[0]
        wallet = self.exchange(a, command=ACTION.pack(BUY, 0, home[0], 0))[1]
        for op in (GIVE, *range(SWAP, INVITE + 1)):
            refused = self.exchange(a, command=ACTION.pack(op, 0, wallet[0], other))[1]
            self.assertEqual((refused[5], refused[6]), (2, 0))
            self.assertEqual(refused[:5], wallet[:5])
        self.assertEqual(self.exchange(b)[1][6], 0)
        self.assertFalse(self.club.house.pending)
        pose = host.ROW.pack(0, 14., 0., 36., 0., ARCADE, 0, 0, 255, 0, 0, 0, 0)
        a.sendall(pose + ACTION.pack(host.club_voice.VOICE, 1, 0, other))
        self.assertEqual(a.recv(1), b"")
        self.wait_leave(seat)
        self.assertFalse(self.club.lines.ends)

    def test_cabinet_lobby_after_each_reply_and_report_privacy(self):
        for n, (op, z, length) in enumerate(GAMES):
            a, b = self.login(n * 2 + 1), self.login(n * 2 + 2)
            seat, _, game, board = self.exchange(
                a, command=ACTION.pack(op, 12, 0, 0), z=z, dial=1 << 18, tail=length
            )
            self.assertEqual((game[4], game[5], board[n]), (1, 1, 0))
            self.assertEqual(game[8 if op == 39 else 6], 90)
            visitor, _, _, invited = self.exchange(b, z=z)
            self.assertEqual((invited[n], invited[4]), (0x41, 2))
            _, wallet, _, hidden = self.exchange(b, command=ACTION.pack(FILE_REPORT, 1, 0, seat), z=z)
            self.assertEqual((wallet[5], hidden[n], hidden[4]), (30, 0, 1))
            a.close()
            b.close()
            self.wait_leave(seat)
            self.wait_leave(visitor)
        self.assertEqual(self.club.house.db.execute("SELECT count(*) FROM desk_case").fetchone(), (4,))

    def test_chorus_cadence_consent_and_next_round(self):
        a, b, late = self.login(1), self.login(2), self.login(3)
        seat, home, _, lobby = self.exchange(a, ENROL)
        self.assertEqual(lobby[5:9], bytes([1, 15, 1, 1]))
        self.assertEqual(lobby[16:], bytes(16))
        self.assertEqual(self.exchange(b, ENROL)[3][8], 2)
        self.assertEqual(self.exchange(late, LEFT)[3][7], 0)
        with self.club.lock:
            self.club.chorus.deadline = time.monotonic()
        playing = self.exchange(a)[3]
        self.assertEqual(playing[5:9], bytes([2, 18, 1, 2]))
        notes = playing[16:]
        self.assertTrue(all(n in (1, 2) for n in notes))
        self.assertEqual(self.exchange(b)[3][16:], notes)
        self.assertEqual(self.exchange(late, ENROL)[3][7], 0)
        first = self.exchange(a, notes[0] + 2)[3]
        self.assertEqual((first[9], first[10], int.from_bytes(first[12:16], "little")), (1, 1, seat))
        self.assertEqual(self.exchange(b, notes[0] + 2)[3][12:16], bytes(4))
        for n in range(1, 11):
            time.sleep(.125)
            self.exchange(a, notes[n] + 2)
            if n < 10:
                self.exchange(b, notes[n] + 2)
        board = self.exchange(late)[3]
        self.assertEqual(board[7:12], bytes([0, 2, 0, 11, 1]))
        with self.club.lock:
            self.club.chorus.deadline = time.monotonic()
        finished = self.exchange(late, LEFT)[3]
        self.assertEqual(finished[5:12], bytes([3, 7, 0, 2, 0, 11, 1]))
        blocked = self.exchange(b, command=ACTION.pack(BLOCK, 0, 0, seat))[3]
        self.assertEqual(blocked[8:12], bytes([1, 10, 10, 1]))
        self.assertEqual(self.exchange(a)[1][:5], home[:5])
        with self.club.lock:
            self.club.chorus.deadline = time.monotonic()
        new = self.exchange(late)[3]
        self.assertEqual(new[5:10], bytes([1, 15, 1, 1, 0]))
        self.assertEqual(self.exchange(late, LEAVE)[3][5:16], bytes(11))

    def test_tls_loopback(self):
        exe = shutil.which("openssl")
        if not exe:
            local = Path("C:/Program Files/Git/ucrt64/bin/openssl.exe")
            if not local.is_file():
                self.skipTest("openssl not installed for generating disposable test certificate")
            exe = str(local)
        cert, key = self.path / "localhost.crt", self.path / "localhost.key"
        subprocess.run([exe, "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                        "-keyout", key, "-out", cert, "-days", "1", "-subj", "/CN=localhost",
                        "-addext", "subjectAltName=DNS:localhost"], capture_output=True, check=True)
        context = club_open.context(cert, key)
        club_open.check_bind(ipaddress.IPv4Address("192.168.1.10"), context)
        self.serve(context)
        verified = ssl.create_default_context(cafile=cert)
        a = self.login(1, tls=verified)
        self.assertEqual(self.exchange(a, ENROL)[3][5:9], bytes([1, 15, 1, 1]))

    def test_no_implicit_network_bind(self):
        with self.assertRaises(ValueError):
            club_open.context(None, self.path / "empty")
        for ip in ("0.0.0.0", "192.168.1.1", "10.0.0.1", "198.51.100.7"):
            with self.assertRaises(ValueError):
                host.Server(self.club, ip, 0)


class OpenRules(unittest.TestCase):
    def test_strike_rate_wrong_note_and_finish(self):
        game = club_open.StreetChorus()
        game.action(1, ENROL, 0.)
        game.action(1, game.notes[0] + 2, 15.)
        game.action(1, game.notes[1] + 2, 15.119)
        self.assertEqual(game.scores[1], 1)
        game.action(1, 5 - game.notes[1], 15.12)
        self.assertEqual(game.scores[1], 0)
        for n, note in enumerate(game.notes):
            game.action(1, note + 2, 15.24 + n * .12)
        game.action(1, RIGHT, 18.)
        self.assertEqual(game.scores[1], 16)

    def test_worker_bound_and_rate(self):
        gate = club_open.Admission()
        ip = "192.168.0.10"
        with patch("club_open.time.monotonic", return_value=0.):
            for _ in range(3):
                for _ in range(4):
                    self.assertTrue(gate.reserve(ip))
                self.assertFalse(gate.reserve(ip))
                for _ in range(4):
                    gate.release(ip)
            self.assertFalse(gate.reserve(ip))
        with patch("club_open.time.monotonic", return_value=30.):
            self.assertTrue(gate.reserve(ip))
            for _ in range(23):
                self.assertTrue(gate.reserve("127.0.0.1"))
            self.assertFalse(gate.reserve("127.0.0.1"))
