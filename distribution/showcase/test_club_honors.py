"""Personal Midway pins. Real club sockets and the games' existing test clocks."""

import hashlib
import hmac
from pathlib import Path
import sqlite3
import tempfile
import unittest

from club_house import House
import test_club_midway as midway
import test_club_orbit as orbit
import test_club_paper as paper
import test_club_relevo as relevo
import test_club_wyrm as glass


class Honors(glass.ClubSockets, unittest.TestCase):
    def pins(self, *clients, copies=1):
        # In these fresh, single-game clubs nobody trades. Compare all five
        # stacks, even on a loss, an abandoned run or a spectator's socket.
        club = self.server.club
        with club.lock:
            earned = [club.house.honors(c.seat) for c in clients]
            for player, flags in zip(clients, earned):
                stacks = bytes(copies if flags & (1 << n) else 0 for n in range(5))
                self.assertEqual(club.house.cards(player.seat), stacks + bytes(1))
            return earned


class WyrmHonors(Honors):
    advance = glass.WyrmTests.advance

    def test_full_wallet_and_cooldown_still_earn_first_pin(self):
        watcher = self.connect(3)
        club = self.server.club
        house = club.house
        with club.lock, house.db:
            house.db.execute("INSERT INTO wyrm_prize VALUES(?,?)",
                             (house.people[self.a.seat], self.clock.wall))
            house.db.execute("UPDATE resident SET pennies=240 WHERE id=?",
                             (house.people[self.b.seat],))
        self.assertEqual(self.pins(self.a, self.b, watcher), [0, 0, 0])
        glass.WyrmTests.win(self, watcher, 0)
        self.assertEqual(self.pins(self.a, self.b, watcher), [1, 1, 0])
        self.assertEqual((self.a.coins, self.b.coins, self.a.revision, self.b.revision),
                         (4, 240, 0, 0))


class PaperHonors(Honors):
    client = paper.PinballClient

    def test_idle_fourth_seat_gets_existing_team_penny_but_no_pin(self):
        spring, nudge, watcher = (self.connect(i) for i in (3, 4, 5))
        g = self.a.send(12).generation  # JOIN4
        for peer in (self.b, spring, nudge):
            peer.send(paper.JOIN)
        watcher.send(paper.WATCH)
        players = self.a, self.b, spring, nudge

        def tick(seconds):
            while seconds > 0:
                dt = min(seconds, .45)
                self.clock.now += dt
                seconds -= dt
                for peer in (*players, watcher):
                    peer.send(paper.POLL, g)
            return self.a.send(paper.POLL, g)

        tick(3.05)
        nudge.send(20, g, 1)  # ignored while the ball waits on the spring
        self.a.send(paper.FLIP, g, 1)
        self.b.send(paper.FLIP, g, 1)
        spring.send(paper.PULL, g, 1)
        self.assertEqual(tick(.82).charge, 255)
        spring.send(paper.REST, g, 2)
        self.assertGreaterEqual(tick(10.).score, 1000)
        self.assertEqual(self.pins(*players, watcher), [0] * 5)
        self.a.send(paper.REST, g, 2)
        tick(.43)
        self.a.send(paper.FLIP, g, 3)
        self.assertEqual(tick(.35).phase, paper.WIN)
        self.assertEqual(self.pins(*players, watcher), [2, 2, 2, 0, 0])
        self.assertEqual([p.coins for p in players], [5] * 4)
        self.assertEqual([p.revision for p in players], [1] * 4)


class MidwayHonors(Honors):
    client = midway.RunnerClient
    advance = midway.RelayTests.advance

    def test_twelve_clears_and_replay(self):
        watcher = self.connect(3)
        for paid in (1, 0):
            midway.RelayTests.win(self, watcher, paid)
            self.assertEqual(self.pins(self.a, self.b, watcher, copies=2 - paid), [4, 4, 0])
            self.assertEqual((self.a.coins, self.a.revision), (5, 1))


class RelevoHonors(Honors):
    client = relevo.RelayClient
    advance = relevo.RelayTests.advance
    gather = relevo.RelayTests.gather

    def perform(self, windows):
        for i in range(windows):
            for peer in self.team[:2]:
                # The real host records taps and releases on successive ticks.
                peer.send(relevo.HELD | 16, self.g, 2 + i * 2)
                peer.send(relevo.HELD, self.g, 3 + i * 2)
            self.advance(2.)

    def close_match(self):
        for peer in self.team:
            frame = peer.send(relevo.FINISH, self.g, 99)
        self.assertEqual(frame.phase, relevo.CLOSED)

    def test_unanimous_finish_excludes_idle_held_and_audience(self):
        self.gather(4)
        self.team[2].send(relevo.HELD | 16, self.g, 2)
        self.perform(4)
        self.assertEqual(self.pins(*self.team), [0] * 4)
        self.close_match()
        self.assertEqual(self.pins(*self.team, self.watcher), [8, 8, 0, 0, 0])
        self.assertTrue(all((p.coins, p.revision) == (4, 0) for p in self.team))

    def test_short_tape_never_counts(self):
        self.gather(2)
        self.perform(3)
        self.close_match()
        self.assertEqual(self.pins(*self.team), [0, 0])

    def test_idle_tail_and_stale_serials_are_not_activity(self):
        self.gather(2)
        self.perform(4)
        self.a.send(relevo.HELD | 32, self.g, 2)
        self.advance(10.)
        self.close_match()
        self.assertEqual(self.pins(*self.team), [0, 0])

    def test_partner_quits_after_first_finish(self):
        self.gather(2)
        self.perform(4)
        self.a.send(relevo.FINISH, self.g, 99)
        self.b.send(relevo.LEAVE, self.g)
        self.assertEqual(self.a.send(relevo.POLL, self.g).phase, relevo.LEFT)
        self.assertEqual(self.pins(*self.team), [0, 0])


class OrbitHonors(Honors):
    client = orbit.Player
    seat_players = orbit.OrbitTests.seat_players
    tick = orbit.OrbitTests.tick
    throw = orbit.OrbitTests.throw

    def test_positive_score_not_just_rank_or_assigned_turns(self):
        self.seat_players(3)
        self.throw(-228)
        self.throw(300, .5)
        self.throw(0)
        self.assertEqual(self.pins(*self.team), [0, 0, 0])
        for _ in range(15):
            self.throw(300, .5)
        self.assertEqual((self.live.phase, self.live.scores), (orbit.WIN, (20, 10, 0, 0)))
        self.assertEqual(self.pins(*self.team, self.watcher), [16, 16, 0, 0])
        self.assertTrue(all((p.coins, p.revision) == (4, 0) for p in self.team))

    def test_scored_then_abandoned(self):
        self.seat_players(2)
        self.throw(-228)
        self.assertEqual(self.live.scores[0], 20)
        self.b.send(orbit.LEAVE, self.g)
        self.assertEqual(self.a.send(orbit.POLL, self.g).phase, orbit.ABANDONED)
        self.assertEqual(self.pins(*self.team), [0, 0])


class Storage(unittest.TestCase):
    def test_old_book_identity_restart_and_mask(self):
        key = b"v" * 32
        identity = hashlib.sha256(key).digest()
        nonce = b"challenge"
        proof = hmac.digest(key, nonce, "sha256")
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)
            db = sqlite3.connect(path / "house.sqlite")
            with db:
                db.execute("CREATE TABLE resident(id BLOB PRIMARY KEY,secret BLOB,rev INTEGER,"
                           "pennies INTEGER,owned INTEGER,placed INTEGER,stamps INTEGER)")
                db.execute("INSERT INTO resident VALUES(?,?,12,99,7,2,31)", (identity, key))
                db.execute("CREATE TABLE wyrm_prize(owner BLOB PRIMARY KEY, paid REAL)")
                db.execute("INSERT INTO wyrm_prize VALUES(?,?)", (identity, 100.))
            db.close()
            house = House(path)
            try:
                house.register(1, identity, proof, nonce)
                self.assertEqual(house.honors(1), 0)
                with house.db:
                    for bit in (16, 1, 4, 2, 4, 8):
                        house.add_honor([1], bit)
            finally:
                house.db.close()
            house = House(path)
            try:
                house.register(4, identity, proof, nonce)
                self.assertEqual((house.honors(4), house.honors(1)), (31, 0))
                self.assertEqual(house.stats(4), (12, 99, 7, 2, 31))
                self.assertEqual(house.db.execute("SELECT paid FROM wyrm_prize").fetchone(), (100.,))
            finally:
                house.db.close()


if __name__ == "__main__":
    unittest.main()
