"""Private club calls over real loopback TCP. No audio hardware or recordings."""

from concurrent.futures import ThreadPoolExecutor
import hashlib
import hmac
import socket
import struct
import tempfile
import threading
import time
from typing import NamedTuple
import unittest

from club_house import ACTION, ARCADE, BLOCK, DETAIL, HOME, NONE, STREET
from club_pool import FELT, IDLE
from orison_club import Club, HEADER, OBSERVE, ROW, SHOW, Server, proof, read_exact

# Decode independently of the server implementation. These are optional tails,
# never present after ordinary actions, even when someone is calling this seat.
VOICE = 38
HANG, ASK, POLL = range(3)
CLOSED, WAITING, ACTIVE = range(3)
SIZE = struct.Struct("<H")
REPLY = struct.Struct("<BIIH")
SAMPLE = b"\x81\x7f"


class Reply(NamedTuple):
    state: int
    token: int
    peer: int
    data: bytes


OFF = Reply(CLOSED, 0, 0, b"")


class Phone:
    def __init__(self, sock):
        self.sock = sock
        self.beat()

    def packet(self, command, *, x=0, zone=STREET, flags=0):
        row = ROW.pack(0, x, 0, 0, 0, zone, flags, 0, 255, 0, 0, 0, 0)
        return row + command + IDLE + OBSERVE

    def read_world(self):
        def take(layout):
            return layout.unpack(read_exact(self.sock, layout.size))

        self.seat, _, count, *_ = take(HEADER)
        self.wallet = take(HOME)
        read_exact(self.sock, DETAIL.size + FELT.size + SHOW.size)
        self.seen = {take(ROW)[0] for _ in range(count)}

    def beat(self, command=NONE, **pose):
        self.sock.sendall(self.packet(command, **pose))
        self.read_world()

    def call(self, kind, peer, token=0, pcm=b"", **pose):
        base = self.packet(ACTION.pack(VOICE, kind, token, peer.seat), **pose)
        self.sock.sendall(base + SIZE.pack(len(pcm)) + pcm)
        self.read_world()
        state, own, target, n = REPLY.unpack(read_exact(self.sock, REPLY.size))
        if n > 4800 or n % 2:
            raise AssertionError(f"Invalid PCM16 size {n}")
        return Reply(state, own, target, read_exact(self.sock, n))


class VoiceTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.club = Club(folder.name)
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
        self.a, self.b = self.join(1), self.join(2)
        self.a.beat()

    def wait_for_leave(self, seat=None):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            with self.club.lock:
                if not self.club.rows or (
                    seat is not None and seat not in self.club.rows
                ):
                    return
            time.sleep(0.01)
        self.fail("Server retained a departed seat")

    def join(self, household, returning=False):
        sock = socket.create_connection(self.server.server_address, timeout=5)
        self.addCleanup(sock.close)
        challenge = read_exact(sock, 40)
        sock.sendall(proof(self.club.code, challenge, b"visitor"))
        self.assertEqual(
            read_exact(sock, 32), proof(self.club.code, challenge, b"band")
        )
        secret = bytes([household]) * 32
        sock.sendall(hashlib.sha256(secret).digest())
        self.assertEqual(read_exact(sock, 1), bytes([int(not returning)]))
        sock.sendall(hmac.digest(secret, challenge, "sha256") if returning else secret)
        return Phone(sock)

    def ask(self, caller, peer):
        reply = caller.call(ASK, peer)
        self.assertIn(reply.state, (WAITING, ACTIVE))
        self.assertNotEqual(reply.token, 0)
        self.assertEqual((reply.peer, reply.data), (peer.seat, b""))
        return reply.token

    def connect(self, a, b):
        first, second = self.ask(a, b), self.ask(b, a)
        self.assertEqual(a.call(POLL, b, first), Reply(ACTIVE, first, b.seat, b""))
        self.assertEqual(b.call(POLL, a, second), Reply(ACTIVE, second, a.seat, b""))
        return first, second

    def test_sixteen_clients_eight_simultaneous_private_calls(self):
        phones = [self.a, self.b] + [self.join(i) for i in range(3, 17)]
        seats = {p.seat for p in phones}
        self.assertEqual(len(seats), 16)
        with ThreadPoolExecutor(max_workers=16) as workers:

            def together(action):
                gate = threading.Barrier(16, timeout=5)

                def invoke(i):
                    gate.wait()
                    return action(phones[i], phones[i ^ 1], i)

                return list(workers.map(invoke, range(16)))

            together(lambda phone, peer, i: phone.beat())
            together(lambda phone, peer, i: phone.beat())
            for p in phones:
                self.assertEqual(p.seen, seats)
            tokens = together(lambda phone, peer, i: self.ask(phone, peer))

            def exchange(payload):
                replies = together(
                    lambda p, peer, i: p.call(POLL, peer, tokens[i], payload[i])
                )
                for i, reply in enumerate(replies):
                    self.assertEqual(reply[:3], (ACTIVE, tokens[i], phones[i ^ 1].seat))
                return [r.data for r in replies]

            silent = [b""] * 16
            self.assertEqual(exchange(silent), silent)
            for samples in (2400, 1):
                frames = [struct.pack("<h", -16000 + i) * samples for i in range(16)]
                # Either thread can acquire the host lock first. One empty
                # poll drains the second writer's frame in each pair.
                sent, drained = exchange(frames), exchange(silent)
                for i in range(16):
                    self.assertEqual(sent[i] + drained[i], frames[i ^ 1])
                self.assertEqual(exchange(silent), silent)
            self.assertEqual(
                together(lambda p, peer, i: p.call(HANG, peer, tokens[i])), [OFF] * 16
            )
            together(lambda phone, peer, i: phone.beat())
            for p in phones:
                self.assertEqual(p.seen, seats)
                self.assertEqual(p.wallet[1], 4)

    def test_pre_consent_audio_cannot_be_delivered_later(self):
        a, b = self.a, self.b
        first = self.ask(a, b)
        self.assertEqual(
            a.call(POLL, b, first, SAMPLE), Reply(WAITING, first, b.seat, b"")
        )
        b.beat()
        second = self.ask(b, a)
        # A still hasn't heard that B agreed. Its first active reply must
        # not retrospectively authorize the bytes sent with that request.
        self.assertEqual(
            a.call(POLL, b, first, SAMPLE), Reply(ACTIVE, first, b.seat, b"")
        )
        self.assertEqual(b.call(POLL, a, second), Reply(ACTIVE, second, a.seat, b""))
        self.assertEqual(a.call(POLL, b, first, SAMPLE).data, b"")
        self.assertEqual(b.call(POLL, a, second), Reply(ACTIVE, second, a.seat, SAMPLE))

    def test_hangup_discards_unread_audio_and_late_packets(self):
        a, b = self.a, self.b
        old, other = self.connect(a, b)
        self.assertEqual(a.call(POLL, b, old, SAMPLE).state, ACTIVE)
        self.assertEqual(a.call(HANG, b, old), OFF)
        self.assertEqual(b.call(POLL, a, other), OFF)
        first, second = self.connect(a, b)
        self.assertNotEqual(first, old)
        self.assertNotEqual(second, other)
        self.assertEqual(a.call(POLL, b, old, SAMPLE), OFF)
        self.assertEqual(b.call(HANG, a, other), OFF)
        self.assertEqual(b.call(POLL, a, second), Reply(ACTIVE, second, a.seat, b""))
        self.assertEqual(a.call(POLL, b, first), Reply(ACTIVE, first, b.seat, b""))

    def test_unanswered_call_is_not_mutual_consent(self):
        a, b = self.a, self.b
        first = self.ask(a, b)
        b.beat()
        self.assertEqual(a.call(HANG, b, first), OFF)
        second = self.ask(b, a)
        self.assertEqual(a.call(POLL, b, first, SAMPLE), OFF)
        self.assertEqual(b.call(POLL, a, second), Reply(WAITING, second, a.seat, b""))

    def test_hangup_while_peer_is_in_the_middle_of_a_frame(self):
        a, b = self.a, self.b
        first, second = self.connect(a, b)
        frame = a.packet(ACTION.pack(VOICE, POLL, first, b.seat))
        # Reading a split length or body on one connection must not hold
        # the club lock. The partner can still disconnect the call.
        a.sock.sendall(frame + SIZE.pack(2) + SAMPLE[:1])
        self.assertEqual(b.call(HANG, a, second), OFF)
        a.sock.sendall(SAMPLE[1:] + a.packet(NONE))
        a.read_world()
        self.assertEqual(read_exact(a.sock, REPLY.size), bytes(REPLY.size))
        a.read_world()
        self.assertEqual(a.seen, {a.seat, b.seat})
        self.connect(a, b)

    def test_returning_household_needs_new_permission(self):
        a, b = self.a, self.b
        first, second = self.connect(a, b)
        self.assertEqual(b.call(POLL, a, second, SAMPLE).state, ACTIVE)
        b.sock.close()
        self.wait_for_leave(b.seat)
        replacement = self.join(2, returning=True)
        self.assertNotEqual(replacement.seat, b.seat)
        self.assertEqual(a.call(POLL, b, first), OFF)
        self.assertEqual(replacement.call(POLL, a, second, SAMPLE), OFF)
        self.assertEqual(a.call(POLL, replacement, first), OFF)
        self.connect(a, replacement)

    def test_wrong_peer_or_token_cannot_listen_or_end_a_call(self):
        a, b, c = self.a, self.b, self.join(3)
        a.beat()
        first, second = self.connect(a, b)
        self.assertEqual(a.call(POLL, b, first, SAMPLE).state, ACTIVE)
        self.assertEqual(c.call(POLL, a, second, SAMPLE), OFF)
        self.assertEqual(c.call(HANG, b, first), OFF)
        self.assertEqual(b.call(POLL, c, second), OFF)
        self.assertEqual(b.call(POLL, a, second), Reply(ACTIVE, second, a.seat, SAMPLE))
        self.assertEqual(a.call(POLL, b, first), Reply(ACTIVE, first, b.seat, b""))

    def test_invalid_targets_and_ordinary_block(self):
        a, b = self.a, self.b
        self.assertEqual(a.call(ASK, a), OFF)
        self.assertEqual(a.call(ASK, b, x=12.1), OFF)
        self.assertEqual(a.call(ASK, b, zone=ARCADE), OFF)
        self.assertEqual(a.call(ASK, b, flags=4), OFF)
        a.beat()
        first, second = self.connect(a, b)
        self.assertEqual(a.call(POLL, b, first, SAMPLE).state, ACTIVE)
        a.beat(ACTION.pack(BLOCK, 0, 0, b.seat))
        self.assertEqual(a.wallet[5], 9)
        self.assertEqual(b.call(POLL, a, second), OFF)
        self.assertNotIn(a.seat, b.seen)
        self.assertEqual(b.call(ASK, a), OFF)
        self.assertEqual(a.call(ASK, b), OFF)

    def test_moving_away_or_pausing_revokes_before_delivery(self):
        a, b = self.a, self.b
        for change in (
            {"x": 12.1}, {"zone": ARCADE}, {"flags": 4}, {"zone": 254}, {"zone": 255},
        ):
            with self.subTest(change=change):
                first, second = self.connect(a, b)
                self.assertEqual(a.call(POLL, b, first, SAMPLE).state, ACTIVE)
                self.assertEqual(b.call(POLL, a, second, SAMPLE, **change), OFF)
                self.assertEqual(a.call(POLL, b, first), OFF)
                b.beat()

    def test_return_to_ordinary_packets_is_a_hangup(self):
        a, b = self.a, self.b
        first, second = self.connect(a, b)
        self.assertEqual(a.call(POLL, b, first, SAMPLE).state, ACTIVE)
        # The original polling path must receive exactly the original reply
        # size. Pipeline two packets to catch even a zero-filled voice tail.
        b.sock.sendall(b.packet(NONE) * 2)
        for _ in range(2):
            b.read_world()
            self.assertEqual(b.seen, {a.seat, b.seat})
        self.assertEqual(a.call(POLL, b, first, SAMPLE), OFF)
        self.assertEqual(b.call(POLL, a, second), OFF)
        self.connect(a, b)

    def test_stale_heartbeat_cannot_refresh_an_old_call(self):
        a, b = self.a, self.b
        first, second = self.connect(a, b)
        self.assertEqual(b.call(POLL, a, second, SAMPLE).state, ACTIVE)
        with self.club.lock:
            self.club.last[a.seat] -= 5
        self.assertEqual(a.call(POLL, b, first), OFF)
        self.assertEqual(b.call(POLL, a, second), OFF)

    def test_invalid_frame_lengths_close_only_sender(self):
        for household, n in enumerate((1, 4802), 3):
            with self.subTest(size=n):
                bad = self.join(household)
                frame = bad.packet(ACTION.pack(VOICE, ASK, 0, self.a.seat))
                bad.sock.sendall(frame + SIZE.pack(n) + bytes(n))
                with self.assertRaises((EOFError, ConnectionError)):
                    read_exact(bad.sock, 1)
                self.wait_for_leave(bad.seat)
                self.a.beat()
                self.assertNotIn(bad.seat, self.a.seen)
        self.connect(self.a, self.b)
