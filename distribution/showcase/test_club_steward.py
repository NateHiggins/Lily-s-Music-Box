"""Exercise the live private club and a second process running the host's desk."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import re
import hmac
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import time
import unittest

from club_house import ACCEPT, ACTION, BUY, DETAIL, FLAT, HOME, INVITE, VISIT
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

# Assert the public wire contract independently of the implementation.
REPORT = 37
FILED, DUPLICATE, UNSEEN = 30, 31, 33
CLOSED = (EOFError, ConnectionError)


class Listener:
    """One socket, one household. Derive revisions and seats only from replies."""

    def __init__(self, conn):
        self.conn = conn
        self.rev = 0

    def poll(self, op=0, item=0, target=0, *, flat=False):
        location = (ROOM, 1.8, -73.8, -3.1, 0, FLAT) if flat else (0, 0, 0, 0, 0, 0)
        pose = ROW.pack(*location, 0, 0, 255, 0, 0, 0, 0)
        command = ACTION.pack(op, item, 0 if op == REPORT else self.rev, target)
        self.conn.sendall(pose + command + IDLE + OBSERVE)
        header = HEADER.unpack(read_exact(self.conn, HEADER.size))
        self.seat = header[0]
        wallet = HOME.unpack(read_exact(self.conn, HOME.size))
        self.rev, self.coins, self.owned = wallet[:3]
        self.result, self.direction, _, self.peer, self.ticket = wallet[5:]
        self.kind, self.shared, _, _ = DETAIL.unpack(read_exact(self.conn, DETAIL.size))
        read_exact(self.conn, FELT.size + SHOW.size)
        self.visible = {
            ROW.unpack(read_exact(self.conn, ROW.size))[0] for _ in range(header[2])
        }
        self.visible.discard(self.seat)  # The server echoes our own public pose.
        return self.result


class StewardTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.records = folder.name
        self.club = Club(self.records)
        self.addCleanup(self.club.house.db.close)
        self.server = Server(self.club, port=0)
        self.addCleanup(self.server.server_close)
        thread = threading.Thread(
            target=self.server.serve_forever, args=(0.02,), daemon=True
        )
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        self.addCleanup(self.wait_for_leave)
        self.a = self.join(1)
        self.b = self.join(2)
        self.c = self.join(3)
        self.a.poll()
        self.assertEqual(self.a.visible, {self.b.seat, self.c.seat})

    def wait_for_leave(self, seat=None):
        # Handler cleanup follows socket shutdown on a different thread.
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            with self.club.lock:
                if (
                    not self.club.rows
                    or seat is not None
                    and seat not in self.club.rows
                ):
                    return
            time.sleep(0.01)
        self.fail("Server kept a disconnected seat")

    def join(self, household, *, returning=False):
        conn = socket.create_connection(self.server.server_address, timeout=5)
        self.addCleanup(conn.close)
        challenge = read_exact(conn, 40)
        conn.sendall(proof(self.club.code, challenge, b"visitor"))
        self.assertEqual(
            read_exact(conn, 32), proof(self.club.code, challenge, b"band")
        )
        secret = bytes([household]) * 32
        conn.sendall(hashlib.sha256(secret).digest())
        self.assertEqual(read_exact(conn, 1), bytes([int(not returning)]))
        conn.sendall(hmac.digest(secret, challenge, "sha256") if returning else secret)
        player = Listener(conn)
        player.poll()
        return player

    def desk(self, *args):
        command = [
            sys.executable,
            "-B",
            str(Path(__file__).with_name("club_desk.py")),
            "--records",
            self.records,
            *map(str, args),
        ]
        result = subprocess.run(
            command, check=True, capture_output=True, text=True, timeout=10
        )
        return result.stdout

    def test_full_club_parallel_slips_and_seat_replacement(self):
        players = [self.a, self.b, self.c] + [self.join(i) for i in range(4, 17)]

        def round_trip(group):
            list(workers.map(lambda person: person.poll(), group))
            list(workers.map(lambda person: person.poll(), group))

        with ThreadPoolExecutor(max_workers=16) as workers:
            round_trip(players)
            seats = {p.seat for p in players}
            self.assertEqual(len(seats), 16)
            for player in players:
                self.assertEqual(player.visible, seats - {player.seat})
            gate = threading.Barrier(16, timeout=5)

            def simultaneous(index):
                gate.wait()
                if index % 2:
                    return players[index].poll()
                reason = 1 + (index // 2) % 4
                return players[index].poll(REPORT, reason, players[index + 1].seat)

            results = list(workers.map(simultaneous, range(16)))
            self.assertEqual(results[::2], [FILED] * 8)
            self.assertEqual(results[1::2], [0] * 8)
            summary = self.desk("list")
            self.assertEqual(summary.count(" reported seat "), 8)
            round_trip(players)
            for n, player in enumerate(players):
                self.assertEqual(player.visible, seats - {player.seat, players[n ^ 1].seat})
            # The filing order is intentionally nondeterministic. Resolve the
            # live household by the case actually returned to this host.
            match = re.search(r"#(\d+)  Open[^\n]*\n[^\n]*Seat 1 reported seat 2\b", summary)
            self.assertIsNotNone(match)
            case = int(match[1])
            self.desk("suspend", case, 30)
            self.wait_for_leave(self.b.seat)
            unaffected = [self.a, *players[2:]]
            replacement = self.join(17)
            round_trip([*unaffected, replacement])
            full = (seats - {self.b.seat}) | {replacement.seat}
            self.assertEqual(self.a.visible, full - {self.a.seat})
            self.assertEqual(replacement.visible, full - {replacement.seat})
            for n in range(2, 16):
                self.assertEqual(
                    players[n].visible, full - {players[n].seat, players[n ^ 1].seat}
                )
                self.assertEqual(players[n].coins, 4)
            self.assertEqual(self.desk("list").count("  Open  /"), 7)
            self.assertEqual(self.desk("list").count("  Suspended  /"), 1)

    def expect_removal(self):
        # An idle player must be removed without having to send a heartbeat.
        self.b.conn.settimeout(2)
        with self.assertRaises(CLOSED):
            read_exact(self.b.conn, 1)
        self.wait_for_leave(self.b.seat)
        with self.assertRaises(CLOSED):
            self.join(2, returning=True)

    def test_report_ends_shared_flat_and_dismissal_keeps_personal_block(self):
        a, b, c = self.a, self.b, self.c
        self.assertEqual(a.poll(INVITE, target=b.seat), 1)
        self.assertEqual(b.poll(ACCEPT, target=a.ticket), 1)
        self.assertEqual(b.kind, VISIT)
        a.poll(flat=True)
        b.poll(flat=True)
        a.poll(flat=True)
        self.assertTrue(a.shared and b.shared)
        self.assertEqual(a.visible, {b.seat})
        self.assertEqual(a.poll(REPORT, 1, b.seat, flat=True), FILED)
        b.poll(flat=True)
        for player in (a, b):
            self.assertFalse(player.visible)
            self.assertFalse(player.direction)
            self.assertFalse(player.shared)
        summary = self.desk("inspect", 1)
        self.assertIn("Unwanted contact", summary)
        self.assertIn("Private", summary)
        self.desk("dismiss", 1)
        self.assertIn("Dismissed", self.desk("list", "--all"))
        # A host dismissal cannot undo A's block or remove B from the club.
        c.poll()
        a.poll()
        b.poll()
        c.poll()
        self.assertEqual(c.visible, {a.seat, b.seat})
        self.assertEqual(a.visible, {c.seat})
        self.assertEqual(b.visible, {c.seat})

    def test_suspension_removes_idle_player_and_lift_preserves_household(self):
        a, b, c = self.a, self.b, self.c
        self.assertEqual(b.poll(BUY, 2), 1)
        self.assertEqual((b.owned, b.coins), (4, 2))
        self.assertEqual(a.poll(REPORT, 2, b.seat), FILED)
        # Filing alone cannot sanction the subject. B can invite C.
        self.assertEqual(b.poll(INVITE, target=c.seat), 1)
        old_invitation = b.ticket
        c.poll()
        self.assertEqual((c.peer, c.direction), (b.seat, 2))
        self.desk("suspend", 1, 60)
        self.expect_removal()
        a.poll()
        c.poll()
        a.poll()
        self.assertEqual(c.direction, 0)
        self.assertEqual(c.visible, {a.seat})
        self.assertEqual(a.visible, {c.seat})
        self.desk("lift", 1)
        guest = self.join(2, returning=True)
        self.assertNotEqual(guest.seat, b.seat)
        self.assertEqual((guest.owned, guest.coins, guest.direction), (4, 2, 0))
        self.assertNotEqual(c.poll(ACCEPT, target=old_invitation), 1)
        a.poll()
        c.poll()
        self.assertEqual(c.visible, {a.seat, guest.seat})
        self.assertEqual(a.visible, {c.seat})

    def test_independent_reports_need_independent_lifts(self):
        a, b, c = self.a, self.b, self.c
        self.assertEqual(a.poll(REPORT, 3, b.seat), FILED)
        self.assertEqual(c.poll(REPORT, 4, b.seat), FILED)
        self.desk("suspend", 1, 60)
        self.desk("suspend", 2, 10)
        self.expect_removal()
        self.assertIn("#2", self.desk("lift", 1))
        with self.assertRaises(CLOSED):
            self.join(2, returning=True)
        self.desk("lift", 2)
        a.poll()
        c.poll()
        guest = self.join(2, returning=True)
        self.assertFalse(guest.visible)
        a.poll()
        self.assertEqual(a.visible, {c.seat})

    def test_recent_departure_cannot_evade_report_or_transfer_it_to_a_newcomer(self):
        a, b = self.a, self.b
        b.conn.close()
        self.wait_for_leave(b.seat)
        newcomer = self.join(4)
        # A has not received the newcomer's pose yet.
        self.assertEqual(a.poll(REPORT, 1, newcomer.seat), UNSEEN)
        self.assertIn(newcomer.seat, a.visible)
        self.assertEqual(a.poll(REPORT, 3, b.seat), FILED)
        self.assertEqual(a.poll(REPORT, 3, b.seat), DUPLICATE)
        self.assertIn("Unfair dealing", self.desk("list"))
        self.desk("suspend", 1, 60)
        with self.assertRaises(CLOSED):
            self.join(2, returning=True)
        newcomer.poll()
        a.poll()
        self.assertIn(newcomer.seat, a.visible)
        self.assertIn(a.seat, newcomer.visible)

    def test_old_seat_report_blocks_a_returning_households_new_invitation(self):
        a, b = self.a, self.b
        b.conn.close()
        self.wait_for_leave(b.seat)
        returning = self.join(2, returning=True)
        self.assertNotEqual(b.seat, returning.seat)
        self.assertEqual(returning.poll(INVITE, target=a.seat), 1)
        a.poll()
        self.assertEqual((a.direction, a.peer), (2, returning.seat))
        self.assertEqual(a.poll(REPORT, 1, b.seat), FILED)
        self.assertFalse(a.direction)
        self.assertNotIn(returning.seat, a.visible)
        returning.poll()
        self.assertFalse(returning.direction)
        self.assertNotIn(a.seat, returning.visible)
        self.assertEqual(a.poll(REPORT, 4, returning.seat), DUPLICATE)
        self.assertIn(f"reported seat {b.seat}", self.desk("inspect", 1))
