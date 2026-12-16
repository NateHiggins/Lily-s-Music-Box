"""Rotating Harukiya performances over unmodified club packets."""

import hashlib
import json
import re
from pathlib import Path
import socket
import tempfile
import threading
import unittest
from unittest.mock import patch

from club_house import ACTION, BLOCK, DETAIL, HOME, INVITE, NONE, RESTORE
from club_pool import BAR, FELT, IDLE
from orison_club import (
    ACTIVE,
    BOARDING,
    Club,
    HEADER,
    HIDDEN,
    JOIN,
    LEAVE,
    MATINEE,
    NO_SHOW,
    OBSERVING,
    PLAYING,
    READY,
    ROOM,
    ROW,
    Server,
    SHOW,
    SONG_LENGTHS,
    STAGING,
    TICKET,
    TUNED,
    matinee,
    proof,
    read_exact,
)

DECEMBER = 0x80000001
EMPTY = SHOW.unpack(NO_SHOW)


class ScoreTests(unittest.TestCase):
    def test_published_lengths_match_recordings_and_both_sides_of_the_bill(self):
        root = Path(__file__).resolve().parents[2] / "game"
        shows = root / "showcase"

        def read(path):
            return json.loads(path.read_text(encoding="utf-8"))

        def array(path, name):
            code = path.read_text(encoding="utf-8")
            return json.loads(re.search(rf"const {name} :?= (\[[^\]]+\])", code)[1])

        catalogue = read(shows / "season.json")
        catalogue["waiting_for_the_cloudburst"] = read(shows / "cloudburst.json")
        catalogue["pull_up_a_chair"] = read(root / "data/orison_v2/harukiya_show_score.json")
        order = array(shows / "programme.gd", "ORDER")
        self.assertEqual(len(set(order)), 12)
        seconds = [catalogue[name]["duration"] for name in order]
        self.assertEqual(seconds, list(SONG_LENGTHS))
        self.assertEqual(seconds, array(shows / "v4/matinee.gd", "DURATION"))


class MatineeTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.elapsed = 0.0
        # Use a realistic absolute clock to cover cancellation at decimal cutoffs.
        ticker = patch("orison_club.time.monotonic", lambda: 4194304.125 + self.elapsed)
        ticker.start()
        self.addCleanup(ticker.stop)
        self.club = Club(tmp.name)
        self.addCleanup(self.club.house.db.close)
        self.a, self.b, self.c = self.seats(3)

    def seats(self, count):
        for _ in range(count):
            seat = self.club.join()
            key = bytes([seat]) * 32
            self.club.house.register(seat, hashlib.sha256(key).digest(), key, b"")
            yield seat

    def send(
        self,
        seat,
        action=ACTIVE,
        generation=DECEMBER,
        song=11,
        *,
        flags=0,
        zone=BAR,
        dial=0,
        command=NONE
    ):
        pose = ROW.pack(dial, 0, 0, 0, 0, zone, flags, 255, 0, 0, 0, 0, 0)
        reply = self.club.exchange(
            seat, pose, command, IDLE, TICKET.pack(action, song, 0, generation)
        )
        header = HEADER.unpack_from(reply)
        self.assertAlmostEqual(header[6], self.elapsed)
        self.home = HOME.unpack_from(reply, HEADER.size)
        offset = HEADER.size + HOME.size + DETAIL.size + FELT.size
        self.assertEqual(len(reply), offset + SHOW.size + header[2] * ROW.size)
        self.visible = {r[0]: r for r in ROW.iter_unpack(reply[offset + SHOW.size :])}
        return SHOW.unpack_from(reply, offset)

    def test_all_windows_exact_cutoffs_and_repeating_calendar(self):
        lengths = [
            182.13733333333334,
            30.8,
            30.8,
            28.4,
            30.8,
            30.8,
            30.8,
            30.8,
            30.8,
            30.8,
            30.8,
            29.4,
        ]
        for ordinal in range(24):
            year, index = divmod(ordinal, 12)
            at = 1230 * year + (0 if index == 0 else 240 + (index - 1) * 90)
            downbeat = at + 45
            final = downbeat + lengths[index]
            ticket = (DECEMBER + ordinal, (ordinal + 11) % 12)
            with self.subTest(ordinal=ordinal):
                self.assertEqual(matinee(at), (*ticket, downbeat))
                if ordinal:
                    self.elapsed = at - 0.001
                    self.assertEqual(self.send(self.a, JOIN, *ticket), EMPTY)
                self.elapsed = at
                self.assertEqual(
                    self.send(self.a, JOIN, *ticket), (*ticket, BOARDING, 1, 1, 0)
                )
                self.assertEqual(self.send(self.a, LEAVE, *ticket), EMPTY)
                self.elapsed = final - 8.001
                self.assertEqual(
                    self.send(self.b, JOIN, *ticket), (*ticket, PLAYING, 1, 1, downbeat)
                )
                self.elapsed = final - 8
                self.assertEqual(self.send(self.a, JOIN, *ticket), EMPTY)
                for offset in (-5, -2, 1, 3.999):
                    self.elapsed = final + offset
                    self.assertEqual(
                        self.send(self.b, READY, *ticket),
                        (*ticket, PLAYING, 1, 1, downbeat),
                    )
                self.elapsed = final + 4
                self.assertEqual(self.send(self.b, ACTIVE, *ticket), EMPTY)
                self.assertEqual(self.send(self.a, JOIN, *ticket), EMPTY)
                self.assertFalse(self.club.shows)

    def test_solo_countdown_pause_hidden_and_late_arrival(self):
        a, b, c = self.a, self.b, self.c
        boarding = (DECEMBER, 11, BOARDING, 1, 1, 0)
        self.assertEqual(self.send(a, JOIN), boarding)
        for self.elapsed in (3, 6, 9, 12, 15, 18, 21, 22.999):
            self.assertEqual(self.send(a, READY, flags=4), boarding)
            self.assertEqual(self.send(c, OBSERVING), EMPTY)
        self.elapsed = 23
        self.assertEqual(self.send(a), (DECEMBER, 11, PLAYING, 1, 1, 45))
        for self.elapsed in range(25, 60, 3):
            self.assertEqual(
                self.send(a, ACTIVE, zone=HIDDEN), (DECEMBER, 11, PLAYING, 1, 1, 45)
            )
            self.assertFalse(self.visible)
        pair = (DECEMBER, 11, PLAYING, 1, 2, 45)
        self.assertEqual(self.send(b, JOIN), pair)
        self.assertEqual(self.send(a, READY, flags=4), pair)
        self.assertEqual(self.send(c, OBSERVING), EMPTY)
        self.assertEqual(set(self.visible), {c})
        self.assertEqual(self.send(a, LEAVE), EMPTY)
        self.assertEqual(self.send(b)[4], 1)
        self.assertEqual(self.send(a, ACTIVE), EMPTY)
        self.club.leave(b)
        self.assertFalse(self.club.shows)
        self.assertEqual(self.send(c, JOIN), (DECEMBER, 11, PLAYING, 1, 1, 45))
        self.elapsed += 5
        self.assertEqual(self.send(c), EMPTY)

    def test_no_forged_admission_clock_reset_or_stale_ghost(self):
        a, b = self.a, self.b
        self.elapsed = 51
        for opts in ({"zone": HIDDEN}, {"flags": 4}, {"zone": 1}, {"dial": TUNED}):
            self.assertEqual(self.send(b, JOIN, **opts), EMPTY)
        self.assertEqual(self.send(a, JOIN), (DECEMBER, 11, PLAYING, 1, 1, 45))
        for op, code, song in (
            (ACTIVE, DECEMBER, 11),
            (READY, DECEMBER, 11),
            (JOIN, MATINEE, 11),
            (JOIN, DECEMBER, 0),
            (JOIN, DECEMBER + 1, 0),
            (JOIN, DECEMBER + 12, 11),
            (JOIN, 0xFFFFFFFF, 11),
        ):
            self.assertEqual(self.send(b, op, code, song), EMPTY)
        for self.elapsed in range(52, 57):
            self.assertEqual(self.send(b, OBSERVING), EMPTY)
            self.send(a, READY, DECEMBER + 1, 0)
        self.assertFalse(self.club.shows)
        self.assertEqual(self.send(a, JOIN), (DECEMBER, 11, PLAYING, 1, 1, 45))
        self.assertEqual(self.send(a, ACTIVE, zone=HIDDEN, dial=ROOM), EMPTY)
        self.assertFalse(self.club.shows)
        self.elapsed = 1230
        self.assertEqual(self.send(a, JOIN), EMPTY)
        self.assertEqual(self.send(a, JOIN, DECEMBER + 12)[0], DECEMBER + 12)
        self.assertEqual(self.send(a, OBSERVING), EMPTY)
        self.assertFalse(self.club.shows)

    def test_blocked_neighbours_can_attend_without_detecting_each_other(self):
        a, b, c = self.a, self.b, self.c
        self.send(a, JOIN)
        self.send(b, OBSERVING, command=ACTION.pack(BLOCK, 0, 0, a))
        self.assertEqual(self.send(b, JOIN)[3:5], (1, 1))
        self.assertEqual(self.send(a)[3:5], (1, 1))
        self.assertEqual(self.send(c, JOIN)[3:5], (1, 3))
        self.elapsed = 55
        for seat in (a, b, c):
            self.send(seat, JOIN, flags=11)
        self.assertEqual(self.send(a, flags=11)[3:5], (1, 2))
        self.assertEqual(set(self.visible), {a, c})
        self.assertEqual(self.send(b, flags=11)[3:5], (1, 2))
        self.assertEqual(set(self.visible), {b, c})
        self.assertEqual(self.send(c, flags=11)[3:5], (1, 3))
        self.assertEqual(set(self.visible), {a, b, c})
        blocked = self.send(c, command=ACTION.pack(BLOCK, 0, 0, a))
        self.assertEqual(blocked, (DECEMBER, 11, PLAYING, 1, 2, 45))
        self.assertEqual(set(self.visible), {b, c})
        receipt = self.home[-1]
        self.assertEqual(self.send(a), (DECEMBER, 11, PLAYING, 1, 1, 45))
        self.assertEqual(set(self.visible), {a})
        self.assertEqual(self.send(b)[4], 2)
        self.assertEqual(set(self.club.shows[DECEMBER].members), {a, b, c})
        self.send(c, command=ACTION.pack(RESTORE, 0, 0, receipt))
        self.assertEqual(self.send(c)[4], 3)
        self.assertEqual(self.send(a)[4], 2)

    def test_private_booking_independence_and_concurrent_group_isolation(self):
        a, b, c = self.a, self.b, self.c
        d, e = self.seats(2)
        self.elapsed = 18
        self.send(a, JOIN)
        self.assertEqual(self.send(c, OBSERVING), EMPTY)
        with patch("orison_club.secrets.randbelow", side_effect=lambda top: top - 1):
            private = self.send(c, JOIN, 0, 4)[0]
        self.assertEqual(private, 0x7FFFFFFF)
        self.assertEqual(self.send(b, OBSERVING), (private, 4, BOARDING, 0, 1, 0))
        self.assertEqual(self.send(b, JOIN), (DECEMBER, 11, BOARDING, 1, 2, 0))
        self.assertEqual(self.send(d, JOIN, private, 4)[4], 2)
        for self.elapsed in range(19, 24):
            for n in (a, b):
                self.send(n, flags=8)
            for n in (c, d):
                status = self.send(n, ACTIVE, private, 4, flags=8)
        self.assertEqual(status, (private, 4, STAGING, 1, 2, 0))
        self.send(c, READY, private, 4)
        self.assertEqual(
            self.send(d, READY, private, 4), (private, 4, PLAYING, 1, 2, 25)
        )
        self.assertEqual(set(self.visible), {c, d})
        self.assertEqual(self.send(a), (DECEMBER, 11, PLAYING, 1, 2, 45))
        self.assertEqual(set(self.visible), {a, b})
        self.assertEqual(
            self.send(e, OBSERVING, command=ACTION.pack(INVITE, 0, 0, b)), EMPTY
        )
        self.assertEqual(self.home[5], 4)
        self.assertEqual(set(self.visible), {e})
        self.assertFalse(self.club.house.pending)
        self.assertFalse(self.club.offers)
        self.assertFalse(self.club.discs[BAR][0])
        self.assertEqual(self.send(a, LEAVE), EMPTY)
        self.assertEqual(self.send(d, ACTIVE, private, 4)[4], 2)
        self.assertEqual(self.send(b)[4], 1)

    def test_sixteen_phones_no_royalties_or_press_leak(self):
        people = [self.a, self.b, self.c, *self.seats(13)]
        self.elapsed = 45
        for i, n in enumerate(people):
            self.assertEqual(
                self.send(n, JOIN, flags=8), (DECEMBER, 11, PLAYING, 1, i + 1, 45)
            )
        for self.elapsed in range(46, 52):
            for n in reversed(people):
                self.assertEqual(self.send(n, ACTIVE, flags=8)[4], 16)
        self.assertEqual(set(self.visible), set(people))
        self.assertTrue(all(row[6:8] == (0, 0) for row in self.visible.values()))
        self.assertFalse(self.club.offers)
        self.assertFalse(self.club.discs[BAR][0])
        for n in people:
            self.assertEqual(self.club.house.stats(n)[1], 4)
            self.assertEqual(self.send(n, LEAVE), EMPTY)
        self.assertFalse(self.club.shows)

    def test_loopback_unsigned_ticket_and_late_seek(self):
        self.assertEqual((TICKET.size, SHOW.size), (8, 16))
        server = Server(self.club, port=0)
        self.addCleanup(server.server_close)
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        self.addCleanup(worker.join)
        self.addCleanup(server.shutdown)

        def phone(n):
            conn = socket.create_connection(server.server_address, timeout=3)
            self.addCleanup(conn.close)
            challenge = read_exact(conn, 40)
            conn.sendall(proof(self.club.code, challenge, b"visitor"))
            self.assertEqual(
                read_exact(conn, 32), proof(self.club.code, challenge, b"band")
            )
            secret = bytes([n]) * 32
            conn.sendall(hashlib.sha256(secret).digest())
            self.assertEqual(read_exact(conn, 1), b"\x01")
            conn.sendall(secret)
            return conn

        def poll(conn, op):
            pose = ROW.pack(0, 0, 0, 0, 0, BAR, 0, 0, 0, 0, 0, 0, 0)
            conn.sendall(pose + NONE + IDLE + TICKET.pack(op, 0, 0, DECEMBER + 1))
            header = HEADER.unpack(read_exact(conn, HEADER.size))
            read_exact(conn, HOME.size + DETAIL.size + FELT.size)
            show = SHOW.unpack(read_exact(conn, SHOW.size))
            rows = read_exact(conn, ROW.size * header[2])
            self.assertEqual(header[6], self.elapsed)
            return show, len(rows) // ROW.size

        guest, spectator = phone(5), phone(6)
        self.elapsed = 240
        self.assertEqual(poll(guest, JOIN)[0], (DECEMBER + 1, 0, BOARDING, 1, 1, 0))
        self.assertEqual(poll(spectator, OBSERVING)[0], EMPTY)
        for self.elapsed in range(241, 298, 4):
            poll(guest, ACTIVE)
        self.elapsed = 298
        expected = (DECEMBER + 1, 0, PLAYING, 1, 2, 285)
        self.assertEqual(poll(spectator, JOIN), (expected, 2))
        self.assertEqual(poll(guest, ACTIVE), (expected, 2))
        self.assertEqual(poll(guest, LEAVE), (EMPTY, 1))
        self.assertEqual(poll(spectator, ACTIVE)[0][4], 1)


if __name__ == "__main__":
    unittest.main()
