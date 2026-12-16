"""Civil time and daily duets over isolated public and private TCP connections."""

import datetime as dt
import hashlib
import math
import struct
import tempfile
import unittest
from unittest.mock import patch

import club_calendar as calendar
from club_house import ACTION, BLOCK, DETAIL, HOME, NONE
from club_pool import FELT, IDLE
import orison_club as host
import test_club_open as public
from test_club_wyrm import Clock, ClubSockets

OPENING = dt.datetime(2026, 11, 10)
LIVE_QUERY = ACTION.pack(0, 0x50, 0, 0)
ORBIT_QUERY = ACTION.pack(0, 0x4F, 0, 0)
POLL, JOIN, LEAVE, WAVE, STAMP, NEXT = range(6)
CARD = struct.Struct("<I8B")


class CalendarTests(unittest.TestCase):
    def test_whole_playable_year(self):
        rota = (0, 3, 2, 1, 4, 5, 3, 1, 4, 0, 3, 2, 1, 4, 5, 1, 3)
        melodies = set()
        stops = calendar.stops()
        seen = [0] * 6
        for day in range(365):
            local = OPENING + dt.timedelta(days=day, hours=17, minutes=4, seconds=15)
            self.assertEqual(calendar.minute_at(local), 1440 * day + 1024.25)
            zone, spot, notes = calendar.score(day)
            self.assertEqual(zone, rota[day % len(rota)])
            self.assertEqual(spot, stops[zone][seen[zone] % len(stops[zone])])
            seen[zone] += 1
            self.assertEqual(len(spot["target"]), 3)
            self.assertLess(math.hypot(*spot["target"]), 4096)
            self.assertTrue(0 < spot["radius"] < math.inf)
            self.assertEqual(len(notes), 8)
            self.assertTrue(all(note in range(4) for note in notes))
            self.assertEqual(notes[-1], 0)
            melodies.add(tuple(notes))
        self.assertEqual(len(melodies), 365)
        self.assertEqual(calendar.minute_at(dt.datetime(2028, 2, 29, 12)),
                         calendar.minute_at(dt.datetime(2028, 2, 28, 12)))

    def test_every_scheduled_stop_can_stamp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        club = host.Club(folder.name, open_house=True)
        self.addCleanup(club.house.db.close)
        seat = club.join()
        key = bytes([17]) * 32
        club.house.register(seat, hashlib.sha256(key).digest(), key, b"solo")
        stops_seen = set()
        for day in range(365):
            today = OPENING.date() + dt.timedelta(days=day)
            zone, spot, notes = calendar.score(day)
            row = host.ROW.pack(0, *spot["target"], 0., zone, 0, 0, 255, 0, 0, 0, 0)
            club.rows[seat] = host.normalize(row, seat)
            club.last[seat] = 30.
            with self.subTest(date=today, spot=spot["spot"]):
                for note in notes:
                    club.calendar.play(club, seat, note + 6, today, 30.)
                reply = club.calendar.play(club, seat, STAMP, today, 30.)
                self.assertEqual(CARD.unpack(reply), (0, 5, 4, 0, 0, 8, 0, 1, 0))
            stops_seen.add((zone, spot["spot"]))
        self.assertEqual(len(stops_seen), sum(map(len, calendar.stops())))


class Listener:
    """Deliberately frame the stream independently of the server's feature switches."""

    def __init__(self, sock):
        self.sock = sock
        self.live = False
        self.seat = None

    def send(self, action=POLL, *, command=NONE, pose=None, flags=0):
        zone, xyz = pose or (0, (0., 0., 0.))
        row = host.ROW.pack(0, *xyz, 0., zone, flags, 0, 255, 0, 0, 0, 0)
        packet = row + command + IDLE + host.OBSERVE
        if self.public:
            packet += bytes([192 if self.live else 128])
        if self.live:
            packet += bytes([action])
        self.sock.sendall(packet)

        def take(fmt):
            return fmt.unpack(host.read_exact(self.sock, fmt.size))

        header = take(host.HEADER)
        if self.seat is not None and header[0] != self.seat:
            raise AssertionError("Reply misaligned across polls")
        self.seat, self.status, self.minute = header[0], header[4], header[7]
        self.money = take(HOME)[:2]
        host.read_exact(self.sock, DETAIL.size + FELT.size + host.SHOW.size + header[2] * host.ROW.size)
        if self.public:
            directory = host.read_exact(self.sock, 32 + 6 * 24)
            if directory[4] != header[1]:
                raise AssertionError("Public directory out of step with roster")
        result = take(CARD) if self.live else None
        if command == LIVE_QUERY:
            if not self.status & 128:
                raise AssertionError("No live capability in the legacy-sized reply")
            self.live = True
        return result


class CalendarSockets(unittest.TestCase):
    serve = public.OpenTests.serve
    wait_leave = public.OpenTests.wait_leave
    connect = ClubSockets.connect

    def client(self, sock):
        visitor = Listener(sock)
        visitor.public = self.club.open_house
        return visitor

    def start(self, is_public):
        self.clock = Clock()
        timer = patch.object(host, "time", self.clock)
        timer.start()
        self.addCleanup(timer.stop)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.club = host.Club(folder.name, open_house=is_public)
        self.addCleanup(self.club.house.db.close)
        self.local = OPENING
        self.club.calendar.local = lambda: self.local
        self.serve()
        self.server = self.hub
        self.a, self.b = self.connect(1), self.connect(2)

    def negotiate(self):
        a, b = self.a, self.b
        self.assertIsNone(a.send(command=LIVE_QUERY))
        self.assertEqual(a.minute, 0.)
        # Probe, zero command and an almost matching query never extend older clients.
        for command, expected in ((ORBIT_QUERY, 128), (NONE, 0),
                                  (ACTION.pack(0, 0x50, 0, 1), 0), (NONE, 0)):
            self.assertIsNone(b.send(command=command))
            self.assertEqual(b.status, expected)
            self.assertEqual(b.minute, 1140.)
            self.assertEqual(a.send()[:5], (0, 0, 0, 0, 0))
            self.assertEqual(a.minute, 0.)
        self.assertIsNone(b.send(command=LIVE_QUERY))
        self.assertEqual(b.send()[:5], (0, 0, 0, 0, 0))

    def pair(self):
        a, b = self.a, self.b
        self.assertEqual(a.send(JOIN)[:4], (0, 1, 0, 1))
        self.assertEqual(b.send(JOIN)[:4], (0, 1, 0, 2))
        for _ in range(3):
            self.clock.now += 1.
            a.send()
            b.send()
        self.assertEqual(a.send()[:2], (b.seat, 2))
        self.assertEqual(b.send()[:2], (a.seat, 2))
        self.assertEqual(a.send(WAVE)[2] & 3, 1)
        self.assertEqual(b.send(WAVE)[1], 3)

    def test_private_clock_midnight_and_year_wrap(self):
        self.start(False)
        self.negotiate()
        self.local = dt.datetime(2027, 11, 9, 23, 59, 45)
        self.pair()
        self.assertEqual(self.a.minute, 525599.75)
        self.local += dt.timedelta(seconds=15)
        self.assertEqual(self.a.send()[:5], (0, 0, 0, 0, 0))
        self.assertEqual(self.a.minute, 0.)
        self.assertEqual(self.b.send()[:5], (0, 0, 0, 0, 0))
        self.local = dt.datetime(2027, 12, 31, 23, 59, 30)
        self.a.send()
        self.local += dt.timedelta(seconds=30)
        self.b.send()
        self.assertEqual(self.b.minute - self.a.minute, .5)

    def test_open_pair_notes_stamps_and_block(self):
        self.start(True)
        self.negotiate()
        self.pair()
        a, b = sorted((self.a, self.b), key=lambda person: person.seat)
        zone, spot, tune = calendar.score(0)
        here = zone, spot["target"]
        away = zone, (spot["target"][0] + spot["radius"] + 2, *spot["target"][1:])
        self.assertEqual(a.send(6 + tune[0], pose=away)[5:], (0, 0, 0, 3))
        b.send(pose=here)
        self.assertEqual(a.send(STAMP, pose=here)[5:], (0, 1, 2, 2))
        self.assertEqual(b.send(6 + tune[0], pose=here)[5:], (0, 2, 2, 3))
        self.assertEqual(a.send(6 + (tune[0] + 1) % 4, pose=here)[5:], (0, 1, 2, 1))
        for i, note in enumerate(tune):
            played = (a, b)[i % 2].send(6 + note, pose=here)
            self.assertEqual(played[5:], (i + 1, 2 if i < 7 else 0, 2, 0))
        self.assertEqual(a.send(STAMP, pose=away)[2] & 4, 0)
        self.assertEqual(a.send(STAMP, pose=here)[:3], (b.seat, 3, 23))
        self.assertEqual(b.send(STAMP, pose=here)[:3], (a.seat, 4, 31))
        self.assertEqual(a.send(pose=here)[1:3], (4, 31))
        self.assertEqual(a.money, (0, 4))
        self.assertEqual(b.money, (0, 4))
        self.assertEqual(a.send(command=ACTION.pack(BLOCK, 0, 0, b.seat))[:3], (0, 5, 4))
        self.assertEqual(b.send()[:3], (0, 5, 4))

    def test_overlook_transit_and_replacement_require_live_consent(self):
        self.start(False)
        self.negotiate()
        self.local += dt.timedelta(days=5)
        self.pair()
        zone, spot, notes = calendar.score(5)
        self.assertEqual(zone, 5)
        here = zone, spot["target"]
        a, b = sorted((self.a, self.b), key=lambda person: person.seat)
        self.clock.now += 9.5
        # Only the pair survives a long load. Fresh poses at both ends are
        # needed before the first call can count towards the duet.
        first = a.send(6 + notes[0], pose=here)
        self.assertEqual(first[:2], (b.seat, 3))
        self.assertEqual(first[5:], (0, 0, 1, 3))
        b.send(pose=here)
        self.assertEqual(a.send(6 + notes[0], pose=here)[5], 1)
        self.assertEqual(b.send(pose=here, flags=4)[:2], (0, 0))
        self.assertEqual(a.send(pose=here)[5], 0)
        self.pair()
        self.assertEqual(a.send(pose=here)[5], 0)
        self.clock.now += 10.
        self.assertEqual(a.send(pose=here)[:2], (0, 0))

    def test_private_leave_disconnect_and_solo(self):
        self.start(False)
        self.negotiate()
        self.pair()
        a, b = self.a, self.b
        self.assertEqual(a.send(LEAVE)[:2], (0, 0))
        self.assertEqual(b.send()[:2], (0, 0))
        self.pair()
        b.sock.close()
        self.wait_leave(b.seat)
        self.assertEqual(a.send()[:2], (0, 0))
        zone, spot, tune = calendar.score(0)
        here = zone, spot["target"]
        self.assertEqual(a.send(STAMP, pose=here)[8], 2)
        for i, note in enumerate(tune):
            self.assertEqual(a.send(6 + note, pose=here)[5], i + 1)
        self.assertEqual(a.send(STAMP, pose=here)[:3], (0, 5, 4))
        self.assertEqual(a.send(pose=here)[5], 8)
        self.local += dt.timedelta(days=1)
        self.assertEqual(a.send()[:6], (0, 0, 0, 0, 0, 0))
