"""Exercise the real private club and Open House sockets. Only the club clock is stepped."""

import math
import struct
from typing import NamedTuple
import unittest

from club_house import ACTION, ARCADE, BLOCK, HOME, NONE, STREET
from club_pool import IDLE
import test_club_open as public
import test_club_wyrm as glass

ORBIT = 46
JOIN, WATCH, POLL, AIM, HOLD, RELEASE, CANCEL = range(1, 8)
LEAVE, LOOK, JOIN3, JOIN4 = 9, 10, 11, 12
WAITING, COUNTDOWN, PLAY, WIN, ABANDONED = 1, 2, 3, 4, 7
TIE, HELD, AIR, TOUCHED = 1, 2, 4, 8
QUERY = ACTION.pack(0, 0x4F, 0, 0)
WIRE = struct.Struct("<I12B4f4H4H4H4BI")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    attendance: int
    capacity: int
    player: int
    round: int
    toss: int
    hand: int
    flags: int
    result: int
    star: int
    clock: float
    aim: float
    charge: float
    elapsed: float
    scores: tuple
    accuracy: tuple
    runs: tuple
    ranks: tuple
    token: int


def read(values):
    return Frame(*values[:17], values[17:21], values[21:25], values[25:29],
                 values[29:33], values[33])


OFF = read(WIRE.unpack(bytes(64)))


def control(token, serial, mm):
    return (token << 20) | (serial << 10) | (mm + 300)


class Player(glass.CabinetClient):
    def other_response(self, op, take):
        if op == ORBIT:
            return read(take(WIRE))

    def send(self, kind, generation=0, sequence=0, *, dial=glass.DIAL, z=39.655, **pose):
        command = ACTION.pack(ORBIT, kind, generation, sequence)
        return self.exchange(command, dial=dial, z=z, **pose)


class OrbitTests(glass.ClubSockets, unittest.TestCase):
    client = Player

    def seat_players(self, count):
        self.team = [self.a, self.b] + [self.connect(i) for i in range(3, count + 1)]
        waiting = self.a.send({2: JOIN, 3: JOIN3, 4: JOIN4}[count])
        self.assertEqual((waiting.phase, waiting.seconds, waiting.capacity), (WAITING, 20, count))
        self.g = waiting.generation
        for i, peer in enumerate(self.team[1:]):
            frame = peer.send(JOIN)
            self.assertEqual((frame.role, frame.generation), ((2, 4, 5)[i], self.g))
        self.assertEqual((frame.phase, frame.seconds), (COUNTDOWN, 3))
        self.watcher = self.connect(6)
        self.assertEqual(self.watcher.send(WATCH).role, 3)
        for _ in range(3):
            self.tick(1.)
        self.assertEqual((self.live.phase, self.live.token, self.live.seconds), (PLAY, 1, 25))

    def tick(self, seconds):
        self.clock.now += seconds
        frames = [peer.send(POLL, self.g) for peer in self.team + [self.watcher]]
        self.live = frames[0]
        for frame in frames[1:]:
            self.assertEqual(frame, self.live._replace(role=frame.role))
        return self.live

    def throw(self, mm, power=.2):
        peer = self.team[self.live.player]
        token = self.live.token
        wind = peer.send(HOLD, self.g, control(token, 1, mm))
        self.assertTrue(wind.flags & HELD)
        self.clock.now += power * 1.45
        toss = peer.send(RELEASE, self.g, control(token, 2, mm))
        self.assertAlmostEqual(toss.charge, power, places=5)
        self.assertTrue(toss.flags & AIR)
        self.assertFalse(toss.flags & (TOUCHED | HELD))
        self.assertEqual(toss.scores, self.live.scores)
        # Refresh all people before checking the first frame after the lip.
        self.tick(0.)
        landing = self.tick(.5 + .28 * power + .04)
        self.assertTrue(landing.flags & TOUCHED)
        self.assertEqual(self.tick(.02).scores, landing.scores)
        self.tick(.79)
        return landing

    def test_physical_glass_and_hello(self):
        for change in (dict(x=15.621), dict(x=12.219), dict(z=49.45), dict(y=-.351),
                       dict(y=.651), dict(zone=STREET), dict(dial=0), dict(flags=4),
                       dict(flags=8), dict(ticket=glass.host.TICKET.pack(1, 0, 0, 0))):
            with self.subTest(change=change):
                self.assertEqual(self.a.send(JOIN, **change), OFF)
        club = self.server.club
        row = glass.host.ROW.pack(0, 14., 0., 39.655, 0., ARCADE, 0, 0, 255, 0, 0, 0, 0)
        normal = club.exchange(self.a.seat, row, NONE)
        for command in (QUERY, ACTION.pack(0, 0x4F, 0, 1), NONE):
            reply = club.exchange(self.a.seat, row, command)
            self.assertEqual(len(reply), len(normal))
            self.assertEqual(reply[7], 128 if command == QUERY else 0)
        self.assertEqual(self.a.send(JOIN4, x=12.22, y=-.35).phase, WAITING)
        self.assertEqual(self.b.send(JOIN, x=15.62, y=.65).attendance, 0xa0)

    def test_duet_doubles_all_tiers_moving_pegs_and_no_currency(self):
        self.seat_players(2)
        for round_no, x in enumerate((-.228, .132, 0.), 1):
            power = .2 + .3 * (round_no - 1)
            for player in (0, 1):
                for hand in (0, 1):
                    view = self.live
                    self.assertEqual((view.round, view.player, view.toss, view.hand),
                                     (round_no, player, hand, hand))
                    star = (2, 5, 7)[round_no - 1]
                    self.assertEqual(view.star, star)
                    if player:
                        self.assertEqual(self.throw(300, .5).result, 0)
                    else:
                        contact = view.clock + power * 1.45 + .5 + .28 * power
                        sway = (round_no - 1) * .018 * math.sin(contact * 2.2 + round_no - 1)
                        hit = self.throw(round((x + sway) * 1000), power)
                        self.assertEqual(hit.result, star)
                        self.assertLessEqual(hit.accuracy[0], 5)
                        self.assertEqual(hit.scores[0] - view.scores[0], round_no * 20)
        self.assertEqual((self.live.phase, self.live.player, self.live.seconds), (WIN, 0, 6))
        self.assertEqual(self.live.scores, (240, 0, 0, 0))
        self.assertEqual(self.live.ranks, (0, 1, 255, 255))
        for p in self.team + [self.watcher]:
            self.assertEqual((p.coins, p.revision), (4, 0))

    def test_trio_sudden_death_repeated_equal_precision(self):
        self.seat_players(3)
        for _ in range(18):
            self.assertEqual(self.throw(300, .5).result, 0)
        self.assertEqual((self.live.flags, self.live.star, self.live.player), (TIE, 0, 0))
        for mm in (10, -10, 20):
            self.throw(mm)
        self.assertEqual(self.live.accuracy, (100, 100, 200, 0))
        self.assertEqual(self.live.player, 0)
        self.assertEqual(self.throw(36).result, 0)
        self.assertEqual(self.throw(34).result, 1)
        self.assertEqual((self.live.phase, self.live.player), (WIN, 1))
        self.assertEqual(self.live.ranks, (1, 0, 2, 255))
        self.assertEqual(self.live.runs, (2, 2, 1, 0))
        self.assertEqual(self.live.scores, (0, 0, 0, 0))

    def test_four_turns_observer_privacy_disconnect(self):
        self.seat_players(4)
        visitor = self.connect(7)
        self.assertEqual(self.live.attendance, 0xc1)
        self.assertEqual(visitor.send(LOOK), self.live._replace(
            generation=0, role=0, attendance=0xc0, token=0))
        self.assertEqual(visitor.send(JOIN), OFF)
        self.assertEqual(self.watcher.send(HOLD, self.g, control(1, 1, 0)), OFF)
        self.assertEqual(visitor.send(WATCH).role, 3)
        self.assertEqual(visitor.send(LEAVE, self.g), OFF)
        for player in range(4):
            self.assertEqual(self.live.player, player)
            for _ in range(2):
                self.assertEqual(self.throw(0).result, 1)
        self.assertEqual((self.live.round, self.live.scores), (2, (20, 20, 20, 20)))
        self.assertEqual(self.a.send(POLL, self.g, flags=4), OFF)
        self.assertEqual(self.b.send(POLL, self.g).phase, ABANDONED)

    def test_sequence_order_cancel_and_no_late_throw(self):
        self.seat_players(2)
        for bad in (0, control(0, 1, 0), control(1, 0, 0), control(1, 1, 301), 0xffffffff):
            self.assertEqual(self.a.send(AIM, self.g, bad), OFF)
        self.assertEqual(self.b.send(HOLD, self.g, control(1, 1, 22)).flags, 0)
        self.assertEqual(self.a.send(AIM, self.g ^ 1, control(1, 1, 0)), OFF)
        self.assertEqual(self.a.send(HOLD, self.g, control(2, 1, 0)).flags, 0)
        aimed = self.a.send(AIM, self.g, control(1, 1, -300))
        self.assertAlmostEqual(aimed.aim, -.3)
        self.assertEqual(self.a.send(HOLD, self.g, control(1, 1, 300)), aimed)
        self.a.send(HOLD, self.g, control(1, 2, -200))
        self.assertAlmostEqual(self.tick(.725).charge, .5)
        self.a.send(HOLD, self.g, control(1, 3, 0))  # repeated press cannot reset time
        self.assertAlmostEqual(self.tick(.87).charge, .9)
        cancelled = self.a.send(CANCEL, self.g, control(1, 4, 0))
        self.assertEqual((cancelled.flags, cancelled.charge), (0, 0.))
        self.assertEqual(self.a.send(RELEASE, self.g, control(1, 5, 20)), cancelled)
        self.a.send(HOLD, self.g, control(1, 6, 0))
        self.tick(.29)
        self.a.send(RELEASE, self.g, control(1, 7, 0))
        self.tick(.75)
        second = self.tick(.7)
        self.assertEqual((second.token, second.scores[0]), (2, 10))
        self.assertEqual(self.a.send(HOLD, self.g, control(1, 8, 20)), second)
        self.assertEqual(self.throw(-228).scores[0], 30)

    def test_heartbeat_and_turn_limit(self):
        self.seat_players(2)
        for _ in range(24):
            self.tick(1.)
        self.assertEqual(self.tick(1.).phase, ABANDONED)
        for p in self.team + [self.watcher]:
            p.send(LEAVE, self.g)
        self.a.send(JOIN)
        fresh = self.b.send(JOIN)
        self.assertNotEqual(fresh.generation, self.g)
        self.clock.now += 1.
        self.a.send(POLL, fresh.generation)
        self.clock.now += .51
        self.assertEqual(self.a.send(POLL, fresh.generation).phase, ABANDONED)


class OpenOrbitTests(unittest.TestCase):
    # Same TCP protocol as the other four cabinets, including the Sit In tail.
    setUp = public.OpenTests.setUp
    serve = public.OpenTests.serve
    socket = public.OpenTests.socket
    login = public.OpenTests.login
    exchange = public.OpenTests.exchange

    def test_open_hello_lobby_legacy_directory_and_blocks(self):
        owner, other, passer = [self.login(i) for i in (1, 2, 3)]
        host = glass.host
        row = host.ROW.pack(0, 14., 0., 39.655, 0., ARCADE, 0, 0, 255, 0, 0, 0, 0)
        for command, bit in ((QUERY, 128), (NONE, 0)):
            owner.sendall(row + command + IDLE + host.OBSERVE + bytes(1))
            header = host.HEADER.unpack(host.read_exact(owner, host.HEADER.size))
            self.assertEqual(header[4], bit)
            host.read_exact(owner, HOME.size + public.DETAIL.size + public.FELT.size +
                            host.SHOW.size + host.ROW.size * header[2] + 32)

        def join(sock, kind):
            seat, _, reply, board = self.exchange(
                sock, 192, ACTION.pack(ORBIT, kind, 0, 0), dial=glass.DIAL, tail=64, z=39.655)
            self.assertEqual(board[7], 0)
            return seat, read(WIRE.unpack(reply))

        seat, frame = join(owner, JOIN4)
        self.assertEqual((frame.phase, frame.seconds), (WAITING, 90))
        for social in (0, 128):
            self.assertEqual(self.exchange(passer, social)[3][7], 0)
        self.assertEqual(self.exchange(passer, 192)[3][7], 9 << 1)
        self.assertEqual(join(other, JOIN)[1].attendance, 0xa0)
        self.assertEqual(self.exchange(passer, 193)[3][7], 10 << 1 | 1)
        self.exchange(passer, 194)
        self.exchange(passer, command=ACTION.pack(BLOCK, 0, 0, seat))
        self.assertEqual(self.exchange(passer, 192)[3][7], 0)
        self.assertEqual(join(passer, WATCH)[1], OFF)
        self.assertEqual(join(passer, JOIN)[1], OFF)
