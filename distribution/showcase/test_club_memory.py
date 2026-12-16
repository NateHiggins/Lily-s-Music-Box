"""Sand-Glass Memory on real club sockets, with only the host clock stepped."""

import struct
from typing import NamedTuple
import unittest

from club_house import ACTION, BLOCK, NONE, STREET
import test_club_avenue_wire as avenue
import test_club_open as public
import test_club_wyrm as glass


MEMORY = 47
JOIN, WATCH, POLL, POINT, FLIP = range(1, 6)
LEAVE, LOOK, JOIN3, JOIN4 = 9, 10, 11, 12
WAITING, COUNTDOWN, PLAY, WIN, LOSS, ABANDONED = 1, 2, 3, 4, 5, 7
WIRE = struct.Struct("<I12BHH16s")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    capacity: int
    attendance: int
    player: int
    tries: int
    matched: int
    first: int
    second: int
    cursor: int
    print_index: int
    token: int
    mask: int
    board: bytes


OFF = Frame(*WIRE.unpack(bytes(36)))


def control(token, tile, serial=1):
    return token << 16 | serial << 4 | tile


class Player(glass.CabinetClient):
    def other_response(self, op, take):
        if op == MEMORY:
            return Frame(*take(WIRE))

    def send(self, kind, generation=0, word=0, *, dial=glass.DIAL, z=35.545, **pose):
        command = ACTION.pack(MEMORY, kind, generation, word)
        return self.exchange(command, dial=dial, z=z, **pose)


class MemoryTests(glass.ClubSockets, unittest.TestCase):
    client = Player

    def gather(self, n):
        self.team = [self.a, self.b] + [self.connect(i) for i in range(3, n + 1)]
        first = self.a.send({2: JOIN, 3: JOIN3, 4: JOIN4}[n])
        self.g = first.generation
        self.assertEqual((first.phase, first.seconds, first.capacity), (WAITING, 20, n))
        self.assertIn(first.print_index, range(6))
        for i, peer in enumerate(self.team[1:]):
            lobby = peer.send(JOIN)
            self.assertEqual((lobby.role, lobby.generation), ((2, 4, 5)[i], self.g))
        self.assertEqual((lobby.phase, lobby.seconds), (COUNTDOWN, 3))
        self.assertEqual(self.a.send(FLIP, self.g, control(1, 2)).board, bytes(16))
        self.live = self.advance(3.)
        self.assertEqual((self.live.phase, self.live.token, self.live.seconds), (PLAY, 1, 15))
        self.assertEqual(self.live.print_index, first.print_index)
        self.assertEqual(self.live.board, bytes(16))

    def advance(self, seconds):
        while seconds > 0.:
            step = min(seconds, 1.)
            seconds -= step
            self.clock.now += step
            frame = self.a.send(POLL, self.g)
            for peer in self.team[1:]:
                other = peer.send(POLL, self.g)
                self.assertEqual(frame._replace(role=other.role), other)
        return frame

    def flip(self, tile):
        peer = self.team[self.live.player]
        self.live = peer.send(FLIP, self.g, control(self.live.token, tile))
        return self.live

    def miss(self):
        # Pick a guaranteed non-match without changing the host shuffle.
        club = self.server.club
        with club.lock:
            deck = club.cabinets[MEMORY].deck
            return next(i for i in range(1, 16) if deck[i] != deck[0])

    def test_duet_can_win_using_only_visible_faces(self):
        self.gather(2)
        seen = {}
        while self.live.phase == PLAY:
            f = self.live
            unseen = [i for i in range(16) if i not in seen]
            if unseen:
                a = unseen[0]
            else:
                a = next(i for i in range(16) if not f.board[i])
            up = self.flip(a)
            self.assertEqual((up.first, up.second, up.player, up.token), (a + 1, 0, 1, f.token + 1))
            self.assertIn(up.board[a], range(1, 9))
            seen[a] = up.board[a]
            b = next((i for i in seen if i != a and seen[i] == seen[a]), None)
            if b is None:
                b = unseen[1]
            peek = self.flip(b)
            seen[b] = peek.board[b]
            self.assertEqual(peek.tries, f.tries + 1)
            self.assertEqual((peek.first, peek.second, peek.player, peek.token),
                             (a + 1, b + 1, 1, up.token))
            self.assertEqual(peek.matched, f.matched + (seen[a] == seen[b]))
            self.assertEqual(peek.mask.bit_count(), peek.matched * 2)
            self.live = self.advance(1.25)
            self.assertEqual((self.live.first, self.live.second), (0, 0))
            for i, face in enumerate(self.live.board):
                self.assertEqual(face, seen[i] if self.live.mask & (1 << i) else 0)
        self.assertEqual((self.live.phase, self.live.matched, self.live.token), (WIN, 8, 0))
        self.assertEqual(self.live.mask, 65535)
        self.assertEqual(sorted(self.live.board), sorted(list(range(1, 9)) * 2))
        self.assertLessEqual(self.live.tries, 16)
        self.assertEqual(self.a.send(POLL, self.g), self.live)
        club = self.server.club
        with club.lock:
            for player in self.team:
                self.assertEqual((player.coins, player.revision), (4, 0))
                self.assertEqual(club.house.cards(player.seat), bytes(6))
                self.assertEqual(club.house.honors(player.seat), 0)

    def test_trio_turns_peek_and_no_early_input(self):
        self.gather(3)
        tile = self.miss()
        up = self.flip(0)
        self.assertEqual(up.player, 1)
        peek = self.flip(tile)
        self.assertEqual(peek.attendance, 0x70)
        self.assertEqual((peek.player, peek.matched, peek.mask), (1, 0, 0))
        self.assertEqual(self.team[2].send(FLIP, self.g, control(3, 8)).board, peek.board)
        self.assertEqual(self.advance(1.23).board, peek.board)
        self.live = self.advance(.03)
        self.assertEqual((self.live.player, self.live.token, self.live.board), (2, 3, bytes(16)))
        self.assertEqual(self.flip(9).player, 0)
        self.assertEqual(self.flip(10).tries, 2)
        self.assertEqual(self.advance(1.25).player, 1)

    def test_quartet_watching_glass_does_not_expose_hidden_faces_or_control(self):
        self.gather(4)
        watcher, aisle = self.connect(5), self.connect(6)
        self.assertEqual(watcher.send(WATCH).role, 3)
        self.assertEqual(self.b.send(FLIP, self.g, control(1, 2)).first, 0)
        up = self.flip(4)
        self.assertEqual(up.attendance, 0xc1)
        self.assertEqual(sum(bool(v) for v in up.board), 1)
        self.assertEqual(watcher.send(POLL, self.g), up._replace(role=3))
        self.assertEqual(watcher.send(FLIP, self.g, control(2, 8)), OFF)
        self.assertEqual(aisle.send(LOOK), up._replace(role=0, generation=0, token=0, attendance=0xc0))
        self.assertEqual(aisle.send(JOIN), OFF)
        self.flip(5)
        self.live = self.advance(1.25)
        self.assertEqual(self.live.player, 2)
        self.assertEqual(self.flip(6).player, 3)
        self.flip(7)
        self.assertEqual(self.advance(1.25).player, 0)
        self.assertEqual(self.team[3].send(POLL, self.g, flags=4), OFF)
        self.assertEqual(self.a.send(POLL, self.g).phase, ABANDONED)

    def test_only_new_actions_for_the_current_generation_seat_and_turn(self):
        self.gather(2)
        for word in (0, 1, control(1, 9, 0)):
            self.assertEqual(self.a.send(FLIP, self.g, word), OFF)
        self.assertEqual(self.a.send(FLIP, self.g ^ 1, control(1, 2)), OFF)
        self.assertEqual(self.a.send(FLIP, self.g, control(3, 8, 4095)), self.live)
        self.assertEqual(self.b.send(FLIP, self.g, control(1, 4)).first, 0)
        pointed = self.a.send(POINT, self.g, control(1, 8, 5))
        self.assertEqual((pointed.cursor, pointed.first), (8, 0))
        for serial in (1, 5):
            self.assertEqual(self.a.send(FLIP, self.g, control(1, 15, serial)), pointed)
        up = self.a.send(FLIP, self.g, control(1, 15, 6))
        self.assertEqual((up.first, up.player, up.token), (16, 1, 2))
        self.assertEqual(self.a.send(FLIP, self.g, control(1, 3, 7)), up)
        repeat = self.b.send(FLIP, self.g, control(2, 15))
        self.assertEqual(repeat, up._replace(role=2))
        self.assertEqual(self.b.send(FLIP, self.g, control(2, 14, 2)).tries, 1)
        self.assertEqual(self.a.send(LEAVE, self.g), OFF)
        self.b.send(LEAVE, self.g)
        old = self.g
        self.gather(2)
        self.assertNotEqual(self.g, old)
        self.assertEqual(self.a.send(FLIP, old, control(1, 0)), OFF)
        self.assertEqual(self.a.send(POLL, self.g), self.live)

    def test_forty_misses_close_the_game(self):
        self.gather(2)
        tile = self.miss()
        for i in range(40):
            self.flip(0)
            self.assertEqual(self.flip(tile).tries, i + 1)
            self.live = self.advance(1.25)
        self.assertEqual((self.live.phase, self.live.token, self.live.board), (LOSS, 0, bytes(16)))
        self.assertEqual(self.a.send(FLIP, self.g, control(81, 9)), self.live)

    def test_point_does_not_reset_time_and_silence_ends_match(self):
        self.gather(2)
        self.flip(4)
        self.advance(14.)
        pointed = self.b.send(POINT, self.g, control(2, 9))
        self.assertEqual(pointed.seconds, 1)
        self.clock.now += 1.
        late = self.b.send(FLIP, self.g, control(2, 3, 2))
        self.assertEqual((late.phase, late.tries, late.board), (ABANDONED, 0, bytes(16)))
        self.b.send(LEAVE, self.g)
        self.a.send(LEAVE, self.g)
        self.gather(2)
        self.clock.now += 1.
        self.a.send(POLL, self.g)
        self.clock.now += .51
        self.assertEqual(self.a.send(POLL, self.g).phase, ABANDONED)

    def test_access_at_counter_and_blocks(self):
        for pose in (dict(zone=STREET), dict(x=15.621), dict(y=.651), dict(y=-.351),
                     dict(x=12.219), dict(z=45.34), dict(flags=4), dict(dial=0),
                     dict(flags=8), dict(ticket=glass.host.TICKET.pack(1, 0, 0, 0))):
            with self.subTest(pose=pose):
                self.assertEqual(self.a.send(JOIN, **pose), OFF)
        self.a.ordinary(ACTION.pack(BLOCK, 0, 0, self.b.seat))
        self.assertEqual(self.a.send(JOIN4, x=15.62, y=.65).phase, WAITING)
        for action in (JOIN, WATCH, LOOK):
            self.assertEqual(self.b.send(action), OFF)
        self.assertEqual(self.connect(3).send(JOIN, x=12.22, y=-.35).role, 2)


class OpenMemoryTests(unittest.TestCase):
    setUp = public.OpenTests.setUp
    serve = public.OpenTests.serve
    socket = public.OpenTests.socket
    login = public.OpenTests.login
    exchange = public.OpenTests.exchange

    def test_open_house_lobby_and_observers(self):
        guests = [self.login(i) for i in range(1, 6)]

        def read(sock, kind):
            _, _, reply, _ = self.exchange(sock, 192, ACTION.pack(MEMORY, kind, 0, 0),
                                           dial=glass.DIAL, tail=36, z=35.545)
            return Frame(*WIRE.unpack(reply))

        first = read(guests[0], JOIN4)
        self.assertEqual((first.phase, first.seconds, first.attendance), (WAITING, 90, 0x90))
        self.assertEqual(read(guests[1], JOIN3), OFF)
        for i in range(1, 4):
            self.assertEqual(read(guests[i], JOIN).role, (2, 4, 5)[i - 1])
        watcher = read(guests[-1], WATCH)
        self.assertEqual((watcher.phase, watcher.role, watcher.attendance), (COUNTDOWN, 3, 0xc1))
        self.assertEqual(watcher.board, bytes(16))

    def test_negotiate_public_openings_after_the_seven_private_card_bytes(self):
        owner, partner = self.login(1), self.login(2)
        outside = avenue.Visitor(self.login(3))
        outside.public = True
        probe = ACTION.pack(0, 0x54, 0, 0)
        outside.view(cmd=ACTION.pack(0, 0x54, 0, 1))
        self.assertEqual(outside.status, 0)
        outside.view(cmd=ACTION.pack(0, 0x53, 0, 0))
        self.assertEqual(outside.status, 232)
        outside.live = outside.enabled = outside.main_road = True

        def enter(sock, kind):
            return self.exchange(sock, 192, ACTION.pack(MEMORY, kind, 0, 0),
                                 dial=glass.DIAL, tail=36, z=35.545)[0]

        host = enter(owner, JOIN3)
        # Even if the machine is waiting, build 76 and the probe itself
        # must get exactly the old seven-byte suffix. The next read would
        # detect a shifted seat or broken traffic frame if it got more.
        for command in (NONE, probe):
            outside.view(cmd=command)
            self.assertEqual(glass.host.read_exact(outside.sock, 7), bytes(7))
        self.assertEqual(outside.status, 236)
        outside.view()
        self.assertEqual(glass.host.read_exact(outside.sock, 8), bytes(7) + b"\x31")
        enter(partner, JOIN)
        outside.view()
        self.assertEqual(glass.host.read_exact(outside.sock, 8), bytes(7) + b"\x32")
        outside.view(cmd=ACTION.pack(BLOCK, 0, 0, host))
        self.assertEqual(glass.host.read_exact(outside.sock, 8), bytes(8))
