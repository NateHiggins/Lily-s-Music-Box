"""Shared lift contracts over isolated club sockets. Only the clock is stepped."""

import struct
from typing import NamedTuple
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, STREET
import test_club_avenue_wire as avenue
import test_club_open as public
import test_club_wyrm as glass

LIFT = 69
JOIN, WATCH, POLL, SEND = range(1, 5)
LEAVE, LOOK, JOIN3, JOIN4 = 9, 10, 11, 12
WAITING, COUNTDOWN, PLAY, WIN, LOSS, ABANDONED = 1, 2, 3, 4, 5, 7
ROLES = (1, 2, 4, 5)
WIRE = struct.Struct("<I7B3s3B2s18sB")


class Rider(NamedTuple):
    origin: int
    destination: int
    aboard: int
    patience: int
    token: int

    @property
    def stop(self):
        return self.destination if self.aboard else self.origin


class Frame(NamedTuple):
    generation: int
    phase: int
    role: int
    seconds: int
    capacity: int
    attendance: int
    car: int
    doors: int
    stops: bytes
    delivered: int
    stairs: int
    served: int
    pad: bytes
    riders: bytes
    end: int

    def calls(self):
        return [Rider(*row) for row in struct.iter_unpack("<4BH", self.riders)]

    def anonymous(self):
        data = bytearray(self.riders)
        data[4::6] = data[5::6] = bytes(3)
        return self._replace(riders=bytes(data))


OFF = Frame(*WIRE.unpack(bytes(38)))


def control(rider, serial):
    return serial << 19 | rider.token << 3 | rider.stop


class Player(glass.CabinetClient):
    def other_response(self, op, take):
        if op == LIFT:
            return Frame(*take(WIRE))

    def send(self, kind, generation=0, word=0, *, dial=glass.DIAL, z=45.585, **pose):
        command = ACTION.pack(LIFT, kind, generation, word)
        return self.exchange(command, dial=dial, z=z, **pose)


class LiftTests(glass.ClubSockets, unittest.TestCase):
    client = Player

    def gather(self, n):
        self.clock.sleep = lambda _: None
        self.team = [self.a, self.b] + [self.connect(i) for i in range(3, n + 1)]
        first = self.a.send({2: JOIN, 3: JOIN3, 4: JOIN4}[n])
        self.g = first.generation
        self.assertEqual((first.phase, first.role, first.capacity, first.seconds), (WAITING, 1, n, 20))
        self.assertEqual(first.anonymous(), first)
        for i, guest in enumerate(self.team[1:], 1):
            f = guest.send(JOIN)
            self.assertEqual((f.role, f.generation), (ROLES[i], self.g))
        self.assertEqual((f.phase, f.seconds), (COUNTDOWN, 3))
        self.assertEqual(f.anonymous(), f)
        frame = self.advance(3)
        self.assertEqual((frame.phase, frame.seconds, frame.car, frame.served), (PLAY, 75, 32, 0))
        self.assertEqual(len({r.origin % n for r in frame.calls()}), min(n, 3))
        return frame

    def advance(self, seconds):
        while seconds > 0:
            step = min(1., seconds)
            self.clock.now += step
            seconds -= step
            frame = self.a.send(POLL, self.g)
            for i, peer in enumerate(self.team[1:], 1):
                self.assertEqual(peer.send(POLL, self.g), frame._replace(role=ROLES[i]))
        return frame

    def shift(self, n):
        f = self.gather(n)
        for step in range(75):
            riders = f.calls()
            self.assertEqual((f.phase, f.seconds, f.stairs), (PLAY, 75 - step, 0))
            self.assertEqual((f.pad, f.end), (bytes(2), 0))
            self.assertEqual(len({x for r in riders for x in r[:2]}), 6)
            self.assertEqual(len({r.token for r in riders if r.token}), 3)
            for i, r in enumerate(riders):
                self.assertNotEqual(r.origin % n, r.destination % n)
                if r.stop + 1 in f.stops:
                    self.assertEqual(r.patience, 0)
                    continue
                self.assertEqual(r.patience == 0, bool(r.aboard))
                owner = self.team[r.stop % n]
                f = owner.send(SEND, self.g, control(r, step * 3 + i + 1))
            f = self.advance(1.)
        self.assertEqual((f.phase, f.stairs, f.served), (WIN, 0, (1 << n) - 1))
        self.assertGreaterEqual(f.delivered, 6)
        self.assertEqual(self.a.send(POLL, self.g), f.anonymous())
        for member in self.team:
            self.assertEqual((member.coins, member.revision), (4, 0))

    def test_pair_delivers(self):
        self.shift(2)

    def test_trio_delivers(self):
        self.shift(3)

    def test_quartet_delivers(self):
        self.shift(4)

    def test_controls_replay_and_car_timing(self):
        f = self.gather(2)
        # At least two pickups lie off the lobby. Start far enough away
        # that the car must cross a whole floor while both clients watch.
        r = max(f.calls(), key=lambda p: abs(p.origin - 1))
        owner, partner = self.team[r.origin % 2], self.team[r.destination % 2]
        for word in (0, control(r, 0), control(r._replace(token=0), 1)):
            self.assertEqual(owner.send(SEND, self.g, word), OFF)
        self.assertEqual(partner.send(SEND, self.g, control(r, 1)).stops, bytes(3))
        self.assertEqual(owner.send(SEND, self.g + 1, control(r, 1)), OFF)
        # A wrong floor still uses its serial. Changing the payload is inert.
        self.assertEqual(owner.send(SEND, self.g, control(r, 8) ^ 1).stops, bytes(3))
        for serial in (7, 8):
            self.assertEqual(owner.send(SEND, self.g, control(r, serial)).stops, bytes(3))
        move = owner.send(SEND, self.g, control(r, 9))
        self.assertEqual(move.stops, bytes([r.origin + 1, 0, 0]))
        self.assertEqual(owner.send(SEND, self.g, control(r, 10)), move)
        half = self.advance(abs(r.origin - 1) * .275)
        self.assertEqual((half.car, half.doors, half.served), ((1 + r.origin) * 16, 0, 0))
        pickup = self.advance(abs(r.origin - 1) * .275 + .01)
        self.assertEqual((pickup.car, pickup.doors, pickup.served, pickup.delivered),
                         (r.origin * 32, 1, 1 << (r.origin % 2), 0))
        self.assertEqual(pickup.stops, bytes(3))
        drop = next(c for c in pickup.calls() if c.aboard)
        self.assertNotEqual(r.token, drop.token)
        stale = drop._replace(token=r.token)
        self.assertEqual(partner.send(SEND, self.g, control(stale, 2)).stops, bytes(3))
        queued = partner.send(SEND, self.g, control(drop, 3))
        self.assertEqual(queued.stops, bytes([drop.destination + 1, 0, 0]))
        pause = self.advance(.8)
        self.assertEqual((pause.doors, pause.car), (1, pickup.car))
        delivered = self.advance(.05 + abs(drop.destination - drop.origin) * .55)
        self.assertEqual((delivered.car, delivered.doors, delivered.delivered, delivered.served),
                         (drop.destination * 32, 1, 1, 3))
        self.assertNotIn(drop.token, {c.token for c in delivered.calls()})
        result = self.advance(delivered.seconds + .01)
        self.assertEqual((result.phase, result.delivered), (WIN, 1))

    def test_deadline_expires_before_new_button_and_ride_never_times_out(self):
        f = self.gather(2)
        late, ride, _ = f.calls()
        self.team[ride.origin % 2].send(SEND, self.g, control(ride, 1))
        prior = self.advance(17)
        self.assertEqual((prior.stairs, prior.delivered), (0, 0))
        self.assertEqual(sum(r.patience == 1 for r in prior.calls()), 2)
        self.clock.now += 1.
        expired = self.team[late.origin % 2].send(SEND, self.g, control(late, 2))
        self.assertEqual((expired.stairs, expired.stops), (2, bytes(3)))
        self.assertEqual(sum(r.patience == 18 for r in expired.calls()), 2)
        for member in self.team:
            member.send(POLL, self.g)
        result = self.advance(57.)
        self.assertEqual((result.phase, result.delivered, result.stairs), (LOSS, 0, 8))
        self.assertTrue(any(r.aboard and r.origin == ride.origin for r in result.calls()))
        self.assertEqual(result.anonymous(), result)

    def test_queue_prevents_timeout_and_keeps_arrival_order(self):
        self.gather(3)
        first = self.advance(17.9)
        ordered = sorted(first.calls(), key=lambda r: -abs(r.stop - 1))
        for i, rider in enumerate(ordered):
            f = self.team[rider.stop % 3].send(SEND, self.g, control(rider, 1))
            self.assertEqual(list(f.stops[:i + 1]), [c.stop + 1 for c in ordered[:i + 1]])
        later = self.advance(.2)
        self.assertEqual(later.stairs, 0)
        self.assertTrue(all(c.patience == 0 for c in later.calls()))
        aboard = self.advance(14.)
        self.assertEqual((aboard.stops, aboard.stairs), (bytes(3), 0))
        self.assertTrue(all(c.aboard for c in aboard.calls()))

    def test_watchers_aisle_and_abandon(self):
        initial = self.gather(3)
        watcher, aisle = self.connect(4), self.connect(5)
        private = watcher.send(WATCH)
        self.assertEqual(private, initial.anonymous()._replace(role=3, attendance=0x71))
        self.assertEqual(aisle.send(LOOK), private._replace(role=0, generation=0, attendance=0x70))
        first = initial.calls()[0]
        for observer in (watcher, aisle):
            self.assertEqual(observer.send(SEND, self.g, control(first, 1)), OFF)
        self.assertEqual(watcher.send(LEAVE, self.g), OFF)
        self.assertEqual(self.b.send(POLL, self.g, z=35.545), OFF)
        self.assertEqual(self.a.send(POLL, self.g).phase, ABANDONED)

    def test_access_blocks_and_session_expiry(self):
        for pose in (dict(zone=STREET), dict(x=15.621), dict(y=.651), dict(y=-.351),
                     dict(x=12.219), dict(z=35.545), dict(flags=4), dict(flags=8),
                     dict(dial=0), dict(ticket=glass.host.TICKET.pack(1, 0, 0, 0))):
            self.assertEqual(self.a.send(JOIN, **pose), OFF)
        self.a.ordinary(ACTION.pack(BLOCK, 0, 0, self.b.seat))
        lobby = self.a.send(JOIN, x=15.62, y=.65)
        self.assertEqual(lobby.phase, WAITING)
        for action in (JOIN, WATCH, LOOK):
            self.assertEqual(self.b.send(action), OFF)
        self.assertEqual(self.connect(3).send(JOIN, x=12.22, y=-.35).role, 2)
        self.clock.now += 1.6
        self.assertEqual(self.a.send(POLL, lobby.generation), OFF)
        fresh = self.a.send(JOIN)
        self.assertNotEqual(fresh.generation, lobby.generation)
        self.assertEqual(self.a.send(POLL, lobby.generation), OFF)


class OpenLiftTests(unittest.TestCase):
    setUp = public.OpenTests.setUp
    serve = public.OpenTests.serve
    socket = public.OpenTests.socket
    login = public.OpenTests.login
    exchange = public.OpenTests.exchange

    def lift(self, sock, kind):
        seat, _, raw, _ = self.exchange(sock, 192, ACTION.pack(LIFT, kind, 0, 0),
                                        dial=glass.DIAL, tail=38, z=45.585)
        return seat, Frame(*WIRE.unpack(raw))

    def test_public_seats(self):
        guests = [self.login(i) for i in range(1, 6)]
        first = self.lift(guests[0], JOIN4)[1]
        self.assertEqual((first.phase, first.seconds, first.attendance), (WAITING, 90, 0x90))
        self.assertEqual(self.lift(guests[1], JOIN3)[1], OFF)
        for i in range(1, 4):
            self.assertEqual(self.lift(guests[i], JOIN)[1].role, ROLES[i])
        watcher = self.lift(guests[-1], WATCH)[1]
        self.assertEqual((watcher.phase, watcher.role, watcher.attendance), (COUNTDOWN, 3, 0xc1))
        self.assertEqual(watcher.anonymous(), watcher)

    def test_two_players_finish_after_third_disconnects_at_bell(self):
        clock = glass.Clock()
        clock.sleep = lambda _: None
        with patch.object(glass.host, "time", clock):
            guests = [self.login(i) for i in range(1, 4)]
            first = self.lift(guests[0], JOIN4)[1]
            self.lift(guests[1], JOIN)
            last, _ = self.lift(guests[2], JOIN)
            guests[2].close()
            public.OpenTests.wait_leave(self, last)

            def send(index, kind=POLL, word=0):
                _, _, raw, _ = self.exchange(
                    guests[index], 192, ACTION.pack(LIFT, kind, first.generation, word),
                    dial=glass.DIAL, tail=38, z=45.585)
                return Frame(*WIRE.unpack(raw))

            for _ in range(90):
                clock.now += 1.
                frame = send(0)
                self.assertEqual(send(1), frame._replace(role=2))
            self.assertEqual((frame.phase, frame.capacity), (COUNTDOWN, 2))
            for tick in range(78):
                clock.now += 1.
                frame = send(0)
                self.assertEqual(send(1), frame._replace(role=2))
                if frame.phase != PLAY:
                    continue
                for i, rider in enumerate(frame.calls()):
                    self.assertNotEqual(rider.origin % 2, rider.destination % 2)
                    if rider.stop + 1 not in frame.stops:
                        send(rider.stop % 2, SEND, control(rider, tick * 3 + i + 1))
            self.assertEqual((frame.phase, frame.served, frame.stairs), (WIN, 3, 0))

    def test_tenth_opening_needs_exact_lift_probe(self):
        owner, partner = self.login(1), self.login(2)
        observer = avenue.Visitor(self.login(3))
        observer.public = True
        observer.view(cmd=ACTION.pack(0, 0x56, 0, 0))
        self.assertEqual(observer.status, 238)
        observer.live = observer.enabled = observer.main_road = True
        host, _ = self.lift(owner, JOIN3)
        observer.view(cmd=ACTION.pack(0, 0x57, 0, 1))
        self.assertEqual(glass.host.read_exact(observer.sock, 9), bytes(9))
        observer.view(cmd=ACTION.pack(0, 0x57, 0, 0))
        self.assertEqual(observer.status, 238)
        self.assertEqual(glass.host.read_exact(observer.sock, 9), bytes(9))
        observer.view()
        self.assertEqual(glass.host.read_exact(observer.sock, 10), bytes(9) + b"\x31")
        self.lift(partner, JOIN)
        observer.view()
        self.assertEqual(glass.host.read_exact(observer.sock, 10), bytes(9) + b"\x32")
        observer.view(cmd=ACTION.pack(BLOCK, 0, 0, host))
        self.assertEqual(glass.host.read_exact(observer.sock, 10), bytes(10))
