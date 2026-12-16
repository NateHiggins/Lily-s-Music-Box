"""WYRM-STACK on real, isolated club sockets. Only the game clock is stepped."""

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
from unittest.mock import patch

from club_house import ACTION, ARCADE, BLOCK, BUY, INVITE, DETAIL, HOME, NONE, STREET
from club_pool import CUE, FELT, IDLE
import orison_club as host

# Read the optional tail independently of the server implementation.
DIAL = 1 << 18
WYRM = 39
JOIN, WATCH, POLL, UP, RIGHT, DOWN, LEFT, PULSE, LEAVE = range(1, 10)
WAITING, COUNTDOWN, PLAY, WON, CRASHED, OVERFLOW, ABANDONED = range(1, 8)
LOOK = 10
STEER, PRESS, RAIL = range(1, 4)
REPLY = struct.Struct("<I8BI384s")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    score: int
    slams: int
    left: int
    paid: int
    heading: int
    audience: int
    tick: int
    cells: bytes

    def tiles(self, value):
        return {(i % 32, i // 32) for i, n in enumerate(self.cells) if n == value}


OFF = Frame(*REPLY.unpack(bytes(400)))


class Clock:
    sleep = staticmethod(time.sleep)

    def __init__(self):
        self.now = time.monotonic()
        self.wall = time.time()

    def time(self):
        return self.wall

    def monotonic(self):
        return self.now


class CabinetClient:
    def __init__(self, sock):
        self.sock = sock
        self.ordinary()

    def exchange(
        self, command, *, dial=0, x=14., y=.02, z=41.685, zone=ARCADE,
        flags=0, mask=0, cue=IDLE, ticket=host.OBSERVE,
    ):
        # Hall-local z 51.48 minus the Vantry Arcade world offset of 9.795 m.
        row = host.ROW.pack(dial, x, y, z, 0, zone, flags, mask, 255, 0, 0, 0, 0)
        self.sock.sendall(row + command + cue + ticket)

        def take(layout):
            return layout.unpack(host.read_exact(self.sock, layout.size))

        header = take(host.HEADER)
        self.seat = header[0]
        wallet = take(HOME)
        self.revision, self.coins = wallet[:2]
        self.result = wallet[5]
        host.read_exact(self.sock, DETAIL.size + FELT.size + host.SHOW.size)
        self.rows = {r[0]: r for r in (take(host.ROW) for _ in range(header[2]))}
        if command[0] == WYRM:
            return Frame(*take(REPLY))
        return self.other_response(command[0], take)

    def other_response(self, op, take):
        return None

    def ordinary(self, command=NONE, **pose):
        self.exchange(command, **pose)

    def send(self, kind, generation=0, sequence=0, *, dial=DIAL, **pose):
        return self.exchange(ACTION.pack(WYRM, kind, generation, sequence), dial=dial, **pose)


class ClubSockets:
    client = CabinetClient

    def setUp(self):
        self.clock = Clock()
        for module in (host, host.club_wyrm):
            timer = patch.object(module, "time", self.clock)
            timer.start()
            self.addCleanup(timer.stop)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        club = host.Club(folder.name)
        self.addCleanup(club.house.db.close)
        self.server = host.Server(club, "127.0.0.1", 0)
        self.server.daemon_threads = False
        self.addCleanup(self.server.server_close)
        thread = threading.Thread(target=self.server.serve_forever, args=(.02,))
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        self.a, self.b = self.connect(1), self.connect(2)

    def connect(self, number, returning=False):
        sock = socket.create_connection(self.server.server_address, timeout=5)
        self.addCleanup(sock.close)
        code = self.server.club.code
        challenge = host.read_exact(sock, 40)
        sock.sendall(host.proof(code, challenge, b"visitor"))
        self.assertEqual(host.read_exact(sock, 32), host.proof(code, challenge, b"band"))
        key = bytes([number]) * 32
        sock.sendall(hashlib.sha256(key).digest())
        self.assertEqual(host.read_exact(sock, 1), bytes([int(not returning)]))
        sock.sendall(hmac.digest(key, challenge, "sha256") if returning else key)
        return self.client(sock)

    def pair(self):
        first = self.a.send(JOIN)
        self.assertNotEqual(first.generation, 0)
        self.assertEqual((first.phase, first.role), (WAITING, STEER))
        second = self.b.send(JOIN)
        self.assertEqual((second.phase, second.role), (COUNTDOWN, PRESS))
        self.assertEqual(first.generation, second.generation)
        return first.generation


class WyrmTests(ClubSockets, unittest.TestCase):
    def advance(self, generation, seconds, *watchers):
        # Keep renewing each socket. No board, score or role writes.
        while seconds > 0:
            hop = min(seconds, .48)
            seconds -= hop
            self.clock.now += hop
            first = self.a.send(POLL, generation)
            other = self.b.send(POLL, generation)
            self.assertEqual(first.cells, other.cells)
            for client in watchers:
                spectator = client.send(POLL, generation)
                self.assertEqual(spectator, first._replace(role=RAIL, paid=0))
        return first

    def test_first_turn_and_divided_controls(self):
        g = self.pair()
        self.assertEqual(self.a.send(DOWN, g, 1).phase, COUNTDOWN)
        self.b.send(PULSE, g, 1)
        start = self.advance(g, 3.01)
        self.assertEqual((start.phase, start.tick, start.slams), (PLAY, 0, 0))
        self.assertEqual(start.tiles(5), {(16, 6)})
        self.assertEqual(start.tiles(4), {(15, 6), (14, 6)})
        self.assertEqual(start.tiles(3), {(20, 6)})
        self.assertEqual(len(start.tiles(2)), 4)
        self.a.send(PULSE, g, 2)
        self.b.send(LEFT, g, 2)
        self.assertEqual(self.a.send(POLL, g), start)
        raised = self.b.send(UP, g, 3)
        self.assertEqual(raised.tiles(2), {(x, y - 1) for x, y in start.tiles(2)})
        for seq in (3, 2, 0):
            self.b.send(DOWN, g, seq)
            self.assertEqual(self.b.send(POLL, g), raised)
        self.a.send(LEFT, g, 3)  # no reversal
        first = self.advance(g, .24)
        self.assertEqual(first.tiles(5), {(17, 6)})
        self.a.send(DOWN, g, 4)
        self.a.send(UP, g, 4)  # duplicate sequence, different payload
        second = self.advance(g, .24)
        self.assertEqual((second.heading, second.tiles(5)), (DOWN, {(17, 7)}))
        self.b.send(PULSE, g, 5)
        locked = self.a.send(POLL, g)
        self.assertEqual(locked.slams, 1)
        self.assertEqual(len(locked.tiles(1)), 4)
        self.assertIn(0, {x for x, _ in locked.tiles(1)})

    def test_sixteen_clients_share_one_round(self):
        clients = [self.a, self.b] + [self.connect(i) for i in range(3, 17)]
        seats = {c.seat for c in clients}
        self.assertEqual(len(seats), 16)
        # Race all clients for the two controls. Refused players must not
        # become spectators automatically or acquire control by guessing IDs.
        with ThreadPoolExecutor(max_workers=16) as workers:
            gate = threading.Barrier(16, timeout=5)

            def join(client):
                gate.wait()
                return client.send(JOIN)

            attempts = list(workers.map(join, clients))
            self.assertEqual(attempts.count(OFF), 14)
            self.a, self.b = [
                clients[next(i for i, f in enumerate(attempts) if f.role == role)]
                for role in (STEER, PRESS)
            ]
            g = next(f.generation for f in attempts if f.role == STEER)
            audience = [c for c in clients if c not in (self.a, self.b)]
            self.assertEqual(audience[0].send(POLL, g), OFF)
            watched = list(workers.map(lambda c: c.send(WATCH), audience))
            self.assertTrue(all(f.role == RAIL and f.generation == g for f in watched))
            for _ in range(7):
                self.clock.now += .45
                frames = list(workers.map(lambda c: c.send(POLL, g), clients))
            # A watcher polled before the two operators may still see the
            # countdown. Read again without advancing time to compare frames.
            frames = list(workers.map(lambda c: c.send(POLL, g), clients))
            reference = frames[0]
            self.assertEqual((reference.phase, reference.audience), (PLAY, 14))
            for c, frame in zip(clients, frames):
                self.assertEqual(frame, reference._replace(role=frame.role))
                self.assertEqual(set(c.rows), seats)
                self.assertEqual(c.coins, 4)
            for seq, kind in enumerate((PULSE, DOWN, UP), 1):
                audience[0].send(kind, g, seq)
            self.assertEqual(self.a.send(POLL, g), reference._replace(role=STEER))
            self.assertEqual(audience[1].send(LEAVE, g), OFF)
            self.assertEqual(self.b.send(POLL, g).audience, 13)

    def win(self, watcher, paid, partner_paid=None):
        g = self.pair()
        self.assertEqual(watcher.send(WATCH).role, RAIL)
        start = self.advance(g, 3.01, watcher)
        self.assertEqual(start.phase, PLAY)
        self.b.send(PULSE, g, 1)
        eaten = self.advance(g, .96, watcher)
        self.assertEqual((eaten.tick, eaten.score, eaten.slams), (4, 1, 1))
        # Carve all four pink tiles after moving the new square up a row.
        self.b.send(UP, g, 2)
        across = self.advance(g, 1.92, watcher)
        self.assertEqual((across.tick, across.score, across.phase), (12, 3, PLAY))
        self.a.send(DOWN, g, 1)
        self.advance(g, .24, watcher)
        self.a.send(LEFT, g, 2)
        # The fifth drift happens between steps thirteen and fourteen.
        last = self.advance(g, .48, watcher)
        self.assertEqual((last.tick, last.score, last.phase), (15, 5, WON))
        self.assertEqual(last.tiles(5), {(26, 7)})
        self.assertEqual(last.paid, paid)
        self.assertEqual(self.b.send(POLL, g).paid, paid if partner_paid is None else partner_paid)
        self.assertEqual(watcher.send(POLL, g).paid, 0)
        return g

    def test_payout_replay_cooldown_and_rejoin(self):
        watcher = self.connect(3)
        g = self.win(watcher, 1)
        self.assertEqual((self.a.coins, self.b.coins, watcher.coins), (5, 5, 4))
        revs = (self.a.revision, self.b.revision)
        self.a.send(LEFT, g, 2)
        self.b.send(PULSE, g, 3)
        self.assertEqual((self.a.coins, self.b.coins), (5, 5))
        self.assertEqual((self.a.revision, self.b.revision), revs)
        self.clock.now += 7.
        self.b.sock.close()
        self.wait_departure(self.b.seat)
        self.b = self.connect(2, returning=True)
        self.assertEqual(self.b.coins, 5)
        self.assertEqual(self.b.send(PULSE, g, 4), OFF)
        first_award = self.clock.wall
        self.clock.wall = first_award + 299.99
        self.assertNotEqual(self.win(watcher, 0), g)
        self.assertEqual((self.a.coins, self.b.coins, watcher.coins), (5, 5, 4))
        self.assertEqual((self.a.revision, self.b.revision), revs)
        self.clock.now += 7.
        self.clock.wall = first_award + 300.
        self.win(watcher, 1)
        self.assertEqual((self.a.coins, self.b.coins, watcher.coins), (6, 6, 4))

    def test_cap_only_affects_the_full_wallet(self):
        watcher = self.connect(3)
        # Set up the two edge balances in this fixture's private database.
        # The real sockets drive both rounds and an intervening purchase.
        club = self.server.club
        with club.lock, club.house.db as db:
            db.executemany(
                "UPDATE resident SET pennies=? WHERE id=?",
                [(239, club.house.people[self.a.seat]), (240, club.house.people[self.b.seat])],
            )
        original = self.b.revision
        self.win(watcher, 1, partner_paid=0)
        self.assertEqual((self.a.coins, self.b.coins, watcher.coins), (240, 240, 4))
        self.assertEqual(self.b.revision, original)
        self.clock.now += 7.
        self.b.ordinary(ACTION.pack(BUY, 0, original, 0))
        self.assertEqual((self.b.result, self.b.coins), (1, 238))
        self.win(watcher, 0, partner_paid=1)
        self.assertEqual((self.a.coins, self.b.coins, watcher.coins), (240, 239, 4))

    def wait_departure(self, seat):
        deadline = time.monotonic() + 3.
        while time.monotonic() < deadline:
            with self.server.club.lock:
                if seat not in self.server.club.rows:
                    return
            time.sleep(.01)
        self.fail("Departed player retained")

    def test_shared_crash_no_reward(self):
        g = self.pair()
        self.advance(g, 3.01)
        self.a.send(UP, g, 1)
        result = self.advance(g, 7 * .24)
        self.assertEqual((result.phase, result.score, result.paid), (CRASHED, 0, 0))
        self.assertEqual(self.b.send(POLL, g), result._replace(role=PRESS))
        self.assertEqual((self.a.coins, self.b.coins), (4, 4))

    def test_authority_and_reach(self):
        self.assertEqual(self.a.send(WATCH), OFF)
        for change in (
            {"x": 12.}, {"x": 16.}, {"y": 1.}, {"y": -1.}, {"z": 51.48},
            {"zone": STREET}, {"zone": 255}, {"flags": 4}, {"dial": 0},
            {"dial": DIAL | 1}, {"ticket": host.TICKET.pack(host.JOIN, 0, 0, 0)},
            {"cue": CUE.pack(1, 2, 0, 0, 0., 0., 0)},
        ):
            with self.subTest(change=change):
                self.assertEqual(self.a.send(JOIN, **change), OFF)
        for kind, gen, seq in ((JOIN, 123, 0), (JOIN, 0, 1), (255, 0, 0), (PULSE, 1, 5)):
            self.assertEqual(self.a.send(kind, gen, seq), OFF)
        self.a.ordinary(dial=DIAL)
        self.b.ordinary(dial=DIAL)
        g = self.pair()
        stray = self.connect(3)
        self.assertEqual(stray.send(POLL, g), OFF)
        self.assertEqual(stray.send(LEAVE, g), OFF)
        self.assertEqual(stray.send(PULSE, g, 1), OFF)
        self.assertEqual(stray.send(WATCH).role, RAIL)
        self.assertEqual(self.a.send(POLL, g).phase, COUNTDOWN)

    def test_stale_controls_cannot_operate_a_new_round(self):
        old = self.pair()
        self.assertEqual(self.b.send(LEAVE, old), OFF)
        self.clock.now += 7.
        g = self.pair()
        self.assertNotEqual(g, old)
        before = self.advance(g, 3.01)
        for kind in (UP, PULSE, LEAVE):
            self.assertEqual(self.b.send(kind, old, 90), OFF)
        self.assertEqual(self.a.send(POLL, g), before)
        self.assertEqual(self.b.send(PULSE, g, 1).slams, 1)

    def test_release_immediate_on_pause_exit_or_ordinary_heartbeat(self):
        for change in ({"flags": 4}, {"zone": 254}, {"x": 20.}, None):
            with self.subTest(change=change):
                g = self.pair()
                if change:
                    self.assertEqual(self.b.send(POLL, g, **change), OFF)
                else:
                    self.b.ordinary()
                self.assertEqual(self.a.send(POLL, g).phase, ABANDONED)
                self.assertEqual(self.b.send(POLL, g), OFF)
                self.clock.now += 7.
                self.a.ordinary()
                self.b.ordinary()

    def test_heartbeat_and_wait_expiry(self):
        waiting = self.a.send(JOIN)
        for _ in range(49):
            self.clock.now += .42
            self.a.send(POLL, waiting.generation)
        self.assertEqual(self.a.send(POLL, waiting.generation).phase, ABANDONED)
        self.clock.now += 7.
        self.assertEqual(self.a.send(POLL, waiting.generation), OFF)
        g = self.pair()
        for _ in range(6):
            self.clock.now += .4
            last = self.a.send(POLL, g)
        self.assertEqual(last.phase, ABANDONED)
        self.assertEqual(self.b.send(POLL, g), OFF)

    def test_disconnect_during_play_and_no_silent_seat_replacement(self):
        observer = self.connect(3)
        g = self.pair()
        self.assertEqual(observer.send(WATCH).role, RAIL)
        self.advance(g, 3.01, observer)
        self.a.sock.close()
        self.wait_departure(self.a.seat)
        self.assertEqual(self.b.send(POLL, g).phase, ABANDONED)
        self.assertEqual(observer.send(POLL, g).phase, ABANDONED)
        returning = self.connect(1, returning=True)
        self.assertNotEqual(returning.seat, self.a.seat)
        self.assertEqual(returning.send(POLL, g), OFF)
        self.assertEqual(returning.send(WATCH), OFF)
        self.assertEqual(returning.send(JOIN), OFF)
        self.assertEqual(observer.send(JOIN), OFF)
        self.assertEqual(observer.send(POLL, g).role, RAIL)
        self.assertEqual((returning.coins, self.b.coins, observer.coins), (4, 4, 4))

    def test_spectator_must_explicitly_watch_again_after_reconnect(self):
        watcher = self.connect(3)
        g = self.pair()
        self.assertEqual(watcher.send(WATCH).role, RAIL)
        watcher.sock.close()
        self.wait_departure(watcher.seat)
        returning = self.connect(3, returning=True)
        self.assertNotEqual(watcher.seat, returning.seat)
        self.assertEqual(returning.send(POLL, g), OFF)
        self.assertEqual(returning.send(JOIN), OFF)
        self.assertEqual(self.a.send(POLL, g).audience, 0)
        self.assertEqual(returning.send(WATCH).role, RAIL)
        self.assertEqual(self.a.send(WATCH), OFF)
        self.assertEqual(self.b.send(WATCH), OFF)
        self.assertEqual(self.a.send(POLL, g).role, STEER)
        self.assertEqual(self.b.send(POLL, g).role, PRESS)
        self.assertEqual(returning.send(POLL, g).role, RAIL)

    def test_live_glass_from_the_aisle_never_enrols_or_moves(self):
        viewer = self.connect(3)
        self.assertEqual(viewer.send(LOOK), OFF)
        first = self.a.send(JOIN)
        self.assertEqual(viewer.send(LOOK), first._replace(role=0, generation=0))
        g = first.generation
        self.b.send(JOIN)
        frame = self.advance(g, 3.26)
        self.clock.now += .28
        self.assertEqual(viewer.send(LOOK), frame._replace(role=0, generation=0))
        self.assertEqual(viewer.send(UP, g, 1), OFF)
        self.assertEqual(viewer.send(LOOK, z=51.48), OFF)
        self.assertEqual(self.a.send(POLL, g).audience, 0)
        viewer.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(viewer.send(LOOK), OFF)

    def test_an_apartment_invitation_cannot_end_a_duet(self):
        caller = self.connect(3)
        g = self.pair()
        caller.ordinary(ACTION.pack(INVITE, 0, caller.revision, self.a.seat))
        self.assertNotEqual(caller.result, 1)
        self.assertEqual(self.a.send(POLL, g).phase, COUNTDOWN)
        self.assertEqual(self.b.send(POLL, g).phase, COUNTDOWN)

    def test_blocks_separate_players_and_watchers(self):
        spectator = self.connect(3)
        g = self.pair()
        self.assertEqual(spectator.send(WATCH).role, RAIL)
        spectator.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(spectator.result, 9)
        self.assertEqual(spectator.send(WATCH), OFF)
        self.assertNotIn(self.a.seat, spectator.rows)
        self.assertEqual(self.b.send(POLL, g).audience, 0)
        self.b.ordinary(ACTION.pack(BLOCK, 0, 0, self.a.seat))
        self.assertEqual(self.b.result, 9)
        self.assertEqual(self.a.send(POLL, g).phase, ABANDONED)
        self.clock.now += 7.
        self.assertEqual(self.a.send(JOIN).phase, WAITING)
        self.assertEqual(self.b.send(JOIN), OFF)
        self.assertEqual(self.b.send(WATCH), OFF)
