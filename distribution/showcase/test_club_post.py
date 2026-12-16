"""Postmaster on private and open club sockets, stepping only the club clock."""

import json
from pathlib import Path
import struct
from typing import NamedTuple
import unittest

from club_house import ACTION, BLOCK, STREET
import test_club_avenue_wire as avenue
import test_club_open as public
import test_club_wyrm as glass


# Independent client layout. Neither a future address nor a household ID is sent.
POST = 68
JOIN, WATCH, POLL, POINT, SEND = range(1, 6)
LEAVE, LOOK, JOIN3, JOIN4 = 9, 10, 11, 12
WAITING, COUNTDOWN, PLAY, WIN, LOSS, ABANDONED = 1, 2, 3, 4, 5, 7
ROLES = (1, 2, 4, 5)
WIRE = struct.Struct("<I13B4s")


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    capacity: int
    attendance: int
    player: int
    sent: int
    right: int
    letter: int
    cursor: int
    answer: int
    mark: int
    token: int
    hints: bytes


OFF = Frame(*WIRE.unpack(bytes(21)))


def control(token, box, serial=1):
    return token << 16 | serial << 5 | box


class Player(glass.CabinetClient):
    def other_response(self, op, take):
        if op == POST:
            return Frame(*take(WIRE))

    def send(self, kind, generation=0, word=0, *, dial=glass.DIAL, z=31.325, **pose):
        command = ACTION.pack(POST, kind, generation, word)
        return self.exchange(command, dial=dial, z=z, **pose)


class PostTests(glass.ClubSockets, unittest.TestCase):
    client = Player

    def gather(self, size):
        self.team = [self.a, self.b] + [self.connect(i) for i in range(3, size + 1)]
        first = self.a.send({2: JOIN, 3: JOIN3, 4: JOIN4}[size])
        self.g = first.generation
        self.assertEqual((first.phase, first.role, first.capacity, first.seconds),
                         (WAITING, 1, size, 20))
        self.assertEqual((first.letter, first.answer, first.token), (0, 0, 0))
        for i, member in enumerate(self.team[1:], 1):
            lobby = member.send(JOIN)
            self.assertEqual((lobby.role, lobby.generation), (ROLES[i], self.g))
        self.assertEqual((lobby.phase, lobby.seconds), (COUNTDOWN, 3))
        early = self.a.send(SEND, self.g, control(1, 4))
        self.assertEqual((early.letter, early.mark, early.answer), (0, 0, 0))
        f = self.advance(3.)
        self.assertEqual((f.phase, f.player, f.token, f.seconds), (PLAY, 0, 1, 30))
        return f

    def advance(self, seconds):
        while seconds > 0:
            step = min(seconds, 1.)
            self.clock.now += step
            seconds -= step
            frame = self.a.send(POLL, self.g)
            for i, member in enumerate(self.team[1:], 1):
                self.assertEqual(member.send(POLL, self.g), frame._replace(role=ROLES[i]))
        return frame

    def finish_shift(self, size, score):
        data = json.loads((Path(__file__).resolve().parents[2] / "game/data/dead_letters.json")
                          .read_text(encoding="utf8"))
        boxes = [row["unit"] for row in data["boxes"]] + ["dead"]
        seen = set()
        f = self.gather(size)
        for i in range(8):
            self.assertEqual((f.phase, f.player, f.token, f.sent, f.right, f.seconds),
                             (PLAY, i % size, i + 1, i, min(score, i), 30))
            self.assertEqual((f.mark, f.answer, f.hints, f.cursor), (0, 0, bytes(4), 0))
            self.assertIn(f.letter, range(1, 1 + len(data["letters"])))
            self.assertNotIn(f.letter, seen)
            seen.add(f.letter)
            answer = boxes.index(data["letters"][f.letter - 1]["answer"])
            pick = answer if i < score else (answer + 1) % len(boxes)
            hints = bytearray(4)
            for n, peer in enumerate(self.team):
                if n != f.player:
                    hints[n] = answer + 1
                    choice = peer.send(POINT, self.g, control(f.token, answer))
                    self.assertEqual(choice.hints, bytes(hints))
                    self.assertEqual((choice.answer, choice.cursor, choice.sent), (0, 0, i))
            stamp = self.team[f.player].send(SEND, self.g, control(f.token, pick))
            expected = f._replace(role=ROLES[f.player], seconds=2, cursor=pick, mark=1 if i < score else 2,
                                  sent=i + 1, right=min(i + 1, score), answer=answer + 1, hints=bytes(hints))
            self.assertEqual(stamp, expected)
            self.assertEqual(self.advance(1.64), expected._replace(seconds=1, role=1))
            f = self.advance(.02)
        self.assertEqual((f.phase, f.sent, f.right), (WIN if score >= 4 else LOSS, 8, score))
        self.assertEqual((f.token, f.letter, f.hints, f.answer, f.mark), (0, 0, bytes(4), 0, 0))
        self.assertEqual(self.a.send(POLL, self.g), f)
        club = self.server.club
        with club.lock:
            for member in self.team:
                self.assertEqual((member.coins, member.revision), (4, 0))
                self.assertEqual(club.house.cards(member.seat), bytes(6))
                self.assertEqual(club.house.honors(member.seat), 0)

    def test_pair_files_a_perfect_tray(self):
        self.finish_shift(2, 8)

    def test_trio_wins_at_four(self):
        self.finish_shift(3, 4)

    def test_quartet_misses_at_three(self):
        self.finish_shift(4, 3)

    def test_hints_are_independent_and_only_sorter_can_send(self):
        f = self.gather(4)
        for i in range(1, 4):
            peer = self.team[i]
            self.assertEqual(peer.send(SEND, self.g, control(1, 2)), f._replace(role=ROLES[i]))
            f = peer.send(POINT, self.g, control(1, i))
            self.assertEqual(f.hints[i], i + 1)
        f = self.b.send(POINT, self.g, control(1, 24, 2))
        self.assertEqual(f.hints, bytes([0, 25, 3, 4]))
        f = self.a.send(POINT, self.g, control(1, 0))
        self.assertEqual((f.sent, f.answer, f.cursor), (0, 0, 0))
        sent = self.a.send(SEND, self.g, control(1, 24, 2))
        self.assertEqual((sent.cursor, sent.sent, sent.hints), (24, 1, f.hints))
        self.assertEqual(self.b.send(POINT, self.g, control(1, 18, 3)), sent._replace(role=2))
        self.assertEqual(self.advance(1.7).hints, bytes(4))

    def test_replay_stale_token_countdown_and_reveal_are_inert(self):
        f = self.gather(2)
        for word in (0, control(1, 0, 0), control(0, 2), control(1, 25), control(1, 31)):
            self.assertEqual(self.a.send(SEND, self.g, word), OFF)
        self.assertEqual(self.a.send(POINT, self.g, control(2, 20)), f)
        pointed = self.a.send(POINT, self.g, control(1, 14, 9))
        self.assertEqual(pointed, f._replace(cursor=14))
        for serial in (9, 7):
            self.assertEqual(self.a.send(SEND, self.g, control(1, 13, serial)), pointed)
        peek = self.a.send(SEND, self.g, control(1, 14, 10))
        self.assertEqual((peek.sent, peek.token), (1, 1))
        self.assertEqual(self.a.send(SEND, self.g, control(1, 12, 11)), peek)
        self.advance(1.)
        self.clock.now += .7
        # A guessed next token on the packet opening the second letter cannot file it.
        second = self.b.send(SEND, self.g, control(2, 6, 2047))
        self.assertEqual((second.token, second.sent, second.mark), (2, 1, 0))
        self.assertEqual(self.b.send(SEND, self.g, control(1, 6, 2047)), second)
        self.assertEqual(self.b.send(SEND, self.g, control(2, 6)).sent, 2)
        self.assertEqual(self.a.send(LEAVE, self.g), OFF)
        self.assertEqual(self.b.send(POLL, self.g).phase, ABANDONED)
        self.assertEqual(self.b.send(LEAVE, self.g), OFF)
        old = self.g
        fresh = self.gather(2)
        self.assertNotEqual(old, self.g)
        self.assertEqual(self.a.send(SEND, old, control(1, 6)), OFF)
        self.assertEqual(self.a.send(POLL, self.g), fresh)

    def test_watcher_and_aisle_cannot_file_or_borrow_turn(self):
        self.gather(3)
        watcher, aisle = self.connect(4), self.connect(5)
        self.assertEqual(watcher.send(WATCH).role, 3)
        state = self.b.send(POINT, self.g, control(1, 24))
        self.assertEqual((state.answer, state.hints, state.attendance), (0, bytes([0, 25, 0, 0]), 0x71))
        self.assertEqual(watcher.send(POLL, self.g), state._replace(role=3))
        public_view = state._replace(role=0, generation=0, token=0, attendance=0x70)
        self.assertEqual(aisle.send(LOOK), public_view)
        for person in (watcher, aisle):
            for action in (POINT, SEND):
                self.assertEqual(person.send(action, self.g, control(1, 3)), OFF)
        self.assertEqual(self.a.send(POLL, self.g), state._replace(role=1))
        self.assertEqual(watcher.send(LEAVE, self.g), OFF)
        self.assertEqual(self.a.send(POLL, self.g).phase, PLAY)

    def test_timeout_even_with_hints_and_player_walking_away(self):
        self.gather(2)
        self.advance(29.)
        self.assertEqual(self.b.send(POINT, self.g, control(1, 2)).seconds, 1)
        self.clock.now += 1.
        result = self.a.send(SEND, self.g, control(1, 4))
        self.assertEqual((result.phase, result.sent, result.right), (ABANDONED, 0, 0))
        for peer in self.team:
            self.assertEqual(peer.send(LEAVE, self.g), OFF)
        self.gather(2)
        self.assertEqual(self.b.send(POLL, self.g, z=41.12), OFF)
        self.assertEqual(self.a.send(POLL, self.g).phase, ABANDONED)

    def test_access_and_blocks(self):
        for pose in (dict(zone=STREET), dict(x=12.379), dict(y=.651), dict(y=-.351),
                     dict(x=15.781), dict(z=41.12), dict(flags=4), dict(flags=8),
                     dict(dial=0), dict(ticket=glass.host.TICKET.pack(1, 0, 0, 0))):
            with self.subTest(pose=pose):
                self.assertEqual(self.a.send(JOIN, **pose), OFF)
        self.a.ordinary(ACTION.pack(BLOCK, 0, 0, self.b.seat))
        self.assertEqual(self.a.send(JOIN4, x=12.38, y=.65).phase, WAITING)
        for action in (JOIN, WATCH, LOOK):
            self.assertEqual(self.b.send(action), OFF)
        self.assertEqual(self.connect(3).send(JOIN, x=15.78, y=-.35).role, 2)


class OpenPostTests(unittest.TestCase):
    setUp = public.OpenTests.setUp
    serve = public.OpenTests.serve
    socket = public.OpenTests.socket
    login = public.OpenTests.login
    exchange = public.OpenTests.exchange

    def post(self, sock, kind):
        seat, _, raw, _ = self.exchange(sock, 192, ACTION.pack(POST, kind, 0, 0),
                                        dial=glass.DIAL, tail=21, z=31.325)
        return seat, Frame(*WIRE.unpack(raw))

    def test_public_wait_and_watcher(self):
        guests = [self.login(i) for i in range(1, 6)]
        first = self.post(guests[0], JOIN4)[1]
        self.assertEqual((first.phase, first.seconds, first.attendance), (WAITING, 90, 0x90))
        self.assertEqual(self.post(guests[1], JOIN3)[1], OFF)
        for i in range(1, 4):
            self.assertEqual(self.post(guests[i], JOIN)[1].role, ROLES[i])
        watcher = self.post(guests[-1], WATCH)[1]
        self.assertEqual((watcher.phase, watcher.role, watcher.attendance), (COUNTDOWN, 3, 0xc1))
        self.assertEqual((watcher.letter, watcher.token, watcher.answer), (0, 0, 0))

    def test_post_opening_is_an_opt_in_ninth_byte(self):
        owner, partner = self.login(1), self.login(2)
        observer = avenue.Visitor(self.login(3))
        observer.public = True
        observer.view(cmd=ACTION.pack(0, 0x55, 0, 0))
        self.assertEqual(observer.status, 238)
        observer.live = observer.enabled = observer.main_road = True
        host, _ = self.post(owner, JOIN3)
        observer.view(cmd=ACTION.pack(0, 0x56, 0, 1))
        self.assertEqual(glass.host.read_exact(observer.sock, 8), bytes(8))
        observer.view(cmd=ACTION.pack(0, 0x56, 0, 0))
        self.assertEqual(observer.status, 238)
        self.assertEqual(glass.host.read_exact(observer.sock, 8), bytes(8))
        observer.view()
        self.assertEqual(glass.host.read_exact(observer.sock, 9), bytes(8) + b"\x31")
        self.post(partner, JOIN)
        observer.view()
        self.assertEqual(glass.host.read_exact(observer.sock, 9), bytes(8) + b"\x32")
        observer.view(cmd=ACTION.pack(BLOCK, 0, 0, host))
        self.assertEqual(glass.host.read_exact(observer.sock, 9), bytes(9))
